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
-- seeing the Real in the loot window is not collecting it; receiving it is, once
inside, now = true, 2000
local told = 0
LT.Listen("test", function() told = told + 1 end)
Check(LT.Killed(20, 1, "Boss A") and LT.Notice().boss == "Boss A" and not LT.Notice().available, "a kill alone is only a check")
slot = "Tarnished Undermine Real"
local function Event(event, ...) for _, r in pairs({ event }) do c.FireEvent(r, ...) end end
Event("LOOT_OPENED")
Check(LT.Notice().available, "a seen slot is available")
Event("LOOT_CLOSED")
Check(LT.Pending() and c.TwichUIDB.ui.realLoot.done[20] == nil, "closing without looting keeps it")
Check(LT.Killed(21, 1, "Boss B") and LT.Notice().boss == "Boss A", "a later kill does not consume the seen one")
Event("LOOT_OPENED"); Event("LOOT_SLOT_CLEARED", 1)
Check(c.TwichUIDB.ui.realLoot.done[20] == nil and LT.Pending(), "two bosses and no way to tell which: neither is remembered")
now = now + 10
Event("CHAT_MSG_CURRENCY", "You receive currency: [Tarnished Undermine Real] x1.")
Check(c.TwichUIDB.ui.realLoot.done[21] == nil or c.TwichUIDB.ui.realLoot.done[20] == nil, "never both")
Check(told > 0, "listeners are told")
if failures > 0 then error(failures .. " failure(s)") end
print("realloot ok")
print("PASSED")
