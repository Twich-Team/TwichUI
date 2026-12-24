-- The Timeflow proof's cooldown state rules (TwichUI_TestLab/TimeflowProvider.lua), with a stand-in client.
-- It checks the rules only; it says nothing about how the real client behaves.
local ROOT = (arg and arg[0] and arg[0]:match("^(.*[/\\])")) or "./tests/"
local now, combat = 100, false
local cooldown = { isActive = false, isEnabled = true, isOnGCD = false }
local log = {}

TwichUI = {}
issecretvalue = function() return false end
GetTime = function() return now end
InCombatLockdown = function() return combat end
C_Spell = {
    GetSpellCharges = function() return nil end,
    GetSpellCooldown = function() return cooldown end,
    GetSpellCooldownDuration = function() return { HasSecretValues = function() return false end } end,
}
assert(loadfile(ROOT .. "../TwichUI_TestLab/TimeflowProvider.lua"))()
local TF = TwichUI.TestLab.Timeflow
TF.view = {}
for _, name in ipairs({ "Ride", "Held", "Idle", "Complete" }) do
    TF.view[name] = function() log[#log + 1] = name end
end

local spell = { base = 1, name = "Test", state = "idle" }
TF.spells = { spell }
local function run(source, active, gcd, enabled)
    log = {}
    cooldown = { isActive = active, isOnGCD = gcd or false, isEnabled = enabled ~= false }
    TF.Refresh(source)
    return table.concat(log, " ")
end

-- the global cooldown alone never starts a ride
assert(run("SPELL_UPDATE_COOLDOWN", true, true) == "" and spell.state == "idle")
-- a real cooldown rides, and its end is announced once
assert(run("SPELL_UPDATE_COOLDOWN", true) == "Ride")
assert(run(nil, true) == "" and spell.state == "riding")
assert(run(nil, false) == "Idle Complete")
assert(run("SPELL_UPDATE_COOLDOWN", false) == "")
-- the global cooldown starting as the real one ends counts as the end
run("SPELL_UPDATE_COOLDOWN", true)
assert(run("SPELL_UPDATE_COOLDOWN", true, true) == "Idle Complete")
-- an unreadable state is not a completion
run("SPELL_UPDATE_COOLDOWN", true)
assert(run(nil, nil) == "" and spell.state == "riding")
-- a held cooldown is parked, not completed
assert(run("SPELL_UPDATE_COOLDOWN", false, false, false) == "Held" and spell.state == "held")
assert(run("SPELL_UPDATE_COOLDOWN", false) == "Idle")
-- found running without an event and gone at once (a global cooldown at login): silent
assert(run("sweep", true) == "Ride")
now = now + 1
assert(run(nil, false) == "Idle")
-- found running and still there after any global cooldown: its end is announced
run("sweep", true)
now = now + 5
assert(run(nil, false) == "Idle Complete")
print("OK: timeflow provider rules")
