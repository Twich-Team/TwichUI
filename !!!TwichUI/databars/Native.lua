-- First-party sources. Every result is projected into plain snapshot data before it leaves this file.
local D = TwichUI.Databars
local Number, Whole, Readable = D.Number, D.Whole, D.Readable
local Source, Provider = D.RegisterSource, D.RegisterProvider
local MAX_INTEGER = 9007199254740991
local function Count(value) return Whole(value, 0, MAX_INTEGER) end
local function Text(value)
    if Readable(value) and type(value) == "string" and value ~= "" then return value end
end
local function Invalid(value)
    return Readable(value) and "unavailable" or "restricted", nil, "invalid-value"
end
local function SelectEvent(id, _, changed)
    return not Readable(changed) or changed == nil or changed == id
end
local function Method(api, name) return api and type(api[name]) == "function" end

Source("money", {
    world = true, provenance = "GetMoney", events = { PLAYER_MONEY = true },
    available = function() return type(GetMoney) == "function" end,
    read = function()
        local copper = GetMoney()
        if not Count(copper) then return Invalid(copper) end
        return "ready", { copper = copper }
    end,
})

local moneyLetters = { gold = "g", silver = "s", copper = "c" }
D.MoneyLetters = moneyLetters
Provider("money", {
    source = "money", label = "Gold", category = "Resources",
    format = function(instance, data, suffix)
        suffix = suffix or moneyLetters
        local copper = data.copper % 100
        local silver = math.floor(data.copper / 100) % 100
        local gold = math.floor(data.copper / 10000)
        local whole = ("%.0f%s"):format(gold, suffix.gold)
        if instance.format == "whole_gold" and gold > 0 then return whole end
        local compact = ("%s %02d%s"):format(whole, silver, suffix.silver)
        if instance.format == "compact" and gold > 0 then return compact end
        return ("%s %02d%s"):format(compact, copper, suffix.copper)
    end,
})

Source("currency", {
    world = true, provenance = "C_CurrencyInfo.GetCurrencyInfo",
    events = { CURRENCY_DISPLAY_UPDATE = SelectEvent },
    available = function() return Method(C_CurrencyInfo, "GetCurrencyInfo") end,
    read = function(id)
        local info = C_CurrencyInfo.GetCurrencyInfo(id)
        if not D.PlainTable(info) then return Invalid(info) end
        if not Readable(info.isTypeUnused) or not Readable(info.isHeader) or not Readable(info.name) then
            return "restricted", nil, "currency-kind"
        end
        local name = Text(info.name)
        if not name or info.isTypeUnused or info.isHeader then return "unavailable", nil, "unknown-currency" end
        local quantity = Count(info.quantity)
        if not quantity then return Invalid(info.quantity) end
        local cap = Count(info.maxQuantity)
        local capAmount
        if Readable(info.useTotalEarnedForMaxQty) then
            if info.useTotalEarnedForMaxQty == true then capAmount = Count(info.totalEarned)
            elseif info.useTotalEarnedForMaxQty == false then capAmount = quantity end
        end
        return "ready", { amount = quantity, name = name, icon = Whole(info.iconFileID, 1, MAX_INTEGER), capKnown = cap ~= nil,
            cap = cap and cap > 0 and cap or nil, capAmount = cap and cap > 0 and capAmount or nil }
    end,
})

Provider("currency", {
    source = "currency", selector = "currencyID", label = "Currency", category = "Resources",
    format = function(instance, data)
        if instance.format == "cap" and data.cap and data.capAmount then return ("%d / %d"):format(data.capAmount, data.cap) end
        local amount = data.cap and ("%d / %d"):format(data.amount, data.cap) or tostring(data.amount)
        if instance.format == "compact" then return amount end
        return data.name .. ": " .. amount
    end,
})

local function ItemLoaded(id, state, loaded, success)
    if not Readable(loaded) or loaded ~= id then return false end
    if Readable(success) and type(success) == "boolean" then state.loaded = success end
    return true
end

Source("item_quantity", {
    world = true, provenance = "C_Item.GetItemCount",
    events = { BAG_UPDATE_DELAYED = true, PLAYER_EQUIPMENT_CHANGED = true, ITEM_DATA_LOAD_RESULT = ItemLoaded },
    available = function()
        return Method(C_Item, "GetItemCount") and Method(C_Item, "DoesItemExistByID")
            and Method(C_Item, "GetItemNameByID")
    end,
    read = function(id, state)
        local exists = C_Item.DoesItemExistByID(id)
        if not Readable(exists) then return Invalid(exists) end
        if not exists then return "unavailable", nil, "unknown-item" end
        local itemName = C_Item.GetItemNameByID(id)
        if not Readable(itemName) then return Invalid(itemName) end
        local name = Text(itemName)
        if not name then
            if state.loaded ~= nil or not Method(C_Item, "RequestLoadItemDataByID") then
                return "unavailable", nil, "missing-item-data"
            end
            if not state.requested then
                state.requested = true
                C_Item.RequestLoadItemDataByID(id)
            end
            return "loading", nil, "item-data"
        end
        local count = C_Item.GetItemCount(id, false, false, false, false)
        if not Count(count) then return Invalid(count) end
        local icon = Method(C_Item, "GetItemIconByID") and C_Item.GetItemIconByID(id)
        return "ready", { amount = count, name = name, icon = Whole(icon, 1, MAX_INTEGER), scope = "carried" }
    end,
})

Provider("item_quantity", {
    source = "item_quantity", selector = "itemID", label = "Item", category = "Resources",
    format = function(instance, data)
        if instance.format == "compact" then return tostring(data.amount) end
        return ("%s: %d"):format(data.name, data.amount)
    end,
})

Source("bags", {
    world = true, provenance = "C_Container", events = { BAG_UPDATE_DELAYED = true },
    available = function()
        return Method(C_Container, "GetContainerNumSlots") and Method(C_Container, "GetContainerNumFreeSlots")
    end,
    read = function()
        local bagIndex = Enum and Enum.BagIndex
        local first = bagIndex and bagIndex.Backpack or 0
        local last = bagIndex and (bagIndex.ReagentBag or bagIndex.Bag_4) or 4
        local total, free, details = 0, 0, {}
        for bag = first, last do
            local slots = C_Container.GetContainerNumSlots(bag)
            if not Count(slots) then return Invalid(slots) end
            if slots > 0 then
                local open, family = C_Container.GetContainerNumFreeSlots(bag)
                if not Whole(open, 0, slots) then return Invalid(open) end
                total, free = total + slots, free + open
                details[#details + 1] = { bag = bag, total = slots, free = open, family = Count(family) }
            end
        end
        if total == 0 then return "unavailable", nil, "no-bag-data" end
        return "ready", { amount = total - free, total = total, free = free, bags = details }
    end,
})

Provider("bags", {
    source = "bags", label = "Bags", category = "Resources",
    format = function(instance, data)
        if instance.format == "total" then return ("%d slots"):format(data.total) end
        if instance.format == "free" then return ("%d free / %d"):format(data.free, data.total) end
        if instance.format == "compact" then return ("%d/%d"):format(data.amount, data.total) end
        return ("%d / %d"):format(data.amount, data.total)
    end,
})

Source("durability", {
    world = true, provenance = "GetInventoryItemDurability",
    events = { UPDATE_INVENTORY_DURABILITY = true, PLAYER_EQUIPMENT_CHANGED = true },
    available = function() return type(GetInventoryItemDurability) == "function" end,
    read = function()
        local details, low, current, maximum = {}, 100, 0, 0
        for slot = 1, 19 do
            local amount, total = GetInventoryItemDurability(slot)
            if not Readable(amount) or not Readable(total) then return "restricted", nil, "equipment-data" end
            if amount ~= nil or total ~= nil then
                if not Count(total) or not Whole(amount, 0, total) then return "unavailable", nil, "equipment-data" end
                if total > 0 then
                    local percent = 100 * amount / total
                    low = math.min(low, percent)
                    current, maximum = current + amount, maximum + total
                    local texture = type(GetInventoryItemTexture) == "function" and GetInventoryItemTexture("player", slot)
                    details[#details + 1] = { slot = slot, amount = amount, total = total, percent = percent,
                        icon = Whole(texture, 1, 2147483647) or Text(texture) }
                end
            end
        end
        if maximum == 0 then return "empty", nil, "no-durable-equipment" end
        return "ready", { lowest = low, amount = current, total = maximum, slots = details }
    end,
})

function D.DurabilityPercent(instance, data)
    local percent = instance.format == "weighted" and (100 * data.amount / data.total) or data.lowest
    return math.floor(percent)
end

Provider("durability", {
    source = "durability", label = "Durability", category = "Resources",
    format = function(instance, data) return ("%d%%"):format(D.DurabilityPercent(instance, data)) end,
})

Source("fps", {
    interval = 1, provenance = "GetFramerate",
    available = function() return type(GetFramerate) == "function" end,
    read = function()
        local fps = GetFramerate()
        if not Number(fps) or fps < 0 then return Invalid(fps) end
        return "ready", { amount = fps }
    end,
})

Provider("fps", {
    source = "fps", label = "FPS", category = "Information",
    format = function(_, data) return ("%.0f fps"):format(data.amount) end,
})

Source("latency", {
    world = true, interval = 10, provenance = "GetNetStats",
    available = function() return type(GetNetStats) == "function" end,
    read = function()
        local _, _, home, world = GetNetStats()
        local homeMS, worldMS = Count(home), Count(world)
        if not homeMS and not worldMS then
            if not Readable(home) or not Readable(world) then return "restricted", nil, "latency-data" end
            return "unavailable", nil, "latency-data"
        end
        return "ready", { home = homeMS, world = worldMS,
            homeRestricted = not Readable(home), worldRestricted = not Readable(world) }
    end,
})

local function Latency(defaultField)
    return function(instance, data)
        if instance.format == "both" and data.home and data.world then return ("%d / %d ms"):format(data.home, data.world) end
        local field = (instance.format == "home" or instance.format == "world") and instance.format or defaultField
        if data[field] then return ("%d ms"):format(data[field]), "ready" end
        if data[field .. "Restricted"] then return "Restricted", "restricted" end
        return "Unavailable", "unavailable"
    end
end
Provider("home_latency", { source = "latency", label = "Home latency", category = "Information", format = Latency("home") })
Provider("world_latency", { source = "latency", label = "World latency", category = "Information", format = Latency("world") })

local function ClockReading(hour, minute, delay)
    if not Whole(hour, 0, 23) then return Invalid(hour) end
    if not Whole(minute, 0, 59) then return Invalid(minute) end
    return "ready", { hour = hour, minute = minute }, nil, delay
end

Source("local_clock", {
    interval = 5, provenance = "date",
    available = function() return type(date) == "function" end,
    read = function()
        local localTime = date("*t")
        if not D.PlainTable(localTime) then return Invalid(localTime) end
        local second = Whole(localTime.sec, 0, 60)
        return ClockReading(localTime.hour, localTime.min, second and math.max(1, 60 - second))
    end,
})
Source("server_clock", {
    world = true, interval = 5, provenance = "GetGameTime",
    available = function() return type(GetGameTime) == "function" end,
    read = function() return ClockReading(GetGameTime()) end,
})

local function Clock(instance, data)
    if instance.format == "24h" then return ("%02d:%02d"):format(data.hour, data.minute) end
    local hour = (data.hour + 11) % 12 + 1
    return ("%d:%02d %s"):format(hour, data.minute, data.hour < 12 and "AM" or "PM")
end
Provider("local_clock", { source = "local_clock", label = "Local clock", category = "Information", format = Clock })
Provider("server_clock", { source = "server_clock", label = "Server clock", category = "Information", format = Clock })

local zoneEvents = { ZONE_CHANGED = true, ZONE_CHANGED_NEW_AREA = true, ZONE_CHANGED_INDOORS = true }
Source("location", {
    world = true, events = zoneEvents, provenance = "GetZoneText / GetSubZoneText",
    available = function() return type(GetZoneText) == "function" end,
    read = function()
        local zone = GetZoneText()
        if not Text(zone) then return Invalid(zone) end
        local subzone = GetSubZoneText and GetSubZoneText()
        return "ready", { zone = zone, subzone = Text(subzone), subzoneRestricted = not Readable(subzone) }
    end,
})
Provider("zone", { source = "location", label = "Zone", category = "Information",
    format = function(_, data) return data.zone end })
Provider("subzone", { source = "location", label = "Subzone", category = "Information",
    format = function(_, data)
        if data.subzone then return data.subzone, "ready" end
        if data.subzoneRestricted then return "Restricted", "restricted" end
        return "None", "empty"
    end })

local function MapRestriction(_, _, kind, state)
    local kinds = Enum and Enum.AddOnRestrictionType
    local states = Enum and Enum.AddOnRestrictionState
    if not kinds or not states then return false end
    if Readable(kind) then
        if kind ~= kinds.Map then return false end
        if Readable(state) and state == states.Inactive then return true end
    end
    return true, "restricted", "map-restricted"
end

Source("coordinates", {
    world = true, interval = 1, provenance = "C_Map.GetPlayerMapPosition",
    events = { ZONE_CHANGED = true, ZONE_CHANGED_NEW_AREA = true, ZONE_CHANGED_INDOORS = true,
        ADDON_RESTRICTION_STATE_CHANGED = MapRestriction },
    available = function()
        return Method(C_Map, "GetBestMapForUnit") and Method(C_Map, "GetPlayerMapPosition")
            and Method(C_RestrictedActions, "IsAddOnRestrictionActive") and Enum and Enum.AddOnRestrictionType
            and Enum.AddOnRestrictionType.Map ~= nil
    end,
    read = function()
        local restricted = C_RestrictedActions.IsAddOnRestrictionActive(Enum.AddOnRestrictionType.Map)
        if not Readable(restricted) or restricted ~= false then return "restricted", nil, "map-restricted" end
        local map = C_Map.GetBestMapForUnit("player")
        if not Whole(map, 1, MAX_INTEGER) then return Invalid(map) end
        local position = C_Map.GetPlayerMapPosition(map, "player")
        if not D.PlainTable(position) then return Invalid(position) end
        local x, y = position:GetXY()
        if not Number(x) or x < 0 or x > 1 then return Invalid(x) end
        if not Number(y) or y < 0 or y > 1 then return Invalid(y) end
        return "ready", { mapID = map, x = x, y = y }
    end,
})
Provider("coordinates", { source = "coordinates", label = "Coordinates", category = "Information",
    format = function(_, data) return ("%.1f, %.1f"):format(100 * data.x, 100 * data.y) end })

Provider("custom_text", { label = "Custom text", category = "Utilities",
    format = function(instance) return instance.text end })
Provider("separator", { label = "Separator", category = "Utilities" })
Provider("spacer", { label = "Spacer", category = "Utilities" })

Source("hearthstone", {
    world = true, provenance = "C_Item.GetItemCooldown",
    events = { BAG_UPDATE_COOLDOWN = true, BAG_UPDATE_DELAYED = true, HEARTHSTONE_BOUND = true, ITEM_DATA_LOAD_RESULT = ItemLoaded },
    available = function() return Method(C_Item, "GetItemCooldown") and Method(C_Item, "GetItemCount")
        and Method(C_Item, "GetItemNameByID") and Method(C_Item, "GetItemIconByID") end,
    read = function(id, state)
        local count = C_Item.GetItemCount(id, false, false, false, false)
        if not Count(count) then return Invalid(count) end
        if count == 0 then return "empty", nil, "travel-item-absent" end
        local name = C_Item.GetItemNameByID(id)
        if not Readable(name) then return Invalid(name) end
        if not Text(name) then
            if state.loaded == false then return "unavailable", nil, "item-data" end
            if not state.requested and Method(C_Item, "RequestLoadItemDataByID") then
                state.requested = true
                C_Item.RequestLoadItemDataByID(id)
                return "loading", nil, "item-data"
            end
            return state.requested and state.loaded == nil and "loading" or "unavailable", nil, "item-data"
        end
        local start, duration, enabled = C_Item.GetItemCooldown(id)
        if not Number(start) then return Invalid(start) end
        if not Number(duration) then return Invalid(duration) end
        if not Readable(enabled) then return Invalid(enabled) end
        if enabled ~= true and enabled ~= 1 then return "unavailable", nil, "item-cooldown" end
        local remaining = math.max(0, math.ceil(start + duration - GetTime()))
        local bind = id == 6948 and GetBindLocation and Text(GetBindLocation()) or nil
        return "ready", { remaining = remaining, name = name, destination = bind,
            icon = Whole(C_Item.GetItemIconByID(id), 1, MAX_INTEGER) }, nil, remaining > 0 and 1 or nil
    end,
})
function D.TravelCooldown(data)
    if data.remaining > 0 then
        return ("%d:%02d"):format(math.floor(data.remaining / 60), data.remaining % 60)
    end
end
Provider("hearthstone", { source = "hearthstone", selector = "itemID", optionalSelection = true, defaultSelection = 6948,
    label = "Hearthstone", category = "Utilities", format = function(_, data)
        local destination = data.destination or data.name
        local cooldown = D.TravelCooldown(data)
        return cooldown and (destination .. " · " .. cooldown) or destination
    end,
    compact = function(data) return nil, D.TravelCooldown(data) end,
})

Source("friends", {
    world = true, provenance = "C_FriendList", events = { FRIENDLIST_UPDATE = true },
    available = function() return Method(C_FriendList, "GetNumOnlineFriends") end,
    read = function()
        local amount = C_FriendList.GetNumOnlineFriends()
        if not Count(amount) then return Invalid(amount) end
        local list = {}
        if Method(C_FriendList, "GetNumFriends") and Method(C_FriendList, "GetFriendInfoByIndex") then
            for i = 1, Count(C_FriendList.GetNumFriends()) or 0 do
                local friend = C_FriendList.GetFriendInfoByIndex(i)
                if D.PlainTable(friend) and Readable(friend.connected) and friend.connected and Text(friend.name) then
                    local status = Readable(friend.dnd) and friend.dnd and "Do not disturb"
                        or Readable(friend.afk) and friend.afk and "Away" or nil
                    list[#list + 1] = { name = friend.name, area = Text(friend.area), class = Text(friend.className), status = status }
                    if #list == 8 then break end
                end
            end
        end
        return "ready", { amount = amount, members = list }
    end,
})

Source("guild", {
    world = true, provenance = "C_Club", events = { GUILD_ROSTER_UPDATE = true, PLAYER_GUILD_UPDATE = true,
        CLUB_MEMBER_PRESENCE_UPDATED = true, CLUB_MEMBER_ADDED = true, CLUB_MEMBER_REMOVED = true },
    available = function() return Method(C_Club, "GetGuildClubId") and Method(C_Club, "GetClubMembers")
        and Method(C_Club, "GetMemberInfo") and Enum and Enum.ClubMemberPresence and type(IsInGuild) == "function" end,
    read = function()
        local member = IsInGuild()
        if not Readable(member) then return Invalid(member) end
        if member == false then return "empty", nil, "no-guild" end
        local club = C_Club.GetGuildClubId()
        if not Whole(club, 1, MAX_INTEGER) then
            if not Readable(club) then return Invalid(club) end
            return "loading", nil, "guild-roster"
        end
        local roster = C_Club.GetClubMembers(club)
        if not D.PlainTable(roster) then return Invalid(roster) end
        if #roster == 0 then return "loading", nil, "guild-roster" end
        local presence, online, list = Enum.ClubMemberPresence, 0, {}
        for _, id in ipairs(roster) do
            if not Whole(id, 1, MAX_INTEGER) then return Invalid(id) end
            local info = C_Club.GetMemberInfo(club, id)
            if not D.PlainTable(info) then
                if not Readable(info) then return Invalid(info) end
                return "loading", nil, "guild-roster"
            end
            local status = info.presence
            if not Count(status) then return Invalid(status) end
            if status == presence.Unknown then return "loading", nil, "guild-roster" end
            if status == presence.Online or status == presence.OnlineMobile
                or status == presence.Away or status == presence.Busy then
                online = online + 1
                if #list < 8 and Text(info.name) then
                    local classID = Whole(info.classID, 1, 100)
                    local class = classID and GetClassInfo and Text((GetClassInfo(classID)))
                    local state = status == presence.Away and "Away" or status == presence.Busy and "Do not disturb"
                        or status == presence.OnlineMobile and "Mobile" or nil
                    list[#list + 1] = { name = info.name, area = Text(info.zone), class = class, status = state }
                end
            end
        end
        return "ready", { amount = online, members = list }
    end,
})

local function Online(_, data) return ("%d online"):format(data.amount) end
Provider("friends", { source = "friends", label = "Friends", category = "Social", format = Online })
Provider("guild", { source = "guild", label = "Guild", category = "Social", format = Online })

Source("mail", {
    world = true, provenance = "HasNewMail", events = { UPDATE_PENDING_MAIL = true, MAIL_INBOX_UPDATE = true },
    available = function() return type(HasNewMail) == "function" end,
    read = function()
        local pending = HasNewMail()
        if not Readable(pending) then return Invalid(pending) end
        local senders = {}
        if pending and type(GetLatestThreeSenders) == "function" then
            local latest = { GetLatestThreeSenders() }
            for i = 1, 3 do
                local name = latest[i]
                if Text(name) then senders[#senders + 1] = name end
            end
        end
        return "ready", { pending = pending == true or pending == 1, senders = senders }
    end,
})
Provider("mail", { source = "mail", label = "Mail", category = "Social",
    icon = function() return "Interface\\Icons\\INV_Letter_15" end,
    format = function(_, data) return data.pending and "New mail" or "No new mail" end })
Provider("micro_menu", { label = "Micro menu", category = "Utilities", format = function() return "Menu" end })
Provider("module_launcher", { label = "Module launcher", category = "Utilities", format = function(instance)
    local link = D.Launchers and D.Launchers[instance.destination or "settings"]
    return link and link.name or "TwichUI"
end })

local function BrokerLibrary()
    return LibStub and LibStub:GetLibrary("LibDataBroker-1.1", true)
end

function D.BrokerObject(name)
    local library = D.BrokerName(name) and BrokerLibrary()
    local object = library and type(library.GetDataObjectByName) == "function" and library:GetDataObjectByName(name)
    if D.PlainTable(object) then return object end
end

function D.BrokerOptions()
    local result, library = {}, BrokerLibrary()
    if library and type(library.DataObjectIterator) == "function" then
        for name, object in library:DataObjectIterator() do
            if D.BrokerName(name) and D.PlainTable(object) then result[#result + 1] = { value = name, label = name } end
        end
        table.sort(result, function(a, b) return a.label < b.label end)
    end
    return result
end

Source("external_broker", {
    provenance = "LibDataBroker-1.1", events = { ADDON_LOADED = true }, available = BrokerLibrary,
    read = function(name)
        local object = D.BrokerObject(name)
        if not object then return "unavailable", nil, "broker-missing" end
        local label, raw, icon = object.label, object.text, object.icon
        if not Readable(raw) then return "restricted", nil, "broker-text" end
        local text = Text(raw)
        if text then text = text:gsub("[%c]", " "):sub(1, 160) end
        label = Text(label)
        return "ready", { label = label and label:sub(1, 80) or name, text = text,
            icon = Whole(icon, 1, 2147483647) or Text(icon) }
    end,
    watch = function(name, changed)
        local library = BrokerLibrary()
        if not library then return end
        local consumer = {}
        local event = "LibDataBroker_AttributeChanged_" .. name
        library.RegisterCallback(consumer, event, function(_, _, key)
            if key == "text" or key == "label" or key == "icon" then changed() end
        end)
        library.RegisterCallback(consumer, "LibDataBroker_DataObjectCreated", function(_, id)
            if id == name then changed() end
        end)
        return function() library.UnregisterAllCallbacks(consumer) end
    end,
})
Provider("external_broker", { source = "external_broker", selector = "brokerName", label = "External broker", category = "Utilities",
    format = function(_, data) return data.text or data.label end })
Provider("dungeon", { label = "Dungeon Tracker", category = "Progression", format = function() return "No active run", "empty" end })
