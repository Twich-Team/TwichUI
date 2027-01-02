-- ForeverDB's loot over the reference: its drops replace and move reference rows, nothing else leaves, bosses keep their keys.
unpack = unpack or table.unpack
dofile(TESTS .. "harness.lua")
local root = ROOT .. "adventure/"
local function Load(data)
  TwichUI = { Adventure = {}, ForeverLootData = data }
  for _, f in ipairs({ "Content", "data/Dungeons1", "data/Availability" }) do dofile(root .. f .. ".lua") end
  local C = TwichUI.Adventure.Content
  return C, C.Instance(389)
end
local function Find(inst, id)
  local out = {}
  for _, r in ipairs(inst.loot) do if r[1] == id then out[#out + 1] = r end end
  return out
end
local function BossName(inst, row) return inst.bossByKey["389:" .. row[3]].name end

local _, before = Load(nil)
local keys = {}
for key, boss in pairs(before.bossByKey) do keys[key] = boss.name end

-- 14148 stays and gets a chance; 14150 moves to Bazzalan; 14145 is on a boss ForeverDB has nothing for; 999 is new
local C, inst = Load({ items = { [14148] = { "Cavedweller Bracers", 2 }, [14150] = { "Robe of Evocation", 2 }, [999] = { "New Ring", 3 } },
  instances = { { id = 389, trash = {}, trashAlso = {}, bosses = {
    { "Taragaman the Hungerer", 0, { { 14148, 40, 50 }, { 999, 5, 0 } }, {} },
    { "Bazzalan", 0, { 14150 }, {} },
    { "Jergosh the Invoker", 0, {}, { 14151 } },
    { "A New Boss", 0, { 999 }, {} } } } } })
local bracers = Find(inst, 14148)
assert(#bracers == 1 and bracers[1].provenance == "foreverdb" and bracers[1].chance == 40 and bracers[1].kills == 50)
local robe = Find(inst, 14150)
assert(#robe == 1 and BossName(inst, robe[1]) == "Bazzalan", "moved to where ForeverDB has it")
assert(#Find(inst, 14149) == 0, "a drop ForeverDB does not list for a boss it has loot for is left out")
assert(C.Unlisted(14149).name == "Subterranean Cape" and C.Unlisted(14149).source.bossName, "remembered for the wishlist")
assert(not C.Unlisted(14148))
assert(#Find(inst, 14151) == 1, "named by id only: kept")
assert(#Find(inst, 999) == 2, "one row for each boss that drops it")
local classic
for _, r in ipairs(Find(inst, 999)) do if r.chance == 5 then classic = r end end
assert(classic and classic.provenance == "foreverdbclassic")
for key, name in pairs(keys) do assert(inst.bossByKey[key].name == name, "saved boss keys keep their boss: " .. key) end
assert(#inst.bosses == #before.bosses + 1)
print("adventure foreverdb: OK")
