local clock, mapID, x, y, facing = 10, 213, .25, .65, math.pi / 2
local minimapID
local instance, kind, combat, encounter, restricted = 389, "party", false, false, false
local activeTimer, driver, mapReads, coordinateReads = nil, nil, 0, 0
local area, minimapText = "The Cleft"
local secret = {}
local function Load(file)
    assert(loadfile(ROOT .. file .. ".lua"))()
end

TwichUI = {}
issecretvalue = function(value) return value == secret end
GetTime = function() return clock end
GetBuildInfo = function() return "1.60.1", "71346" end
GetInstanceInfo = function() return "Dungeon", kind, 1, nil, 5, nil, nil, instance end
GetSubZoneText = function() return area end
GetMinimapZoneText = function() return minimapText end
GetZoneText = function() return "The Barrens" end
InCombatLockdown = function() return combat end
Enum = { UIMapType = { Dungeon = 4, Micro = 5 }, AddOnRestrictionType = { Map = 4, Combat = 0, Encounter = 1 } }
C_InstanceEncounter = { IsEncounterInProgress = function() return encounter end }
C_RestrictedActions = { IsAddOnRestrictionActive = function(which) return which == 4 and restricted end }
C_Map = {
    GetBestMapForUnit = function(unit)
        assert(unit == "player")
        mapReads = mapReads + 1
        return mapID
    end,
    GetMapInfo = function(id) return (id == 291 or id == 213) and { mapType = Enum.UIMapType.Dungeon } end,
    GetPlayerMapPosition = function(id, unit)
        assert(unit == "player" and (id == mapID or id == minimapID))
        coordinateReads = coordinateReads + 1
        return { GetXY = function() return x, y end }
    end,
}
C_Minimap = { GetUiMapID = function() return minimapID end }
GetPlayerFacing = function() return facing end
C_Timer = { NewTicker = function(interval, update)
    assert(not activeTimer and interval == .25)
    activeTimer = update
    return { Cancel = function() activeTimer = nil end }
end }
CreateFrame = function()
    driver = { events = {}, SetScript = function(self, script, callback) self[script] = callback end,
        RegisterEvent = function(self, event) self.events[event] = true end,
        UnregisterAllEvents = function(self) self.events = {} end }
    return driver
end

Load("map/Data")
Load("adventure/Ids")
Load("adventure/DungeonPosition")
local position = TwichUI.Adventure.DungeonPosition
local binding = assert(position.BindMap(389, { 213 }, true))

assert(position.Snapshot().status == "unavailable" and mapReads == 0)
local one, two = {}, {}
local last
position.Subscribe(one, function(sample) last = sample end)
position.Subscribe(two, function(sample) sample.x = .9 end)
local u, v, heading, point = position.Project(last, binding)
assert(last.status == "live" and last.floor == 213 and last.confidence == "direct")
assert(position.AreaLabel(last, 389) == "Current area · The Cleft" and not position.AreaLabel(last, 36))
assert(u == .25 and v == .65 and heading == math.pi / 2 and point.timestamp == clock)
assert(position.Snapshot().x == .25 and coordinateReads == 1, "views never share writable sample tables")
assert(not position.Project(last, { instance = 389, mapID = 225 }))
assert(not position.Project(last, { instance = 34, mapID = 213 }))
assert(not position.Project(last, { instance = 389, mapID = 213, calibration = {} }), "unreviewed crops stay unpositioned")
assert(not position.BindMap(389, { 213, unavailable = true }, true), "a missing map floor never supports a point")
assert(not position.BindMap(389, { 213, atlasOnly = true }, true),
    "an illustrated-only floor needs its own coordinate binding even when it has a displayed map ID")

clock = clock + .10
activeTimer()
assert(coordinateReads == 1, "the shared service bounds its sampling frequency")
clock = clock + .70
assert(position.Snapshot().status == "stale" and not position.Snapshot().x and not position.Project(last, binding))
activeTimer()
assert(coordinateReads == 2)
facing = secret
clock = clock + .26
activeTimer()
assert(last.status == "live" and last.facing == nil, "a missing heading does not hide a valid position")

local reads = mapReads
combat = true
driver:OnEvent("PLAYER_REGEN_DISABLED")
assert(last.status == "unavailable" and not last.x)
activeTimer()
assert(mapReads == reads and position.Read().reason == "restricted", "combat suppresses map reads")
assert(not activeTimer, "restricted reads wait for a context event")
combat, encounter = false, true
assert(position.Read().reason == "restricted" and mapReads == reads)
encounter, restricted = false, true
x = secret
driver:OnEvent("ADDON_RESTRICTION_STATE_CHANGED")
assert(mapReads == reads, "the change event invalidates the sample before asking for the new policy")
activeTimer()
assert(mapReads == reads + 1 and last.reason == "coordinates" and not activeTimer,
    "a map-only flag permits one ordinary read and an unreadable result stops polling")
assert(position.AreaLabel(last, 389) == "Current area · The Cleft" and not position.Project(last, binding),
    "the native minimap area label survives the map restriction without exposing coordinates")
minimapID = 213
local metadata = position.Read()
assert(metadata.restrictionState == "active" and position.ReportedFloor(metadata, { binding }) == 213)
local _, reported = position.FollowFloor(metadata, { binding })
assert(reported == 213 and not position.MatchFloor(metadata, { binding }) and metadata.facing == nil
    and not metadata.x, "the floor metadata cannot act as a live projection")
assert(not position.ReportedFloor(metadata, { { instance = 43, mapID = 213, floor = 213 } }))
assert(not position.ReportedFloor(metadata, { { instance = 389, mapID = 213, floor = 900, calibration = {} } }))
for _, unknown in ipairs({ 9999, secret }) do
    minimapID = unknown
    assert(not position.Read().nativeFloor, "foreign or secret minimap IDs do not identify a floor")
end
minimapID = nil
area = "The Cavern"
clock = clock + 1
driver:OnEvent("ZONE_CHANGED_INDOORS")
activeTimer()
assert(last.area == "The Cavern", "changes to a plain area reach subscribers in the same restricted state")
area = secret
driver:OnEvent("ZONE_CHANGED_INDOORS")
activeTimer()
assert(not last.area, "an indoor change clears unavailable or secret area text immediately")
area = "Dungeon"
assert(not position.Read().area, "the instance name alone never implies a known part of it")
minimapText = "The Barrens"
assert(not position.Read().area, "the broader zone shown by the minimap is not a dungeon room")
minimapText = "The Inner Hall"
assert(position.Read().area == "The Inner Hall" and position.Read().areaSource == "minimap-text")
minimapText = nil
area = "The Cavern"
x, facing = .25, math.pi / 2
local direct = position.Read()
local directX, directY, directHeading = position.Project(direct, binding)
assert(direct.restriction == "map" and directX == .25 and directY == .65 and directHeading == facing,
    "the map-only flag cannot discard plain native coordinates and facing")
local mapPositionAPI = C_Map.GetPlayerMapPosition
C_Map.GetPlayerMapPosition = function() return { x = .25, y = .65 } end
assert(position.Project(position.Read(), binding) == .25, "a plain coordinate pair does not need a vector method")
C_Map.GetPlayerMapPosition = mapPositionAPI
local restrictionAPI = C_RestrictedActions.IsAddOnRestrictionActive
C_RestrictedActions.IsAddOnRestrictionActive = function(which)
    if which == 4 then return secret end
    return restrictionAPI(which)
end
reads = coordinateReads
assert(position.Read().restrictionState == "unreadable" and coordinateReads == reads,
    "an unreadable restriction state still stops coordinate reads")
C_RestrictedActions.IsAddOnRestrictionActive = restrictionAPI
reads = mapReads
restricted = false
driver:OnEvent("ADDON_RESTRICTION_STATE_CHANGED")
activeTimer()
assert(last.status == "live" and mapReads == reads + 1)

driver:OnEvent("PLAYER_LEAVING_WORLD")
assert(not last.x and position.Read().reason == "transition")
mapID, instance = 291, 36
driver:OnEvent("PLAYER_ENTERING_WORLD")
activeTimer()
assert(last.mapID == 291 and last.instance == 36 and not position.Project(last, binding))
reads = coordinateReads
assert(not position.Read(292).mapID and coordinateReads == reads, "one-shot reads never sample a different requested floor")
mapID = secret
assert(position.Read().reason == "floor")
minimapID = 291
local viaMinimap = position.Read(291)
assert(viaMinimap.status == "live" and viaMinimap.mapSource == "minimap" and viaMinimap.mapID == 291,
    "an exact plain minimap floor can select the documented native coordinate API")
assert(position.Read(292).reason == "floor", "minimap evidence cannot replace a different requested floor")
mapID, minimapID = 291, 213
assert(position.Read(213).reason == "floor", "a second floor signal never overrides a valid best map")
mapID = nil
assert(position.Read().reason == "floor", "a floor from another known dungeon is rejected during a context change")
minimapID = nil
mapID = 291
x = secret
assert(position.Read().reason == "coordinates")
x = 0 / 0
assert(position.Read().reason == "coordinates")
x, y = 0, 0
assert(position.Read().reason == "coordinates")
x, y = .25, .65
kind = "none"
assert(position.Read().reason == "outside")
position.Unsubscribe(one)
assert(activeTimer, "one view closing never stops a second viewer")
clock = clock + 1
activeTimer()
assert(not activeTimer and position.Snapshot().reason == "outside", "no timer runs in the open world")
kind = "party"
driver:OnEvent("ZONE_CHANGED_NEW_AREA")
assert(activeTimer, "an instance context event restarts the suspended sampler")
activeTimer()
assert(position.Snapshot().status == "live")
position.Unsubscribe(two)
assert(not activeTimer and not next(driver.events) and position.Snapshot().reason == "inactive")

-- An independently checked 90-degree transform from a native floor to an original custom crop.
local function Mark(name, px, py)
    return { name = name, x = px, y = py, u = py, v = 1 - px }
end
local calibration = { instance = 389, mapID = 213, floor = 1001, artworkKey = "demo/crop-a",
    confidence = "verified", source = "ui-map", provenance = "Synthetic unit test", build = "1.60.1.71346",
    sourceAspect = 1, artworkAspect = 1,
    bounds = { .1, .1, .90, .90 }, fit = { Mark("North", .2, .2), Mark("East", .8, .2), Mark("South", .2, .8) },
    verify = { Mark("West", .7, .7), Mark("Center", .5, .5) } }
local handle = assert(position.Calibrate(calibration))
local custom = { instance = 389, floor = 1001, artworkKey = calibration.artworkKey, calibration = handle }
local sample = { status = "live", timestamp = clock, instance = 389, mapID = 213,
    x = .25, y = .65, facing = 0, source = "ui-map", confidence = "direct" }
local crop = assert(position.BindMap(389, { 213, "Native crop", {}, 100, 100, nil, nil, { 10, 25, 60, 75 } }, true))
u, v = position.Project(sample, crop)
assert(math.abs(u - .3) < 1e-9 and math.abs(v - .8) < 1e-9)
sample.x = .61
assert(not position.Project(sample, crop), "never paint a coordinate outside the visible crop")
sample.x = .25
local art = { 1001, "Custom art", {}, 500, 500, pieces = {}, artworkKey = calibration.artworkKey,
    positionCalibration = calibration }
assert(position.Project(sample, assert(position.BindMap(389, art, false))))
art[4] = 600
assert(not position.BindMap(389, art, false), "the renderer's artwork dimensions must match the reviewed calibration")
assert(not position.BindMap(389, { 1001, "Overhead only", {}, 500, 500, pieces = {} }, false))
u, v, heading, point = position.Project(sample, custom)
assert(math.abs(u - .65) < 1e-9 and math.abs(v - .75) < 1e-9)
assert(math.abs(heading - math.pi / 2) < 1e-9 and point.floor == 1001 and point.confidence == "calibrated")
custom.artworkKey = "wrong crop"
assert(not position.Project(sample, custom), "calibration is paired with the exact artwork")
custom.artworkKey, sample.x = calibration.artworkKey, .96
assert(not position.Project(sample, custom), "clipped coordinates never extrapolate outside verified bounds")
calibration.verify[2].v = .77
assert(not position.Calibrate(calibration), "independent landmarks must agree")
calibration.verify[2] = calibration.fit[1]
assert(not position.Calibrate(calibration), "duplicate landmarks cannot independently verify the fit")
calibration.verify[2], calibration.build = Mark("Center", .5, .5), "1.60.1.99999"
assert(not position.Calibrate(calibration), "a map calibration from a different client build is unavailable")

local target = { key = "turn-1", instance = 389, floor = 213, kind = "turn", x = .5, y = .5, verified = true, radius = .02 }
local state, done
local function Observe(px, elapsed)
    clock = clock + (elapsed or .25)
    sample.timestamp, sample.x, sample.y = clock, px, .5
    _, _, _, point = position.Project(sample, binding)
    state, done = position.AdvanceCandidate(state, point, target)
    return done
end
assert(not Observe(.5) and not Observe(.5) and not Observe(.5), "starting inside never advances")
assert(not Observe(.55) and not Observe(.515) and not Observe(.515, 0), "duplicates do not count")
assert(not Observe(.53) and not Observe(.51) and not Observe(.51) and Observe(.51), "three new samples after leaving the boundary")
assert(not Observe(.51), "a single target cannot repeat while the player remains inside")
assert(not Observe(.55) and not Observe(.51) and not Observe(.51, .8) and not Observe(.51), "a stale gap clears arrival state")
target.kind = "boss"
assert(not Observe(.55) and not Observe(.5) and not Observe(.5) and not Observe(.5), "bosses depend on encounter completion")
target.kind, target.verified = "turn", false
assert(not Observe(.55) and not Observe(.5) and not Observe(.5) and not Observe(.5), "unreviewed turns stay manual")

local transition = { verified = true, instance = 389, floor = 213, toFloor = 214, x = .5, y = .5 }
local function Transfer(prior, floorID, px, elapsed)
    clock = clock + elapsed
    local pos = { status = "live", confidence = "direct", timestamp = clock, instance = 389, floor = floorID, x = px, y = .5 }
    return position.AdvanceTransition(prior, pos, transition, clock)
end
assert(not Transfer(nil, 214, .5, .25), "a destination without its approach cannot advance")
assert(not Transfer(nil, 213, .6, .25), "being elsewhere on the source floor cannot arm a transfer")
state = assert(Transfer(nil, 213, .51, .25))
assert(not Transfer(state, 215, .5, .25), "a different floor is not the destination")
state = assert(Transfer(state, 214, .5, .25))
state, done = Transfer(state, 214, .5, 0)
assert(state and not done, "the same destination sample cannot confirm a transfer")
state, done = Transfer(state, 214, .5, .25)
assert(done and not state)
state = assert(Transfer(nil, 213, .51, .25))
assert(not Transfer(state, 214, .5, 13), "crossing after a long delay needs a fresh approach")

-- The synthetic atlas frame maps increasing north and west to up and left in the artwork.
local domain = ("0"):rep(243) .. "8" .. ("0"):rep(140) -- Column 12, row 20.
local worldArt = { art = "fixture", width = 500, height = 500 }
local worldFloor = { 1001, "Illustrated", {}, 500, 500, atlasOnly = true }
TwichUI.Adventure.Cartography = { Art = function(dungeon, floor)
    if dungeon == 389 and floor == worldFloor then return worldArt end
end }
local worldRecord = { artworkKey = "fixture", worldMap = 389, x = { 0, -.01, 1 }, y = { -.01, 0, 1 },
    z = { 15, 25 }, bounds = { .10, .10, .90, .90 }, domain = domain, residual = .001 }
TwichUI.Adventure.Reference = { cartographyBuild = "1.60.1.71346", cartographyWorld = { [389] = { [1001] = worldRecord } } }
local worldReads, worldMap, worldHeight = 0, 389, 20
local worldWest = 75
UnitPosition = function(unit)
    assert(unit == "player")
    worldReads = worldReads + 1
    return 35, worldWest, worldHeight, worldMap
end
mapID, instance, facing = nil, 389, math.pi / 2
local worldBinding = assert(position.BindMap(389, worldFloor, false))
sample = position.Read()
u, v, heading = position.Project(sample, worldBinding)
assert(sample.source == "world" and math.abs(u - .25) < 1e-9 and math.abs(v - .65) < 1e-9
    and math.abs(heading - math.pi / 2) < 1e-9 and worldReads == 1)
local bindings = position.FloorBindings(389, { worldFloor, { 213 } })
state, done = position.FollowFloor(sample, bindings)
assert(state and not done)
state, done = position.FollowFloor(sample, bindings, state)
assert(state and not done, "two floor polls of the same sample cannot switch charts")
clock = clock + .25
state, done = position.FollowFloor(position.Read(), bindings, state)
assert(state and done == 1001)
local duplicate = { instance = 389, floor = 1002, world = worldRecord, aspect = 1 }
assert(not position.MatchFloor(position.Read(), { worldBinding, duplicate }), "overlapping floors remain unresolved")
worldWest = 60
assert(not position.Project(position.Read(), worldBinding), "the occupied domain excludes chart voids")
worldWest, worldHeight = 75, 30
assert(not position.Project(position.Read(), worldBinding), "a higher floor cannot project downstairs")
worldHeight, worldMap = 20, 36
assert(not position.Read().world, "reject another client map")
worldMap, worldWest = 389, secret
assert(not position.Read().world, "reject secret native coordinates")
local before = worldReads
restricted = true
assert(not position.Read().world and worldReads == before + 1, "secret world coordinates remain unusable under a Map flag")
worldWest = 75
assert(position.Project(position.Read(), worldBinding), "plain registered world coordinates survive the Map flag")
before = worldReads
encounter = true
assert(position.Read().restriction == "encounter" and worldReads == before, "an encounter still stops position requests")

encounter, instance, mapID = false, 229, nil
local A = TwichUI.Adventure
A.Content = { Instance = function(id) return id end }
A.RouteData = { MapData = function(id)
    return { floors = id == 229 and { { 252 }, { 253 }, { 1002295, atlasOnly = true } } or { { 254 } } }
end }
local requested, extraPoint = {}, false
C_Map.GetPlayerMapPosition = function(id)
    requested[#requested + 1] = id
    if id == 252 or extraPoint and id == 254 then return { x = .25, y = .5 } end
end
sample = position.Read()
assert(sample.mapID == 252 and sample.chartRead == "unique chart" and sample.source == "ui-map")
assert(table.concat(requested, ",") == "252,253,254", "only native charts of the shared Spire instance are queried")
extraPoint = true
sample = position.Read()
assert(sample.status == "unavailable" and sample.chartRead == "ambiguous charts" and not sample.x)
requested, combat = {}, true
assert(position.Read().reason == "restricted" and #requested == 0, "chart fallback respects combat restrictions")
print("adventure dungeon position: OK")
