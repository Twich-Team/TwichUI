-- The shared Canvas edits the same authored layout that the gameplay HUD reads.
local R = TwichUI
local D, S, C = R.Databars, R.SettingsCenter, R.DesignComponents
local U, V = S.Components, S.Canvas
local groups = { left = "Left", center = "Center", right = "Right" }
local groupOrder = { "left", "center", "right" }
local glyphs = {
    local_clock = "clock", server_clock = "clock", home_latency = "latency", world_latency = "latency",
    fps = "fps", zone = "location", subzone = "location", coordinates = "location", money = "coins",
    adaptive_centerpiece = "location", map_pins = "mapPinsBroker",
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
    notifications = { count = 3 },
    map_pins = { text = "5 pins, 2 party", icon = "mapPinsBroker", enabled = true, localCount = 3, party = 2, kept = 1, removed = 0 },
}
local samples = { dungeonAvailable = { name = "Ragefire Chasm", killed = 2, required = 8, time = "04:23" } }
for provider, data in pairs(values) do samples[provider] = { status = "ready", data = data } end
S.DatabarSamples = samples

local function Options(list)
    local out = {}
    for i, option in ipairs(list) do out[i] = { value = option[1], label = option[2] } end
    return out
end

local function Find(items, id)
    for _, item in ipairs(items or {}) do if item.id == id then return item end end
end

local function Icon(provider)
    if provider == "notifications" then return R.Icons.Path("notifications", 24) end
    local glyph = glyphs[provider]
    return glyph and R.DesignTheme.Asset("Gameplay/Databars/Refinement/Glyphs/" .. glyph .. "_gold_32")
        or R.Icons.Path("diagOperations", 24)
end

local function NewInstrument(provider, id)
    if not D.providers[provider] then return end
    local instance = { id = id, provider = provider, group = "left", style = {} }
    if provider == "profession" then
        local skills = D.Professions()
        if #skills == 1 then instance.professionID = skills[1].id end
    end
    if provider == "xp" or provider == "watched_reputation" then instance.presentation = "ribbon" end
    if provider == "adaptive_centerpiece" then instance.presentation, instance.group = "centerpiece", "center" end
    if provider == "custom_text" then instance.text, instance.display = "Custom text", "text" end
    return instance
end

-- One compact editor for both entry points. Rows never execute the action
-- they represent. Only the normal history/draft writer changes the menu.
local function MenuEditor(w, slot, width, source, change, writable, preview)
    local ctx, panel, paint = w.ctx
    local button = C.Button(ctx, slot, "Edit Quick Access", width, "secondary", function() panel:Toggle() end)
    button:SetPoint("TOPLEFT")
    panel = V.Popover(w, button, 376, 444)
    U.Text(panel, "Quick Access", "heading", 12, 10, 192)
    local show = C.Button(ctx, panel, "Preview menu", 140, "secondary", function()
        panel:Hide()
        preview()
    end)
    U.Place(show, panel, 223, 7, 140)
    U.Text(panel, "Drag to reorder or select a row to move it.", "supporting", 12, 47, 350)
    local scroll, body = C.Scroll(ctx, panel, "compact")
    local search = C.Input(ctx, panel, 350, "", function()
        if paint then scroll:SetVerticalScroll(0); paint() end
    end)
    U.Place(search, panel, 12, 70, 350)
    local hint = U.Text(panel, "Search visible and available entries", "supporting", 24, 77, 318)
    U.Place(scroll, panel, 12, 110, 330, 282)
    body:SetWidth(330)
    local rows, headings, targets = {}, {}, {}
    for i = 1, 4 do headings[i] = U.Text(body, D.MicroGroups[i] or "Available", "controlLabel", 0, 0, 328) end
    local function Move(id, group, target, after)
        change(function(entries)
            local row, index
            for i, item in ipairs(entries) do
                if item.id == id then row, index = item, i; break end
            end
            if not row or id == target then return false end
            table.remove(entries, index)
            row.group, row.hidden = group or row.group, nil
            local at = #entries + 1
            for i, item in ipairs(entries) do
                if item.id == target then at = i + (after and 1 or 0); break end
            end
            table.insert(entries, at, row)
        end)
    end
    local drag = V.Drag(w, {
        stamp = source, same = function(a, b) return a == b and writable() end,
        describe = function(id) return D.MenuLabel(id) end,
        find = function()
            -- The button receives mouse input, while its row and the scroll
            -- viewport may not. Clip to the viewport before testing row bounds.
            local x, y = GetCursorPosition()
            local scale = scroll:GetEffectiveScale()
            x, y = x / scale, y / scale
            local function Contains(region)
                return x >= region:GetLeft() and x <= region:GetRight()
                    and y >= region:GetBottom() and y <= region:GetTop()
            end
            if not panel:IsVisible() or not Contains(scroll) then return end
            for _, entry in ipairs(targets) do
                if Contains(entry.frame) then
                    entry.after = y < select(2, entry.frame:GetCenter())
                    return entry
                end
            end
        end,
        show = function(target)
            for _, row in pairs(rows) do row.name:SetSelected(target and target.frame == row or false) end
        end,
        drop = function(id, target) Move(id, target.group, target.id, target.after) end,
    })
    local function MakeRow(id)
        local row = C.Frame(ctx, "Frame", body)
        local menu
        row.name = C.Button(ctx, row, D.MenuLabel(id), 286, "instrumentMenu", function()
            if not menu then
                menu = C.ContextMenu(ctx, row.name, 194, function()
                    local options = {}
                    for i, label in ipairs(D.MicroGroups) do
                        options[i] = { label = "Move to " .. label, action = function() Move(id, i) end }
                    end
                    return options
                end)
            end
            menu:OpenMenu()
        end)
        row.name:SetPoint("LEFT")
        drag.Bind(row.name, id)
        row.toggle = C.Button(ctx, row, "+", 34, "secondary", function()
            change(function(entries)
                for _, item in ipairs(entries) do
                    if item.id == id then item.hidden = not item.hidden or nil; return end
                end
            end)
        end)
        row.toggle:SetPoint("RIGHT")
        rows[id] = row
        return row
    end
    local restore = C.Button(ctx, panel, "Restore defaults", 178, "secondary", function()
        change(function(entries)
            wipe(entries)
            for i, item in ipairs(D.MicroEntries({})) do entries[i] = item end
        end)
    end)
    U.Place(restore, panel, 12, 402, 178)
    U.Place(C.Button(ctx, panel, "Done", 100, "primary", function() panel:Hide() end), panel, 262, 402, 100)
    paint = function()
        local owner = source()
        button:SetEnabled(owner ~= nil and writable())
        if not owner or not writable() then panel:Hide(); return end
        if not panel:IsShown() then return end
        local query, y = search:GetText():lower(), 0
        hint:SetShown(query == "")
        wipe(targets)
        for _, row in pairs(rows) do row:Hide() end
        local entries = D.MicroEntries(owner)
        for group, heading in ipairs(headings) do
            U.Place(heading, body, 2, y, 326, 24)
            if group < 4 then targets[#targets + 1] = { frame = heading, group = group } end
            y = y + 24
            for _, entry in ipairs(entries) do
                if (entry.hidden and 4 or entry.group) == group and D.MenuVisible(entry.id)
                    and D.MenuLabel(entry.id):lower():find(query, 1, true) then
                    local row = rows[entry.id] or MakeRow(entry.id)
                    row.toggle:SetLabel(entry.hidden and "+" or "−")
                    U.Place(row, body, 0, y, 328, 32)
                    row:Show()
                    if not entry.hidden then targets[#targets + 1] = { frame = row, id = entry.id, group = group } end
                    y = y + 34
                end
            end
        end
        body:SetHeight(y)
        scroll:RefreshLayout()
    end
    panel:HookScript("OnShow", paint)
    panel:HookScript("OnHide", function() drag.Cancel(); search:ClearFocus() end)
    return paint
end

local function Build(w)
    local ctx, width = w.ctx, w.width
    local stackedHeader = width < 1070
    local gap, left, right, top, height = V.GUTTER, width < 920 and 150 or 176,
        width < 920 and 204 or 236, stackedHeader and 84 or 46, 540
    local canvasX = left + gap
    w.hasWorkspace = true
    w:SetHeight(top + height)
    local stage, view, toolbar, context, library, drag, barPicker, refresh
    local layout, bar, barID, selection, placement, peek, expanded
    local groupScope, inspector = nil, "layout"
    local draftLayout, draftStart, draftSeed, previewSize, appliedConversion, adaptivePreview
    local draftButton, applyDraft, cancelDraft
    local function Positioned(target) return target and (target.placement == "flow" or target.placement == "anchored") end
    local function ReadLayout() return draftLayout and R.Persist.DeepCopy(draftLayout) or D.GetLayout() end
    local function WriteLayout(value)
        if not draftLayout then return D.SetLayout(value) end
        local normalized = D.Config.Normalize(value)
        if normalized then draftLayout = normalized; return true end
        return false
    end
    local function HistoryKey() return draftLayout and "draft" or "layout" end
    local function Cluster(target, id, create)
        if not (target and type(id) == "number") then return end
        if create then
            target.clusters = target.clusters or {}
            target.clusters[id] = target.clusters[id] or { style = {} }
        end
        return target.clusters and target.clusters[id]
    end
    local function ClusterKey(id) return type(id) == "number" and ("cluster:" .. id) or nil end
    local function ClusterID(key) return type(key) == "string" and tonumber(key:match("^cluster:(%d+)$")) or nil end
    local function ScopeName(value)
        local cluster = Cluster(bar, value)
        return type(value) == "number" and (cluster and cluster.name or ("Cluster %d"):format(value)) or groups[value]
    end
    local readings, resultPanel, resultView, resultTitle, lastDrop
    local reviewLayout, priorSelection, resizedBar, resizeBase
    local function Selected() return bar and Find(bar.instances, selection) end
    local function CanWrite()
        return not (peek or reviewLayout or S.reviewPrivacy or (InCombatLockdown and InCombatLockdown())) and R.Profiles.Available()
    end
    local function Snapshot()
        local ui = TwichUIDB and TwichUIDB.ui
        return { available = ui ~= nil, ui = ui, raw = draftLayout or ui and ui.databars,
            saved = ui and ui.databars, profile = R.Profiles.Current(), bar = barID,
            instrument = selection, group = groupScope, inspector = inspector }
    end
    local function Same(a, b)
        return a.ui == b.ui and a.raw == b.raw and a.profile == b.profile
    end
    local function BeginDraft()
        if not CanWrite() or draftLayout then return end
        draftStart = Snapshot()
        draftLayout = D.GetLayout()
        draftSeed = draftLayout
        return draftLayout ~= nil
    end
    local history = V.History({
        snapshot = Snapshot, same = Same, canWrite = CanWrite,
        restore = function(_, previous)
            if WriteLayout(previous.raw) then
                barID, selection, groupScope, inspector = previous.bar, previous.instrument, previous.group, previous.inspector
                return true
            end
            return false
        end,
    })
    local function Edit(change)
        local updated = history.Do(HistoryKey(), function()
            local draft = ReadLayout()
            if not draft then return end
            local changed, newBar, newSelection = change(draft, Find(draft.bars, barID))
            if changed and WriteLayout(draft) then
                barID, selection = newBar or barID, newSelection or selection
                if newBar then selection = newSelection end
                if newSelection then groupScope = nil end
            end
        end)
        refresh()
        return updated
    end
    local function Write(field, value, styled)
        return Edit(function(_, target)
            local item = target
            if item and selection then item = Find(item.instances, selection) end
            if not item then return false end
            if value == "inherit" then value = nil end
            local cluster = Cluster(target, groupScope, true)
            local values = styled and (cluster and cluster.style or groupScope and target.groups[groupScope] or item.style)
                or cluster or item
            if values[field] == value then return false end
            values[field] = value
            if item == values and (field == "anchor" or field == "offset" or field == "positionAlign") then
                item.besideEdge = nil
            end
            if field == "professionID" then values.recipeID = nil end
            if selection and Positioned(target) and field == "presentation" and value == "centerpiece" then
                item.group = "center"
            end
            return true, nil, selection
        end)
    end
    local function AddBar()
        Edit(function(draft)
            local id = D.Config.NextID(draft, "bar")
            draft.bars[#draft.bars + 1] = {
                id = id, name = "New bar", width = 620, height = 28, spacing = 6, arrangement = "floating", placement = "anchored",
                presentation = "instrument", instances = {},
            }
            return true, id
        end)
    end
    local revealProfession
    local function Place(id, side, before, destination)
        Edit(function(draft, target)
            if not target then return false end
            local clusterID = ClusterID(id)
            if clusterID and destination and destination.anchor then
                if not D.Config.PlaceCluster(target, clusterID, destination) then return false end
                selection, groupScope, inspector = nil, clusterID, "layout"
                return true
            end
            local instance = Find(target.instances, id)
            if not instance and D.providers[id] then
                instance = NewInstrument(id, D.Config.NextID(draft, "instrument"))
                if id == "micro_menu" and D.MenuOwner(target) == target then instance.menuEntries = target.menuEntries end
                inspector = "content"
            end
            if not instance then return false end
            local changed
            if Positioned(target) and (destination or not Find(target.instances, id) or target.placement == "flow") then
                local point = destination or { before = before }
                if not destination and target.placement == "anchored" and not Find(target.instances, id) then
                    local plan = view:Geometry()
                    -- Start a new reading in the largest free interval. A
                    -- click must not displace a pin or stack every new item
                    -- behind the minimap on an already crowded wing.
                    if plan and instance.group ~= "center" then
                        local cursor = plan.contentStart
                        local limit = cursor + plan.contentLength
                        local best, axis = -1, plan.anchorLength / 2
                        local function Gap(stop)
                            stop = math.min(stop, limit)
                            if stop - cursor > best then best, axis = stop - cursor, (cursor + stop) / 2 end
                        end
                        for _, rect in ipairs(plan.ordered) do
                            Gap(rect.start - (rect.insetLeft or 0))
                            cursor = math.max(cursor, rect.start + rect.length + (rect.insetRight or 0))
                        end
                        Gap(limit)
                        point = D.Layout.PlacementAt(target, plan, axis, axis, id) or point
                    end
                end
                changed = D.Config.PositionInstrument(target, instance, point)
            else
                changed = D.Config.PlaceInstrument(target, instance, side, before)
            end
            if changed then return true, nil, instance.id end
        end)
        if id == "profession" and revealProfession and Selected() then revealProfession() end
    end
    local function Remove(id)
        Edit(function(_, target)
            if not target then return false end
            for index, instance in ipairs(target.instances) do
                if instance.id == id then
                    table.remove(target.instances, index)
                    if instance.provider == "micro_menu" and D.MenuOwner(target) == target then
                        target.menuEntries = instance.menuEntries
                    end
                    return true
                end
            end
        end)
    end
    local function Select(id, section)
        local key = ClusterID(id) or (id and id:match("^group:(%a+)$"))
        selection, groupScope = not key and id or nil, key
        inspector = section or (selection and "content" or type(key) == "string" and "style" or "layout")
        refresh()
    end
    local function Name(instance)
        local spec = instance and D.providers[instance.provider]
        return spec and spec.label or "Unavailable instrument"
    end
    local function Resolve(target, size)
        local index = 1
        for i, entry in ipairs(layout.bars) do if entry.id == target.id then index = i; break end end
        return D.ResolveHUDPlacement(target, index, D.HUDViewport(size, size == 1920 and 1080 or size == 3440 and 1440 or nil))
    end
    local function Preview()
        local bar = resizedBar or bar
        placement = bar and Resolve(bar, Positioned(bar) and previewSize or nil)
        readings = {}
        if reviewLayout then for id, sample in pairs(samples) do readings[id] = sample end end
        for _, instance in ipairs(bar and bar.instances or {}) do
            local provider = D.providers[instance.provider]
            local selectedID = provider and D.Selection(provider, instance)
            if instance.provider == "adaptive_centerpiece" then
                local mode = instance.id == selection and adaptivePreview or nil
                if mode or reviewLayout then
                    readings[instance.id] = D.Adaptive.Preview(instance, mode or D.Adaptive.Resolve(instance, { activity = "world" }))
                end
            elseif reviewLayout and selectedID and (provider.id == "currency" or provider.id == "item_quantity" or provider.id == "hearthstone") then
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
        if placement then view:SetPlacement(bar, placement) end
        view:SetSamples(readings, reviewLayout ~= nil)
        view.frame:SetShown(bar ~= nil)
        return placement and placement.width or 620, placement and placement.height or 34,
            UIParent:GetEffectiveScale() / stage.frame:GetEffectiveScale()
    end
    local function Nodes(scale)
        local out = {}
        if not bar then return out end
        local geometry = view:Geometry()
        if not geometry then return out end
        local overflow, columns = 0, math.max(1, math.floor(stage.width / 156))
        for _, instance in ipairs(bar.instances) do
            local rect = geometry.nodes[instance.id]
            if rect then
                local position = bar.orientation == "vertical" and rect.y or rect.x
                local span = bar.orientation == "vertical" and stage.contentHeight or stage.contentWidth
                local description = ("%s  ·  %d%%  ·  %d px"):format(Name(instance),
                    math.floor(100 * position / math.max(1, span) + .5), math.floor(rect.w + .5))
                out[#out + 1] = { key = instance.id, title = description, x = rect.x, y = rect.y,
                    w = rect.w, h = rect.h, drag = CanWrite() and instance.id or nil,
                    caption = scale < .72 and Positioned(bar) and bar.orientation ~= "vertical"
                        and instance.provider ~= "spacer" and instance.provider ~= "separator" and Name(instance) or nil,
                    tab = instance.provider == "spacer" and (instance.flexible and "Flexible spacer" or "Spacer")
                        or instance.provider == "separator" and "Separator" or nil,
                    resize = CanWrite() and { value = instance.width or math.floor(rect.w + .5), min = 1, max = 4096,
                        label = "%d px" } or nil }
            elseif bar.placement == "anchored" then
                -- Even a reading omitted by collision fitting needs a real
                -- drag origin. Keep these tabs fixed in the viewport.
                out[#out + 1] = { key = instance.id, title = Name(instance) .. " · drag onto the rail",
                    tab = "Off rail · " .. Name(instance), drag = CanWrite() and instance.id or nil,
                    x = (8 + overflow % columns * 156 - stage.left) / scale,
                    y = (62 + math.floor(overflow / columns) * 24 - stage.top) / scale,
                    w = 140 / scale, h = 20 / scale, overflow = true }
                overflow = overflow + 1
            end
        end
        if Positioned(bar) then
            for id = 1, 8 do
                local rect = geometry.clusters[id]
                if rect then
                    local key = ClusterKey(id)
                    out[#out + 1] = { key = key, title = ScopeName(id), tab = ScopeName(id),
                        x = rect.x, y = rect.y, w = rect.w, h = rect.h, outline = rect,
                        drag = CanWrite() and bar.placement == "anchored" and key or nil }
                end
            end
        elseif bar.orientation ~= "vertical" then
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
        local below = Positioned(bar) and not vertical and stage.scale < .72 and 102 or 26
        -- Include the entire fit margin. At zoom, the outermost canvas
        -- gutters remain usable as explicit start/end drop targets.
        if bar.placement == "anchored" and not vertical then
            local fx = stage.left + x * stage.scale
            if fx <= 10 or x <= 0 then x = 0
            elseif fx >= stage.width - 10 or x >= width then x = width end
        end
        local edgeTolerance = Positioned(bar) and 8 / stage.scale or 0
        if x < -edgeTolerance or x > width + edgeTolerance or y < -26 / stage.scale or y > height + below / stage.scale then return end
        x = math.max(0, math.min(width, x))
        if Positioned(bar) then
            local tolerance = IsAltKeyDown and IsAltKeyDown() and 0 or 8 / stage.scale
            local point = D.Layout.PlacementAt(bar, view:Geometry(), x, y, id, tolerance)
            if not point then return end
            local axis = point.at or (vertical and y or x)
            point.line, point.x, point.y, point.h = vertical and "h" or "v",
                vertical and 0 or math.max(0, math.min(width, axis)),
                vertical and math.max(0, math.min(height, axis)) or 0, height
            point.text = point.edge and not vertical and (point.edge == "finish" and "Pin to right edge" or "Pin to left edge")
                or point.besideEdge and (point.besideEdge == "finish" and "Place beside right pin" or "Place beside left pin")
                or point.anchor and ("%d%% along the bar%s"):format(point.anchor,
                point.guide and ("  ·  " .. point.guide) or "") or "Insert instrument"
            return point
        end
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
        if CanWrite() and bar and x and inside then return DestinationAt(id, x, y) end
    end
    local function ShowDrop(destination, id)
        if Positioned(bar) then
            if resultPanel then resultPanel:Hide() end
            if destination then
                local candidate = R.Persist.DeepCopy(bar)
                local clusterID = ClusterID(id)
                local item = not clusterID and (Find(candidate.instances, id) or NewInstrument(id, "drop-preview"))
                if clusterID and destination.anchor then
                    D.Config.PlaceCluster(candidate, clusterID, destination)
                elseif item then D.Config.PositionInstrument(candidate, item, destination) end
                local plan = D.Layout.PlanPlacement(candidate, placement, C.InstrumentStyle, view:ContentWidths())
                local box = clusterID and plan.clusters[clusterID] or item and plan.nodes[item.id]
                if box then
                    destination.zone = { box.x, box.y, box.w, box.h }
                    local at = box.axis or (candidate.orientation == "vertical" and box.y + box.h / 2 or box.x + box.w / 2)
                    local span = candidate.orientation == "vertical" and box.h or box.w
                    if destination.besideEdge and box.besideEdge ~= destination.besideEdge then
                        destination.text = "Needs more space beside the pin"
                    elseif destination.anchor and not destination.besideEdge
                        and math.abs(at - destination.at) > math.max(span / 2 + 2, 8 / stage.scale) then
                        destination.text = destination.text .. "  ·  shifted to fit"
                    end
                else destination.text = destination.text .. "  ·  needs more space" end
            end
            stage:ShowDestination(destination, id)
            return
        end
        stage:ShowDestination(destination, id)
        if destination and lastDrop and lastDrop.bar == bar and lastDrop.id == id and lastDrop.side == destination.side
            and lastDrop.before == destination.before and lastDrop.placement == placement then return end
        lastDrop = nil
        if resultPanel then resultPanel:Hide() end
        if not (destination and bar) then return end
        lastDrop = { bar = bar, id = id, side = destination.side, before = destination.before, placement = placement }

        local draft = R.Persist.DeepCopy(bar)
        local instance = Find(draft.instances, id) or NewInstrument(id, "drop-preview")
        if not instance or not D.Config.PlaceInstrument(draft, instance, destination.side, destination.before) then return end
        local proposed = Resolve(draft, nil)
        local width, height = proposed.width, proposed.height
        local plan = D.Layout.PlanPlacement(draft, proposed, C.InstrumentStyle)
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
            resultView = D.CreateView(resultPanel, ctx, { review = true, livePreview = true })
            resultView.frame:SetPoint("BOTTOM", 0, 8)
        end
        U.Place(resultPanel, stage.frame, inset, stage.height - 146, previewWidth, previewHeight)
        resultTitle:SetText(connected and "Centerpiece after drop" or "Rail after drop")
        resultView.frame:SetScale(math.min(stage.scale, (previewWidth - 24) / width, 29 / height))
        resultView:SetPlacement(draft, proposed)
        resultView:SetSamples(readings, reviewLayout ~= nil)
        resultView.frame:Show()
        resultPanel:Show()
    end
    local function Shift(id, direction)
        local item = bar and Find(bar.instances, id)
        if not item then return end
        if bar.placement == "anchored" then
            local cluster = Cluster(bar, item.cluster)
            local center = item.group == "center" and D.Layout.HasRailTerminals(bar)
            local point = center and (bar.centerAnchor or 50) or cluster and cluster.anchor or item.anchor or 50
            Place(id, nil, nil, { anchor = math.max(0, math.min(100, point + direction)) })
            return
        end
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
        measure = Preview, nodes = Nodes, margins = { 30, 110 }, maxFit = 1.8,
        ruler = function()
            if Positioned(bar) then
                local plan = view:Geometry()
                if plan then return bar.orientation == "vertical", 0, plan.anchorLength, bar.snapGuides end
            end
        end,
        select = function(node) Select(node and node.key or nil) end,
        resize = function(node, value, commit)
            if not commit and CanWrite() and bar then
                if not resizeBase then resizeBase = Snapshot() end
                resizedBar = resizedBar or R.Persist.DeepCopy(bar)
                local draft = Find(resizedBar.instances, node.key)
                if draft then draft.width = value; stage:Refresh() end
                return
            end
            local changed = resizeBase and Same(resizeBase, Snapshot()) and resizeBase.bar == barID and value ~= node.resize.value
            resizedBar, resizeBase = nil, nil
            if changed then
                Edit(function(_, target)
                    local instance = target and Find(target.instances, node.key)
                    if instance then instance.width = value; return true, nil, instance.id end
                end)
            else refresh() end
        end,
        menu = function(node)
            if not node or node.slot or ClusterID(node.key) or not CanWrite() then return {} end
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
            local item = Find(bar.instances, id)
            local canPin = bar.placement == "anchored" and bar.orientation ~= "vertical"
                and not (item.group == "center" and D.Layout.HasRailTerminals(bar))
            return {
                { label = "Pin to left edge", disabled = not canPin, action = function()
                    Place(id, nil, nil, { anchor = 0, offset = 0, edge = "start" })
                end },
                { label = "Pin to right edge", disabled = not canPin, action = function()
                    Place(id, nil, nil, { anchor = 100, offset = 0, edge = "finish" })
                end },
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
            if bar.placement == "anchored" and bar.orientation ~= "vertical" then
                return "Drag to an edge to pin, or beside a pinned instrument."
            end
            return "Drag instruments to place them. Select an instrument to edit it."
        end,
        zoomed = function() if toolbar then toolbar:Paint() end end,
    })
    view = D.CreateView(stage.box, ctx, { review = true, livePreview = true, geometryChanged = function()
        if w:IsVisible() and not stage:Resizing() and not drag.Source() then stage:Refresh() end
    end })
    view.frame:SetPoint("CENTER")
    drag = V.Drag(w, {
        describe = function(id)
            local instance = bar and Find(bar.instances, id)
            local provider = instance and instance.provider or id
            local cluster = ClusterID(id)
            if cluster then return ScopeName(cluster), R.Icons.Path("settingsLayout", 24) end
            return D.providers[provider] and D.providers[provider].label or id, Icon(provider)
        end,
        stamp = Snapshot, same = function(a, b) return Same(a, b) and a.bar == b.bar end,
        find = Destination,
        show = ShowDrop,
        drop = function(id, destination)
            Place(id, destination.side, destination.before, Positioned(bar) and destination or nil)
        end,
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
            if CanWrite() and bar then local part = Selected(); Place(provider, part and part.group or "left") end
        end,
        bind = function(button, provider)
            drag.Bind(button, function() if CanWrite() and bar then return provider end end)
        end,
    })
    local panel = V.Panel(ctx, w, width - right, top, right, height)
    local title = U.Text(panel, "", "heading", 12, 12, right - 24)
    local scope = C.Dropdown(ctx, panel, right - 26, function()
        local choices = Options({ {"bar", "Bar defaults"} })
        if Positioned(bar) then
            for id = 1, 8 do choices[#choices + 1] = { value = id, label = ScopeName(id) } end
        else
            for _, side in ipairs(groupOrder) do choices[#choices + 1] = { value = side, label = groups[side] } end
        end
        if Selected() then choices[#choices + 1] = { value = "instrument", label = "Instrument" } end
        return choices
    end, nil, function(value)
        if value ~= "instrument" then
            selection, groupScope = nil, (groups[value] or type(value) == "number") and value or nil
            inspector = "layout"
            refresh()
        end
    end, { current = function() return Selected() and "instrument" or groupScope or "bar" end })
    U.Place(scope, panel, 12, 42, right - 24)
    local stack = V.Stack(w, panel, 12, 112, right - 26, height - 128)
    local paints = {}
    local buildingSection = "layout"
    local function Here(shown)
        local section = buildingSection
        return function() return inspector == section and (not shown or shown()) end
    end
    local tabs = C.Segmented(ctx, panel, right - 24,
        Options({ {"content", "Content"}, {"style", "Appearance"}, {"layout", "Position"} }),
        inspector, function(value) inspector = value; stack:Top(); refresh() end)
    U.Place(tabs, panel, 12, 78, right - 24)
    local function PlaceInspectorControls()
        local y = 84 + tabs:GetHeight()
        U.Place(stack.scroll, panel, 12, y, right - 26, height - y - 16)
    end
    tabs:HookScript("OnSizeChanged", PlaceInspectorControls)
    PlaceInspectorControls()
    local function InspectorField(label, shown, build) return stack:Field(label, Here(shown), build) end
    local function Field(label, key, build, shown, styled, fallback)
        local visible = Here(shown)
        local row = stack:Field(label, visible, function(holder)
            return build(holder, function(value) Write(key, value, styled) end)
        end)
        paints[#paints + 1] = function()
            local item = Selected() or bar
            local cluster = Cluster(bar, groupScope)
            local data = item and (styled and (cluster and cluster.style or groupScope and bar.groups[groupScope] or item.style)
                or cluster or type(groupScope) ~= "number" and item)
            if visible() then
                if row.control.Refresh and key ~= "itemID" then row.control:Refresh() end
                local value = data and data[key]
                row.control:SetValue(value == nil and fallback or value)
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
                width = {1, 4096}, leftInset = {0, 512}, rightInset = {0, 512},
                anchor = {0, 100}, centerAnchor = {0, 100}, offset = {-512, 512}, centerOffset = {-512, 512}, dockOffset = {0, 512},
                fontSize = {8, 28}, iconSize = {8, 48}, opacity = {0, 100}, backgroundOpacity = {0, 100}, currencyNearCap = {1, 99} }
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
    local function Terminals()
        return OnBar() and (D.Layout.HasRailTerminals(bar)
            or Positioned(bar) and bar.arrangement == "continuous" and bar.presentation == "rail")
    end
    local function Centerpiece() return OnBar() and D.Layout.HasHorizontalCenterpiece(bar) end
    local function AdvancedBar() return OnBar() and Positioned(bar) end
    local function InPositionedCenter()
        local node = Selected()
        return node and node.group == "center" and Positioned(bar) and D.Layout.HasRailTerminals(bar)
    end
    local function InCluster()
        local node = Selected()
        return node ~= nil and node.cluster ~= nil and Positioned(bar) and not InPositionedCenter()
    end
    local function AnchoredInstrument()
        return OnInstrument() and bar.placement == "anchored" and not InPositionedCenter() and not InCluster()
    end
    local function ClusterScope() return type(groupScope) == "number" end
    local function AnchoredCluster() return ClusterScope() and bar.placement == "anchored" end
    local function EdgeInsets() return AdvancedBar() and bar.safeArea ~= "full" end
    local align = { {"start", "Start"}, {"center", "Center"}, {"finish", "End"} }
    Input("Bar name", "name", OnBar)
    Choice("Docking", "dock", { {"inherit","Use Unlock placement"}, {"top","Top edge"}, {"bottom","Bottom edge"},
        {"floating","Floating"} }, function() return OnBar() and bar.orientation ~= "vertical" end, false, "inherit")
    Input("Dock offset", "dockOffset", function()
        return OnBar() and bar.orientation ~= "vertical" and (bar.dock == "top" or bar.dock == "bottom")
    end, true)
    Choice("Safe area", "safeArea", { {"inherit","Use layout default"}, {"automatic","Automatic avoidance"},
        {"manual","Manual insets"}, {"full","Use full rail"} }, OnBar, false, "inherit")
    Choice("Snap guides", "snapGuides", { {"nearby","Edges, center and instruments"}, {"quarters","Every 25%"},
        {"tenths","Every 10%"}, {"off","Off"} }, function() return OnBar() and bar.placement == "anchored" end, false, "nearby")
    stack:Text("Hold Alt while dragging to place between guides.", "supporting",
        Here(function() return OnBar() and bar.placement == "anchored" and bar.snapGuides ~= "off" end))
    Input("Left edge inset", "leftInset", EdgeInsets, true)
    Input("Right edge inset", "rightInset", EdgeInsets, true)
    Input("Centerpiece anchor (%)", "centerAnchor", function() return AdvancedBar() and Centerpiece() end, true)
    Input("Centerpiece offset", "centerOffset", function() return AdvancedBar() and Centerpiece() end, true)
    Input("Cluster name", "name", ClusterScope)
    Input("Cluster anchor (%)", "anchor", AnchoredCluster, true)
    Input("Cluster offset", "offset", AnchoredCluster, true)
    Input("Cluster width", "width", ClusterScope, true)
    Input("Cluster spacing", "spacing", ClusterScope, true)
    Choice("Cluster alignment", "alignment", align, AnchoredCluster, false, "center")
    stack:Text("Select the cluster label to edit its position. Clustered instruments move together.", "supporting", Here(InCluster))
    stack:Text("Edit the centerpiece anchor under Bar defaults.", "supporting", Here(function() return InPositionedCenter() == true end))
    Choice("Anchor alignment", "positionAlign", align, AnchoredInstrument, false, "center")
    Input("Anchor along bar (%)", "anchor", AnchoredInstrument, true)
    Input("Anchor offset", "offset", AnchoredInstrument, true)
    Choice("Housing", "group", { {"left", "Independent"}, {"center", "Centerpiece"} },
        function() return OnInstrument() and Positioned(bar) end, false, "left")
    Choice("Cluster", "cluster", function()
        local options = {{ value = "inherit", label = "Independent" }}
        for id = 1, 8 do options[#options + 1] = { value = id, label = ScopeName(id) } end
        return options
    end, function() return OnInstrument() and Positioned(bar) and not InPositionedCenter() end, false, "inherit")
    local spacer = InspectorField("Spacer width", function()
        return OnInstrument() and Positioned(bar) and Selected().provider == "spacer"
    end, function(holder)
        return C.Check(ctx, holder, "Flexible spacer", false, function(value) Write("flexible", value) end, false, {width = stack.width})
    end)
    paints[#paints + 1] = function()
        local node = Selected()
        spacer.control:SetValue(node and node.flexible == true)
        spacer.control:SetEnabled(CanWrite())
    end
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
    local wide = InspectorField("Width on screen", OnBar, function(holder)
        return C.Check(ctx, holder, "Full width", false, function(value) Write("fullWidth", value) end, false, { width = stack.width })
    end)
    paints[#paints + 1] = function()
        wide.control:SetValue(bar and bar.fullWidth == true)
        wide.control:SetEnabled(CanWrite())
    end
    local groupField = InspectorField("Group", function() return OnInstrument() and not Positioned(bar) end, function(holder)
        return C.Dropdown(ctx, holder, stack.width, Options({ {"left","Left"}, {"center","Center"}, {"right","Right"} }), nil,
            function(side) local part = Selected(); if part and part.group ~= side then Place(part.id, side) end end)
    end)
    paints[#paints + 1] = function()
        local part = Selected()
        if part then groupField.control:SetValue(part.group) end
        groupField.control:SetEnabled(CanWrite())
    end
    buildingSection = "style"
    Choice("Presentation", "presentation", { {"inherit","Use bar arrangement"}, {"bare","Bare datatext"}, {"instrument","Instrument"},
        {"centerpiece","Centerpiece"}, {"ribbon","Progress ribbon"} }, OnInstrument, false, "inherit")
    buildingSection = "layout"
    Input("Width", "width", OnInstrument, true)
    buildingSection = "content"
    stack:Text("Select a readout on the canvas to change its content and actions.", "supporting", Here(OnBar))
    local members = stack:Text("", "supporting", Here(ClusterScope))
    paints[#paints + 1] = function()
        if not ClusterScope() then return end
        local names = {}
        for _, node in ipairs(bar.instances) do if node.cluster == groupScope then names[#names + 1] = Name(node) end end
        members:SetText(#names > 0 and table.concat(names, "  ·  ") or "Assign instruments to this cluster from their Position tab.")
    end
    Choice("Readout", "display", { {"both","Icon and text"}, {"icon","Icon"}, {"text","Text"} }, OnInstrument, false, "both")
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
        local function Add(info, exactID)
            if not D.PlainTable(info) or not D.Readable(info.name) or type(info.name) ~= "string" or info.name == ""
                or not D.Readable(info.isHeader) or not D.Readable(info.isHeaderWithRep)
                or (info.isHeader and not info.isHeaderWithRep) then return end
            local id = D.Whole(exactID or (kind == "currency" and info.currencyID or info.factionID), 1, 2147483647)
            if id and not seen[id] then
                seen[id] = true
                result[#result + 1] = { value = id, label = info.name:gsub("|", "||"),
                    icon = D.Whole(info.iconFileID, 1, 2147483647) }
            end
        end
        if getCount and getInfo then
            for i = 1, D.Whole(getCount(), 0, 10000) or 0 do
                local info = getInfo(i)
                local id
                if kind == "currency" and D.PlainTable(info) and D.Readable(info.isHeader) and not info.isHeader
                    and not D.Whole(info.currencyID, 1, 2147483647) and api.GetCurrencyListLink and api.GetCurrencyIDFromLink then
                    local link = api.GetCurrencyListLink(i)
                    if D.Readable(link) and type(link) == "string" then id = api.GetCurrencyIDFromLink(link) end
                end
                Add(info, id)
            end
        end
        if current and not seen[current] and api then
            local lookup = kind == "currency" and api.GetCurrencyInfo or api.GetFactionDataByID
            if lookup then Add(lookup(current), current) end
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
    local function Toggle(label, key, shown, default)
        Choice(label, key, { { "on", "Show" }, { "off", "Hide" } }, shown, false, default or "on")
    end
    local profession = IsProvider("profession")
    local professionField = Field("Profession", "professionID", function(holder, write)
        local function OptionsForCharacter()
            local options = { { value = "inherit", label = "Clear selection" } }
            local node, found = Selected(), false
            for _, skill in ipairs(D.Professions()) do
                options[#options + 1] = { value = skill.id, label = skill.name:gsub("|", "||"), icon = skill.icon }
                if node and node.professionID == skill.id then found = true end
            end
            if node and node.professionID and not found then
                options[#options + 1] = { value = node.professionID, label = "Profession not learned", disabled = true }
            end
            return options
        end
        return C.Dropdown(ctx, holder, stack.width, OptionsForCharacter, nil, write,
            { searchable = true, showIcon = true, emptyLabel = "Choose a learned profession" })
    end, profession)
    revealProfession = function() stack:Reveal(professionField) end
    Field("Crafting cooldown", "recipeID", function(holder, write)
        return C.Dropdown(ctx, holder, stack.width, function()
            local options = { { value = "inherit", label = "Off" } }
            local node = Selected()
            local sample = node and D.Peek(node)
            local skill = sample and D.LearnedProfession(node, sample.data)
            local found
            for _, row in ipairs(skill and skill.cooldowns or {}) do
                options[#options + 1] = { value = row.id, label = row.name:gsub("|", "||") }
                if row.id == node.recipeID then found = true end
            end
            if node and node.recipeID and not found then
                options[#options + 1] = { value = node.recipeID, label = "Unknown recipe", disabled = true }
            end
            return options
        end, "inherit", write, { searchable = true })
    end, profession, false, "inherit")
    stack:Text("Open your profession to discover learned cooldowns. Unknown means no confirmed reading.", "supporting", Here(profession))
    Toggle("Cooldown ready indicator", "recipeReady", profession)
    local function TrackingRecipe() return profession() and Selected().recipeID ~= nil end
    Toggle("Inline cooldown", "professionCooldown", TrackingRecipe)
    local function ShowCooldown() return TrackingRecipe() and Selected().professionCooldown ~= "off" end
    Toggle("Recipe name", "recipeName", ShowCooldown)
    Toggle("Cooldown countdown", "recipeStatus", ShowCooldown)
    Toggle("Local availability date and time", "recipeAvailability", ShowCooldown, "off")
    Toggle("Cooldown progress", "progressBar", ShowCooldown, "off")
    Input("Cooldown bar width", "progressWidth", function() return ShowCooldown() and Selected().progressBar == "on" end, true)
    local artworkMode = { { "inherit", "Forged artwork" }, { "native", "Native icon" } }
    Choice("Profession artwork", "professionIconMode", artworkMode, profession, false, "inherit")
    Choice("Travel artwork", "travelIconMode", artworkMode, IsProvider("hearthstone"), false, "inherit")
    Toggle("Profession name", "professionName", profession)
    Toggle("Profession icon", "professionIcon", profession)
    Toggle("Current skill", "professionSkill", profession)
    Toggle("Maximum skill", "professionMaximum", profession)
    local reputation = IsProvider("watched_reputation")
    Choice("Reputation display", "reputationDisplay", { { "inherit", "Match presentation" },
        { "text", "Text" }, { "bar", "Progress bar" }, { "combined", "Text and progress" } }, reputation, false, "inherit")
    Choice("Faction icon", "reputationIcon", { { "inherit", "Match display" }, { "on", "Shown" }, { "off", "Hidden" } },
        reputation, false, "inherit")
    local function ReputationTrack()
        return reputation() and (Selected().reputationDisplay == "bar" or Selected().reputationDisplay == "combined")
    end
    Input("Reputation bar width", "progressWidth", ReputationTrack, true)
    Toggle("Progress track", "progressTrack", ReputationTrack)
    Choice("Text placement", "progressText", { { "above", "Above bar" }, { "below", "Below bar" }, { "inside", "Over fill" } },
        function() return reputation() and Selected().reputationDisplay == "combined" end, false, "above")
    Toggle("Faction name", "reputationName", reputation)
    Toggle("Standing", "reputationRank", reputation)
    Toggle("Current / maximum", "reputationAmount", reputation, "off")
    Toggle("Percentage", "reputationPercent", reputation)
    Choice("Sizing", "contentWidth", { { "on", "Fit content" }, { "off", "Use layout width" } }, reputation, false, "on")
    local experience = IsProvider("xp")
    Toggle("Level", "xpLevel", experience)
    Toggle("Current / maximum XP", "xpAmount", experience, "off")
    Toggle("XP percentage", "xpPercent", experience)
    Choice("XP sizing", "contentWidth", { { "on", "Fit content" }, { "off", "Use layout width" } }, experience, false, "off")
    local otherProgress = IsProvider("xp", "currency")
    local function CanShowProgress() return reputation() and not Selected().reputationDisplay or otherProgress() end
    Choice("Progress", "progressBar", { { "inherit", "Match presentation" }, { "on", "Show progress bar" }, { "off", "Hide progress bar" } },
        CanShowProgress, false, "inherit")
    local currency = IsProvider("currency")
    Choice("Denominations", "moneyDenominations", { { "inherit", "Letters (g, s, c)" }, { "forged", "Quiet Forged coins" } },
        IsProvider("money"), false, "inherit")
    Choice("Currency icon", "currencyIconMode", { { "inherit", "Custom artwork or native" }, { "native", "Always use native icon" } },
        currency, false, "inherit")
    Toggle("Cap indicators", "currencyAttention", currency)
    Input("Near cap (%) · default 90", "currencyNearCap", currency, true)
    Choice("Free up a bag slot", "freeSlot", { { "off", "Disabled" }, { "on", "Allow review and pickup" } },
        IsProvider("bags"), false, "off")
    local function InstrumentArtwork(holder, write)
        local entries = {}
        for key in pairs(R.DesignTheme.Tokens.artSizes) do
            if key:find("^Gameplay/Databars/.+/Glyphs/") or key:find("^Gameplay/Databars/Glyphs/") then
                local name = key:match("([^/]+)$"):gsub("_", " "):gsub("^%l", string.upper)
                entries[#entries + 1] = { id = key, name = name, path = R.DesignTheme.Asset(key), category = "Data Bars" }
            end
        end
        for id in pairs(R.Icons.list) do
            local label = id:gsub("(%l)(%u)", "%1 %2"):gsub("^%l", string.upper)
            entries[#entries + 1] = { id = id, name = label, path = R.Icons.Path(id, 32), category = "TwichUI" }
        end
        return C.MediaSelector(ctx, holder, stack.width, "texture", nil, write,
            { allowClear = true, onlyEntries = true, entries = entries })
    end
    local mail = IsProvider("mail")
    for _, state in ipairs({ { "Mail present icon", "mailPresentIcon" }, { "No new mail icon", "mailEmptyIcon" } }) do
        Field(state[1], state[2], InstrumentArtwork, mail)
    end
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
    Field("Broker", "brokerName", function(holder, write)
        return C.Dropdown(ctx, holder, stack.width, D.BrokerOptions, nil, write,
            { searchable = true, emptyLabel = "Choose a loaded broker", placeholder = "Search brokers" })
    end, IsProvider("external_broker"))
    Choice("Destination", "destination", { {"settings", "Settings"}, {"designer", "Databar Designer"}, {"gold", "Gold Ledger"},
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
    buildingSection = "style"
    stack:Text("Clear an override to follow the parent style.", "supporting", Here(function()
        return groupScope ~= nil or Selected() ~= nil
    end))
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
    Choice("Gradient", "gradient", { {"inherit","Inherit"}, {"warm","Warm"}, {"cool","Cool"}, {"off","Off"} }, nil, true, "inherit")
    Choice("Alignment", "alignment", { {"inherit","Inherit"}, {"LEFT","Left"}, {"CENTER","Center"}, {"RIGHT","Right"} }, nil, true, "inherit")
    Field("Icon artwork", "icon", InstrumentArtwork, OnInstrument, true)
    Choice("Icon finish", "iconFinish", { {"inherit","Inherit"}, {"gold","Gold"}, {"brass","Aged brass"} }, nil, true, "inherit")
    Input("Icon size", "iconSize", nil, true, true)
    Input("Surface opacity (%)", "opacity", nil, true, true)
    Input("Bar background opacity (%)", "backgroundOpacity", OnBar, true, true)
    local rimModes = { { "inherit", "Artwork default" }, { "on", "Shown" }, { "off", "Hidden" } }
    Choice("Top rim", "topRim", rimModes, OnBar, true, "inherit")
    Choice("Bottom rim", "bottomRim", rimModes, OnBar, true, "inherit")
    Input("Content padding", "padding", nil, true, true)
    Input("Icon spacing", "spacing", nil, true, true)
    local progress = IsProvider("xp", "watched_reputation")
    local function ProgressStyle() return not Selected() or progress() or currency() or ShowCooldown() end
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
                    local inCluster = part and Cluster(bar, part.cluster)
                    local underneath = inCluster and inCluster.style[key] or part and bar.groups[part.group][key]
                        or (part or groupScope) and bar.style[key]
                    value = type(underneath) == "table" and underneath or (token and { ctx:Color(token) } or { 1, 1, 1 })
                end
                picker:SetValue(unpack(value))
            end
            function select:SetEnabled(enabled) picker:SetEnabled(enabled); clear:SetEnabled(enabled) end
            return select
        end, shown, true)
    end
    Color("Bar background tint", "backgroundTint", nil, OnBar)
    Color("Icon color", "iconColor", "accentText")
    Color("Progress color", "fillColor", "frameAccent", ProgressStyle)
    Color("Separator tint", "trimColor", "frameAccent", function() return OnInstrument() and Selected().provider == "separator" end)
    buildingSection = "style"
    Media("Font family and weight", "font", "font", {})
    Input("Font size", "fontSize", nil, true, true)
    Color("Text color", "textColor", "bodyText")
    buildingSection = "content"
    local Adaptive = IsProvider("adaptive_centerpiece")
    local manual = { { "inherit", "Automatic" }, { "fallback", "Static fallback" } }
    local priority = { { "inherit", "Encounter, then instance" } }
    local examples = { { "inherit", "Live readings" }, { "fallback", "Sample · Static fallback" } }
    for _, mode in ipairs(D.Adaptive.contexts) do
        local entry = { mode[1], mode[2] }
        manual[#manual + 1], priority[#priority + 1] = entry, entry
        examples[#examples + 1] = { mode[1], "Sample · " .. mode[2] }
    end
    examples[#examples + 1] = { "real", "Sample · Check for Undermine Real" }
    examples[#examples + 1] = { "real_found", "Sample · Undermine Real available" }
    local previewField = stack:Field("Preview scenario", Here(Adaptive), function(holder)
        return C.Dropdown(ctx, holder, stack.width, Options(examples), "inherit", function(value)
            adaptivePreview = value ~= "inherit" and value or nil
            stage:Refresh()
        end)
    end)
    stack:Text("The canvas uses sample readings for the selected scenario.", "supporting", Here(Adaptive))
    local previewButton = stack:Frame(32, Here(function()
        return Adaptive() and C_AddOns and C_AddOns.DoesAddOnExist and C_AddOns.DoesAddOnExist("TwichUI_TestLab")
    end))
    C.Button(ctx, previewButton, "Preview content transition", stack.width, "secondary", function()
        if not Adaptive() or InCombatLockdown() then return end
        local instance = Selected()
        local target = adaptivePreview or "dungeon"
        if target == "fallback" then target = "city" end
        if R.DesignTheme.OpenStudio() and R.TestLab and R.TestLab.DesignStudio then
            R.TestLab.DesignStudio.PreviewTransition(target, instance.adaptiveTransition, bar)
        end
    end):SetPoint("TOPLEFT")
    Choice("Context mode", "adaptiveMode", manual, Adaptive, false, "inherit")
    Choice("When contexts overlap", "adaptivePriority", priority, Adaptive, false, "inherit")
    Choice("Static fallback", "adaptiveFallback", { {"inherit", "Zone"}, {"local_clock", "Local clock"},
        {"money", "Gold"}, {"text", "Custom text"} }, Adaptive, false, "inherit")
    Input("Fallback text", "text", function() return Adaptive() and Selected().adaptiveFallback == "text" end)
    Field("Content transition", "adaptiveTransition", function(holder, write)
        local control = C.Dropdown(ctx, holder, stack.width,
            Options({ {"inherit", "Gentle crossfade"}, {"instant", "Instant"} }), "inherit", write)
        local set = control.SetValue
        function control:SetValue(value) set(self, value == "instant" and "instant" or "inherit") end
        return control
    end, Adaptive, false, "inherit")
    stack:Heading("Enabled contexts", Here(Adaptive))
    for _, mode in ipairs(D.Adaptive.contexts) do
        Choice(mode[2], mode[3], { {"inherit", "Enabled"}, {"off", "Disabled"} }, Adaptive, false, "inherit")
    end
    stack:Heading("Boats and zeppelins", Here(Adaptive))
    Choice("Show when within", "adaptiveTransitDistance", { {"near", "40 yards"}, {"inherit", "75 yards"}, {"far", "150 yards"} },
        Adaptive, false, "inherit")
    Choice("Departure warning", "adaptiveTransitWarning", { {"off", "Off"}, {"15", "15 seconds"}, {"inherit", "30 seconds"},
        {"60", "1 minute"} }, Adaptive, false, "inherit")
    Choice("Boarding and departure sound", "adaptiveTransitSound", { {"inherit", "Off"}, {"on", "On"} }, Adaptive, false, "inherit")
    stack:Heading("Displayed information", Here(Adaptive))
    for _, detail in ipairs(D.Adaptive.display) do
        Choice(detail[2], detail[1], { {"inherit", "Show"}, {"off", "Hide"} }, Adaptive, false, "inherit")
    end
    local adapt = stack:Frame(32, Here(function()
        local node = Selected()
        return node and node.provider == "zone" and node.presentation == "centerpiece"
    end))
    local adaptButton = C.Button(ctx, adapt, "Make this centerpiece adaptive", stack.width, "secondary", function()
        Edit(function(_, target)
            local node = target and Find(target.instances, selection)
            if not node then return false end
            node.provider, node.dungeon, node.coordinates = "adaptive_centerpiece", nil, nil
            return true, nil, node.id
        end)
    end)
    adaptButton:SetPoint("TOPLEFT")
    paints[#paints + 1] = function()
        previewField.control:SetValue(adaptivePreview or "inherit")
        adaptButton:SetEnabled(CanWrite())
    end
    Choice("Tooltip detail", "tooltip", { {"inherit","Use provider default"}, {"normal","Details"}, {"compact","Compact"}, {"off","Off"} },
        OnInstrument, false, "inherit")
    local function ClickOptions()
        local list = Options({ {"inherit","Use provider default"}, {"none","No action"}, {"menu","Open instrument menu"} })
        for _, id in ipairs(Selected() and D.Actions(Selected()) or {}) do
            list[#list + 1] = { value = id, label = D.ActionInfo(id).label }
        end
        return list
    end
    local function HasActions() return OnInstrument() and #(D.Actions(Selected()) or {}) > 0 end
    Choice("Left click", "leftClick", ClickOptions, HasActions, false, "inherit")
    Choice("Right click", "rightClick", ClickOptions, HasActions, false, "inherit")
    local shortcuts = stack:Text("", "supporting", Here(HasActions))
    paints[#paints + 1] = function()
        local instance = Selected()
        if not instance then return end
        local cell = view:Find(instance.id)
        local function Label(button)
            local id = D.ResolveClick(instance, button, cell and cell.sample)
            local action = D.ActionInfo(id)
            return action and action.label or id == "menu" and "Open menu" or "No action"
        end
        shortcuts:SetText("Left · " .. Label("LeftButton") .. "\nRight · " .. Label("RightButton"))
    end
    local function MenuChange(change)
        Edit(function(_, target)
            local node = target and Find(target.instances, selection)
            if not node then return false end
            local owner = D.MenuOwner(target, node)
            local entries = D.MicroEntries(owner)
            if change(entries) == false then return false end
            owner.menuEntries = entries
            return true, nil, node.id
        end)
    end
    local function MenuSource()
        local node = Selected()
        if node and (node.provider == "micro_menu" or node.provider == "adaptive_centerpiece") then
            return D.MenuOwner(bar, node)
        end
    end
    local menuSlot = stack:Frame(32, Here(function() return MenuSource() ~= nil end))
    paints[#paints + 1] = MenuEditor(w, menuSlot, stack.width, MenuSource, MenuChange, CanWrite, function()
        local cell = view:Find(selection)
        if cell then cell:Review("quickAccess") end
    end)
    local behavior = stack:Frame(32, Here(OnInstrument))
    local behaviorLink = C.Button(ctx, behavior, "Interaction behavior", stack.width, "secondary", function()
        S.DatabarSelection = { bar = barID, instrument = selection }
        R:OpenSettings("databars")
    end)
    behaviorLink:SetPoint("TOPLEFT")
    local function Confirm(owner, title, message, action)
        if not owner.databarConfirm then
            owner.databarConfirm = C.Popover(ctx, owner, { title = title, text = message, onAction = action })
        end
        owner.databarConfirm:Open()
    end
    buildingSection = "style"
    local inherit = stack:Frame(32, Here(function() return OnInstrument() or groupScope ~= nil end))
    local resetAppearance = C.Button(ctx, inherit, "Reset to inherited", stack.width, "secondary", function()
        Edit(function(_, target)
            if not target then return false end
            local cluster = Cluster(target, groupScope)
            local item = selection and Find(target.instances, selection) or cluster
            if item then item.style = {}
            elseif groupScope and target.groups[groupScope] then target.groups[groupScope] = {}
            else return false end
            return true, nil, selection
        end)
    end)
    resetAppearance:SetPoint("TOPLEFT")
    paints[#paints + 1] = function() resetAppearance:SetEnabled(CanWrite()) end
    buildingSection = "layout"
    local function LayoutAction(label, action)
        local holder = stack:Frame(32, Here(OnBar))
        local button
        button = C.Button(ctx, holder, label, stack.width, "secondary", function() action(button) end)
        button:SetPoint("TOPLEFT")
        paints[#paints + 1] = function() button:SetEnabled(CanWrite()) end
    end
    LayoutAction("Duplicate bar", function()
        Edit(function(draft, target)
            local copy = D.Config.CopyBar(draft, target)
            copy.name = copy.name:sub(1, 73) .. " copy"
            draft.bars[#draft.bars + 1] = copy
            return true, copy.id
        end)
    end)
    LayoutAction("Reset bar appearance", function(owner)
        Confirm(owner, "Reset bar appearance?", "This clears the bar defaults. Group and instrument overrides stay in place.", function()
            Edit(function(_, target) target.style = {}; target.terminalStyle, target.centerpieceOrientation, target.railMaterial = nil, nil, nil; return true end)
        end)
    end)
    buildingSection = "style"
    local restoreBarArt = stack:Frame(32, Here(OnBar))
    local restoreArt = C.Button(ctx, restoreBarArt, "Restore artwork defaults", stack.width, "secondary", function()
        Edit(function(_, target)
            for _, key in ipairs({ "backgroundTint", "backgroundOpacity", "topRim", "bottomRim" }) do target.style[key] = nil end
            return true
        end)
    end)
    restoreArt:SetPoint("TOPLEFT")
    paints[#paints + 1] = function() restoreArt:SetEnabled(CanWrite()) end
    local function BarOptions()
        local options = {}
        for _, entry in ipairs(layout and layout.bars or {}) do options[#options + 1] = { value = entry.id, label = entry.name } end
        return options
    end
    barPicker = C.Dropdown(ctx, w, 192, BarOptions, nil, function(id)
        drag.Cancel(); barID, selection, groupScope, inspector = id, nil, nil, "layout"; refresh(); stage:Fit()
    end, { current = function() return barID end, emptyLabel = "Select a bar" })
    U.Place(barPicker, w, 0, 0, 192)
    local add = U.Button(w, "New bar", 202, 0, 96, AddBar, "secondary", 32)
    local deleteConfirm, deleteStamp
    local delete = U.Button(w, "Delete bar", 308, 0, 110, function()
        if not (CanWrite() and barID) then return end
        deleteStamp = Snapshot()
        deleteConfirm:Open()
    end, "secondary", 32)
    deleteConfirm = C.Popover(ctx, delete, {
        title = "Delete selected bar?", text = "Remove this Databar and its instruments. Undo restores the bar.",
        actionLabel = "Delete", destructive = true,
        onAction = function()
            local stamp = deleteStamp
            deleteStamp = nil
            if not stamp or stamp.bar ~= barID or not Same(stamp, Snapshot()) then return end
            Edit(function(draft)
                for index, entry in ipairs(draft.bars) do
                    if entry.id == stamp.bar then
                        table.remove(draft.bars, index)
                        return true
                    end
                end
            end)
        end,
        onCancel = function() deleteStamp = nil end,
    })
    local sizes = Options({ {"current", "Current screen"}, {1920, "1920 × 1080"}, {3440, "3440 × 1440"} })
    local previewPicker = C.Dropdown(ctx, w, 154, sizes, "current", function(value)
        previewSize = value ~= "current" and value or nil
        refresh(); stage:Fit()
    end)
    local mode = C.Dropdown(ctx, w, 154,
        Options({ {"anchored", "Free positioning"}, {"flow", "Sequential"}, {"classic", "Classic groups"} }),
        nil, function(value)
            if not (CanWrite() and bar and value ~= (bar.placement or "classic")) then return end
            Select(nil)
            if value ~= "anchored" then Write("placement", value); return end
            if draftLayout or BeginDraft() then
                Edit(function(_, target)
                    local source = Resolve(target, nil)
                    local free = R.Persist.DeepCopy(target)
                    free.placement = "anchored"
                    local dest = Resolve(free, nil)
                    local vertical = target.orientation == "vertical"
                    return D.Layout.ConvertToFree(target, D.Layout.PlanPlacement(target, source, C.InstrumentStyle),
                        vertical and dest.height or dest.width, vertical and source.top - dest.top or source.left - dest.left)
                end)
            end
        end)
    U.Place(mode, w, 428, 0, 154)
    local draftX, draftY = stackedHeader and 0 or 592, stackedHeader and 38 or 0
    draftButton = U.Button(w, "Edit draft", draftX, draftY, 110, function()
        if BeginDraft() then refresh() end
    end, "secondary", 32)
    applyDraft = U.Button(w, "Apply draft", draftX, draftY, 110, function()
        if not (CanWrite() and draftLayout and draftStart) then return end
        local now = Snapshot()
        if now.saved ~= draftStart.saved or now.ui ~= draftStart.ui or now.profile ~= draftStart.profile then
            R.Print("The live Databars changed. Cancel this draft and start from the current layout.")
            return
        end
        local proposed, initial, seed = draftLayout, draftStart, draftSeed
        local original = Find((D.Config.Normalize(initial.saved) or D.CombatLens()).bars, barID)
        local adjusted = Find(proposed.bars, barID)
        draftLayout, draftStart, draftSeed = nil, nil, nil
        if not Edit(function(saved)
            saved.bars, saved.nextSerial = proposed.bars, proposed.nextSerial
            return true, barID, selection
        end) then
            draftLayout, draftStart, draftSeed = proposed, initial, seed
            refresh()
        elseif original and original.placement ~= "anchored" and adjusted and adjusted.placement == "anchored" then
            appliedConversion = { id = barID, profile = now.profile }
        end
    end, "primary", 32)
    cancelDraft = U.Button(w, "Cancel draft", draftX + 120, draftY, 110, function()
        local initial = draftStart
        draftLayout, draftStart, draftSeed = nil, nil, nil
        if initial then
            barID, selection, groupScope, inspector = initial.bar, initial.instrument, initial.group, initial.inspector
        end
        refresh()
    end, "secondary", 32)
    local liveLabel = U.Text(w, "", "supporting", draftX + 242, draftY + 7, 94)
    local unlock = U.Button(w, "Unlock Mode", width - 132, 0, 132, function() R.Unlock.Open() end, "secondary", 32)
    C.Tooltip(ctx, unlock, { title = "Unlock Mode", text = "Place your bars on the game screen." })
    local toolsX, toolsY, toolsWidth = stage:Chrome(2)
    context = V.ContextBar(w, w, toolsX, toolsY, toolsWidth, 118)
    context:Scope(function()
        local part = Selected()
        return peek and "" or part and Name(part) or groupScope and ScopeName(groupScope) or "Bar layout"
    end)
    local whole = U.Button(w, "Whole bar", 0, 0, 102, function() Select(nil) end, "secondary", 30)
    context:Add(whole, { group = "scope", shown = function() return not peek end, enabled = function() return OnInstrument() or groupScope ~= nil end })
    local function FocusInstrument() return stage:FocusSelection(1.5) end
    local focus = V.ToolButton(ctx, w, "zoomIn", FocusInstrument,
        { text = "Focus", label = "Focus instrument", body = "Bring the selected instrument closer. Choose Fit to see the whole bar." })
    context:Add(focus, { group = "scope", shown = function() return not peek end,
        enabled = function() return stage:Selected() ~= nil and stage.byKey[stage:Selected()] ~= nil end })
    for _, tool in ipairs({ { id = "earlier", direction = -1 }, { id = "later", direction = 1 }, { id = "remove" } }) do
        local id, direction = tool.id, tool.direction
        local button = V.ToolButton(ctx, w, id, function()
            if direction then Shift(selection, direction) else Remove(selection) end
        end, {})
        context:Add(button, { group = "instrument", shown = function() return not peek end,
            enabled = function() return CanWrite() and OnInstrument() end })
    end
    context:Add(previewPicker, { group = "preview", side = "end", width = 154 })
    context.frame:SetFrameLevel(stage.frame:GetFrameLevel() + 80)
    local function Arrange()
        local full = peek or expanded
        library.frame:SetShown(not full); panel:SetShown(not full)
        stage:SetArea(full and 0 or canvasX, full and width or width - canvasX - right - gap)
        context:SetArea(stage:Chrome(2))
        refresh()
    end
    toolbar = V.Toolbar(w, w, width, 0, stage, {
        undo = function() history.Undo(HistoryKey()); refresh() end,
        redo = function() history.Redo(HistoryKey()); refresh() end,
        depth = function()
            local state = history.Sync(HistoryKey())
            if not CanWrite() then return 0, 0 end
            return #state.undo, #state.redo
        end,
        preview = function(on) peek = on; stage:SetEditing(not on); Arrange() end,
        maximize = function(on) expanded = on; Arrange() end,
    })
    function refresh()
        layout = reviewLayout or ReadLayout()
        local bars = layout and layout.bars or {}
        bar = Find(bars, barID) or bars[1]
        barID = bar and bar.id or nil
        if not Selected() then selection = nil end
        barPicker:Refresh()
        barPicker:SetEnabled(#bars > 1)
        add:SetEnabled(CanWrite() and layout ~= nil)
        delete:SetEnabled(CanWrite() and barID ~= nil)
        local drafting = draftLayout ~= nil and not reviewLayout
        liveLabel:SetText(drafting and "Draft editing" or "Live editing")
        mode:SetValue(bar and (bar.placement or "classic"))
        mode:SetEnabled(CanWrite() and bar ~= nil)
        draftButton:SetShown(not drafting)
        draftButton:SetEnabled(CanWrite() and layout ~= nil)
        applyDraft:SetShown(drafting)
        applyDraft:SetEnabled(CanWrite() and draftLayout ~= draftSeed)
        cancelDraft:SetShown(drafting)
        unlock:SetEnabled(not drafting and bar ~= nil and not (InCombatLockdown and InCombatLockdown()))
        previewPicker:SetEnabled(Positioned(bar) and bar.fullWidth == true)
        local selected = Selected()
        title:SetText(selected and Name(selected) or groupScope and ScopeName(groupScope) or bar and bar.name or "No bar selected")
        scope:Refresh()
        tabs:SetValue(inspector)
        scope:SetEnabled(bar ~= nil)
        for _, paint in ipairs(paints) do paint() end
        stack:Layout()
        stage:Select(selection or ClusterKey(groupScope) or (groupScope and "group:" .. groupScope))
        stage:Refresh()
        library:Paint(function(provider)
            local present = false
            for _, part in ipairs(bar and bar.instances or {}) do
                if part.provider == provider then
                    present = true
                    if stage.byKey[part.id] and not stage.byKey[part.id].overflow or peek then return true, "In use. Click or drag to add another.", true end
                end
            end
            return present, present and "Outside the current preview. Click or drag to add another." or nil
        end, selected and selected.provider)
        context:Paint()
        toolbar:Paint()
    end
    w.refreshers[#w.refreshers + 1] = refresh
    local function DisplayChanged()
        if w:IsVisible() then C_Timer.After(0, function() if w:IsVisible() then refresh() end end) end
    end
    R:On("DISPLAY_SIZE_CHANGED", DisplayChanged)
    R:On("UI_SCALE_CHANGED", DisplayChanged)
    w:HookScript("OnHide", function()
        drag.Cancel()
        ctx:ClosePopovers()
        if priorSelection then
            local previous = priorSelection
            priorSelection, reviewLayout = nil, nil
            barID, selection, groupScope = previous.bar, previous.instrument, previous.group
            inspector, previewSize, adaptivePreview = previous.inspector, previous.previewSize, previous.adaptivePreview
            previewPicker:SetValue(previewSize or "current")
            if previous.expanded ~= (expanded == true) then toolbar:SetMaximized(previous.expanded) end
            if previous.peek ~= (peek == true) then toolbar:SetPreview(previous.peek) end
        end
    end)
    local function ReviewBar()
        drag.Cancel()
        priorSelection = priorSelection or { bar = barID, instrument = selection,
            peek = peek == true, expanded = expanded == true, group = groupScope, inspector = inspector,
            previewSize = previewSize, adaptivePreview = adaptivePreview }
        if peek then toolbar:SetPreview(false) end
        if expanded then toolbar:SetMaximized(false) end
        reviewLayout = D.CombatLens()
        stack:Top()
        barID = reviewLayout.bars[1].id
        Select(nil)
        stage:Fit()
    end
    function w.DatabarConversion()
        return appliedConversion and appliedConversion.profile == R.Profiles.Current() and appliedConversion.id or nil
    end
    function w.DatabarPlacementMeasurements()
        return view:AnchorMeasurements()
    end
    w.review.databarStage = function() return stage, library end
    w.review.livePlacement = function(id)
        if draftLayout or not layout or not Find(layout.bars, id) then return false end
        priorSelection = { bar = barID, instrument = selection, peek = peek == true, expanded = expanded == true,
            group = groupScope, inspector = inspector, previewSize = previewSize }
        if peek then toolbar:SetPreview(false) end
        previewSize, barID = nil, id
        previewPicker:SetValue("current")
        Select(nil)
        stage:Fit()
        return true
    end
    w.review.selectWholeBar = function() ReviewBar(); return true end
    w.review.adaptiveContext = function(mode)
        ReviewBar()
        for index, node in ipairs(bar.instances) do
            if node.provider == "zone" and node.group == "center" then
                local adaptive = R.Persist.DeepCopy(node)
                adaptive.provider, adaptive.dungeon, adaptive.coordinates = "adaptive_centerpiece", nil, nil
                bar.instances[index] = adaptive
                adaptivePreview = mode
                Select(node.id, "content")
                stack:Reveal(previewField)
                return true
            end
        end
        return false
    end
    w.review.positionedLayout = function(size)
        local review = R.TestLab and R.TestLab.DatabarReview
        if not (review and review.LayoutFixtures) then return false end
        ReviewBar()
        reviewLayout.bars[1] = review.LayoutFixtures()[3][2]
        barID = reviewLayout.bars[1].id
        previewSize = size or 1920
        previewPicker:SetValue(previewSize)
        Select("instrument-91")
        inspector = "layout"
        refresh()
        stage:Fit()
        return view:Geometry().nodes[selection] ~= nil
    end
    w.review.positionedCluster = function()
        if not w.review.positionedLayout() then return false end
        Select(ClusterKey(1))
        return groupScope == 1 and stage:Selected() == ClusterKey(1)
    end
    w.review.multiInstrumentCenter = function()
        ReviewBar()
        local clock = NewInstrument("server_clock", "instrument-21")
        D.Config.PlaceInstrument(bar, clock, "center")
        bar.groups.center.textColor = { .83, .9, .72 }
        groupScope, inspector = "center", "style"
        refresh()
        stack:Top()
        return stage.byKey[clock.id] ~= nil and view:Geometry().shells[1].kind == "connected"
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
