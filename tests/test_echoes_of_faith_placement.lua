-- Pure Messenger anchor geometry and isolated placement preferences. No game renderer or recipient tracking is mocked.
local ROOT = ROOT or "../!!!TwichUI/"
local failures, checks = 0, 0
local function Check(ok, why)
    checks = checks + 1
    if not ok then failures = failures + 1; print("FAIL: " .. why) end
end
local c = setmetatable({}, { __index = _G }); c._G = c
local notifications = {}
local R = { Fault = function(_, err) error(err) end }
c.TwichUI = R
c.issecretvalue = function(v) return type(v) == "table" and v.secret == true end
for _, key in ipairs({ "CreateFrame", "UnitExists", "UnitGUID", "InCombatLockdown", "GetPhysicalScreenSize" }) do
    c[key] = function() error("placement must not call UI or unit APIs") end
end
local chunk = assert(loadfile(ROOT .. "echoes/Config.lua")); setfenv(chunk, c); chunk()
local C = R.EchoesConfig
C.Subscribe(function(what) notifications[#notifications + 1] = what end)
local function Anchor(snapshot, own, target, x, y, why)
    local a, b, dx, dy = C.MessengerAnchor(snapshot)
    Check(a == own and b == target and dx == x and dy == y, why)
end

Anchor(nil, "RIGHT", "LEFT", -3, 0, "new profiles retain the old default geometry")
C.ResetMessengerPlacement()
Check(c.TwichUIDB == nil, "default reads and placement reset do not create saved data")

-- A profile from before placement was configurable must keep every saved side and offset exactly.
local legacy = { messengerSide = "LEFT", messengerX = 11, messengerY = -7, theme = "dawnweaver" }
c.TwichUIDB = { modules = { echoesOfFaith = true }, ui = { echoes = legacy } }
local outside = {
    { "LEFT", "RIGHT", "LEFT", 8, -7 }, { "RIGHT", "LEFT", "RIGHT", 14, -7 },
    { "TOP", "BOTTOM", "TOP", 11, -4 }, { "BOTTOM", "TOP", "BOTTOM", 11, -10 },
}
for _, row in ipairs(outside) do
    legacy.messengerSide = row[1]
    Anchor(nil, row[2], row[3], row[4], row[5], "legacy outside " .. row[1] .. " with nonzero offsets")
end
Check(legacy.messengerPlacement == nil and legacy.messengerPoint == nil and legacy.messengerX == 11 and legacy.messengerY == -7,
    "reading older profiles performs no migration or default writes")

local points = { "CENTER", "LEFT", "RIGHT", "TOP", "BOTTOM", "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }
for _, point in ipairs(points) do
    local snapshot = { messengerPlacement = "overlay", messengerPoint = point, messengerX = -13, messengerY = 9 }
    Anchor(snapshot, point, point, -13, 9, "overlay keeps canvas within the matching " .. point .. " anchor")
    Check(snapshot.messengerPoint == point and snapshot.messengerX == -13 and snapshot.messengerSide == nil,
        "anchor calculation leaves the " .. point .. " snapshot unchanged")
end
-- Explicit snapshots never mix in the current profile's old offsets or side.
Anchor({ messengerPlacement = "overlay" }, "CENTER", "CENTER", 0, 0, "partial snapshot uses independent defaults")
Anchor({ messengerPlacement = "wrong", messengerPoint = "wrong", messengerSide = "wrong", messengerX = math.huge, messengerY = 0 / 0 },
    "RIGHT", "LEFT", -3, 0, "invalid snapshot falls back without exposing invalid geometry")
Anchor({ messengerPlacement = "overlay", messengerPoint = { secret = true }, messengerX = { secret = true } },
    "CENTER", "CENTER", 0, 0, "secret-valued snapshot fields are rejected before use")

Check(C.Valid("messengerPlacement", "outside") and C.Valid("messengerPlacement", "overlay"), "both placement modes validate")
for _, point in ipairs(points) do Check(C.Valid("messengerPoint", point), point .. " validates") end
for _, value in ipairs({ "OVERLAY", "inside", "", 1, true, { secret = true } }) do
    Check(not C.Set("messengerPlacement", value), "unsupported placement is rejected")
end
for _, value in ipairs({ "center", "MIDDLE", "", 1, true, { secret = true } }) do
    Check(not C.Set("messengerPoint", value), "unsupported anchor point is rejected")
end
legacy.messengerPlacement, legacy.messengerPoint = "broken", "broken"
Check(C.Get("messengerPlacement") == "outside" and C.Get("messengerPoint") == "CENTER"
    and legacy.messengerPlacement == "broken" and legacy.messengerPoint == "broken", "bad saved choices fall back without destructive repair")

-- Switching active profile storage must not leave a cached config reference in the helper or reset.
local a = {
    messengerPlacement = "overlay", messengerPoint = "BOTTOMRIGHT", messengerSide = "TOP", messengerX = 19, messengerY = -6,
    messengerEnabled = true, messengerSize = 40, messengerIntensity = 27, messengerAmbient = false,
    messengerArrival = false, messengerCount = true, messengerParty = false, messengerRaid = true,
    messengerPets = true, messengerReducedMotion = true,
    theme = "dawnweaver", scale = 131, point = "TOPLEFT", x = 14, y = -29, vfx = false, vfxIntensity = 21, reducedMotion = true,
}
local b = { messengerPlacement = "outside", messengerPoint = "TOPRIGHT", messengerSide = "RIGHT", messengerX = -12, messengerY = 4 }
c.TwichUIDB.ui.echoes = a
Anchor(nil, "BOTTOMRIGHT", "BOTTOMRIGHT", 19, -6, "first profile overlay")
local snap = C.Snapshot()
c.TwichUIDB.ui.echoes = b
Anchor(nil, "LEFT", "RIGHT", -9, 4, "second profile retains its own outside placement")
Anchor(snap, "BOTTOMRIGHT", "BOTTOMRIGHT", 19, -6, "captured snapshot remains independent of profile switches")
local beforeReset = #notifications
C.ResetMessengerPlacement()
Check(#notifications == beforeReset + 1 and notifications[#notifications] == "messengerPlacementReset", "isolated reset emits one refresh notification")
Check(b.messengerPlacement == nil and b.messengerPoint == nil and b.messengerSide == nil and b.messengerX == nil and b.messengerY == nil,
    "placement reset clears precisely the active profile's placement fields")
Check(a.messengerPlacement == "overlay" and a.messengerPoint == "BOTTOMRIGHT" and a.messengerX == 19 and a.messengerY == -6,
    "reset leaves another profile's placement untouched")
c.TwichUIDB.ui.echoes = a
local preserved = {}
for key, value in pairs(a) do
    if key ~= "messengerPlacement" and key ~= "messengerPoint" and key ~= "messengerSide" and key ~= "messengerX" and key ~= "messengerY" then
        preserved[key] = value
    end
end
C.ResetMessengerPlacement()
Anchor(nil, "RIGHT", "LEFT", -3, 0, "placement reset restores defaults")
for key, value in pairs(preserved) do Check(a[key] == value, "placement reset preserves " .. key) end
Check(c.TwichUIDB.modules.echoesOfFaith == true, "placement reset preserves the feature switch")

if failures > 0 then print(failures .. " FAILED of " .. checks); os.exit(1) end
print("ECHOES PLACEMENT TESTS PASSED (" .. checks .. " checks)")
