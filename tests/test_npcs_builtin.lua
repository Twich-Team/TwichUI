-- Built-in spirit healers and moonwells (npcs/BuiltIn.lua), read from a stand-in QuestieDB: nothing without it; area ids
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
Load({ "pins/Pins.lua", "npcs/Kinds.lua", "npcs/Store.lua", "npcs/Prefs.lua", "npcs/BuiltIn.lua", "npcs/Knowledge.lua",
  "npcs/Search.lua" })
c.TwichUIDB = { modules = { npcMap = true } }
local B, NS, NP = c.TwichUI.NpcBuiltIn, c.TwichUI.NpcStore, c.TwichUI.NpcPrefs

Check(#B.Entries() == 0, "nothing built in without QuestieDB")
local own = { { id = 1 } }
Check(B.With(own) == own, "the saved list is handed on as it is")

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
Check(#list == 2, "one spirit healer and one moonwell (twins, unknown areas and sentinels left out)")
Check(list[1].m == 1429 and list[1].x == 4000 and list[1].y == 5000 and list[1].tags.spirit and list[1].builtin, "spirit healer placed")
Check(list[2].m == 1453 and list[2].x == 3549 and list[2].tags.moonwell, "moonwell placed")
Check(#NS.Entries() == 0 and c.TwichUIDB.npcs == nil, "nothing saved")
local found = c.TwichUI.NpcSearch.Run("moonwell", {})
Check(#found == 1 and found[1].e == list[2], "the search finds a moonwell")

NS.Observe({ id = 6491, name = "Spirit Healer", map = 1429, x = 0.401, y = 0.501, tags = { spirit = true } })
Check(#B.Entries() == 1 and B.Entries()[1].tags.moonwell, "a noted spirit healer replaces the built-in one")

NP.Set("builtIn", false)
Check(#B.Entries() == 0, "the choice turns them off")
print("PASSED")
