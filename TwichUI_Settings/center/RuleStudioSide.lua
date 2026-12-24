-- Rule Studio's right column: test the rule against made-up situations, or edit the selected condition.
--
-- The feature's engine decides; this only chooses its inputs and shows its answers.
--   scenario = {
--     inputs(view) -> {{key,label,choices={{value,label},...}},...}   one per independent fact the rule asks about
--     run(view,picks) -> {result="success"|"failure"|"unknown", words, why,
--                         path = {{depth,group,state,text,detail,input=key,paint(framedIcon)},...},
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
    local scroll, content = C.Scroll(ctx, f)
    U.Place(scroll, f, 0, 0, width - 8, height)
    local w = width - 14
    content:SetWidth(w)
    local heading = U.Text(content, "Test scenario", "heading", 0, 8, w)
    heading:SetTextColor(ctx:Color("accentText"))
    local presetPick = U.Place(C.Dropdown(ctx, content, w, PRESETS, "first", function(value)
        preset = value
        if value ~= "custom" then picks = RS.Preset(a.scenario, studio:View(), value) end
        studio:Changed()
    end, { height = 40 }), content, 0, 46, w, 40)
    C.Tooltip(ctx, presetPick, { title = "Made-up situations", text = "Try the rule without waiting for it to happen. Click a line below to change one fact. Nothing is sent to the game and nothing is saved." })
    local pool = RS.Pool()
    local well, surface
    if a.preview then
        well = C.Frame(ctx, "Frame", content); well:SetClipsChildren(true)
        C.Fill(ctx, well, "windowBackground", 1, "BACKGROUND")
        RS.Outline(ctx, well, "frameAccent", .9)
        local inner = C.Frame(ctx, "Frame", well); inner:SetPoint("TOPLEFT", 4, -4); inner:SetPoint("BOTTOMRIGHT", -4, 4)
        RS.Outline(ctx, inner, "frameAccent", .35)
        surface = a.preview.surface(well); surface:SetPoint("CENTER")
    end
    local verdict = C.Frame(ctx, "Frame", content); verdict:SetHeight(26); verdict:EnableMouse(true)
    local verdictIcon = C.StatusIcon(ctx, verdict, "unknown", 20)
    local verdictWords = U.Text(verdict, "", "heading", 0, 2, w)
    local why, detail = nil, nil
    C.Tooltip(ctx, verdict, { title = function() return verdictWords:GetText() end, text = function() return why end })
    local note = U.Text(content, "", "caption", 0, 0, w); note:SetJustifyH("CENTER")

    local function Line(i)
        return pool.Take("fact", function()
            local p = C.Frame(ctx, "Button", content); p:SetSize(w, 52)
            local wash = U.RuleStudio.Tint(ctx, p, "hoverBackground", .5); wash:Hide()
            p:SetScript("OnEnter", function() wash:Show() end); p:SetScript("OnLeave", function() wash:Hide() end)
            p.icon = RS.FramedIcon(ctx, p, 38)
            p.text = U.Text(p, "", "body", 0, 0, 100); p.text:SetMaxLines(2); p.text:SetJustifyV("MIDDLE")
            p.mark = C.StatusIcon(ctx, p, "unknown", 20); p.mark:SetPoint("RIGHT", p, "RIGHT", -4, 0)
            p.divider = C.Divider(ctx, p); p.divider:SetPoint("BOTTOMLEFT"); p.divider:SetPoint("BOTTOMRIGHT"); p.divider:SetHeight(1)
            p.menu = C.ContextMenu(ctx, p, 240, function()
                local out = {}
                for n, choice in ipairs(p.choices or {}) do
                    out[n] = { label = choice.label, value = n, action = function()
                        picks[p.key] = choice.value; preset = "custom"; studio:Changed()
                    end }
                end
                return out
            end, { maxRows = 10 })
            p:SetScript("OnClick", function() if p.choices then p.menu:OpenMenu() end end)
            C.Tooltip(ctx, p, { title = function() return p.text:GetText() end, text = function() return p.detail end,
                secondary = "Click to change what is true here." })
            return p
        end)
    end

    function f:Refresh()
        local view = studio:View()
        if not view then self:Hide(); return end
        local id = a.identity and a.identity() or view.id
        if id ~= identity then identity, picks, preset = id, {}, "first"; scroll:SetVerticalScroll(0) end
        local inputs = a.scenario.inputs(view)
        local byKey, now = {}, {}
        for _, input in ipairs(inputs) do
            byKey[input.key] = input
            local chosen = input.choices[1]
            for _, choice in ipairs(input.choices) do if choice.value == picks[input.key] then chosen = choice end end
            if chosen then now[#now + 1] = chosen.label end
        end
        presetPick:SetValue(preset)
        if preset == "first" or preset == "custom" then presetPick:SetLabel(table.concat(now, "  •  ")) end
        local out = a.scenario.run(view, picks)
        studio.result = out.result
        pool.Begin()
        local y = 98
        for i, node in ipairs(out.path) do
            local indent = math.min(node.depth or 0, 3) * 14
            if node.group then
                local group = pool.Take("group", function()
                    local p = C.Frame(ctx, "Frame", content); p:SetHeight(28)
                    p.text = U.Text(p, "", "caption", 0, 8, w - 30)
                    p.mark = C.StatusIcon(ctx, p, "unknown", 14); p.mark:SetPoint("RIGHT", p, "RIGHT", -7, -2)
                    return p
                end)
                group.text:SetText(node.text); group.text:SetTextColor(ctx:Color("accentText"))
                group.mark:SetStatus(node.state)
                U.Place(group, content, indent, y, w - indent, 28)
                y = y + 28
            else
                local line = Line(i)
                local input = node.input and byKey[node.input]
                line.key, line.choices, line.detail = node.input, input and input.choices, node.detail
                if node.paint then node.paint(line.icon) end
                line.icon:ClearAllPoints(); line.icon:SetPoint("LEFT", 2, 0)
                line.text:ClearAllPoints(); line.text:SetPoint("LEFT", line, "LEFT", 50, 0)
                line.text:SetWidth(w - indent - 50 - 32); line.text:SetText(node.text)
                line.mark:SetStatus(node.state)
                U.Place(line, content, indent, y, w - indent, 52)
                y = y + 52
            end
        end
        y = y + 16
        if surface then
            U.Place(well, content, 0, y, w, 92)
            a.preview.draw(surface, view, w - 24, 72)
            y = y + 106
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
        scroll:RefreshLayout()
    end
    function f:Choose(nextPreset)
        preset = nextPreset
        picks = RS.Preset(a.scenario, studio:View(), nextPreset)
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
    local test = U.Place(TestPanel(studio, f, width, height), f, 0, 0, width, height)
    local inspector = U.Place(C.Frame(ctx, "Frame", f), f, 0, 0, width, height)
    local heading = U.Text(inspector, "Condition", "heading", 0, 8, width - 90)
    heading:SetTextColor(ctx:Color("accentText"))
    U.Button(inspector, "Done", width - 78, 2, 70, function() studio:Select(nil) end, "secondary", 30)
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
        local node = studio:Node(studio.selected)
        test:SetShown(node == nil and studio:View() ~= nil)
        inspector:SetShown(node ~= nil)
        if not node then test:Refresh(); return end
        -- the result is still kept current while a condition is edited
        test:Refresh()
        heading:SetText(node.group and "Group" or "Condition")
        groupHint:SetShown(node.group == true)
        fields:SetShown(not node.group)
        if not node.group then fields:Refresh() end
        local on = not node.group and a.exclude and a.exclude.get(node)
        excludeRow:SetShown(type(on) == "boolean")
        if type(on) == "boolean" then exclude:SetValue(on); exclude:SetEnabled(studio:Editable()) end
    end
    function f:Test() return test end
    return f
end
