-- TwichUI: Reminders, loot you have not picked up yet
-- A condition kind (Conditions.lua says what a provider is) and its source (State.lua says what a source is):
-- "The Tarnished Undermine Real from a boss you just killed is not looted yet". The Real drops once per boss per day in
-- high-level dungeons and is lost if you walk away from it. This is matched by the currency's name, not an ID, because the
-- Forever currency ID is not confirmed. Nothing here loots, moves or sends anything.
--
-- A boss is waited on from an ENCOUNTER_END kill (success 1) inside a party instance, unless it already gave the Real
-- since the last daily reset. A kill does not prove a drop. Seeing the Real in the loot window marks it available;
-- only receiving it (that slot clearing, or the player's own "You receive currency" line) remembers the boss as done
-- until the daily reset (TwichUIDB.ui.realLoot.done[encounterID] = reset time). Closing the window, leaving the
-- instance or LOOT_TIMEOUT seconds drop the wait and remember nothing. Foresight's condition and the adaptive data
-- bar centerpiece (LT.Listen, LT.Notice) share this one record. obs.realLoot = true (waited on) | false.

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
LT.REPEAT = 3   -- seconds in which a second sign of the same pickup (slot cleared, then the chat line) is ignored

-- One record per boss still waited on, oldest first: { id, name, at, expires (GetTime), map, guids, seen }.
local records = {}
local unattributed   -- a Real is in the open loot window, but which of several bosses it is can't be told
local slot, slotRecord   -- the open window's Real slot and the record it belongs to
local received = -1000
local listeners, listening, generation = {}, false, 0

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

local function Map()
    if not GetInstanceInfo then return nil end
    return Plain((select(8, GetInstanceInfo())))
end

local function Tell()
    for _, fn in pairs(listeners) do
        local ok, err = pcall(fn)
        if not ok then R.Fault("real loot listener", err) end
    end
end

-- Drops what has timed out or belongs to an instance we have left. Nothing is marked as collected.
local function Sweep()
    local now, inside, map, changed = GetTime(), InDungeon(), Map(), false
    for i = #records, 1, -1 do
        local r = records[i]
        if now >= r.expires or not inside or (r.map and map and r.map ~= map) then
            table.remove(records, i)
            if slotRecord == r then slotRecord = nil end
            changed = true
        end
    end
    if #records == 0 then unattributed = nil end
    return changed
end

local function Find(id)
    for i, r in ipairs(records) do
        if r.id == id then return r, i end
    end
end

-- The bosses' GUIDs where the client says them plainly, to match a loot window to its boss.
local function BossGUIDs()
    local guids = {}
    if UnitGUID then
        for i = 1, 5 do
            local guid = Plain(UnitGUID("boss" .. i))
            if type(guid) == "string" then guids[guid] = true end
        end
    end
    return guids
end

-- A boss died (id plain, success 1): wait for the Real unless this boss already gave it since the reset.
function LT.Killed(id, success, name)
    id, success, name = Plain(id), Plain(success), Plain(name)
    if success ~= 1 or type(id) ~= "number" or not InDungeon() then return false end
    local s = Store()
    local stamp = s and s.done[id]
    if stamp and stamp > Now() then return false end
    if Find(id) then return true end   -- the same kill told twice
    records[#records + 1] = { id = id, name = type(name) == "string" and name ~= "" and name:sub(1, 100) or nil,
        at = GetTime(), expires = GetTime() + LT.LOOT_TIMEOUT, map = Map(), guids = BossGUIDs() }
    C_Timer.After(LT.LOOT_TIMEOUT + 1, function() if Sweep() then Tell() end end)
    Tell()
    return true
end

-- The player received the Real. Only a boss it can be tied to is remembered as done for the day: the one whose loot
-- window held it, or the only one waited on. With several and no way to tell, all stay uncertain.
function LT.Looted()
    Sweep()
    if #records == 0 or GetTime() - received < LT.REPEAT then return false end
    local record = slotRecord
    if not record and #records == 1 then record = records[1] end
    if not record and not unattributed then
        local only, count = nil, 0
        for _, r in ipairs(records) do
            if r.seen then only, count = r, count + 1 end
        end
        if count == 1 then record = only end
    end
    received = GetTime()
    -- which boss it came from is unknown: nothing is remembered, and the rest go back to "check"
    if not record then
        for _, r in ipairs(records) do r.seen = nil end
    end
    unattributed, slot, slotRecord = nil, nil, nil
    if record then
        local s = Store()
        if s then
            local left = C_DateAndTime and C_DateAndTime.GetSecondsUntilDailyReset and Plain(C_DateAndTime.GetSecondsUntilDailyReset())
            s.done[record.id] = Now() + (type(left) == "number" and left or 86400)
        end
        local _, index = Find(record.id)
        if index then table.remove(records, index) end
    end
    Tell()
    return true
end

-- Looks for the Real in the open loot window. Seeing it is not collecting it.
local function Scan()
    Sweep()
    if #records == 0 then return end
    local n = GetNumLootItems and Plain(GetNumLootItems()) or 0
    for i = 1, n do
        local _, name = GetLootSlotInfo(i)
        if LT.IsReal(name) then
            local record
            local guid = GetLootSourceInfo and Plain((GetLootSourceInfo(i)))
            if guid then
                for _, r in ipairs(records) do
                    if r.guids[guid] then record = r end
                end
            end
            if not record and #records == 1 then record = records[1] end
            slot, slotRecord = i, record
            if record then record.seen = true else unattributed = true end
            Tell()
            return
        end
    end
end

-- The chat line for a currency the player (never anyone else) received.
local SELF = { "CURRENCY_GAINED", "CURRENCY_GAINED_MULTIPLE", "CURRENCY_GAINED_MULTIPLE_BONUS" }
local function Mine(text)
    local known
    for _, key in ipairs(SELF) do
        local format = _G[key]
        if type(format) == "string" then
            known = true
            local prefix = format:match("^(.-)%%") or format
            if prefix ~= "" and text:sub(1, #prefix) == prefix then return true end
        end
    end
    return not known
end

local EVENTS = {
    ENCOUNTER_END = function(id, name, _, _, success) LT.Killed(id, success, name) end,
    LOOT_READY = Scan, LOOT_OPENED = Scan,
    LOOT_SLOT_CLEARED = function(cleared)
        if slot and Plain(cleared) == slot then LT.Looted() end
    end,
    LOOT_CLOSED = function() slot, slotRecord = nil, nil end,
    CHAT_MSG_CURRENCY = function(text)
        text = Plain(text)
        if LT.IsReal(text) and Mine(text) then LT.Looted() end
    end,
    PLAYER_ENTERING_WORLD = function() if Sweep() then Tell() end end,
    ZONE_CHANGED_NEW_AREA = function() if Sweep() then Tell() end end,
}

local function Watch(on)
    if listening == on then return end
    listening = on
    for event, fn in pairs(EVENTS) do pcall(on and R.On or R.Off, R, event, fn) end
end

-- The events are heard only while somebody wants to know (Foresight's source, an adaptive centerpiece).
function LT.Listen(owner, fn)
    listeners[owner] = fn
    generation = generation + 1
    Watch(true)
end

function LT.Forget(owner)
    if not listeners[owner] then return end
    listeners[owner] = nil
    if next(listeners) then return end
    generation = generation + 1
    local mine = generation
    -- a data bar being rebuilt forgets and listens again at once; only a real stop drops what was waited on
    C_Timer.After(0, function()
        if mine ~= generation then return end
        Watch(false)
        records, unattributed, slot, slotRecord = {}, nil, nil, nil
    end)
end

function LT.Pending()
    Sweep()
    return #records > 0
end

-- What there is to say: nil, or { available, boss = name or nil, at = GetTime of the kill }.
function LT.Notice()
    Sweep()
    local record
    for _, r in ipairs(records) do
        if r.seen then record = r end
    end
    if record then return { available = true, boss = record.name, at = record.at } end
    record = records[#records]
    if not record then return nil end
    if unattributed then return { available = true, at = record.at } end
    return { available = false, boss = record.name, at = record.at }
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

local FORESIGHT = {}
local function Changed() ST.Recheck({ "realLoot" }) end

ST.Source("realLoot", {
    Read = function(_, into)
        ST.Counted()
        if into == ST.Observations() then LT.Listen(FORESIGHT, Changed) end
        return ST.Set(into, "realLoot", LT.Pending())
    end,
    Forget = function(_, obs) LT.Forget(FORESIGHT); obs.realLoot = nil end,
    Reset = function() LT.Forget(FORESIGHT) end,
})
