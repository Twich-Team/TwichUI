-- Development-only route data validation and preview sampling.
local Routing = {}
TwichUI.TestLab.Routing = Routing

local MAX_POINTS = 4096
local kinds = {
    start = true, path = true, pull = true, boss = true, turn = true, jump = true,
    quest = true, optional = true, transition = true, finish = true,
}

local function Finite(value)
    return TwichUI.Adventure.Routing.Finite(value)
end

local function Unit(value)
    return Finite(value) and value >= 0 and value <= 1
end

local function SameTiles(expected, supplied)
    if type(expected) ~= "table" or type(supplied) ~= "table" or #expected == 0 or #supplied ~= #expected then
        return false
    end
    for index, id in ipairs(expected) do
        if supplied[index] ~= id then return false end
    end
    return true
end

function Routing.Validate(route, instance, map)
    if type(route) ~= "table" or type(instance) ~= "table" or instance.availability ~= "available"
        or not Finite(route.instanceID) or route.instanceID < 1 or route.instanceID % 1 ~= 0
        or route.instanceID ~= instance.instance then
        return nil, "instance unavailable"
    end
    if type(map) ~= "table" or type(map.floors) ~= "table" or type(route.floors) ~= "table" then
        return nil, "map unavailable"
    end
    if type(route.name) ~= "string" or not route.name:find("%S") or #route.name > 100 then
        return nil, "invalid route name"
    end
    if type(route.points) ~= "table" or #route.points < 2 or #route.points > MAX_POINTS then
        return nil, "invalid route length"
    end
    for index in pairs(route.points) do
        if not Finite(index) or index % 1 ~= 0 or index < 1 or index > #route.points then
            return nil, "invalid point index"
        end
    end

    local mapTiles, matched, points = {}, {}, {}
    for _, floor in ipairs(map.floors) do mapTiles[floor[1]] = floor[3] end

    for index = 1, #route.points do
        local point = route.points[index]
        if type(point) ~= "table" or not Finite(point.floor) or point.floor < 1 or point.floor % 1 ~= 0
            or not Unit(point.x) or not Unit(point.y) or not kinds[point.kind]
            or (point.note ~= nil and (type(point.note) ~= "string" or #point.note > 1000)) then
            return nil, "invalid route point", index
        end
        if not matched[point.floor] then
            if not SameTiles(mapTiles[point.floor], route.floors[point.floor]) then
                return nil, "floor artwork mismatch", index
            end
            matched[point.floor] = true
        end
        local prior = points[index - 1]
        local changedFloor = prior ~= nil and prior.floor ~= point.floor
        if changedFloor ~= (point.kind == "transition") then return nil, "invalid floor transition", index end
        if (index == 1 and point.kind ~= "start") or (index == #route.points and point.kind ~= "finish")
            or (index > 1 and point.kind == "start") or (index < #route.points and point.kind == "finish") then
            return nil, "invalid route endpoint", index
        end
        points[index] = { floor = point.floor, x = point.x, y = point.y, kind = point.kind, note = point.note }
    end
    return { name = route.name, instanceID = route.instanceID, points = points }
end

-- Position is one-based and may fall between points. A floor change happens at
-- the next whole point, so a preview never draws a path between different maps.
function Routing.Sample(preview, position)
    if not Finite(position) then return nil end
    local points = preview.points
    local at = math.max(1, math.min(position, #points))
    local step = math.floor(at)
    local here, ahead = points[step], points[step + 1]
    if ahead and here.floor == ahead.floor then
        local fraction = at - step
        return here.floor, here.x + (ahead.x - here.x) * fraction, here.y + (ahead.y - here.y) * fraction, step
    end
    return here.floor, here.x, here.y, step
end
