-- TwichUI: Vendors and trainers, TwichUI's own list of moonwells
-- Looked up by hand (2027-01-02), one place at a time, from pages people wrote; nothing was scraped or exported, and
-- nothing was taken from QuestieDB, pfQuest or Wowhead. Coordinates are percent on the map named by its UiMapID.
--   M = Method, "How to Obtain the Mooncloth Recipe and Moonwell Locations in WoW Forever" (method.gg, 12 Dec 2026)
--   W = Warcraft Wiki, "Moonwell" (warcraft.wiki.gg, CC BY-SA 4.0; its coordinates are from older game versions)
--   F = wofwforever.com's Forever Mooncloth guide (says its coordinates are from data, not checked in game)
--   R = rankedboost.com's Forever moonwell list
--   Q = an older wiki quest page
-- NONE of these has been checked in game yet. A fourth value "unconfirmed" marks a place that rests on one source, or whose
-- sources disagree; the map, its tooltip and the search say so. A fifth is the name, when it isn't just "Moonwell".
-- npcs/BuiltIn.lua reads this.

local R = TwichUI
local U = "unconfirmed"
R.NpcPlaces = {
    moonwell = {
        { 1453, 35.6, 65.7 }, -- Stormwind City, the Park (M, F, R)
        { 1457, 39.2, 86.0, U }, -- Darnassus, Temple of the Moon (M; R says not confirmed for Mooncloth)
        { 1438, 38.4, 34.1 }, -- Teldrassil, the Oracle Glade (R, Q)
        { 1438, 42.4, 67.1 }, -- Teldrassil, Pools of Arlithrien (R, Q)
        { 1438, 56.0, 62.0 }, -- Teldrassil, Dolanaar (F, R)
        { 1438, 63.4, 58.1, U }, -- Teldrassil, Starbreeze Village (R)
        { 1438, 47.2, 63.5, U }, -- Teldrassil, west of Dolanaar (R)
        { 1438, 59.9, 33.1, U }, -- Teldrassil, Shadowglen (R)
        { 1439, 37.7, 44.1 }, -- Darkshore, Auberdine (M, W, F)
        { 1440, 53.6, 46.1 }, -- Ashenvale, Shael'dryn (M, W, R)
        { 1440, 59.2, 59.9 }, -- Ashenvale, Raynewood Retreat (M, W, F)
        { 1440, 60.1, 72.8 }, -- Ashenvale, near Splintertree (M, F, R)
        { 1442, 36.7, 7.9 },  -- Stonetalon Mountains, Stonetalon Peak (M, R)
        { 1443, 67.6, 9.9 },  -- Desolace, Nijel's Point (M, F, R)
        { 1431, 49.1, 33.5 }, -- Duskwood, Twilight Grove (M, W, F)
        { 1450, 46.1, 45.4 }, -- Moonglade, Nighthaven (M, W, F)
        { 1450, 48.6, 33.3 }, -- Moonglade, Nighthaven (M, W, R)
        { 1450, 52.5, 41.4 }, -- Moonglade (M, F, R)
        { 1451, 49.0, 37.7 }, -- Silithus, Cenarion Hold (F, R; W agrees roughly)
        { 1448, 32.3, 66.6, nil, "Corrupted moonwell" }, -- Felwood, Ruins of Constellas (M, W, R)
        { 1448, 35.1, 59.7, nil, "Corrupted moonwell" }, -- Felwood, Jaedenar (M, W, R)
        { 1444, 89.5, 46.3 }, -- Feralas, Thalanaar (F, R)
        { 1444, 32.6, 43.9, U }, -- Feralas, Feathermoon Stronghold (F, R; reports differ on whether it works)
        { 1444, 58.1, 44.1, U }, -- Feralas, Dire Maul (F; R puts it at 60.2, 46.3)
        { 1446, 59.3, 51.3, U }, -- Tanaris (R, which marks it unconfirmed)
        { 1447, 10.0, 74.0, U }, -- Azshara, Talrendis Point (W only, from a later game version)
    },
}
