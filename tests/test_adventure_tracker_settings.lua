-- Tracker appearance is ordinary configuration. Reopening it must preserve defaults, explicit zero/false values and run data.
dofile(TESTS .. "harness.lua")

local function LoadStore(client)
    local store = assert(loadfile(ROOT .. "adventure/Store.lua"))
    setfenv(store, client)
    store()
    return client.TwichUI.Adventure.Store
end

local client = MakeClient("Moofasa", { "!!!TwichUI" })
local store = LoadStore(client)
client.TwichUIDB = { ui = { adventure = { trackerCompact = true, trackerScale = 1.2, trackerX = 31, trackerY = -17 } } }
local runs = { { id = "active-run", kills = { one = { t = 1 } } } }
client.TwichUIAdventureDB = { runs = runs }

assert(store.Get("trackerOpacity") == 60 and store.Get("trackerEmblem") and store.Get("trackerProgress"))
assert(not store.Get("trackerHoverControls") and store.Get("statQuests"))
assert(not store.Set("trackerOpacity", -1) and not store.Set("trackerOpacity", 101))
assert(not store.Set("trackerOpacity", .4) and not store.Set("trackerOpacity", 0/0))
assert(store.Set("trackerOpacity", 100) and store.Set("trackerOpacity", 0))
assert(store.Set("trackerScale", .6) and not store.Set("trackerScale", .59))
assert(store.Set("trackerEmblem", false) and store.Set("trackerProgress", false) and store.Set("trackerHoverControls", true))
assert(store.Set("routeMapLocked", true) and store.Set("routeMapFollow", true))
assert(store.Set("routeMapScale", 1.25) and not store.Set("routeMapScale", 1.26) and not store.Set("routeMapScale", .64))
for _, name in ipairs({ "Time", "Gold", "Deaths", "Wishlist", "Loot", "Quests", "XP", "Wipes" }) do
    assert(store.Set("stat" .. name, not store.DEFAULTS["stat" .. name]))
end

local reopened = MakeClient("Moofasa", { "!!!TwichUI" })
reopened.TwichUIDB = client.TwichUIDB
reopened.TwichUIAdventureDB = client.TwichUIAdventureDB
local saved = LoadStore(reopened)
assert(saved.Get("trackerOpacity") == 0 and saved.Get("trackerScale") == .6 and saved.Get("trackerCompact"))
assert(not saved.Get("trackerEmblem") and not saved.Get("trackerProgress") and saved.Get("trackerHoverControls"))
assert(saved.Get("trackerX") == 31 and saved.Get("trackerY") == -17)
assert(saved.Get("routeMapLocked") and saved.Get("routeMapFollow") and saved.Get("routeMapScale") == 1.25)
for _, name in ipairs({ "Time", "Gold", "Deaths", "Wishlist", "Loot", "Quests", "XP", "Wipes" }) do
    assert(saved.Get("stat" .. name) == not store.DEFAULTS["stat" .. name])
end
assert(reopened.TwichUIAdventureDB.runs == runs and runs[1].kills.one.t == 1)
print("adventure tracker appearance settings: OK")
