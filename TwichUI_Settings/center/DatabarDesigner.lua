-- The shared Canvas edits the same authored layout that the gameplay HUD reads.
local R = TwichUI
local D, S, C = R.Databars, R.SettingsCenter, R.DesignComponents
local U, V = S.Components, S.Canvas
local groups = { left = "Left", center = "Center", right = "Right" }
local groupOrder = { "left", "center", "right" }
local glyphs = {
    local_clock = "clock", server_clock = "clock", home_latency = "latency", world_latency = "latency",
    fps = "fps", zone = "location", subzone = "location", coordinates = "location", money = "coins",
    bags = "bags", durability = "durability", xp = "xp", watched_reputation = "reputation",
    currency = "currency", item_quantity = "currency", hearthstone = "hearth", friends = "social",
    guild = "social", mail = "mail", micro_menu = "micromenu", module_launcher = "launcher", dungeon = "dungeon",
}
local values = {
    local_clock = { hour = 8, minute = 55 }, server_clock = { hour = 9, minute = 12 },
    home_latency = { home = 38, world = 46 }, world_latency = { home = 38, world = 46 },
    fps = { amount = 162 }, zone = { zone = "Durotar" }, subzone = { subzone = "Valley of Trials" },
    coordinates = { mapID = 1, x = .425, y = .382 }, money = { copper = 2483612 },
    bags = { amount = 64, total = 80, free = 16 }, durability = { lowest = 82, amount = 82, total = 100 },
    xp = { amount = 6800, total = 10000, rested = 2400, level = 24 },
    watched_reputation = { name = "Argent Dawn", rank = "Friendly", amount = 2520, total = 6000 },
    hearthstone = { name = "Hearthstone", destination = "Razor Hill", remaining = 0 },
    friends = { amount = 4 }, guild = { amount = 12 }, mail = { pending = true },
}
local samples = { dungeonAvailable = { name = "Ragefire Chasm", killed = 2, required = 8, time = "04:23" } }
for provider, data in pairs(values) do samples[provider] = { status = "ready", data = data } end

local function Options(list)
    local out = {}
    for i, option in ipairs(list) do out[i] = { value = option[1], label = option[2] } end
    return out
end

local function Find(items, id)
    for _, item in ipairs(items or {}) do if item.id == id then return item end end
end

local function Icon(provider)
    local glyph = glyphs[provider]
    return glyph and R.DesignTheme.Asset("Gameplay/Databars/Refinement/Glyphs/" .. glyph .. "_gold_32")
        or R.Icons.Path("diagOperations", 24)
end

local function NewInstrument(provider, id)
    if not D.providers[provider] then return end
    local instance = { id = id, provider = provider, style = {} }
    if provider == "xp" or provider == "watched_reputation" then instance.presentation = "ribbon" end
    if provider == "custom_text" then instance.text, instance.display = "Custom text", "text" end
    return instance
end

local function Build(w)
    local ctx, width = w.ctx, w.width
    local gap, left, right, top, height = V.GUTTER, 184, 244, 46, 526
    local canvasX = left + gap
    w.hasWorkspace = true
    w:SetHeight(top + height)
    local stage, view, toolbar, context, library, drag, barPicker, refresh
    local layout, bar, barID, selection, dock, peek, expanded
    local groupScope, previewAspect, presetChoice, presetPicker, presetPreview
    local readings, resultPanel, resultView, resultTitle, lastDrop
    local reviewLayout, priorSelection
    local function Selected() return bar and Find(bar.instances, selection) end
    local function CanWrite()
        return not (peek or reviewLayout or S.reviewPrivacy or (InCombatLockdown and InCombatLockdown())) and R.Profiles.Available()
    end
    local function Snapshot()
        local ui = TwichUIDB and TwichUIDB.ui
        return { available = ui ~= nil, ui = ui, raw = ui and ui.databars, profile = R.Profiles.Current(), bar = barID }
    end
    local function Same(a, b)
        return a.ui == b.ui and a.raw == b.raw and a.profile == b.profile
    end
    local history = V.History({
        snapshot = Snapshot, same = Same, canWrite = CanWrite,
        restore = function(_, previous)
            if D.SetLayout(previous.raw) then barID = previous.bar; return true end
            return false
        end,
    })
    local function Edit(change)
        if presetPreview then return false end
        local updated = history.Do("layout", function()
            local draft = D.GetLayout()
            if not draft then return end
            local changed, newBar, newSelection = change(draft, Find(draft.bars, barID))
            if changed and D.SetLayout(draft) then
                barID, selection = newBar or barID, newSelection
                if newBar or newSelection then groupScope = nil end
            end
        end)
        refresh()
        return updated
    end
    local function Write(field, value, styled)
        if presetPreview then return end
        return Edit(function(_, target)
            local item = target
            if item and selection then item = Find(item.instances, selection) end
            if not item then return false end
            if value == "inherit" then value = nil end
            local values = styled and (groupScope and target.groups[groupScope] or item.style) or item
            if values[field] == value then return false end
            values[field] = value
            return true, nil, selection
        end)
    end
    local function AddBar()
        presetPreview = nil
        Edit(function(draft)
            local id = D.Config.NextID(draft, "bar")
            draft.bars[#draft.bars + 1] = {
                id = id, name = "New bar", width = 620, height = 28, spacing = 6, arrangement = "floating",
                presentation = "instrument", instances = {},
            }
            return true, id
        end)
    end
    local function Place(id, side, before)
        Edit(function(draft, target)
            if not target then return false end
            local instance = Find(target.instances, id)
            if not instance and D.providers[id] then
                instance = NewInstrument(id, D.Config.NextID(draft, "instrument"))
            end
            if instance and D.Config.PlaceInstrument(target, instance, side, before) then return true, nil, instance.id end
        end)
    end
    local function Remove(id)
        Edit(function(_, target)
            if not target then return false end
            for index, instance in ipairs(target.instances) do
                if instance.id == id then table.remove(target.instances, index); return true end
            end
        end)
    end
    local function Select(id)
        selection, groupScope = id, nil
        refresh()
    end
    local function Name(instance)
        local spec = instance and D.providers[instance.provider]
        return spec and spec.label or "Unavailable instrument"
    end
    local function Preview()
        local bar = presetPreview or bar
        local screenWidth = UIParent:GetWidth()
        if type(previewAspect) == "number" then screenWidth = UIParent:GetHeight() * previewAspect
        elseif not previewAspect then screenWidth = math.min(screenWidth, 920) end
        local previewWidth = bar and (bar.fullWidth and screenWidth or bar.width or (bar.orientation == "vertical" and 180 or 620)) or 620
        previewWidth = math.min(previewWidth, screenWidth)
        local previewHeight = bar and D.Layout.Height(bar) or 34
        readings = {}
        for id, sample in pairs(samples) do readings[id] = sample end
        for _, instance in ipairs(bar and bar.instances or {}) do
            local provider = D.providers[instance.provider]
            local selectedID = provider and D.Selection(provider, instance)
            if selectedID and (provider.id == "currency" or provider.id == "item_quantity" or provider.id == "hearthstone") then
                local name, icon
                if provider.id == "currency" and C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
                    local info = C_CurrencyInfo.GetCurrencyInfo(selectedID)
                    if D.PlainTable(info) then name, icon = info.name, info.iconFileID end
                elseif C_Item and C_Item.GetItemNameByID then
                    name = C_Item.GetItemNameByID(selectedID)
                    icon = C_Item.GetItemIconByID and C_Item.GetItemIconByID(selectedID)
                end
                if D.Readable(name) and type(name) == "string" and name ~= "" then
                    readings[instance.id] = { status = "ready", data = { name = name,
                        amount = 24, remaining = 0, cap = provider.id == "currency" and 100 or nil,
                        capAmount = 24, icon = D.Whole(icon, 1, 2147483647) } }
                else
                    readings[instance.id] = { status = "unavailable", reason = "selector-data" }
                end
            end
        end
        view.frame:SetSize(previewWidth, previewHeight)
        view:SetDock(dock)
        view:SetBar(bar)
        view:SetSamples(readings)
        view.frame:SetShown(bar ~= nil)
        return previewWidth, previewHeight, UIParent:GetEffectiveScale() / stage.frame:GetEffectiveScale()
    end
    local function Nodes(scale)
        local out = {}
        if not bar or presetPreview then return out end
        local geometry = view:Geometry()
        if not geometry then return out end
        for _, instance in ipairs(bar.instances) do
            local rect = geometry.nodes[instance.id]
            if rect then
                out[#out + 1] = { key = instance.id, title = Name(instance), x = rect.x, y = rect.y,
                    w = rect.w, h = rect.h, drag = CanWrite() and instance.id or nil }
            end
        end
        if bar.orientation ~= "vertical" then
            -- These targets stay in the viewport when the rail pans or zooms.
            local padding, gap = 12, 8
            local wide = (stage.width - padding * 2 - gap * 2) / 3
            for index, side in ipairs(groupOrder) do
                out[#out + 1] = { key = "group:" .. side, title = groups[side] .. " group", slot = groups[side] .. " group", group = side,
                    x = (padding + (index - 1) * (wide + gap) - stage.left) / scale,
                    y = (stage.height - 72 - stage.top) / scale, w = wide / scale, h = 28 / scale, level = 12 }
            end
        end
        return out
    end
    local function DestinationAt(id, x, y)
        for _, side in ipairs(groupOrder) do
            local slot = stage.byKey["group:" .. side]
            if slot and x >= slot.x and x <= slot.x + slot.w and y >= slot.y and y <= slot.y + slot.h then
                return { side = side, zone = { slot.x, slot.y, slot.w, slot.h }, text = "Place at end of " .. groups[side] .. " group" }
            end
        end
        local height, width = stage.contentHeight, stage.contentWidth
        local vertical = bar.orientation == "vertical"
        if x < 0 or x > width or y < -26 / stage.scale or y > height + 26 / stage.scale then return end
        local insertion, sameInstrument = D.Layout.Insertion(bar, view:Geometry().nodes, x, y, id)
        if insertion then
            insertion.text = (insertion.after and "After " or "Before ") .. Name(insertion.target) .. " in " .. groups[insertion.side]
            return insertion
        end
        if sameInstrument then return end
        local dragged = Find(bar.instances, id)
        local side = vertical and (dragged and dragged.group or "left")
            or (x < width / 3 and "left" or x > width * 2 / 3 and "right" or "center")
        local slot = stage.byKey["group:" .. side]
        return { side = side, zone = slot and { slot.x, slot.y, slot.w, slot.h } or { 0, 0, width, height },
            text = "Place in " .. groups[side] .. " group" }
    end
    local function Destination(id)
        local x, y, inside = stage:Cursor()
        if CanWrite() and bar and not presetPreview and x and inside then return DestinationAt(id, x, y) end
    end
    local function ShowDrop(destination, id)
        stage:ShowDestination(destination, id)
        if destination and lastDrop and lastDrop.bar == bar and lastDrop.id == id and lastDrop.side == destination.side
            and lastDrop.before == destination.before and lastDrop.dock == dock then return end
        lastDrop = nil
        if resultPanel then resultPanel:Hide() end
        if not (destination and bar) then return end
        lastDrop = { bar = bar, id = id, side = destination.side, before = destination.before, dock = dock }

        local draft = R.Persist.DeepCopy(bar)
        local instance = Find(draft.instances, id) or NewInstrument(id, "drop-preview")
        if not instance or not D.Config.PlaceInstrument(draft, instance, destination.side, destination.before) then return end
        local width, height = view.frame:GetWidth(), D.Layout.Height(draft)
        local plan = D.Layout.Plan(draft, width, height, C.InstrumentStyle, R.DesignTheme.PixelsPerUnit(view.frame), nil, dock)
        local before, after = view:Geometry().shells[1], plan.shells[1]
        local wasConnected = before and before.kind == "connected" or false
        local connected = after and after.kind == "connected" or false
        if wasConnected == connected and not (connected and destination.side == "center") then return end

        -- Keep the original rail and its hit areas in place while showing the result separately.
        local inset, previewHeight = 14, 66
        local previewWidth = stage.width - inset * 2
        if not resultPanel then
            resultPanel = V.Panel(ctx, stage.frame, inset, stage.height - 146, previewWidth, previewHeight)
            resultPanel:SetFrameLevel(stage.overlay:GetFrameLevel() + 24)
            resultTitle = C.Text(ctx, resultPanel, "controlLabel", "", "accentText")
            resultTitle:SetPoint("TOPLEFT", 12, -8)
            resultView = D.CreateView(resultPanel, ctx, { review = true })
            resultView.frame:SetPoint("BOTTOM", 0, 8)
        end
        U.Place(resultPanel, stage.frame, inset, stage.height - 146, previewWidth, previewHeight)
        resultTitle:SetText(connected and "Centerpiece after drop" or "Rail after drop")
        resultView.frame:SetScale(math.min(stage.scale, (previewWidth - 24) / width, 29 / height))
        resultView.frame:SetSize(width, height)
        resultView:SetDock(dock)
        resultView:SetBar(draft)
        resultView:SetSamples(readings)
        resultView.frame:Show()
        resultPanel:Show()
    end
    local function Shift(id, direction)
        local item = bar and Find(bar.instances, id)
        if not item then return end
        local same = {}
        for _, part in ipairs(bar.instances) do if part.group == item.group then same[#same + 1] = part end end
        for i, part in ipairs(same) do
            if part.id == id and same[i + direction] then
                local before = same[direction < 0 and i - 1 or i + 2]
                Place(id, item.group, before and before.id)
                return
            end
        end
    end

    stage = V.Stage(w, w, canvasX, top, width - canvasX - right - gap, height, {
        measure = Preview, nodes = Nodes, margins = { 16, 80 }, maxFit = 1.5,
        select = function(node) Select(node and not node.slot and node.key or nil) end,
        menu = function(node)
            if not node or node.slot or not CanWrite() then return {} end
            local id = node.key
            local otherBars = {}
            for _, target in ipairs(layout.bars) do
                if target.id ~= barID then
                    otherBars[#otherBars + 1] = { label = target.name, action = function()
                        Edit(function(draft, source)
                            local destination = Find(draft.bars, target.id)
                            if not destination then return false end
                            for i, item in ipairs(source.instances) do
                                if item.id == id and D.Config.PlaceInstrument(destination, item, item.group) then
                                    table.remove(source.instances, i)
                                    return true, destination.id, item.id
                                end
                            end
                        end)
                        stage:Fit()
                    end }
                end
            end
            return {
                { label = "Move earlier", action = function() Shift(id, -1) end },
                { label = "Move later", action = function() Shift(id, 1) end },
                { label = "Move to bar", children = otherBars, disabled = #otherBars == 0 },
                { label = "Duplicate instrument", action = function()
                    Edit(function(draft, target)
                        local original = Find(target.instances, id)
                        if not original then return false end
                        local copy = R.Persist.DeepCopy(original)
                        copy.id = D.Config.NextID(draft, "instrument")
                        D.Config.PlaceInstrument(target, copy, copy.group)
                        return true, nil, copy.id
                    end)
                end },
                { label = "Remove instrument", destructive = true, action = function() Remove(id) end },
            }
        end,
        idle = function()
            if not bar then return "Create a bar to start composing." end
            return "Drag instruments to place them. Select an instrument to edit it."
        end,
        zoomed = function() if toolbar then toolbar:Paint() end end,
    })
    view = D.CreateView(stage.box, ctx, { review = true })
    view.frame:SetPoint("CENTER")
    drag = V.Drag(w, {
        describe = function(id)
            local instance = bar and Find(bar.instances, id)
            local provider = instance and instance.provider or id
            return D.providers[provider] and D.providers[provider].label or id, Icon(provider)
        end,
        stamp = Snapshot, same = function(a, b) return Same(a, b) and a.bar == b.bar end,
        find = Destination,
        show = ShowDrop,
        drop = function(id, destination) Place(id, destination.side, destination.before) end,
    })
    stage:SetDrag(drag)

    local catalog = {}
    for _, provider in ipairs(D.catalog) do
        catalog[#catalog + 1] = { provider.id, provider.label, Icon(provider.id), provider.label, provider.category }
    end
    table.sort(catalog, function(a, b) return a[5] == b[5] and a[2] < b[2] or a[5] < b[5] end)
    library = V.Library(w, w, 0, top, left, height, catalog, {
        title = "Instruments", search = true, groups = true,
        click = function(provider)
            if CanWrite() and bar and not presetPreview then local part = Selected(); Place(provider, part and part.group or "left") end
        end,
        bind = function(button, provider)
            drag.Bind(button, function() if CanWrite() and bar and not presetPreview then return provider end end)
        end,
    })
    local panel = V.Panel(ctx, w, width - right, top, right, height)
    local title = U.Text(panel, "", "heading", 12, 12, right - 24)
    local scope = C.Dropdown(ctx, panel, right - 26, function()
        local choices = Options({ {"bar", "Bar defaults"}, {"left", "Left"}, {"center", "Center"}, {"right", "Right"} })
        if Selected() then choices[#choices + 1] = { value = "instrument", label = "Instrument" } end
        return choices
    end, nil, function(value)
        if value ~= "instrument" then
            presetPreview = nil
            selection, groupScope = nil, groups[value] and value or nil
            refresh()
        end
    end, { current = function() return Selected() and "instrument" or groupScope or "bar" end })
    local scopeWidth = math.floor((right - 32) * .55)
    scope:SetWidth(scopeWidth)
    U.Place(scope, panel, 12, 44, scopeWidth)
    local stack = V.Stack(w, panel, 12, 86, right - 26, height - 102)
    local paints, sections = {}, {}
    local jumpWidth = right - 32 - scopeWidth
    local jump = C.Dropdown(ctx, panel, jumpWidth, function()
        local choices = Options({ {"readout", "Readout"}, {"appearance", "Appearance"} })
        if not groupScope then choices[#choices + 1] = { value = "behavior", label = "Behavior" } end
        if not groupScope and not Selected() then choices[#choices + 1] = { value = "presets", label = "Presets" } end
        return choices
    end, nil, function(value)
        if value == "readout" then stack:Top() elseif sections[value] then stack:Reveal(sections[value]) end
    end, { emptyLabel = "Jump to" })
    U.Place(jump, panel, 18 + scopeWidth, 44, jumpWidth)
    local function Field(label, key, build, shown, styled, fallback)
        local row = stack:Field(label, shown, function(holder)
            return build(holder, function(value) Write(key, value, styled) end)
        end)
        paints[#paints + 1] = function()
            local item = Selected() or bar
            local data = item and (styled and (groupScope and bar.groups[groupScope] or item.style) or item)
            if not shown or shown() then
                if row.control.Refresh and key ~= "itemID" then row.control:Refresh() end
                if data then row.control:SetValue(data[key] == nil and fallback or data[key]) end
                if row.control.SetEnabled then row.control:SetEnabled(CanWrite() and item ~= nil) end
            end
        end
        return row
    end
    local function Choice(label, key, choices, shown, styled, default)
        Field(label, key, function(holder, write)
            return C.Dropdown(ctx, holder, stack.width, type(choices) == "function" and choices or Options(choices), default, write)
        end, shown, styled, default)
    end
    local function Input(label, key, shown, numeric, styled)
        Field(label, key, function(holder, write)
            local limits = { spacing = {0, styled and 32 or 128}, padding = {0, 32}, height = {12, 128},
                width = {1, 4096},
                fontSize = {8, 28}, iconSize = {8, 48}, opacity = {0, 100} }
            local range = limits[key] or {1, 2147483647}
            local lower, upper = range[1], range[2]
            local function Valid(value) return not numeric or value == "" or D.Whole(tonumber(value), lower, upper) ~= nil end
            local field = C.Input(ctx, holder, stack.width, "", nil, Valid)
            local saved = ""
            function field:SetValue(value)
                saved = tostring(value or "")
                if not self:HasFocus() then self:SetText(saved) end
            end
            field:SetScript("OnEnterPressed", function(self)
                local value = self:GetText()
                self:ClearFocus()
                if Valid(value) then
                    if numeric then value = tonumber(value) end
                    write(value)
                end
            end)
            field:HookScript("OnEditFocusLost", function(self) self:SetText(saved) end)
            return field
        end, shown, styled)
    end
    local function OnBar() return bar ~= nil and not Selected() and not groupScope end
    local function OnInstrument() return Selected() ~= nil end
    local function Terminals() return OnBar() and D.Layout.HasRailTerminals(bar) end
    local function Centerpiece() return OnBar() and D.Layout.HasHorizontalCenterpiece(bar) end
    stack:Field("Preview resolution", OnBar, function(holder)
        return C.Dropdown(ctx, holder, stack.width, Options({ {"workspace", "Workspace"}, {"screen", "Current screen"},
            {"1080", "1920 × 1080"}, {"wide", "3440 × 1440"} }),
            "workspace", function(value)
                previewAspect = value == "1080" and 1920 / 1080 or value == "wide" and 3440 / 1440 or value == "screen" or nil
                stage:Fit()
            end)
    end)
    Input("Bar name", "name", OnBar)
    Choice("Arrangement", "arrangement", { {"continuous","Continuous rail"}, {"groups","Separate groups"}, {"floating","Floating instruments"} }, OnBar)
    Choice("Bar surface", "presentation", { {"rail","Forged rail"}, {"instrument","Forged instruments"},
        {"ribbon","Progress ribbons"}, {"bare","Bare text"} }, OnBar)
    Choice("Flow", "orientation", { {"horizontal","Horizontal"}, {"vertical","Vertical"} }, OnBar)
    Choice("Centerpiece orientation", "centerpieceOrientation",
        { {"automatic","Automatic"}, {"upward","Upward"}, {"downward","Downward"}, {"flush","Flush"} }, Centerpiece)
    Choice("Terminal style", "terminalStyle",
        { {"automatic","Automatic"}, {"decorative","Decorative"}, {"flush","Flush"}, {"borderless","Borderless"} }, Terminals)
    Input("Height", "height", OnBar, true)
    Input("Spacing", "spacing", OnBar, true)
    Input("Width", "width", OnBar, true)
    local wide = stack:Field("Width on screen", OnBar, function(holder)
        return C.Check(ctx, holder, "Full width", false, function(value) Write("fullWidth", value) end, false, { width = stack.width })
    end)
    paints[#paints + 1] = function()
        wide.control:SetValue(bar and bar.fullWidth == true)
        wide.control:SetEnabled(CanWrite())
    end
    local groupField = stack:Field("Group", OnInstrument, function(holder)
        return C.Dropdown(ctx, holder, stack.width, Options({ {"left","Left"}, {"center","Center"}, {"right","Right"} }), nil,
            function(side) local part = Selected(); if part and part.group ~= side then Place(part.id, side) end end)
    end)
    paints[#paints + 1] = function()
        local part = Selected()
        if part then groupField.control:SetValue(part.group) end
        groupField.control:SetEnabled(CanWrite())
    end
    Choice("Presentation", "presentation", { {"inherit","Use bar arrangement"}, {"bare","Bare datatext"}, {"instrument","Instrument"},
        {"centerpiece","Centerpiece"}, {"ribbon","Progress ribbon"} }, OnInstrument, false, "inherit")
    Choice("Readout", "display", { {"both","Icon and text"}, {"icon","Icon"}, {"text","Text"} }, OnInstrument, false, "both")
    Input("Width", "width", OnInstrument, true)
    Input("Custom text", "text", function() local node = Selected(); return node ~= nil and node.provider == "custom_text" end)
    local function IsProvider(first, second)
        return function()
            local selected = Selected()
            return selected ~= nil and (selected.provider == first or selected.provider == second)
        end
    end
    local function CatalogOptions(kind, current)
        local api = kind == "currency" and C_CurrencyInfo or C_Reputation
        local getCount = api and (kind == "currency" and api.GetCurrencyListSize or api.GetNumFactions)
        local getInfo = api and (kind == "currency" and api.GetCurrencyListInfo or api.GetFactionDataByIndex)
        local result, seen = {}, {}
        if kind == "faction" then result[1] = { value = "inherit", label = "Watched faction" } end
        local function Add(info)
            if not D.PlainTable(info) or not D.Readable(info.name) or type(info.name) ~= "string" or info.name == ""
                or not D.Readable(info.isHeader) or not D.Readable(info.isHeaderWithRep)
                or (info.isHeader and not info.isHeaderWithRep) then return end
            local id = D.Whole(kind == "currency" and info.currencyID or info.factionID, 1, 2147483647)
            if id and not seen[id] then
                seen[id] = true
                result[#result + 1] = { value = id, label = info.name:gsub("|", "||"),
                    icon = D.Whole(info.iconFileID, 1, 2147483647) }
            end
        end
        if getCount and getInfo then
            for i = 1, D.Whole(getCount(), 0, 10000) or 0 do Add(getInfo(i)) end
        end
        if current and not seen[current] and api then
            local lookup = kind == "currency" and api.GetCurrencyInfo or api.GetFactionDataByID
            if lookup then Add(lookup(current)) end
            if not seen[current] then result[#result + 1] = { value = current, label = "Unavailable selection", disabled = true } end
        end
        if kind == "currency" and current then result[#result + 1] = { value = "inherit", label = "Clear selection" } end
        return result
    end
    local function CatalogField(kind, key, shown, label, fallback)
        return Field(label, key, function(holder, write)
            local list
            local select = C.Dropdown(ctx, holder, stack.width, function() return list or {} end, nil, write,
                { searchable = true, showIcon = true, art = true, emptyLabel = fallback, menuWidth = 304,
                    maxRows = 7, placeholder = "Search " .. label:lower() })
            local function Load()
                local instance = Selected()
                list = CatalogOptions(kind, instance and instance[key])
            end
            local open, refreshList = select.OpenMenu, select.Refresh
            function select:OpenMenu() if not self:IsMenuOpen() then Load() end; open(self) end
            function select:Refresh()
                list = nil
                local node = Selected()
                local value = node and node[key]
                if value then list = CatalogOptions(kind, value) end
                refreshList(self)
            end
            return select
        end, shown, false, kind == "faction" and "inherit" or nil)
    end
    local currencyField = CatalogField("currency", "currencyID", IsProvider("currency"), "Currency", "Choose currency")
    CatalogField("faction", "factionID", IsProvider("watched_reputation"), "Faction", "Watched faction")
    local hasItem = IsProvider("item_quantity", "hearthstone")
    local itemField = Field("Item", "itemID", function(holder, write)
        local picker = C.EntitySelector(holder, { width = stack.width, ctx = ctx, kinds = { "item" },
            onSelect = function(item) write(item.id) end, onClear = function() write(nil) end })
        local set = picker.SetValue
        function picker:SetValue(id) set(self, id and { kind = "item", id = id }) end
        return picker
    end, hasItem)
    Input("Advanced currency ID", "currencyID", IsProvider("currency"), true)
    Input("Advanced item ID", "itemID", hasItem, true)
    Choice("Clock source", "provider", { {"local_clock", "Local time"}, {"server_clock", "Server time"} },
        IsProvider("local_clock", "server_clock"))
    Choice("Destination", "destination", { {"settings", "Settings"}, {"designer", "Instrument Designer"}, {"gold", "Gold Ledger"},
        {"performance", "Observatory"}, {"adventure", "Adventure Center"}, {"workshop", "Workshop"} }, IsProvider("module_launcher"), false, "settings")
    local function HasFormat()
        local part = Selected()
        local spec = part and D.InteractionSpec(part)
        return spec ~= nil and spec.formats ~= nil
    end
    Choice("Format", "format", function()
        local instance = Selected()
        local spec = instance and D.InteractionSpec(instance)
        local options = Options(spec and spec.formats or {})
        table.insert(options, 1, { value = "inherit", label = "Default" })
        return options
    end, HasFormat, false, "inherit")
    local function HasActions()
        local part = Selected()
        return part ~= nil and D.Actions(part) ~= nil
    end
    local function ClickOptions()
        local part = Selected()
        local list = part and D.Actions(part) or {}
        local options = Options({ {"inherit", "Default"}, {"none", "No action"}, {"menu", "Open instrument menu"} })
        for _, id in ipairs(list) do
            local action = D.ActionInfo(id)
            options[#options + 1] = { value = id, label = action.label }
        end
        return options
    end
    Choice("Left click", "leftClick", ClickOptions, HasActions, false, "inherit")
    Choice("Right click", "rightClick", ClickOptions, HasActions, false, "inherit")
    Choice("Tooltip", "tooltip", { {"inherit", "Details"}, {"compact", "Compact"}, {"off", "Off"} }, OnInstrument, false, "inherit")
    local function BehaviorScope() return OnBar() or OnInstrument() end
    local visibilityModes = { {"never", "Always visible"}, {"living", "Living presence"},
        {"combat", "In combat"}, {"outcombat", "Out of combat"}, {"mouse", "Mouseover reveal"},
        {"dungeon", "Dungeon or raid"}, {"group", "In a group"}, {"rule", "Custom context rule"} }
    local function VisibilityChoices()
        local choices = Options(visibilityModes)
        if Selected() then
            table.insert(choices, 1, { value = "inherit", label = "Follow bar behavior" })
            choices[#choices + 1] = { value = "relevant", label = "When relevant" }
        end
        return choices
    end
    local function CurrentPolicy()
        local instance = Selected()
        if instance then return instance.presence end
        return bar and bar.presence
    end
    sections.behavior = stack:Heading("Behavior", BehaviorScope)
    local mode = stack:Field("Visibility", BehaviorScope, function(holder)
        return C.Dropdown(ctx, holder, stack.width, VisibilityChoices, nil, function(value)
            local previous = CurrentPolicy()
            local opacity = previous and previous.mode ~= "never" and previous.opacity or (value == "living" and 70 or 0)
            Write("presence", value ~= "inherit" and { mode = value, opacity = opacity, rule = previous and previous.rule } or nil)
        end)
    end)
    local function PolicyControls()
        local policy = CurrentPolicy()
        return BehaviorScope() and policy ~= nil and policy.mode ~= "never"
    end
    local rest = stack:Field("Opacity outside context (%)", PolicyControls, function(holder)
        local field = C.Input(ctx, holder, stack.width, "", nil, function(value)
            return D.Whole(tonumber(value), 0, 100) ~= nil
        end)
        field:SetScript("OnEnterPressed", function(self)
            local alpha = D.Whole(tonumber(self:GetText()), 0, 100)
            local policy = CurrentPolicy()
            self:ClearFocus()
            if alpha and policy then Write("presence", { mode = policy.mode, opacity = alpha, rule = policy.rule }) end
        end)
        field:HookScript("OnEditFocusLost", function(self)
            local policy = CurrentPolicy()
            if policy then self:SetText(tostring(policy.opacity)) end
        end)
        return field
    end)
    paints[#paints + 1] = function()
        local policy = CurrentPolicy()
        mode.control:Refresh()
        mode.control:SetValue(policy and policy.mode or "inherit")
        mode.control:SetEnabled(CanWrite() and BehaviorScope())
        if policy and not rest.control:HasFocus() then rest.control:SetText(tostring(policy.opacity)) end
        rest.control:SetEnabled(CanWrite() and BehaviorScope())
    end
    local rulesDialog, rulesEditor, ruleDraft, ruleStamp
    local function OpenRule()
        if not (CanWrite() and CurrentPolicy()) then return end
        ruleDraft = R.Persist.DeepCopy(CurrentPolicy().rule or { match = "all", conditions = {} })
        ruleStamp = Snapshot()
        if not rulesDialog then
            local E = U.RuleEditor
            local all = {}
            for _, state in ipairs(R.ReminderConditions.STATES) do
                if D.Config.presenceStates[state[1]] and R.ReminderConditions.StateSupported(state[1]) then
                    all[#all + 1] = { value = state[1], label = state[3]:gsub("^%l", string.upper) }
                end
            end
            local function Title(entry)
                local state = R.ReminderConditions.State(entry.raw.state)
                return state and state[entry.raw.negate and 4 or 3]:gsub("^%l", string.upper) or ""
            end
            local function Art(texture) texture:SetTexture(Icon("zone")) end
            rulesDialog = C.Modal(ctx, w, 548, 420)
            U.Text(rulesDialog, "Visibility rule", "heading", 18, 14, 500)
            rulesEditor = E.Conditions(rulesDialog, 514, 306, {
                hostHistory = true,
                view = function()
                    return E.View(ruleDraft, "databar", {
                        match = function(node) return node.match end,
                        children = function(node) return node.conditions end,
                    })
                end,
                history = function() return false, false, false end,
                title = Title, sentence = function() return "Player context" end, art = Art,
                entries = function() return all end, entryTitle = function(entry) return entry.label end,
                entryArt = Art,
                add = function(_, entry)
                    if #ruleDraft.conditions >= 12 then return false end
                    table.insert(ruleDraft.conditions, { state = entry.value, type = "player" })
                    return true, #ruleDraft.conditions
                end,
                setMatch = function(_, match) ruleDraft.match = match; rulesEditor:Refresh(); return true end,
                remove = function(path)
                    table.remove(ruleDraft.conditions, path[1]); rulesEditor:Refresh(); return true
                end,
                fields = function(entry)
                    return { { kind = "choice", label = "Match when", value = entry.raw.negate and "no" or "yes",
                        choices = { { value = "yes", label = "Condition is true" }, { value = "no", label = "Condition is false" } },
                        set = function(value) entry.raw.negate = value == "no"; rulesEditor:Refresh() end } }
                end,
            })
            U.Place(rulesEditor, rulesDialog, 18, 50, 514, 306)
            U.Button(rulesDialog, "Cancel", 18, 370, 110, function() rulesDialog:Close() end, "secondary")
            U.Button(rulesDialog, "Apply rule", 410, 370, 120, function()
                local policy = CurrentPolicy()
                if CanWrite() and policy and Same(ruleStamp, Snapshot()) then
                    Write("presence", { mode = "rule", opacity = policy.opacity, rule = ruleDraft })
                    rulesDialog:Close()
                end
            end, "primary")
        end
        rulesEditor:Refresh()
        rulesDialog:Open()
    end
    local buttonHolder = stack:Frame(32, function()
        local policy = CurrentPolicy()
        return BehaviorScope() and policy ~= nil and policy.mode == "rule"
    end)
    local ruleButton = C.Button(ctx, buttonHolder, "Edit rule", stack.width, "secondary", OpenRule)
    ruleButton:SetPoint("TOPLEFT")
    paints[#paints + 1] = function() ruleButton:SetEnabled(CanWrite()) end
    sections.appearance = stack:Heading("Appearance", function() return bar ~= nil end)
    stack:Text("Inherited fields follow the group and bar defaults.", "supporting", function()
        return groupScope ~= nil or Selected() ~= nil
    end)
    local function Media(label, key, kind, options, transform)
        Field(label, key, function(holder, write)
            options.allowClear = true
            local media = C.MediaSelector(ctx, holder, stack.width, kind, nil, function(value)
                write(value and transform and transform(value) or value)
            end, options)
            if transform then
                local set = media.SetValue
                function media:SetValue(value)
                    set(self, value and "Materials/" .. value or nil)
                end
            end
            return media
        end, options.shown, true)
    end
    local materials = {}
    for name in pairs(R.DesignTheme.Materials) do materials["Materials/" .. name] = true end
    Media("Material", "material", "texture", { role = "background", allowed = materials }, function(value) return value:sub(11) end)
    Choice("Border", "border", { {"inherit","Inherit"}, {"forged","Forged"}, {"quiet","Quiet"}, {"off","Off"} }, nil, true, "inherit")
    Media("Font family and weight", "font", "font", {})
    Input("Font size", "fontSize", nil, true, true)
    Choice("Gradient", "gradient", { {"inherit","Inherit"}, {"warm","Warm"}, {"cool","Cool"}, {"off","Off"} }, nil, true, "inherit")
    Choice("Alignment", "alignment", { {"inherit","Inherit"}, {"LEFT","Left"}, {"CENTER","Center"}, {"RIGHT","Right"} }, nil, true, "inherit")
    Choice("Icon finish", "iconFinish", { {"inherit","Inherit"}, {"gold","Gold"}, {"brass","Aged brass"} }, nil, true, "inherit")
    Input("Icon size", "iconSize", nil, true, true)
    Input("Background opacity (%)", "opacity", nil, true, true)
    Input("Content padding", "padding", nil, true, true)
    Input("Icon spacing", "spacing", nil, true, true)
    local progress = IsProvider("xp", "watched_reputation")
    local function ProgressStyle() return not Selected() or progress() end
    Media("Progress fill", "fill", "texture", { role = "statusbar", shown = ProgressStyle })
    local function Color(label, key, token, shown)
        Field(label, key, function(holder, write)
            local select = C.Frame(ctx, "Frame", holder)
            select:SetHeight(32)
            local picker = C.ColorPicker(ctx, select, stack.width - 70, { alpha = false,
                commit = function(r, g, b) write({ r, g, b }) end })
            picker:SetPoint("LEFT")
            local clear = C.Button(ctx, select, "Inherit", 64, "secondary", function() write(nil) end)
            clear:SetPoint("RIGHT")
            function select:SetValue(value)
                if type(value) ~= "table" then
                    local part = Selected()
                    local underneath = part and bar.groups[part.group][key]
                        or (part or groupScope) and bar.style[key]
                    value = type(underneath) == "table" and underneath or { ctx:Color(token) }
                end
                picker:SetValue(unpack(value))
            end
            function select:SetEnabled(enabled) picker:SetEnabled(enabled); clear:SetEnabled(enabled) end
            return select
        end, shown, true)
    end
    Color("Text color", "textColor", "bodyText")
    Color("Icon color", "iconColor", "accentText")
    Color("Progress color", "fillColor", "frameAccent", ProgressStyle)
    local studio = R.LayoutStudio
    local function PresetItems()
        local options = {}
        for _, entry in ipairs(D.Presets) do options[#options + 1] = { value = entry.id, label = entry.name } end
        for index, entry in ipairs(studio.List("databar")) do
            options[#options + 1] = { value = index, label = entry.name }
        end
        return options
    end
    local function ChosenPreset()
        if type(presetChoice) == "number" then return studio.List("databar")[presetChoice] end
        return Find(D.Presets, presetChoice)
    end
    local function EndPresetPreview()
        presetPreview = nil
        refresh()
        stage:Fit()
    end
    local function ApplyPreset(replace)
        local entry = ChosenPreset()
        if not (CanWrite() and entry) then return end
        local source = D.PresetBar(entry)
        if not source then return end
        presetPreview = nil
        Edit(function(draft, target)
            if replace and not target then return false end
            local next = D.Config.CopyBar(draft, source, replace and target.id or nil)
            if replace then
                for i, current in ipairs(draft.bars) do if current == target then draft.bars[i] = next; break end end
            else
                draft.bars[#draft.bars + 1] = next
            end
            return true, next.id
        end)
        stage:Fit()
    end
    local function Confirm(owner, title, message, action)
        if not owner.databarConfirm then
            owner.databarConfirm = C.Popover(ctx, owner, { title = title, text = message, onAction = action })
        end
        owner.databarConfirm:Open()
    end
    sections.presets = stack:Heading("Presets", OnBar)
    local presetRow = stack:Field("Arrangement", OnBar, function(holder)
        presetPicker = C.Dropdown(ctx, holder, stack.width, PresetItems, nil, function(value)
            presetChoice = value
            local entry = ChosenPreset()
            presetPreview = entry and D.PresetBar(entry)
            refresh()
            stage:Fit()
        end, { searchable = true, current = function() return presetChoice end, emptyLabel = "Browse presets" })
        return presetPicker
    end)
    local function PresetAction(label, visible, action)
        local holder = stack:Frame(32, visible)
        local button
        button = C.Button(ctx, holder, label, stack.width, "secondary", function() action(button) end)
        button:SetPoint("TOPLEFT")
        paints[#paints + 1] = function() button:SetEnabled(CanWrite()) end
        return button
    end
    local function HasPreset() return OnBar() and ChosenPreset() ~= nil end
    local function HasCustomPreset() return HasPreset() and type(presetChoice) == "number" end
    PresetAction("Add preset as new bar", HasPreset, function() ApplyPreset(false) end)
    PresetAction("Restore preset to this bar", HasPreset, function(owner)
        Confirm(owner, "Restore arrangement?", "This replaces the selected bar’s instruments and styles. You can undo it.", function() ApplyPreset(true) end)
    end)
    local closePreview = stack:Frame(32, function() return OnBar() and presetPreview ~= nil end)
    local close = C.Button(ctx, closePreview, "Return to current bar", stack.width, "secondary", EndPresetPreview)
    close:SetPoint("TOPLEFT")
    PresetAction("Save current bar as preset", OnBar, function()
        local entry, why = studio.SaveDatabarArrangement(bar)
        if not entry then R.Print(why == "full" and "The arrangement library is full." or "The arrangement could not be saved.")
        else presetChoice = #studio.List("databar"); EndPresetPreview() end
    end)
    local renamePreset = stack:Field("Rename saved preset", HasCustomPreset, function(holder)
        local edit = C.Input(ctx, holder, stack.width)
        edit:SetScript("OnEnterPressed", function(self)
            if CanWrite() then studio.Rename("databar", presetChoice, self:GetText()) end
            self:ClearFocus()
            refresh()
        end)
        return edit
    end)
    PresetAction("Delete saved preset", HasCustomPreset, function(owner)
        Confirm(owner, "Delete saved preset?", "The bars you have already created will stay in your layout.", function()
            if CanWrite() then studio.Delete("databar", presetChoice); presetChoice = nil; EndPresetPreview() end
        end)
    end)
    PresetAction("Share saved preset", HasCustomPreset, function()
        local entry = ChosenPreset()
        if entry then S.ShareDialog({ feature = "databarArrangements", databar = entry.name }) end
    end)
    PresetAction("Duplicate bar", OnBar, function()
        presetPreview = nil
        Edit(function(draft, target)
            local copy = D.Config.CopyBar(draft, target)
            copy.name = copy.name:sub(1, 73) .. " copy"
            draft.bars[#draft.bars + 1] = copy
            return true, copy.id
        end)
    end)
    PresetAction("Reset bar appearance", OnBar, function(owner)
        Confirm(owner, "Reset bar appearance?", "This clears the bar defaults. Group and instrument overrides stay in place.", function()
            Edit(function(_, target) target.style = {}; target.terminalStyle, target.centerpieceOrientation = nil, nil; return true end)
        end)
    end)
    PresetAction("Delete bar", OnBar, function(owner)
        Confirm(owner, "Delete this bar?", "This removes the selected bar and its instruments. You can undo it.", function()
            presetPreview = nil
            Edit(function(draft, target)
                for i, entry in ipairs(draft.bars) do
                    if entry == target then table.remove(draft.bars, i); return true end
                end
            end)
        end)
    end)
    paints[#paints + 1] = function()
        presetRow.control:Refresh()
        local entry = HasCustomPreset() and ChosenPreset()
        if entry and not renamePreset.control:HasFocus() then renamePreset.control:SetText(entry.name) end
        renamePreset.control:SetEnabled(CanWrite())
    end
    local function BarOptions()
        local options = {}
        for _, entry in ipairs(layout and layout.bars or {}) do options[#options + 1] = { value = entry.id, label = entry.name } end
        return options
    end
    barPicker = C.Dropdown(ctx, w, 192, BarOptions, nil, function(id)
        drag.Cancel(); barID, selection, groupScope, presetPreview = id, nil, nil, nil; refresh(); stage:Fit()
    end, { current = function() return barID end, emptyLabel = "Select a bar" })
    U.Place(barPicker, w, 0, 0, 192)
    local add = U.Button(w, "New bar", 202, 0, 96, AddBar, "secondary", 32)
    local unlock = U.Button(w, "Unlock Mode", width - 132, 0, 132, function() R.Unlock.Open() end, "secondary", 32)
    C.Tooltip(ctx, unlock, { title = "Unlock Mode", text = "Place your bars on the game screen." })
    local dockPicker = C.Dropdown(ctx, w, 154, Options({ {"top","Top docked"}, {"bottom","Bottom docked"}, {"floating","Floating"} }),
        "floating", function(value) dock = value ~= "floating" and value or nil; refresh() end)
    local toolsX, toolsY, toolsWidth = stage:Chrome(2)
    context = V.ContextBar(w, w, toolsX, toolsY, toolsWidth, 118)
    context:Scope(function()
        local part = Selected()
        return peek and "" or presetPreview and presetPreview.name or part and Name(part) or groupScope and groups[groupScope] .. " group" or "Bar layout"
    end)
    local whole = U.Button(w, "Whole bar", 0, 0, 102, function() Select(nil) end, "secondary", 30)
    context:Add(whole, { group = "scope", shown = function() return not peek end, enabled = function() return OnInstrument() or groupScope ~= nil end })
    local function FocusInstrument() return stage:FocusSelection(1.5) end
    local focus = V.ToolButton(ctx, w, "zoomIn", FocusInstrument,
        { text = "Focus", label = "Focus instrument", body = "Bring the selected instrument closer. Choose Fit to see the whole bar." })
    context:Add(focus, { group = "scope", shown = function() return not peek end,
        enabled = function() return selection ~= nil and stage.byKey[selection] ~= nil end })
    for _, tool in ipairs({ { id = "earlier", direction = -1 }, { id = "later", direction = 1 }, { id = "remove" } }) do
        local id, direction = tool.id, tool.direction
        local button = V.ToolButton(ctx, w, id, function()
            if direction then Shift(selection, direction) else Remove(selection) end
        end, {})
        context:Add(button, { group = "instrument", shown = function() return not peek end,
            enabled = function() return CanWrite() and OnInstrument() end })
    end
    context:Add(dockPicker, { group = "preview", side = "end", width = 154 })
    context.frame:SetFrameLevel(stage.frame:GetFrameLevel() + 80)
    local function Arrange()
        local full = peek or expanded
        library.frame:SetShown(not full); panel:SetShown(not full)
        stage:SetArea(full and 0 or canvasX, full and width or width - canvasX - right - gap)
        context:SetArea(stage:Chrome(2))
        refresh()
    end
    toolbar = V.Toolbar(w, w, width, 0, stage, {
        undo = function() history.Undo("layout"); refresh() end,
        redo = function() history.Redo("layout"); refresh() end,
        depth = function()
            local state = history.Sync("layout")
            if not CanWrite() then return 0, 0 end
            return #state.undo, #state.redo
        end,
        preview = function(on) peek = on; stage:SetEditing(not on); Arrange() end,
        maximize = function(on) expanded = on; Arrange() end,
    })
    function refresh()
        layout = reviewLayout or D.GetLayout()
        local bars = layout and layout.bars or {}
        bar = Find(bars, barID) or bars[1]
        barID = bar and bar.id or nil
        if not Selected() then selection = nil end
        barPicker:Refresh()
        barPicker:SetEnabled(#bars > 1)
        add:SetEnabled(CanWrite() and layout ~= nil)
        unlock:SetEnabled(bar ~= nil and not (InCombatLockdown and InCombatLockdown()))
        local selected = Selected()
        title:SetText(presetPreview and "Preset preview" or selected and Name(selected) or groupScope and groups[groupScope] .. " group" or bar and bar.name or "No bar selected")
        scope:Refresh()
        scope:SetEnabled(bar ~= nil)
        for _, paint in ipairs(paints) do paint() end
        stack:Layout()
        stage:Select(selection)
        stage:Refresh()
        library:Paint(function(provider)
            local present = false
            for _, part in ipairs(bar and bar.instances or {}) do
                if part.provider == provider then
                    present = true
                    if stage.byKey[part.id] or peek then return true, "In use. Click or drag to add another.", true end
                end
            end
            return present, present and "Outside the current preview. Click or drag to add another." or nil
        end, selected and selected.provider)
        context:Paint()
        toolbar:Paint()
    end
    w.refreshers[#w.refreshers + 1] = refresh
    w:HookScript("OnHide", function()
        drag.Cancel()
        ctx:ClosePopovers()
        presetPreview = nil
        if priorSelection then
            local previous = priorSelection
            priorSelection, reviewLayout = nil, nil
            barID, selection, dock, groupScope = previous.bar, previous.instrument, previous.dock, previous.group
            dockPicker:SetValue(dock or "floating")
            if previous.expanded ~= (expanded == true) then toolbar:SetMaximized(previous.expanded) end
            if previous.peek ~= (peek == true) then toolbar:SetPreview(previous.peek) end
        end
    end)
    local function ReviewBar()
        drag.Cancel()
        priorSelection = priorSelection or { bar = barID, instrument = selection, dock = dock,
            peek = peek == true, expanded = expanded == true, group = groupScope }
        if peek then toolbar:SetPreview(false) end
        if expanded then toolbar:SetMaximized(false) end
        presetPreview = nil
        reviewLayout = D.CombatLens()
        stack:Top()
        barID, dock = reviewLayout.bars[1].id, nil
        dockPicker:SetValue("floating")
        Select(nil)
        stage:Fit()
    end
    w.review.selectWholeBar = function() ReviewBar(); return true end
    w.review.multiInstrumentCenter = function()
        ReviewBar()
        local clock = NewInstrument("server_clock", "instrument-21")
        D.Config.PlaceInstrument(bar, clock, "center")
        bar.groups.center.textColor = { .83, .9, .72 }
        groupScope = "center"
        refresh()
        stack:Reveal(sections.appearance)
        return stage.byKey[clock.id] ~= nil and view:Geometry().shells[1].kind == "connected"
    end
    w.review.presetLibrary = function()
        ReviewBar()
        presetPreview = D.PresetBar(Find(D.Presets, "progression"))
        refresh()
        stack:Reveal(sections.presets)
        presetPicker:SetEnabled(true)
        presetPicker:OpenMenu()
        return presetPicker:IsMenuOpen()
    end
    w.review.itemPicker = function()
        ReviewBar()
        local node = NewInstrument("item_quantity", "instrument-21")
        node.itemID = 6948
        D.Config.PlaceInstrument(bar, node, "left")
        Select(node.id)
        stack:Reveal(itemField)
        return itemField.control:SetQuery("6948")
    end
    w.review.currencyPicker = function()
        ReviewBar()
        local node = NewInstrument("currency", "instrument-21")
        D.Config.PlaceInstrument(bar, node, "right")
        Select(node.id)
        stack:Reveal(currencyField)
        currencyField.control:SetEnabled(true)
        currencyField.control:OpenMenu()
        return currencyField.control:IsMenuOpen()
    end
    w.review.selectInstrument = function()
        ReviewBar()
        Select(bar.instances[1].id)
        return FocusInstrument()
    end
    w.review.dragToCenter = function()
        ReviewBar()
        local centerpiece, bags = bar.instances[4], bar.instances[5]
        local node = stage.byKey[centerpiece.id]
        if not node then return false end
        local destination = DestinationAt(bags.id, node.x + node.w - 1, node.y + node.h / 2)
        if not destination or destination.side ~= "center" then return false end
        drag.Pose(bags.id, destination, stage.mark)
        return resultPanel ~= nil and resultPanel:IsShown()
    end
    Arrange()
end

S.Register("databarDesigner", Build)
S.Register("databars", function(w)
    U.Workspace(w, { quickTitle = "Display", quick = function(row) return row.kind ~= "header" end })
end)
