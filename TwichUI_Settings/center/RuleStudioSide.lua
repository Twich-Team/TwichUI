-- Rule Studio's right column: test the rule against made-up situations, or edit the selected condition.
--
-- The feature's engine decides; this only chooses its inputs and shows its answers.
--   scenario = {
--     inputs(view) -> {{key,label,choices={{value,label},...}},...}   one per independent fact the rule asks about
--     run(view,picks) -> {result="success"|"failure"|"unknown", words, why,
--                         path = {{depth,group,state,text,detail,input=key,paint(framedIcon)},...},
--                         visible = {state,words}}                     would the game actually show it right now
--     now(view) -> the same, from what the game says at this moment (read only; optional)
--     nowLabel, live=false  what "now" is called, and false when it is read on demand instead of once a second
--     extra(parent,width,changed) -> frame   a control shown with "now", such as the item to read (optional)
--   }                                                                  picks: {[input key]=choice value}
--   preview = {surface(parent) -> frame, draw(surface,view,maxW,maxH), screen() (optional on-screen sample),
--              height = room for the sample (112 when left out)}
-- A simulation only reads: it never plays a sound, shows the real thing or writes anything.
local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U = S.Components
local E, RS = U.RuleEditor, U.RuleStudio

local PRESETS = {
    { value = "now", label = "Right now in game" },
    { value = "first", label = "Typical situation" },
    { value = "success", label = "Everything met" },
    { value = "failure", label = "Nothing met" },
    { value = "unknown", label = "Game has not said yet" },
    { value = "custom", label = "My own choices" },
}

-- Picks that give as many conditions as possible the wanted answer, by asking the engine choice by choice.
function RS.Preset(scenario, view, wanted)
    local picks = {}
    if wanted == "first" or wanted == "now" then return picks end
    for _, input in ipairs(scenario.inputs(view)) do
        local best, most = nil, 0
        for _, choice in ipairs(input.choices) do
            picks[input.key] = choice.value
            local n = 0
            for _, node in ipairs(scenario.run(view, picks).path) do
                if not node.group and node.state == wanted then n = n + 1 end
            end
            if n > most then best, most = choice.value, n end
        end
        picks[input.key] = best
    end
    return picks
end

local function TestPanel(studio, parent, width, height)
    local a = studio.a
    local ctx = E.Context(parent)
    local f = C.Frame(ctx, "Frame", parent)
    f:SetSize(width, height)
    local identity
    -- "Right now" is looked at once a second while it is on screen, and redrawn only when an answer changes.
    local ticker, seen
    local function Signature(out)
        local parts = {}
        for _, node in ipairs(out and out.path or {}) do
            parts[#parts + 1] = tostring(node.state) .. (tostring(node.observed or ""):gsub("%d+", ""))
        end
        return table.concat(parts, "|")
    end
    local function Unwatch() if ticker then ticker:Cancel(); ticker = nil end end
    local function Watch(out)
        seen = Signature(out)
        if studio.preset ~= "now" or a.scenario.live == false or not parent:IsVisible() then Unwatch(); return end
        if ticker or not (C_Timer and C_Timer.NewTicker) then return end
        ticker = C_Timer.NewTicker(1, function()
            if studio.preset ~= "now" or not parent:IsVisible() then Unwatch()
            elseif Signature(studio:Trial()) ~= seen then studio:Changed() end
        end)
    end
    parent:HookScript("OnHide", Unwatch)
    parent:HookScript("OnShow", function() if studio.preset == "now" and studio:View() then studio:Changed() end end)
    local scroll, content = C.Scroll(ctx, f)
    U.Place(scroll, f, 0, 0, width - 8, height)
    local w = width - 14
    content:SetWidth(w)
    local heading = U.Text(content, "Test scenario", "heading", 0, 8, w)
    heading:SetTextColor(ctx:Color("accentText"))
    local presets = {}
    for _, preset in ipairs(PRESETS) do
        if preset.value ~= "now" then presets[#presets + 1] = preset
        elseif a.scenario.now then presets[#presets + 1] = { value = "now", label = a.scenario.nowLabel or preset.label } end
    end
    local presetPick = U.Place(C.Dropdown(ctx, content, w, presets, "first", function(value)
        studio.preset = value
        if value ~= "custom" and value ~= "now" then studio.picks = RS.Preset(a.scenario, studio:View(), value) end
        studio:Changed()
    end, { height = 40 }), content, 0, 46, w, 40)
    C.Tooltip(ctx, presetPick, { title = "Made-up situations", text = "Try the rule without waiting for it to happen. Set each part of the situation below, or take it as it is right now in game; the rule lights up the path it takes. Nothing is sent to the game and nothing is saved." })
    local pool = RS.Pool()
    local extra = a.scenario.extra and a.scenario.extra(content, w, function() studio:Changed() end)
    local well, surface
    if a.preview then
        well = C.Panel(ctx, content, true); well:SetClipsChildren(true)   -- the TwichUI window frame, corners and all
        surface = a.preview.surface(well); surface:SetPoint("CENTER")
    end
    local verdict = C.Frame(ctx, "Frame", content); verdict:SetHeight(26); verdict:EnableMouse(true)
    local verdictIcon = C.StatusIcon(ctx, verdict, "unknown", 20)
    local verdictWords = U.Text(verdict, "", "heading", 0, 2, w)
    local why, detail = nil, nil
    C.Tooltip(ctx, verdict, { title = function() return verdictWords:GetText() end, text = function() return why end })
    local note = U.Text(content, "", "caption", 0, 0, w); note:SetJustifyH("CENTER")

    local situation = U.Text(content, "The situation", "controlLabel", 0, 0, w)
    situation:SetTextColor(ctx:Color("supportText"))
    -- One part of the made-up situation: what it is, and a choice taken from the condition's own definition.
    local function Fact()
        return pool.Take("fact", function()
            local p = C.Frame(ctx, "Frame", content); p:SetSize(w, 68); p:EnableMouse(true)
            p.icon = RS.FramedIcon(ctx, p, 24); p.icon:SetPoint("TOPLEFT", 0, -1)
            p.text = U.Text(p, "", "supporting", 32, 0, w - 32); p.text:SetHeight(26)
            p.text:SetMaxLines(2); p.text:SetJustifyV("MIDDLE")
            p.pick = U.Place(C.Dropdown(ctx, p, w, function() return p.choices or {} end, nil, function(value)
                studio.picks[p.key] = value; studio.preset = "custom"; studio:Changed()
            end, { height = 32, searchable = true, current = function() return p.chosen end }), p, 0, 30, w, 32)
            p.said = U.Text(p, "", "controlLabel", 32, 32, w - 32); p.said:SetHeight(30)
            p.said:SetMaxLines(2); p.said:SetJustifyV("MIDDLE")
            C.Tooltip(ctx, p, { title = function() return p.text:GetText() end, text = function() return p.detail end })
            return p
        end)
    end

    function f:Refresh()
        local view = studio:View()
        if not view then self:Hide(); return end
        local id = a.identity and a.identity() or view.id
        studio:Sync()
        if id ~= identity then identity = id; scroll:SetVerticalScroll(0) end
        local picks, preset = studio.picks, studio.preset
        local inputs = a.scenario.inputs(view)
        presetPick:SetValue(preset)
        local out = studio:Trial()
        studio.result = out.result
        pool.Begin()
        local y = 100
        local now = preset == "now" and a.scenario.now ~= nil
        if extra then
            extra:SetShown(now)
            if now then U.Place(extra, content, 0, y, w, extra:GetHeight()); y = y + extra:GetHeight() + 12 end
        end
        situation:SetText(now and "What the game says now" or "The situation")
        U.Place(situation, content, 0, y, w)
        situation:SetShown(#inputs > 0)
        y = y + (#inputs > 0 and 24 or 0)
        for _, input in ipairs(inputs) do
            local fact = Fact()
            local chosen = input.choices[1]
            for _, choice in ipairs(input.choices) do if choice.value == picks[input.key] then chosen = choice end end
            local node
            for _, n in ipairs(out.path) do if n.input == input.key then node = n; break end end
            fact.key, fact.choices, fact.chosen = input.key, input.choices, chosen and chosen.value
            fact.detail = node and node.detail
            fact.icon:SetShown(node ~= nil and node.paint ~= nil)
            if node and node.paint then node.paint(fact.icon) end
            fact.text:SetText(input.label or node and node.text or "Condition")
            fact.pick:SetShown(not now); fact.said:SetShown(now)
            if now then
                fact.said:SetText(node and (node.observed or node.state == "unknown" and "The game has not said" or node.detail) or "")
                fact.said:SetTextColor(ctx:Color(node and node.state == "unknown" and "warning" or "bodyText"))
            else
                fact.pick:SetValue(fact.chosen)
                fact.pick:SetLabel(chosen and chosen.label or "")
            end
            U.Place(fact, content, 0, y, w, 68)
            y = y + 70
        end
        y = y + 16
        if surface then
            local tall = a.preview.height or 112
            U.Place(well, content, 0, y, w, tall)
            a.preview.draw(surface, view, w - 48, tall - 44)
            y = y + tall + 14
        end
        why = out.why
        verdictWords:SetText(out.words)
        local tone = out.result == "success" and "success" or out.result == "failure" and "error" or "warning"
        verdictWords:SetTextColor(ctx:Color(tone)); verdictIcon:SetStatus(out.result)
        local textW = math.min(w - 30, C.TextWidth(verdictWords))
        U.Place(verdict, content, 0, y, w, 26)
        local left = math.floor((w - textW - 28) / 2)
        verdictIcon:ClearAllPoints(); verdictIcon:SetPoint("LEFT", verdict, "LEFT", left, 0)
        U.Place(verdictWords, verdict, left + 28, 2, textW + 4)
        y = y + 32
        -- say more only when the game would disagree with the rule, or nothing can be decided
        local words = out.visible and out.visible.state ~= out.result and out.visible.words
            or out.result ~= "success" and out.why or ""
        note:SetText(words); note:SetShown(words ~= "")
        note:SetTextColor(ctx:Color("supportText"))
        U.Place(note, content, 0, y, w)
        if words ~= "" then y = y + note:GetStringHeight() + 6 end
        pool.Finish()
        content:SetHeight(y + 4)
        Watch(out)
        scroll:RefreshLayout()
    end
    function f:Choose(nextPreset)
        studio:Sync()
        studio.preset = nextPreset
        studio.picks = RS.Preset(a.scenario, studio:View(), nextPreset)
        studio:Changed()
    end
    return f
end

-- The column: the test scenario, or while something is selected the inspector for it.
function RS.Side(studio, parent, width, height)
    local a = studio.a
    local ctx = E.Context(parent)
    local f = C.Frame(ctx, "Frame", parent)
    f:SetSize(width, height)
    -- a rule with nothing to make up (one aura, one event) has no test: its one condition is always open
    local test = a.scenario and U.Place(TestPanel(studio, f, width, height), f, 0, 0, width, height)
    local inspector = U.Place(C.Frame(ctx, "Frame", f), f, 0, 0, width, height)
    local heading = U.Text(inspector, "Condition", "heading", 0, 8, width - 90)
    heading:SetTextColor(ctx:Color("accentText"))
    local done = U.Button(inspector, "Done", width - 78, 2, 70, function() studio:Select(nil) end, "secondary", 30)
    done:SetShown(a.scenario ~= nil)
    local groupHint = U.Text(inspector, "A group. Choose ALL or ANY on its top edge, and use the buttons above to move or remove it.", "body", 0, 50, width - 8)
    -- the field editor of the shared condition editor, pointed at the selection
    local adapter = setmetatable({ inspector = function() return studio.selected end, hostHistory = true }, { __index = a })
    adapter.addGroup = false
    local fields = U.Place(E.Conditions(inspector, width, height - 94, adapter), inspector, 0, 44, width, height - 94)
    local excludeRow = C.Frame(ctx, "Frame", inspector)
    U.Place(excludeRow, inspector, 0, height - 44, width - 8, 40)
    local divider = C.Divider(ctx, excludeRow); divider:SetPoint("TOPLEFT"); divider:SetPoint("TOPRIGHT"); divider:SetHeight(1)
    U.Text(excludeRow, "Exclude (unless)", "body", 2, 13, width - 80)
    local exclude = U.Place(E.Switch(excludeRow, ctx, function() studio:Run("exclude") end,
        { on = "Excluded", off = "Required", text = "Excluded: the rule wants this condition to be false." }),
        excludeRow, width - E.SWITCH_W - 12, 10, E.SWITCH_W, E.SWITCH_H)
    function f:Refresh()
        studio:Sync()
        if not test and not studio.selected then
            local view = studio:View()
            studio.selected = view and view.leaves[1] and view.leaves[1].path or nil
        end
        local node = studio:Node(studio.selected)
        if test then test:SetShown(node == nil and studio:View() ~= nil) end
        inspector:SetShown(node ~= nil)
        -- the result is still kept current while a condition is edited
        if test then test:Refresh() end
        if not node then return end
        heading:SetText(node.group and "Group" or "Condition")
        groupHint:SetShown(node.group == true)
        fields:SetShown(not node.group)
        if not node.group then fields:Refresh() end
        local on = not node.group and a.exclude and a.exclude.get(node)
        excludeRow:SetShown(type(on) == "boolean")
        if type(on) == "boolean" then exclude:SetValue(on); exclude:SetEnabled(studio:Editable()) end
    end
    function f:Test() return test end
    function f:OpenPicker() return fields:OpenPicker() end
    return f
end

---------------------------------------------------------------------------
-- A whole rule page: rules on the left, the rule in the middle, testing on the right
---------------------------------------------------------------------------
-- Takes the same description as E.Workspace (RuleEditor.lua), so a feature moves to Rule Studio without restating
-- its rules. a.conditions is the adapter above; without a.conditions.scenario the right column only inspects, and
-- shows the first condition until another is chosen.
local SHELF_W, INSPECT_W, BODY_Y = 232, 312, 108

function RS.Workspace(parent, width, height, w, a)
    local ctx = w.ctx
    local f = C.Frame(ctx, "Frame", parent); f:SetSize(width, height)
    local adapter = a.conditions
    adapter.canEdit = adapter.canEdit or a.header.canEdit
    local x = SHELF_W + 12
    local edW = width - x - INSPECT_W - 14
    local bodyH = height - BODY_Y - 42
    local shelf, palette, list, header, composition, history, toolbar, side
    local left, mode = "library", "conditions"
    local studio = RS.New(adapter, function() w:Refresh() end)

    local createMenu
    local create = { label = a.shelf.create.label:gsub("^%+%s*", "+  "), click = function()
        if createMenu then createMenu:OpenMenu() else a.shelf.create.click() end
    end }
    local function Item(id)
        local items = a.shelf.items()
        for i, item in ipairs(items) do if item.id == id then return item, i, #items end end
    end
    shelf = U.Place(RS.Library(f, SHELF_W, height, {
        title = a.shelf.title, items = a.shelf.items, create = create, empty = a.shelf.empty, search = true,
        select = a.shelf.select,
        details = a.shelf.details or a.shelf.toggle ~= nil, move = a.shelf.move, canMove = a.shelf.canMove,
        toggle = a.shelf.toggle, filter = a.shelf.filter ~= false,
        menu = function(id)
            local out = a.shelf.menu and a.shelf.menu(id) or {}
            local item, at, count = Item(id)
            if item and a.shelf.toggle then
                table.insert(out, 1, { label = item.enabled and "Turn off" or "Turn on", disabled = item.locked == true,
                    action = function() a.shelf.toggle(id, not item.enabled) end })
            end
            if item and a.shelf.move then
                local can = not a.shelf.canMove or a.shelf.canMove() == true
                out[#out + 1] = { label = "Move earlier", disabled = not can or at <= 1, action = function() a.shelf.move(id, at - 1) end }
                out[#out + 1] = { label = "Move later", disabled = not can or at >= count, action = function() a.shelf.move(id, at + 1) end }
            end
            for i, choice in ipairs(out) do choice.value = i end
            return out
        end,
        prepareMenu = a.shelf.prepareMenu,
    }), f, 0, 0)
    if a.shelf.create.choices then
        createMenu = C.ContextMenu(ctx, shelf.create, SHELF_W - 8, a.shelf.create.choices, { maxRows = 8 })
    end
    f.shelf = shelf
    U.Place(C.Divider(ctx, f), f, SHELF_W + 5, 0, 1, height)
    U.Place(C.Divider(ctx, f), f, width - INSPECT_W - 8, 0, 1, height)
    local editor = U.Place(C.Frame(ctx, "Frame", f), f, x, 0, edW, height)
    local empty = U.Text(f, a.empty or "Choose a rule, or create one to begin.", "body", x + 4, 12, edW - 8)

    local spec = setmetatable({ large = true, menu = false }, { __index = a.header })
    header = U.Place(E.Header(editor, edW, spec), editor, 0, 0)
    f.header = header

    local tabs, order, panels = {}, {}, {}
    local at = 0
    local function Tab(key) header:Commit(); mode = key; f:Refresh(); if S.ReflowText then S.ReflowText() end end
    local function AddTab(key, label)
        local b = U.Button(editor, label, at, 66, 104, function() Tab(key) end, "nav", 35)
        at = at + E.Fit(b, 96) + 6
        tabs[key] = b; order[#order + 1] = key
    end
    if a.panels and #a.panels > 0 then
        AddTab("conditions", "Rule")
        for _, panel in ipairs(a.panels) do AddTab(panel.key, panel.label) end
    end
    U.Place(C.Divider(ctx, editor), editor, 0, BODY_Y - 5, edW, 1)
    local host = U.Place(C.Frame(ctx, "Frame", editor), editor, 0, BODY_Y, edW, bodyH)
    composition = U.Place(RS.Composition(studio, host, edW, bodyH), host, 0, 0, edW, bodyH)
    for _, panel in ipairs(a.panels or {}) do
        panels[panel.key] = U.Place(panel.build(host, edW, bodyH), host, 0, 0, edW, bodyH)
    end
    -- the rule's own actions (duplicate, remove ...), in sight and not only on the list's right-click
    local moreW = 0
    if a.header.menu then
        local menu
        local more = U.Button(editor, "…", edW - 36, 66, 36, function() menu:OpenMenu() end, "secondary", 34)
        C.Tooltip(ctx, more, { title = "Rule actions" })
        menu = C.ContextMenu(ctx, more, 228, a.header.menu)
        f.more, moreW = more, 40
    end
    history = RS.History(studio, editor); U.Place(history, editor, edW - 76 - moreW, 66)
    toolbar = RS.Toolbar(studio, editor); U.Place(toolbar, editor, edW - 86 - moreW - toolbar:GetWidth(), 66)

    local inspector = U.Place(C.Frame(ctx, "Frame", f), f, width - INSPECT_W, 0, INSPECT_W, height)
    side = U.Place(RS.Side(studio, inspector, INSPECT_W, height), inspector, 0, 0, INSPECT_W, height)

    palette = U.Place(C.Frame(ctx, "Frame", f), f, 0, 0, SHELF_W, height)
    local paletteTitle = U.Text(palette, "Conditions", "heading", 0, 8, SHELF_W - 80)
    paletteTitle:SetTextColor(ctx:Color("accentText"))
    U.Button(palette, "Done", SHELF_W - 72, 2, 70, function() left = "library"; f:Refresh() end, "secondary", 30)
    list = U.Place(RS.Palette(studio, palette, SHELF_W, height - 44, composition), palette, 0, 44, SHELF_W, height - 44)
    studio.openPalette = function() left = "palette" end

    local footer = U.Place(C.Frame(ctx, "Frame", editor), editor, 0, height - 38, edW, 38)
    U.Place(C.Divider(ctx, footer), footer, 0, 0, edW, 1)
    local save = U.Button(footer, "Save " .. (a.noun or "rule"), 0, 5, 110, function() header:Commit(); a.save() end, "primary", 32)
    local saveW = E.Fit(save, 104); U.Place(save, footer, edW - saveW, 5)
    local discard = U.Button(footer, "Discard", 0, 5, 84, function() header:Cancel(); a.discard() end, "secondary", 32)
    local discardW = E.Fit(discard, 84); U.Place(discard, footer, edW - saveW - discardW - 8, 5)
    local status = U.Text(footer, "", "supporting", 0, 13, edW - saveW - discardW - 20)
    status:SetMaxLines(1); status:SetWordWrap(false)
    local statusHit = C.Frame(ctx, "Frame", footer); U.Place(statusHit, footer, 0, 6, edW - saveW - discardW - 20, 28)
    statusHit:EnableMouse(true)
    C.Tooltip(ctx, statusHit, { title = function() return status:GetText() end })

    function f:Refresh()
        shelf:Refresh()
        local present = a.present() == true
        editor:SetShown(present); inspector:SetShown(present); empty:SetShown(not present)
        if not present then left = "library" end
        shelf:SetShown(left == "library"); palette:SetShown(left == "palette")
        if not present then return end
        header:Refresh()
        studio:Sync()
        -- a kind of rule may have its own page instead of conditions
        if a.tabShown and not a.tabShown(mode) then
            for _, key in ipairs(order) do if a.tabShown(key) then mode = key; break end end
        end
        local at = 0
        for _, key in ipairs(order) do
            tabs[key]:SetSelected(mode == key)
            local shown = not a.tabShown or a.tabShown(key) == true
            tabs[key]:SetShown(shown)
            if shown then U.Place(tabs[key], editor, at, 66); at = at + tabs[key]:GetWidth() + 6 end
        end
        inspector:SetShown(not a.tabShown or a.tabShown("conditions") == true)
        if a.tabShown and not a.tabShown("conditions") then left = "library"; shelf:Show(); palette:Hide() end
        composition:SetShown(mode == "conditions")
        if mode == "conditions" then composition:Refresh() end
        for key, panel in pairs(panels) do
            panel:SetShown(mode == key)
            if mode == key then panel:Refresh() end
        end
        if left == "palette" then list:Refresh() end
        history:Refresh(); toolbar:Refresh()
        if mode ~= "conditions" then toolbar:Hide() end
        if inspector:IsShown() then side:Refresh() end
        local dirty = a.history()
        save:SetEnabled(dirty and (not a.canSave or a.canSave() == true) or false)
        discard:SetEnabled(dirty and not S.reviewPrivacy or false)
        local words, role = a.status()
        status:SetText(E.Safe(words or (dirty and "Unsaved changes" or "No unsaved changes")))
        status:SetTextColor(ctx:Color(role or (dirty and "accentText" or "supportText")))
    end
    function f:SelectTab(key) if tabs[key] then mode = key end end
    function f:Tab() return mode end
    function f:Commit() header:Commit() end
    function f:ReviewTab(key) Tab(key); return true end
    -- What the simulator and captures drive.
    local review = { studio = studio, composition = composition }
    function review:Refresh() f:Refresh() end
    function review:ClearDrag() return composition:ClearDrag() end
    function review:OpenPicker() return side:OpenPicker() end
    function review:DragDetails() return composition:DragDetails() end
    function review:Review(state, arg)
        studio:Sync()
        local view = adapter.view()
        if not view then return false end
        left = state == "library" and "palette" or "library"
        if state == "edit" then
            local leaf = view.leaves[arg or 1]
            if not leaf then return false end
            studio:Select(leaf.path)
        end
        f:Refresh()
        if state == "drag" then return composition:ReviewDrag() end
        return true
    end
    f.conditions = review
    E.WatchData(f, function() w:Refresh() end)
    return f
end

