-- Adventure Center: the real window, pages, tracker and summary card, with synthetic Forever data. The full path:
-- wishlist a drop -> see it on a Group Finder listing and a boss medallion -> track the kill -> review the run and rate a
-- teammate -> see the rating on a later listing. Instance, roster, loot and listing data are synthetic; no server query,
-- secure action, taint or reload persistence is tested here.
local R, params = TwichUI, SIMLAB_PARAMS or {}
local A = assert(R.Adventure, "Adventure Center loaded")
local GF = assert(R.GroupFinder, "Group Finder loaded")
A_Admin.SetManualClock(GetTime())
Lab.Solo()
R:SetEnabled("guildLocations", false)
local pose = params.pose or "overview"
local function Event(event, ...) A_Admin.FireEvent(event, ...); Lab.Settle(.15) end

-- Synthetic Group Finder: two dungeons, three listings.
local activities = {
    [101] = { fullName = "Blackrock Depths", shortName = "Blackrock Depths", categoryID = 2, maxNumPlayers = 5, useDungeonRoleExpectations = true, minLevelSuggestion = 52, maxLevelSuggestion = 60, mapID = 1584 },
    [102] = { fullName = "Scholomance", shortName = "Scholomance", categoryID = 2, maxNumPlayers = 5, useDungeonRoleExpectations = true, minLevelSuggestion = 58, maxLevelSuggestion = 60, mapID = 2057 },
}
local function Member(name, class, role) return { name = name, level = 60, areaName = "Searing Gorge", className = class, classFilename = class:upper(), assignedRole = role,
    lfgRoles = { tank = role == "TANK", healer = role == "HEALER", dps = role == "DAMAGER" }, isLeader = false } end
local results = {
    [1] = { members = { Member("Stoneward Ironhide", "Warrior", "TANK"), Member("Rookblade Vessmark", "Rogue", "DAMAGER") }, acts = { 101 }, open = { 0, 1, 2 } },
    [2] = { members = { Member("Ashfen Greymantle", "Warrior", "TANK"), Member("Frostfern Hale", "Mage", "DAMAGER"), Member("Wildarrow Pike", "Hunter", "DAMAGER") }, acts = { 102 }, open = { 0, 1, 1 } },
    [3] = { members = { Member("Dawnmend Brightwater", "Priest", "HEALER"), Member("Emberweft Coil", "Mage", "DAMAGER") }, acts = { 101 }, open = { 1, 0, 2 } },
}
for _, r in pairs(results) do r.members[1].isLeader = true end
local ids, searches = { 1, 2, 3 }, 0
local api = C_LFGList or {}
C_LFGList = api
api.GetAvailableCategories = function() return { 2 } end
api.GetLfgCategoryInfo = function(id) if id == 2 then return { name = "Dungeons" } end end
api.GetAvailableActivities = function(id) if id == 2 then return { 101, 102 } end return {} end
api.GetAvailableActivityGroups = function() return {} end
api.GetActivityInfoTable = function(id) return activities[id] end
api.GetSearchResults = function() return #ids, ids end
api.GetFilteredSearchResults = api.GetSearchResults
api.GetSearchResultInfo = function(id)
    local r = results[id]
    return r and { searchResultID = id, activityIDs = r.acts, leaderName = r.members[1].name, name = "", comment = "", voiceChat = "", voiceMode = 0,
        numMembers = #r.members, hasSelf = false, isDelisted = false, age = 20 * id, partyGUID = "Party-Synthetic-" .. id, numBNetFriends = 0,
        numCharFriends = 0, numGuildMates = 0, playstyle = 0, generalPlaystyle = 0, newPlayerFriendly = false }
end
api.GetSearchResultPlayerInfo = function(id, i) return results[id] and results[id].members[i] end
api.GetSearchResultLeaderInfo = function(id) return results[id] and results[id].members[1] end
api.GetSearchResultMemberCounts = function(id) local o = results[id].open; return { TANK_REMAINING = o[1], HEALER_REMAINING = o[2], DAMAGER_REMAINING = o[3] } end
api.GetActiveEntryInfo = function() return nil end
api.HasActiveEntryInfo = function() return false end
api.Search = function() searches = searches + 1 end
C_LFGListRoles = { GetRoles = function() return { tank = true, healer = false, dps = false } end }
UnitLevel = function() return 56 end
InCombatLockdown = function() return false end

-- Synthetic item answers: the simulator has no item database (it names every item "Unknown", which the Adventure Center
-- rightly reports as a mismatch). Here the "server" agrees with the reference names; slots and qualities are not claimed.
local CONSUMABLES = { [13446] = "Major Healing Potion", [14530] = "Heavy Runecloth Bandage", [13444] = "Major Mana Potion" }
local realItemInfo = C_Item and C_Item.GetItemInfo
C_Item = C_Item or {}
C_Item.GetItemInfo = function(id)
    local ref = A.Content.Item(id)
    local name = ref and ref.name or CONSUMABLES[id]
    if not name then return realItemInfo and realItemInfo(id) end
    local link = "|cffa335ee|Hitem:" .. id .. "::|h[" .. name .. "]|h|r"
    return name, link, ref and 4 or 1, 60, 55, ref and "Armor" or "Consumable", ref and "Miscellaneous" or "Potion", 20, "", [[Interface\Icons\INV_Misc_QuestionMark]], 100, ref and 4 or 0, 0
end
C_Item.GetItemCount = function(id) if id == 13446 then return 2 end if id == 14530 then return 10 end return 0 end

-- Synthetic instance and roster.
local where = { inside = false }
local realInstanceInfo = GetInstanceInfo
GetInstanceInfo = function()
    if where.inside then return "Blackrock Depths", "party", 1, "Normal", 5, 0, false, 230 end
    return realInstanceInfo()
end
local party = false
local realExists, realUnitName, realGUID, realClass = UnitExists, GetUnitName, UnitGUID, UnitClass
UnitExists = function(u) if party and u == "party1" then return true end return realExists(u) end
GetUnitName = function(u, full) if party and u == "party1" then return "Dawnmend Brightwater" end return realUnitName(u, full) end
UnitGUID = function(u) if party and u == "party1" then return "Player-0-00000001" end return realGUID(u) end
UnitClass = function(u) if party and u == "party1" then return "Priest", "PRIEST", 5 end return realClass(u) end
GetNumGroupMembers = function() return party and 2 or 0 end
IsInGroup = function() return party end
IsInRaid = function() return false end

local W = A.Window
local function GFRows()
    local out = {}
    local frame = GF.Window.frame
    for _, child in ipairs({ frame.list:GetChildren() }) do if child.result and child:IsShown() then out[child.result.leader or "?"] = child end end
    return out
end
local function Search()
    local frame = GF.Window.frame
    frame.refresh:Click()
    Event("LFG_LIST_SEARCH_RESULTS_RECEIVED")
end

-- Fresh install: a level 20 Tauren Druid with no runs, wishlist, ratings or profile. Everything shown must come from
-- the character itself (level, class, faction) and the reference; nothing is invented.
if pose == "fresh" then
    UnitLevel = function() return 20 end
    UnitRace = function() return "Tauren", "Tauren", 6 end
    UnitClass = function(u) return "Druid", "DRUID", 11 end
    UnitFactionGroup = function() return "Horde", "Horde" end
    local realName = UnitName
    UnitName = function(u) if u == "player" then return "Moofasa" end return realName(u) end
    Lab.Step("fresh install: useful at once, nothing fabricated", function()
        A.Open("overview"); Lab.Settle(.4)
        local top = A.Recommend.Top(4)
        Lab.Check("construct", "window shown", true, W.IsShown())
        Lab.Check("state", "suggestions for a brand-new character", true, #top >= 3)
        Lab.Check("state", "every suggestion has a reason", true, top[1] and #top[1].reasons > 0)
        Lab.Check("state", "level 20 sees Wailing Caverns", true, (function() for _, e in ipairs(top) do if e.instance.id == 43 then return true end end return false end)())
        Lab.Check("state", "no runs recorded", 0, #A.Store.DB().runs)
        local _, profile, suggested = A.Readiness.Current()
        Lab.Check("state", "a suggested readiness profile without setup", true, suggested == true and #profile.items >= 3)
        local e = A.Readiness.Evaluate(profile)
        Lab.Check("state", "unknown never counts as ready", true, e.met <= e.required - (e.unknownRequired or 0))
        Lab.Check("state", "global search finds a boss", "boss", (A.Search.Find("Bazzalan")[1] or {}).kind)
        Lab.Check("state", "Loot Index default is populated", true, #A.Loot.Search({}) > 100)
        A.Open("journal"); Lab.Settle(.2)
        Lab.Check("construct", "Journal opens on an instance overview", true, W.pages.journal.host:IsShown())
        A.Open("overview"); Lab.Settle(.3)
    end)
    Lab.Finish(); return
end

Lab.Step("on by default and listening", function()
    Lab.Check("init", "switch on by default", true, R:Enabled("adventureCenter"))
    Lab.Check("init", "listening", true, A.active and A.ListenerCount() > 10)
    Lab.Check("init", "no tracker outside instances", false, A.Tracker.IsShown())
end)

Lab.Step("wishlist a drop and see it on a listing", function()
    A.Store.Set("badgeWishlist", true); A.Store.Set("badgeRating", true)
    A.Loot.SetWished(11684, true)                  -- Emperor Dagran Thaurissan's drop (reference data)
    LFGBrowseFrame = LFGBrowseFrame or CreateFrame("Frame", nil, UIParent)
    Event("ADDON_LOADED", "Blizzard_GroupFinder_VanillaStyle")
    local entry
    for _, child in ipairs({ LFGBrowseFrame:GetChildren() }) do
        if child.text and child.text.GetText and child.text:GetText() == "TwichUI Browse" then entry = child end
    end
    assert(entry, "native Browse entry"):Click()      -- Blizzard's entry point opens the Adventure Center's Group Finder page
    Lab.Settle(.3)
    GF.SetMode("groups")
    GF.SetActivities({ [101] = true, [102] = true })
    GF.ChangeFilter("needsRole", false)
    Lab.Check("construct", "Adventure Center shown", true, W.IsShown())
    Lab.Check("construct", "Group Finder embedded", true, GF.Window.IsEmbedded() and GF.Window.IsShown())
    Lab.Check("state", "opening never searches", 0, searches)
    Search()
    local rows = GFRows()
    local info = A.Items.Get(11684, "Ironfoe")
    local brd = rows["Stoneward Ironhide"]
    Lab.Check("state", "listings loaded", true, brd ~= nil and rows["Ashfen Greymantle"] ~= nil)
    Lab.Check("construct", "BRD listing shows the wishlist badge", "1", brd and brd.wishText:IsShown() and brd.wishText:GetText())
    local scholo = rows["Ashfen Greymantle"]
    Lab.Check("construct", "Scholomance listing has no badge", false, scholo and scholo.badges:IsShown())
    Lab.Check("construct", "recommendation card for BRD", "Blackrock Depths", A.Recommend.Top(1)[1] and A.Recommend.Top(1)[1].instance.name)
end)

local run
Lab.Step("track the run: entry, kill, loot, death", function()
    W.Hide()
    where.inside = true
    Event("PLAYER_ENTERING_WORLD", false, false)
    party = true; A.Runs.UpdateParty()
    run = A.Runs.Current()
    Lab.Check("state", "run started in BRD", 230, run and run.instance)
    Lab.Settle(.3)
    Lab.Check("construct", "tracker shown", true, A.Tracker.IsShown())
    Event("BOSS_KILL", 227, "High Interrogator Gerstahn")
    -- ENCOUNTER_END goes to TwichUI's handler directly: Blizzard's PTR feedback addon also handles the event and needs the
    -- Encounter Journal, which the simulator does not load.
    A.Runs.EncounterEnd(227, "High Interrogator Gerstahn", 1, 5, 1); Lab.Settle(.15)
    Event("BOSS_KILL", 0, "Emperor Dagran Thaurissan")
    Event("ENCOUNTER_LOOT_RECEIVED", 0, 11684, "|cffa335ee|Hitem:11684::|h[Ironfoe]|h|r", 1, UnitName("player"), "WARRIOR")
    Event("PLAYER_DEAD")
    local kills = 0 for _ in pairs(run.kills) do kills = kills + 1 end
    Lab.Check("state", "two bosses, no duplicate", 2, kills)
    Lab.Check("state", "wishlist drop no longer possible", 0, A.Runs.WishRemaining(run))
    Lab.Check("state", "loot attributed to the Emperor", true, run.loot[1] and run.loot[1].boss ~= nil)
    Lab.Settle(.3)
    local medal = _G.TwichUIAdventureTracker and select(1, _G.TwichUIAdventureTracker:GetChildren())
    Lab.Check("construct", "tracker width fits its contents", true, _G.TwichUIAdventureTracker:GetWidth() >= 500)
end)

if pose == "tracker" then
    Lab.Step("tracker pose", function() Lab.Settle(.5) end)
    Lab.Finish(); return
end

Lab.Step("leave: the summary card, then rate a teammate", function()
    where.inside = false
    Event("PLAYER_ENTERING_WORLD", false, false)
    Lab.Settle(.3)
    Lab.Check("construct", "summary shown on leaving", true, A.Tracker.SummaryShown())
    Lab.Check("construct", "tracker hidden outside", false, A.Tracker.IsShown())
    local summary = _G.TwichUIAdventureSummary
    Lab.Check("construct", "Rate group enabled", true, summary.rate:IsEnabled())
    summary.rate:Click()
    Lab.Settle(.3)
    Lab.Check("construct", "Players page opened on the run", "players", W.page)
    -- The run is still open (re-entry within the hour continues it), so rate through the page's stars on the run's member.
    A.Players.Ensure(run.party[1])
    Lab.Check("state", "teammate recorded by full name", "Dawnmend Brightwater", run.party[1] and run.party[1].key)
    A.Players.Review("Dawnmend Brightwater", 4, { Reliable = true }, "Kept us alive in the Grim Guzzler")
    Lab.Settle(.2)
end)

Lab.Step("the rating appears on a later listing", function()
    party = false
    A.Open("groupFinder")
    Lab.Settle(.2)
    Search()
    local rows = GFRows()
    local dawn = rows["Dawnmend Brightwater"]
    Lab.Check("construct", "rated leader marked", "4/5", dawn and dawn.metText:IsShown() and dawn.metText:GetText())
    Lab.Check("construct", "unknown leader unmarked", false, rows["Stoneward Ironhide"] and rows["Stoneward Ironhide"].metText:IsShown())
    Lab.Check("state", "no automatic contact or search beyond clicks", 2, searches)
end)

Lab.Step("readiness: bags, bank, deficit", function()
    local pid = A.Readiness.AddTemplate(1)
    A.Readiness.SetActive(pid)
    local char = A.Store.Char()
    char.bank = { t = time() - 5 * 86400, items = { [13446] = 2, [14530] = 20 } }   -- an old reading: stale on purpose
    local _, profile = A.Readiness.Active()
    local e = A.Readiness.Evaluate(profile)
    local potion
    for _, row in ipairs(e.rows) do if row.item == 13446 then potion = row end end
    Lab.Check("state", "stale bank flagged", true, potion and potion.bankStale)
    Lab.Check("state", "deficit after bags and bank", "acquire", potion and potion.status)
end)

local pages = { overview = "overview", finder = "groupFinder", journal = "journal", loot = "loot", readiness = "readiness", players = "players", small = "journal",
    history = "history", progression = "progression", reputation = "reputation", lootboss = "loot", bosses = "journal", map = "journal" }
Lab.Step("show the page for this capture", function()
    A.Tracker.Hide()
    local summary = _G.TwichUIAdventureSummary
    if summary then summary:Hide() end
    if pose == "summary" then A.Tracker.ShowSummary(run); Lab.Settle(.3); return end
    A.Open(pages[pose] or "overview", pose == "journal" and 230 or pose == "small" and 230 or pose == "players" and { run = run.id } or nil)
    if pose == "loot" then A.Open("loot", { instance = 409, reset = true }) end
    if pose == "bosses" then A.Open("journal", { instance = 230, tab = "bosses", boss = "230:12" }) end
    if pose == "map" then A.Open("journal", { instance = 389, tab = "map" }) end
    if pose == "lootboss" then
        -- A boss filter set from the Journal is visible and removable (the old index applied it invisibly).
        A.Open("loot", { instance = 389, boss = "389:1", reset = true })
        Lab.Settle(.2)
        local chips = A.LootIndex.chips.chips
        local labels = {}
        for _, c in ipairs(chips) do if c:IsShown() then labels[#labels + 1] = c.text:GetText() end end
        Lab.Check("construct", "boss filter shown as a chip", true, table.concat(labels, "|"):find("Boss: Oggleflint", 1, true) ~= nil)
        chips[2]:Click(); Lab.Settle(.2)
        Lab.Check("state", "removing the chip clears the boss filter", nil, A.LootIndex.f.boss)
    end
    Lab.Settle(.4)
    local frame = W.Frame()
    if pose == "small" then frame:SetScale(.72) end
    Lab.Check("construct", "window shown for capture", true, frame:IsShown())
    Lab.Check("construct", "window inside the screen", true, frame:GetLeft() * frame:GetEffectiveScale() >= -1 and frame:GetRight() * frame:GetEffectiveScale() <= UIParent:GetRight() * UIParent:GetEffectiveScale() + 1)
end)

Lab.Step("turn it off: standalone Group Finder, nothing listening", function()
    if pose ~= "disabled" then return end
    R:SetEnabled("adventureCenter", false)
    Lab.Settle(.2)
    Lab.Check("state", "no listeners", 0, A.ListenerCount())
    Lab.Check("construct", "window hidden", false, W.IsShown())
    GF.Open()
    Lab.Settle(.3)
    Lab.Check("construct", "Group Finder standalone", false, GF.Window.IsEmbedded())
    Lab.Check("construct", "standalone window shown", true, GF.Window.IsShown())
end)
Lab.Settle(.3)
Lab.Finish()
