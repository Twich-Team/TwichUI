dofile(TESTS .. "harness.lua")
local client = MakeClient("Moofasa", { "!!!TwichUI" })
local build = "71427"
client.GetBuildInfo = function() return "1.60.1", build end

local function Load(file)
    local chunk = assert(loadfile(ROOT .. file .. ".lua"))
    setfenv(chunk, client)
    chunk()
end

for _, name in ipairs({ "Ids", "Content", "data/Dungeons1", "data/Dungeons2", "data/Raids", "data/Forever",
    "data/Availability", "data/ForeverCatalog", "Routing", "data/RouteGuides", "data/MappedRoutes",
    "RouteData", "MappedRouteData", "DungeonPosition" }) do
    Load("adventure/" .. name)
end
Load("map/Data")

local A = client.TwichUI.Adventure
local Data, Catalog, Routing = A.RouteData, A.Content, A.Routing
local gnomeregan = assert(Catalog.Instance(90))
local mode = Routing.DefaultMode(gnomeregan)
assert(mode:match("^mapped:gnomeregan:"))
local normal = assert(Routing.Plan(gnomeregan, true, mode))
assert(#normal.floors == 4 and normal.floors[1] == 226 and normal.coverage == "waypoints")
local pulls, transitions, questStops, bosses, lifts = 0, 0, 0, 0, 0
for i, step in ipairs(normal.steps) do
    if step.kind == "transition" then
        transitions = transitions + 1
        assert(step.toFloor == normal.steps[i + 1].floor)
        assert(normal.steps[i + 1].breakBefore)
    elseif step.kind == "pull" then pulls = pulls + 1 end
    if step.kind == "passage" and step.name == "Take the elevator down" then lifts = lifts + 1 end
    if step.quest and step.optional then
        questStops = questStops + 1
        assert(step.hideMarker, "advice at a route stop cannot masquerade as an exact quest location")
    end
    if step.boss then bosses = bosses + 1 end
    assert(not step.via or #step.via <= 22)
end
assert(pulls > 2 and transitions == 3 and bosses >= 4 and questStops >= 1)
assert(lifts == 1, "the verified Gnomeregan elevator attaches to the main route")
local drops = 0
for _, step in ipairs(Data.Mapped(Catalog.Instance(47)).steps) do
    if step.kind == "jump" and step.name == "Drop to the trench" and step.mapPin then drops = drops + 1 end
end
assert(drops == 1, "the Kraul route includes its verified drop")
local withoutOptional = assert(Routing.Plan(gnomeregan, false, mode))
assert(#withoutOptional.steps == #normal.steps - questStops)
assert(Data.Get(gnomeregan).coverage == "landmarks", "existing checkpoint route files keep their identities")
local nextPlan = assert(Routing.Plan(gnomeregan, true, mode))
normal.steps[1].pin[1] = 0
assert(nextPlan.steps[1].pin[1] ~= 0, "render state does not modify the source")

local scarlet = assert(Catalog.Instance(189))
local wings = Data.MappedChoices(scarlet)
assert(#wings == 4 and wings[2].title == "Library" and wings[4].title == "Cathedral")
for i, choice in ipairs(wings) do
    local plan = assert(Data.Mapped(scarlet, choice.id))
    assert(plan.floors[1] == 301 + i)
end
local armory = Data.MapData(scarlet).floors[3]
assert(armory[1] == 304 and armory.overhead and #armory.pieces == #armory[3] and #armory.pieces[1].uv == 8)
assert(not A.DungeonPosition.BindMap(scarlet.id, armory, true), "an overhead composition does not imply a coordinate calibration")
assert(A.DungeonPosition.BindMap(90, Data.MapData(gnomeregan).floors[1], true))
local lower = assert(Data.Mapped(Catalog.Instance(229)))
local upper = assert(Data.Mapped(Catalog.Instance(1229)))
assert(lower.instance == upper.instance and lower.id ~= upper.id and lower.floors[1] ~= upper.floors[1])

local dalaran = assert(Catalog.Instance(2959))
local city = assert(Data.Mapped(dalaran))
assert(city.approximate and city.hasMapGaps and city.firstMap == 1029591)
local hasUnderbelly, hasCity = false, false
for _, step in ipairs(city.steps) do
    if step.floor == 1029592 then assert(not step.pin and not step.via); hasUnderbelly = true end
    if step.floor == city.firstMap and step.pin then hasCity = true end
end
assert(hasUnderbelly and hasCity)
local ritual = assert(Data.Mapped(dalaran, "dalaran:underbelly-ritual"))
assert(ritual.firstMap == 1029592 and not ritual.hasMapGaps and ritual.detour and not ritual.approximate)
assert(Data.MappedModeForFloor(dalaran, 1029592) == "mapped:dalaran:underbelly-ritual")
local lyn = Catalog.BossByEncounter(dalaran, 3310)
local ritualEnd
for _, step in ipairs(ritual.steps) do
    assert(step.floor == 1029592 and not step.toFloor and not step.arrivalRadius)
    if step.boss == lyn.key then ritualEnd = step end
end
assert(ritualEnd and ritualEnd.optional and ritualEnd.via and #ritualEnd.via == 3,
    "the reviewed tunnel approaches the optional ritual through the surveyed bends")
local brd = assert(Data.Mapped(Catalog.Instance(230)))
assert(brd.hasMapGaps, "readable tiles can still omit individual corridors")
local interruption = 0
for _, step in ipairs(brd.steps) do
    if step.breakBefore and step.kind == "passage" then
        assert(not step.via and not step.walkFromPrevious)
        interruption = interruption + 1
    end
end
assert(interruption > 1)
local drowned = Catalog.Instance(2970)
local detour = assert(Data.Mapped(drowned, "drownedcity:primeval"))
assert(detour.title == "Primeval Elemental detour" and detour.floors[1] == 1029702 and detour.approximate)
assert(Data.MapData(drowned).firstReadable == 1)
assert(Routing.DefaultMode(drowned) == "mapped:drownedcity:default", "an optional underwater detour never replaces the main clear")
assert(Data.MappedModeForFloor(drowned, 1029702, Routing.DefaultMode(drowned)) == "mapped:drownedcity:primeval",
    "opening the chart for a mapped detour selects its floor-specific route")
assert(Data.MappedModeForFloor(scarlet, 303, Routing.DefaultMode(scarlet)) == "mapped:sm_library:default",
    "the Library chart selects the Library route instead of the Graveyard route")
local alcaz = Catalog.Instance(2994)
local prison = assert(Data.Mapped(alcaz))
assert(prison.approximate and prison.floors[1] == 1029941 and prison.floors[2] == 1029942)
assert(Data.MapData(alcaz).firstReadable == 1)
local function FindStep(plan, name)
    for _, step in ipairs(plan.steps) do
        if step.name == name then return step end
    end
end
local wrex = assert(FindStep(prison, "Overseer Wrex"))
assert(wrex.approach:find("Wrex's three side rooms", 1, true)
    and wrex.note:find("Overseer's Keyring", 1, true),
    "the mapped approach carries the authored pull plan and preserves the compact tracker note")
local wetlands = assert(Data.Mapped(Catalog.Instance(2998)))
assert(FindStep(wetlands, "Shadetooth").approach:find("Tall Thicket grass", 1, true))
assert(not FindStep(wetlands, "Relic Guardian").approach,
    "a cue from an omitted encounter branch cannot attach to this approach")
local shaper = assert(Data.Mapped(Catalog.Instance(3001)))
assert(not FindStep(shaper, "Nanaya").approach, "a reordered branch cannot inherit another approach")
assert(table.concat(shaper.otherEncounters, ", "):find("Cinder", 1, true),
    "the map declares authored encounters it cannot route to")
local stratholme = Catalog.Instance(329)
local living = assert(Data.Mapped(stratholme, "stratholme:default:living"))
local undead = assert(Data.Mapped(stratholme, "stratholme:default:undead"))
local sideStreets = assert(Data.Mapped(stratholme, "stratholme:living-detours"))
assert(living.firstMap == 317 and undead.firstMap == 318 and sideStreets.firstMap == 317)
assert(Routing.DefaultMode(stratholme) == "mapped:stratholme:default:living")
assert(Data.MappedModeForFloor(stratholme, 318) == "mapped:stratholme:default:undead")
assert(not sideStreets.hasMapGaps and #sideStreets.steps > #living.steps)
local sideBosses = {}
for _, step in ipairs(sideStreets.steps) do
    if step.boss then sideBosses[Catalog.BossByKey(stratholme, step.boss).name] = step end
end
assert(sideBosses["The Unforgiven"] and sideBosses["Ezra Grimm"] and sideBosses["Skul"])
assert(sideBosses["Ezra Grimm"].optional and sideBosses["Skul"].optional)
assert(Routing.DefaultMode(Catalog.Instance(43)) == "prebuilt" and Data.Get(Catalog.Instance(43)))

local catalog, mapped = 0, 0
for _, inst in ipairs(Catalog.Available()) do
    if inst.kind == "dungeon" then
        catalog = catalog + 1
        local choice = Data.MappedChoices(inst)[1]
        if choice then
            mapped = mapped + 1
            local map = assert(Data.MapData(inst))
            local plan = assert(Data.Mapped(inst, choice.id))
            assert(map.floors[1] and #plan.steps >= 3 and plan.instance == inst.instance, inst.name)
        end
    end
end
assert(catalog == 29 and mapped == 24)
build = "71428"
assert(Routing.DefaultMode(gnomeregan) == "prebuilt" and not Data.MapData(gnomeregan))
assert(not Routing.Plan(gnomeregan, true, mode), "a future unreviewed build cannot reuse the previous map binding")
print("adventure mapped routes: OK")
