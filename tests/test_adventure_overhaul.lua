-- Adventure Center overhaul: the reference data merge (data/*.lua), recommendations for a brand-new character, the
-- suggested readiness profile and its unknown handling, global search, and Loot Index filters that work from the
-- reference before the client has loaded an item. Logic only; the simulator scenario covers the pages.
dofile(TESTS .. "harness.lua")
local c = MakeClient("Moofasa", { "!!!TwichUI" })
local NOW = 1765000000
c.time = function(t) if type(t) == "table" then return os.time(t) end return NOW end
c.GetTime = function() return 100 end
c.issecretvalue = function(v) return type(v) == "table" and v.secret == true end
local LEVEL, CLASS, SIDE = 20, "DRUID", "Horde"
c.UnitLevel = function() return LEVEL end
c.UnitClass = function() return "Druid", CLASS end
c.UnitFactionGroup = function() return SIDE, SIDE end
c.UnitRace = function() return "Tauren", "Tauren" end
c.GetInstanceInfo = function() return "Mulgore", "none", 0, "", 0, 0, false, 0 end
c.C_Item = { GetItemInfo = function() return nil end, GetItemInfoInstant = function() return nil end, RequestLoadItemDataByID = function() end,
    GetItemCount = function(id) return c.BAGS[id] or 0 end }
c.BAGS = {}
c.C_QuestLog = { GetNumQuestLogEntries = function() return 0 end, GetInfo = function() return nil end, IsQuestFlaggedCompleted = function() return false end }
c.C_Reputation = { GetFactionDataByID = function() return nil end }
c.GetInventoryItemDurability = function() return 100, 100 end
c.C_Container = { GetContainerNumSlots = function() return 16 end, GetContainerNumFreeSlots = function() return 10 end, GetContainerItemInfo = function() return nil end }
for _, f in ipairs({ "Store", "Ids", "Content", "data/Dungeons1", "data/Dungeons2", "data/Raids", "data/Factions", "data/Supplies",
    "Items", "Loot", "Runs", "Players", "Readiness", "Recommend", "Search" }) do
    local chunk = assert(loadfile(ROOT .. "adventure/" .. f .. ".lua")); setfenv(chunk, c); chunk()
end
local A = c.TwichUI.Adventure
A.Store.Load()
local C, Rc, Y, L, S = A.Content, A.Recommend, A.Readiness, A.Loot, A.Search

-- Reference merge: added raids, notes, quests, loot slots; every reference boss name matches a listed boss.
assert(C.Instance(469) and C.Instance(469).name == "Blackwing Lair", "Blackwing Lair added from the reference")
assert(C.Instance(533) and #C.Instance(533).bosses >= 10, "Naxxramas added with its bosses")
local rfc = C.Instance(389)
assert(rfc.summary and rfc.zone and rfc.entrance, "instance description merged")
assert(rfc.bosses[1].note, "boss notes merged")
assert(#C.Quests() > 50, "reference quests listed")
for id, ref in pairs(A.Reference.instances) do
    local inst = C.Instance(id)
    assert(inst, "reference instance " .. id .. " is listed")
    for name in pairs(ref.bosses or {}) do assert(C.Boss(inst, name), "boss " .. name .. " matches " .. inst.name) end
end
local hand = C.Item(11815)
assert(hand and hand.sources[1].boss == nil, "Hand of Justice is a Blackrock Depths drop from any enemy, not one boss")
assert(C.Instance(309).summary == nil, "nothing is invented for Ancient Zul'Gurub (Forever-only)")

-- A brand-new level 20 Horde druid gets suggestions, each with a checkable reason, and never one with no value.
local top = Rc.Top(4)
assert(#top >= 3, "a new character gets suggestions")
for _, e in ipairs(top) do
    assert(#e.reasons > 0 and (e.fits or e.wish > 0 or e.quests or #e.rep > 0), "each suggestion has evidence")
end
local wc = Rc.For(C.Instance(43))
assert(wc.fits == "in" and wc.reasons[1]:find("Suits level 20", 1, true), "level fit is stated")
local dm = Rc.For(C.Instance(36))
assert(dm.farSide, "Deadmines favours the Alliance for a Horde character")
assert(Rc.For(C.Instance(36)).score < wc.score, "the other side's dungeon ranks lower")
LEVEL = 60
local saved = Rc.Top(10)
for _, e in ipairs(saved) do assert(e.instance.levels[2] >= 58 or e.wish > 0 or e.quests, "level 60 sees endgame first: " .. e.instance.name .. " " .. table.concat(e.reasons, ";")) end
LEVEL = 20

-- Suggested readiness: built for the level and class without setup; a count the client can give is never unknown,
-- items short in the bags are not ready, and an unreadable count never counts as passed.
local _, profile, suggested = Y.Current()
assert(suggested and #profile.items >= 3, "suggested profile without setup")
local hasSeed = false
for _, it in ipairs(profile.items) do assert(it.item ~= 13446, "no level 45 potion for level 20"); if it.item == 17034 then hasSeed = true end end
assert(hasSeed, "a level 20 druid carries Maple Seeds for Rebirth")
local e = Y.Evaluate(profile)
assert(e.unknown == 0 and e.percent and e.percent < 100, "empty bags: not ready, and not unknown")
c.C_Item.GetItemCount = function() return nil end
e = Y.Evaluate(profile)
assert(e.unknown > 0 and e.met <= e.required - e.unknownRequired, "unreadable counts are unknown and never ready")
c.C_Item.GetItemCount = function(id) return c.BAGS[id] or 0 end
for _, it in ipairs(profile.items) do c.BAGS[it.item] = it.count end
e = Y.Evaluate(profile)
assert(e.percent == 100, "everything in the bags: ready")
assert(Y.Suggest(C.Instance(409), 60, "MAGE").durability == 80, "raid suggestions ask for full repairs")
local id = Y.KeepSuggestion(profile)
assert(id and select(3, Y.Current()) == false, "keeping the suggestion makes it the active profile")

-- Global search: instances, bosses, items and quests; prefix matches first.
local r = S.Find("ragef")
assert(r[1] and r[1].kind == "instance" and r[1].instance.id == 389, "instance by prefix")
assert(S.Find("Bazzalan")[1].kind == "boss", "boss by name")
local found = false
for _, x in ipairs(S.Find("Hand of Justice")) do if x.kind == "item" then found = true end end
assert(found, "item by name")
assert(#S.Find("a") == 0, "one letter does not search")
local page, arg = S.Target(S.Find("Bazzalan")[1])
assert(page == "journal" and arg.tab == "bosses" and arg.boss == "389:4", "a boss result opens its Bosses tab")

-- Loot Index filters work from the reference before the client answers (no item data loaded here).
assert(#L.Search({}) > 300, "the default index is populated")
local necks = L.Search({ slot = "Neck" })
assert(#necks > 3, "slot filter from reference slots")
for _, row in ipairs(L.Search({ armor = "Plate", usable = "DRUID" })) do error("druids cannot wear plate: " .. row.item) end
assert(#L.Search({ armor = "Plate" }) > 0, "plate rows exist")
local bossRows = L.Search({ instance = 230, boss = "230:12" })
for _, row in ipairs(bossRows) do assert(row.boss == "230:12") end
assert(#L.Search({ kind = "quest" }) > 0, "quest rewards are a source")
print("adventure overhaul: OK")
