dofile(TESTS .. "harness.lua")
-- Echoes of Faith's settings page: where it sits, that every row explains itself, that the settings reach the tracker's
-- configuration, and that the simulated preview's buttons drive the engine and end with the window.
dofile(TESTS .. "settings_mock.lua")
local failures = 0
local function Check(cond, msg) if not cond then failures = failures + 1; print("FAIL: " .. msg) end end

local c, S = SettingsClient({ name = "Rich" })
local R = c.TwichUI
local K, E, C, Sim = S.K, R.Echoes, R.EchoesConfig, R.EchoesSim

local page
for _, p in ipairs(S.pages) do if p.key == "echoesOfFaith" then page = p end end
Check(page and page.name == "Echoes of Faith" and page.group == "addons", "a page of its own")
local sw = S.variables.TWICHUI_echoesOfFaith
Check(sw and sw:GetValue() == false and sw:GetDefaultValue() == false, "off by default")
Check(R.Icons.Get(K.pages.echoesOfFaith.def.icon), "its icon exists")

for _, row in ipairs(K.pages.echoesOfFaith.rows) do
  if row.kind ~= "header" and row.kind ~= "status" then
    local tip = row:GetTooltip()
    Check(type(tip) == "string" and #tip > 15, (row.id or row.data.name or "?") .. " has a tooltip")
  end
end

-- the settings reach the configuration
local function Var(name) return S.variables["TWICHUI_" .. name] end
Var("echoesScale"):SetValue(140)
Check(C.Get("scale") == 140, "scale")
Var("echoesDebug"):SetValue(true)
Check(C.Get("debug") == true, "debug")
Var("echoesVisibility"):SetValue("combat")
Check(C.Get("visibility") == "combat", "visibility")
Var("echoesUnlocked"):SetValue(true)
Check(C.Get("unlocked") == true, "unlocked")
Var("echoesHideIdle"):SetValue(true)
Check(C.Get("hideIdle") == true, "hide idle")
Var("echoesOpacity"):SetValue(60)
Check(C.Get("opacity") == 60, "opacity")

-- Messenger preferences are optional, validated by the feature and independent of Dawnweaver.
Check(C.Get("messengerEnabled") == false and C.Get("messengerSize") == 28 and C.Get("messengerSide") == "LEFT", "messenger starts off with restrained placement")
Check(C.Get("messengerRaid") == false and C.Get("messengerPets") == false, "unaccepted raid and pet layouts stay opt-in")
C.Set("theme", "dawnweaver"); C.Set("vfxIntensity", 43); C.Set("reducedMotion", true)
local messengerValues = {
  Enabled = true, Size = 36, X = -12, Y = 8, Side = "RIGHT", Intensity = 52,
  Ambient = false, Arrival = false, Count = true, Party = false, Raid = true, Pets = true, ReducedMotion = true,
}
for suffix, value in pairs(messengerValues) do
  local setting = Var("echoesMessenger" .. suffix)
  Check(setting ~= nil, "messenger " .. suffix .. " registered")
  if setting then setting:SetValue(value) end
  Check(C.Get("messenger" .. suffix) == value, "messenger " .. suffix .. " reaches config")
end
Check(C.Get("theme") == "dawnweaver" and C.Get("vfxIntensity") == 43 and C.Get("reducedMotion"), "messenger edits preserve Dawnweaver")
Check(not C.Set("messengerSize", 15) and not C.Set("messengerSize", 65) and not C.Set("messengerSize", 28.5), "messenger size bounds and whole units")
Check(not C.Set("messengerX", math.huge) and not C.Set("messengerY", 0 / 0) and not C.Set("messengerX", -129), "messenger offsets reject nonfinite and out-of-range values")
Check(not C.Set("messengerSide", "CENTER") and not C.Set("messengerArrival", "yes"), "messenger choices reject invalid values")
c.TwichUIDB.ui.echoes.messengerIntensity = "bright"
Check(C.Get("messengerIntensity") == C.DEFAULTS.messengerIntensity and c.TwichUIDB.ui.echoes.messengerIntensity == "bright", "bad messenger storage falls back without destructive repair")
local snap = C.Snapshot()
Check(snap.messengerParty == false and snap.messengerAmbient == false, "explicit false preferences survive snapshot")
snap.messengerParty = true
Check(C.Get("messengerParty") == false, "snapshot cannot mutate preferences")

local messengerSizeRow = K.rowsById.echoesMessengerSize
Check(messengerSizeRow and not messengerSizeRow:Enabled() and #messengerSizeRow:DisabledReason() > 15, "messenger settings explain the parent requirement")
R:SetEnabled("echoesOfFaith", true)
Check(messengerSizeRow:Enabled(), "messenger choices enabled under their own switch")
C.Set("messengerEnabled", false)
Check(not messengerSizeRow:Enabled(), "messenger choices disabled without changing preferences")
Check(C.Get("messengerSize") == 36, "disabled choices keep their values")
C.Set("messengerEnabled", true)

local foundMessenger = false
for _, result in ipairs(R.SettingsSearch.Run("messenger size")) do
  if result.entry.row == messengerSizeRow and result.entry.page == "echoesOfFaith" then foundMessenger = true end
end
Check(foundMessenger, "search finds the messenger control without building frames")

-- the preview's buttons
local buttons = {}
for _, row in ipairs(K.pages.echoesOfFaith.rows) do if row.kind == "button" then buttons[row.data.name] = row end end
Check(buttons["Messenger preview"] and buttons["Divine Messenger defaults"], "messenger preview and isolated reset available")
local messengerPreview, messengerCalls = false, 0
R.EchoesMessenger = { Preview = function(on)
  messengerPreview = on == nil and not messengerPreview or on == true
  messengerCalls = messengerCalls + 1
end }
buttons["Messenger preview"].click()
Check(messengerPreview and messengerCalls == 1, "messenger preview routes to its renderer")
R.SettingsLauncher.Closed()
Check(not messengerPreview and messengerCalls == 2, "closing settings ends messenger preview")
buttons["Divine Messenger defaults"].click()
Check(not C.Get("messengerEnabled") and C.Get("messengerSize") == 28 and C.Get("messengerX") == 0 and C.Get("messengerSide") == "LEFT", "messenger reset restores its switch and placement")
Check(C.Get("theme") == "dawnweaver" and C.Get("vfxIntensity") == 43 and C.Get("scale") == 140 and C.Get("reducedMotion"), "messenger reset preserves existing displays")
R.EchoesMessenger = nil
buttons["Messenger preview"].click() -- optional renderer unavailable: the rest of settings remains usable
Check(buttons["Preview"] and buttons["Cast"] and buttons["Jump"] and buttons["Last charge"] and buttons["Expire"] and buttons["Hide auras"] and buttons["Cooldown done"], "a button for each simulated action")
Check(not E.IsPreview(), "no preview until asked")
buttons["Preview"].click()
Check(E.IsPreview(), "the preview starts")
buttons["Cast"].click()
Check(E.GetState().status == "active" and E.GetState().charges == 5, "Cast")
buttons["Jump"].click()
Check(E.GetState().charges == 4, "Jump")
buttons["Hide auras"].click()
Check(E.GetState().confidence == "estimated", "Hide auras")
buttons["Preview"].click()
Check(not E.IsPreview(), "the same button ends it")
buttons["Cast"].click()
Check(E.IsPreview(), "an action starts the preview on its own")

-- the reset restores everything but the switch and the place
C.SetPlace("TOP", 12, 34)
local reset = K.rowsById and (K.rowsById.echoesOfFaithReset)
for _, row in ipairs(K.pages.echoesOfFaith.rows) do if row.reset and row.click then reset = row end end
R.Interact = nil   -- no confirmation dialog in the stand-in client: the reset runs at once
if reset and reset.click then reset.click() end
Check(C.Get("scale") == 100 and C.Get("debug") == false and C.Get("point") == "TOP" and C.Get("x") == 12, "reset keeps the place")

if failures > 0 then print(failures .. " FAILED") os.exit(1) end
print("ECHOES OF FAITH SETTINGS PASSED")
