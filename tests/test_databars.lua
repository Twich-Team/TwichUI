local path = arg[0]:match("^(.*)[/\\]") or "."
local ROOT = path .. "/../!!!TwichUI/databars/"
local now, inWorld = 100, true
local timers, events, faults = {}, {}, {}
local hidden = setmetatable({}, {
    __index = function() error("restricted table indexed") end,
    __lt = function() error("restricted value compared") end,
})
function issecretvalue(value) return rawequal(value, hidden) end
function GetTime() return now end
local wakeups = 0
C_Timer = {}
function C_Timer.NewTimer(delay, callback)
    local timer = { at = now + delay, callback = callback }
    function timer:Cancel() timers[self] = nil end
    timers[timer] = true
    return timer
end

local function Advance(seconds)
    local finish = now + seconds
    while true do
        local nextTimer
        for timer in pairs(timers) do
            assert(not nextTimer, "more than one databar timer")
            if timer.at <= finish then nextTimer = timer end
        end
        if not nextTimer then break end
        timers[nextTimer] = nil
        now = nextTimer.at
        wakeups = wakeups + 1
        nextTimer.callback()
    end
    now = finish
end

TwichUI = {
    Life = { InWorld = function() return inWorld end }, Perf = {},
    Fault = function(source, err) faults[#faults + 1] = { source, err } end,
}
function TwichUI:On(event, callback)
    assert(not events[event], "duplicate event registration for " .. event)
    events[event] = callback
end
function TwichUI:Off(event, callback)
    assert(events[event] == callback, "unregistered wrong callback for " .. event)
    events[event] = nil
end
local function Event(event, ...)
    assert(events[event], "missing event " .. event)(...)
end
local function Inactive()
    assert(not next(timers), "live timer after teardown")
    assert(not next(events), "live event after teardown")
end

local currencyReads, currencies = {}, {}
currencies[12] = { name = "Marks", quantity = 0, maxQuantity = 50, totalEarned = 8, useTotalEarnedForMaxQty = true }
currencies[24] = { name = "Tokens", quantity = 67, maxQuantity = 0, useTotalEarnedForMaxQty = false }
C_CurrencyInfo = { GetCurrencyInfo = function(id)
    currencyReads[id] = (currencyReads[id] or 0) + 1
    return currencies[id]
end }
local itemReads, itemRequests = 0, 0
local itemName = nil
C_Item = {
    DoesItemExistByID = function(id) return id == 345 end,
    GetItemNameByID = function() return itemName end,
    RequestLoadItemDataByID = function(id) assert(id == 345); itemRequests = itemRequests + 1 end,
    GetItemIconByID = function() return 77 end,
    GetItemCount = function(id, bank, uses, reagentBank, accountBank)
        assert(id == 345 and bank == false and uses == false and reagentBank == false and accountBank == false)
        itemReads = itemReads + 1
        return 0
    end,
}
local netReads, homeMS, worldMS = 0, 45, 0
function GetNetStats() netReads = netReads + 1; return 0, 0, homeMS, worldMS end
local money = 2483612
function GetMoney() return money end
local fps, fpsReads = 59.7, 0
function GetFramerate() fpsReads = fpsReads + 1; return fps end
local localClock, serverHour, serverMinute = { hour = 8, min = 55, sec = 58 }, 23, 59
function date(format) assert(format == "*t"); return localClock end
function GetGameTime() return serverHour, serverMinute end
local zoneReads = 0
function GetZoneText() zoneReads = zoneReads + 1; return "Durotar" end
function GetSubZoneText() return "" end
local mapReads, mapRestricted = 0, false
Enum = { AddOnRestrictionType = { Map = 4, Combat = 0 }, AddOnRestrictionState = { Inactive = 0, Activating = 1 },
    BagIndex = { Backpack = 0, Bag_4 = 4, ReagentBag = 5 } }
C_RestrictedActions = { IsAddOnRestrictionActive = function(kind) assert(kind == 4); return mapRestricted end }
C_Map = {
    GetBestMapForUnit = function() mapReads = mapReads + 1; return 42 end,
    GetPlayerMapPosition = function() return { GetXY = function() return 0, 0.389 end } end,
}
local bagFree = 0
C_Container = {
    GetContainerNumSlots = function(bag)
        if bag == 0 then return 16 elseif bag == 5 then return 8 end
        return 0
    end,
    GetContainerNumFreeSlots = function(bag)
        if bag == 0 then return bagFree, 0 end
        assert(bag == 5)
        return 3, 0x80000
    end,
}
local equipped = {}
function GetInventoryItemDurability(slot)
    local row = equipped[slot]
    if row then return row[1], row[2] end
end

for _, file in ipairs({ "Registry", "Snapshots", "Native", "Progress", "Config", "Layout", "Presets" }) do
    dofile(ROOT .. file .. ".lua")
end
local D = TwichUI.Databars
Inactive()

local function Follow(instance)
    local seen = {}
    local stop, cached = D.Subscribe(instance, function(snapshot) seen[#seen + 1] = snapshot end)
    return stop, seen, cached
end

local marks = { provider = "currency", currencyID = 12, format = "compact" }
local otherMarks = { provider = "currency", currencyID = 12 }
local tokens = { provider = "currency", currencyID = 24 }
local stopMarks, marksSeen = Follow(marks)
local stopOther, otherSeen = Follow(otherMarks)
local stopTokens, tokensSeen = Follow(tokens)
Advance(0)
assert(currencyReads[12] == 1 and currencyReads[24] == 1)
assert(marksSeen[1] == otherSeen[1] and marksSeen[1] ~= tokensSeen[1])
assert(marksSeen[1].data.amount == 0 and marksSeen[1].data.cap == 50 and marksSeen[1].data.capAmount == 8)
assert(tokensSeen[1].data.capKnown and tokensSeen[1].data.cap == nil and D.Present(marks, marksSeen[1]) == "0")
assert(D.Present(otherMarks, otherSeen[1]) == "Marks: 0")
local stopCached, cachedSeen, cached = Follow(marks)
assert(cached == marksSeen[1] and #cachedSeen == 0)
stopCached()
currencies[12].quantity = 5
for _ = 1, 20 do Event("CURRENCY_DISPLAY_UPDATE", 12) end
Advance(0.049)
assert(currencyReads[12] == 1)
Advance(0.002)
assert(currencyReads[12] == 2 and currencyReads[24] == 1 and #marksSeen == 2 and #otherSeen == 2)
assert(marksSeen[2].revision > marksSeen[1].revision and marksSeen[1].data.amount == 0)
Event("CURRENCY_DISPLAY_UPDATE", nil)
Advance(0.051)
local same, sampledAt = D.Peek(marks)
assert(currencyReads[12] == 3 and currencyReads[24] == 2 and same == marksSeen[2] and #marksSeen == 2)
assert(sampledAt > same.changedAt)
currencies[12].quantity = hidden
Event("CURRENCY_DISPLAY_UPDATE", 12)
Advance(0.051)
assert(marksSeen[3].status == "restricted" and marksSeen[3].data == nil)
stopMarks(); stopMarks(); stopOther()
assert(events.CURRENCY_DISPLAY_UPDATE and D.Peek(marks) == nil)
stopTokens()
Inactive()
assert(D.Subscribe({ provider = "currency", currencyID = hidden }, error) == nil)
assert(D.Present({ provider = "currency" }) == "Choose Currency")

local item = { provider = "item_quantity", itemID = 345 }
local stopItem, itemSeen = Follow(item)
local stopSecondItem = Follow(item)
Advance(0)
assert(itemSeen[1].status == "loading" and itemReads == 0 and itemRequests == 1)
Event("ITEM_DATA_LOAD_RESULT", 999, true)
assert(not next(timers))
Event("BAG_UPDATE_DELAYED")
Advance(0.051)
assert(#itemSeen == 1 and itemRequests == 1)
itemName = "Badge"
Event("ITEM_DATA_LOAD_RESULT", 345, true)
Advance(0.051)
local text, status, icon = D.Present(item, itemSeen[2])
assert(text == "Badge: 0" and status == "ready" and icon == 77 and itemReads == 1)
stopItem(); stopSecondItem()
Inactive()
local stopUnknown, unknownSeen = Follow({ provider = "item_quantity", itemID = 543 })
Advance(0)
assert(unknownSeen[1].status == "unavailable" and itemReads == 1 and itemRequests == 1)
stopUnknown()
Inactive()

local world = { provider = "world_latency" }
local stopHome, homeSeen = Follow({ provider = "home_latency" })
local stopWorld, worldSeen = Follow(world)
Advance(0)
assert(netReads == 1 and homeSeen[1] == worldSeen[1] and D.Present(world, worldSeen[1]) == "0 ms")
Advance(9.99)
assert(netReads == 1)
worldMS = hidden
Advance(0.02)
local text, status = D.Present(world, worldSeen[2])
assert(netReads == 2 and text == "Restricted" and status == "restricted")
inWorld = false
Event("PLAYER_LEAVING_WORLD")
Advance(0.051)
assert(worldSeen[3].status == "loading" and not next(timers))
Advance(20)
assert(netReads == 2)
inWorld = true
Event("PLAYER_ENTERING_WORLD")
Advance(0.051)
assert(netReads == 3 and #worldSeen == 4)
stopHome(); stopWorld()
Inactive()

local originalStats = GetNetStats
GetNetStats = nil
local stopMissing, missingSeen = Follow(world)
Advance(0)
assert(missingSeen[1].status == "unavailable" and missingSeen[1].reason == "missing-api" and not next(timers))
GetNetStats = originalStats
Event("PLAYER_ENTERING_WORLD")
Advance(0.051)
assert(missingSeen[2].status == "ready")
stopMissing()
Inactive()

local localTime = { provider = "local_clock" }
local serverTime = { provider = "server_clock", format = "24h" }
local stopLocal, localSeen = Follow(localTime)
local stopServer, serverSeen = Follow(serverTime)
local stopFPS, fpsSeen = Follow({ provider = "fps" })
Advance(0)
assert(D.Present(localTime, localSeen[1]) == "8:55 AM")
assert(D.Present(serverTime, serverSeen[1]) == "23:59")
assert(D.Present({ provider = "fps" }, fpsSeen[1]) == "60 fps")
fps = 62.1
Advance(1.01)
assert(fpsReads == 2 and #fpsSeen == 2 and #localSeen == 1 and #serverSeen == 1)
stopFPS()
localClock.min, localClock.sec = 56, 0
serverHour, serverMinute = 0, 0
Advance(1)
assert(D.Present(localTime, localSeen[2]) == "8:56 AM" and #serverSeen == 1)
Advance(3)
assert(D.Present(serverTime, serverSeen[2]) == "00:00" and fpsReads == 2)
stopLocal(); stopServer()
Inactive()

local zone, subzone = { provider = "zone" }, { provider = "subzone" }
local stopZone, zonesSeen = Follow(zone)
local stopSub, subsSeen = Follow(subzone)
Advance(0)
assert(zoneReads == 1 and zonesSeen[1] == subsSeen[1])
local text, status = D.Present(subzone, subsSeen[1])
assert(text == "None" and status == "empty" and D.Present(zone, zonesSeen[1]) == "Durotar")
stopZone(); stopSub()
Inactive()

local gold = { provider = "money", format = "compact" }
local stopMoney, moneySeen = Follow(gold)
Advance(0)
assert(D.Present(gold, moneySeen[1]) == "248g 36s")
assert(D.Present({ provider = "money" }, moneySeen[1]) == "248g 36s 12c")
assert(moneySeen[1].data.copper == 2483612)
money = 0
Event("PLAYER_MONEY")
stopMoney()
local before = wakeups
Advance(1)
assert(wakeups == before and #moneySeen == 1)
Inactive()

local coordinates = { provider = "coordinates" }
local stopCoords, coordsSeen = Follow(coordinates)
Advance(0)
assert(mapReads == 1 and D.Present(coordinates, coordsSeen[1]) == "0.0, 38.9")
mapRestricted = true
Event("ADDON_RESTRICTION_STATE_CHANGED", Enum.AddOnRestrictionType.Map, Enum.AddOnRestrictionState.Activating)
assert(mapReads == 1 and coordsSeen[2].status == "restricted" and not coordsSeen[2].data)
Advance(0.051)
assert(mapReads == 1 and #coordsSeen == 2)
mapRestricted = false
Event("ADDON_RESTRICTION_STATE_CHANGED", Enum.AddOnRestrictionType.Map, Enum.AddOnRestrictionState.Inactive)
Advance(0.051)
assert(mapReads == 2 and coordsSeen[3].status == "ready")
stopCoords()
Inactive()

local stopBags, bagsSeen = Follow({ provider = "bags" })
local stopGear, gearSeen = Follow({ provider = "durability" })
Advance(0)
assert(bagsSeen[1].data.total == 24 and bagsSeen[1].data.amount == 21 and bagsSeen[1].data.free == 3)
assert(bagsSeen[1].data.bags[2].family == 0x80000)
assert(gearSeen[1].status == "empty")
bagFree = hidden
equipped[1], equipped[5] = { 0, 40 }, { 60, 60 }
Event("BAG_UPDATE_DELAYED")
Event("PLAYER_EQUIPMENT_CHANGED", 5)
Advance(0.051)
assert(bagsSeen[2].status == "restricted")
assert(D.Present({ provider = "durability" }, gearSeen[2]) == "0%")
assert(D.Present({ provider = "durability", format = "weighted" }, gearSeen[2]) == "60%")
stopBags(); stopGear()
Inactive()

local raw = { enabled = true, bars = {
    { name = "Top Rail", instances = {
        { id = "instrument-2", provider = "currency", currencyID = 12, display = "both", group = "right" },
        { id = "instrument-2", provider = "item_quantity", itemID = -345, presentation = "not-a-style" },
    } },
    { id = "bar-1", instances = {
        { id = "instrument-3", provider = "custom_text", text = " Hello |Ttoken " },
        { provider = "missing_or_future" },
    } },
} }
local config = D.Config.Normalize(raw)
assert(config.enabled and config.bars[2].id == "bar-1" and config.bars[1].id ~= "bar-1")
local row = config.bars[1].instances
assert(row[1].id == "instrument-2" and row[1].currencyID == 12 and row[1].group == "right")
assert(row[2].id ~= row[1].id and row[2].id ~= "instrument-3" and not row[2].itemID and not row[2].presentation)
assert(config.bars[2].instances[2].provider == "missing_or_future")
assert(D.Present(config.bars[2].instances[1]) == "Hello |Ttoken")
local serial = config.nextSerial
row[1], row[2] = row[2], row[1]
local normalizedAgain = D.Config.Normalize(config)
assert(normalizedAgain.bars[1].instances[2].id == "instrument-2" and normalizedAgain.nextSerial == serial)
assert(raw.bars[1].instances[2].id == "instrument-2" and raw.bars[1].id == nil)
assert(D.Config.Normalize({ version = 2 }) == nil and not D.Config.Normalize(nil).enabled)
assert(#faults == 0)

local level, experience, faction = 24, 0, nil
function UnitLevel() return level end
function GetMaxPlayerLevel() return 60 end
function UnitXP() return experience end
function UnitXPMax() return 10000 end
function GetXPExhaustion() return 2000 end
C_Reputation = { GetWatchedFactionData = function() return faction end }
FACTION_STANDING_LABEL5 = "Friendly"
local stopXP, xp = Follow({ provider = "xp" })
local stopRep, rep = Follow({ provider = "watched_reputation" })
Advance(0)
assert(xp[1].data.amount == 0 and xp[1].data.rested == 2000 and rep[1].status == "empty")
experience = 6800
faction = { factionID = 33, name = "Argent Dawn", reaction = 5,
    currentStanding = 5520, currentReactionThreshold = 3000, nextReactionThreshold = 9000 }
Event("PLAYER_XP_UPDATE", "player")
Event("UPDATE_FACTION")
Advance(.051)
assert(D.Present({ provider = "xp" }, xp[2]) == "Level 24  ·  68%")
assert(D.Present({ provider = "watched_reputation" }, rep[2]) == "Argent Dawn  ·  Friendly  ·  42%")
experience, faction.currentStanding = hidden, hidden
Event("PLAYER_XP_UPDATE", "player")
Event("UPDATE_FACTION")
Advance(.051)
assert(xp[3].status == "restricted" and rep[3].status == "restricted")
level = 60
faction = { factionID = 40, name = "Exalted faction", reaction = 8 }
Event("PLAYER_LEVEL_UP", 60)
Event("UPDATE_FACTION")
Advance(.051)
assert(xp[4].data.capped and rep[4].data.capped and rep[4].data.factionID == 40)
stopXP(); stopRep()
Inactive()

local defaults = { spacing = 2, padding = 8, iconSize = 16, alignment = "CENTER", border = "forged", opacity = .94 }
local combat = D.CombatLens().bars[1]
local L = D.Layout
do
    local bar = D.CombatLens().bars[1]
    bar.instances[1].style.iconSize = 20
    local hud = L.Plan(bar, 1280, L.Height(bar), defaults, 1.5, 1920)
    assert(hud.shells[1].x == -320 and hud.shells[1].w == 1920)
    assert(hud.nodes["instrument-2"].style.iconSize == 20)
    assert(hud.nodes["instrument-3"].style.iconSize * 1.5 == 18)
    for _, bounds in pairs(hud.nodes) do assert(bounds.x >= 0 and bounds.x + bounds.w <= 1280) end
end
for _, width in ipairs({ 655, 1280, 1920, 3440 }) do
    local plan = L.Plan(combat, width, L.Height(combat), defaults)
    assert(#plan.shells == 1 and plan.shells[1].w == width and plan.shells[1].x == 0)
    local center = assert(plan.nodes["instrument-5"])
    assert(center.x + center.w / 2 == width / 2 and center.h == plan.shells[1].h)
    assert(center.housed and center.shoulder and plan.shells[1].kind == "connected")
    assert(plan.shells[1].centerWidth == center.w and center.w - 2 * center.shoulder >= 77.99)
    local clock = plan.nodes["instrument-2"]
    assert(math.abs(clock.y + clock.h - center.h) < .001 and clock.h < center.h)
    local nodes = {}
    for _, node in pairs(plan.nodes) do nodes[#nodes + 1] = node end
    table.sort(nodes, function(a, b) return a.x < b.x end)
    for index, node in ipairs(nodes) do
        assert(node.x >= 0 and node.x + node.w <= width and node.w >= node.minimum)
        if index > 1 then assert(node.x + .001 >= nodes[index - 1].x + nodes[index - 1].w) end
    end
    assert(#nodes == 7, "baseline compact layout retains all seven readouts")
end
do
    local plain = D.CombatLens().bars[1]
    table.remove(plain.instances, 4)
    local rail = L.Plan(plain, 900, L.Height(plain), defaults)
    assert(rail.shells[1].kind == "rail" and not rail.shells[1].centerWidth)
end
local config = D.Config.Normalize({ bars = { {
    arrangement = "groups", height = 29, style = { font = "bodyRegular", opacity = 85, border = "quiet" },
    groups = { right = { material = "worked_iron" } },
    instances = {
        { provider = "fps", id = "instrument-10" },
        { provider = "zone", id = "instrument-11", group = "center" },
        { provider = "money", id = "instrument-12", group = "right", style = { font = "headingMedium", shadow = false } },
    },
} } })
local groupBar = D.Config.Normalize(config).bars[1]
local plan = L.Plan(groupBar, 900, L.Height(groupBar), defaults)
assert(#plan.shells == 3 and plan.shells[2].x > plan.shells[1].x + plan.shells[1].w)
local goldStyle = plan.nodes["instrument-12"].style
assert(goldStyle.font == "headingMedium" and goldStyle.opacity == .85 and not goldStyle.shadow)
assert(goldStyle.material == "worked_iron" and goldStyle.border == "quiet")
groupBar.arrangement = "floating"
groupBar.presentation = "instrument"
plan = L.Plan(groupBar, 900, L.Height(groupBar), defaults)
assert(#plan.shells == 0 and plan.nodes["instrument-12"].kind == "instrument")
groupBar.orientation = "vertical"
groupBar.arrangement = "continuous"
plan = L.Plan(groupBar, 180, L.Height(groupBar), defaults)
assert(plan.shells[1].vertical and plan.nodes["instrument-10"].y < plan.nodes["instrument-11"].y)

assert(#plan.shells == 3, "vertical groups stack three independent horizontal housings")
for _, shell in ipairs(plan.shells) do
    assert(shell.w == 180 and shell.h == 29 and shell.kind == "instrument")
end
local narrow = L.Plan(groupBar, 24, L.Height(groupBar), defaults)
assert(#narrow.shells == 0, "insufficient width cannot stretch or invert caps")
local tint = { .2, .4, .6 }
local inherited = D.Config.Style(defaults, { trimColor = tint }, { fillColor = tint }, { textColor = tint })
tint[1] = 1
assert(inherited.trimColor[1] == .2 and inherited.fillColor[1] == .2 and inherited.textColor[1] == .2)
assert(D.Config.Style(defaults, inherited, nil, { trimColor = false }).trimColor == false)
assert(not D.Config.Style(defaults, { trimColor = { hidden, 1, 2 } }).trimColor)
assert(combat.instances[4].dungeon and combat.instances[4].coordinates)
print("PASSED: databar snapshots, event batching, safe reads, cleanup and stable layout IDs")
