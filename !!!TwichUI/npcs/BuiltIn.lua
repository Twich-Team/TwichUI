-- TwichUI: Vendors and trainers, built-in places (moonwells and spirit healers)
-- Two sources, neither saved, shared or shown in World Knowledge; entries have the saved list's shape plus
-- builtin = "twichui" or "questie", and are read only.
--   TwichUI's own moonwells (npcs/Places.lua), there for everyone.
--   Vendors and profession trainers from ForeverDB.net, in the TwichUI_Places addon (GPL-3.0, loaded on demand; its
--     Data.lua is the only place that data lives). A vendor's kinds come from what it sells when that is shipped, and
--     otherwise from the title under its name.
--   The QuestieDB addon, only when the player has it installed, through its public API (GetLibQuestieDB): spirit healers
--     (the spawns of creature 6491) and any moonwell TwichUI's list doesn't have. None of its data is part of TwichUI.
--     Its places are keyed by area id; its own area-to-map table is read as text (never run as code).
-- A spirit healer you have noted yourself (or were sent) takes the place of the built-in one near it.
-- Read once per session, the first time a map, minimap or search asks.

local R = TwichUI
local NS, NK, NP = R.NpcStore, R.NpcKinds, R.NpcPrefs
local B = {}
R.NpcBuiltIn = B

B.CONTRACT = 6   -- the first with GetLibQuestieDB
B.SPIRIT_HEALER = 6491
B.MOONWELLS = { 19549, 19550, 19551, 19552, 20806, 174795, 177272, 177273, 177277, 177278, 177279, 177280, 177281 }

local own             -- TwichUI's places
local loaded          -- those and QuestieDB's, once it has been read
local shown, rows     -- what stands beside the saved list now, and its search rows
local shownOf
local EMPTY = {}

local function Areas(lib)
    local zone = lib.Support.Get("ZoneDB")
    local out = {}
    for area, map in zone.private.areaIdToUiMapId:gmatch("%[(%d+)%]%s*=%s*(%d+)") do
        out[tonumber(area)] = tonumber(map)
    end
    return out
end

-- One place, unless the same kind is already within a spawn's distance of it.
local function Add(out, source, id, name, kind, map, px, py)
    local x, y = math.floor(px * 100 + 0.5), math.floor(py * 100 + 0.5)
    if not (NS.ValidMap(map) and NS.ValidCoord(x) and NS.ValidCoord(y)) then return end
    for _, e in ipairs(out) do
        if e.m == map and e.tags[kind] and math.max(math.abs(e.x - x), math.abs(e.y - y)) <= NS.NEAR then return end
    end
    out[#out + 1] = { id = id, n = name, m = map, x = x, y = y, tags = { [kind] = true }, builtin = source }
end

-- What a vendor's title says it sells, for data without stock.
local TITLES = {
    { "reagent", "reagents" }, { "ammunition", "ammo" }, { "arrow", "ammo" }, { "bowyer", "ammo" }, { "gunsmith", "ammo" },
    { "trade supplies", "trade" }, { "trade goods", "trade" }, { "supplies", "trade" }, { "innkeeper", "food" },
    { "food", "food" }, { "drink", "food" }, { "baker", "food" }, { "butcher", "food" }, { "bartender", "food" },
    { "cheese", "food" }, { "fruit", "food" }, { "bag", "bags" }, { "recipe", "recipes" },
}
local function VendorTags(title, items)
    local tags = {}
    for _, id in ipairs(items or {}) do
        local _, _, _, _, _, class, sub = C_Item.GetItemInfoInstant(id)
        local kind = class and NK.ItemKind(class, sub)
        if kind then tags[kind] = true end
    end
    local low = title:lower()
    if not next(tags) then
        for _, t in ipairs(TITLES) do
            if low:find(t[1], 1, true) then tags[t[2]] = true break end
        end
        if not next(tags) then tags.vendor = true end
    end
    if low:find("innkeeper", 1, true) then tags.innkeeper = true end
    return tags
end

-- The ForeverDB rows, when TwichUI_Places is there and turned on.
local function ForeverDB(out)
    if not R.NpcPlaceData and C_AddOns and C_AddOns.LoadAddOn then pcall(C_AddOns.LoadAddOn, "TwichUI_Places") end
    local data = R.NpcPlaceData
    if not data then return end
    local function One(row, tags)
        local id, name, title, side, map = row[1], NS.CleanName(row[2]), NS.CleanTitle(row[3]), row[4], row[5]
        local x, y = math.floor(row[6] * 100 + 0.5), math.floor(row[7] * 100 + 0.5)
        if not (NS.ValidId(id) and name and NS.ValidMap(map) and NS.ValidCoord(x) and NS.ValidCoord(y)) then return end
        local e = { id = id, n = name, m = map, x = x, y = y, tags = tags, t = title, f = NS.FACTIONS[side] and side or nil,
            builtin = "foreverdb", classic = row[8] == false or nil }
        out[#out + 1] = e
        return e
    end
    for _, row in ipairs(data.vendors) do
        local ids = {}
        for i = 1, #row[9], 2 do ids[#ids + 1] = row[9][i] end   -- item id, price, item id, price, ...
        local items = NS.CleanItems(ids)
        local e = One(row, VendorTags(row[3], items))
        if e then e.s, e.prices = items, row[9] end
    end
    for _, row in ipairs(data.trainers) do
        local e = One(row, { profTrainer = true })
        if e then e.prof = NS.CleanProfession(row[9]) end
    end
end

-- Dungeon and raid entrances: TwichUI.ForeverLootData.entrances (TwichUI_Places), rows of
-- { instance id, UiMapID, x, y, name, "dungeon" or "raid" }, x and y in percent. Not through Add: several entrances can be a
-- few yards apart, and each keeps its own name. The id is negative so it can't be taken for a creature's.
local function Entrances(out, list)
    for _, row in ipairs(type(list) == "table" and list or {}) do
        local id, map, name, kind = row[1], row[2], NS.CleanName(row[5]), row[6]
        local x, y = math.floor((row[3] or -1) * 100 + 0.5), math.floor((row[4] or -1) * 100 + 0.5)
        if NS.ValidId(id) and name and (kind == "dungeon" or kind == "raid") and NS.ValidMap(map)
            and NS.ValidCoord(x) and NS.ValidCoord(y) then
            out[#out + 1] = { id = -id, n = name, m = map, x = x, y = y, tags = { [kind] = true }, builtin = "foreverdb" }
        end
    end
end

local function Own()
    if own then return own end
    local out = {}
    for _, p in ipairs(R.NpcPlaces.moonwell) do
        local unsure = p[4] == "unconfirmed"
        local name = (p[5] or "Moonwell") .. (unsure and " (unconfirmed)" or "")
        local before = #out
        Add(out, "twichui", 0, name, "moonwell", p[1], p[2], p[3])
        if unsure and #out > before then out[#out].unconfirmed = true end
    end
    ForeverDB(out)
    Entrances(out, R.ForeverLootData and R.ForeverLootData.entrances)   -- after ForeverDB, which loads TwichUI_Places
    if #out > 0 then own = out end   -- the client may not answer for its maps yet
    return out
end

local function Place(out, areas, id, name, kind, spawns)
    name = NS.CleanName(name)
    if not name or type(spawns) ~= "table" then return end
    local zones = {}
    for area in pairs(spawns) do zones[#zones + 1] = area end
    table.sort(zones)
    for _, area in ipairs(zones) do
        local map = areas[area]
        if map then
            for _, p in ipairs(spawns[area]) do Add(out, "questie", id, name, kind, map, p[1], p[2]) end
        end
    end
end

local function Read(lib)
    local out, areas = {}, Areas(lib)
    for i, e in ipairs(Own()) do out[i] = e end
    Place(out, areas, B.SPIRIT_HEALER, lib.Npc.name(B.SPIRIT_HEALER), "spirit", lib.Npc.spawns(B.SPIRIT_HEALER))
    for _, id in ipairs(B.MOONWELLS) do
        Place(out, areas, id, lib.Object.name(id), "moonwell", lib.Object.spawns(id))
    end
    return out
end

-- Whether QuestieDB is there to read.
function B.Available() return type(GetLibQuestieDB) == "function" end

local function Load()
    if loaded then return loaded end
    if not B.Available() then return Own() end
    local ok, result = pcall(function()
        local lib = GetLibQuestieDB(B.CONTRACT, "TwichUI")
        return lib and Read(lib) or Own()
    end)
    if not ok and R.Fault then R.Fault("vendors and trainers", result) end
    loaded = ok and result or Own()
    return loaded
end

-- The built-in places to show: none while the choice is off, and none where your list already has that NPC.
function B.Entries()
    if not NP.Get("builtIn") then return EMPTY end
    local all = Load()
    if shown and shownOf == all then return shown end
    local out = {}
    for _, e in ipairs(all) do
        if not NS.Near(e.id, e.m, e.x, e.y) then out[#out + 1] = e end
    end
    if #out > 0 then shown, shownOf = out, all end
    return out
end

-- The saved list with the built-in places after it: what the map and minimap draw. Read only.
function B.With(list)
    local extra = B.Entries()
    if #extra == 0 then return list end
    local out = {}
    for i, e in ipairs(list) do out[i] = e end
    for _, e in ipairs(extra) do out[#out + 1] = e end
    return out
end

-- The price in copper the data gives for an item at a built-in vendor, or nil.
function B.Price(e, id)
    local p = e.builtin and e.prices
    for i = 1, p and #p or 0, 2 do
        if p[i] == id then return p[i + 1] > 0 and p[i + 1] or nil end
    end
end

function B.Row(e) return B.Rows().byEntry[e] end

-- The kinds' plural names ("Moonwells", "Raids"), so a search for a category finds its places by either number.
local function Categories(tags)
    local words = {}
    for id in pairs(tags) do
        local k = NK.BY_ID[id]
        if k then words[#words + 1] = k.label end
    end
    return table.concat(words, " ")
end

-- The built-in places as the NPC search's rows (npcs/Knowledge.lua's shape).
function B.Rows()
    local entries = B.Entries()
    if rows and rows.of == entries then return rows end
    rows = { of = entries, byEntry = {} }
    for _, e in ipairs(entries) do
        local zone = R.NpcKnowledge.ZoneName(e.m)
        local role = NK.Describe(e.tags)
        rows[#rows + 1] = { e = e, lname = e.n:lower(), zone = zone, lzone = zone:lower(), role = role, more = 0,
            hay = (e.n .. " " .. zone .. " " .. role .. " " .. Categories(e.tags) .. " " .. (e.t or "")):lower() }
        rows.byEntry[e] = rows[#rows]
    end
    return rows
end

NS.OnChange(function() shown = nil end)
