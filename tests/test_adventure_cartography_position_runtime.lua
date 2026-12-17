local build = "71427"
GetBuildInfo = function() return "1.60.1", build end
GetTime = function() return 10 end
TwichUI = { PATH = "Interface\\AddOns\\!!!TwichUI\\", Adventure = { Reference = {} } }

dofile(ROOT .. "adventure/Ids.lua")
dofile(ROOT .. "adventure/data/Cartography.lua")
dofile(ROOT .. "adventure/data/CartographyWorld.lua")
dofile(ROOT .. "adventure/Cartography.lua")
dofile(ROOT .. "adventure/DungeonPosition.lua")

local adventure = TwichUI.Adventure
local position, atlas = adventure.DungeonPosition, adventure.Cartography

local function ProbeCell(record)
    local bounds = record.bounds
    for row = 0, 31 do
        for col = 0, 47 do
            local offset = row * 12 + math.floor(col / 4) + 1
            local mask = tonumber(record.domain:sub(offset, offset), 16)
            local x, y = (col + .5) / 48, (row + .5) / 32
            if math.floor(mask / 2^(3 - col % 4)) % 2 == 1
                and x >= bounds[1] and x <= bounds[3] and y >= bounds[2] and y <= bounds[4] then
                return x, y
            end
        end
    end
end

local seen = 0
for instance, floors in pairs(adventure.Reference.cartographyWorld) do
    for id, record in pairs(floors) do
        local floor = assert(atlas.AdoptFloor(instance, id))
        local binding = assert(position.BindMap(instance, floor, true))
        local expectedX, expectedY = ProbeCell(record)
        assert(expectedX and expectedY, "each registered chart has a supported sampled cell")
        local x, y = record.x, record.y
        local determinant = x[1] * y[2] - x[2] * y[1]
        local u, v = expectedX - x[3], expectedY - y[3]
        local sample = { status = "live", timestamp = 10, source = "world", confidence = "direct", instance = instance,
            facing = 0, world = { map = record.worldMap, x = (u * y[2] - x[2] * v) / determinant,
                y = (x[1] * v - u * y[1]) / determinant, z = (record.z[1] + record.z[2]) / 2 } }
        local px, py, facing, point = position.Project(sample, binding)
        assert(px and math.abs(px - expectedX) < 1e-8 and math.abs(py - expectedY) < 1e-8,
            "supported world positions retain the logical chart coordinates")
        assert(facing and point.floor == id and point.instance == instance)
        sample.world.z = record.z[2] + 1
        assert(not position.Project(sample, binding), "footprints alone cannot authorize an elevation")
        sample.world.z, sample.world.map = (record.z[1] + record.z[2]) / 2, record.worldMap + 1
        assert(not position.Project(sample, binding), "an adjacent world map cannot produce a position")
        seen = seen + 1
    end
end
assert(seen == 34)
build = "71346"
assert(not position.BindMap(43, { 43, "Wailing Caverns", {}, 1841, 1177, atlasOnly = true }, true))
print("adventure cartography world projection: OK (" .. seen .. " charts)")
