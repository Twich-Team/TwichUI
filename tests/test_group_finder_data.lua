dofile(TESTS .. "harness.lua")
local c = MakeClient("Rich", { "!!!TwichUI" })
local SECRET = setmetatable({}, { __eq = function() error("secret compared") end, __tostring = function() error("secret formatted") end })
c.issecretvalue = function(value) return rawequal(value, SECRET) end
local activities = {
    [10] = { fullName = "Blackrock Depths", maxNumPlayers = 5, useDungeonRoleExpectations = true, minLevelSuggestion = 52, maxLevelSuggestion = 60 },
    [11] = { fullName = "Scholomance", maxNumPlayers = 5, useDungeonRoleExpectations = true, minLevelSuggestion = 58, maxLevelSuggestion = 60 },
    [12] = { fullName = "New Forever dungeon", maxNumPlayers = 5, useDungeonRoleExpectations = true },
    [812] = { fullName = "Lower Blackrock Spire", mapID = 229, maxNumPlayers = 5, useDungeonRoleExpectations = true },
    [837] = { fullName = "Upper Blackrock Spire", mapID = 229, maxNumPlayers = 10, useDungeonRoleExpectations = false },
    [838] = { fullName = "Unrelated raid", mapID = 249, maxNumPlayers = 10, useDungeonRoleExpectations = false },
    [20] = { fullName = "Raid", maxNumPlayers = 40, useDungeonRoleExpectations = false },
}
local results = {
    [1] = { numMembers = 4, leaderName = "Stoneward", activityIDs = { 10, 11 }, partyGUID = "Party-1", age = 18 },
    [3] = { numMembers = 7, leaderName = "Fireward", activityIDs = { 812, 837 }, partyGUID = "Party-3" },
    [2] = { numMembers = 1, leaderName = "Dawnmend", activityIDs = { 10, 11 }, partyGUID = "Party-2", age = 20 },
}
local players = {
    [1] = { name = "Stoneward", level = 60, areaName = "Searing Gorge", classFilename = "WARRIOR", className = "Warrior", assignedRole = "TANK", isLeader = true },
    [2] = { name = "Dawnmend", level = 60, areaName = "Searing Gorge", classFilename = "PRIEST", className = "Priest", assignedRole = "HEALER", isLeader = true, lfgRoles = { healer = true, dps = true }, specName = "Shadow" },
}
c.C_LFGList = {
    GetAvailableCategories = function() return { 2, SECRET } end,
    GetAvailableActivities = function() return { 10, 11, 12, 20, 812, 837, 838 } end,
    GetActivityInfoTable = function(id) return activities[id] end,
    GetSearchResults = function() return 10, {} end,
    GetFilteredSearchResults = function() return 10, { 1, 2 } end,
    GetSearchResultInfo = function(id) return results[id] end,
    GetSearchResultLeaderInfo = function(id) return players[id] end,
    GetSearchResultPlayerInfo = function(id, index) return index == 1 and players[id] or nil end,
    GetSearchResultMemberCounts = function() return { TANK_REMAINING = 0, HEALER_REMAINING = 1, DAMAGER_REMAINING = 0 } end,
}
local function Load(file) local f = assert(loadfile(ROOT .. file)); setfenv(f, c); f("!!!TwichUI", {}) end
Load("groupfinder/Art.lua")
Load("groupfinder/Data.lua")
local D = c.TwichUI.GroupFinder.Data
for _, role in ipairs({ "tank", "healer", "damage" }) do
    local file = assert(io.open(ROOT .. "media/groupfinder/role-" .. role .. ".tga", "rb"), "role artwork is packaged")
    local header = file:read(18); file:close()
    assert(#header == 18 and header:byte(3) == 2 and header:sub(13, 17) == string.char(128, 0, 128, 0, 32)
        and header:byte(18) % 16 == 8, "role artwork uses matching 128px RGBA runtime textures")
end
local list = D.Activities()
assert(#list == 5 and list[5].id == 837 and list[5].capacity == 10, "scope includes native Upper Spire but omits ten- and forty-player raids")
assert(list[2].id == 812 and list[2].capacity == 5 and list[2].icon ~= list[5].icon)
assert(D.CanonicalActivityName(837) == "Upper Blackrock Spire", "native ID identifies the wing independently of the shared map")
local upper = D.Read(3)
assert(upper and upper.capacity == 10 and upper.numMembers == 7 and #upper.activities == 1 and upper.activities[1] == 837)
assert(next(upper.openings) == nil, "Upper Spire never claims five-player role openings")
assert(list[1].minLevel == 52 and list[1].maxLevel == 60, "suggestions kept separate")
assert(list[1].icon:find("blackrock%-depths$") and list[4].icon:find("scholomance$"), "featured dungeons use packaged original art")
assert(D.ActivityIcon({fullName="Un nouveau donjon",mapID=289}):find("scholomance$"), "verified map mapping survives localization")
assert(D.ActivityIcon({fullName="New Forever dungeon"}):find("groupfinder\\dungeon%-entrance$"), "new and unmatched dungeons have packaged art")
assert(D.ActivityIcon({fullName="Maraudon"}):find("maraudon$"))
assert(D.ActivityIcon({fullName="Zul'Farrak"}):find("zul%-farrak$"))
assert(D.ActivityIcon({fullName="Uldaman"}):find("uldaman$"))
assert(D.ActivityIcon({fullName="Maraudon"}) ~= D.ActivityIcon({fullName="Zul'Farrak"}) and D.ActivityIcon({fullName="Uldaman"}) ~= D.ActivityIcon({fullName="Zul'Farrak"}), "featured Classic dungeons have distinct artwork")
assert(D.ActivityIcon({fullName="Localized name",mapID=349},32):find("maraudon%-tiny$"))
assert(D.ActivityIcon({fullName="Uldaman"},true):find("uldaman%-small$"))
assert(D.ActivityIcon({fullName=SECRET,mapID=SECRET},32):find("dungeon%-entrance%-tiny$"), "secret artwork hints use safe neutral icon")
assert(D.ActivityIcon(SECRET):find("dungeon%-entrance$"))
assert(D.ActivityIcon({fullName="Unrelated dungeon",shortName="Zul'Farrak"}):find("zul%-farrak$"), "public short names are supported")
assert(D.ActivityIcon({fullName="Ancient Zul'Gurub",mapID=309}):find("ancient%-zul%-gurub$"), "verified Forever dungeon has dedicated art")
assert(D.ActivityIcon({fullName="Scarlet Monastery - Cathedral"}):find("scarlet%-monastery$"), "subareas share recognizable parent art")
assert(D.ActivityIcon({name="Maraudon"},64):find("maraudon%-small$"), "normalized public activity names are supported")
local foreverArt = {}
for _, name in ipairs({"Alcaz Prison","Blackmaw Hold","City of Dalaran","Excavation Site: Wetlands"}) do
    local icon = D.ActivityIcon({fullName=name},32)
    assert(not icon:find("dungeon%-entrance") and icon:find("%-tiny$"), "confirmed Forever activity has packaged small art")
    assert(not foreverArt[icon], "Forever activity paintings are distinct")
    foreverArt[icon] = true
end
for _, wing in ipairs({"East","West","North"}) do
    assert(D.ActivityIcon({fullName="Dire Maul ("..wing..")"}):find("dire%-maul$"), "native parenthesized wing labels share Dire Maul art")
end
local group, solo = D.Read(1), D.Read(2)
assert(group and not group.solo and group.capacity == 5 and group.openings.HEALER == 1 and group.openings.TANK == 0)
assert(group.level == 60 and group.zone == "Searing Gorge" and #group.activities == 2)
assert(type(group.readAt) == "number", "listing ages retain a public capture timestamp")
results[1].censored, results[1].name, results[1].comment = false, "  Emperor quest clear  ", "Taking the lift\nthen the throne room."
assert(D.Read(1).listingTitle == "Emperor quest clear" and D.Read(1).listingNote == "Taking the lift then the throne room.")
results[1].comment = ("a"):rep(255) .. "é"
assert(D.Read(1).listingNote == ("a"):rep(255), "truncation preserves a UTF-8 character boundary")
results[1].comment = SECRET
assert(not D.Read(1).listingNote, "restricted notes are omitted")
results[1].censored = true
assert(not D.Read(1).listingTitle, "censored listing text is omitted as a whole")
results[1].generalPlaystyle,results[1].playstyle = 2,4
assert(D.Read(1).playstyle == 2, "general playstyle matches native browse labels")
players[1].name,results[1].leaderName = "Stone|ward","Stone|ward"
assert(D.Read(1).leader == "Stone|ward", "normalized data stays raw for one UI escape pass")
players[1].name,results[1].leaderName = "Stoneward","Stoneward"
assert(solo.solo and solo.roles.HEALER and solo.roles.DAMAGER and not solo.roles.TANK)
assert(solo.style == "UNKNOWN", "spec spelling alone does not establish Forever damage style")
assert(#D.Results() == 2)
local original = group.identity
results[1].partyGUID = "Party-recycled"
assert(D.Read(1).identity ~= original, "recycled ID has a different contact identity")
results[1].partyGUID = SECRET
assert(D.Read(1).identity == nil, "restricted GUID cannot authorize contact")
results[1].partyGUID, results[1].hasSelf, results[1].isDelisted = "Party-1", false, false
assert(D.Read(1).actionable, "known live public listing can be contacted")
results[1].hasSelf = SECRET
assert(not D.Read(1).actionable, "unknown self flag is never actionable")
results[1].hasSelf,results[1].isDelisted = false, SECRET
assert(not D.Read(1).actionable, "unknown delisted flag is never actionable")
results[1].isDelisted = true
local gone, goneReason = D.Read(1)
assert(gone == nil and goneReason == "delisted", "a delist is distinguishable from missing metadata")
results[1].isDelisted = false
players[2].level, players[2].areaName, players[2].classFilename, players[2].lfgRoles = SECRET, SECRET, SECRET, SECRET
solo = D.Read(2)
assert(solo and solo.level == nil and solo.zone == nil and solo.class == nil)
assert(not solo.roles.HEALER and solo.style == "UNKNOWN", "nested restricted fields are not used")
results[2].activityIDs = SECRET
assert(D.Read(2) == nil)
assert(D.Read(SECRET) == nil and D.Read("2") == nil)
c.C_LFGList.GetSearchResultInfo = function() error("restricted") end
local publish, publishedIDs, unavailable = D.Results()
assert(D.Read(1) == nil and #publish == 0 and publishedIDs[1] == 1 and unavailable[1], "a published ID can carry unavailable metadata")

local roles = { player = "TANK", party1 = "DAMAGER", party2 = "DAMAGER", party3 = "DAMAGER" }
c.IsInGroup = function() return true end
c.IsInRaid = function() return false end
c.GetNumGroupMembers = function() return 4 end
c.UnitGroupRolesAssigned = function(unit) return roles[unit] end
c.UnitIsGroupLeader = function() return true end
c.UnitIsGroupAssistant = function() return false end
local party = D.Party()
assert(party.known and party.canInvite and party.count == 4 and party.openings.HEALER == 1 and party.assigned == "TANK" and not party.solo)
c.C_LFGListRoles = {GetRoles=function() return {healer=true, tank=SECRET} end}
assert(D.Party().advertised.HEALER and not D.Party().advertised.TANK)
roles.party1 = "NONE"
c.GetNumGroupMembers = function() return 5 end
assert(D.Party().reason == "Party full" and not D.Party().canInvite)
c.GetNumGroupMembers = function() return 4 end
assert(not D.Party().known and D.Party().reason, "unknown role explains unavailable party refinement")
c.UnitIsGroupLeader = function() return false end
assert(not D.Party().canInvite, "party member cannot invite")
c.IsInGroup = function() return false end
assert(D.Party().canInvite and D.Party().solo, "solo player can invite")
roles.player = SECRET
assert(D.Party().assigned == nil and not D.Party().known, "restricted role never produces a native assignment")
c.InCombatLockdown = function() return true end
assert(not D.Party().canInvite)
c.InCombatLockdown = function() return SECRET end
assert(not D.Party().canInvite, "unknown combat state never enables an action")
c.IsInGroup = function() return SECRET end
assert(not D.Party().known and not D.Party().solo and D.Party().count == nil and D.Party().reason, "unknown group state never invents solo openings")
c.IsInGroup = function() return false end
c.IsInRaid = function() return SECRET end
assert(not D.Party().known and D.Party().count == nil, "unknown raid state never invents party composition")
print("test_group_finder_data: OK")
