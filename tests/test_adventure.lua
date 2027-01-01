-- Adventure Center (adventure/): run identity and resume, encounter de-duplication, resets, delayed item data, the
-- wishlist reaching Group Finder rows and the tracker, money attribution, private ratings and name matching, bank
-- freshness and deficits, unsupported APIs, saved-data versions, and the disabled path. Logic only: frames are not
-- built here (the simulator scenario covers the window).
dofile(TESTS .. "harness.lua")
local c = MakeClient("Rich", { "!!!TwichUI" })

-- The client's clock and world, driven by the test.
local NOW = 1765000000
local clock = 100
c.time = function(t) if type(t) == "table" then return os.time(t) end return NOW end
c.GetTime = function() return clock end
local function Advance(seconds) NOW = NOW + seconds; clock = clock + seconds end
local where = { inside = false }
c.GetInstanceInfo = function()
    if not where.inside then return "Searing Gorge", "none", 0, "", 0, 0, false, 0 end
    return where.name, where.kind or "party", where.difficulty or 1, "", where.size or 5, 0, false, where.id
end
c.issecretvalue = function(v) return type(v) == "table" and v.secret == true end
c.UnitExists = function(u) return u == "player" or (GROUP ~= nil and c.GetUnitName(u) ~= "Rich" and c.GetUnitName(u) ~= nil) end
c.UnitIsUnit = function(a, b) return a == b end
c.UnitClass = function(u) return "Warrior", u == "player" and "WARRIOR" or "PRIEST" end
c.UnitLevel = function() return 55 end
c.UnitXP, c.UnitXPMax = function() return 1000 end, function() return 5000 end
local money = 10000
c.GetMoney = function() return money end
c.INSTANCE_RESET_SUCCESS = "%s has been reset."
c.LOOT_ITEM_SELF = "You receive loot: %s."
c.LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d."
c.LOOT_ITEM = "%s receives loot: %s."
c.LOOT_ITEM_MULTIPLE = "%s receives loot: %sx%d."
-- Items: the server answers only when a test says so.
local known = {}
local requested = {}
c.C_Item = {
    GetItemInfo = function(id) local k = known[id]; if k then return k.name, "|cff0070dd|Hitem:" .. id .. "::|h[" .. k.name .. "]|h|r", k.quality or 3, 60, 55, "Armor", k.subclass or "Plate", 1, k.loc or "INVTYPE_CHEST", 134400, 1000, 4, k.sub or 4 end end,
    GetItemInfoInstant = function(id) return id, "Armor", "Plate", "INVTYPE_CHEST", 134400, 4, 4 end,
    RequestLoadItemDataByID = function(id) requested[id] = true end,
    GetItemCount = function(id, bank) local bags = c.BAGS[id] or 0; return bags end,
}
c.BAGS = {}
-- Bank containers (tabbed bank: character tabs).
c.Enum = { BankType = { Character = 0 }, BagIndex = { Backpack = 0, Bag_4 = 4 } }
local bank = {}
c.C_Bank = { FetchPurchasedBankTabIDs = function() return { 6, 7 } end }
c.C_Container = {
    GetContainerNumSlots = function(bag) if bag >= 6 then return 4 end return 16 end,
    GetContainerItemInfo = function(bag, slot) local b = bank[bag]; local e = b and b[slot]; return e and { itemID = e[1], stackCount = e[2] } or nil end,
    GetContainerNumFreeSlots = function() return 0 end,
}
c.GetInventoryItemDurability = function(slot) if slot == 5 then return 30, 100 end if slot == 1 then return 90, 100 end end
-- Quests: one BRD quest in the log.
local quests = { { title = "Blackrock Depths", isHeader = true }, { title = "The Heart of the Mountain", questID = 4123 } }
c.C_QuestLog = {
    GetNumQuestLogEntries = function() return #quests end,
    GetInfo = function(i) return quests[i] end,
    IsComplete = function(id) return quests.done == id end,
    IsQuestFlaggedCompleted = function() return false end,
}
c.C_Reputation = { GetFactionDataByID = function() return { reaction = 4 } end }
-- Anything sent to other players would be a failure.
local sent = 0
c.C_ChatInfo.SendAddonMessage = function() sent = sent + 1 end
c.SendChatMessage = function() sent = sent + 1 end
local printed = {}
c.print = function(s) printed[#printed + 1] = tostring(s) end

for _, f in ipairs({ "Store", "Ids", "Content", "data/Availability", "Items", "Loot", "Runs", "Players", "Readiness", "Recommend", "Main" }) do
    local chunk = assert(loadfile(ROOT .. "adventure/" .. f .. ".lua")); setfenv(chunk, c); chunk()
end
c.LOADED["!!!TwichUI"] = true
c.FireEvent("ADDON_LOADED", "!!!TwichUI")
local R = c.TwichUI
local A = R.Adventure
local Store, Runs, Loot, Items, Players, Y, Rc = A.Store, A.Runs, A.Loot, A.Items, A.Players, A.Readiness, A.Recommend
assert(not R:Enabled("adventureCenter") and not A.active, "the Adventure Center is off by default")
R:SetEnabled("adventureCenter", true)   -- everything below covers it turned on
assert(A.active and A.ListenerCount() > 10, "listening while on")
assert(c.TwichUIAdventureDB.version == Store.VERSION and not Store.held)
for _, line in ipairs(printed) do assert(not line:find("Adventure"), "nothing printed at load: " .. line) end
local oldPortraitRevision = A.portraitRevision or 0
c.FireEvent("UNIT_PORTRAIT_UPDATE", "target")
assert((A.portraitRevision or 0) == oldPortraitRevision, "other unit updates leave the current portrait alone")
c.FireEvent("UNIT_MODEL_CHANGED", "player")
assert(A.portraitRevision == oldPortraitRevision + 1, "the player's updated appearance will refresh the native portrait")
FlushTimers()

local function Enter(id, name, reload)
    where.inside, where.id, where.name = true, id, name
    c.FireEvent("PLAYER_ENTERING_WORLD", false, reload == true)
    FlushTimers()
end
local function Leave()
    where.inside = false
    c.FireEvent("PLAYER_ENTERING_WORLD", false, false)
    FlushTimers()
end
local BRD = A.Content.Instance(230)
local function BossKey(name) return A.Content.Boss(BRD, name).key end

---------------------------------------------------------------------------
-- Run identity: entry, reload, re-entry, expiry
---------------------------------------------------------------------------
Enter(230, "Blackrock Depths")
local run = Runs.Current()
assert(run and run.instance == 230 and run.content == 230 and run.state == "active", "entering starts a run")
assert(run.quests and run.quests.total == 1, "the instance's quests are noted")
local id1 = run.id
Advance(20)
assert(Runs.Elapsed(run) == 0, "the clock waits for the first pull")
c.FireEvent("PLAYER_REGEN_DISABLED")
Advance(60); Enter(230, "Blackrock Depths", true)
assert(Runs.Current().id == id1 and Runs.Current().flags.resumed == "reload" and #c.TwichUIAdventureDB.runs == 1, "a reload resumes the same run")
Advance(30); Leave()
local pausedTime = Runs.Elapsed(run)
Advance(600)
assert(pausedTime == 90 and Runs.Elapsed(run) == pausedTime, "a paused run stops at the departure time")
Enter(230, "Blackrock Depths")
assert(Runs.Current().id == id1 and #c.TwichUIAdventureDB.runs == 1, "re-entry within the hour continues")
assert(Runs.Current().resumes == 1, "one resume counted per session")

---------------------------------------------------------------------------
-- Encounters: BOSS_KILL and ENCOUNTER_END are one kill; an optional boss is extra
---------------------------------------------------------------------------
c.FireEvent("BOSS_KILL", 227, "High Interrogator Gerstahn")
c.FireEvent("ENCOUNTER_END", 227, "High Interrogator Gerstahn", 1, 5, 1)
run = Runs.Current()
local key = BossKey("High Interrogator Gerstahn")
assert(run.kills[key] and run.kills[key].encounter == 227, "kill recorded under its boss with the encounter ID")
local n = 0 for _ in pairs(run.kills) do n = n + 1 end
assert(n == 1 and Runs.stats.duplicates == 1, "BOSS_KILL + ENCOUNTER_END dedupe")
c.FireEvent("ENCOUNTER_END", 228, "Lord Roccor", 1, 5, 0)
assert(run.wipes == 1 and not run.kills[BossKey("Lord Roccor")], "a wipe is not a kill")
c.FireEvent("BOSS_KILL", 9999, "Some Unlisted Elite")
local killed, required, total, extra = Runs.Progress(run)
assert(killed == 1 and extra == 1 and required > 1, "an unknown encounter counts as extra, never as progress")
assert(c.TwichUIAdventureDB.observed.encounters[227], "encounter ID observed for later matching")

---------------------------------------------------------------------------
-- Wishlist → recommendations, Group Finder rows and the tracker
---------------------------------------------------------------------------
local EMPEROR = 11684
assert(Loot.SetWished(EMPEROR, true) and Loot.IsWished(EMPEROR))
assert(Loot.WishedCount(230) == 1)
local top = Rc.Top(4)
assert(top[1] and top[1].instance.id == 230, "BRD is recommended")
local reasons = table.concat(top[1].reasons, "|")
assert(reasons:find("1 wishlist source listed", 1, true) and reasons:find("1 unfinished quest", 1, true), "each recommendation says why: " .. reasons)
local row = { activities = { 101 }, leader = "Stoneward Ironhide" }
local activities = { { id = 101, name = "Blackrock Depths" } }
assert(A.Badges(row, false, activities) == nil, "row badges are opt-in")
Store.Set("badgeWishlist", true)
local badge = A.Badges(row, false, activities)
assert(badge and badge.wish == "1" and badge.tip:find("wishlist"), "wishlist drop shown on a listing for its own dungeon")
assert(A.Badges({ activities = { 102 } }, false, { { id = 102, name = "Scholomance" } }) == nil, "no claim about another dungeon")
assert(Runs.WishRemaining(run) == 1, "the tracker counts the Emperor's drop as still possible")
c.FireEvent("BOSS_KILL", 0, "Emperor Dagran Thaurissan")
assert(Runs.WishRemaining(Runs.Current()) == 0, "and not after he dies")

---------------------------------------------------------------------------
-- Loot: the encounter's own loot event, then the chat line for the same item, count once
---------------------------------------------------------------------------
c.FireEvent("ENCOUNTER_LOOT_RECEIVED", 0, EMPEROR, "|Hitem:11684::|h[Ironfoe]|h", 1, "Rich", "WARRIOR")
c.FireEvent("CHAT_MSG_LOOT", "You receive loot: |cffa335ee|Hitem:11684::|h[Ironfoe]|h|r.")
run = Runs.Current()
assert(#run.loot == 1 and run.loot[1].self and run.loot[1].chat and run.loot[1].boss == BossKey("Emperor Dagran Thaurissan"), "one loot entry, attributed to the boss")
c.FireEvent("CHAT_MSG_LOOT", "Dawnmend Brightwater receives loot: |cff1eff00|Hitem:12345::|h[Thing]|h|rx2.")
assert(#run.loot == 2 and run.loot[2].who == "Dawnmend Brightwater" and run.loot[2].count == 2 and not run.loot[2].self)
assert(c.TwichUIAdventureDB.observed.drops[230][EMPEROR].n == 1, "drop observed for the Loot Index")

---------------------------------------------------------------------------
-- Money: loot counts; a vendor sale never does
---------------------------------------------------------------------------
c.FireEvent("LOOT_OPENED"); money = money + 2500; c.FireEvent("PLAYER_MONEY"); c.FireEvent("LOOT_CLOSED"); FlushTimers()
assert(run.gold == 2500, "looted money counted")
c.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 5); money = money + 90000; c.FireEvent("PLAYER_MONEY"); c.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 5)
assert(run.gold == 2500, "a merchant sale is not loot")
Advance(5); money = money + 300; c.FireEvent("PLAYER_MONEY")
assert(run.gold == 2500, "an unexplained increase is held")
c.FireEvent("CHAT_MSG_MONEY", "You loot 3 Silver")
assert(run.gold == 2800, "and counted when its loot line arrives")
c.FireEvent("PLAYER_DEAD")
assert(run.deaths == 1)

---------------------------------------------------------------------------
-- Party and late joins; ending by reset; the Player Journal
---------------------------------------------------------------------------
GROUP = { Rich = true, ["Dawnmend Brightwater"] = true }
c.FireEvent("GROUP_ROSTER_UPDATE"); FlushTimers(); RunLongTimers(2)
run = Runs.Current()
assert(#run.party == 1 and run.party[1].key == "Dawnmend Brightwater" and run.party[1].late, "a member who joined after a kill is marked late")
c.FireEvent("CHAT_MSG_SYSTEM", "Blackrock Depths has been reset.")
assert(Runs.Current() == nil and run.state == "partial" and run.endReason == "reset", "a reported reset ends the run")
local p = Players.Get("Dawnmend Brightwater")
assert(p and #p.runs == 1 and p.runs[1].id == run.id and p.rating == nil, "people you ran with are added, unrated")
assert(Players.Review("Dawnmend Brightwater", 4, { Reliable = true }, "Great heals"))
Store.Set("badgeRating", true)
badge = A.Badges({ activities = { 101 }, leader = "Dawnmend Brightwater" }, true, activities)
assert(badge.met == "4/5" and badge.tip:find("private rating 4/5", 1, true), "your rating on a listing by exact full name")
Players.Ensure({ key = "Dawnmend Stoutheart", name = "Dawnmend Stoutheart" })
badge = A.Badges({ activities = { 102 }, leader = "Dawnmend" }, true, { { id = 102, name = "Scholomance" } })
assert(badge and badge.met == "Name match?" and not badge.tip:find("4/5"), "a bare first name is never silently matched")
assert(Players.Lookup("Dawnmend Brightwater").how == "exact")
assert(Players.Lookup("Dawnmend").how == "ambiguous")
local conflict = { key = "Dawnmend Brightwater", guid = "another-guid", class = "WARRIOR" }
assert(p.guid and Players.Ensure(conflict) == nil and p.rating == 4 and p.class ~= conflict.class,
    "a current party member with a conflicting character ID never changes a private journal record")
assert(Players.Review("Dawnmend Brightwater", 9) == false, "ratings are 1-5")
assert(Players.Clear("Dawnmend Brightwater") and Players.Get("Dawnmend Brightwater").rating == nil and #Players.Get("Dawnmend Brightwater").runs == 1, "clear keeps the shared runs")
assert(Players.Forget("Dawnmend Stoutheart") and Players.Get("Dawnmend Stoutheart") == nil)
GROUP = nil

---------------------------------------------------------------------------
-- Rekill after the reset window: an inferred reset, never a duplicate boss
---------------------------------------------------------------------------
Enter(230, "Blackrock Depths")
local run2 = Runs.Current()
assert(run2.id ~= id1, "re-entry after a reset is a new run")
c.FireEvent("BOSS_KILL", 227, "High Interrogator Gerstahn")
Advance(Runs.REKILL + 5)
c.FireEvent("BOSS_KILL", 227, "High Interrogator Gerstahn")
local run3 = Runs.Current()
assert(run3.id ~= run2.id and run2.flags.inferredReset and run3.flags.afterInferredReset, "a boss killed twice means a reset: two runs")
local k3 = 0 for _ in pairs(run3.kills) do k3 = k3 + 1 end
assert(k3 == 1)

---------------------------------------------------------------------------
-- Expiry: an hour away ends the run
---------------------------------------------------------------------------
Leave(); Advance(Runs.RESUME + 10); c.FireEvent("ZONE_CHANGED_NEW_AREA"); FlushTimers()
assert(Runs.Current() == nil and run3.state == "partial" and run3.endReason == "expired")

---------------------------------------------------------------------------
-- Delayed item data and mismatches
---------------------------------------------------------------------------
local info = Items.Get(EMPEROR, "Ironfoe")
assert(info.state == "loading" and requested[EMPEROR], "unknown items load later")
known[EMPEROR] = { name = "Ironfoe", loc = "INVTYPE_WEAPONMAINHAND" }
c.FireEvent("GET_ITEM_INFO_RECEIVED", EMPEROR, true); FlushTimers()
assert(Items.Get(EMPEROR, "Ironfoe").state == "ready")
local MOG = 7723
Loot.SetWished(MOG, true)
known[MOG] = { name = "A Different Sword" }
assert(Items.Get(MOG, "Mograine's Might").state == "mismatch", "a different client name is a mismatch")
Loot.version = Loot.version + 1
assert(Loot.WishedCount(189) == 0, "a mismatched item never drives a recommendation")
local rows = Loot.Search({ text = "ironfoe" })
assert(#rows >= 1 and rows[1].item == EMPEROR, "search by name")
assert(#Loot.Search({ wished = true }) == 2)

---------------------------------------------------------------------------
-- Readiness: bags, an unread bank, a deficit, a withdrawal, a stale bank
---------------------------------------------------------------------------
local pid = assert(Y.AddTemplate(1))
local _, profile = Y.Active()
assert(profile.name == "Dungeon (60)")
c.BAGS[13446] = 2
local e = Y.Evaluate(profile)
local potion
for _, r in ipairs(e.rows) do if r.item == 13446 then potion = r end end
assert(potion.status == "unknown" and potion.bank == nil and potion.deficit == 3, "bank never read: unknown, never 'acquire'")
bank[6] = { { 13446, 2 }, { 14530, 20 } }
bank[7] = { { 13446, 1 } }
c.FireEvent("BANKFRAME_OPENED"); FlushTimers()
assert(A.Store.Char().bank and A.Store.Char().bank.items[13446] == 3, "bank read across tabs")
c.FireEvent("BANKFRAME_CLOSED")
e = Y.Evaluate(profile)
for _, r in ipairs(e.rows) do if r.item == 13446 then potion = r end end
assert(potion.status == "withdraw" and potion.withdraw == 3 and #e.withdraw >= 1, "the bank covers it: withdraw 3")
Y.SetItem(pid, 13446, 10)
_, profile = Y.Active()
e = Y.Evaluate(profile)
for _, r in ipairs(e.rows) do if r.item == 13446 then potion = r end end
assert(potion.status == "acquire" and potion.deficit == 5 and potion.withdraw == 3, "a true deficit after bags and bank")
local durability, bags
for _, ch in ipairs(e.checks) do if ch.id == "durability" then durability = ch elseif ch.id == "bags" then bags = ch end end
assert(durability and durability.ok == false and bags and bags.ok == false, "durability and bag space checked")
assert(not potion.bankStale)
Advance(Y.STALE + 60)
e = Y.Evaluate(profile)
for _, r in ipairs(e.rows) do if r.item == 13446 then potion = r end end
assert(potion.bankStale and potion.status == "acquire", "an old bank reading is marked stale, not hidden")
A.Store.Char().bank.partial = true
e = Y.Evaluate(profile)
for _, r in ipairs(e.rows) do if r.item == 13446 then potion = r end end
assert(potion.bank == 3 and potion.bankPartial and potion.status == "unknown" and potion.withdraw == 3,
    "an incomplete reading preserves seen stock without confirming the shortage")
assert(e.shop[1].upTo, "a possible purchase from incomplete bank data is an upper bound")
A.Store.Char().bank.partial = nil
assert(Y.Estimate(13446) == nil, "no Market: no price, no error")
assert(Y.SearchAuction(13446) == false, "the Auction House helper needs the AH open and acts only on a click")

---------------------------------------------------------------------------
-- Unsupported APIs: missing functions mean unknown, never an error or a guess
---------------------------------------------------------------------------
local saved = { c.C_QuestLog, c.C_Container, c.GetInventoryItemDurability, c.GetSavedInstanceInfo }
c.C_QuestLog, c.C_Container, c.GetInventoryItemDurability = nil, nil, nil
assert(Runs.QuestsUnder("Blackrock Depths") == nil)
assert(Y.FreeSlots() == nil and Y.Durability() == nil)
e = Y.Evaluate(profile)
for _, ch in ipairs(e.checks) do if ch.id == "durability" or ch.id == "bags" then assert(ch.unknown and not ch.ok) end end
c.FireEvent("UPDATE_INSTANCE_INFO")
c.C_QuestLog, c.C_Container, c.GetInventoryItemDurability = saved[1], saved[2], saved[3]
-- A secret loot line (chat lockdown) is ignored.
Enter(230, "Blackrock Depths")
local before = #Runs.Current().loot
c.FireEvent("CHAT_MSG_LOOT", { secret = true })
c.FireEvent("CHAT_MSG_SYSTEM", { secret = true })
assert(#Runs.Current().loot == before and Runs.Current().state == "active")

Enter(389, "Ragefire Chasm")
local cleared = assert(Runs.Current())
c.FireEvent("PLAYER_REGEN_DISABLED")
Advance(45)
for _, boss in ipairs(A.Content.Instance(389).bosses) do Runs.Kill(0, boss.name, "bosskill") end
assert(cleared.completedAt and cleared.state == "active", "the clear is recognized while the run stays open for loot")
Advance(10)
assert(Runs.Elapsed(cleared) == 45, "clear time stops at the last required boss")
assert(not Runs.Delete(cleared.id), "a cleared instance still being played cannot be deleted")
Leave(); Runs.OnReset("Ragefire Chasm")
assert(cleared.state == "complete" and Runs.History(nil, 1)[1] == cleared, "the finished clear is available in history")

-- A corpse run keeps the run: kills, deaths and clock survive, however long it takes or what the re-entry reports.
Enter(230, "Blackrock Depths")
Runs.OnReset("Blackrock Depths")
Leave(); Enter(230, "Blackrock Depths")
local corpse = assert(Runs.Current())
c.FireEvent("PLAYER_REGEN_DISABLED")
local dead = true
c.UnitIsDeadOrGhost = function() return dead end
c.FireEvent("PLAYER_DEAD"); Leave()
Runs.Kill(0, "High Interrogator Gerstahn", "bosskill")
assert(Runs.BossKill(corpse, A.Content.Boss(BRD, "High Interrogator Gerstahn")), "a boss the group kills while you run back is recorded")
Advance(Runs.RESUME + 60); corpse.difficulty = 1
dead = false; Enter(230, "Blackrock Depths")
assert(Runs.Current() == corpse and corpse.deaths == 1 and not corpse.fallen, "running back continues the same run")
assert(Runs.Elapsed(corpse) >= Runs.RESUME, "the clock counts the whole run from the pull")
c.UnitIsDeadOrGhost = nil
local member = assert(Players.Get("Dawnmend Brightwater"))
local n = #member.runs
member.runs[n + 1] = { id = cleared.id, t = cleared.started, seen = cleared.last }
local rating, note, tags = member.rating, member.note, member.tags
assert(Runs.Delete(cleared.id) and not Runs.ByID(cleared.id), "delete the exact finished run")
assert(#member.runs == n and member.rating == rating and member.note == note and member.tags == tags,
    "deletion removes shared history without erasing private reviews")
Enter(230, "Blackrock Depths")
local paused = assert(Runs.Current())
assert(not Runs.Delete(paused.id), "cannot delete an attached live run")
Leave()
assert(Runs.Delete(paused.id) and not Runs.Current(), "a paused run can be discarded after leaving")
Enter(230, "Blackrock Depths")

-- Keep protects a run from retention; Discard drops a run even while still inside, and none reopens until leaving.
local keeper = assert(Runs.Current())
assert(Runs.Keep(keeper.id, true) and keeper.kept, "keep marks the run")
Store.Prune(Store.DB(), keeper.started + 400 * 86400)
assert(Runs.ByID(keeper.id) == keeper, "a kept run survives retention")
assert(Runs.CanDiscard(keeper) and Runs.Discard(keeper.id), "discard works while still inside the instance")
assert(not Runs.ByID(keeper.id) and not Runs.Current(), "the discarded run is gone and nothing replaces it")
Runs.Check(); assert(not Runs.Current(), "no run reopens for the same visit")
Leave(); Enter(230, "Blackrock Depths")
assert(Runs.Current() and Runs.Current().id ~= keeper.id, "a later entry starts a new run")

---------------------------------------------------------------------------
-- Off: every listener goes, records stay, the Group Finder is untouched
---------------------------------------------------------------------------
R:SetEnabled("adventureCenter", false)
assert(not A.active and A.ListenerCount() == 0, "turning it off removes every listener")
local current = Runs.Current()
local kills = 0 for _ in pairs(current.kills) do kills = kills + 1 end
c.FireEvent("BOSS_KILL", 228, "Lord Roccor")
local after = 0 for _ in pairs(current.kills) do after = after + 1 end
assert(after == kills, "nothing recorded while off")
assert(Players.Get("Dawnmend Brightwater"), "records kept")
R:SetEnabled("adventureCenter", true)
assert(A.active)

---------------------------------------------------------------------------
-- Saved data: a newer save is held untouched; damaged records are dropped one by one; retention
---------------------------------------------------------------------------
local newer = { version = Store.VERSION + 1, runs = { "keep me" } }
c.TwichUIAdventureDB = newer
Store.db = nil; Store.held = false
local db = Store.Load()
assert(Store.held and db ~= newer and newer.runs[1] == "keep me" and newer.version == Store.VERSION + 1, "a newer save is never rewritten")
c.TwichUIAdventureDB = { version = 1, runs = { { id = 1, instance = 230, started = NOW, char = "Rich - Forever", state = "partial" }, "junk", { id = "x" } },
    players = { ["Bad"] = "junk", ["Good Name"] = { name = "Good Name", rating = 11, tags = { Reliable = true, ["x|y"] = true } } },
    wishlist = { [5] = { t = 1 }, bad = { t = 1 } } }
Store.db = nil; Store.held = false
db = Store.Load()
assert(not Store.held and #db.runs == 1 and db.players.Bad == nil and db.players["Good Name"].rating == nil, "damaged records dropped one by one")
assert(db.players["Good Name"].tags.Reliable and not db.players["Good Name"].tags["x|y"])
assert(db.wishlist[5] and db.wishlist.bad == nil)
for i = 1, Store.LIMITS.runs + 20 do db.runs[#db.runs + 1] = { id = 100 + i, instance = 230, started = NOW, last = NOW, char = "x", state = "partial", kills = {}, loot = {}, party = {} } end
db.runs[#db.runs + 1] = { id = 9999, instance = 230, started = NOW - 500 * 86400, last = NOW - 500 * 86400, char = "x", state = "partial", kills = {}, loot = {}, party = {} }
Store.Prune(db, NOW)
assert(#db.runs == Store.LIMITS.runs, "retention caps run history")
for _, r in ipairs(db.runs) do assert(r.id ~= 9999, "old runs age out") end

assert(sent == 0, "nothing is ever sent to other players")
for _, line in ipairs(printed) do assert(not line:find("ERROR"), line) end
print("adventure: OK")
