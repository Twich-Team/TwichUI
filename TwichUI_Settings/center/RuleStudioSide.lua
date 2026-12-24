-- Rule Studio's right column: test the rule against made-up situations, or edit the selected condition.
--
-- The feature's engine decides; this only chooses its inputs and shows its answers.
--   scenario = {
--     inputs(view) -> {{key,label,choices={{value,label},...}},...}   one per independent fact the rule asks about
--     run(view,picks) -> {result="success"|"failure"|"unknown", words, why,
--                         marks = {[path key]={state,words}},
--                         path = {{depth,group,state,text,detail},...},
--                         visible = {state,words}}                     would the game actually show it right now
--   }                                                                  picks: {[input key]=choice value}
--   preview = {surface(parent) -> frame, draw(surface,view,maxW,maxH), screen() (optional on-screen sample)}
-- A simulation only reads: it never plays a sound, shows the real thing or writes anything.
local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U = S.Components
local E, RS = U.RuleEditor, U.RuleStudio

local PRESETS = {
    { value = "first", label = "Typical situation" },
    { value = "success", label = "Everything met" },
    { value = "failure", label = "Nothing met" },
    { value = "unknown", label = "Game has not said yet" },
    { value = "custom", label = "My own choices" },
}

-- Picks that give as many conditions as possible the wanted answer, by asking the engine choice by choice.
function RS.Preset(scenario, view, wanted)
    local picks = {}
    if wanted == "first" then return picks end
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
    local picks, preset, identity = {}, "first", nil
    local screen = a.preview and a.preview.screen
    local scroll, content = C.Scroll(ctx, f)
    local bodyH = height - (screen and 38 or 0)
    U.Place(scroll, f, 0, 0, width - 14, bodyH)
    local w = width - 18
    content:SetWidth(w)
    U.Section(content, "Test scenario", 0, 0, w)
    local presetPick = U.Place(C.Dropdown(ctx, content, w, PRESETS, "first", function(value)
        preset = value
        if value ~= "custom" then picks = RS.Preset(a.scenario, studio:View(), value) end
        studio:Changed()
    end), content, 0, 28, w, 32)
    C.Tooltip(ctx, presetPick, { title = "Made-up situations", text = "Try the rule without waiting for it to happen. Nothing is sent to the game and nothing is saved." })
    local pool = RS.Pool()
    local well, surface, head, headIcon, why, shown, shownIcon
    if a.preview then
        well = C.Frame(ctx, "Frame", content); well:SetClipsChildren(true)
        local face = well:CreateTexture(nil, "BACKGROUND"); face:SetAllPoints(); face:SetColorTexture(.055, .06, .065, 1)
        surface = a.preview.surface(well); surface:SetPoint("CENTER")
    end
    head = U.Section(content, "", 26, 0, w - 26)
    headIcon = C.StatusIcon(ctx, content, "unknown", 20)
    why = U.Text(content, "", "caption", 0, 0, w)
    shownIcon = C.StatusIcon(ctx, content, "unknown", 14)
    shown = U.Text(content, "", "caption", 20, 0, w - 20)
    if screen then
        local b = U.Button(f, "Preview on screen", 0, height - 32, width - 14, function() screen() end, "secondary", 30)
        C.Tooltip(ctx, b, { title = "Preview on screen", text = "Shows a sample at its gameplay position. The real reminder is not triggered." })
        f.screenButton = b
    end

    function f:Refresh()
        local view = studio:View()
        if not view then self:Hide(); return end
        local id = a.identity and a.identity() or view.id
        if id ~= identity then identity, picks, preset = id, {}, "first"; scroll:SetVerticalScroll(0) end
        presetPick:SetValue(preset)
        local inputs = a.scenario.inputs(view)
        pool.Begin()
        local y = 68
        for _, input in ipairs(inputs) do
            local row = pool.Take("input", function()
                local p = C.Frame(ctx, "Frame", content); p:SetSize(w, 48)
                p.name = U.Text(p, "", "caption", 0, 0, w); p.name:SetMaxLines(1)
                p.pick = C.Dropdown(ctx, p, w, function() return p.choices or {} end, nil, function(value)
                    picks[p.key] = value; preset = "custom"; studio:Changed()
                end, { height = 28, searchable = true })
                U.Place(p.pick, p, 0, 18, w, 28)
                return p
            end)
            row.key, row.choices = input.key, input.choices
            local value = input.choices[1] and input.choices[1].value
            for _, choice in ipairs(input.choices) do if choice.value == picks[input.key] then value = choice.value end end
            row.name:SetText(input.label)
            row.pick:Refresh(); row.pick:SetValue(value)
            U.Place(row, content, 0, y, w, 48)
            y = y + 52
        end
        local out = a.scenario.run(view, picks)
        studio.verdicts, studio.result = out.marks, out.result
        U.Place(head, content, 26, y + 6, w - 26)
        head:SetText(out.words)
        head:SetTextColor(ctx:Color(out.result == "success" and "success" or out.result == "failure" and "error" or "warning"))
        headIcon:ClearAllPoints(); headIcon:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(y + 4))
        headIcon:SetStatus(out.result)
        y = y + 32
        why:SetText(out.why or ""); U.Place(why, content, 0, y, w)
        why:SetTextColor(ctx:Color("supportText"))
        if out.why and out.why ~= "" then y = y + why:GetStringHeight() + 6 end
        for _, node in ipairs(out.path) do
            local line = pool.Take("path", function()
                local p = C.Frame(ctx, "Frame", content); p:EnableMouse(true)
                p.icon = E.Verdict(p, ctx, 15); p.icon:SetPoint("TOPLEFT", 0, -1)
                p.text = U.Text(p, "", "body", 21, 0, w - 21)
                p.guide = C.Fill(ctx, p, "separator", .65, "BACKGROUND")
                p.guide:ClearAllPoints(); p.guide:SetPoint("TOPLEFT", -7, 3); p.guide:SetPoint("BOTTOMLEFT", -7, -3); p.guide:SetWidth(1)
                return p
            end)
            local indent = math.min(node.depth or 0, 3) * 14
            line.text:SetWidth(w - indent - 21)
            line.text:SetText(node.text)
            line.text:SetTextColor(ctx:Color(node.group and "accentText" or "bodyText"))
            line.icon:SetVerdict(node.state, node.detail)
            line.guide:SetShown(indent > 0)
            local h = math.max(18, line.text:GetStringHeight() + 3)
            U.Place(line, content, indent, y, w - indent, h)
            y = y + h + 2
        end
        if surface then
            y = y + 8
            U.Place(well, content, 0, y, w, 104)
            a.preview.draw(surface, view, w - 16, 90)
            y = y + 110
        end
        if out.visible then
            shownIcon:ClearAllPoints(); shownIcon:SetPoint("TOPLEFT", content, "TOPLEFT", 1, -(y + 1))
            shownIcon:SetStatus(out.visible.state)
            shown:SetText(out.visible.words); U.Place(shown, content, 20, y, w - 20)
            shown:SetTextColor(ctx:Color("bodyText"))
            y = y + math.max(18, shown:GetStringHeight()) + 6
        end
        shown:SetShown(out.visible ~= nil); shownIcon:SetShown(out.visible ~= nil)
        pool.Finish()
        content:SetHeight(y + 4)
        scroll:RefreshLayout()
        if self.screenButton then self.screenButton:SetEnabled(not S.reviewPrivacy) end
    end
    function f:Choose(nextPreset)
        preset = nextPreset
        picks = RS.Preset(a.scenario, studio:View(), nextPreset)
        studio:Changed()
    end
    return f
end

-- The column: "Test scenario" and "Condition", the second following the selection.
function RS.Side(studio, parent, width, height)
    local a = studio.a
    local ctx = E.Context(parent)
    local f = C.Frame(ctx, "Frame", parent)
    f:SetSize(width, height)
    local mode = "test"
    local tabs = U.Place(C.Segmented(ctx, f, width, {
        { value = "test", label = "Test" }, { value = "inspect", label = "Condition" },
    }, "test", function(value) mode = value; studio:Changed() end), f, 0, 0, width)
    local top = tabs:GetHeight() + 12
    local bodyH = height - top
    local test = U.Place(TestPanel(studio, f, width, bodyH), f, 0, top, width, bodyH)
    local inspector = U.Place(C.Frame(ctx, "Frame", f), f, 0, top, width, bodyH)
    local hint = U.Text(inspector, "Select a condition in the rule to change what it checks.", "body", 4, 8, width - 8)
    -- the field editor of the shared condition editor, pointed at the selection
    local adapter = setmetatable({ inspector = function() return studio.selected end, hostHistory = true }, { __index = a })
    adapter.addGroup = false
    local fields = U.Place(E.Conditions(inspector, width, bodyH - 46, adapter), inspector, 0, 0, width, bodyH - 46)
    local excludeRow = C.Frame(ctx, "Frame", inspector)
    U.Place(excludeRow, inspector, 0, bodyH - 40, width, 40)
    U.Place(C.Divider(ctx, excludeRow), excludeRow, 0, 0, width, 1)
    U.Text(excludeRow, "Exclude (unless)", "body", 4, 13, width - 70)
    local exclude = U.Place(E.Switch(excludeRow, ctx, function() studio:Run("exclude") end,
        { on = "Excluded", off = "Required", text = "Excluded: the rule wants this condition to be false." }),
        excludeRow, width - E.SWITCH_W - 4, 10, E.SWITCH_W, E.SWITCH_H)
    studio.onSelect = function(path) mode = path and "inspect" or "test" end
    function f:Refresh()
        studio:Sync()
        local node = studio:Node(studio.selected)
        if mode == "inspect" and not node then mode = "test" end
        tabs:SetValue(mode)
        -- the test always runs, so the rule shows its marks while a condition is being edited
        test:Refresh()
        test:SetShown(mode == "test" and studio:View() ~= nil)
        inspector:SetShown(mode == "inspect")
        if mode == "inspect" then
            hint:SetShown(node == nil or node.group == true)
            fields:SetShown(node ~= nil and not node.group)
            if node and not node.group then fields:Refresh() end
            local on = node and not node.group and a.exclude and a.exclude.get(node)
            excludeRow:SetShown(type(on) == "boolean")
            if type(on) == "boolean" then exclude:SetValue(on == true); exclude:SetEnabled(studio:Editable()) end
        end
    end
    function f:Show_(name) mode = name; studio:Changed() end
    function f:Test() return test end
    return f
end
