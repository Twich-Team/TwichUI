-- The Action Bars workspace: button trims, arrangements and the bar designer. Every
-- picture is the gameplay renderer (actionbars/Look.lua) on cells of its own: nothing here can cast, bind or move an action.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U = S.Components

local function Write(change)
    if S.reviewPrivacy or not R.Profiles.Available() then return end
    change()
    S.Refresh()
end

-- A sample bar on a surface, scaled down to fit, never up.
local function Mini(parent, id, overrides, isolated)
    local holder = CreateFrame("Frame", nil, parent)
    local sample = R.ActionBarLook.Sample(holder, id, true)
    function holder.Draw(width, height, scene, proposed, anonymize)
        local A = R.ActionBars
        local v = proposed or A.Trim(id, A.Values(id))
        for key, value in pairs(overrides or {}) do v[key] = value end
        local w, h = sample:Update(v, scene, (isolated or anonymize) and { isolated = true, variant = R.ActionBarLook.DefaultSocketVariant } or { realKeys = true })
        holder:SetSize(w, h)
        holder:SetScale(math.min(1, width / w, height / h))
    end
    return holder
end

---------------------------------------------------------------------------
-- Overview: ready-made the button trims and arrangements
---------------------------------------------------------------------------
-- Fit the actual planned button groups into one miniature, retaining their
-- relative positions and widths. All cells use the production socket renderer.
local function Map(parent, width, height, miniature)
    local screen = U.Panel(parent, 0, 0, width, height, "worked_iron")
    local samples = {}
    return screen, function(bars, scene)
        local left, right, bottom, top = math.huge, -math.huge, math.huge, -math.huge
        for _, bar in ipairs(bars) do
            left, right = math.min(left, bar.x - bar.width / 2), math.max(right, bar.x + bar.width / 2)
            bottom, top = math.min(bottom, bar.y - bar.height / 2), math.max(top, bar.y + bar.height / 2)
        end
        local scale = math.min(1, (width - 18) / math.max(1, right - left), (height - 16) / math.max(1, top - bottom))
        local shown = {}
        for _, bar in ipairs(bars) do
            shown[bar.id] = true
            local mini = samples[bar.id]
            if not mini then mini = Mini(screen, bar.id, nil, miniature); samples[bar.id] = mini end
            local values = bar.values
            if miniature then
                values.plate = "none"
                values.keyShow, values.countShow, values.nameShow = false, false, false
            end
            mini.Draw(bar.width * scale, bar.height * scale, scene, values, S.reviewPrivacy)
            mini:ClearAllPoints()
            mini:SetPoint("CENTER", screen, "CENTER",
                (bar.x - (left + right) / 2) * scale / mini:GetScale(), (bar.y - (top + bottom) / 2) * scale / mini:GetScale())
            mini:Show()
        end
        for id, mini in pairs(samples) do if not shown[id] then mini:Hide() end end
    end
end

local function Tiles(parent, y, width, tall, across, list, inUse, choose, draw)
    local each, cards = math.floor((width - 12 * (across - 1)) / across), {}
    for i, entry in ipairs(list) do
        local column, row = (i - 1) % across, math.floor((i - 1) / across)
        local tile = U.Card(parent, column * (each + 12), y + row * (tall + 10), each, tall,
            function() choose(entry.id, entry) end, function() return inUse() == entry.id end)
        local title = U.Text(tile, entry.name, "sectionTitle", 14, 12, each - 48)
        title:SetMaxLines(1)
        local description = U.Text(tile, entry.note, "supporting", 14, 40, each - 28)
        description:SetMaxLines(3)
        R.Interact.Tip(tile, entry.name, entry.note)
        draw(tile, entry, each)
        cards[entry.id] = tile
    end
    return y + math.ceil(#list / across) * (tall + 10), cards
end

local function Overview(parent, width, w)
    local A = R.ActionBars
    U.Section(parent, "Look", 0, 0, width)
    U.Text(parent, "The trim around every button. A bar with a trim of its own in the Bar Designer keeps it.", "supporting", 0, 28, width)
    local function ApplyStyle(id) Write(function() A.ApplyStyle(id) end) end
    local applied = U.Text(parent, "", "supporting", 0, 215, width)
    local chosenStyle, chosenPlan, pending
    local function Find(list, id)
        for _, entry in ipairs(list) do if id == entry.id then return entry end end
    end
    w.arrangementReview = function()
        return Find(A.ARRANGEMENTS, chosenPlan or pending), Find(A.STYLES, chosenStyle)
    end
    U.OnRefresh(w, function()
        local style = Find(A.STYLES, A.StyleInUse())
        local name = style and style.name or "Custom"
        local _, reviewStyle = w.arrangementReview()
        applied:SetText(reviewStyle and reviewStyle ~= style and ("Reviewing " .. reviewStyle.name .. " · Applied " .. name)
            or "Applied shared material · " .. name)
    end)
    local y = Tiles(parent, 52, width, 152, 3, A.STYLES, function() return chosenStyle or A.StyleInUse() end, ApplyStyle, function(tile, style, each)
        local values = { buttons = 3, perLine = 3, spacing = 8, size = 60, opacity = 100, plate = "none" }
        for key, value in pairs(style.values) do values[key] = value end
        local mini = Mini(tile, "bar1", values, true)
        mini:SetPoint("BOTTOM", 0, 14)
        U.OnRefresh(w, function() mini.Draw(each - 28, 62) end)
    end)
    y = y + 34
    U.Section(parent, "Arrangement", 0, y, width)
    local undo = U.Button(parent, "Undo arrangement", width - 168, y - 1, 168, function()
        if A.CanUndoArrangement() then
            Write(function()
                local ok, why = R.LayoutStudio.Undo()
                if not ok then R.Print(why == "combat" and "Undo the arrangement outside combat." or "Finish editing the layout before undoing.") end
            end)
        end
    end)
    U.OnRefresh(w, function() undo:SetEnabled(A.CanUndoArrangement()) end)
    U.Text(parent, "Choose a preview to review its bar positions before applying.", "supporting", 0, y + 28, width)
    local arrangementStatus = U.Text(parent, "", "supporting", 0, y + 52, width)
    local function Arrange(id, plan)
        if S.reviewPrivacy then return end
        pending = id; S.Refresh()
        local bars = A.ArrangementPreview(plan)
        local text = ("Apply %s and place %d action %s as shown? You can restore the previous arrangement with Undo."):format(
            plan.name, #bars, #bars == 1 and "bar" or "bars")
        U.Confirm(w, text, function()
            pending = nil
            Write(function()
                local ok, why = A.Arrange(id)
                if not ok then R.Print(why == "combat" and "Apply the arrangement outside combat." or "Finish editing the layout before applying an arrangement.") end
            end)
        end, { title = plan.name, accept = "Apply", cancelOnDismiss = true, onCancel = function() pending = nil; S.Refresh() end })
    end
    U.OnRefresh(w, function()
        local id = chosenPlan or pending
        local current = Find(A.ARRANGEMENTS, A.ArrangementInUse())
        local appliedPlan = current and current.name or "Custom"
        local plan = Find(A.ARRANGEMENTS, id)
        arrangementStatus:SetText(plan and ("Reviewing " .. plan.name .. " · Applied " .. appliedPlan)
            or "Applied arrangement · " .. appliedPlan)
    end)
    local cards
    y, cards = Tiles(parent, y + 76, width, 164, 3, A.ARRANGEMENTS, function() return chosenPlan or pending or A.ArrangementInUse() end, Arrange, function(tile, plan)
        local screen, draw = Map(tile, math.min(224, tile:GetWidth() - 24), 66, true)
        screen:ClearAllPoints(); screen:SetPoint("BOTTOM", 0, 12)
        U.OnRefresh(w, function() draw(A.ArrangementPreview(plan), "idle") end)
    end)
    w.review.barOverview = function(style, plan)
        if not S.reviewPrivacy or not R.TestLab then return false end
        chosenStyle, chosenPlan = style, plan
        S.Refresh()
        if cards[plan] then S.Reveal(cards[plan]) end
        return true
    end
    parent:HookScript("OnHide", function() chosenStyle, chosenPlan, pending = nil, nil, nil end)
    return y
end

local function Beside(parent, width, height, w)
    local A = R.ActionBars
    U.Section(parent, "Arrangement preview", 0, 0, width)
    local status = U.Text(parent, "", "supporting", 0, 31, width)
    local surface, draw = Map(parent, width, 250, false)
    local scene = "idle"
    U.Place(surface, parent, 0, 75)
    local function Draw()
        local plan, style = w.arrangementReview()
        local bars = plan and A.ArrangementPreview(plan) or {}
        if not plan then
            for i = 1, 10 do
                local id = "bar" .. i
                if A.Shown(id) then
                    local x, y = A.Position(id)
                    local values = A.Values(id)
                    local wide, high = A.Footprint(values)
                    bars[#bars + 1] = { id = id, x = x, y = y, width = wide, height = high, values = values }
                end
            end
        end
        if style then
            for _, bar in ipairs(bars) do
                for key, value in pairs(style.values) do
                    if A.Own(bar.id, key) == nil then bar.values[key] = value end
                end
            end
        end
        status:SetText((plan and ("Reviewing " .. plan.name) or "Applied arrangement")
            .. (style and style.id ~= A.StyleInUse() and (" · " .. style.name .. " material preview") or ""))
        draw(bars, scene)
        if S.reviewPrivacy then
            w.arrangementEvidence = { bars = #bars, arrangement = plan and plan.id or "applied", material = style and style.id }
        end
    end
    local choices = {}
    for i, entry in ipairs(R.ActionBarLook.SCENES) do choices[i] = { value = entry[1], label = entry[2] } end
    local pick = C.Dropdown(w.ctx, parent, width, choices, scene, function(value) scene = value; Draw() end)
    U.Place(pick, parent, 0, 339)
    w.review.barScene = function(value) scene = value; pick:SetValue(value); Draw(); return true end
    U.OnRefresh(w, Draw)
end

---------------------------------------------------------------------------
-- Bar designer
---------------------------------------------------------------------------
local NAMES = { icon = "Buttons", cooldown = "Cooldowns", proc = "Procs", key = "Key", count = "Count", name = "Macro name", background = "Behind the bar" }
-- what a word processor keeps in its toolbar; the rest stays beside the canvas
local TOOL = { font = "text", outline = "text" }
for _, label in ipairs({ "key", "count", "name" }) do TOOL[label .. "Font"], TOOL[label .. "Outline"] = "text", "text" end
local QUICK = { "size", "spacing" }

function S.CombatBuilders.actionBars(pane, height)
    local A, Page, L = R.ActionBars, R.ActionBarSettings, R.ActionBarLook
    local scene = "idle"
    local socket = R.DesignTheme.Asset("Gameplay/icon_socket_antique_brass")
    local items, enabled = { { A.SHARED, "Shared look", socket, "Shared look" } }, {}
    for _, bar in ipairs(A.BARS) do
        items[#items + 1] = { bar.id, bar.name, L.First(bar.id) or socket, bar.name }
        enabled["enabled:" .. bar.id] = { GetValue = function() return A.Get(bar.id, "enabled") end,
            SetValue = function(_, value) A.Set(bar.id, "enabled", value) end }
    end
    local function Shared() return Page.bar == A.SHARED end
    local RefreshFooter, test, testIndex
    pane.setScene = function(key) scene = key end   -- for captures
    local quick = {}
    for i, key in ipairs(QUICK) do quick[i] = { Page.Id(key), key == "size" and "Size" or "Space" } end
    S.VisualEditor(pane, {
        page = "actionBars", name = "Action bars", whole = "Whole bar", height = height - 62, single = true, values = enabled,
        margins = { 60, 60 }, maxFit = 2, keepTools = true, collapseHeadings = true, toolTitles = { text = "Font" },
        include = function(row) return Page.objects[row.id] ~= nil end,
        classify = function(row) return Page.objects[row.id] end,
        headings = function(row) return Page.headings[row.id] end,
        origin = function(row)
            local key = Page.keys[row.id]
            if key and A.SETTINGS[key] and A.SETTINGS[key].shared and not Shared() then
                return A.Own(Page.bar, key) ~= nil and "Bar override · replaces the shared value." or "Inherited · uses the shared value."
            end
        end,
        inspectorNote = function()
            if Shared() then return "Shared style · applies to bars that inherit it." end
            local own = A.Overrides(Page.bar)
            if own == 0 then return "Inherited shared style" end
            return (own == 1 and "1 bar override" or own .. " bar overrides") .. " · other style values are inherited."
        end,
        tool = function(row) return TOOL[Page.keys[row.id]] or false end,
        objectName = function(key)
            if key == "whole" then return Shared() and "Shared look" or A.byId[Page.bar].name end
            return NAMES[key]
        end,
        surfaceNote = "Drawn behind every button of the bar.",
        partNote = "These settings apply to every button of the bar.",
        parts = { { "icon", "Buttons" }, { "cooldown", "Cooldowns" }, { "proc", "Procs" }, { "key", "Key" }, { "count", "Count" }, { "name", "Macro name" } },
        quick = { whole = quick },
        onSelect = function(part, element)
            local index = part and tonumber(part:match(":(%d+)$"))
            if test and (index ~= testIndex or element and element ~= Page.bar) then test:CloseHighlightTest() end
            testIndex = index
            if element ~= nil then Page.bar = element end
            if RefreshFooter then RefreshFooter() end
        end,
        scenarios = { list = L.SCENES, get = function() return scene end, set = function(key) scene = key end },
        elements = {
            title = "Bars", intro = "Click a bar to edit it.", used = "In use. Click to edit it.", items = items,
            addLabel = "Turn on", removeLabel = "Turn off",
            name = function(id) return id == A.SHARED and "Shared look" or A.byId[id].name end,
            object = function() return "whole" end,
            current = function() return Page.bar end,
            state = function(id)
                if id == A.SHARED then return true, "Every bar uses this look, except where a bar has its own.", true end
                if not A.Shown(id) then return false, "Off. Click to turn it on.", false end
                local own = A.Overrides(id)
                local note = own == 0 and "Uses the shared look." or own == 1 and "Has 1 look setting of its own." or ("Has " .. own .. " look settings of its own.")
                if A.byId[id].kind == "stance" then note = "For stances, forms and auras. " .. note end
                if A.byId[id].kind == "pet" then note = "Shown while you have a pet. " .. note end
                return true, note, true
            end,
            add = function(id) A.Set(id, "enabled", "on") end,
            remove = function(id) A.Set(id, "enabled", "off") end,
            removable = function(id) return id ~= A.SHARED and id ~= "bar1" end,
        },
        render = function(box)
            local sample = L.Sample(box, "bar1", true)
            return { update = function()
                local id = Shared() and "bar1" or Page.bar
                -- the shared look on a bar of plain shape, so nothing a bar has of its own is mistaken for it
                local v = A.Values(Page.bar)
                sample:SetBar(id)
                local w, h = sample:Update(v, scene)
                local parts = {}
                for n = 1, v.buttons do
                    local x, y = A.Cell(n, v)
                    local cell = sample.cells[n]
                    local cooling = cell.cooldown:IsShown()
                    parts[#parts + 1] = { key = "button:" .. n, object = cooling and "cooldown" or "icon",
                        title = cooling and "Cooldowns" or "Buttons", x = x, y = -y, w = v.size, h = v.size }
                    -- the labels are small: each is a part on the first buttons that show one
                    for _, label in ipairs({ { "key", cell.HotKey }, { "count", cell.Count }, { "name", cell.Name } }) do
                        local region = label[2]
                        if region:IsShown() and (region:GetText() or "") ~= "" then
                            local corner = v[label[1] .. "Corner"]
                            local tall = math.max(10, region:GetStringHeight() or 10)
                            local wide = math.min(v.size, math.max(10, region:GetStringWidth() or 10))
                            local px = corner:find("LEFT") and 3 or corner:find("RIGHT") and v.size - wide - 3 or (v.size - wide) / 2
                            local py = corner:find("TOP") and 3 or corner:find("BOTTOM") and v.size - tall - 3 or (v.size - tall) / 2
                            parts[#parts + 1] = { key = label[1] .. ":" .. n, object = label[1], title = NAMES[label[1]], level = 16,
                                x = x + px, y = -y + py, w = wide, h = tall }
                        end
                    end
                end
                return w, h, parts
            end }
        end,
    })
    -- going back to the shared look is one click, offered only for a bar that has left it
    local back = U.Button(pane, "Use the shared look", 208, height + 32, 190, function()
        Write(function() A.UseShared(Page.bar) end)
    end, "secondary", 28)
    -- what one reset takes with it is said on the button: this bar, or the look they share
    local reset = U.Button(pane, "", 406, height + 32, 220, function()
        local id = Page.bar
        local text = Shared() and "Put the look every bar shares back to how it shipped? A bar's own look, its shape and your keys stay."
            or ("Put the look and shape of %s back to how they shipped? Its place, your spells and keys stay."):format(A.byId[id].name)
        R.Interact.Confirm("TWICHUI_ACTION_BAR_RESET", text, function() Write(function() A.Reset(id) end) end, { accept = "Reset" })
    end, "secondary", 28)
    if C.HighlightTestButton then
        test = C.HighlightTestButton(pane.ctx, pane, 154, function()
            return R.ActionBarEffects.Style(A.Values(Page.bar)),
                { bar = not Shared() and Page.bar or nil, index = not Shared() and testIndex or nil }
        end)
        U.Place(test, pane, 638, height + 32)
    end
    RefreshFooter = function()
        if test then test:SetEnabled(not S.reviewPrivacy and not InCombatLockdown()) end
        back:SetShown(not Shared() and A.Overrides(Page.bar) > 0)
        reset:SetLabel(Shared() and "Reset the shared look" or "Reset this bar")
    end
    U.OnRefresh(pane, RefreshFooter)
    RefreshFooter()

    local priorBar
    pane:HookScript("OnHide", function()
        if priorBar then Page.bar, priorBar = priorBar, nil end
    end)
    pane.review.barDesigner = function(id, part)
        if not S.reviewPrivacy or not R.TestLab then return false end
        if id ~= A.SHARED and not A.byId[id] then return false end
        priorBar = priorBar or Page.bar
        if not pane.review.selectElement(id) then return false end
        if part and not pane.review.selectPart(part) then return false end
        local expected = id == A.SHARED and "Reset the shared look" or "Reset this bar"
        return Page.bar == id and reset.text:GetText() == expected
    end
end

S.Register("actionBars", function(w)
    local Page = R.ActionBarSettings
    U.CombatWorkspace(w, {
        previewTitle = "", previewWidth = 390, height = 716, preview = Beside,
        tabs = {
            { key = "overview", label = "Overview", build = Overview, buildFirst = true, groups = {
                { title = "Position, keys and reset", rows = { Page.move, Page.bind, Page.adopt, Page.reset } },
            } },
            { key = "appearance", label = "Bar Designer", canvas = S.CombatDesign("actionBars", w) },
            { key = "spellcraft", label = "Spellcraft", full = true, build = S.SpellcraftWorkshop },
        },
    })
end)
