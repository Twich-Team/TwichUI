-- Adventure Journal floor discovery, validated build references and fallbacks.
dofile(TESTS .. "harness.lua")
local client = MakeClient("Moofasa", { "!!!TwichUI" })
local function Load(module)
    local chunk = assert(loadfile(ROOT .. "adventure/" .. module .. ".lua"))
    setfenv(chunk, client)
    chunk()
end
for _, module in ipairs({ "Store", "Ids", "Content", "data/Dungeons1", "data/Dungeons2", "data/Raids",
    "data/Forever", "data/Availability", "data/ForeverCatalog", "data/InstanceMinimaps", "UI", "Routing", "QuestGraph" }) do
    Load(module)
end
local A = client.TwichUI.Adventure
A.Window = { Register = function() end }
Load("data/Cartography")
Load("Cartography")
Load("Journal")
local J, C = A.Journal, A.Content
local hall = C.Instance(3065)
client.GetBuildInfo = function() return "1.60.1", "71346" end
local counts = { [3065] = 6, [2998] = 35, [2999] = 9, [2959] = 25 }
for id, count in pairs(counts) do
    local row = assert(J.InstanceMinimap(C.Instance(id)))
    assert(row[1] == id and #row[3] == count and row[4] / row[6] * row[5] / row[7] == count)
    for _, file in ipairs(row[3]) do assert(type(file) == "number" and file > 0) end
end
local drowned = C.Instance(2970)
local excerpt = assert(J.InstanceMinimap(drowned))
assert(excerpt[1] == 2970 and excerpt[2] == "Ataal'Byzal" and #excerpt[3] == 9 and #excerpt.pieces == 9)
for _, piece in ipairs(excerpt.pieces) do
    local x, y, w, h, u0, u1, v0, v1 = unpack(piece)
    assert(x >= 0 and y >= 0 and x + w <= excerpt[4] and y + h <= excerpt[5])
    assert(u0 >= 0 and u1 > u0 and u1 <= 1 and v0 >= 0 and v1 > v0 and v1 <= 1)
end
assert(J.InstanceMinimap(C.Instance(2974)) == nil, "the exterior Blackmaw world model never appears as an interior")
local hallCrop = J.InstanceMinimap(hall)[8]
assert(hallCrop[1] == 108 and hallCrop[2] == 188 and hallCrop[3] == 414 and hallCrop[4] == 594)
client.GetBuildInfo = function() return "1.60.1", "71427" end
assert(J.InstanceMinimap(hall)[8] == hallCrop and J.InstanceMinimap(drowned) == excerpt)
local wailingOverhead = assert(J.InstanceMinimap(C.Instance(43)))
assert(#wailingOverhead[3] == 47 and #wailingOverhead.pieces == 47)
client.GetBuildInfo = function() return "1.60.1", "99999" end
assert(J.InstanceMinimap(hall) == nil)
assert(J.InstanceMinimap(drowned) == nil, "the world model excerpt is also build-scoped")
client.GetBuildInfo = function() error("build unavailable") end
assert(J.InstanceMinimap(hall) == nil)
client.GetBuildInfo = function() return "1.60.1", "71346" end

local mapInfo = {
    [279] = { name = "Wailing Caverns", mapType = 4 },
    [1413] = { name = "The Barrens", mapType = 3 },
    [1455] = { name = "Ironforge", mapType = 3 },
    [1420] = { name = "Tirisfal Glades", mapType = 3 },
    [1423] = { name = "Eastern Plaguelands", mapType = 3 },
    [1428] = { name = "Burning Steppes", mapType = 3 },
    [510] = { name = "The Hall of Thanes", mapType = 4 },
    [511] = { name = "The lower vaults", mapType = 4 },
    [512] = { name = "The upper vaults", mapType = 4 },
    [513] = { name = "Wrong game map", mapType = 4 },
    [514] = { name = "The Hall of Thanes", mapType = 5 },
}
local lostTiles = {}
client.C_Map = {
    GetMapInfo = function(id) return mapInfo[id] end,
    GetMapArtLayers = function(id)
        if not lostTiles[id] then
            return { { layerWidth = 256, layerHeight = 256, tileWidth = 256, tileHeight = 256 } }
        end
    end,
    GetMapArtLayerTextures = function(id) return { id + 5000 } end,
    GetMapGroupID = function(id) return id == 510 and 50 or nil end,
    GetMapGroupMembersInfo = function(id)
        assert(id == 50)
        return {
            { mapID = 510, order = 24, relativeHeightIndex = 3, name = "The gate" },
            { mapID = 1455, relativeHeightIndex = 2, name = "Exterior" },
            { mapID = 512, relativeHeightIndex = 2, name = "Upper vaults" },
            { mapID = 511, relativeHeightIndex = 1, name = "Lower vaults" },
            { mapID = 511, relativeHeightIndex = 1, name = "Duplicate" },
        }
    end,
}
client.C_EncounterJournal = { GetInstanceForGameMap = function(id) return id == 3065 and 100 end }
client.EJ_GetInstanceInfo = function(id) assert(id == 100); return nil, nil, nil, nil, nil, nil, 510 end
local native = J.MapData(hall)
assert(native.native and #native.floors == 3)
assert(native.floors[1][1] == 511 and native.floors[1][2] == "Lower vaults")
local approaches = { [189] = 1420, [329] = 1423, [230] = 1428, [229] = 1428, [1229] = 1428 }
for id, mapID in pairs(approaches) do
    local floors, exterior = J.MapPresentation(C.Instance(id))
    assert(not floors and exterior == mapID and J.ApproachPoint(C.Instance(id), mapID) == nil,
        "native outdoor zone art does not assign an unverified dungeon entrance pin")
end
assert(native.floors[2][1] == 512 and native.floors[3][1] == 510)
assert(select(5, J.MapPresentation(hall)) == nil, "true dungeon maps take precedence")

client.EJ_GetInstanceInfo = nil
client.C_Map.GetMapChildrenInfo = function(zone, kind, descend)
    assert(zone == 1455 and kind == nil and descend == true)
    return { { mapID = 513, name = "Wrong game map" }, { mapID = 510, name = "The Hall of Thanes" },
        { mapID = 514, name = "The Hall of Thanes" } }
end
assert(J.MapData(hall).floors[1][1] == 511, "native named children discover the floor group without an EJ ID")
lostTiles[510], lostTiles[511], lostTiles[512] = true, true, true
assert(J.MapData(hall).floors[1][1] == 514, "an exact named micro map also supplies client interior art")
lostTiles[514] = true
local floor, approachID, approachName, approach, minimap = J.MapPresentation(hall)
assert(floor == nil and approachID == 1455 and approachName == "Ironforge")
assert(approach[1] == 1455 and minimap[1] == 3065, "approach and overhead client art are independently available")
mapInfo[515] = { name = "The Drowned City", mapType = 4 }
client.C_EncounterJournal.GetInstanceForGameMap = function(id) return id == 2970 and 101 or 100 end
client.EJ_GetInstanceInfo = function(id) if id == 101 then return nil, nil, nil, nil, nil, nil, 515 end end
local nativeDrowned, _, _, _, fallbackExcerpt = J.MapPresentation(drowned)
assert(nativeDrowned and nativeDrowned.floors[1][1] == 515 and not fallbackExcerpt, "an exact client floor wins over the model excerpt")
client.EJ_GetInstanceInfo = nil
client.C_EncounterJournal.GetInstanceForGameMap = function(id) return id == 3065 and 100 end

local vector = function(x, y) return { GetXY = function() return x, y end } end
local entrances = {
    { name = "The Hall of Thanes", journalInstanceID = 101, position = vector(.1, .1) },
    { name = "Localized Hall", journalInstanceID = 100, position = vector(.42, .55) },
    { name = "The Hall of Thanes", journalInstanceID = 100, position = vector(.42, .55) },
}
client.C_EncounterJournal.GetDungeonEntrancesForMap = function(map) assert(map == 1455); return entrances end
local x, y, source = J.ApproachPoint(hall, 1455)
assert(x == .42 and y == .55 and source == "journal", "native exact journal ID beats a contradictory matching name")
assert(J.ApproachPoint(hall, 1413) == nil, "an unrelated map cannot supply the pin")
entrances[3].position = vector(.6, .2)
assert(J.ApproachPoint(hall, 1455) == nil, "different matching entrances do not get collapsed into a misleading pin")
entrances[3].position = vector(1.2, .55)
entrances[2].position = vector(0, 0)
assert(select(3, J.ApproachPoint(hall, 1455)) == "openmap",
    "out-of-bounds and zero placeholders leave only the independent approximate approach")
entrances[2].position = vector(0 / 0, .55)
assert(select(3, J.ApproachPoint(hall, 1455)) == "openmap", "invalid coordinates cannot propagate into frame anchoring")
client.C_EncounterJournal.GetInstanceForGameMap = nil
x, y, source = J.ApproachPoint(hall, 1455)
assert(x == .1 and y == .1 and source == "journal", "only an exact catalog name is used with no native ID")
client.C_EncounterJournal = nil
x, y, source = J.ApproachPoint(hall, 1455)
assert(x == .277 and y == .479 and source == "openmap", "the pinned approach uses Ironforge's normalized coordinates")
local mapped = { [2959] = 1416, [2970] = 1434, [2974] = 1447, [2994] = 1445, [2998] = 1437, [3001] = 1449, [3039] = 2548 }
for id, map in pairs(mapped) do
    x, y, source = J.ApproachPoint(C.Instance(id), map)
    assert(source == "openmap" and x > 0 and x < 1 and y > 0 and y < 1)
end
assert(J.ApproachPoint(C.Instance(2999), 1420) == nil, "the Undercity point must never appear on Tirisfal's art")

local wailing = C.Instance(43)
client.C_Map.GetMapChildrenInfo = function(zone)
    assert(zone == 1413)
    return { { mapID = 279, name = "Wailing Caverns" } }
end
local wailingFloor, barrens, _, wailingApproach, wailingOverhead = J.MapPresentation(wailing)
assert(not wailingFloor and barrens == 1413 and wailingApproach[1] == 1413,
    "the incomplete older floor is suppressed while the native Barrens chart stays available")
client.GetInstanceInfo = function() return "Wailing Caverns", "party", nil, nil, nil, nil, nil, 43 end
client.C_Map.GetBestMapForUnit = function() return 279 end
assert(not J.MapData(wailing), "an incomplete floor also stays suppressed during gameplay")
client.GetInstanceInfo = nil
local R = client.TwichUI
R.MapExploreData = { dungeons = { [43] = { entrance = { 1, -751.1, -2209.2 } } } }
local frame = { cont = 1 }
R.MapView = { MapFrame = function(map) assert(map == 1413); return frame end }
R.MapViewMath = { ToMap = function(actual, worldX, worldY)
    assert(actual == frame and worldX == -751.1 and worldY == -2209.2)
    return .47, .36
end }
x, y, source = J.ApproachPoint(wailing, barrens)
assert(x == .47 and y == .36 and source == "map inventory", "the existing checked entrance converts through the player's client map")
frame.cont = 0
assert(J.ApproachPoint(wailing, barrens) == nil, "a point on another continent must never be drawn")

client.C_Map = nil
floor, approachID, approachName, approach, minimap = J.MapPresentation(hall)
assert(not floor and not approachID and not approach and minimap[1] == 3065, "an optional map API does not suppress known client art")
A.Reference.instanceMinimaps = nil
assert(J.InstanceMinimap(hall) == nil)
assert(wailingOverhead[1] == 43 and wailingOverhead[4] == 1841 and wailingOverhead[5] == 1177
    and #wailingOverhead.pieces == 47, "the complete native overhead art supplements the official approach")
for _, piece in ipairs(wailingOverhead.pieces) do
    assert(piece[1] >= 0 and piece[2] >= 0 and piece[1] + piece[3] <= wailingOverhead[4]
        and piece[2] + piece[4] <= wailingOverhead[5] and piece[9] == 1)
end
local uv
local texture = { SetTexCoord = function(_, ...) uv = { ... } end }
J.MapPieceTexCoord(texture, { 0, 0, 0, 0, .1, .25, .4, .75, 1 })
assert(#uv == 8 and uv[1] == .1 and uv[2] == .75 and uv[5] == .1 and uv[6] == .4,
    "the map texture uses the same clockwise orientation as its observed encounter markers")
print("adventure map coverage: OK")
