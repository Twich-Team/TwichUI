-- Built-in places (npcs/BuiltIn.lua): TwichUI's own list without QuestieDB; from a stand-in QuestieDB, area ids
-- become map ids from its table (read as text); nearby points are one place; a noted spirit healer replaces the built-in
-- one; nothing is saved; the choice turns it off; the search finds them.
dofile(TESTS .. "harness.lua")

local function Check(ok, what) assert(ok, what) end
local c = MakeClient("Rich Hale", { "!!!TwichUI" })
CLIENTS["Rich Hale"] = c
local function Load(files)
  for _, f in ipairs(files) do
    local chunk = assert(loadfile(ROOT .. f)); setfenv(chunk, c); chunk("!!!TwichUI", {})
  end
end
local MAPS = { [1429] = "Elwynn Forest", [1453] = "Stormwind City" }
c.C_Map = { GetMapInfo = function(id) return MAPS[id] and { mapID = id, name = MAPS[id], parentMapID = 1415, mapType = 3 } or nil end }
c.UnitClassBase = function() return "MAGE" end
Load({ "pins/Pins.lua", "npcs/Kinds.lua", "npcs/Store.lua", "npcs/Prefs.lua", "npcs/Places.lua", "npcs/BuiltIn.lua", "npcs/Knowledge.lua",
  "npcs/Search.lua" })
c.TwichUIDB = { modules = { npcMap = true } }
local B, NS, NP = c.TwichUI.NpcBuiltIn, c.TwichUI.NpcStore, c.TwichUI.NpcPrefs
-- TwichUI's own list, cut to one well so the counts below are plain
Check(#c.TwichUI.NpcPlaces.moonwell == 26, "the shipped list")
local unsure = 0
for _, p in ipairs(c.TwichUI.NpcPlaces.moonwell) do if p[4] == "unconfirmed" then unsure = unsure + 1 end end
Check(unsure == 8, "places resting on a weak source are marked")
c.TwichUI.NpcPlaces.moonwell = { { 1429, 10, 10 } }

Check(#B.Entries() == 1 and B.Entries()[1].builtin == "twichui", "TwichUI's places are there without QuestieDB")
local own = { { id = 1 } }
Check(#B.With(own) == 2 and B.With(own)[1] == own[1], "they follow the saved list")

c.GetLibQuestieDB = function()
  return {
    Support = { Get = function() return { private = { areaIdToUiMapId = "return {\n [12] = 1429, -- Elwynn\n [1519] = 1453,\n}" } } end },
    Npc = { name = function() return "Spirit Healer" end,
      spawns = function() return { [12] = { { 40, 50 } }, [9999] = { { 1, 1 } } } end },
    Object = { name = function() return "Moonwell" end,
      spawns = function(id) if id == 177272 then return { [1519] = { { 35.49, 65.7 }, { 35.5, 65.97 } }, [12] = { { -1, -1 } } } end end },
  }
end
local list = B.Entries()
Check(#list == 3, "one spirit healer and one more moonwell (twins, unknown areas and sentinels left out)")
Check(list[2].m == 1429 and list[2].x == 4000 and list[2].y == 5000 and list[2].tags.spirit and list[2].builtin, "spirit healer placed")
Check(list[3].m == 1453 and list[3].x == 3549 and list[3].tags.moonwell, "moonwell placed")
Check(#NS.Entries() == 0 and c.TwichUIDB.npcs == nil, "nothing saved")
local found = c.TwichUI.NpcSearch.Run("moonwell", {})
Check(#found == 2, "the search finds a moonwell")

NS.Observe({ id = 6491, name = "Spirit Healer", map = 1429, x = 0.401, y = 0.501, tags = { spirit = true } })
Check(#B.Entries() == 2 and B.Entries()[2].tags.moonwell, "a noted spirit healer replaces the built-in one")

NP.Set("builtIn", false)
Check(#B.Entries() == 0, "the choice turns them off")

-- ForeverDB's rows (TwichUI_Places), in a second client: kinds from stock, else from the title; Classic-only is labelled
local d = MakeClient("Other Hale", { "!!!TwichUI" })
for _, f in ipairs({ "pins/Pins.lua", "npcs/Kinds.lua", "npcs/Store.lua", "npcs/Prefs.lua", "npcs/Places.lua", "npcs/BuiltIn.lua" }) do
  local chunk = assert(loadfile(ROOT .. f)); setfenv(chunk, d); chunk("!!!TwichUI", {})
end
d.C_Map = c.C_Map
d.C_Item = { GetItemInfoInstant = function(id) return id, "", "", "", 0, 5, 0 end }
d.TwichUIDB = { modules = { npcMap = true } }
d.TwichUI.NpcPlaces.moonwell = {}
d.TwichUI.NpcPlaceData = { vendors = {
  { 100, "Innkeeper Test", "Innkeeper", "A", 1429, 43.8, 65.8, true, {} },
  { 101, "Stocked Test", "", "N", 1429, 10, 10, false, { 17020, 1000 } },
}, trainers = { { 102, "Tailor Test", "", "H", 1453, 20, 20, true, "Tailoring" } } }
local places = d.TwichUI.NpcBuiltIn.Entries()
Check(#places == 3, "two vendors and a trainer")
Check(places[1].tags.innkeeper and places[1].tags.food and places[1].f == "A" and places[1].x == 4380, "kinds from the title")
Check(places[2].tags.reagents and places[2].s[1] == 17020 and places[2].classic, "kinds from the stock; Classic data is marked")
Check(d.TwichUI.NpcBuiltIn.Price(places[2], 17020) == 1000, "its price")
Check(places[3].tags.profTrainer and places[3].prof == "Tailoring", "a profession trainer")
-- Dungeon and raid entrances: found by name and by category, and two a few yards apart both stay
local e = MakeClient("Third Hale", { "!!!TwichUI" })
for _, f in ipairs({ "pins/Pins.lua", "npcs/Kinds.lua", "npcs/Store.lua", "npcs/Prefs.lua", "npcs/Places.lua", "npcs/BuiltIn.lua",
  "npcs/Knowledge.lua", "npcs/Search.lua" }) do
  local chunk = assert(loadfile(ROOT .. f)); setfenv(chunk, e); chunk("!!!TwichUI", {})
end
e.C_Map = c.C_Map
e.TwichUIDB = { modules = { npcMap = true } }
e.TwichUI.ForeverLootData = { entrances = {
  { 230, 1429, 40, 40, "Blackrock Depths", "dungeon" },
  { 229, 1429, 40.5, 40, "Blackrock Spire", "dungeon" },
  { 409, 1429, 40, 40.5, "Molten Core", "raid" },
  { 1, 1429, 40, 40, "Bad", "shop" },
} }
local function Names(q)
  local out = {}
  for _, r in ipairs((e.TwichUI.NpcSearch.Run(q, {}))) do out[#out + 1] = r.name end
  return table.concat(out, ",")
end
Check(Names("dungeon") == "Blackrock Depths,Blackrock Spire" and Names("dungeons") == Names("dungeon"), "by category, either number")
Check(Names("raid") == "Molten Core" and Names("raids") == "Molten Core", "raids")
Check(Names("blackrock depths") == "Blackrock Depths", "by name")
Check(Names("moonwells"):find("Moonwell", 1, true) ~= nil, "moonwells, plural")
print("PASSED")
