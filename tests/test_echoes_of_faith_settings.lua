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
  Enabled = true, Size = 36, X = -12, Y = 8, Side = "RIGHT", Intensity = 52, Placement = "overlay", Point = "TOPRIGHT",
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
Check(messengerSizeRow and messengerSizeRow:Enabled() and not E.Available(), "messenger appearance stays editable while off on a non-Priest")
local enableRow = K.rowsById.echoesMessengerEnabled
Check(enableRow and not enableRow:Enabled() and #enableRow:DisabledReason() > 15, "live enable control explains Priest and master requirements")
R:SetEnabled("echoesOfFaith", true)
Check(messengerSizeRow:Enabled() and not enableRow:Enabled(), "appearance remains independent of live eligibility")
C.Set("messengerEnabled", false)
Check(messengerSizeRow:Enabled(), "turning messenger off keeps appearance controls usable")
Check(C.Get("messengerSize") == 36, "turning messenger off keeps appearance values")
C.Set("messengerEnabled", true)
Check(K.rowsById.echoesMessengerPoint:Shown() and not K.rowsById.echoesMessengerSide:Shown(), "on-frame placement reveals points and hides outer side")
C.Set("messengerPlacement", "outside")
Check(not K.rowsById.echoesMessengerPoint:Shown() and K.rowsById.echoesMessengerSide:Shown(), "outside placement reveals side and hides point")
Check(C.Get("messengerSide") == "RIGHT" and C.Get("messengerPoint") == "TOPRIGHT", "switching placement retains both location preferences")
C.Set("messengerPlacement", "overlay")

local tasks = R.SettingsDesign.Tasks(K.pages.echoesOfFaith)
Check(tasks and #tasks == 4 and tasks[1][1] == "Overview" and tasks[2][1] == "Messenger" and tasks[3][1] == "Dawnweaver" and tasks[4][1] == "Tracker & tests", "four focused task views reuse the stable page")
Check(R.SettingsDesign.TaskFor(K.pages.echoesOfFaith, messengerSizeRow.section:GetName()) == "Messenger", "search target belongs to Messenger task")
Check(R.SettingsDesign.TaskFor(K.pages.echoesOfFaith, K.rowsById.echoesVfxIntensity.section:GetName()) == "Dawnweaver", "legacy Dawnweaver setting belongs to portrait task")
Check(R.SettingsDesign.TaskFor(K.pages.echoesOfFaith, K.rowsById.echoesDebug.section:GetName()) == "Tracker & tests", "legacy debug setting remains in tools")

local foundMessenger = false
for _, result in ipairs(R.SettingsSearch.Run("messenger size")) do
  if result.entry.row == messengerSizeRow and result.entry.page == "echoesOfFaith" then foundMessenger = true end
end
Check(foundMessenger, "search finds the messenger control without building frames")

-- the preview's buttons
local buttons = {}
for _, row in ipairs(K.pages.echoesOfFaith.rows) do if row.kind == "button" then buttons[row.data.name] = row end end
local companion, arrivalCalls = R.SettingsCompanion, 0
R.SettingsCompanion = { PlayEchoesArrival = function() arrivalCalls = arrivalCalls + 1; return true end }
C.Set("messengerArrival", true); C.Set("messengerReducedMotion", false)
local featureBeforeArrival = R:Enabled("echoesOfFaith")
R:SetEnabled("echoesOfFaith", false)
Check(buttons["Arrival sample"] and buttons["Arrival sample"]:Enabled(), "arrival sample remains available while live tracking is off")
local enabledBeforeArrival = R:Enabled("echoesOfFaith")
buttons["Arrival sample"].click()
Check(arrivalCalls == 1 and R:Enabled("echoesOfFaith") == enabledBeforeArrival, "arrival button routes only to private sample without enabling tracking")
C.Set("messengerReducedMotion", true)
Check(not buttons["Arrival sample"]:Enabled(), "reduced motion disables arrival replay")
C.Set("messengerReducedMotion", false); C.Set("messengerArrival", false)
Check(not buttons["Arrival sample"]:Enabled() and #buttons["Arrival sample"]:DisabledReason() > 15, "arrival replay explains its disabled effect requirement")
R:SetEnabled("echoesOfFaith", featureBeforeArrival)
R.SettingsCompanion = companion
Check(buttons["Messenger preview"] and buttons["Divine Messenger defaults"], "messenger preview and isolated reset available")
local messengerPreview, messengerCalls = false, 0
R.EchoesMessenger = { IsPreview = function() return messengerPreview end, Preview = function(on)
  messengerPreview = on == nil and not messengerPreview or on == true
  messengerCalls = messengerCalls + 1
end }
buttons["Messenger preview"].click()
Check(messengerPreview and messengerCalls == 1, "messenger preview routes to its renderer")
R.SettingsLauncher.Closed()
Check(not messengerPreview and messengerCalls == 2, "closing settings ends messenger preview")
buttons["Messenger position"].click()
Check(C.Get("messengerPlacement") == "outside" and C.Get("messengerPoint") == "CENTER" and C.Get("messengerSide") == "LEFT" and C.Get("messengerX") == 0 and C.Get("messengerY") == 0, "placement reset restores only attachment and offsets")
Check(C.Get("messengerSize") == 36 and C.Get("messengerEnabled") == true and C.Get("messengerParty") == false and C.Get("vfxIntensity") == 43, "placement reset keeps size, enable, visibility and Dawnweaver")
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

-- The real Companion controller over private fake surfaces: tests routing and cleanup,
-- not WoW rendering, native aura behavior or subjective artwork quality.
do
  local function Frame()
    local f = { shown = false }
    for _, method in ipairs({ "SetSize", "SetPoint", "ClearAllPoints", "SetAllPoints", "SetWidth", "SetWordWrap", "SetFrameStrata", "SetToplevel", "SetClampedToScreen", "EnableMouse", "SetClipsChildren" }) do f[method] = function() end end
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    function f:IsShown() return self.shown end
    function f:SetShown(on) self.shown = on end
    function f:SetText(text) self.text = text end
    function f:SetChoices(choices) self.choices = choices end
    function f:SetValue(value) self.value = value end
    return f
  end
  local view = { page = { key = "echoesOfFaith" }, task = "Overview" }
  local open, created, draws, stopped, external, arrivals = true, 0, 0, 0, false, 0
  local configChange, profileChange, profileApply, close
  local cr = { Perf = { on = false }, SettingsWidgets = {}, SettingsMaterial = {} }
  local W, Mat = cr.SettingsWidgets, cr.SettingsMaterial
  W.Text = Frame
  W.Button = function(_, _, _, _, onClick) local f = Frame(); f.text = Frame(); f.click = onClick; return f end
  W.Dropdown = function(_, _, onPick) local f = Frame(); f.pick = onPick; return f end
  for _, method in ipairs({ "Companion", "HeaderBand", "PanelFace" }) do Mat[method] = function() end end
  Mat.ReminderFont = function(frame) return frame end
  Mat.FrameConnector = Frame
  cr.Interact = { Tip = function() end }
  cr.RemindersPreview = { Place = function(f) f.placement = "right" end, RestoreAnchor = function() end }
  cr.SettingsUI = { IsPageActive = function() return open end, View = function() return view end, Navigate = function() end }
  cr.EchoesConfig = { Subscribe = function(fn) configChange = fn end }
  cr.Profiles = { OnChange = function(fn) profileChange = fn end, OnApply = function(_, _, fn) profileApply = fn end }
  cr.OnSettingsClosed = function(fn) close = fn end
  cr.EchoesMessenger = { IsPreview = function() return external end, Preview = function(on) external = on end }
  cr.EchoesPreview = { Create = function()
    created = created + 1
    local scene = { frame = Frame() }
    function scene:Draw(mode, charges) draws = draws + 1; self.mode, self.charges = mode, charges; return true end
    function scene:Stop() stopped = stopped + 1 end
    function scene:Arrival() arrivals = arrivals + 1; return true end
    return scene
  end }
  local env = setmetatable({ TwichUI = cr, CreateFrame = Frame, UIParent = Frame() }, { __index = _G })
  local chunk = assert(loadfile(REPO .. "TwichUI_Settings/Companion.lua")); setfenv(chunk, env); chunk()
  local companion = cr.SettingsCompanion
  cr.SettingsUI.Layout = function() companion.Update(view) end
  companion.Update(view)
  local scene = companion.EchoesScene()
  Check(scene and scene.mode == "messenger" and scene.charges == 3 and created == 1, "companion lazily creates one private Messenger sample")
  Check(companion.PlayEchoesArrival() and arrivals == 1, "arrival replay calls only the active private Messenger scene")
  companion.Frame().pick.pick("dawnweaver:1")
  Check(scene.mode == "dawnweaver" and scene.charges == 1, "Overview sample selector changes private mode and charge count")
  Check(not companion.PlayEchoesArrival() and arrivals == 1, "portrait sample cannot replay Messenger arrival")
  view.task = "Messenger"; companion.Update(view)
  Check(scene.mode == "messenger", "Messenger task selects its own sample")
  view.task = "Dawnweaver"; companion.Update(view)
  Check(scene.mode == "dawnweaver", "Dawnweaver task selects a private portrait sample")
  local before = draws
  configChange(); profileChange(); profileApply()
  Check(draws == before + 3 and created == 1, "config and profile changes redraw the existing scene")
  companion.HideEchoesPreview(); external = true
  before = draws; configChange()
  Check(companion.Active() == nil and draws == before and external, "legacy preview mutes companion across appearance refreshes")
  Check(not companion.PlayEchoesArrival() and arrivals == 1, "hidden companion cannot replay arrival")
  companion.Toggle(view)
  Check(companion.Active() == "echoesOfFaith" and not external, "deliberately showing companion closes the external sample")
  open = false; close(); before = draws; configChange(); profileApply()
  Check(companion.Active() == nil and draws == before and stopped > 0, "close stops scene and hidden updates cannot resurrect it")
  open = true; companion.Update(view)
  Check(companion.EchoesScene() == scene and created == 1 and companion.SceneCount() == 1, "reopen reuses the bounded private scene")
end

if failures > 0 then print(failures .. " FAILED") os.exit(1) end
print("ECHOES OF FAITH SETTINGS PASSED")
