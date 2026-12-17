-- Run the development route case in the real Test Lab registry and assertion layer.
dofile(TESTS .. "harness.lua")
local client = MakeClient("Moofasa", { "!!!TwichUI" })
local function Load(relativePath)
    local chunk = assert(loadfile(ROOT .. "../" .. relativePath))
    setfenv(chunk, client)
    chunk()
end

for _, file in ipairs({ "Ids", "Content", "data/Dungeons1", "data/Dungeons2", "data/Raids", "data/Forever",
    "data/Availability", "data/ForeverCatalog", "data/Cartography", "Cartography", "Routing", "DungeonPosition", "TankAssist" }) do
    Load("!!!TwichUI/adventure/" .. file .. ".lua")
end

local A = client.TwichUI.Adventure
local ragefire = A.Content.Instance(389)
local function Pins(values)
    client.C_EncounterJournal = { GetEncountersOnMap = function(floor)
        assert(floor == 213, "look up the validated native floor")
        return values
    end }
end
assert(not A.Routing.Guide(ragefire, 212), "no route on a different floor")
assert(not A.Routing.Guide(A.Content.Instance(533), 213), "archive entry has no route")
local missing, count = A.Routing.Guide(ragefire, 213)
assert(count == 0 and #missing == 4 and missing[1].name == "Oggleflint" and missing[4].name == "Bazzalan")
assert(missing[2].name == "Taragaman the Hungerer" and missing[3].name == "Jergosh the Invoker")
assert(not missing[1].pin and not missing[2].pin, "no invented map coordinates in fallback")

Pins({ { encounterID = 2732, mapX = 0.6, mapY = 0.3 }, { encounterID = 2732, mapX = 0.6, mapY = 0.3 },
    { encounterID = 2733, mapX = 0.2, mapY = 0.7 }, { encounterID = 2733, mapX = 0.4, mapY = 0.7 },
    { encounterID = 2734, mapX = 0 / 0, mapY = 0.2 }, { encounterID = 2735, mapX = 0.3, mapY = -0.3 },
    { encounterID = 100001, mapX = 0.1, mapY = 0.9 } })
local guide, count = A.Routing.Guide(ragefire, 213)
assert(count == 1 and guide[1].pin[1] == 0.6 and guide[1].pin[2] == 0.3)
assert(not guide[2].pin and not guide[3].pin and not guide[4].pin, "do not show ambiguous or malformed pins")

for _, file in ipairs({ "Lab", "Adventure", "Routing", "cases/Routing" }) do
    Load("TwichUI_TestLab/" .. file .. ".lua")
end
local lab = client.TwichUI.TestLab
for _, id in ipairs({ "adventure.routing.preview", "adventure.routing.marked-playback", "adventure.routing.position-projection",
    "adventure.routing.chart-viewport" }) do
    local case = assert(lab.cases[id])
    assert(lab.Label(case) == "synthetic", "route fixtures are never client evidence")
    local test = lab.NewT(case)
    case.run(test)
    assert((test.failed or 0) == 0, table.concat(test.fails, "\n"))
    assert(test.checks > 0)
end
local function position(points, index, progress)
    return A.Routing.PreviewSample(A.Routing.PreviewLeg(points, index, 1002, 668), progress)
end
local points = { { x = .25, y = .5, floor = 291 }, { x = .75, y = .5, floor = 292 },
    { x = .5, y = .5, floor = 292, landmark = true }, { floor = 292 } }
assert(position(points, 1, .5) == .25, "playback never crosses between floor coordinate systems")
assert(position(points, 2, .5) == .75, "playback never draws a path through a native landmark")
points[3].walkFromPrevious = true
assert(position(points, 2, .5) == .625, "the explicit reviewed edge can connect two landmark points on the same map")
assert(position(points, 1, .5) == .25, "reviewing one edge never connects adjacent floors")
local saved = { name = "Lord Pythas", kind = "boss" }
local mappedStop = { name = saved.name, kind = saved.kind, floor = 43 }
assert(A.Routing.CheckpointMatches(mappedStop, saved, 43), "new overhead points preserve exact saved landmark progress")
assert(not A.Routing.CheckpointMatches(mappedStop, saved, 291), "unrelated floors still reject the saved point")
assert(position(points, 4, .5) == nil, "descriptive cues may have no coordinates")
local _, _, east = A.Routing.PreviewSample({ { .1, .4, 0 }, { .3, .4, 20 }, length = 20 }, .5, 100, 60)
local _, _, north = A.Routing.PreviewSample({ { .3, .4, 0 }, { .3, .2, 12 }, length = 12 }, .5, 100, 60)
assert(math.abs(east + math.pi / 2) < .00001 and north == 0, "arrow direction matches the screen-space travel vector")
assert(A.Routing.DirectionCount(160, .4, true) == 1 and A.Routing.DirectionCount(160, .4, false) == 1
    and A.Routing.DirectionCount(160, .3, false) == 0 and A.Routing.DirectionCount(600, 1, true) == 5)
points[1].continuation = { { .31, .54 }, { .55, .61 }, { .75, .5 } }
local continuation = A.Routing.PreviewContinuation(points[1], 100, 60)
assert(continuation[1][1] == .31 and A.Routing.PreviewSample(continuation, 1) == .75,
    "a post-transition corridor starts at its own endpoint instead of simulating the jump")
local scale, x, y = A.Cartography.Viewport(600, 400, 1002, 668, 1, 800, -900)
assert(math.abs(scale - 600 / 1002) < .00001 and x == 0 and y == 0, "fit centers a full map")
scale, x, y = A.Cartography.Viewport(600, 400, 1002, 668, 2, 800, -900)
assert(math.abs(scale - 1200 / 1002) < .00001 and math.abs(x - 300) < .00001 and math.abs(y + 200) < .00001,
    "zoomed pan is bounded to the same canvas edges used for tiles and markers")
assert(A.Cartography.ZoomAnchor(1, 2, 20, 100) == -60, "cursor anchored zoom keeps the map pixel under the pointer")
print("adventure routing: OK")
