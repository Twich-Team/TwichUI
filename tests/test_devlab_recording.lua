-- Developer Lab recording: the live provider against a fake client. No names or GUIDs are kept, hidden values are never
-- stored, and a recording replays, freezes into a fixture and loads back.
local Load = dofile(REPO .. "tools/devlab/load.lua")
local DL = Load(REPO)
local passed, failed = 0, 0
local function Check(ok, what) if ok then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. what) end end

local SECRET = setmetatable({}, { __tostring = function() error("a secret was converted") end })
local now, hidden = 100, false
local units = { player = { "PRIEST", "Realname", "GUID-A" }, party1 = { "WARRIOR", "Tankname", "GUID-B" } }
local auras, dead = {}, {}
local api = {
    time = function() return now end, secret = function(v) return rawequal(v, SECRET) end,
    exists = function(u) return units[u] ~= nil end,
    guid = function(u) if hidden and u ~= "player" then return SECRET end return units[u] and units[u][3] end,
    name = function(u) if hidden and u ~= "player" then return SECRET end return units[u] and units[u][2] end,
    class = function(u) return units[u] and units[u][1] end, role = function(u) return u == "party1" and "TANK" or "HEALER" end,
    dead = function(u) return dead[u] == true end, inRaid = function() return false end, combat = function() return false end,
    aurasHidden = function() return hidden end,
    auras = function(u) if hidden then return SECRET end return auras[u] or {} end,
    cooldown = function() if hidden then return { startTime = SECRET, duration = SECRET } end return { startTime = now, duration = 10 } end,
    isPrayer = function(id) return id == 1240826 or id == 1240848 end, prayerCast = 1240826,
}

local rec = DL.Recorder.New(api)
rec:Handle("UNIT_AURA", "party1")
Check(#rec.events == 0, "nothing is recorded before start")
rec:Start()
now = 101; rec:Handle("PLAYER_REGEN_DISABLED")
now = 102; rec:Handle("UNIT_SPELLCAST_SENT", "player", "Tankname", "c1", 1240826); rec:Handle("UNIT_SPELLCAST_SUCCEEDED", "player", "c1", 1240826)
rec:Handle("SPELL_UPDATE_COOLDOWN")
auras.party1 = { { spellId = 1240848, name = "Prayer of Mending", applications = 5, duration = 30, expirationTime = 132 } }
now = 102.2; rec:Handle("UNIT_AURA", "party1")
rec:Handle("UNIT_AURA", "party1")
now = 105; hidden = true; rec:Handle("ADDON_RESTRICTION_STATE_CHANGED")
rec:Handle("UNIT_AURA", "party1"); rec:Handle("SPELL_UPDATE_COOLDOWN")
rec:Handle("UNIT_SPELLCAST_SENT", "player", SECRET, "c2", 1240826); rec:Handle("UNIT_SPELLCAST_SUCCEEDED", "player", "c2", 1240826)
rec:Mark("prayer did not show")
now = 110; hidden = false; rec:Handle("UNIT_AURA", "party1")
now = 115; dead.party1 = true; auras.party1 = {}; rec:Handle("UNIT_HEALTH", "party1")
now = 120; local out = rec:Stop()

local function Find(kind, pred)
    local n = 0
    for _, e in ipairs(out.events) do if e.kind == kind and (not pred or pred(e)) then n = n + 1 end end
    return n
end
Check(Find("unit") == 2, "both members recorded")
Check(Find("cast", function(e) return e.spell == "mending" and e.target == "party1" end) == 1, "the cast and its target token")
Check(Find("cast", function(e) return e.target == nil end) == 1, "a hidden target name gives no target")
Check(Find("aura") == 1, "an unchanged aura is recorded once")
Check(Find("restrict", function(e) return e.auras == true end) == 1, "the restriction is recorded")
Check(Find("restrict", function(e) return e.cooldowns == true end) == 1, "hidden cooldown is recorded as hidden")
Check(Find("death") == 1 and Find("marker") == 2 and out.markers == 1, "death and incident marker")
local text = DL.Export.Json(out)
Check(not text:find("Realname") and not text:find("Tankname") and not text:find("GUID%-"), "no names or GUIDs are kept")

-- replay, freeze, export, load again
local def = DL.Fixture.Scenario(out, "fixture.test", "Test")
Check(def.adapter == "echoes", "a recording with the prayer replays through Echoes")
local frozen = DL.Fixture.Freeze(def)
Check(#frozen.checks >= 4, "freezing writes down what the feature concluded")
local lua = DL.Fixture.Lua(frozen)
local Fresh, _, env = Load(REPO)
local chunk = assert(loadstring(lua)); setfenv(chunk, env); chunk()
Check(Fresh.scenarios["fixture.test"] ~= nil, "the exported fixture loads")
local run = Fresh.NewRun("fixture.test"); run:Finish()
local sum = run:Summary()
Check(sum.failed == 0 and sum.waiting == 0 and sum.errors == 0, "the fixture passes against the code that made it")

-- bounded
local big = DL.Recorder.New(api)
big:Start()
for i = 1, DL.Recorder.LIMIT + 10 do big:Mark("m" .. i) end
Check(#big.events == DL.Recorder.LIMIT and big.truncated, "a recording stops growing at its limit")

if failed > 0 then print(("%d of %d FAILED"):format(failed, passed + failed)); os.exit(1) end
print(("%d checks PASSED"):format(passed))
