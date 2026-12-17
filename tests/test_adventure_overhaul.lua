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
for _, f in ipairs({ "Store", "Ids", "Content", "data/Dungeons1", "data/Dungeons2", "data/Raids", "data/Forever", "data/Availability", "data/ForeverCatalog", "data/Factions", "data/Supplies",
    "data/QuestPlanning", "Items", "Loot", "Runs", "Players", "Readiness", "Recommend", "Search", "UI" }) do
    local chunk = assert(loadfile(ROOT .. "adventure/" .. f .. ".lua")); setfenv(chunk, c); chunk()
end
local A = c.TwichUI.Adventure
A.Store.Load()
local C, Rc, Y, L, S = A.Content, A.Recommend, A.Readiness, A.Loot, A.Search

local ReadinessState = A.UI.ReadinessState
assert(ReadinessState({ unknown = 0 }) == "Nothing required")
assert(ReadinessState({ unknown = 2, unknownRequired = 2 }) == "Checks unavailable")
assert(ReadinessState({ unknown = 1, unknownRequired = 0 }) == "Nothing required")
assert(ReadinessState({ percent = 67, unknown = 1, unknownRequired = 1, met = 2, required = 4 }) == "Preparation needed")
assert(ReadinessState({ percent = 100, unknown = 1, unknownRequired = 1, met = 2, required = 3 }) == "Checks pending")
assert(select(3, ReadinessState({ percent = 100, unknownRequired = 1, met = 2, required = 3 })) == nil)
assert(select(3, ReadinessState({ percent = 67, unknownRequired = 1, met = 2, required = 4 })) == nil)
local state, _, score = ReadinessState({ percent = 100, unknown = 1, met = 3, required = 3 })
assert(state == "Ready" and score == 100, "an unreadable optional check does not hide the overall required score")
assert(select(3, ReadinessState({ percent = 67, met = 2, required = 3 })) == 67)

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
assert(C.Instance(3052).size == 10 and C.Instance(2981).size == 20, "live raid sizes come from Forever")
assert(C.Instance(409).raidReference and not C.Instance(249).raidReference, "preserve access to legacy raid references")
for _, e in ipairs(Rc.Top()) do assert(not e.instance.raidReference, "the itinerary excludes reference-only raids") end
local ruins = C.ForInstance(2999)
assert(ruins and ruins.factsVerified and ruins.levels[1] == 15 and ruins.side == "Horde")
local knownBoss = C.Boss(ruins, "Rath'mael")
assert(knownBoss and knownBoss.provenance == "forever")
local _, required, total, observed = A.Runs.Progress({ content = ruins.id, kills = { [knownBoss.key] = true } })
assert(total > 0 and required == 0 and observed == 1, "published encounters can track kills without inventing a clear rule")
assert(Rc.ForActivity({ mapID = 229, name = "Upper Blackrock Spire" }).id == 1229, "an explicit wing wins over the shared map ID")
LEVEL = 14
local route = Rc.Journey(3)
assert(route[1].instance.id == 389 and route[2].instance.id == 2999 and route[2].upcoming and route[3].instance.id == 43,
    "level 14 Horde itinerary distinguishes current Ragefire from upcoming Ruins and Wailing Caverns")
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
do
    local readItem = c.C_Item.GetItemInfo
    local item = profile.items[1].item
    c.C_Item.GetItemInfo = function(id) if id == item then return "Different Client Item" end end
    local mismatch = Y.Evaluate(profile)
    assert(mismatch.rows[1].unconfirmed and mismatch.rows[1].status == "unknown" and #mismatch.shop == 0,
        "a conflicting item ID is never counted ready or sent to shopping")
    c.C_Item.GetItemInfo = readItem
    A.Items.Reset()
end
assert(Y.Suggest(C.Instance(249), 60, "MAGE").durability == 80, "raid suggestions ask for full repairs")
local id = Y.KeepSuggestion(profile)
assert(id and select(3, Y.Current()) == false, "keeping the suggestion makes it the active profile")
local raidID = assert(Y.AddTemplate(2))
local _, _, raidPreview = Y.Current(C.Instance(249))
assert(raidPreview == false and Y.Active() == id, "an instance profile can be previewed without changing the explicit selection")
assert(Y.Current(C.Instance(249)) == raidID, "preparation uses the matching saved profile for a contextual preview")
local oldUnitName = c.UnitName
c.UnitName = function(unit) if unit == "player" then return "Leveling Alt" end return oldUnitName(unit) end
LEVEL = 14
local automaticID, automatic, isAutomatic = Y.Current()
assert(not automaticID and isAutomatic and automatic.activity == "dungeon", "account profiles do not become active on another character")
for _, item in ipairs(automatic.items) do assert(item.item ~= 13446 and item.item ~= 13457 and item.item ~= 13452) end
do
    local function Includes(suggestion, item)
        for _, entry in ipairs(suggestion.items) do if entry.item == item then return true end end
        return false
    end
    assert(not Includes(automatic, 2581), "level alone does not establish a First Aid rank")
    local priorSkill, priorAmmo, priorUses, priorInv = c.C_SkillInfo, c.TwichUI.ReminderAmmo, c.UnitUsesAmmo, c.GetInventoryItemID
    local priorInstant = c.C_Item.GetItemInfoInstant
    c.C_SkillInfo = { GetSkillLineInfoByID = function(id) if id == 129 then return { rank = 25 } end end }
    c.TwichUI.ReminderAmmo = { RANGED_SLOT = 18, NeedsFor = function(class, sub) if class == 2 and sub == 3 then return "bullet" end end }
    c.UnitUsesAmmo = function() return true end
    c.GetInventoryItemID = function(_, slot) if slot == 18 then return 2509 end end
    c.C_Item.GetItemInfoInstant = function(item) if item == 2509 then return item, nil, nil, "INVTYPE_RANGEDRIGHT", nil, 2, 3 end end
    local hunter = Y.Suggest(nil, 14, "HUNTER")
    assert(Includes(hunter, 2519) and not Includes(hunter, 2515), "a gun receives shot rather than arrows")
    assert(Includes(hunter, 2581) and not Includes(hunter, 3530), "the bandage tier follows the character's actual skill")
    c.C_SkillInfo, c.TwichUI.ReminderAmmo, c.UnitUsesAmmo, c.GetInventoryItemID = priorSkill, priorAmmo, priorUses, priorInv
    c.C_Item.GetItemInfoInstant = priorInstant
end
assert(Y.SetActive(raidID) and Y.Current() == raidID, "an explicitly selected raid profile stays selected below raid level")
local _, dungeonPreview = Y.Current(C.Instance(389))
assert(dungeonPreview.instance == 389 and Y.Active() == raidID, "an early dungeon preview leaves the explicit raid profile selected")
assert(Y.SetActive(nil) and select(3, Y.Current()), "the player can return to automatic recommendations")
c.UnitName, LEVEL = oldUnitName, 20

-- The optional broker uses the same character profile, publishes the resize-ready texture and opens Readiness.
do
    for _, name in ipairs({ "UI", "TrackerLayout", "Broker" }) do
        local chunk = assert(loadfile(ROOT .. "adventure/" .. name .. ".lua")); setfenv(chunk, c); chunk()
    end
    A.Broker.Refresh()
    assert(not A.Broker.Exists(), "broker registration waits for the optional library")
    local libStub, toggle, active = c.LibStub, A.Toggle, A.active
    local feeds, destination = {}, nil
    c.LibStub = { GetLibrary = function(_, name, silent)
        assert(name == "LibDataBroker-1.1" and silent)
        return { NewDataObject = function(_, label, data)
            assert(not feeds[label] and (label == "TwichUI Readiness" or label == "TwichUI Dungeon Tracker"))
            feeds[label] = data
            return data
        end }
    end }
    A.Toggle = function(id) destination = id end
    A.active = true
    A.Broker.Refresh(); A.Broker.Refresh()
    local feed = assert(feeds["TwichUI Readiness"])
    assert(feeds["TwichUI Dungeon Tracker"].hidden, "Tracker registers independently and starts hidden outside a run")
    assert(feed.icon:find([[media\adventure\broker-readiness.tga]], 1, true))
    assert(feed.text:find("%d+%% ready"), "broker shows the same readiness result")
    local lines = {}
    local tip = { AddLine = function(_, line) lines[#lines + 1] = line end, AddDoubleLine = function(_, line) lines[#lines + 1] = line end }
    feed.OnTooltipShow(tip)
    assert(lines[1] == "Adventure Readiness" and lines[2] == profile.name, "tooltip identifies the selected profile")
    feed.OnClick()
    assert(destination == "readiness", "broker click uses the readiness route")
    c.LibStub, A.Toggle, A.active = libStub, toggle, active
end

-- Global search: instances, bosses, items and quests; prefix matches first.
local browseItem = A.Items.Browse
A.Items.Browse = function() error("global name search must not hydrate item metadata") end
local r = S.Find("ragef")
assert(r[1] and r[1].kind == "instance" and r[1].instance.id == 389, "instance by prefix")
assert(S.Find("Bazzalan")[1].kind == "boss", "boss by name")
local found = false
for _, x in ipairs(S.Find("Hand of Justice")) do if x.kind == "item" then found = true end end
assert(found, "item by name")
assert(#S.Find("a") == 0, "one letter does not search")
local page, arg = S.Target(S.Find("Bazzalan")[1])
assert(page == "journal" and arg.tab == "bosses" and arg.boss == "389:4", "a boss result opens its Bosses tab")
page, arg = S.Target(S.Find("Testing an Enemy's Strength")[1])
assert(page == "journal" and arg.tab == "quests" and arg.quest == "Testing an Enemy's Strength", "the selected quest travels into the journal")
for _, result in ipairs(S.Find("Hand of Justice")) do
    if result.kind == "item" then
        page, arg = S.Target(result)
        assert(page == "loot" and arg.item == 11815 and arg.reset, "global search opens the exact item ID")
    end
end
local getItemInfo = c.C_Item.GetItemInfo
c.C_Item.GetItemInfo = function(id) if id == 11815 then return "Resolved Client Item" end end
assert(A.Items.Get(11815).name == "Resolved Client Item")
local resolved = S.Find("Resolved Client Item")[1]
assert(resolved and resolved.item == 11815, "search still uses a resolved client name when one is known")
c.C_Item.GetItemInfo, A.Items.Browse = getItemInfo, browseItem
A.Items.Reset()

-- Loot Index filters work from the reference before the client answers (no item data loaded here).
assert(#L.Search({}) > 220, "the legacy test catalog lists a substantial set of live sources")
local necks = L.Search({ slot = "Neck" })
assert(#necks > 3, "slot filter from reference slots")
for _, row in ipairs(L.Search({ armor = "Plate", usable = "DRUID" })) do error("druids cannot wear plate: " .. row.item) end
assert(#L.Search({ armor = "Plate" }) > 0, "plate rows exist")
local bossRows = L.Search({ instance = 230, boss = "230:12" })
for _, row in ipairs(bossRows) do assert(row.boss == "230:12") end
assert(#L.Search({ kind = "quest" }) > 0, "quest rewards are a source")

-- The current-level browse entry is faction and item-level aware. Full catalogue lookup still finds
-- selected items and includes sources outside the character's current level range.
assert(L.AroundLevel({ instance = 389, info = { state = "ready", minLevel = 13 } }, 14, "Horde"))
assert(select(2, L.AroundLevel({ instance = 389 }, 14, "Horde")) < select(2, L.AroundLevel({ instance = 43 }, 14, "Horde")),
    "a dungeon for the current level sorts ahead of upcoming content")
assert(not L.AroundLevel({ instance = 389, info = { state = "ready", minLevel = 20 } }, 14, "Horde"))
assert(not L.AroundLevel({ instance = 36 }, 14, "Horde"))
assert(not L.AroundLevel({ instance = 409 }, 14, "Horde"))
assert(not L.AroundLevel({ instance = 409, provenance = "inherited" }, 60, "Horde"), "reference-only raids do not rank as current loot opportunities")
assert(L.AroundLevel({ instance = 409, provenance = "observed" }, 60, "Horde"), "eligible observed loot supplies its own evidence")
local selected = L.Search({ item = 11815 })
assert(#selected > 0 and selected[1].item == 11815)
for _, row in ipairs(selected) do assert(row.item == 11815) end
L.ObserveDrop(389, 11815)
local stillReference, newlyObserved = false, false
for _, row in ipairs(L.Search({ item = 11815 })) do
    if row.instance == 230 and row.provenance == "inherited" then stillReference = true end
    if row.instance == 389 and row.provenance == "observed" then newlyObserved = true end
end
assert(stillReference and newlyObserved, "an observed drop at another instance adds a distinct source")

-- Cached native answers are checked against each later source claim. Strict upgrades require
-- readable native equip requirements, an eligible level and a comparison against worn gear.
local It = A.Items
It.Reset()
c.C_Item.GetItemInfo = function(id)
    return "Native Ring", "item:" .. id, 3, 19, 14, "Armor", "Miscellaneous", 1, "INVTYPE_FINGER", 100, 1, 4, 0
end
local native = It.Get(99001)
assert(native.state == "ready" and It.Get(99001, "Wrong Ring").state == "mismatch")
assert(It.Get(99001, "Native Ring") == native and It.Get(99001).state == "ready")
local nativeLines = { { leftText = "Native Ring" } }
c.C_TooltipInfo = { GetHyperlink = function() return { lines = nativeLines } end }
local redLines, judges = 0, 0
c.TwichUI.GearData = { RedLines = function(lines) assert(lines == nativeLines); return redLines end }
c.TwichUI.GearEval = { SlotsFor = function(loc) return loc == "INVTYPE_FINGER" and { 11, 12 } or nil end }
c.TwichUI.GearHints = { Judge = function(link, lines)
    assert(link == "item:99001" and lines == nativeLines)
    judges = judges + 1
    return { result = { verdict = "likely" } }
end }
local matched = { item = 99001, info = native }
assert(L.Upgrade(matched, 14, "DRUID").result.verdict == "likely" and judges == 1)
assert(not L.Upgrade(matched, 13, "DRUID"), "a future item is not an upgrade for the current character")
assert(not L.Upgrade({ item = 99001, info = It.Get(99001, "Wrong Ring") }, 14, "DRUID"), "mismatches cannot be recommended")
redLines = 1
assert(not L.Upgrade(matched, 14, "DRUID"), "a red tooltip requirement prevents a gear recommendation")
c.C_TooltipInfo.GetHyperlink = function() return nil end
assert(not L.Upgrade(matched, 14, "DRUID"), "an unreadable item tooltip keeps a recommendation unverified")
assert(judges == 1, "only eligible gear reaches the shared comparer")
-- A wider native listing range never changes the shared Adventure Center guidance.
local function LoadExtra(file)
    local chunk = assert(loadfile(ROOT .. file .. ".lua")); setfenv(chunk, c); chunk()
end
A.Window = { Register = function() end }
c.TwichUI.GroupFinder = { GetActivities = function()
    return { { id = 105, name = "Ruins of Lordaeron", mapID = 2999, minLevel = 15, maxLevel = 22 },
        { id = 106, name = "Unlisted native activity", minLevel = 10, maxLevel = 30 } }
end }
LoadExtra("adventure/Finder")
LoadExtra("groupfinder/Window")
LoadExtra("adventure/QuestGraph")
LoadExtra("adventure/Journal")
local _, fit, rank, native = A.GroupLevelFit({ activities = { 105 } }, 21)
assert(fit:find("15–20", 1, true) and rank == 3 and not native)
_, fit, rank, native = A.GroupLevelFit({ activities = { 106 } }, 21)
assert(fit:find("10–30", 1, true) and rank == 1 and native)
local countText = c.TwichUI.GroupFinder.Window.ResultCountText
assert(countText(0, false, "idle", true, false, false) == "")
assert(countText(0, false, "searching", true, false, false) == "")
assert(countText(0, false, "ready", false, false, true) == "0 matching groups")
assert(countText(1, false, "ready", false, false, true) == "1 matching group")
assert(countText(2, true, "searching", false, false, true) == "2 previous players")

-- Exact quest IDs use native objectives without confirming the rest of the Classic guide.
c.C_QuestLog.GetNumQuestLogEntries = function() return 1 end
c.C_QuestLog.GetInfo = function() return { questID = 5723, title = "Testing an Enemy's Strength" } end
c.C_QuestLog.IsComplete = function() return false end
c.C_QuestLog.GetQuestObjectives = function(id) return id == 5723 and { { text = "Troggs slain: 2/8" } } end
Rc.Invalidate("quests")
local quests = A.Journal.QuestRows(rfc)
assert(quests[1].goal == "Troggs slain: 2/8" and quests[1].goalCurrent and quests[1].start and quests[1].turnIn)
assert(quests[1].provenance == "foreverreference" and quests[1].supplemental,
    "native objectives keep the independent Forever guide provenance and the reviewed planning details")
local questLog = {
    { questID = 5723, title = "Testing an Enemy's Strength" },
    { questID = 5722, title = "Searching for the Lost Satchel" },
}
c.C_QuestLog.GetNumQuestLogEntries = function() return #questLog end
c.C_QuestLog.GetInfo = function(index) return questLog[index] end
c.C_QuestLog.IsComplete = function(id) return id == 5722 end
Rc.Invalidate("quests")
local agenda = Rc.QuestAgenda(14, "Horde")
assert(agenda[1].id == 5722 and agenda[1].rank == 1 and agenda[2].id == 5723 and agenda[2].rank == 2)
assert(Rc.QuestAgenda(14, "Horde") == agenda, "the dashboard and Progression reuse the same ranked agenda")
for i = 3, #agenda do assert(agenda[i].id ~= 5722 and agenda[i].id ~= 5723, "the customer's log takes priority over the guide") end
questLog = {}
Rc.Invalidate("quests")
for _, entry in ipairs(Rc.QuestAgenda(14, "Alliance")) do
    assert(entry.quest and entry.quest.side ~= "Horde" and entry.rank >= 3, "no inferred Alliance pickup or Horde-only guide entry")
end

-- Replacing a supply is explicit, preserves the quantity and cannot introduce duplicates.
local itemInfo = It.Get
It.Get = function(id, expected)
    if id == 858 then return { state = "ready", name = "Lesser Healing Potion", minLevel = 3 } end
    if id == 118 then return { state = "mismatch", name = "Wrong name" } end
    return itemInfo(id, expected)
end
local options = Y.Alternatives(929, 14)
assert(#options == 1 and options[1].item == 858 and #Y.Alternatives(929, 2) == 0)
local supplyProfile = assert(Y.Save(nil, { name = "Test substitutions", items = {
    { item = 929, count = 3, need = true }, { item = 4541, count = 4, need = false } } }))
assert(Y.ReplaceSupply(supplyProfile, 929, 858))
local savedSupplies = A.Store.DB().profiles[supplyProfile].items
assert(savedSupplies[1].item == 858 and savedSupplies[1].count == 3 and savedSupplies[1].need)
assert(not Y.ReplaceSupply(supplyProfile, 858, 4541))
local shopping = Y.Evaluate(A.Store.DB().profiles[supplyProfile])
assert(shopping.shoppingRequired == 1 and shopping.shoppingOptional == 1 and shopping.shop[1].need)
It.Get = itemInfo
-- Cached live identity and observed evidence must never turn a conflicting Classic item into a confirmed source.
It.Get = function(id, expected)
    if id == 14148 then
        local state = expected and expected ~= "Crystalline Cuffs" and "mismatch" or "ready"
        return { state = state, name = "Crystalline Cuffs" }
    end
    return itemInfo(id, expected)
end
local boss = C.Boss(rfc, "Taragaman the Hungerer")
local reference = L.Search({ item = 14148, text = "Cavedweller Bracers" })
assert(#reference == 0, "the obsolete Classic name is absent from the Forever catalog")
local matches = L.Search({ item = 14148, text = "Crystalline Cuffs" })
assert(#matches == 1 and matches[1].provenance == "foreverreference" and matches[1].info.state == "ready",
    "matching an item identity does not confirm an encounter drop")
L.ObserveDrop(389, 14148, boss.key)
matches = L.Search({ item = 14148, text = "Crystalline Cuffs" })
assert(#matches == 1 and matches[1].provenance == "observed" and matches[1].boss == boss.key
    and matches[1].info.name == "Crystalline Cuffs", "matching observed evidence confirms the exact drop without a duplicate row")
It.Get = itemInfo
assert(#L.Search({ faction = 609, kind = "reputation" }) >= 2)
for _, row in ipairs(L.Search({ faction = 609, kind = "reputation" })) do assert(row.faction == 609) end

print("adventure overhaul: OK")
