-- Reminders: the "Undermine Real waiting to be looted" condition (reminders/Loot.lua). Logic only: a fake dungeon, boss kill and loot.
dofile(TESTS .. "harness.lua")
local c = MakeClient("Rich", { "!!!TwichUI" })
local failures = 0
local function Check(cond, msg) if not cond then failures = failures + 1; print("FAIL: " .. msg) end end
for _, f in ipairs({ "modules/Media.lua", "Icons.lua", "reminders/AmmoItems.lua", "reminders/ArtData.lua", "artwork/Catalog.lua", "reminders/Config.lua", "reminders/Conditions.lua", "reminders/Evaluate.lua", "reminders/State.lua", "reminders/Loot.lua" }) do
  local chunk = assert(loadfile(ROOT .. f)); setfenv(chunk, c); chunk("!!!TwichUI", {})
end
c.TwichUIDB = { modules = {} }
local R = c.TwichUI
local C, LT = R.ReminderConditions, R.ReminderLoot
local MATCH, NOMATCH, UNKNOWN = C.MATCH, C.NOMATCH, C.UNKNOWN
local P = C.Get("realLoot")
Check(P, "registered")
local clean = C.Check({ type = "realLoot", what = "pending", junk = 1 })
Check(clean and clean.type == "realLoot" and clean.junk == nil, "clean copy")
Check(P.Evaluate(clean, { realLoot = true }) == MATCH and P.Evaluate(clean, { realLoot = false }) == NOMATCH and P.Evaluate(clean, {}) == UNKNOWN, "evaluate")

local now, inside = 1000, true
c.GetTime = function() return now end
c.GetServerTime = function() return 5000 end
c.C_Timer = { After = function() end }
c.IsInInstance = function() return inside, "party" end
c.C_DateAndTime = { GetSecondsUntilDailyReset = function() return 3600 end }
c.GetNumLootItems = function() return 1 end
local slot = "Something Else"
c.GetLootSlotInfo = function() return "icon", slot end

Check(LT.Killed(10, 0) == false and not LT.Pending(), "a wipe starts nothing")
Check(LT.Killed(10, 1) == true and LT.Pending(), "a kill starts waiting")
Check(LT.Looted() and not LT.Pending(), "looting ends it")
Check(LT.Killed(10, 1) == false, "same boss is skipped until the reset")
Check(LT.Killed(11, 1) == true, "another boss waits")
now = now + LT.LOOT_TIMEOUT + 1
Check(not LT.Pending(), "it gives up after the timeout")
now = 1000; LT.Killed(12, 1); inside = false
Check(not LT.Pending(), "leaving the dungeon ends it")
Check(LT.IsReal("You receive currency: |cff0070dd|Hcurrency:1|h[Tarnished Undermine Real]|h|r x1."), "chat line matches")
Check(not LT.IsReal("Gold"), "other currency doesn't")
if failures > 0 then error(failures .. " failure(s)") end
print("realloot ok")
print("PASSED")
