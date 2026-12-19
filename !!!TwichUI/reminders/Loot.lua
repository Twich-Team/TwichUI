-- TwichUI: Reminders, loot you have not picked up yet
-- A condition kind (Conditions.lua says what a provider is) and its source (State.lua says what a source is):
-- "The Tarnished Undermine Real from a boss you just killed is not looted yet". The Real drops once per boss per day in
-- high-level dungeons and is lost if you walk away from it. This is matched by the currency's name, not an ID, because the
-- Forever currency ID is not confirmed. Nothing here loots, moves or sends anything.
--
-- Pending starts when ENCOUNTER_END reports a kill (success 1) inside a party instance and the boss has not already given
-- the Real since the last daily reset. It ends when the loot window holds a slot named like the Real, the chat line
-- "You receive currency: [Tarnished Undermine Real]" appears, you leave the instance, or LOOT_TIMEOUT seconds pass. The
-- boss is then remembered as looted until the daily reset (TwichUIDB.ui.realLoot.done[encounterID] = reset time).
-- obs.realLoot = true (the Real is waiting) | false.

local R = TwichUI
local C = R.ReminderConditions
local ST = R.ReminderState
local MATCH, NOMATCH, UNKNOWN = C.MATCH, C.NOMATCH, C.UNKNOWN
local Yes = C.Yes
local Plain = ST.Plain

local LT = {}
R.ReminderLoot = LT

LT.NAME = "undermine real"   -- lowercase part of the currency's name
LT.LOOT_TIMEOUT = 300

local pending, expires   -- the encounter ID (or true) waiting to be looted, and when it gives up (GetTime)

local function Store()
    if type(TwichUIDB) ~= "table" then return nil end
    TwichUIDB.ui = type(TwichUIDB.ui) == "table" and TwichUIDB.ui or {}
    local s = TwichUIDB.ui.realLoot
    if type(s) ~= "table" then s = {}; TwichUIDB.ui.realLoot = s end
    if type(s.done) ~= "table" then s.done = {} end
    return s
end

local function Now() return GetServerTime and GetServerTime() or 0 end

function LT.IsReal(text)
    text = Plain(text)
    return type(text) == "string" and text:lower():find(LT.NAME, 1, true) ~= nil
end

local function InDungeon()
    if not IsInInstance then return false end
    local inside, kind = IsInInstance()
    return Plain(inside) == true and Plain(kind) == "party"
end

-- A boss died (id plain, success 1): wait for the Real unless this boss already gave it since the reset.
function LT.Killed(id, success)
    id, success = Plain(id), Plain(success)
    if success ~= 1 or type(id) ~= "number" or not InDungeon() then return false end
    local s = Store()
    local stamp = s and s.done[id]
    if stamp and stamp > Now() then return false end
    pending = id
    expires = GetTime() + LT.LOOT_TIMEOUT
    C_Timer.After(LT.LOOT_TIMEOUT + 1, function() if ST.Recheck then ST.Recheck({ "realLoot" }) end end)
    return true
end

function LT.Looted()
    if not pending then return false end
    local s = Store()
    if s and type(pending) == "number" then
        local left = C_DateAndTime and C_DateAndTime.GetSecondsUntilDailyReset and Plain(C_DateAndTime.GetSecondsUntilDailyReset())
        s.done[pending] = Now() + (type(left) == "number" and left or 86400)
    end
    pending, expires = nil, nil
    return true
end

local function LootWindowHasReal()
    local n = GetNumLootItems and Plain(GetNumLootItems()) or 0
    for i = 1, n do
        local _, name = GetLootSlotInfo(i)
        if LT.IsReal(name) then return true end
    end
    return false
end

function LT.Pending()
    if not pending then return false end
    if (expires and GetTime() >= expires) or not InDungeon() then pending, expires = nil, nil; return false end
    return true
end

C.Register({
    type = "realLoot", label = "Tarnished Undermine Real waiting to be looted",
    New = function() return { type = "realLoot", what = "pending" } end,
    Check = function() return { type = "realLoot", what = "pending" } end,
    Needs = function(_, add) add("realLoot") end,
    Evaluate = function(_, obs)
        local v = obs and obs.realLoot
        if v == nil then return UNKNOWN, "It hasn't been read yet." end
        return Yes(v == true)
    end,
    Summary = function() return "The Tarnished Undermine Real from a boss you killed is not looted yet" end,
    Observed = function(_, obs)
        local v = obs and obs.realLoot
        if v == nil then return "Not read yet" end
        return v and "Waiting to be looted" or "Nothing waiting"
    end,
    Subject = function() return "realLoot", "Undermine Real loot" end,
    Scenarios = function()
        local list = {}
        local function Put(key, label, value)
            list[#list + 1] = { key = key, label = label, Apply = function(obs) obs.realLoot = value end }
        end
        Put("waiting", "A boss just died, Real not looted", true)
        Put("none", "Nothing waiting", false)
        Put("unread", "Not read yet", nil)
        return list
    end,
})

ST.Source("realLoot", {
    events = {
        ENCOUNTER_END = function(id, _, _, _, success) LT.Killed(id, success) return true end,
        LOOT_OPENED = function() if pending and LootWindowHasReal() then LT.Looted() return true end end,
        CHAT_MSG_CURRENCY = function(text) if pending and LT.IsReal(text) then LT.Looted() return true end end,
    },
    Read = function(_, into)
        ST.Counted()
        return ST.Set(into, "realLoot", LT.Pending())
    end,
})
