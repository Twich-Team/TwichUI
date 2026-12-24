-- Foresight's side of Rule Studio: the condition adapter (ForesightConditions.lua) plus its outcome, exclusions,
-- grouping, scenarios and preview. The reminder controller and engine stay authoritative: every change goes through
-- the open draft, and a simulation is E.Simulate over made-up facts.
local R = TwichUI
local U = R.SettingsCenter.Components
local RM, Pl, D, E = R.Reminders, R.RemindersPlain, R.ReminderDisplay, R.ReminderEval
local RE = U.RuleEditor
local F = {}
U.ForesightStudio = F

local STATE = { match = "success", nomatch = "failure", unknown = "unknown", invalid = "unknown" }
local ANSWER = { match = "True", nomatch = "Not true", unknown = "Not known", invalid = "Cannot be checked" }

local function ChoiceLabel(input, scenario)
    if input.entry.cond.type == "weaponEnchant" then
        if scenario.key == "bare" then return "No temporary enchant" end
        if scenario.key == "enchanted" then return "Has a temporary enchant" end
    end
    return scenario.label
end

local function InputKey(input) return input.subject or E.Summary(input.entry) end

local function Inputs(view)
    local out = {}
    for i, input in ipairs(E.SimInputs(view)) do
        local choices = {}
        for _, s in ipairs(input.scenarios) do choices[#choices + 1] = { value = s.key, label = ChoiceLabel(input, s) } end
        local label = input.label or Pl.CardTitle(input.entry.cond) or E.Summary(input.entry)
        if input.entry.cond.type == "weaponEnchant" then
            label = (input.entry.cond.hand == "offHand" and "Off hand" or "Main hand") .. " enchant"
        end
        out[i] = { key = InputKey(input), label = label, choices = choices }
    end
    return out
end

-- Why the answer is what it is, from the engine's own nodes: the first thing that decided it.
local function Why(view, result, path)
    if result == "success" then
        return view.match == "any" and "At least one condition is true." or "Everything it asks for is true."
    end
    local want = result == "failure" and "failure" or "unknown"
    if view.match == "any" and result == "failure" then return "None of its conditions is true." end
    for _, node in ipairs(path) do
        if node.depth == 0 and node.state == want then
            return (result == "failure" and "Stopped by: " or "Waiting on: ") .. node.text .. "."
        end
    end
end

-- Whether the game would actually show it, which also depends on switches and on who is playing.
local function Visible(view, result)
    local function No(words) return { state = "failure", words = words } end
    if not view.valid then return No("Would not show: it is not finished yet.") end
    if not R:Enabled("reminders") then return No("Would not show: Foresight is turned off.") end
    if not view.enabled then return No("Would not show: this reminder is turned off.") end
    local class = UnitClassBase and UnitClassBase("player")
    local applies, why = E.Applies(view, { character = RM.CharacterKey(), class = class })
    if applies == R.ReminderConditions.NOMATCH then return No("Would not show: " .. (why or "it is not for this character.")) end
    if applies == R.ReminderConditions.UNKNOWN then return { state = "unknown", words = why or "Who is playing is not known yet." } end
    if result == "success" then
        local delay = view.display.delay or 0
        return { state = "success", words = delay > 0 and ("Would show after %d seconds."):format(delay) or "Would show on this character." }
    end
    return No(result == "unknown" and "Would stay hidden until the game says." or "Would stay hidden.")
end

local function Run(view, picks)
    local inputs, chosen = E.SimInputs(view), {}
    for i, input in ipairs(inputs) do chosen[i] = picks[InputKey(input)] end
    local out = E.Simulate(view, chosen)
    local path, marks = {}, {}
    for _, node in ipairs(out.nodes) do
        local entry = node.entry
        local detail = ANSWER[node.result] or "Not known"
        if node.observed and node.observed ~= "" then detail = detail .. ". " .. node.observed end
        if node.reason and node.reason ~= "" then detail = detail .. ". " .. node.reason end
        local state = STATE[node.result] or "unknown"
        path[#path + 1] = { depth = (node.depth or 0) - (out.nodes[1].depth or 0), group = node.group, state = state, detail = detail,
            text = node.group and RE.GroupTitle and RE.GroupTitle(entry, node.match) or entry and Pl.Sentence(entry) or node.summary or "Condition" }
        if entry and entry.path then marks[table.concat(entry.path, ".")] = { state = state, words = detail } end
    end
    local result = STATE[out.result] or "unknown"
    local words = ({ success = "Conditions match", failure = "Conditions do not match", unknown = "Cannot be decided" })[result]
    if out.result == "invalid" then words = "Not finished yet" end
    return { result = result, words = words, why = Why(view, result, path), path = path, marks = marks, visible = Visible(view, result) }
end

-- env: the Foresight workspace's draft (see Foresight.lua). owner: the frame that shows the on-screen sample.
function F.Adapter(env, owner)
    local a = U.ForesightConditions.Adapter(env)
    a.canEdit = env.canEdit
    a.outcome = {
        title = function() return "Show reminder" end,
        detail = function(view)
            local text = view.display.text
            return text and text ~= "" and ("\"%s\""):format(RE.Safe(text)) or "Change how it looks on the Appearance tab"
        end,
        paint = function(texture, size) local v = env.view(); if v then R.RemindersEditor.Thumb(texture, v.display, size) end end,
        open = function() env.showAppearance("text") end,
        tip = "What happens when the conditions are met. Click to change how it looks, sounds and where it sits.",
    }
    a.exclude = {
        get = function(entry)
            if not (entry.cond and Pl.HasOperator(entry.cond)) then return nil end
            return entry.cond.negate == true
        end,
        set = function(entry, on)
            local nextCond = Pl.WithNegate(entry.cond, on)
            if not nextCond then return false, "This condition has no opposite." end
            return env.change(RM.SetCondition, entry.path, nextCond, true)
        end,
    }
    -- Both are built from the reminder's own operations, inside one change, so each is one undo step.
    a.group = function(path)
        local moved
        local ok, why = env.change(function(handle)
            local parent, index = RE.Parent(path), path[#path]
            local made, group = RM.AddGroup(handle, parent)
            if not made then return false, group end
            local did, at = RM.MoveNode(handle, path, group, 1)
            if not did then return false, at end
            local groupNow = RE.Parent(at)
            local placed, where = RM.MoveNode(handle, groupNow, parent, index)
            if not placed then return false, where end
            moved = where
            return true
        end)
        return ok, ok and moved or why
    end
    a.ungroup = function(path)
        local ok, why = env.change(function(handle)
            local parent, index = RE.Parent(path), path[#path]
            local view = RM.RuleEditView(handle)
            local node = view and RM.Node(view, path)
            if not (node and node.group) then return false, "That group is gone." end
            for i = 1, #node.children do
                local did, at = RM.MoveNode(handle, RE.At(path, 1), parent, index + i)
                if not did then return false, at end
            end
            local gone, reason = RM.RemoveNode(handle, path)
            return gone and true or false, reason
        end)
        return ok, why
    end
    a.scenario = { inputs = Inputs, run = Run }
    local screen = U.ForesightAppearance.ScreenPreview(owner, env)
    a.preview = {
        surface = function(parent) return D.NewSurface(parent) end,
        draw = function(surface, view, maxW, maxH)
            D.DrawSurface(surface, view, maxW, maxH, UIParent:GetEffectiveScale() / surface:GetParent():GetEffectiveScale())
            surface:Show()
        end,
        screen = function() screen:Open(false) end,
    }
    return a
end
