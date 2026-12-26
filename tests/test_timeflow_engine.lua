-- Timeflow's addon rules with a stand-in client: configuration, time scale, provider states and sample playback.
-- It says nothing about how the real client behaves.
local ROOT = (arg and arg[0] and arg[0]:match("^(.*[/\\])")) or "./"
local DIR = ROOT .. "../!!!TwichUI/timeflow/"
local now, combat = 100, false
local cooldown

TwichUI, TwichUIDB = { PATH = "", Fault = function(_, e) error(e) end, OnInit = function() end, On = function() end,
    Enabled = function() return false end, RegisterModuleRefresh = function() end }, {}
issecretvalue = function() return false end
GetTime = function() return now end
InCombatLockdown = function() return combat end
C_Spell = {
    GetSpellCharges = function() return nil end,
    GetSpellCooldown = function() return cooldown end,
    GetSpellCooldownDuration = function() return { HasSecretValues = function() return false end } end,
}
for _, file in ipairs({ "Config", "Style", "Provider", "Sample", "View", "Main" }) do assert(loadfile(DIR .. file .. ".lua"))() end
local C, S, P, Sample = TwichUI.TimeflowConfig, TwichUI.TimeflowStyle, TwichUI.TimeflowProvider, TwichUI.TimeflowSample

-- configuration: reading writes nothing, bad values are refused, rules and position survive a reset
assert(C.Get("width") == 440 and TwichUIDB.ui == nil)
assert(not C.Set("width", 10) and not C.Set("theme", "neon") and TwichUIDB.ui == nil)
assert(C.Get("lingerDuration")==2 and C.Get("calmEnergy")==true and TwichUIDB.ui==nil)
assert(not C.Set("lingerDuration",-1) and not C.Set("lingerDuration",11) and not C.Set("calmEnergy",1))
assert(C.Set("lingerDuration",0) and C.Get("lingerDuration")==0)
assert(C.Set("lingerDuration",10) and C.Set("calmEnergy",false))
assert(C.ApplyPreset("command") and C.Get("lingerDuration")==10 and not C.Get("calmEnergy"))
assert(C.Reset() and C.Get("lingerDuration")==2 and C.Get("calmEnergy"))
assert(C.Set("width", 500) and C.Get("width") == 500)
assert(C.SetRule("Test", "lane", "utility") and not C.SetRule("Test", "lane", "sky"))
assert(C.ApplyPreset("minimal") and C.Get("width") == 360 and C.Get("dock") == false)
assert(C.Set("x", 40) and C.Reset() and C.Get("x") == 40 and C.Get("width") == 440 and C.Rule("Test", "lane") == "utility")
local originalDB = TwichUIDB
TwichUIDB = {}
assert(C.Set("x",40) and C.SetRule("Test","lane","utility"))
-- Display layout, motion tuning, placement and per-entry overrides have
-- separate scopes. A reset must not drop the identity of a manual entry.
assert(C.Set("presentation","ascendant") and C.Set("intensity",47) and C.Set("particles",false))
assert(C.Set("currentSpeed",121) and C.Set("soundLevel","quiet"))
assert(C.ApplyPreset("command") and C.Get("width")==520)
assert(C.Get("intensity")==47 and not C.Get("particles") and C.Get("currentSpeed")==121)
assert(C.Set("presentation","restrained") and C.Get("preset")=="command" and C.Get("width")==520)
assert(C.SetRule("Test","id",123) and C.SetRule("Test","track",false))
assert(C.SetRule("Test","shadow",false) and C.SetRule("Test","sound",false))
assert(C.SetRule("Item","item",456) and C.SetRule("Item","removed",true) and C.SetRule("Item","ready","dock"))
assert(C.Set("frameScale",140) and C.Set("y",144) and C.ResetPlacement())
for _,key in ipairs({"width","frameScale","x","y"}) do assert(C.Get(key)==C.DEFAULTS[key]) end
assert(C.Get("soundLevel")=="quiet" and C.Get("preset")=="command" and C.Get("intensity")==47)
assert(C.Rule("Test","shadow")==false and C.Rule("Test","sound")==false)
assert(C.ResetAbility("Test") and C.Rule("Test","lane")==nil and C.Rule("Test","shadow")==nil)
assert(C.Rule("Test","id")==123 and C.Rule("Test","track")==false and C.Rule("Test","sound")==nil)
assert(C.Rule("Item","ready")=="dock" and C.ResetAbility("Item") and C.Rule("Item","ready")==nil)
assert(C.Rule("Item","item")==456 and C.Rule("Item","removed"))
TwichUIDB.ui.timeflow.version = 99      -- written by a newer version: left alone
assert(not C.ResetAbility("Test") and not C.ResetPlacement())
TwichUIDB = originalDB
TwichUIDB.ui.timeflow.version = 99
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
assert(run("sweep", true) == "")                                  -- could be the global cooldown: look again later
assert(run("settled", true) == "Ride")
assert(run(nil, false) == "Idle")                                -- too young and unconfirmed: silent
assert(run("SPELL_UPDATE_COOLDOWN", true) == "Ride")
cooldown = nil; log = {}; P.Refresh(nil)                        -- a failed read is never a completion
assert(#log == 0 and P.Busy())
P.SetTracked({})
assert(not P.Busy())

-- the side dock leaves the side when the rail sits at that screen edge
local M = TwichUI.Timeflow
local style = { dock = true, dockSide = "before", direction = "left", width = 440, iconSize = 28, iconGap = 2,
    fontSize = 11, frameScale = 100, laneHeight = 40, x = 0, y = -190 }
assert(M.FitDock(style, 1920, 1080) == "before")
style.x = -700; assert(M.FitDock(style, 1920, 1080) == "above")
style.y = 500; assert(M.FitDock(style, 1920, 1080) == "below")
style.direction = "right"; assert(M.FitDock(style, 1920, 1080) == "before")   -- mirrored: the dock is on the far side
style.x = 700; assert(M.FitDock(style, 1920, 1080) ~= "before")

-- a recharge is confirmed at once: the global cooldown never applies to it
C_Spell.GetSpellCharges = function() return { maxCharges = 2, isActive = cooldown.isActive } end
C_Spell.GetSpellChargeDuration = C_Spell.GetSpellCooldownDuration
P.SetTracked({ { source = "spell", name = "Charged", id = 2 } })
assert(run("SPELL_UPDATE_CHARGES", true) == "Ride" and run(nil, false) == "Idle Complete")
P.SetTracked({})
C_Spell.GetSpellCharges = function() return nil end

do
    local S = TwichUI.TimeflowStyle
    local shown = S.Ticks("adaptive", 120, 0.08, { [5] = true, finish = true })
    for _, mark in ipairs(shown) do assert(mark.seconds ~= 5 and mark.seconds ~= 120) end
end

do   -- lane names
    TwichUIDB.ui.timeflow.version = 1
    assert(C.LaneName("core") == "Core" and C.Set("laneCoreName", "Damage") and C.LaneName("core") == "Damage")
    assert(not C.Set("laneCoreName", ""))
end

do   -- an item followed by its ID
    local start = now
    C_Item = { GetItemCooldown = function() return start, 60, true end }
    C_DurationUtil = { CreateDuration = function() return { SetTimeFromStart = function() end, HasSecretValues = function() return false end } end }
    P.SetTracked({ { source = "item", name = "Potion", id = 929 } })
    log = {}; P.Refresh("BAG_UPDATE_COOLDOWN"); assert(log[1] == "Ride")
    now = now + 61; log = {}; P.Refresh(nil); assert(table.concat(log, " ") == "Idle Complete")
    P.SetTracked({})
end

do   -- potions share one cooldown: the one you drank (Mana Potion 3827 casts spell 2023) is the one shown
    local start = now
    C_Item = { GetItemCooldown = function() return start, 120, true end }
    P.SetTracked({ { source = "item", name = "Healing Potion", id = 929, useSpell = 441 },
        { source = "item", name = "Mana Potion", id = 3827, useSpell = 2023 } })
    P.Cast(2023)
    log = {}; P.Refresh("BAG_UPDATE_COOLDOWN")
    assert(table.concat(log, " ") == "Ride")
    assert(P.entries[2].state == "riding" and P.entries[1].state == "idle")
    P.SetTracked({})
end

do   -- a length the client let us read replaces the listed one, and a later early end does not shorten it
    C_Spell.GetSpellCooldownDuration = function() return { HasSecretValues = function() return false end,
        GetTotalDuration = function() return 6 end } end
    P.SetTracked({ { source = "spell", name = "Mind Blast", id = 8092, base = 8 } })
    log = {}; run("SPELL_UPDATE_COOLDOWN", true, false, true)
    assert(P.entries[1].learned == 6 and P.entries[1].known)
    now = now + 4; run("SPELL_UPDATE_COOLDOWN", false, false, true)
    assert(P.entries[1].learned == 6)
    P.SetTracked({})
end

do   -- in a fight a wand shot marks every spell as cooling down: only what you cast starts
    local mode = true
    C_Spell.GetSpellCooldownDuration = function() return { HasSecretValues = function() return mode end,
        GetTotalDuration = function() return 1.5 end } end
    C_Spell.GetSpellName = function(id) return id == 7 and "Fade" or "Other" end
    P.SetTracked({ { source = "spell", name = "Mind Blast", id = 8092 }, { source = "spell", name = "Fade", id = 586 } })
    cooldown = { isActive = true, isEnabled = true }
    P.Cast(8092)                                          -- the cast starts it, before the cooldown event
    assert(P.entries[1].state == "riding" and P.entries[2].state == "idle")
    log = {}; run("SPELL_UPDATE_COOLDOWN", true); assert(P.entries[2].state == "idle" and P.stats.notCast > 0)
    run("settled", true); assert(P.entries[2].state == "idle")
    run("SPELL_UPDATE_COOLDOWN", false); assert(P.entries[1].state == "idle")
    run("SPELL_UPDATE_COOLDOWN", true); assert(P.entries[1].state == "idle")   -- the cast was used up
    P.Cast(7)                                             -- another rank, known by its name
    assert(P.entries[2].state == "riding")
    P.Release(); mode = false                             -- a readable 1.5 seconds is never a cooldown
    run("SPELL_UPDATE_COOLDOWN", true); assert(not P.Busy())
    P.SetTracked({})
end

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

-- the catalog: a read asked for in combat (a reload mid-fight) is remembered, not dropped
assert(loadfile(DIR .. "Catalog.lua"))()
local K = TwichUI.TimeflowCatalog
combat = true
assert(#K.Build(true) == 0 and K.pending == true)
combat = false
K.Build(true)
assert(K.pending == false)

print("OK: timeflow engine rules")
