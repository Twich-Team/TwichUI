dofile(TESTS .. "harness.lua")
local client = MakeClient("Moofasa", { "!!!TwichUI" })
local function Load(file)
    local chunk = assert(loadfile(ROOT .. file .. ".lua"))
    setfenv(chunk, client)
    chunk()
end
for _, name in ipairs({ "Ids", "Content", "data/Dungeons1", "data/Dungeons2", "data/Raids", "data/Forever",
    "data/Availability", "data/ForeverCatalog", "Routing", "data/RouteGuides", "RouteData" }) do
    Load("adventure/" .. name)
end
Load("map/Data")

local A = client.TwichUI.Adventure
local data, content = A.RouteData, A.Content
local deadmines, ragefire = content.Instance(36), content.Instance(389)
local route, mine = assert(data.Get(ragefire)), assert(data.Get(deadmines))
local wailing = content.Instance(43)
local naralex, stockade = assert(data.Get(wailing)), assert(data.Get(content.Instance(34)))
local shadowfang = content.Instance(33)
local keep = assert(data.Get(shadowfang))
local blackfathom = content.Instance(48)
local deeps = assert(data.Get(blackfathom))
local hall = content.Instance(3065)
local thanes = assert(data.Get(hall))
local zulfarrak = assert(data.Get(content.Instance(209)))
assert(zulfarrak.floors[1] == 219 and zulfarrak.coverage == "waypoints" and zulfarrak.steps[5].kind == "pull"
    and zulfarrak.steps[11].optional and zulfarrak.steps[11].boss, "Zul’Farrak guide includes the stairs and optional gong")
assert(route.coverage == "waypoints" and mine.coverage == "waypoints")
assert(route.floors[1] == 213 and #route.floors == 1)
assert(mine.floors[1] == 291 and mine.floors[2] == 292 and #mine.floors == 2)
assert(route.steps[3].boss == content.Boss(ragefire, "Oggleflint").key)
assert(route.steps[4].quest == 5722 and route.steps[4].optional)
assert(route.steps[3].pin[1] == route.steps[4].pin[1] and route.steps[3].pin[2] == route.steps[4].pin[2])
assert(#route.steps[3].via > 5, "the trogg route turns through corridors without cutting across the cavern")
local skipSatchel = A.Routing.Plan(ragefire, false)
assert(#skipSatchel.steps == #route.steps - 1 and skipSatchel.steps[4].via[1][1] == route.steps[5].via[1][1])
assert(mine.steps[6].kind == "transition" and mine.steps[6].floor == 291 and mine.steps[6].toFloor == 292)
assert(mine.steps[7].floor == 292 and mine.steps[#mine.steps].quest == 166)
assert(mine.steps[7].name == "Lower foundry" and not mine.steps[7].via and #mine.steps[8].via > 2,
    "resume on the distinct lower foundry before walking to the cannon")
assert(naralex.coverage == "landmarks" and naralex.textOnly and #naralex.floors == 0)
assert(naralex.steps[8].kind == "jump" and naralex.steps[8].name == "Upper ledge gap")
assert(naralex.steps[10].quest == 914 and naralex.steps[10].optional)
assert(naralex.steps[12].name == "Return to the Disciple" and naralex.steps[#naralex.steps].boss == "43:8" and naralex.steps[#naralex.steps].quest == 6981)
for _, step in ipairs(naralex.steps) do assert(step.floor == nil and not step.toFloor) end

Load("adventure/data/InstanceMinimaps")
A.Journal = { InstanceMinimap = function(inst) return A.Reference.instanceMinimaps[inst.instance] end }
local mapped = assert(data.Get(wailing))
assert(mapped.textOnly and mapped.partialGeometry and mapped.landmarkFloor == 43 and mapped.landmarkSource.url:find("1.60.1.70862", 1, true))
local observed, linked = 0, {}
for index, step in ipairs(mapped.steps) do
    if step.pin then
        if step.pinSource == "observed" then observed = observed + 1 end
        assert(step.floor == mapped.landmarkFloor and not step.toFloor)
    end
    if step.walkFromPrevious then linked[#linked + 1] = index end
end
assert(observed == 8 and mapped.steps[1].pinSource == "corridor" and mapped.steps[5].pinSource == "corridor")
assert(table.concat(linked, ",") == "2,3,4,5,6,7,8,11,14", "only the measured uninterrupted corridors have incoming lines")
assert(#mapped.steps[4].via == 29 and #mapped.steps[5].via == 30 and #mapped.steps[6].via == 24,
    "the westward climb, retrace and eastern fork keep their native corridor turns")
assert(#mapped.steps[7].via == 10 and #mapped.steps[8].via == 6)
assert(not mapped.steps[9].walkFromPrevious and not mapped.steps[9].via, "the upper gap never draws a false walking line")
assert(not mapped.steps[12].walkFromPrevious and not mapped.steps[12].via,
    "the drop and gap never claim new walkable connections")
assert(#mapped.steps[8].continuation == 6 and #mapped.steps[12].continuation == 8 and #mapped.steps[14].via == 11)
assert(mapped.steps[8].continuation[1][1] ~= mapped.steps[8].pin[1],
    "the continuation starts on the far ledge, apart from the jump departure")
assert(mapped.steps[12].pin[1] == mapped.steps[1].pin[1] and mapped.steps[12].pin[2] == mapped.steps[1].pin[2],
    "the return to the Disciple reuses the verified entrance landmark")
local skipFang = assert(A.Routing.Plan(wailing, false))
assert(skipFang.steps[10].walkFromPrevious and skipFang.steps[10].boss == mapped.steps[11].boss)
assert(mapped.steps[10].pin[1] == mapped.steps[9].pin[1] and mapped.steps[10].pin[2] == mapped.steps[9].pin[2],
    "the optional gem check shares the Serpentis stop, so removing it never changes a verified leg")
mapped.steps[7].via[1][1] = 0
assert(data.Get(wailing).steps[7].via[1][1] == .88058, "plan reads never mutate the authored geometry")
local pythas = mapped.steps[6].pin
assert(pythas[1] > .85 and pythas[1] < .86 and pythas[2] > .26 and pythas[2] < .27,
    "the verified eastern-wing encounter aligns with the native art rotate-and-crop transform")
A.Journal = nil
assert(not data.Get(wailing).landmarkFloor, "the source guide survives when the matching map is unavailable")
local currentMap = A.Reference.instanceMinimaps[43]
currentMap[3][1] = 1
A.Journal = { InstanceMinimap = function() return currentMap end }
assert(not data.Get(wailing).partialGeometry and not data.Get(wailing).steps[8].pin,
    "same-size artwork with a different tile sequence never receives walkable overlays")
A.Journal = nil
assert(stockade.coverage == "waypoints" and not stockade.textOnly and #stockade.floors == 1 and stockade.floors[1] == 225)
assert(stockade.steps[3].name == "Left cell block" and stockade.steps[4].optional)
assert(stockade.steps[6].name == "Cross the junction" and stockade.steps[9].quest == 391)
assert(stockade.steps[6].pin[1] == stockade.steps[3].pin[1] and stockade.steps[6].pin[2] == stockade.steps[3].pin[2])
assert(stockade.steps[6].via[1][1] == stockade.steps[5].via[2][1], "trace the cleared left corridor back to the junction")
assert(keep.textOnly and #keep.floors == 0 and #keep.steps == 14)
assert(keep.steps[2].boss == content.Boss(shadowfang, "Rethilgore").key)
assert(keep.steps[3].quest == 1098 and keep.steps[3].optional)
assert(keep.steps[10].boss == content.Boss(shadowfang, "Deathsworn Captain").key and keep.steps[10].optional)
assert(keep.steps[12].quest == 1013 and keep.steps[12].optional)
assert(keep.steps[14].boss == content.Boss(shadowfang, "Archmage Arugal").key and keep.steps[14].quest == 1014)
local clean = assert(A.Routing.Plan(shadowfang, false))
assert(#clean.steps == 12 and clean.steps[3].boss == keep.steps[4].boss)
assert(thanes.textOnly and #thanes.floors == 0 and #thanes.steps == 11)
assert(thanes.steps[6].boss == content.Boss(hall, "Infurnus").key)
assert(thanes.steps[8].name == "Bridge to the Reliquary")
assert(thanes.steps[9].boss == content.Boss(hall, "Durgen Dirgehammer").key and thanes.steps[9].quest == 96393)
assert(thanes.steps[11].quest == 98423 and thanes.steps[11].optional)
assert(#assert(A.Routing.Plan(hall, false)).steps == 7)
assert(deeps.textOnly and #deeps.steps == 11 and deeps.steps[4].quest == 1198 and deeps.steps[8].quest == 6921)
assert(deeps.steps[10].name == "Four altar fires" and deeps.steps[11].boss == content.Boss(blackfathom, "Aku'mai").key)
assert(#assert(A.Routing.Plan(blackfathom, false)).steps == 9)
local razorfen = content.Instance(129)
local spiral = assert(data.Get(razorfen))
assert(spiral.floors[1] == 300 and spiral.coverage == "landmarks" and #spiral.steps == 8)
assert(spiral.steps[4].quest == 3523 and spiral.steps[5].quest == 3525
    and spiral.steps[5].boss == content.Boss(razorfen, "Plaguemaw the Rotting").key and spiral.steps[7].optional)
assert(spiral.steps[8].boss == content.Boss(razorfen, "Amnennar the Coldbringer").key)
assert(#assert(A.Routing.Plan(razorfen, false)).steps == 7)
for _, step in ipairs(spiral.steps) do assert(not step.pin and not step.via, "landmark guidance does not guess new coordinates") end
for _, authored in ipairs({ naralex, keep, thanes, deeps }) do
    assert(authored.source.url:match("^https://"))
    for _, step in ipairs(authored.steps) do assert(not step.pin, "a landmark order carries no inferred position") end
end
assert(not data.Get(content.Instance(533)), "unavailable instances have no shown route")
local routes = 0
local seenRoutes = {}
for _, inst in ipairs(content.Available()) do
    if inst.kind == "dungeon" then
        local guide = assert(data.Get(inst), "missing prebuilt route for " .. inst.name)
        assert(guide.instance == inst.instance and #guide.steps >= 6 and guide.steps[1].kind == "start")
        assert(not seenRoutes[guide.id] and guide.source.url:match("^https://"))
        assert(A.Routing.Plan(inst, false), "main route remains usable with quest detours disabled")
        seenRoutes[guide.id], routes = true, routes + 1
    end
end
assert(routes == 29, "every available dungeon entry, including both Spire wings, has a prebuilt route")
local gnomeregan = assert(data.Get(content.Instance(90)))
assert(#gnomeregan.floors == 4 and gnomeregan.steps[4].toFloor == 227
    and gnomeregan.steps[7].toFloor == 228 and gnomeregan.steps[10].toFloor == 229)
local drowned = assert(data.Get(content.Instance(2970)))
assert(drowned.steps[5].name == "Pearl beside Var'Taka" and drowned.steps[7].name == "Pearl beside Dreadrise"
    and drowned.steps[9].kind == "passage" and not drowned.steps[9].pin)
local alcaz = assert(data.Get(content.Instance(2994)))
assert(alcaz.steps[5].kind == "passage" and alcaz.steps[8].quest == 96335 and alcaz.steps[8].optional
    and alcaz.steps[9].boss == content.Boss(content.Instance(2994), "The Questioner").key)
local lower, upper = data.Get(content.Instance(229)), data.Get(content.Instance(1229))
assert(lower.instance == upper.instance and lower.id ~= upper.id
    and lower.steps[#lower.steps].boss ~= upper.steps[#upper.steps].boss,
    "the shared game map keeps distinct guide selection and encounter identities")
route.steps[1].name = "Change a read copy"
assert(data.Get(ragefire).steps[1].name == "Entrance")

local function Fixture()
    return { id = "synthetic-multifloor", instance = 36, title = "Synthetic route", coverage = "landmarks", floors = { 291, 292 },
        source = { name = "Synthetic source", url = "https://example.invalid/source" },
        steps = {
            { kind = "start", floor = 291, name = "Start", note = "Begin the test" },
            { kind = "transition", floor = 291, toFloor = 292, name = "Change floors", note = "Continue on the second map" },
            { kind = "finish", floor = 292, name = "Finish", note = "End on this floor" },
        } }
end
local map = { floors = { { 291, "First", { 5, 8 } }, { 292, "Second", { 7, 6 } } } }
local f = Fixture()
assert(data.Validate(deadmines, f, map), "a named transition connects authentic floors without a drawn path")
f.steps[2].toFloor = 291
assert(not data.Validate(deadmines, f, map), "reject a transition with no floor change")
f = Fixture(); f.steps[2].toFloor = 293
assert(not data.Validate(deadmines, f, map), "reject a transition to an unavailable floor")
f = Fixture(); f.steps[2].kind, f.steps[2].toFloor = "turn", nil
assert(not data.Validate(deadmines, f, map), "reject an implicit floor crossing")
f = Fixture(); f.steps[1].quest = 5722
assert(not data.Validate(deadmines, f, map), "reject a quest from a different instance")
f = Fixture(); f.steps[1].pin = { .1, .2 }
assert(not data.Validate(deadmines, f, map), "reject unproven path coordinates in a landmark guide")
f.coverage = "waypoints"
assert(not data.Validate(deadmines, f, map), "waypoints need their own geometry provenance")
f.geometry = { name = "Synthetic geometry", url = "https://example.invalid/shape", build = "synthetic", tiles = { [291] = { 5, 8 }, [292] = { 7, 6 } } }
f.steps[2].pin, f.steps[3].pin = { .3, .4 }, { .5, .6 }
assert(data.Validate(deadmines, f, map).geometry.name == "Synthetic geometry")
f.steps[3].pin[2] = math.huge - math.huge
assert(not data.Validate(deadmines, f, map), "reject a non-finite point")
f.steps[3].pin[2] = .6
f.steps[3].via = { { .1, .5 } }
assert(not data.Validate(deadmines, f, map), "a route bend cannot imply a cross-floor segment")
f.steps[3].via = nil
f.geometry.tiles[291] = { 8, 5 }
assert(not data.Validate(deadmines, f, map), "reject an unrecognized ordered set of map tiles")

local rfcMap = client.TwichUI.MapExploreData.dungeons[389]
client.TwichUI.MapExploreData.dungeons[389] = nil
assert(not data.Get(ragefire), "authored guides require the client-map inventory")
client.TwichUI.MapExploreData.dungeons[389] = rfcMap
assert(data.Get(ragefire))

local text = { id = "text-only", instance = 43, title = "Synthetic steps", coverage = "landmarks", textOnly = true, floors = {},
    source = { name = "Synthetic source", url = "https://example.invalid/source" }, steps = {
        { kind = "start", name = "Start", note = "Begin the test" }, { kind = "finish", name = "Finish", note = "End the test" },
    } }
assert(data.Validate(wailing, text), "a text-only guide does not need map artwork")
text.steps[1].floor = 279
assert(not data.Validate(wailing, text), "a text-only guide cannot label an unconfirmed floor")
text.steps[1].floor = nil
text.steps[1].pin = { .2, .3 }
assert(not data.Validate(wailing, text), "a text-only guide cannot attach coordinates")
text.steps[1].pin = nil
text.steps[3] = text.steps[2]
text.steps[2] = { kind = "transition", toFloor = 279, name = "Floor", note = "Do not invent a floor transition" }
assert(not data.Validate(wailing, text), "a text-only guide cannot switch to another floor")
text.steps[2], text.steps[3] = text.steps[3], nil
text.floors = { 279 }
assert(not data.Validate(wailing, text), "an unconfirmed map does not become authentic by naming it")
print("adventure route data: OK")
