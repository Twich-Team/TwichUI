-- Rule Studio's two answers that need no window: which made-up facts a preset chooses, and which path through the
-- rule is lit. The feature's engine decides each condition; here a stand-in does.
local nothing = setmetatable({}, { __index = function() return nil end })
TwichUI = { DesignComponents = nothing, SettingsCenter = { Canvas = nothing, Components = { RuleEditor = nothing, Conditions = nothing } } }
dofile(ROOT .. "../TwichUI_Settings/center/RuleStudio.lua")
dofile(ROOT .. "../TwichUI_Settings/center/RuleStudioSide.lua")
local RS = TwichUI.SettingsCenter.Components.RuleStudio

local function Check(ok, what) assert(ok, what) end
local function Trial(states)
    local path = {}
    for _, at in ipairs({ "1", "2", "2.1", "2.2" }) do path[#path + 1] = { at = at, state = states[at] } end
    return { path = path }
end

local _, lit = RS.Lights(Trial({ ["1"] = "success", ["2"] = "success", ["2.1"] = "success", ["2.2"] = "failure" }))
Check(lit["1"] and lit["2"] and lit["2.1"], "what is met lights")
Check(lit["2.2"] == false, "what is not met stays dark")
local states
states, lit = RS.Lights(Trial({ ["1"] = "failure", ["2"] = "failure", ["2.1"] = "success", ["2.2"] = "unknown" }))
Check(states["2.1"] == "success" and lit["2.1"] == false, "a met condition inside an unmet group is marked but not on the path")
Check(states["2.2"] == "unknown" and lit["1"] == false, "unknown and failed are never lit")
states, lit = RS.Lights(nil)
Check(next(states) == nil and next(lit) == nil, "no scenario, nothing lit")

-- A preset asks the engine choice by choice for the answer it wants.
local scenario = {
    inputs = function() return { { key = "a", choices = { { value = "no" }, { value = "yes" } } } } end,
    run = function(_, picks) return { path = { { state = picks.a == "yes" and "success" or "failure" } } } end,
}
Check(RS.Preset(scenario, {}, "success").a == "yes", "everything met")
Check(RS.Preset(scenario, {}, "failure").a == "no", "nothing met")
Check(next(RS.Preset(scenario, {}, "first")) == nil, "the typical situation picks nothing")

-- Custom: a choice the player made is what the trial runs with, and another rule starts clean.
local open = { id = "r1" }
local studio = RS.New({ view = function() return open end, scenario = scenario }, function() end)
studio:Sync()
studio.picks.a, studio.preset = "yes", "custom"
Check(studio:Trial().path[1].state == "success", "the trial uses the player's choice")
-- "Right now" asks the game instead, and keeps the player's choices for later.
scenario.now = function() return { path = { { state = "unknown" } } } end
studio.preset = "now"
Check(studio:Trial().path[1].state == "unknown" and studio.picks.a == "yes", "now shows the game's answer")
Check(next(RS.Preset(scenario, {}, "now")) == nil, "now picks nothing")
studio.preset = "custom"
open = { id = "r2" }
studio:Sync()
Check(studio.preset == "first" and next(studio.picks) == nil, "another rule keeps nothing of it")
print("PASSED rule studio")
