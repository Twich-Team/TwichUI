-- Private recording through narrow, owner-invoked production entry points.
dofile(TESTS .. "harness.lua")
local client = MakeClient("Moofasa", { "!!!TwichUI" })
local function Load(file)
    local chunk = assert(loadfile(ROOT .. file .. ".lua"))
    setfenv(chunk, client)
    chunk()
end
for _, module in ipairs({ "Store", "Ids", "Content", "data/Dungeons1", "data/Dungeons2", "data/Raids",
    "data/Forever", "data/Availability", "data/ForeverCatalog", "Routing", "RouteData", "DungeonPosition", "RouteRecording" }) do
    Load("adventure/" .. module)
end
Load("map/Data")

local A = client.TwichUI.Adventure
local recorder, store = A.RouteRecording, A.Store
local instance, kind, bestMap, position, combat
local mapReads, positionReads = 0, 0
local secret = {}
client.issecretvalue = function(value) return value == secret end
client.GetInstanceInfo = function() return "Dungeon", kind, 1, nil, 5, nil, nil, instance end
client.InCombatLockdown = function() return combat == true end
client.C_Map = {
    GetBestMapForUnit = function(unit)
        assert(unit == "player")
        mapReads = mapReads + 1
        return bestMap
    end,
    GetPlayerMapPosition = function(floor, unit)
        assert((instance == 389 and floor == 213 or instance == 34 and floor == 225) and unit == "player")
        positionReads = positionReads + 1
        return position
    end,
}
local function At(x, y)
    position = { GetXY = function() return x, y end }
end

local db = store.Load()
db.wishlist[142] = { note = "Keep for later" }
db.profiles.custom = { name = "Custom" }
local wishlist, profile = db.wishlist[142], db.profiles.custom
local ragefire = A.Content.Instance(389)

assert(not recorder.Start(ragefire, 213) and not recorder.Draft(), "starting requires a confirmed current instance")
instance, kind = 389, "raid"
assert(not recorder.Start(ragefire, 213), "a raid flag is not a party dungeon")
instance, kind = secret, "party"
assert(not recorder.Start(ragefire, 213), "a restricted instance ID is unavailable")
instance, kind = 389, "party"
assert(not recorder.Start(ragefire, 214), "a different map floor is rejected")
assert(not recorder.Start(A.Content.Instance(533), 213), "archived dungeons cannot start recording")
assert(recorder.Start(ragefire, 213) and mapReads == 0 and positionReads == 0, "Start does not sample a position")
assert(not recorder.Start(ragefire, 213), "starting again keeps the existing draft")
assert(not recorder.Save() and not db.route, "an empty draft never persists")

for _, unavailable in ipairs({ 1448, secret, 0 / 0 }) do
    bestMap = unavailable
    assert(not recorder.MarkHere(), "unexpected map or unavailable floor cannot use a native position")
end
assert(positionReads == 0, "no position call off the confirmed map floor")
bestMap = 213
combat = true
assert(not recorder.MarkHere() and not recorder.MarkMap(.2, .3) and positionReads == 0,
    "combat blocks adding marks before accessing position")
combat = false
position = nil
assert(not recorder.MarkHere(), "nil native position is rejected")
position = secret
assert(not recorder.MarkHere(), "restricted native vector is rejected")
At(secret, .4)
assert(not recorder.MarkHere(), "restricted native coordinate is rejected")
At(0, 0)
assert(not recorder.MarkHere(), "native sentinel location is rejected")
At(math.huge - math.huge, .4)
assert(not recorder.MarkHere(), "non-finite native coordinate is rejected")
At(.2, .3)
assert(recorder.MarkHere("  Enter the cave  "))
assert(not recorder.MarkHere(), "duplicate consecutive point is rejected")
assert(not recorder.Save(), "one mark never persists")

local beforeManual = positionReads
bestMap = nil
assert(not recorder.MarkMap(1.1, .4), "a point off the map is rejected")
assert(not recorder.MarkMap(.3, .4, ("a"):rep(store.LIMITS.routeNote + 1)), "notes remain bounded")
assert(recorder.MarkMap(.3, .4, "Across the bridge"))
assert(recorder.Undo() and #recorder.Draft().points == 1 and not recorder.Save(),
    "undo discards the last mark without persisting a partial draft")
assert(recorder.MarkMap(.3, .4, "Across the bridge"))
assert(positionReads == beforeManual, "manual mark makes no native position request")
local draft = recorder.Draft()
assert(draft.instance == 389 and draft.floor == 213 and not draft.replaces and #draft.points == 2)
assert(draft.points[1].source == "native" and draft.points[1].note == "Enter the cave")
assert(draft.points[2].source == "manual" and draft.points[2].note == "Across the bridge")
draft.points[2].x = 1.5
assert(recorder.Draft().points[2].x == .3 and not db.route, "draft is isolated and unsaved")

instance, kind = 0, "none"
assert(not recorder.MarkMap(.4, .5) and not recorder.MarkHere(), "a draft cannot record outside its dungeon")
assert(recorder.Save() and not recorder.Draft(), "save remains available after leaving the dungeon")
assert(db.route and db.route.points[2].x == .3)
assert(db.wishlist[142] == wishlist and db.profiles.custom == profile)
assert(not recorder.Get(389, 214) and not recorder.Get(1, 213), "saved route is scoped to one instance floor")
local saved = recorder.Get(389, 213)
saved.points[1].y = 1.5
assert(recorder.Get(389, 213).points[1].y == .3, "readers cannot mutate the saved record")
store.Load()
assert(recorder.Get(389, 213).points[2].source == "manual", "persisted marks reload with their source")

instance, kind = 389, "party"
assert(recorder.Start(ragefire, 213) and recorder.Draft().replaces)
assert(recorder.MarkMap(.4, .5) and recorder.Cancel())
assert(recorder.Get(389, 213).points[2].x == .3 and not recorder.Draft(), "discard preserves the older route")
assert(recorder.Start(ragefire, 213))
for i = 1, store.LIMITS.routePoints do
    assert(recorder.MarkMap(i / store.LIMITS.routePoints, .5))
end
assert(not recorder.MarkMap(1, .6), "mark limit is enforced before appending")
assert(not recorder.Save() and recorder.Draft() and recorder.Get(389, 213).points[2].x == .3)
assert(recorder.Save(true) and #recorder.Get(389, 213).points == store.LIMITS.routePoints)

db.route.points[100].source = "unknown"
assert(not recorder.Get(389, 213) and db.route.points[100].source == "unknown", "invalid stored data is held intact")
assert(recorder.Start(ragefire, 213) and recorder.Draft().replaces)
assert(recorder.MarkMap(.5, .5) and recorder.MarkMap(.6, .5) and not recorder.Save())
assert(recorder.Cancel())

db.route.points[100].source = "manual"
local stockade = A.Content.Instance(34)
assert(recorder.Floor(ragefire) == 213 and recorder.Floor(stockade) == 225)
assert(not recorder.Floor(A.Content.Instance(43)) and not recorder.Floor(A.Content.Instance(36)),
    "text-only and multi-floor guides do not accept recordings")
assert(not recorder.Get(34, nil) and not recorder.Get(34, 225))
assert(not recorder.Start(stockade, 225), "the exact Stockade instance is required")
instance = 34
assert(not recorder.Start(stockade, 213), "Ragefire's floor does not apply to the Stockade")
combat = true
assert(not recorder.Start(stockade, 225), "no recording begins during combat")
combat = false
assert(recorder.Start(stockade, 225) and recorder.Draft().replaces)
local stockadeMap = client.TwichUI.MapExploreData.dungeons[34]
client.TwichUI.MapExploreData.dungeons[34] = nil
assert(not recorder.MarkMap(.5, .5), "a map mark still needs the authenticated floor")
client.TwichUI.MapExploreData.dungeons[34] = stockadeMap
bestMap = 213
assert(not recorder.MarkHere(), "an unrelated native floor cannot mark the Stockade")
combat = true
assert(not recorder.MarkMap(.5, .5) and not recorder.MarkHere(), "combat blocks both kinds of marks")
combat = false
assert(recorder.MarkMap(.5, .5, "At the junction"), "explicit Stockade map mark still works when native position is unavailable")
bestMap = 225
At(.6, .5)
assert(recorder.MarkHere("Right cell block"))
instance, kind = 0, "none"
assert(not recorder.Save(), "recording a different dungeon still requires replacement confirmation")
assert(recorder.Get(389, 213) and not recorder.Get(34, 225), "a second dungeon draft has not touched the saved route")
assert(recorder.Save(true) and not recorder.Get(389, 213))
assert(recorder.Get(34, 225).points[2].source == "native" and not recorder.Get(34, 213))
local instructions, title = A.Routing.Instructions(stockade, 225, "recorded")
assert(title == "Recorded route" and instructions[2].note == "Right cell block")
assert(not A.Routing.Instructions(stockade, 213, "recorded"), "recorded instructions honor the requested floor")
local originalGuide = A.Routing.Guide(ragefire, 213)
assert(originalGuide and #originalGuide == 4 and not A.Routing.Guide(stockade, 225), "legacy Ragefire boss preview is unchanged")

client.TwichUIAdventureDB = { version = store.VERSION + 1, route = { opaque = true } }
store.Load()
instance, kind = 389, "party"
assert(not recorder.Start(ragefire, 213) and client.TwichUIAdventureDB.route.opaque,
    "a newer saved-data version is held without a route write")

print("adventure route recording: OK")
