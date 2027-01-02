-- TwichUI: Vendors and trainers, built-in places (spirit healers and moonwells)
-- Read from the QuestieDB addon when the player has it installed, through its public API (GetLibQuestieDB). None of its
-- data is part of TwichUI: nothing is copied into the addon or the saved list, shared or shown in World Knowledge, and
-- without QuestieDB there is nothing here. Entries have the saved list's shape plus builtin = true, and are read only.
--   Spirit healers: the spawns of creature 6491. One you have noted yourself (or were sent) takes the place of the
--     built-in one near it.
--   Moonwells: the spawns of the game objects named below (an object can't be noted by visiting, so they come only from
--     here). Corrupted wells and spell-focus markers are left out.
-- QuestieDB's places are keyed by area id; its own area-to-map table is read as text (never run as code).
-- Read once per session, the first time a map, minimap or search asks.

local R = TwichUI
local NS, NK, NP = R.NpcStore, R.NpcKinds, R.NpcPrefs
local B = {}
R.NpcBuiltIn = B

B.CONTRACT = 6   -- the first with GetLibQuestieDB
B.SPIRIT_HEALER = 6491
B.MOONWELLS = { 19549, 19550, 19551, 19552, 20806, 174795, 177272, 177273, 177277, 177278, 177279, 177280, 177281 }

local loaded          -- every built-in place, once QuestieDB has been read
local shown, rows     -- what stands beside the saved list now, and its search rows
local EMPTY = {}

local function Areas(lib)
    local zone = lib.Support.Get("ZoneDB")
    local out = {}
    for area, map in zone.private.areaIdToUiMapId:gmatch("%[(%d+)%]%s*=%s*(%d+)") do
        out[tonumber(area)] = tonumber(map)
    end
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
        if map and NS.ValidMap(map) then
            for _, p in ipairs(spawns[area]) do
                local x, y = math.floor(p[1] * 100 + 0.5), math.floor(p[2] * 100 + 0.5)
                if NS.ValidCoord(x) and NS.ValidCoord(y) then
                    local twin = false
                    for _, e in ipairs(out) do
                        if e.m == map and e.tags[kind] and math.max(math.abs(e.x - x), math.abs(e.y - y)) <= NS.NEAR then
                            twin = true
                            break
                        end
                    end
                    if not twin then
                        out[#out + 1] = { id = id, n = name, m = map, x = x, y = y, tags = { [kind] = true }, builtin = true }
                    end
                end
            end
        end
    end
end

local function Read(lib)
    local out, areas = {}, Areas(lib)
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
    if not B.Available() then return EMPTY end
    local ok, result = pcall(function()
        local lib = GetLibQuestieDB(B.CONTRACT, "TwichUI")
        return lib and Read(lib) or {}
    end)
    if not ok and R.Fault then R.Fault("vendors and trainers", result) end
    loaded = ok and result or {}
    return loaded
end

-- The built-in places to show: none while the choice is off, and none where your list already has that NPC.
function B.Entries()
    if not NP.Get("builtIn") then return EMPTY end
    if shown then return shown end
    local all = Load()
    if all == EMPTY then return EMPTY end
    shown = {}
    for _, e in ipairs(all) do
        if not NS.Near(e.id, e.m, e.x, e.y) then shown[#shown + 1] = e end
    end
    return shown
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

-- The built-in places as the NPC search's rows (npcs/Knowledge.lua's shape).
function B.Rows()
    local entries = B.Entries()
    if rows and rows.of == entries then return rows end
    rows = { of = entries }
    for _, e in ipairs(entries) do
        local zone = R.NpcKnowledge.ZoneName(e.m)
        local role = NK.Describe(e.tags)
        rows[#rows + 1] = { e = e, lname = e.n:lower(), zone = zone, lzone = zone:lower(), role = role, more = 0,
            hay = (e.n .. " " .. zone .. " " .. role):lower() }
    end
    return rows
end

NS.OnChange(function() shown = nil end)
