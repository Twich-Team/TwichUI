-- TwichUI's own action bars (actionbars/): the settings and geometry, the registry, and above all the handover: another
-- addon's bars always win, a failure leaves the game's bars in use, nothing happens in combat, and EllesmereUI's bars are
-- only given back to the characters they were taken from. The library and the secure frames are stand-ins here; the real
-- library over the game's own secure code runs in tools/simlab/actionbars.sh, and the rest needs the game.
local checks = 0
local function Check(cond, msg)
  checks = checks + 1
  if not cond then error("FAILED: " .. msg, 2) end
end

local combat, loaded, printed, dialog, reloads, toggles = false, {}, {}, nil, 0, {}
local bound, sent, clears = { ACTIONBUTTON1 = { "1", "SHIFT-Q" }, ACTIONBUTTON2 = { "2" } }, {}, 0
local events, notes = {}, {}
local addons = {}

InCombatLockdown = function() return combat end
issecretvalue = function(v) return v == "SECRET" end
UIParent = { GetWidth = function() return 1920 end, GetHeight = function() return 1080 end }
UnitName = function() return "Tester" end
GetRealmName = function() return "Realm" end
UnitGUID = function() return "Player-1" end
ReloadUI = function() reloads = reloads + 1 end
wipe = function(t) for k in pairs(t) do t[k] = nil end end
GetBindingKey = function(command) return unpack(bound[command] or {}) end
GetActionBarToggles = function() return unpack(toggles, 1, 7) end
GetActionInfo = function(slot) if slot == 1 then return "spell", 100 elseif slot == 2 then return "item", 200 elseif slot == 3 then return "SECRET", "SECRET" end end
C_Spell = { GetSpellName = function() return "Test Spell" end }
C_AddOns = { IsAddOnLoaded = function(name) return loaded[name] == true end,
  DisableAddOn = function(name, who) addons[#addons + 1] = "off " .. name .. " " .. who end,
  EnableAddOn = function(name, who) addons[#addons + 1] = "on " .. name .. " " .. who end }
SetActionBarToggles = function(...) toggles = { ... } end
hooksecurefunc = function(name, after)
  local real = _G[name]
  _G[name] = function(...) real(...) after(...) end
end
StaticPopupDialogs = {}
StaticPopup_Show = function(name) dialog = StaticPopupDialogs[name] end
TwichUIDB = { modules = {}, ui = {} }

local R = { Life = { Note = function(n) notes[#notes + 1] = n end }, Switches = { RequestReload = function() R_reload = true end } }
TwichUI = R
function R:On(event, fn) events[event] = events[event] or {} events[event][fn] = true end
function R:Off(event, fn) if events[event] then events[event][fn] = nil end end
function R:Enabled(key) return TwichUIDB.modules[key] == true end
function R:SetEnabled(key, on) TwichUIDB.modules[key] = on R.ActionBars.Refresh() end
function R.Print(fmt, ...) printed[#printed + 1] = fmt:format(...) end
local faults = 0
function R.Fault() faults = faults + 1 end
local function Fire(event, ...) for fn in pairs(events[event] or {}) do fn(event, ...) end end
local function Load(file) assert(loadfile(ROOT .. "actionbars/" .. file))() end
-- the Living Forge side of the bars has its own test (test_living_forge.lua)
R.ActionBarLight = { Start = function() end, Stop = function() end }

---------------------------------------------------------------------------
-- Settings and geometry
---------------------------------------------------------------------------
Load("Config.lua")
local A = R.ActionBars
Check(#A.BARS == 12 and A.byId.bar2.page == 6 and A.byId.bar4.page == 3, "the bars show the pages the game's own bars do")
local slots = {}
for _, bar in ipairs(A.BARS) do
  for n = 1, bar.page and 12 or 0 do
    local slot = (bar.page - 1) * 12 + n
    Check(not slots[slot], "no two bars share a slot")
    slots[slot] = true
  end
end
Check(A.Binding(A.byId.bar3, 4) == "MULTIACTIONBAR2BUTTON4" and A.Binding(A.byId.bar9, 4) == "CLICK TwichUIActionBar9Button4:Keybind"
  and A.Binding(A.byId.stance, 2) == "SHAPESHIFTBUTTON2", "each button has the game's binding, or its own")
Check(A.Get("bar1", "perLine") == 12 and A.Get("bar4", "perLine") == 1, "side bars stand upright")
Check(not A.Set("bar1", "size", 9) and not A.Set("bar1", "size", 40.5) and not A.Set("bar1", "nope", 1) and not A.Set("bar99", "size", 40)
  and not A.Set("bar1", "frame", "gold") and not A.Set("bar1", "keyColor", "red") and not A.Set("pet", "buttons", 11)
  and not A.Set("all", "perLine", 3), "bad settings are refused")
Check(A.Set("bar1", "size", 48) and TwichUIDB.ui.actionBars.bar1.size == 48, "a change is saved")
Check(A.Set("bar1", "size", 40) and TwichUIDB.ui.actionBars.bar1.size == nil, "a default is not")

-- the shared look, and a bar's own
A.Set("all", "size", 44)
Check(A.Get("bar1", "size") == 44 and A.Get("bar8", "size") == 44 and A.Get("pet", "size") == 32, "bars follow the shared look; small bars stay small")
A.Set("bar2", "size", 40)
Check(A.Get("bar2", "size") == 40 and A.Overrides("bar2") == 1 and A.Overrides("bar1") == 0, "a bar may leave it, even for the shipped value")
Check(A.UseShared("bar2") and A.Get("bar2", "size") == 44 and A.Overrides("bar2") == 0, "and return")
A.Set("bar2", "perLine", 6)
A.UseShared("bar2")
Check(A.Get("bar2", "perLine") == 6, "its shape is not part of the look")
A.Reset()
Check(A.Get("bar1", "size") == 40 and A.Get("bar2", "perLine") == 12, "a reset forgets it all")
local told = 0
A.OnChange(function() told = told + 1 end)
A.ApplyStyle("brass")
Check(told == 1 and A.StyleInUse() == "brass" and A.Get("bar3", "frame") == "brass", "a ready-made look is one change")
A.ApplyStyle("iron")
Check(A.StyleInUse() == "iron" and next(TwichUIDB.ui.actionBars.all) == nil, "the shipped look leaves nothing saved")
for old, new in pairs({ forged = "iron", class = "iron", color = "iron", gilt = "brass", leather = "brass" }) do
  TwichUIDB.ui.actionBars.all.frame = old
  Check(A.Get("bar2", "frame") == new and A.Get("all", "frame") == new and A.StyleInUse() == new, "a look that went becomes the closest trim")
end
TwichUIDB.ui.actionBars.all.frame = nil
Check(A.ArrangementInUse() == "game", "bars start as the game has them")
TwichUIDB.ui.actionBarPositions = { bar2 = { x = 5, y = 5 }, pet = { x = 6, y = 6 } }
local expanded = A.ARRANGEMENTS[4]
local preview = A.ArrangementPreview(expanded, 1920, 1080)
Check(#preview == 4 and preview[1].id == "bar1" and preview[2].id == "bar2" and preview[3].id == "bar4"
  and preview[4].id == "bar5" and preview[3].values.perLine == 6,
  "expanded previews the two centered rows and two wings on the existing action pages")
Check(A.Position("bar2") == 5 and A.ArrangementInUse() == "game", "the preview leaves the profile alone")
A.Arrange("expanded")
Check(A.ArrangementInUse() == "expanded" and A.Shown("bar2") and not A.Shown("bar3") and A.Shown("bar4") and A.Shown("bar5"),
  "applying expanded uses the pages shown in the preview")
Check(not TwichUIDB.ui.actionBarPositions.bar2 and TwichUIDB.ui.actionBarPositions.pet.x == 6, "and puts only those bars in their places")
for _, row in ipairs(preview) do
  Check(A.Position(row.id) == row.x and select(2, A.Position(row.id)) == row.y, "the applied placement matches its preview")
end
Check(A.IsPrimary("bar1") and A.IsPrimary("bar2") and not A.IsPrimary("bar4"), "both core rows have primary presence")
Check(A.Get("bar1", "fade") == "never" and A.Get("bar2", "fade") == "never" and A.Get("bar4", "livingRole") == "utility"
  and A.Get("bar5", "livingRole") == "combat", "the core stays whole and each wing gets its own visibility role")
local west, east = A.Position("bar4"), A.Position("bar5")
Check(west < 0 and east == -west, "the wings sit independently on opposite sides of the core")
A.Set("bar5", "enabled", "off")
Check(A.Position("bar4") == west and A.Position("bar1") == 0 and A.Position("bar2") == 0, "hiding one wing cannot move the others")
A.Set("bar1", "size", 56)
Check(A.Position("bar1") == 0 and A.Position("bar2") == 0 and A.Position("bar4") < west,
  "sections use the live core footprint when button sizes change")
local wide = A.ArrangementPreview(expanded, 3440, 1440)
Check(wide[1].x == 0 and wide[2].x == 0 and wide[3].x < 0 and wide[4].x == -wide[3].x,
  "ultrawide uses the same centered layout")
local narrower = A.ArrangementPreview(expanded, 800, 600)
Check(narrower[1].x == 0 and narrower[2].x == 0 and narrower[3].y > narrower[2].y and narrower[4].y > narrower[3].y,
  "a narrow effective screen stacks wings above the core instead of pushing them over it")
combat = true
Check(not A.Arrange("stacked") and not A.RestoreArrangement(TwichUIDB.ui.unlockUndo.data), "arrangement and undo wait out combat")
combat = false
Check(A.CanUndoArrangement() and A.RestoreArrangement(TwichUIDB.ui.unlockUndo.data)
  and A.Position("bar2") == 5 and A.Get("bar1", "size") == 56 and not TwichUIDB.ui.actionBarArrangement,
  "Undo restores the affected layout and keeps unrelated edits")
A.Set("bar1", "size", 40)
A.Arrange("stacked")
Check(A.ArrangementInUse() == "stacked" and A.Position("bar3") == 0 and not A.Shown("bar4"), "stacked places three centered rows")
A.Arrange("hybrid")
Check(A.ArrangementInUse() == "hybrid" and A.Get("bar5", "perLine") == 1 and A.Position("bar5") > 0,
  "hybrid combines centered rows, a wing and an independent column")
A.Arrange("game")
TwichUIDB.ui.actionBars.bar1 = {}
TwichUIDB.ui.actionBars.bar1.size = "big"
Check(A.Get("bar1", "size") == 40, "a damaged value reads as the default")
TwichUIDB.ui.actionBars.bar1 = nil
A.Set("bar1", "empties", false)
Check(A.Get("bar1", "empties") == false, "a saved false is a value")
A.Set("bar1", "empties", true)
local w, h = A.Footprint({ size = 40, spacing = 4, buttons = 12, perLine = 5 })
Check(w == 5 * 40 + 4 * 4 and h == 3 * 40 + 2 * 4, "rows wrap")
local x, y = A.Cell(7, { size = 40, spacing = 4, perLine = 5 })
Check(x == 44 and y == -44, "button 7 is second in the second row")
Check(A.Cell(1, { size = 40, spacing = 4, perLine = 5, buttons = 12, growLeft = true, growUp = true }) == 176
  and select(2, A.Cell(1, { size = 40, spacing = 4, perLine = 5, buttons = 12, growUp = true })) == -88, "or the other way round")
local x1, y1 = A.DefaultPosition("bar1")
Check(x1 == 0 and y1 > -540 and select(2, A.DefaultPosition("bar2")) == y1 + 44, "bars stack upwards by default")
Check(A.SetPosition("bar1", 10.4, 20.6) and A.Position("bar1") == 10 and select(2, A.Position("bar1")) == 21, "a place is kept in whole units")
Check(not A.SetPosition("bar1", 0 / 0, 1), "and never nonsense")
toggles = { true, false, false, true }
Check(A.Shown("bar1") and A.Shown("bar2") and not A.Shown("bar3") and A.Shown("bar5"), "the game's own choice of bars is followed")
A.Set("bar3", "enabled", "on") A.Set("bar2", "enabled", "off")
Check(A.Shown("bar3") and not A.Shown("bar2") and not A.Shown("bar9") and A.Shown("pet"), "until the player makes their own")
A.Set("bar3", "enabled", "game") A.Set("bar2", "enabled", "game")

---------------------------------------------------------------------------
-- The registry
---------------------------------------------------------------------------
Load("Registry.lua")
local B = R.ActionButtons
local heard = {}
B.OnChange(function(what, record) heard[#heard + 1] = what .. (record and record.id or "") end)
local function Button(slot, name) return { action = slot, GetName = function() return name end } end
local one = B.Add("bar1", 1, Button(1, "One"), "ACTIONBUTTON1")
local two = B.Add("bar1", 2, Button(2, "Two"), "ACTIONBUTTON2")
local three = B.Add("bar1", 3, Button(3, "Three"), "ACTIONBUTTON3")
Check(B.Get("bar1.1") == one and B.Of(one.button) == one and B.Bar("bar1")[2] == two, "found by name, frame and bar")
Check(B.Action(one).spell == 100 and B.Action(one).name == "Test Spell" and B.Action(two).item == 200, "says what a button holds")
Check(B.Action(three) == nil, "a hidden value is not an answer")
heard = {}
B.Refreshed(one.button) B.Refreshed(one.button)
Check(#heard == 1 and heard[1] == "contentbar1.1", "a redraw that changes nothing is not news")
one.button.action = 2
B.Refreshed(one.button)
Check(#heard == 2, "a new slot is")
one.button.action = 1
local held = { "stance", 100 }
local form = B.Add("stance", 1, Button(nil, "Form"), "SHAPESHIFTBUTTON1", function() return held[1], held[2] end)
Check(B.Action(form).kind == "stance" and B.Action(form).name == "Test Spell", "a stance says its spell")
held[2] = "SECRET"
Check(B.Action(form).spell == nil, "unless the game hides it")

-- the key text: a slot's own key while it still reaches it, else the player's binding for what it holds
Load("Library.lua")
local taken, custom = {}, nil
Check(R.ActionBarLibrary.KeyText("ACTIONBUTTON1", B.Action(one)) == "1", "a slot's key")
R.BindingEngine = { Takes = function(key) return taken[key] end, KeyFor = function(action) return action.spell == 100 and custom or nil end }
custom = "SHIFT-X"
Check(R.ActionBarLibrary.KeyText("ACTIONBUTTON1", B.Action(one)) == "1", "stays when there is a binding too")
taken["1"] = true
Check(R.ActionBarLibrary.KeyText("ACTIONBUTTON1", B.Action(one)) == "SQ", "a key a binding took is not shown; the next one is")
taken["SHIFT-Q"] = true
Check(R.ActionBarLibrary.KeyText("ACTIONBUTTON1", B.Action(one)) == "SX", "with none left, the binding's key")
Check(R.ActionBarLibrary.KeyText("ACTIONBUTTON9", B.Action(one)) == "SX" and R.ActionBarLibrary.KeyText("ACTIONBUTTON9") == nil, "also on a slot that never had one")
taken["2"] = true
Check(R.ActionBarLibrary.KeyText("ACTIONBUTTON2", B.Action(two)) == nil, "or nothing at all")
R.BindingEngine = nil

---------------------------------------------------------------------------
-- The handover
---------------------------------------------------------------------------
local drawnKeys, bindingsTold = {}, nil
R.Bindings = { OnChange = function(fn) bindingsTold = fn end }
local calls, buildOk, verifyOk, available, boom = {}, true, true, true, false
local function Call(name) calls[#calls + 1] = name end
local function Said() local s = table.concat(calls, " ") calls = {} return s end
R.ActionBarLibrary = { Available = function() return available, "no library" end, OnUpdate = function() end, CLICK = "Keybind",
  DrawKey = function(button) drawnKeys[button] = (drawnKeys[button] or 0) + 1 end }
R.ActionBarFrames = { headers = {}, Build = function() if boom then error("boom") end Call("build") return buildOk, "x" end,
  Verify = function() return verifyOk, "bar is incomplete" end, Layout = function() Call("layout") return not combat end,
  Keys = function(on) Call(on and "keys" or "nokeys") return true end, Show = function(on) Call(on and "show" or "hide") return true end,
  Lock = function() return true end, Grid = function() end, Ready = function() return ready ~= false end }
R.ActionBarSmall = { Count = function() return 0 end, Keys = function() end }
R.ActionBarFade = { Hold = function() end, Stop = function() end }
R.ActionBarTakeover = { Hide = function() Call("away") return true end, Restore = function() Call("restore") return true end }
Load("Adopt.lua")
Load("Main.lua")
Fire("PLAYER_LOGIN")
Check(A.status == "off" and Said() == "", "off does nothing at all")

loaded.Bartender4 = true
A.Choose("twichui")
Check(A.status == "off" and not R:Enabled("actionBars") and Said() == "", "another bar addon is asked to go first")
R:SetEnabled("actionBars", true)
Check(A.status == "other" and Said() == "", "and wins even when TwichUI's switch is on")
R:SetEnabled("actionBars", false)
loaded.Bartender4 = nil
Said()

A.Choose("twichui")
Check(A.status == "running" and Said() == "build layout show keys away", "the game's bars go away last, after ours are up")
bindingsTold("config")
Check(not next(drawnKeys), "a changed binding is first applied")
bindingsTold("state")
Check(drawnKeys[one.button] == 1 and not drawnKeys[form.button], "then the bars' key text follows")
two.button.action = 1
B.Refreshed(two.button)
Check(drawnKeys[two.button] == 2 and drawnKeys[one.button] == 1, "and so it does when a button holds something else")
two.button.action = 2
A.Set("bar1", "spacing", 6)
Check(Said() == "layout show keys", "a setting is applied at once")
ready = false
A.Set("bar9", "enabled", "on")
Check(Said() == "build layout show keys away", "a bar turned on is made first")
ready = true
A.Set("bar9", "enabled", "off") Said()
SetActionBarToggles(unpack(toggles, 1, 7))
Check(Said():find("layout"), "a bar turned on or off in the game's options follows at once")
combat = true
Check(not A.Choose("game") and A.status == "running", "no change of hands in combat")
A.Set("bar1", "spacing", 4)
Check(events.PLAYER_REGEN_ENABLED and next(events.PLAYER_REGEN_ENABLED), "a setting changed in combat waits")
combat = false
Said()
Fire("PLAYER_REGEN_ENABLED")
Check(Said():find("layout") and not next(events.PLAYER_REGEN_ENABLED), "and is applied once, after")
A.Choose("game")
Check(A.status == "off" and Said() == "nokeys hide restore", "the game's bars and keys come back at once")
Check(not next(events.UPDATE_BINDINGS or {}), "nothing listens while off")

for _, case in ipairs({ function() available = false end, function() verifyOk = false end, function() boom = true end }) do
  available, verifyOk, boom = true, true, false
  case()
  A.Choose("twichui")
  Check(A.status == "failed" and Said():find("nokeys hide restore$"), "a failure leaves the game's bars in use")
  Check(printed[#printed]:find("game's own bars are in use", 1, true), "and says so")
  R:SetEnabled("actionBars", false)
  Said()
end
Check(faults == 1, "an error is reported to the Support Center")
available, verifyOk, boom = true, true, false

combat = true
R:SetEnabled("actionBars", true)
Check(A.status == "waiting" and Said() == "", "switched on in combat, it waits")
combat = false
Fire("PLAYER_REGEN_ENABLED")
Check(A.status == "running", "and starts after")
R:SetEnabled("actionBars", false)
Said()

loaded.EllesmereUIActionBars = true
available = false
A.Choose("twichui")
Check(not dialog and #addons == 0 and printed[#printed]:find("can't start", 1, true), "EllesmereUI's bars are never given up for some that can't start")
available = true
A.Choose("twichui")
Check(dialog and #addons == 0 and not R:Enabled("actionBars"), "EllesmereUI's bars are only turned off by the player's click")
dialog.OnAccept()
Check(addons[1] == "off EllesmereUIActionBars Player-1" and reloads == 1 and A.TookFromEllesmere(), "for this character, and remembered")
Check(A.status == "other" and Said() == "", "nothing of ours runs until the reload")
loaded.EllesmereUIActionBars = nil
dialog = nil
A.Choose("game")
Check(dialog and #addons == 1, "going back offers them again")
dialog.OnAccept()
Check(addons[2] == "on EllesmereUIActionBars Player-1" and TwichUIDB.actionBars == nil, "and forgets")
dialog = nil
A.Choose("game")
Check(dialog == nil, "a character that never handed anything over is not asked")

-- no bar is lost on the way over from EllesmereUI
local saved = TwichUIDB.ui
local function Switch(theirs, frames, alt)
  TwichUIDB.ui, TwichUIDB.actionBars, EllesmereUIDB, dialog, addons = {}, nil, theirs, nil, {}
  loaded.EllesmereUIActionBars = true
  for _, bar in ipairs(A.BARS) do
    local key = bar.id == "bar1" and "MainBar" or bar.kind == "stance" and "StanceBar" or bar.kind and "PetBar" or "Bar" .. bar.index
    local f = frames and { x = 960, y = 100, w = 12 * 30 + 11 * 2, shown = true }
    if f then
      for k, v in pairs(frames[key] or {}) do f[k] = v end
      function f:IsShown() return self.shown end function f:GetCenter() return self.x, self.y end
      function f:GetWidth() return self.w end function f:GetEffectiveScale() return 1 end
    end
    _G["EABBar_" .. key] = f
  end
  A.Choose("twichui")
  if alt then dialog.OnAlt() elseif alt == false then dialog.OnAccept() end
  loaded.EllesmereUIActionBars = nil
end
local function Theirs()
  local bars = { StanceBar = { numIcons = 10, buttonPadding = 2 }, PetBar = { numIcons = 10, buttonPadding = 2, alwaysHidden = true } }
  for i = 1, 10 do bars[i == 1 and "MainBar" or "Bar" .. i] = { numIcons = 12, numRows = 1, buttonPadding = 2, barVisibility = "always", growDirection = "up" } end
  local function Set(key, t) for k, v in pairs(t) do bars[key][k] = v end end
  Set("Bar2", { numRows = 2, barVisibility = "mouseover", mouseoverEnabled = true, mouseoverAlpha = 0 })
  Set("Bar3", { orientation = "vertical", numIcons = 6, barVisibility = "in_combat" })
  Set("Bar4", { barVisibility = "never", alwaysHidden = true })
  Set("Bar5", { enabled = false })
  Set("Bar6", { barVisibility = "solo", mouseoverAlpha = 0.5 })
  Set("Bar7", { barVisibility = "in_combat", mouseoverEnabled = true, mouseoverAlpha = 0 })
  Set("Bar10", { barVisibility = "never", alwaysHidden = true })
  return { activeProfile = "Mine", profiles = { Mine = { addons = { EllesmereUIActionBars = { bars = bars } } } } }
end
local function Copy(v) if type(v) ~= "table" then return tostring(v) end
  local keys, out = {}, {} for k in pairs(v) do keys[#keys + 1] = tostring(k) end table.sort(keys)
  for _, k in ipairs(keys) do out[#out + 1] = k .. "=" .. Copy(v[k]) end return "{" .. table.concat(out, ",") .. "}" end
UIParent.GetEffectiveScale = function() return 1 end
toggles = { true, true, true, true }
local away, theirs = { shown = false }, Theirs()
local frames = { Bar2 = { x = 500, y = 300, w = 6 * 36 + 5 * 2 }, Bar3 = { w = 32 }, Bar4 = away, Bar5 = away, Bar10 = away, PetBar = away, StanceBar = { w = 30 } }   -- no stance known
local was = Copy(theirs)
Switch(theirs, frames)
Check(dialog.button3 and #addons == 0 and TwichUIDB.ui.actionBars == nil, "both layouts are offered, and looking changes nothing")
Switch(theirs, frames, false)
Check(A.Shown("bar2") and A.Shown("bar9") and not A.Shown("bar4") and not A.Shown("bar5") and not A.Shown("bar10") and not A.Shown("pet"), "their layout brings the bars they showed")
Check(A.Position("bar2") == -460 and select(2, A.Position("bar2")) == -240 and A.Get("bar2", "perLine") == 6 and A.Get("bar2", "size") == 36
  and A.Get("bar1", "size") == 30 and A.Get("bar1", "spacing") == 2 and A.Get("bar2", "growUp"), "where they were, as big, in as many rows")
Check(A.Get("bar2", "fade") == "mouse" and A.Get("bar3", "show") == "combat" and A.Get("bar3", "perLine") == 1 and A.Get("bar3", "buttons") == 6
  and A.Get("bar6", "show") == "always" and A.Get("bar6", "opacity") == 50, "shown when they were; a rule without an equal shows the bar")
Check(A.Get("bar7", "show") == "combat" and A.Get("bar7", "opacity") == 100, "a bar with both rules is never left faint")
Check(dialog.button3 and A.Shown("stance") and A.Get("stance", "size") == 30, "a character without stances still keeps the rest")
Check(Copy(theirs) == was and addons[1]:find("^off"), "their settings are never written")
Switch(theirs, frames, true)
Check(A.Shown("bar2") and A.Shown("bar9") and not A.Shown("bar4") and not A.Shown("pet") and A.Get("bar2", "perLine") == 12 and not TwichUIDB.ui.actionBarPositions,
  "TwichUI's layout has the same bars on")
local info = GetActionInfo
GetActionInfo = function(slot) if slot == 25 then return "spell", 1 elseif slot == 150 then return "SECRET" end end
toggles = {}
frames.Bar7 = { x = "SECRET" }
for _, broken in ipairs({ {}, { nil, frames }, { { profiles = 3 }, {} } }) do
  Switch(broken[1], broken[2], false)
  Check(not dialog.button3 and dialog.text:find("could not be read", 1, true) and A.Shown("bar4") and A.Shown("bar6") and not A.Shown("bar3"),
    "unreadable, it says so and turns on every bar that holds something")
end
frames.Bar7 = nil
-- their action bars already off: the same layout from what is saved, with defaults left out as they leave them
local kept = { MainBar = { overrideNumIcons = 10, barVisibility = "in_combat", buttonWidth = 34, buttonHeight = 34 }, Bar2 = { numIcons = 10 }, Bar3 = { alwaysHidden = true } }
local savedOnly = { profiles = { Default = { addons = { EllesmereUIActionBars = { bars = kept,
  barPositions = { MainBar = { point = "CENTER", relPoint = "CENTER", x = 0, y = -120 }, Bar2 = { point = "BOTTOM", relPoint = "BOTTOM", x = 20, y = 200 } } } } } } }
for i = 1, 10 do _G["EABBar_" .. (i == 1 and "MainBar" or "Bar" .. i)] = nil end
EllesmereUIDB, TwichUIDB.ui = savedOnly, { actionBars = { all = { frame = "brass" }, bar3 = { proc = "ants" } }, actionBarPositions = { bar4 = { x = 7, y = 8 } } }
Check(R.ActionBarAdopt.Available(), "their layout can be brought over later too")
local lost = R.ActionBarAdopt.Apply(R.ActionBarAdopt.Read())
Check(A.Get("bar1", "buttons") == 10 and A.Get("bar1", "size") == 34 and A.Get("bar1", "show") == "combat" and select(2, A.Position("bar1")) == -120, "with its place and number of buttons")
Check(A.Get("bar2", "buttons") == 10 and A.Position("bar2") == 20 and select(2, A.Position("bar2")) == -540 + 200 + 23, "from any point of the screen")
Check(A.Shown("bar4") and A.Position("bar4") == 7 and lost[1] == "Action Bar 4", "a bar without a place stays put, and is named")
Check(not A.Shown("bar3") and not A.Shown("bar9") and A.Get("bar1", "frame") == "brass" and A.Get("bar3", "proc") == "ants", "and nothing else is lost")
savedOnly.unlockAnchors = { Bar4 = { target = "Bar5", side = "LEFT", offsetX = -2, offsetY = 0 }, Bar5 = { target = "Bar2", side = "TOP", offsetX = 0, offsetY = 2 },
  Bar6 = { target = "Bar7", side = "TOP" }, Bar7 = { target = "Bar6", side = "TOP" } }
R.ActionBarAdopt.Apply(R.ActionBarAdopt.Read())
Check(A.Position("bar5") == 20 and select(2, A.Position("bar5")) == -540 + 200 + 23 + 45 + 2, "a bar hanging on another is placed from it")
Check(A.Position("bar4") < A.Position("bar5") - 500, "through a chain too, and a circle does no harm")
local place, small = savedOnly.profiles.Default.addons.EllesmereUIActionBars, R.ActionBarSmall
kept.StanceBar = { buttonWidth = 28, buttonPadding = 4 }
place.barPositions.StanceBar = { point = "RIGHT", relPoint = "CENTER", x = -200, y = -290 }
_G.EABBar_StanceBar = nil
R.ActionBarSmall = { Count = function() return 3 end }
Check(R.ActionBarAdopt.Read().stance.x == -246, "a stance bar kept by its edge is as long as the stances known")
R.ActionBarSmall = small
bound.EUI_BAR9_BUTTON3 = { "F9" }
Switch(theirs)
Check(dialog.text:find("bars 9 and 10", 1, true), "keys only EllesmereUI can press are named")
bound.EUI_BAR9_BUTTON3, GetActionInfo, EllesmereUIDB, dialog, TwichUIDB.ui = nil, info, nil, nil, saved

---------------------------------------------------------------------------
-- Sharing: a look and a layout, never a place, a key or the switch
---------------------------------------------------------------------------
Load("Share.lua")
local SH = R.ActionBarShare
local before = TwichUIDB.ui.actionBars
TwichUIDB.ui.actionBars = { all = { frame = "leather", font = "Bad" }, bar2 = { enabled = "on", nonsense = 1 } }
local sent = SH.export()
Check(sent.bars.all.frame == "brass" and sent.bars.bar2.enabled == "on" and sent.bars.bar2.nonsense == nil and SH.count() == 3, "only valid settings leave")
sent.bars.all.frame = "gold"
Check(SH.clean(sent) == nil, "an unknown value refuses it all")
sent.bars.all.frame, sent.bars.all.frameColor = "gilt", "ffffffff"
Check(SH.clean({ bars = { bar77 = { size = 40 } } }) == nil and SH.clean({ bars = { all = { font = "|Tx|t" } } }) == nil
  and SH.clean({ bars = { all = { buttons = 3 } } }) == nil and SH.clean({ bars = {} }) == nil and SH.clean("x") == nil, "nor bars, markup or shapes that don't belong")
local clean, values = SH.clean(sent)
Check(values == 3, "a good one passes")
TwichUIDB.ui.actionBars = { all = { frame = "minimal" }, bar3 = { size = 50 } }
local plan = SH.plan(clean)
Check(#plan == 3 and #(SH.review(clean)) == 3, "the review names every bar that changes")
Check(TwichUIDB.ui.actionBars.bar3.size == 50, "and changes nothing")
local undo = SH.apply(clean, plan)
Check(A.Get("bar1", "frame") == "brass" and A.Get("bar3", "size") == 40, "applying gives the sender's bars")
clean.bars.all.frame = "none"
Check(A.Get("bar1", "frame") == "brass", "of its own")
Check(SH.restore(undo) == 3 and A.Get("bar1", "frame") == "minimal" and A.Get("bar3", "size") == 50, "undo is exact")
TwichUIDB.ui.actionBars = before

---------------------------------------------------------------------------
-- Keys: mirrored, never saved, and the event the mirroring causes ends there
---------------------------------------------------------------------------
CreateFrame = function() return {} end
ClearOverrideBindings = function() clears = clears + 1 sent = {} end
SetOverrideBindingClick = function(_, priority, key, name, click) sent[key] = name .. ":" .. click Check(priority == false, "ordinary priority") end
R.ActionBarLook = {}
Load("Bars.lua")
local S = R.ActionBarFrames
S.Keys(true)
Check(sent["1"] == "One:Keybind" and sent["SHIFT-Q"] == "One:Keybind" and sent["2"] == "Two:Keybind", "every key of a slot goes to our button")
S.Keys(true)
Check(clears == 1, "unchanged keys are left alone")
S.Keys(false)
Check(clears == 2 and next(sent) == nil, "given back")
Check(S.CONDITION:find("^%[overridebar%]") and S.CONDITION:find("%[bar:6%] 6; %[bonusbar:1%] 7;") and S.CONDITION:find(" 1$"), "special bars first, then the page, then the stance")

Check(S.Pages() == S.CONDITION, "no turns unless they are chosen")
A.Set("bar1", "turnShift", "bar2")
A.Set("bar1", "turnFriend", "bar9")
Check(S.Pages() == S.CONDITION:gsub("special; ", "special; [mod:shift] 6; [@target,help,nodead] 2; ", 1), "a held key or a friendly target turns the page, after a vehicle's bar")
Check(not A.Set("bar1", "turnShift", "bar1") and not A.Set("bar1", "turnShift", "pet"), "only to another bar of actions")
A.Reset()

Load("Library.lua")
local L = R.ActionBarLibrary
Check(L.ShortKey("SHIFT-1") == "S1" and L.ShortKey("CTRL-ALT-MOUSEWHEELUP") == "CAWU" and L.ShortKey("BUTTON4") == "M4" and L.ShortKey(nil) == nil, "keys are shortened")
Check(L.Available() == false, "without the library there is nothing to use")
local given = {}
LibStub = function() return { CreateButton = function() return { SetAttribute = function(_, name, value) given[name] = value end } end } end
L.Create("TwichTest", 1, {}, "ACTIONBUTTON1")
Check(given.checkselfcast and given.checkfocuscast and given.checkmouseovercast, "self-cast, focus-cast and mouseover casting work as on the game's buttons")
LibStub = nil

---------------------------------------------------------------------------
-- The game's bars put away: the way out of a vehicle or a flight is a child of the main one and has to stay
---------------------------------------------------------------------------
local function Native(parent, ...)
  local f = { alpha = 1, mouse = true, parent = parent, strata = "MEDIUM", kids = { ... } }
  function f:GetAlpha() return self.alpha end function f:SetAlpha(a) self.alpha = a end
  function f:GetParent() return self.parent end function f:SetParent(p) self.parent = p end
  function f:IsMouseEnabled() return self.mouse end function f:EnableMouse(on) self.mouse = on end
  function f:GetFrameLevel() return self.level or 1 end function f:SetFrameLevel(n) self.level = n end
  function f:GetFrameStrata() return self.strata end function f:SetFrameStrata(s) self.strata = s end
  function f:SetIgnoreParentAlpha(on) self.own = on end
  function f:GetChildren() return unpack(self.kids) end function f:HookScript() end
  function f:SetAllPoints() end function f:Hide() end
  return f
end
CreateFrame = function() return Native() end
local arrow = Native()
MainMenuBarVehicleLeaveButton = Native()
MainActionBar, MultiBarBottomLeft = Native(UIParent, arrow, MainMenuBarVehicleLeaveButton), Native(UIParent)
StatusTrackingBarManager, MicroMenuContainer, BagsBar = Native(UIParent), Native(UIParent), Native(UIParent)
BagsBar.level = 52
Load("Takeover.lua")
local T, exit = R.ActionBarTakeover, MainMenuBarVehicleLeaveButton
combat = true
Check(not T.Hide() and MainActionBar.alpha == 1, "nothing is put away in combat")
combat = false
Check(T.Hide() and MainActionBar.alpha == 0 and not arrow.mouse and MultiBarBottomLeft.parent ~= UIParent, "the game's bars go")
Check(StatusTrackingBarManager.parent ~= UIParent and MicroMenuContainer.parent ~= UIParent and BagsBar.parent ~= UIParent,
  "with the experience bar, the micro menu and the bag bar")
BagsBar.parent = UIParent
Check(T.Hide() and BagsBar.parent ~= UIParent, "also when the game brought one back")
Check(exit.own and exit.mouse and exit.strata == "HIGH", "the way out of a vehicle stays, over our bars")
Check(T.Restore() and MainActionBar.alpha == 1 and arrow.mouse and MultiBarBottomLeft.parent == UIParent and not exit.own and exit.strata == "MEDIUM", "all of it comes back as it was")
Check(StatusTrackingBarManager.parent == UIParent and MicroMenuContainer.parent == UIParent and BagsBar.parent == UIParent and BagsBar.level == 52,
  "the experience bar, the micro menu and the bag bar too")
print("test_action_bars: " .. checks .. " checks PASSED")
