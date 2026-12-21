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
Check(page and page.name == "Echoes of Faith" and page.group == "combat", "a page of its own")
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

-- the preview's buttons
local buttons = {}
for _, row in ipairs(K.pages.echoesOfFaith.rows) do if row.kind == "button" then buttons[row.data.name] = row end end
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
