-- Timeflow's addon rules with a stand-in client: configuration, time scale, provider states and sample playback.
-- It says nothing about how the real client behaves.
local ROOT = (arg and arg[0] and arg[0]:match("^(.*[/\\])")) or "./tests/"
local DIR = ROOT .. "../!!!TwichUI/timeflow/"
local now, combat = 100, false
local cooldown

TwichUI, TwichUIDB = { Fault = function(_, e) error(e) end }, {}
issecretvalue = function() return false end
GetTime = function() return now end
InCombatLockdown = function() return combat end
C_Spell = {
    GetSpellCharges = function() return nil end,
    GetSpellCooldown = function() return cooldown end,
    GetSpellCooldownDuration = function() return { HasSecretValues = function() return false end } end,
}
for _, file in ipairs({ "Config", "Style", "Provider", "Sample" }) do assert(loadfile(DIR .. file .. ".lua"))() end
local C, S, P, Sample = TwichUI.TimeflowConfig, TwichUI.TimeflowStyle, TwichUI.TimeflowProvider, TwichUI.TimeflowSample

-- configuration: reading writes nothing, bad values are refused, rules and position survive a reset
assert(C.Get("width") == 440 and TwichUIDB.ui == nil)
assert(not C.Set("width", 10) and not C.Set("theme", "neon") and TwichUIDB.ui == nil)
assert(C.Set("width", 500) and C.Get("width") == 500)
assert(C.SetRule("Test", "lane", "utility") and not C.SetRule("Test", "lane", "sky"))
assert(C.ApplyPreset("minimal") and C.Get("width") == 360 and C.Get("dock") == false)
assert(C.Set("x", 40) and C.Reset() and C.Get("x") == 40 and C.Get("width") == 440 and C.Rule("Test", "lane") == "utility")
TwichUIDB.ui.timeflow.version = 99      -- written by a newer version: left alone
assert(not C.Set("width", 500) and C.Get("x") == 0)

-- time scale: the adaptive curve gives half the rail to the first 15 seconds, and never goes backwards
local points = S.Points("adaptive", 120)
assert(S.Fraction(points, 15) == 0.5 and S.Fraction(points, 60) == 0.8 and S.Fraction(points, 999) == 1)
for _, horizon in ipairs({ 30, 60, 120, 300 }) do
    for _, mode in ipairs({ "adaptive", "linear" }) do
        local last = -1
        for s = 0, horizon do
            local at = S.Fraction(S.Points(mode, horizon), s)
            assert(at >= last); last = at
        end
        local ticks = S.Ticks(mode, horizon, 0.08)
        assert(ticks[#ticks].at == 1)
    end
end

-- provider: the addon's copy of the state rules
local log = {}
P.sink = {}
for _, name in ipairs({ "Ride", "Held", "Idle", "Complete" }) do P.sink[name] = function() log[#log + 1] = name end end
P.SetTracked({ { source = "spell", name = "Test", id = 1 } })
local function run(source, active, gcd, enabled)
    log = {}
    cooldown = { isActive = active, isOnGCD = gcd or false, isEnabled = enabled ~= false }
    P.Refresh(source)
    return table.concat(log, " ")
end
assert(run("SPELL_UPDATE_COOLDOWN", true, true) == "")          -- the global cooldown never starts a ride
assert(run("SPELL_UPDATE_COOLDOWN", true) == "Ride" and P.Busy())
assert(run(nil, false) == "Idle Complete" and not P.Busy())
assert(run("SPELL_UPDATE_COOLDOWN", true, false, false) == "Held")
assert(run("SPELL_UPDATE_COOLDOWN", false) == "Idle")           -- released, not completed
assert(run("sweep", true) == "Ride")
assert(run(nil, false) == "Idle")                                -- too young and unconfirmed: silent
assert(run("SPELL_UPDATE_COOLDOWN", true) == "Ride")
cooldown = nil; log = {}; P.Refresh(nil)                        -- a failed read is never a completion
assert(#log == 0 and P.Busy())
P.SetTracked({})
assert(not P.Busy())

-- sample playback: every scenario plays through on a stub renderer, and finished abilities complete
local done, view = 0, {}
view.slots = setmetatable({}, { __index = function() return {} end })
for _, name in ipairs({ "Clear", "Ride", "Held", "Idle", "Place", "Update" }) do view[name] = function() end end
view.Complete = function() done = done + 1 end
for _, scenario in ipairs(Sample.SCENARIOS) do
    assert(Sample.SETS[scenario[1]], scenario[1])
    local sample = Sample.New(view):Load(scenario[1])
    sample:Seek(20)
end
assert(done > 0)

print("OK: timeflow engine rules")
