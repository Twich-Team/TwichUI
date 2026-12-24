-- Rule Studio's right column: test the rule against made-up situations, or edit the selected condition.
--
-- The feature's engine decides; this only chooses its inputs and shows its answers.
--   scenario = {
--     inputs(view) -> {{key,label,choices={{value,label},...}},...}   one per independent fact the rule asks about
--     run(view,picks) -> {result="success"|"failure"|"unknown", words, why,
--                         path = {{depth,group,state,text,detail,input=key,paint(framedIcon)},...},
--                         visible = {state,words}}                     would the game actually show it right now
--     now(view) -> the same, from what the game says at this moment (read only; optional)
--   }                                                                  picks: {[input key]=choice value}
--   preview = {surface(parent) -> frame, draw(surface,view,maxW,maxH), screen() (optional on-screen sample)}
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
        if studio.preset ~= "now" or not parent:IsVisible() then Unwatch(); return end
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
        if preset.value ~= "now" or a.scenario.now then presets[#presets + 1] = preset end
    end
    local presetPick = U.Place(C.Dropdown(ctx, content, w, presets, "first", function(value)
        studio.preset = value
        if value ~= "custom" and value ~= "now" then studio.picks = RS.Preset(a.scenario, studio:View(), value) end
        studio:Changed()
    end, { height = 40 }), content, 0, 46, w, 40)
    C.Tooltip(ctx, presetPick, { title = "Made-up situations", text = "Try the rule without waiting for it to happen. Set each part of the situation below, or take it as it is right now in game; the rule lights up the path it takes. Nothing is sent to the game and nothing is saved." })
    local pool = RS.Pool()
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
            U.Place(well, content, 0, y, w, 112)
            a.preview.draw(surface, view, w - 48, 68)
            y = y + 126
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
