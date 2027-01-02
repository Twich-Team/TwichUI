-- Wayfarer ride detection, from the first live ride (Undercity to Orgrimmar).
local ROOT = arg and arg[0] and (arg[0]:match("^(.*)[/\\]") or ".") .. "/../!!!TwichUI/" or "../!!!TwichUI/"
local now, pos, speed, falling = 1000, { 0, 0, 0, 0 }, 0, false
TwichUI = { On = function() end, Off = function() end, Fault = function(_, e) error(e) end }
TwichUIDB = {}
function GetTime() return now end
function GetServerTime() return 1800000000 + math.floor(now) end
function UnitPosition() return unpack(pos) end
function GetUnitSpeed() return speed end
function IsFalling() return falling end
function UnitFactionGroup() return "Horde" end
function GetRealmName() return "" end
function IsInInstance() return false, "none" end
local tick
C_Timer = { NewTicker = function(_, fn) tick = fn; return { Cancel = function() end } end }
wipe = function(t) for k in pairs(t) do t[k] = nil end end
for _, f in ipairs({ "Schedule", "Routes", "Provider", "Service" }) do dofile(ROOT .. "wayfarer/" .. f .. ".lua") end
local W = TwichUI.Wayfarer
local route = W.routes[1]
local org, uc = route.stops[1], route.stops[2]
local checks = 0
local function Check(ok, label) checks = checks + 1; if not ok then error("FAILED: " .. label, 2) end end
local function Step(n, w, instance) now = now + 1; pos = { n, w, 0, instance }; tick() end
local function Row() return TwichUIDB.wayfarer.unknown["orgrimmar-undercity"] end
local function Fresh() TwichUIDB = {}; W.Forget("t"); W.Reset(); W.Listen("t", function() end) end

local function Leave()
    for _ = 1, 3 do Step(uc.n, uc.w, 0) end
    local departed = W.Now()
    for t = 1, 20 do local n, w = W.Schedule.Out(uc, t); Step(uc.n + n, uc.w + w, 0) end
    return departed
end
-- The zeppelin coming in to Orgrimmar: slow over the last yards, then stopped.
local function ComeIn()
    for d = 55, 0, -4 do Step(org.n - d, org.w + d / 4, 1) end
    for _ = 1, 8 do Step(org.n, org.w, 1) end
end

-- coming in, with no journey known, is never read as leaving
Fresh()
Step(org.n - 60, org.w + 15, 1)
ComeIn()
Check(not (TwichUIDB.wayfarer and TwichUIDB.wayfarer.unknown and Row()), "an arrival is not a departure")

-- the whole ride, with a jump on deck and a data bar rebuilt at the loading screen
Fresh()
local departed = Leave()
local anchor = Row().anchor
Check(Row().source == "departure", "leaving Undercity is seen")
Check(math.abs(anchor - (departed - uc.depart)) <= 4, "and timed from the departure")
falling = true; Step(uc.n + 300, uc.w, 0); falling = false
W.Forget("t"); W.Listen("t", function() end)
local close = departed + W.Schedule.Ride(route, 2) - 14
while W.Now() < close do Step(org.n - 60 - (close - W.Now()) * 3, org.w + 15, 1) end
ComeIn()
Check(Row().source == "arrival", "the same journey is still known when it docks")
Check(not W.Schedule.Disagrees(route, Row().anchor, anchor, 12), "and agrees with the departure")

-- the other way round, staying on deck at the far dock: the countdown is to departure, and nothing is relearned
Fresh()
for _ = 1, 3 do Step(org.n, org.w, 1) end
local left = W.Now()
for t = 1, 20 do local n, w = W.Schedule.Out(org, t); Step(org.n + n, org.w + w, 1) end
local arrive = left + W.Schedule.Ride(route, 1) - 14
while W.Now() < arrive do Step(uc.n - 60 - (arrive - W.Now()) * 3, uc.w, 0) end
for d = 55, 0, -4 do Step(uc.n - d, uc.w, 0) end
for _ = 1, 10 do Step(uc.n, uc.w, 0) end
local state = W.State()
Check(state.phase == "boarding" and state.destination == "Orgrimmar", "on deck at the dock it counts to departure")
Check(state.seconds > 30 and state.seconds <= 60, "with the dock stay still to run")
Check(Row().source == "arrival", "and the approach was not read as leaving")

-- a contradiction seconds later is a mistake, not a server restart
local good = Row().anchor
W.Observe(route, good - 69, "departure", Row().seen + 90)
Check(Row().anchor == good, "the first sighting stands")

-- a nearby stranger's Voyager report fills a gap and never replaces what is already known
Fresh()
dofile(ROOT .. "wayfarer/Voyager.lua")
local function Yell(channel)
    local start = math.floor((W.Now() - 60 - 49.775) % 356.284)
    W.Voyager.Enable(true)
    W.Voyager.Receive("VYF1", ("~RS|v=1|d=302:%d:60:abcd"):format(start), channel, "Stranger")
end
Yell("YELL")
Check(Row() and Row().source == "voyager", "a gap is filled")
local now_ = W.Now()
TwichUIDB.wayfarer.unknown["orgrimmar-undercity"] = { anchor = now_ - 200, seen = now_ - 3000, source = "guild" }
Yell("YELL")
Check(Row().source == "guild", "a guildmate's older report is kept")
Yell("GUILD")
Check(Row().source == "voyager", "a guild message still freshens it")
-- the guild hears a Voyager timing only when two players with separate sightings agree
local out = {}
IsInGuild = function() return true end
LibStub = function() return { Embed = function(_, o)
    o.SendCommMessage = function(_, _, text) out[#out + 1] = text end
    o.RegisterComm = function() end
end } end
C_Timer.After = function() end
dofile(ROOT .. "wayfarer/Guild.lua")
Fresh()
W.Guild.Enable(true)
out = {}
local function Hear(sender, rider, late)
    local start = math.floor((W.Now() - 60 - 49.775) % 356.284) + (late or 0)
    W.Voyager.Receive("VYF1", ("~RS|v=1|d=302:%d:60:%s"):format(start, rider), "GUILD", sender)
end
Hear("Ann", "aaaa"); Hear("Ann", "bbbb")
Check(#out == 0, "one player cannot agree with themselves")
Hear("Bo", "bbbb")
Check(#out == 0, "nor can one sighting relayed by two players")
Hear("Cy", "cccc", 100)
Check(#out == 0, "nor players who disagree")
Hear("Di", "dddd")
Check(#out == 1 and out[1]:find("^1 U orgrimmar%-undercity"), "two who agree are passed on, unconfirmed")
TwichUIDB = {}; out = {}
W.Guild.Receive("TwichUIWay", ("1 U orgrimmar-undercity %.1f 60"):format(W.Now() - 100), "GUILD", "Mate")
Check(Row().source == "unconfirmed", "a guildmate keeps it as unconfirmed")
now = now + 60; W.Guild.Share(route)
Check(#out == 0, "and never passes it on as confirmed")
W.Guild.Receive("TwichUIWay", ("1 S orgrimmar-undercity %.1f 900"):format(W.Now() - 1000), "GUILD", "Mate")
Check(Row().source == "guild", "a real ride replaces it")

print(("test_wayfarer: %d checks\nPASSED"):format(checks))
