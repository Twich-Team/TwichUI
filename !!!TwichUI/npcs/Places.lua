-- TwichUI: Vendors and trainers, TwichUI's own list of moonwells
-- Looked up by hand (2027-01-02), one place at a time, from pages people wrote; nothing was scraped or exported, and
-- nothing was taken from QuestieDB, pfQuest or Wowhead. Coordinates are percent on the map named by its UiMapID.
--   M = Method, "How to Obtain the Mooncloth Recipe and Moonwell Locations in WoW Forever" (method.gg, 12 Dec 2026)
--   W = Warcraft Wiki, "Moonwell" (warcraft.wiki.gg, CC BY-SA 4.0; its coordinates are from older game versions)
-- NONE of these has been checked in game yet. docs/npc-map.md says which rest on one source. npcs/BuiltIn.lua reads this.

local R = TwichUI
R.NpcPlaces = {
    moonwell = {
        { 1453, 35.6, 65.7 }, -- Stormwind City, the Park (M; W names it)
        { 1457, 39.2, 86.0 }, -- Darnassus, Temple of the Moon (M; W names it)
        { 1438, 38.0, 34.0 }, -- Teldrassil, the Oracle Glade (Wowpedia quest page only)
        { 1438, 42.0, 67.0 }, -- Teldrassil, Pools of Arlithrien (WoWWiki quest page only)
        { 1439, 37.7, 44.1 }, -- Darkshore, Auberdine (M, W)
        { 1440, 53.6, 46.1 }, -- Ashenvale, Shael'dryn (M, W)
        { 1440, 59.2, 59.9 }, -- Ashenvale, Raynewood Retreat (M, W)
        { 1440, 60.1, 72.8 }, -- Ashenvale, south (M)
        { 1442, 36.7, 7.9 },  -- Stonetalon Mountains, Stonetalon Peak (M; W names it)
        { 1443, 67.6, 9.9 },  -- Desolace, Nijel's Point (M; W names it)
        { 1431, 49.1, 33.5 }, -- Duskwood, Twilight Grove (M, W)
        { 1450, 46.1, 45.4 }, -- Moonglade, Nighthaven (M, W)
        { 1450, 48.6, 33.3 }, -- Moonglade, Nighthaven (M, W)
        { 1450, 52.5, 41.4 }, -- Moonglade (M)
        { 1451, 48.0, 37.0 }, -- Silithus, Cenarion Hold (W; another wiki puts it at 53, 35)
    },
}
