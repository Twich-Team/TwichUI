-- Shared read-only dungeon position. A missing client position is an unavailable position.
local R = TwichUI
local A = R.Adventure
local Plain = A.Ids.Plain
local Position = {}
A.DungeonPosition = Position

local INTERVAL = 0.25
local FRESH_FOR = 0.75
local consumers = {}
local frame, ticker, latest
local nextRead = 0
local transitioning = false
local dispatching = false
local fitted = setmetatable({}, { __mode = "k" })

local function Number(value)
    value = Plain(value)
    if type(value) == "number" and tostring(value):find("^[%d%.eE%+%-]+$") then return value end
end

local function ID(value)
    value = Number(value)
    if value and value > 0 and value % 1 == 0 then return value end
end

local function Unit(value)
    value = Number(value)
    if value and value >= 0 and value <= 1 then return value end
end

local function Call(fn, ...)
    if not fn then return end
    local ok, value = pcall(fn, ...)
    if ok then return Plain(value) end
end

local function Now()
    return GetTime and GetTime() or 0
end

local function CurrentBuild()
    if not GetBuildInfo then return end
    local ok, version, build = pcall(GetBuildInfo)
    version, build = Plain(version), Plain(build)
    if ok and type(version) == "string" and (type(build) == "string" or Number(build)) then
        return version .. "." .. build
    end
end

local function Restriction()
    if InCombatLockdown and Call(InCombatLockdown) ~= false then return "combat" end
    local encounter = C_InstanceEncounter and C_InstanceEncounter.IsEncounterInProgress
    if encounter and Call(encounter) ~= false then return "encounter" end
    local restriction = C_RestrictedActions and C_RestrictedActions.IsAddOnRestrictionActive
    local kinds = Enum and Enum.AddOnRestrictionType
    if not restriction or not kinds then return end
    if kinds.Encounter and Call(restriction, kinds.Encounter) ~= false then return "encounter" end
    if kinds.Combat and Call(restriction, kinds.Combat) ~= false then return "combat" end
    if kinds.Map then
        local active = Call(restriction, kinds.Map)
        if active ~= false then return "map", active == true and "active" or "unreadable" end
    end
end

local function InDungeon()
    if not GetInstanceInfo then return end
    local ok, name, kind, _, _, _, _, _, instance = pcall(GetInstanceInfo)
    kind = Plain(kind)
    if ok and (kind == "party" or kind == "raid") then return ID(instance), Plain(name) end
end

local function AreaText(area, broader)
    if type(area) ~= "string" or #area > 150 then return end
    area = area:match("^%s*(.-)%s*$")
    if area ~= "" and (type(broader) ~= "string" or area:lower() ~= broader:lower()) then
        return area
    end
end

local function CurrentArea(instanceName)
    local area = AreaText(Call(GetSubZoneText), instanceName)
    if area then return area, "sub-zone" end
    area = AreaText(Call(GetMinimapZoneText), instanceName)
    -- The minimap may fall back to the surrounding zone. Do not present that as a room.
    area = AreaText(area, Call(GetZoneText))
    if area then return area, "minimap-text" end
end

local function IsDungeonMap(instance, mapID)
    local content, routes = A.Content, A.RouteData
    local inst = routes and routes.MapData and content and content.ForInstance(instance)
    local mapped = inst and routes.MapData(inst)
    for _, floor in ipairs(mapped and mapped.floors or {}) do
        if floor[1] == mapID and not floor.pieces and not floor.unavailable and not floor.atlasOnly then return true end
    end
    local maps = R.MapExploreData and R.MapExploreData.dungeons
    local dungeon = maps and maps[instance]
    if dungeon and dungeon.floors then
        for _, floor in ipairs(dungeon.floors) do
            if floor[1] == mapID then return true end
        end
        return false
    end
    return false
end

local function Coordinates(vector)
    if not vector then return end
    if type(vector.GetXY) == "function" then return vector:GetXY() end
    return vector.x, vector.y
end

local function WorldCharts(instance)
    local ref = A.Reference
    if ref and ref.cartographyWorld then
        return ref.cartographyWorld[instance]
    end
end

local function ReadWorld(sample)
    if not UnitPosition then return "API unavailable" end
    local charts = WorldCharts(sample.instance)
    if not charts then return "no matching registration" end
    local ok, x, y, z, map = pcall(UnitPosition, "player")
    if not ok then return "call failed" end
    x, y, z, map = Number(x), Number(y), Number(z), ID(map)
    if not (x and y and z and map and (x ~= 0 or y ~= 0)) then return "no readable point" end
    for _, chart in pairs(charts) do
        if chart.worldMap == map then
            sample.world = { x = x, y = y, z = z, map = map }
            return "readable point"
        end
    end
    return "different map"
end

local function ReadMapPosition(map, mapID)
    if not (map and map.GetPlayerMapPosition and mapID) then return end
    local vector = Call(map.GetPlayerMapPosition, mapID, "player")
    local ok, x, y = pcall(Coordinates, vector)
    x, y = Unit(x), Unit(y)
    if ok and x and y and (x ~= 0 or y ~= 0) then return x, y end
end

-- Both Spire wings share instance 229. Query only their registered native charts.
-- A parent map can be absent even when the API accepts a specific floor ID.
local function ReadSpireCharts(map)
    local content, routes = A.Content, A.RouteData
    if not (content and routes and routes.MapData) then return "no registered charts" end
    local ids, seen = {}, {}
    for _, journalID in ipairs({ 229, 1229 }) do
        local inst = content.Instance(journalID)
        local data = inst and routes.MapData(inst)
        for _, floor in ipairs(data and data.floors or {}) do
            local id = ID(floor[1])
            if id and not seen[id] and not floor.pieces and not floor.unavailable and not floor.atlasOnly then
                ids[#ids + 1], seen[id] = id, true
            end
        end
    end
    if #ids == 0 or #ids > 8 then return "no bounded chart set" end
    local chosen, x, y
    for _, id in ipairs(ids) do
        local u, v = ReadMapPosition(map, id)
        if u then
            if chosen then return "ambiguous charts" end
            chosen, x, y = id, u, v
        end
    end
    if chosen then return "unique chart", chosen, x, y end
    return "no readable chart point"
end

-- A one-shot read also serves callers that need coordinates only after a user action.
function Position.Read(expectedMap, readHeading)
    local sample = { timestamp = Now(), status = "unavailable", reason = "outside" }
    if transitioning then sample.reason = "transition"; return sample end
    local instance, instanceName = InDungeon()
    if not instance then return sample end
    sample.instance = instance
    -- This is the same plain name the native minimap displays. It supplies neither a floor nor coordinates.
    sample.area, sample.areaSource = CurrentArea(instanceName)
    sample.restriction, sample.restrictionState = Restriction()
    local mapRestricted = sample.restriction == "map" and sample.restrictionState == "active"
    if sample.restriction and not mapRestricted then
        sample.reason = "restricted"
        return sample
    end
    -- The Map flag does not describe the return of each public read-only API.
    -- Accept only ordinary position values in the normal addon context.
    local map = C_Map
    local mapID = ID(Call(map and map.GetBestMapForUnit, "player"))
    if mapID and IsDungeonMap(instance, mapID) then sample.mapSource = "best-map"
    else mapID = nil end
    if expectedMap and mapID and mapID ~= expectedMap then sample.reason = "floor"; return sample end
    local x, y = ReadMapPosition(map, mapID)
    if not x and (not expectedMap or not mapID) then
        local minimap = ID(Call(C_Minimap and C_Minimap.GetUiMapID))
        if minimap and (not expectedMap or minimap == expectedMap) and IsDungeonMap(instance, minimap) then
            sample.nativeFloor = minimap
            if minimap ~= mapID then
                local mx, my = ReadMapPosition(map, minimap)
                if mx or not mapID then mapID, sample.mapSource, x, y = minimap, "minimap", mx, my end
            end
        end
    end
    if expectedMap and mapID ~= expectedMap then sample.reason = "floor"; return sample end
    if mapRestricted and instance == 229 and not expectedMap and not mapID and map and map.GetPlayerMapPosition then
        sample.chartRead, mapID, x, y = ReadSpireCharts(map)
        if mapID then sample.mapSource = "exact-chart" end
    end
    sample.mapID, sample.floor = mapID, mapID
    sample.reason = not (map and map.GetPlayerMapPosition) and "api" or not mapID and "floor" or "coordinates"
    sample.mapRead = x and "readable point" or mapID and "no readable point" or "no matching UI map"
    if x then sample.x, sample.y, sample.source = x, y, "ui-map" end
    if not expectedMap then sample.worldRead = ReadWorld(sample) end
    if not sample.source and sample.world then sample.source = "world" end
    local facing
    if sample.source or readHeading then
        facing = Number(Call(GetPlayerFacing))
        sample.headingRead = facing and "readable" or "unavailable"
    end
    if not sample.source then return sample end
    sample.status, sample.reason, sample.confidence = "live", nil, "direct"
    if facing then sample.facing = facing % (2 * math.pi) end
    return sample
end

function Position.AreaLabel(sample, instance)
    if sample and sample.instance == instance and sample.area then return "Current area · " .. sample.area end
end

local function Copy(sample)
    local copy = {}
    for k, v in pairs(sample) do copy[k] = v end
    if sample.world then
        local p = sample.world
        copy.world = { x = p.x, y = p.y, z = p.z, map = p.map }
    end
    return copy
end

local function IsFresh(sample, now)
    if type(sample) ~= "table" or sample.status ~= "live" or not Number(sample.timestamp) then return false end
    local age = now - sample.timestamp
    return age >= 0 and age <= FRESH_FOR
end

function Position.Snapshot()
    if not latest then return { status = "unavailable", reason = "inactive", timestamp = Now() } end
    local sample = Copy(latest)
    if sample.status == "live" and not IsFresh(sample, Now()) then
        sample.status, sample.reason, sample.confidence = "stale", "expired", nil
        sample.x, sample.y, sample.facing, sample.world = nil, nil, nil, nil
    end
    return sample
end

local function Publish(sample)
    local previous = latest
    latest = sample
    if previous and sample.status ~= "live" and sample.reason == previous.reason
        and sample.instance == previous.instance and sample.mapID == previous.mapID and sample.area == previous.area
        and sample.restriction == previous.restriction and sample.restrictionState == previous.restrictionState
        and sample.nativeFloor == previous.nativeFloor and sample.areaSource == previous.areaSource then return end
    dispatching = true
    for _, callback in pairs(consumers) do callback(Copy(sample)) end
    dispatching = false
end

local function StopTimer()
    if ticker then ticker:Cancel(); ticker = nil end
end

local function Update()
    if transitioning or not next(consumers) or Now() < nextRead then return end
    local sample = Position.Read()
    if sample.reason ~= "outside" and sample.reason ~= "restricted"
        and (sample.restriction ~= "map" or sample.status == "live") then
        nextRead = sample.timestamp + (sample.status == "live" and INTERVAL or 1)
    else
        nextRead = math.huge
        StopTimer()
    end
    Publish(sample)
end

local function StartTimer()
    if not ticker and not transitioning and next(consumers) and C_Timer and C_Timer.NewTicker then
        ticker = C_Timer.NewTicker(INTERVAL, Update)
    end
end

local events = { "PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS",
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "ENCOUNTER_START", "ENCOUNTER_END",
    "ADDON_RESTRICTION_STATE_CHANGED" }

local function OnEvent(_, event)
    if event == "PLAYER_LEAVING_WORLD" then transitioning = true; StopTimer() end
    if event == "PLAYER_ENTERING_WORLD" then transitioning = false end
    local reason = "transition"
    if event == "PLAYER_REGEN_DISABLED" or event == "ENCOUNTER_START" or event == "ADDON_RESTRICTION_STATE_CHANGED" then
        reason = "restricted"
    end
    -- The restriction API reports false during its change event. Defer the next read until outside dispatch.
    nextRead = 0
    Publish({ status = "unavailable", reason = reason, timestamp = Now() })
    StartTimer()
end

function Position.Subscribe(owner, callback)
    if owner == nil or type(callback) ~= "function" then return end
    local first = next(consumers) == nil
    consumers[owner] = callback
    if first then
        if CreateFrame then
            if not frame then
                frame = CreateFrame("Frame")
                frame:SetScript("OnEvent", OnEvent)
            end
            for _, event in ipairs(events) do frame:RegisterEvent(event) end
        end
        nextRead = 0
        if not dispatching then Update() end
        if nextRead < math.huge then StartTimer() end
    elseif not dispatching then
        callback(Position.Snapshot())
    end
end

function Position.Unsubscribe(owner)
    if owner == nil then return end
    consumers[owner] = nil
    if next(consumers) then return end
    if frame then frame:UnregisterAllEvents() end
    StopTimer()
    latest, transitioning = nil, false
end

local function Landmark(raw)
    if type(raw) ~= "table" or type(raw.name) ~= "string" or raw.name == "" then return end
    local x, y, u, v = Unit(raw.x), Unit(raw.y), Unit(raw.u), Unit(raw.v)
    if x and y and u and v then return { x = x, y = y, u = u, v = v, name = raw.name } end
end

local function Determinant(p, q, s)
    return (q.x - p.x) * (s.y - p.y) - (s.x - p.x) * (q.y - p.y)
end

local function Coefficients(p, q, s, axis, determinant)
    local a = ((q[axis] - p[axis]) * (s.y - p.y) - (s[axis] - p[axis]) * (q.y - p.y)) / determinant
    local b = ((q.x - p.x) * (s[axis] - p[axis]) - (s.x - p.x) * (q[axis] - p[axis])) / determinant
    return { a, b, p[axis] - a * p.x - b * p.y }
end

local function ProjectXY(calibration, x, y)
    local u, v = calibration.u, calibration.v
    return u[1] * x + u[2] * y + u[3], v[1] * x + v[2] * y + v[3]
end

-- Three landmark pairs fit an affine transform. Two independent landmarks must verify it before use.
-- Bounds are the verified region of the native UI map, and artworkKey ties review to one crop.
function Position.Calibrate(raw)
    if type(raw) ~= "table" or raw.source ~= "ui-map" or raw.confidence ~= "verified"
        or not ID(raw.instance) or not ID(raw.mapID) or not ID(raw.floor) or type(raw.artworkKey) ~= "string"
        or raw.artworkKey == "" or type(raw.provenance) ~= "string" or raw.provenance == ""
        or type(raw.build) ~= "string" or raw.build ~= CurrentBuild() or type(raw.bounds) ~= "table"
        or type(raw.fit) ~= "table" or #raw.fit ~= 3 or type(raw.verify) ~= "table"
        or #raw.verify < 2 or #raw.verify > 8 then return end
    local left, top, right, bottom = Unit(raw.bounds[1]), Unit(raw.bounds[2]), Unit(raw.bounds[3]), Unit(raw.bounds[4])
    if not left or not top or not right or not bottom or right <= left or bottom <= top then return end
    local sourceAspect, artworkAspect = Number(raw.sourceAspect), Number(raw.artworkAspect)
    if not sourceAspect or sourceAspect <= 0 or not artworkAspect or artworkAspect <= 0 then return end
    local p, q, s = Landmark(raw.fit[1]), Landmark(raw.fit[2]), Landmark(raw.fit[3])
    if not p or not q or not s then return end
    local determinant = Determinant(p, q, s)
    if math.abs(determinant) < 0.002 then return end
    local u, v = Coefficients(p, q, s, "u", determinant), Coefficients(p, q, s, "v", determinant)
    local orientation = u[1] * v[2] - u[2] * v[1]
    if orientation <= 0.002 then return end
    local calibration = { instance = raw.instance, mapID = raw.mapID, floor = raw.floor, artworkKey = raw.artworkKey,
        u = u, v = v, left = left, top = top, right = right, bottom = bottom, residual = 0,
        sourceAspect = sourceAspect, artworkAspect = artworkAspect }
    local checked, names = { p, q, s }, {}
    for i, value in ipairs(raw.verify) do
        checked[i + 3] = Landmark(value)
        if not checked[i + 3] then return end
    end
    for i, point in ipairs(checked) do
        if names[point.name] or point.x < left or point.x > right or point.y < top or point.y > bottom then return end
        names[point.name] = true
        for j = 1, i - 1 do
            local prior = checked[j]
            if (point.x - prior.x)^2 + (point.y - prior.y)^2 < 0.0001 then return end
        end
        local a, b = ProjectXY(calibration, point.x, point.y)
        local residual = math.sqrt((a - point.u)^2 + (b - point.v)^2)
        if residual > 0.01 then return end
        calibration.residual = math.max(calibration.residual, residual)
    end
    local handle = {}
    fitted[handle] = calibration
    return handle
end

-- Native crops keep the client's coordinate system. A separately composed map must
-- supply its own build-pinned calibration and the artwork key of the rendered piece set.
function Position.BindMap(instance, floor, native)
    if not ID(instance) or type(floor) ~= "table" or floor.unavailable or not ID(floor[1]) then return end
    local width, height = Number(floor[4] or 1002), Number(floor[5] or 668)
    if not width or not height or width <= 0 or height <= 0 then return end
    local art = A.Cartography and A.Cartography.Art(instance, floor)
    local charts = art and WorldCharts(instance)
    local world = charts and charts[floor[1]]
    if world and world.artworkKey == art.art then
        return { instance = instance, floor = floor[1], world = world, aspect = width / height }
    end
    if native and not floor.pieces and not floor.atlasOnly then
        local binding = { instance = instance, floor = floor[1], mapID = floor[1] }
        local crop = floor[8]
        if not crop then return binding end
        if type(crop) ~= "table" then return end
        local x1, y1, x2, y2 = Number(crop[1]), Number(crop[2]), Number(crop[3]), Number(crop[4])
        if not x1 or not y1 or not x2 or not y2 or x1 < 0 or y1 < 0 or x2 > width or y2 > height
            or x1 >= x2 or y1 >= y2 then return end
        binding.crop = { x1 / width, y1 / height, x2 / width, y2 / height }
        return binding
    end
    local data = floor.positionCalibration
    if type(data) ~= "table" or data.instance ~= instance or data.floor ~= floor[1]
        or data.artworkKey ~= floor.artworkKey or type(data.artworkAspect) ~= "number"
        or math.abs(data.artworkAspect - width / height) > .001 then return end
    local calibration = Position.Calibrate(data)
    if calibration then
        return { instance = instance, mapID = data.mapID, floor = floor[1], artworkKey = floor.artworkKey,
            calibration = calibration }
    end
end

function Position.FloorBindings(instance, floors)
    local bindings = {}
    for _, floor in ipairs(floors or {}) do
        local binding = Position.BindMap(instance, floor, true)
        if binding then bindings[#bindings + 1] = binding end
    end
    return bindings
end

local function ProjectWorld(sample, binding)
    local world, transform = sample.world, binding.world
    if not world or world.map ~= transform.worldMap or world.z < transform.z[1] or world.z > transform.z[2] then return end
    local u, v = transform.x, transform.y
    local x = u[1] * world.x + u[2] * world.y + u[3]
    local y = v[1] * world.x + v[2] * world.y + v[3]
    if not Unit(x) or not Unit(y) then return end
    local bounds = transform.bounds
    if bounds and (x < bounds[1] or y < bounds[2] or x > bounds[3] or y > bounds[4]) then return end
    local domain = transform.domain
    if type(domain) ~= "string" or #domain ~= 384 then return end
    local col, row = math.min(47, math.floor(x * 48)), math.min(31, math.floor(y * 32))
    local offset = row * 12 + math.floor(col / 4) + 1
    local cell = tonumber(domain:sub(offset, offset), 16)
    if not cell or math.floor(cell / 2^(3 - col % 4)) % 2 == 0 then return end
    local facing = Number(sample.facing)
    if facing then
        local north, west = math.cos(facing), math.sin(facing)
        facing = math.atan2(-(u[1] * north + u[2] * west) * binding.aspect, -(v[1] * north + v[2] * west))
    end
    return x, y, facing, { x = x, y = y, facing = facing, floor = binding.floor, instance = sample.instance,
        confidence = "calibrated", calibrationResidual = transform.residual, timestamp = sample.timestamp,
        status = "live", world = world }
end

-- A native binding uses the exact native map the view renders. A custom binding uses a reviewed crop calibration.
-- Return values are normalized x and y, facing in radians counterclockwise from north, and sample metadata.
function Position.Project(sample, binding, now)
    if not IsFresh(sample, now or Now()) or type(binding) ~= "table" or sample.instance ~= binding.instance
        or sample.confidence ~= "direct" then return end
    if binding.world then return ProjectWorld(sample, binding) end
    if sample.source ~= "ui-map" then return end
    local x, y = Unit(sample.x), Unit(sample.y)
    if not x or not y or not ID(sample.mapID) then return end
    local facing = Number(sample.facing)
    local point = { timestamp = sample.timestamp, confidence = "direct", instance = sample.instance,
        floor = sample.mapID, x = x, y = y, status = "live", facing = facing }
    if binding.calibration == nil then
        if binding.mapID ~= sample.mapID then return end
        local crop = binding.crop
        if crop then
            if x < crop[1] or y < crop[2] or x > crop[3] or y > crop[4] then return end
            x, y = (x - crop[1]) / (crop[3] - crop[1]), (y - crop[2]) / (crop[4] - crop[2])
            point.x, point.y = x, y
        end
        return x, y, facing, point
    end
    local calibration = fitted[binding.calibration]
    if not calibration or calibration.instance ~= binding.instance or calibration.mapID ~= sample.mapID
        or calibration.floor ~= binding.floor or calibration.artworkKey ~= binding.artworkKey
        or x < calibration.left or x > calibration.right or y < calibration.top or y > calibration.bottom then return end
    x, y = ProjectXY(calibration, x, y)
    if not Unit(x) or not Unit(y) then return end
    if facing then
        local dx, dy = -math.sin(facing) / calibration.sourceAspect, -math.cos(facing)
        local u, v = calibration.u, calibration.v
        facing = math.atan2(-(u[1] * dx + u[2] * dy) * calibration.artworkAspect, -(v[1] * dx + v[2] * dy))
    end
    point.x, point.y, point.floor, point.facing = x, y, calibration.floor, facing
    point.confidence, point.calibrationResidual = "calibrated", calibration.residual
    return x, y, facing, point
end

function Position.MatchFloor(sample, bindings, now)
    local floor, point
    now = now or Now()
    for _, binding in ipairs(bindings) do
        local _, _, _, candidate = Position.Project(sample, binding, now)
        if candidate then
            if floor and floor ~= binding.floor then return end
            floor, point = binding.floor, candidate
        end
    end
    return floor, point
end

function Position.ReportedFloor(sample, bindings)
    if not sample or sample.restriction ~= "map" or not sample.nativeFloor then return end
    for _, binding in ipairs(bindings) do
        if binding.instance == sample.instance and binding.mapID == sample.nativeFloor
            and binding.floor == sample.nativeFloor and not binding.calibration then return binding.floor end
    end
end

-- The game gives addons no position inside dungeons, so the map says nothing about a missing one. Only a readable
-- position on a different floor is worth a line.
function Position.MapStatus(_, liveFloor)
    if liveFloor then return "You are on another floor" end
end

function Position.FollowFloor(sample, bindings, prior, now)
    local floor, point = Position.MatchFloor(sample, bindings, now)
    if not floor then return nil, Position.ReportedFloor(sample, bindings) end
    local time = point.timestamp
    if not prior or prior.floor ~= floor or prior.instance ~= sample.instance or time - prior.timestamp > FRESH_FOR then
        return { floor = floor, instance = sample.instance, timestamp = time }
    end
    if time - prior.timestamp < INTERVAL * .8 then return prior end
    prior.timestamp = time
    return prior, floor
end

-- Display advancement needs an authored travel target, an outside observation, then consecutive inside readings.
-- Encounter, quest, pull, jump and floor transition completion require their own evidence.
function Position.AdvanceCandidate(state, point, target, now)
    if type(target) ~= "table" or target.verified ~= true or not target.key
        or (target.kind ~= "turn" and target.kind ~= "start")
        or not IsFresh(point, now or Now()) or point.instance ~= target.instance or point.floor ~= target.floor
        or not Unit(point.x) or not Unit(point.y) then return nil, false end
    local distance, radius, errorMargin
    if target.worldArrival then
        local here, stop = point.world, target.worldArrival
        if not here or here.map ~= target.instance or math.abs(here.z - stop.z) > stop.height then return nil, false end
        distance, radius, errorMargin = math.sqrt((here.x - stop.x)^2 + (here.y - stop.y)^2), stop.radius, 0
    else
        radius = Number(target.radius)
        if not radius or radius < .005 or radius > .035 or not Unit(target.x) or not Unit(target.y) then return nil, false end
        errorMargin = point.confidence == "direct" and 0 or point.confidence == "calibrated" and Unit(point.calibrationResidual)
        if not errorMargin or errorMargin > radius / 3 then return nil, false end
        distance = math.sqrt((point.x - target.x)^2 + (point.y - target.y)^2)
    end
    if not state or state.key ~= target.key or state.instance ~= point.instance or state.floor ~= point.floor
        or point.timestamp - state.timestamp > FRESH_FOR then
        state = { key = target.key, instance = point.instance, floor = point.floor, count = 0 }
    elseif point.timestamp - state.timestamp < INTERVAL * 0.8 then
        return state, false
    end
    state.timestamp = point.timestamp
    if distance - errorMargin > radius * 1.5 then state.armed = true end
    if state.armed and distance + errorMargin <= radius then state.count = state.count + 1
    else state.count = 0 end
    if state.count >= 3 then state.armed, state.count = false, 0; return state, true end
    return state, false
end

-- A confirmed doorway is crossed only after observing its approach, then two distinct positions on the destination floor.
function Position.AdvanceTransition(state, point, target, now)
    now = now or Now()
    if type(target) ~= "table" or not target.verified or not Unit(target.x) or not Unit(target.y)
        or not ID(target.toFloor) then return end
    if state and now - state.origin > 12 then state = nil end
    if not IsFresh(point, now) or point.instance ~= target.instance then return state end
    if point.confidence ~= "direct" and not (point.confidence == "calibrated"
        and Unit(point.calibrationResidual) and point.calibrationResidual <= .005) then return end
    if point.floor == target.floor then
        if (point.x - target.x)^2 + (point.y - target.y)^2 <= .035^2 then
            return { origin = point.timestamp }
        end
        return
    end
    if not state or point.floor ~= target.toFloor then return end
    if not state.destination or point.timestamp - state.destination > FRESH_FOR then
        state.destination = point.timestamp
    elseif point.timestamp - state.destination >= INTERVAL * .8 then
        return nil, true
    end
    return state, false
end

-- /tui areas: while on, print each new name the game gives for where you are, so we learn which dungeon rooms it
-- names. Nothing is saved; a reload ends it.
local areaLog
local function Readable(fn)
    local value = Call(fn)
    if issecretvalue and issecretvalue(value) then return "(hidden by the game)" end
    return type(value) == "string" and value ~= "" and value or "-"
end
local function NoteArea()
    local zone, sub, minimap = Readable(GetZoneText), Readable(GetSubZoneText), Readable(GetMinimapZoneText)
    local line = ("zone: %s | room: %s | minimap: %s"):format(zone, sub, minimap)
    if areaLog.seen[line] then return end
    areaLog.seen[line] = true
    local run = A.Runs and A.Runs.Current()
    local kill = run and run.lastKill and run.kills[run.lastKill.key]
    areaLog.lines[#areaLog.lines + 1] = line .. (kill and kill.name and (" (after " .. kill.name .. ")") or "")
    R.Print("area %d, %s", #areaLog.lines, areaLog.lines[#areaLog.lines])
end
function Position.ToggleAreaLog()
    if areaLog and areaLog.on then
        areaLog.on = false
        areaLog.frame:UnregisterAllEvents()
        R.Print("area names, %d in the order met:", #areaLog.lines)
        for index, line in ipairs(areaLog.lines) do R.Print("%d. %s", index, line) end
        return false
    end
    local frame = areaLog and areaLog.frame or CreateFrame("Frame")
    areaLog = { frame = frame, on = true, lines = {}, seen = {} }
    frame:SetScript("OnEvent", NoteArea)
    for _, event in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA" }) do frame:RegisterEvent(event) end
    R.Print("recording area names. Walk the dungeon, then type /tui areas again for the list.")
    NoteArea()
    return true
end
