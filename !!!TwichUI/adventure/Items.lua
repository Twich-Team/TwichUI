-- Adventure Center: item facts as the client gives them, arriving late. Nothing here guesses a value: until the client
-- answers, an item is "loading"; when the client's name differs from the reference name it is a "mismatch" (the
-- reference item ID may not mean the same item on Forever) and the item is left out of recommendations.
local R = TwichUI
local A = R.Adventure or {}
R.Adventure = A
local It = {}
A.Items = It
local Plain = A.Ids.Plain

It.MAX_CACHE = 3000
local cache, size = {}, 0
local waiting, waitCount = {}, 0
local listeners = {}
It.requests = 0

local function Info(id)
    local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if type(fn) ~= "function" then return nil end
    local ok, name, link, quality, level, minLevel, class, subclass, stack, equipLoc, icon, sell, classID, subclassID =
        pcall(fn, id)
    if not ok then return nil end
    name = Plain(name)
    if type(name) ~= "string" then return nil end
    return { name = name, link = Plain(link), quality = Plain(quality), level = Plain(level), minLevel = Plain(minLevel),
        class = Plain(class), subclass = Plain(subclass), equipLoc = Plain(equipLoc), icon = Plain(icon),
        sell = Plain(sell), classID = Plain(classID), subclassID = Plain(subclassID) }
end
function It.Instant(id)
    local fn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if type(fn) ~= "function" then return nil end
    local ok, _, _, _, equipLoc, icon, classID, subclassID = pcall(fn, id)
    if not ok then return nil end
    return { equipLoc = Plain(equipLoc), icon = Plain(icon), classID = Plain(classID), subclassID = Plain(subclassID) }
end

local function Request(id)
    if waiting[id] or waitCount >= 400 then return end
    waiting[id], waitCount = true, waitCount + 1
    It.requests = It.requests + 1
    if C_Item and type(C_Item.RequestLoadItemDataByID) == "function" then pcall(C_Item.RequestLoadItemDataByID, id) end
end

-- Compare against the caller's reference independently from the cached client facts. A lookup from
-- history or chat may have warmed the cache without a reference name.
local function WithReference(row, expected)
    if row.state ~= "ready" or not expected or A.Content.Normalize(expected) == A.Content.Normalize(row.name) then return row end
    if not row.mismatch or row.mismatch.expected ~= expected then
        local mismatch = {}
        for k, v in pairs(row) do if k ~= "mismatch" then mismatch[k] = v end end
        mismatch.expected, mismatch.state = expected, "mismatch"
        row.mismatch = mismatch
    end
    return row.mismatch
end

-- Returns client item facts with the reference state for this caller, if any.
function It.Get(id, expected)
    if type(id) ~= "number" then return nil end
    local row = cache[id]
    if row and row.state ~= "loading" then return WithReference(row, expected) end
    local info = Info(id)
    if not info then
        if not row then
            local instant = It.Instant(id) or {}
            row = { id = id, state = "loading", name = expected, icon = instant.icon, equipLoc = instant.equipLoc,
                classID = instant.classID, subclassID = instant.subclassID, expected = expected }
            if size < It.MAX_CACHE then cache[id], size = row, size + 1 end
        end
        Request(id)
        return row
    end
    info.id = id
    info.state = "ready"
    if row or size < It.MAX_CACHE then
        if not row then size = size + 1 end
        cache[id] = info
    end
    return WithReference(info, expected)
end

-- Browsing a large source catalog must not request every item from the server.
local browse = {}
-- Search only needs a name. Reuse resolved client data without querying
-- equipment, quality, or the server for every unmatched catalogue item.
function It.SearchName(id, reference)
    local row = cache[id]
    if row and row.state ~= "loading" and row.name then return row.name end
    return reference
end

function It.Browse(id, expected)
    local row = cache[id]
    if row and row.state ~= "loading" then return WithReference(row, expected) end
    if not browse[id] then
        local instant = It.Instant(id) or {}
        local quality = C_Item and C_Item.GetItemQualityByID
        if type(quality) == "function" then
            local ok, value = pcall(quality, id)
            if ok then instant.quality = Plain(value) end
        end
        instant.state = "loading"
        browse[id] = instant
    end
    return row or browse[id]
end

function It.OnReady(id, fn) listeners[id] = fn end
-- GET_ITEM_INFO_RECEIVED: only items we asked for are re-read; a burst of answers refreshes the open page once.
local refreshQueued = false
function It.Received(id, success)
    id = Plain(id)
    if type(id) ~= "number" or not waiting[id] then return end
    waiting[id], waitCount = nil, waitCount - 1
    local row = cache[id]
    if row and row.state == "loading" then
        if success == false then row.state = "unavailable"
        else It.Get(id, row.expected) end
    end
    if not refreshQueued and C_Timer and C_Timer.After then
        refreshQueued = true
        C_Timer.After(0.2, function()
            refreshQueued = false
            for _, fn in pairs(listeners) do pcall(fn) end
        end)
    end
end
function It.Pending() return waitCount end
function It.CacheSize() return size end
function It.Reset() cache, size, waiting, waitCount, browse = {}, 0, {}, 0, {} end

-- Who can use it, as far as evidence goes. Returns "yes", "approx" (armor type by class rules, which a level or a talent
-- can change), "no" (the rule says not this class) or "unknown" (weapons: trainable skills; and anything not yet loaded).
local ARMOR = { -- subclassID of Armor (classID 4): 1 cloth, 2 leather, 3 mail, 4 plate
    [1] = { all = true },
    [2] = { WARRIOR=true, PALADIN=true, HUNTER=true, ROGUE=true, SHAMAN=true, DRUID=true },
    [3] = { WARRIOR=true, PALADIN=true, HUNTER=true, SHAMAN=true },
    [4] = { WARRIOR=true, PALADIN=true },
}
local ANYONE = { INVTYPE_FINGER=true, INVTYPE_TRINKET=true, INVTYPE_NECK=true, INVTYPE_CLOAK=true }
function It.Usable(row, class)
    if not row or row.state ~= "ready" then return "unknown" end
    local loc = row.equipLoc
    if loc == nil or loc == "" then return row.classID and "yes" or "unknown" end
    if ANYONE[loc] then return "yes" end
    if row.classID == 4 and ARMOR[row.subclassID] then
        local rule = ARMOR[row.subclassID]
        if rule.all then return "yes" end
        if not class then return "unknown" end
        return rule[class] and "approx" or "no"
    end
    return "unknown"
end

-- Gear hints require a readable native tooltip so class, proficiency, profession and other red
-- requirements can suppress a suggestion. Missing information keeps the entry browseable.
function It.EquipmentLines(row, level)
    if not row or row.state ~= "ready" or type(row.link) ~= "string" or not row.equipLoc or row.equipLoc == "" then return nil end
    if type(level) ~= "number" or type(row.minLevel) ~= "number" or row.minLevel > level then return nil end
    local tooltip = C_TooltipInfo and C_TooltipInfo.GetHyperlink
    if not (tooltip and R.GearData and R.GearData.RedLines) then return nil end
    local ok, data = pcall(tooltip, row.link)
    data = ok and Plain(data)
    local lines = type(data) == "table" and Plain(data.lines)
    if type(lines) ~= "table" or #lines == 0 then return nil end
    local readable, red = pcall(R.GearData.RedLines, lines)
    if readable and red == 0 then return lines end
end

local SLOT = { INVTYPE_HEAD="Head", INVTYPE_NECK="Neck", INVTYPE_SHOULDER="Shoulder", INVTYPE_CLOAK="Back", INVTYPE_CHEST="Chest",
    INVTYPE_ROBE="Chest", INVTYPE_WRIST="Wrist", INVTYPE_HAND="Hands", INVTYPE_WAIST="Waist", INVTYPE_LEGS="Legs", INVTYPE_FEET="Feet",
    INVTYPE_FINGER="Ring", INVTYPE_TRINKET="Trinket", INVTYPE_WEAPON="One-hand", INVTYPE_WEAPONMAINHAND="Main hand",
    INVTYPE_WEAPONOFFHAND="Off hand", INVTYPE_2HWEAPON="Two-hand", INVTYPE_SHIELD="Shield", INVTYPE_HOLDABLE="Held in off-hand",
    INVTYPE_RANGED="Ranged", INVTYPE_RANGEDRIGHT="Ranged", INVTYPE_THROWN="Thrown", INVTYPE_RELIC="Relic", INVTYPE_BAG="Bag" }
It.SLOTS = { "Head", "Neck", "Shoulder", "Back", "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet", "Ring", "Trinket",
    "One-hand", "Main hand", "Off hand", "Two-hand", "Shield", "Held in off-hand", "Ranged", "Other" }
function It.Slot(row)
    if not row then return nil end
    local loc = row.equipLoc
    if loc and SLOT[loc] then return SLOT[loc] end
    if row.state == "loading" then return nil end
    return "Other"
end
It.QUALITY = { [0] = { .62, .62, .62 }, [1] = { 1, 1, 1 }, [2] = { .12, 1, 0 }, [3] = { 0, .44, .87 }, [4] = { .64, .21, .93 }, [5] = { 1, .5, 0 } }
It.QUALITY_NAME = { [0] = "Poor", [1] = "Common", [2] = "Uncommon", [3] = "Rare", [4] = "Epic", [5] = "Legendary" }

-- Counts the player holds now (bags only, or bags plus the bank the client knows this session).
function It.Count(id, bank)
    local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
    if type(fn) ~= "function" then return nil end
    local ok, n = pcall(fn, id, bank and true or false)
    n = ok and Plain(n) or nil
    return type(n) == "number" and n or nil
end
