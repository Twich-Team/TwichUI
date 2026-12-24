dofile(TESTS .. "harness.lua")
dofile(TESTS .. "settings_mock.lua")
-- Whole-setup sharing and TwichUI 2.5: 2.5 refuses TwichUI's settings once the groups it knows hold more than 1,000
-- values, so those groups must not grow. What came later (Timeflow, Echoes of Faith sounds, the rest of Auraweave)
-- travels in groups of its own, which 2.5 skips. Offline only: nothing here is the game.

local failures = 0
local function Check(cond, msg)
  if not cond then failures = failures + 1; print("FAIL: " .. msg) end
end

local function Boot(name)
  local c = SettingsClient({ name = name, beforeInit = function(c)
    c.print = function() end
    c.InCombatLockdown = function() return false end
  end })
  return c
end

local function Count(t)
  local n = 0
  for _, v in pairs(t) do
    if type(v) == "table" then n = n + Count(v) else n = n + 1 end
  end
  return n
end

-- The fixed settings of every group TwichUI 2.5.9 knows (restock, rules, phrases and weights are your own lists).
local KNOWN_TO_25 = { general = 10, notifications = 14, notificationLook = 68, qol = 1, markers = 6, markerBar = 27,
  markerOrder = 16, food = 18, camping = 103, auction = 3, restock = 10, chatClean = 1, chatCleanRules = 16,
  classBars = 42, classBarsLook = 7, healerWatch = 59, healerWatchBar = 7, healerWatchPhrases = 6, buffBack = 24,
  buffBackLook = 7, barGlows = 1, targetArt = 43, echoesOfFaith = 18, executeRange = 8, classPortrait = 8, hazard = 8,
  cozyBag = 5, adventure = 21, adventureTrackerLook = 15, chronicle = 12, chronicleLook = 36, pins = 31,
  pinsLook = 30, navigation = 41, worldMap = 14, gear = 8, mage = 61, skins = 3, restedxp = 61 }

local A = Boot("Rich")
local TC, R = A.TwichUI.TwichConfig, A.TwichUI
local AC, TF = R.AuraweaveConfig, R.TimeflowConfig
for _, g in ipairs(TC.Groups()) do
  if KNOWN_TO_25[g.id] and not g.custom then
    Check(#g.fields <= KNOWN_TO_25[g.id],
      ("group %s has %d settings, 2.5 counted %d: put new settings in a new group"):format(g.id, #g.fields, KNOWN_TO_25[g.id]))
  end
end

-- the sender changes something in each new group
Check(TF.Set("width", 500) and TF.Set("readySound", "none") and TF.Set("textColor", "FF112233"), "Timeflow settings set")
Check(TF.Set("frameScale", 120) and TF.Set("x", 55), "Timeflow place set")
Check(TF.SetRule("Fade", "track", false) and TF.SetRule("Fade", "lane", "utility") and TF.SetRule("Mind Blast", "sound", true),
  "Timeflow ability choices set")
Check(TF.SetRule("Fade", "removed", true) and TF.SetRule("Mind Blast", "outline", "thick")
  and TF.SetRule("Mind Blast", "shadow", false), "newer ability choices set")
A.TwichUIDB.ui.echoes = A.TwichUIDB.ui.echoes or {}
A.TwichUIDB.ui.echoes.soundJump = R.EchoesConfig.DEFAULTS.soundJump
Check(AC.Set("groupSpacing", 9) and AC.Set("fillColor", "FF445566") and AC.Set("playerEnabled", true), "Auraweave studio set")
Check(AC.Set("helpfulHiddenSpells", "17,139"), "Auraweave hidden auras set")
Check(AC.Set("height", 30, "helpful") and AC.Set("fontSize", 14, "player"), "Auraweave scoped looks set")

local entry = TC.Build({ all = true })
local clean = TC.CleanEntry(entry)
Check(clean.status == "ok", "a full setup is accepted: " .. tostring(clean.why))
Check(next(clean.rejected) == nil, "nothing of it is rejected: " .. tostring(next(clean.rejected)))
for _, id in ipairs({ "timeflow", "timeflowSpells", "echoesSounds", "echoesTrackerText", "auraweaveStudio", "auraweaveLooks" }) do
  Check(clean.groups[id] ~= nil, "the setup carries " .. id)
end
Check(clean.groups.timeflow.timeflow.frameScale == nil and clean.groups.timeflow.timeflow.x == nil, "Timeflow's place stays home")
Check(Count(clean.groups) > 1000, "and it is past what 2.5 counted to, which this version accepts")

local B = Boot("Friend")
local BT, BR = B.TwichUI.TwichConfig, B.TwichUI
BR.TimeflowConfig.SetRule("Fade", "countdown", false)
BR.TimeflowConfig.SetRule("Shadowfiend", "track", false)
BR.AuraweaveConfig.Set("width", 300, "all")
local function Copy(t)
  if type(t) ~= "table" then return t end
  local o = {}
  for k, v in pairs(t) do o[k] = Copy(v) end
  return o
end
local ok, report = BT.Apply(Copy(entry), {})
Check(ok, "the friend applies it: " .. tostring(report))
local t = BR.TimeflowConfig
Check(t.Get("width") == 500 and t.Get("readySound") == "none" and t.Get("textColor") == "FF112233", "Timeflow arrives")
Check(t.Get("frameScale") == 100, "Timeflow's scale stays the friend's")
Check(t.Rule("Fade", "track") == false and t.Rule("Fade", "lane") == "utility" and t.Rule("Mind Blast", "sound") == true,
  "ability choices arrive")
Check(t.Rule("Fade", "removed") == true and t.Rule("Mind Blast", "outline") == "thick"
  and t.Rule("Mind Blast", "shadow") == false, "a removal and text choices arrive")
Check(t.Rule("Fade", "countdown") == false and t.Rule("Shadowfiend", "track") == false, "the friend's own choices are kept")
local ac = BR.AuraweaveConfig
Check(ac.Get("groupSpacing") == 9 and ac.Get("fillColor") == "FF445566" and ac.Get("helpfulHiddenSpells") == "17,139",
  "Auraweave studio arrives")
Check(ac.Get("height", "helpful") == 30 and ac.Get("fontSize", "player") == 14, "Auraweave looks arrive")

local undone, why = BT.Undo()
Check(undone, "undo: " .. tostring(why))
Check(t.Get("width") == 440 and t.Rule("Fade", "lane") == nil and t.Rule("Mind Blast", "sound") == nil, "Timeflow is put back")
Check(t.Rule("Fade", "countdown") == false, "and the friend's choice is still there")
Check(ac.Get("groupSpacing") == 4 and ac.Get("height", "helpful") == 18, "Auraweave is put back")

local bad = Copy(entry)
bad.groups.timeflowSpells.spells[1].lane = "nowhere"
Check(TC.CleanEntry(bad).rejected.timeflowSpells ~= nil, "a lane this version doesn't know drops the group")
bad = Copy(entry)
bad.groups.auraweaveLooks.looks[1].key = "x"
Check(TC.CleanEntry(bad).rejected.auraweaveLooks ~= nil, "a look can't carry a filter or a place")
bad = Copy(entry)
bad.groups.general.modules = {}
for i = 1, TC.LIMITS.values + 1 do bad.groups.general.modules["k" .. i] = true end
Check(TC.CleanEntry(bad).why == "too-large", "an entry past the limit is still refused whole")

if failures > 0 then error(failures .. " failure(s)") end
print("OK: whole-setup sharing budget")
