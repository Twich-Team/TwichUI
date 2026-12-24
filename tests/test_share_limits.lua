-- Control messages on the sharing prefix (setup/Share.lua): anyone can whisper one, and it has to be
-- decompressed before it can be read. One longer than the limit is dropped unread (nothing is
-- decompressed), a normal one is still read, and a setup whose offer would be over the limit is refused
-- before anything is sent, with a reason, instead of waiting for an answer that can't come.
-- Mocks show TwichUI's bookkeeping only. How the game throttles and joins addon messages is for the game.
dofile(TESTS .. "harness.lua")
SENDER_FMT = function(n) return n end
math.randomseed(5)

local function boot(name)
  local c = MakeClient(name, { "!!!TwichUI" })
  CLIENTS[name] = c
  c.LOADED["!!!TwichUI"] = true; c.FireEvent("ADDON_LOADED", "!!!TwichUI")
  c.FireEvent("PLAYER_LOGIN"); TIMERS = {}
  return c
end
local function settle() for _ = 1, 12 do FlushTimers(); Pump() end end

local pal = boot("Pal Stonebrook")
local SH = pal.TwichUI.Share
local LS, LD = pal.LibStub("LibSerialize"), pal.LibStub("LibDeflate")
local function Encode(t) return LD:EncodeForWoWAddonChannel(LD:CompressDeflate(LS:Serialize(t), { level = 5 })) end

-- counts decompressions from here on (the library is shared by every client in this file)
local inflates = 0
local inflate = LD.DecompressDeflate
LD.DecompressDeflate = function(...) inflates = inflates + 1; return inflate(...) end
local receive = pal._comm.TwichUISetup

-- 1) Too long: dropped before it is decompressed, whatever it holds -----------------------------
local filler = {}
for i = 1, 9000 do filler[i] = ("%08d%s"):format(i, tostring(math.random())) end
local big = Encode({ t = "offer", p = SH.PROTOCOL, id = "1", tables = { pad = { owner = "x", hash = table.concat(filler) } }, to = "Pal Stonebrook" })
assert(#big > 65536, "the test message is over the limit: " .. #big)
receive("TwichUISetup", big, "WHISPER", "Evil Stranger")
assert(inflates == 0, "nothing was decompressed")
assert(SH.droppedCode == "control-too-large", tostring(SH.droppedCode))
assert(next(SH.incoming) == nil, "no transfer was started")

-- even with sharing off it is never opened
pal.TwichUIDB.modules.setupSharing = false
receive("TwichUISetup", big, "GUILD", "Evil Stranger")
assert(inflates == 0)
pal.TwichUIDB.modules.setupSharing = true

-- 2) A normal message is still read --------------------------------------------------------------
SH.droppedCode = nil
local offer = Encode({ t = "offer", p = SH.PROTOCOL, id = "42", tables = { FooDB = { owner = "Foo", hash = "abcd" } }, to = "Pal Stonebrook" })
assert(#offer < 65536)
receive("TwichUISetup", offer, "WHISPER", "Ranulf Ashenvow")
assert(inflates == 1, "read as before")
assert(SH.incoming["Ranulf Ashenvow"] and SH.incoming["Ranulf Ashenvow"].stage == "asking", "an ordinary offer still arrives")

-- 3) Sending: an offer over the limit is refused with a reason, and nothing goes out ------------
local rich = boot("Ranulf Ashenvow")
local RSH = rich.TwichUI.Share
local tables = {}
for i = 1, 2000 do tables[("Addon%04dSettingsDB%s"):format(i, tostring(math.random()))] = { owner = ("Owner%04d%s"):format(i, tostring(math.random())), hash = tostring(math.random()), data = {} } end
rich.TwichUIShareDB.pack = { created = 1, version = "test", tables = tables }
SENT_LOG = {}
local ok, why = RSH:SendTo("Pal Stonebrook")
assert(not ok and why:find("too many settings"), tostring(why))
assert(RSH.outgoing == nil, "no transfer was started")
assert(#SENT_LOG == 0, "nothing was sent")

-- an ordinary setup is sent as before
rich.TwichUIShareDB.pack = { created = 1, version = "test", tables = { FooDB = { owner = "Foo", hash = "abcd", data = { a = 1 } } } }
ok, why = RSH:SendTo("Pal Stonebrook")
assert(ok, tostring(why))
settle()
assert(RSH.outgoing and RSH.outgoing.stage == "offered" and #SENT_LOG > 0, "offered as before")

-- 4) A short message built to unpack far too large is not deserialized, and its sender is not read again --------
local now = 1000
pal.GetTime = function() return now end
local function Offer(id, extra)
  local m = { t = "offer", p = SH.PROTOCOL, id = id, tables = { FooDB = { owner = "Foo", hash = "abcd" } }, to = "Pal Stonebrook" }
  for k, v in pairs(extra or {}) do m[k] = v end
  return Encode(m)
end
local bomb = Offer("7", { pad = string.rep("a", 2 * 1048576) })
assert(#bomb < 65536, "small on the wire: " .. #bomb)
SH.incoming = {}
receive("TwichUISetup", bomb, "WHISPER", "Evil Stranger")
assert(SH.droppedCode == "control-expanded" and next(SH.incoming) == nil, tostring(SH.droppedCode))
local before = inflates
receive("TwichUISetup", Offer("8"), "WHISPER", "Evil Stranger")
assert(inflates == before and SH.droppedCode == "muted-sender", "not even unpacked again")
receive("TwichUISetup", Offer("9"), "WHISPER", "Other Stranger")
assert(inflates == before and SH.droppedCode == "strangers-paused", "other strangers wait a minute")
now = now + 61
receive("TwichUISetup", Offer("10"), "WHISPER", "Other Stranger")
assert(SH.incoming["Other Stranger"], "and are read again afterwards")

-- 5) One player can't make it unpack without end; an ordinary pace is never touched -------------------------------
now = now + 100
before = inflates
for i = 1, 100 do receive("TwichUISetup", Offer("11"), "WHISPER", "Busy Bee") end
assert(inflates - before == 40 and SH.droppedCode == "sender-too-fast", "a burst of 40: " .. (inflates - before))
now = now + 5
receive("TwichUISetup", Offer("12"), "WHISPER", "Busy Bee")
assert(SH.incoming["Busy Bee"].id == "12")

-- 6) A setup transfer is bounded, both as it arrives and as it unpacks -------------------------------------------
now = now + 100
local function Accepted(who)
  SH.incoming[who] = { id = "5", offer = { tables = {} }, stage = "receiving", got = 0, expected = 0, route = { "WHISPER", who } }
  return SH.incoming[who]
end
local lane = pal._comm.TwichUIData1
local inc = Accepted("Big Sender")
receive("TwichUISetup", Encode({ t = "incoming", id = "5", size = SH.SETUP_MAX_WIRE + 5000, to = "Pal Stonebrook" }), "WHISPER", "Big Sender")
assert(inc.stage == "failed", "announced too large")
local real = SH.SETUP_MAX_WIRE
SH.SETUP_MAX_WIRE = 2000
inc = Accepted("Big Sender")
lane("TwichUIData1", "5:1:2:" .. string.rep("x", 4000), "WHISPER", "Big Sender")
assert(inc.stage == "failed" and inc.lanes == nil, "arrived too large")
SH.SETUP_MAX_WIRE = real

-- the largest real setups still unpack: several megabytes, in the pieces 2.5 and 2.6 both send
local data = {}
for i = 1, 60000 do data[i] = ("setting %07d of a very full profile %s"):format(i, tostring(math.random())) end
local encoded, got, failed
SH.EncodeData({ t = "data", tables = { FooDB = { data = data } } }, function(e) encoded = e end, function(e) failed = e end)
local function Run(done)
  for _ = 1, 20000 do
    if done() then return end
    for frame, fn in pairs(UPDATERS) do if frame.scripts.OnUpdate == fn then fn(frame, .02) end end
  end
end
Run(function() return encoded or failed end)
assert(encoded, "packed: " .. tostring(failed))
assert(#encoded < SH.SETUP_MAX_WIRE)
SH.DecodeData(encoded, function(t) got = t end, function(e) failed = e end, SH.SETUP_DECODE)
Run(function() return got or failed end)
assert(got and #got.tables.FooDB.data == 60000, "unpacked: " .. tostring(failed))

print("PASSED")
