local path = arg[0]:match("^(.*)[/\\]") or "."
local root = path .. "/../!!!TwichUI/"
local now, place, resting, combat = 100, "none", false, false
local timers, events, listeners = {}, {}, {}
local opened
local honor, scoreRestricted = 25, false
function UnitGUID() return "Player-1-1" end
C_PvP = { GetScoreInfoByPlayerGuid = function()
    if not scoreRestricted then return { honorGained = honor } end
end }
function GetTime() return now end
function IsInInstance() return place ~= "none", place end
function IsResting() return resting end
function UnitAffectingCombat() return combat end
function UnitExists() return true end
function GetZoneText() return place == "none" and "Durotar" or "Ragefire Chasm" end
function GetSubZoneText() return "Valley of Trials" end
function wipe(t) for k in pairs(t) do t[k] = nil end end
Enum = { AddOnRestrictionType = { Map = 1 } }
C_RestrictedActions = { IsAddOnRestrictionActive = function() return false end }
C_Map = { GetBestMapForUnit = function() return 1 end,
    GetPlayerMapPosition = function() return { GetXY = function() return .42, .38 end } end }
C_Timer = { NewTimer = function(delay, fn)
    local timer = { at = now + delay, run = fn }
    function timer:Cancel() timers[self] = nil end
    timers[timer] = true
    return timer
end }
C_Timer.After = C_Timer.NewTimer

local function Advance(seconds)
    local deadline = now + seconds
    while true do
        local nextTimer
        for timer in pairs(timers) do
            if timer.at <= deadline and (not nextTimer or timer.at < nextTimer.at) then nextTimer = timer end
        end
        if not nextTimer then break end
        timers[nextTimer], now = nil, nextTimer.at
        nextTimer.run()
    end
    now = deadline
end
local function Fire(event, ...)
    local calls = {}
    for fn in pairs(events[event] or {}) do calls[#calls + 1] = fn end
    for _, fn in ipairs(calls) do fn(...) end
end
local run = { name = "Ragefire Chasm", kind = "dungeon", killed = 2, required = 4, time = "12:18", deaths = "1" }
TwichUI = {
    Experience = { Events = { Emit = function() end } }, Life = { InWorld = function() return true end }, Perf = {},
    Fault = function(source, why) error(source .. ": " .. tostring(why)) end,
    OpenSettings = function(_, key) opened = key end,
    WorkshopLauncher = { Enabled = function() return true end, OpenLedger = function() opened = "workshop ledger" end },
    Adventure = { Broker = { ObserveTracker = function(fn, independent)
        assert(independent); listeners[fn] = true; fn(run)
        return function() listeners[fn] = nil end
    end } },
}
function TwichUI:On(event, fn) events[event] = events[event] or {}; events[event][fn] = true end
function TwichUI:Off(event, fn)
    local list = events[event]; list[fn] = nil
    if not next(list) then events[event] = nil end
end
dofile(root .. "experience/Context.lua")
for _, file in ipairs({ "Registry", "Snapshots", "Native", "Progress", "Extras", "Adaptive", "Interactions", "Config", "Layout" }) do
    dofile(root .. "databars/" .. file .. ".lua")
end

local D, R = TwichUI.Databars, TwichUI
local authored = { id = "instrument-2", provider = "adaptive_centerpiece", adaptiveTransition = "instant",
    adaptiveFallback = "text", text = "Home", width = 365, leftClick = "navigation" }
local input = { bars = { { id = "bar-1", fullWidth = true, instances = { authored } } } }
local saved = D.Config.Normalize(input)
local instance = D.Config.Normalize(saved).bars[1].instances[1]
assert(instance.group == "center" and instance.presentation == "centerpiece" and instance.width == 365)
assert(instance.adaptiveTransition == "instant" and instance.adaptiveFallback == "text" and instance.leftClick == "navigation")

local received = {}
local stop = D.Subscribe(instance, function(sample) received[#received + 1] = sample end)
local function Read() return assert(received[#received]).data end
Advance(.1)
assert(Read().context == "world" and Read().text:find("42.0, 38.0", 1, true))
resting = true; Fire("PLAYER_UPDATE_RESTING"); Advance(.25)
assert(Read().context == "world", "a short context event does not switch the centerpiece")
Advance(.35); assert(Read().context == "city" and Read().text == "Durotar" and Read().inlineSearch)
resting, place = false, "party"; Fire("ZONE_CHANGED_NEW_AREA"); Advance(.6)
assert(Read().context == "dungeon" and Read().text:find("2/4 bosses", 1, true) and Read().text:find("1 death", 1, true))
assert(Read().compact:find("2/4 · 12:18 · 1d", 1, true))
assert(Read().metrics[1].icon == "boss" and Read().metrics[2].icon == "clock" and Read().metrics[3].icon == "death")
local count = #received
combat = true; Fire("PLAYER_REGEN_DISABLED"); Advance(.1)
assert(Read().context == "dungeon" and #received == count, "ordinary combat leaves the run presentation and sample intact")
Fire("ENCOUNTER_START", 10, "Taragaman"); Advance(1.2)
assert(Read().context == "encounter" and Read().text:find("Taragaman", 1, true) and Read().text:find("0:01", 1, true))
local context = R.Experience.Context.State()
assert(D.Adaptive.Resolve({ adaptivePriority = "dungeon" }, context) == "dungeon")
assert(D.Adaptive.Resolve({ adaptiveEncounter = "off" }, context) == "dungeon")
assert(D.Adaptive.Resolve({ adaptiveMode = "world" }, context) == "world")
assert(D.ResolveClick(instance, "LeftButton", received[#received]) == "navigation")
assert(D.ResolveClick({ provider = "adaptive_centerpiece" }, "LeftButton", received[#received]) == "details",
    "the disabled Adventure destination falls back to details")
Fire("ENCOUNTER_END", 10); assert(Read().context == "dungeon")
run = nil; for fn in pairs(listeners) do fn(nil) end
assert(Read().note:find("no tracked run", 1, true) and not Read().text:find("0/0", 1, true))
place = "raid"; Fire("ZONE_CHANGED_NEW_AREA"); Advance(.6); assert(Read().context == "raid")
place = "pvp"; Fire("ZONE_CHANGED_NEW_AREA"); Advance(.6); assert(Read().context == "activity")
assert(R.Experience.Context.State().activity == "battleground" and Read().text:find("25 honor", 1, true))
honor = 63; Fire("UPDATE_BATTLEFIELD_SCORE"); Advance(.2)
assert(Read().metrics[1].value == "+63 Honor")
scoreRestricted = true; Fire("UPDATE_BATTLEFIELD_SCORE"); Advance(.2)
assert(not Read().metrics and Read().note:find("unavailable", 1, true))
stop(); Advance(3)
assert(not next(listeners) and not next(events) and not next(timers), "no controller or timer remains after hide")

-- Navigation takes the centerpiece while it is open, unless a boss fight or an instance has it.
assert(D.Adaptive.Resolve({}, { activity = "world" }, nil, { text = "x" }) == "navigation")
assert(D.Adaptive.Resolve({}, { activity = "dungeon" }, nil, { text = "x" }) == "dungeon")
assert(D.Adaptive.Resolve({ adaptiveNavigation = "off" }, { activity = "world" }, nil, { text = "x" }) == "world")
local step = D.Adaptive.Preview(instance, "navigation").data
assert(step.title == "Walk to the zeppelin tower" and step.navigation.arrow and step.action == "map"
    and not step.text:find("yd", 1, true), "only the next step, no distance")

local fallback = D.Adaptive.Preview(instance, "fallback")
assert(fallback.data.title == "Home" and fallback.data.action == "details")
local fixed = { provider = "adaptive_centerpiece", adaptiveMode = "fallback", adaptiveFallback = "text", text = "Home" }
local stopFixed, first = D.Subscribe(fixed, function() error("static fallback does not need a new sample") end)
assert(first and first.data.title == "Home" and not next(events) and not next(timers),
    "a first static reading is returned even when no asynchronous input will follow")
stopFixed()
for _, mode in ipairs({ "world", "city", "dungeon", "raid", "encounter", "activity", "fallback" }) do
    local sample = D.Adaptive.Preview(instance, mode)
    local style = { font = "body", fontSize = 13, padding = 0, spacing = 2, iconSize = 16, opacity = 1 }
    local bar = saved.bars[1]
    local plan = D.Layout.Plan(bar, 1920, D.Layout.Height(bar), style, 1, 1920, "top")
    assert(plan.nodes[instance.id].w == 365 and D.Present(instance, sample) == sample.data.text)
end
do   -- the Undermine Real reminder stands in for the dungeon readings, then gives them back
    local notice, tell
    R.ReminderLoot = { Listen = function(_, fn) tell = fn end, Forget = function() tell = nil end,
        Notice = function() return notice end }
    place, combat, resting = "party", false, false
    run = { name = "Ragefire Chasm", kind = "dungeon", killed = 3, required = 4, time = "14:00", deaths = "0" }
    local seen
    local stopReal, first = D.Subscribe(instance, function(sample) seen = sample.data end)
    seen = seen or first and first.data
    Advance(1)
    notice = { available = false, at = now, boss = "Taragaman" }; tell()
    assert(not seen.coin, "nothing is said within the grace period")
    Advance(1)
    assert(seen.coin and seen.text == "Check for Undermine Real" and seen.compact == "Check for Real" and not seen.metrics)
    notice = { available = true, at = notice.at }; tell()
    assert(seen.text == "Undermine Real Available")
    notice = nil; tell()
    assert(not seen.coin and seen.text:find("3/4", 1, true))
    stopReal()
    assert(not tell and not D.Adaptive.Preview(instance, "fallback").data.coin)
    assert(D.Adaptive.Preview(instance, "real_found").data.coin)
end
D.ActionInfo("gold").run()
assert(opened == "workshop ledger")
R.WorkshopLauncher.Enabled = function() return false end
D.ActionInfo("gold").run()
assert(opened == "goldLedger")
print("PASSED: shared context, adaptive subscriptions, layout, configuration and integrations")
