-- Real TwichUI Group Finder: synthetic public-value Forever APIs and game events.
-- No server query, whisper, invite, hardware provenance, taint or reload is tested.
local R, params = TwichUI, SIMLAB_PARAMS or {}
local GF = assert(R.GroupFinder, "Group Finder module loaded")
A_Admin.SetManualClock(GetTime())
Lab.Solo()
R:SetEnabled("guildLocations", false)
R:SetEnabled("adventureCenter", false)   -- this catalog covers the standalone browser; scenarios/adventure.lua covers it embedded
local pose = params.pose or "groups"
local activities = {
    [101] = { fullName = "Blackrock Depths", shortName = "Blackrock Depths", categoryID = 2,
        maxNumPlayers = 5, useDungeonRoleExpectations = true, minLevelSuggestion = 52, maxLevelSuggestion = 60, mapID = 1584 },
    [102] = { fullName = "Scholomance", shortName = "Scholomance", categoryID = 2,
        maxNumPlayers = 5, useDungeonRoleExpectations = true, minLevelSuggestion = 58, maxLevelSuggestion = 60, mapID = 2057 },
    [103] = { fullName = "The Forgotten Depths", shortName = "The Forgotten Depths", categoryID = 2,
        maxNumPlayers = 5, useDungeonRoleExpectations = true, minLevelSuggestion = 55, maxLevelSuggestion = 60, mapID = 0 },
}
local function Player(name, class, level, zone, role)
    local names = { WARRIOR = "Warrior", ROGUE = "Rogue", MAGE = "Mage", HUNTER = "Hunter", PRIEST = "Priest", DRUID = "Druid", SHAMAN = "Shaman" }
    return { name = name, level = level, areaName = zone, className = names[class], classFilename = class,
        assignedRole = role, lfgRoles = { tank = role == "TANK", healer = role == "HEALER", dps = role == "DAMAGER" }, isLeader = false }
end
local results, ids = {}, { 1,2,3,4,11,12,13,14 }
local function Listing(id, members, activityIDs, openings, age)
    members[1].isLeader = true
    results[id] = {
        info = { searchResultID = id, activityIDs = activityIDs, leaderName = members[1].name,
            name = "", comment = "", voiceChat = "", voiceMode = 0, numMembers = #members, hasSelf = false,
            isDelisted = false, age = age, partyGUID = "Party-Synthetic-" .. id, numBNetFriends = 0, numCharFriends = 0,
            numGuildMates = 0, playstyle = 0, generalPlaystyle = 0, newPlayerFriendly = false },
        members = members, counts = { TANK_REMAINING = openings[1], HEALER_REMAINING = openings[2], DAMAGER_REMAINING = openings[3] },
    }
end
Listing(1, { Player("Stoneward","WARRIOR",60,"Searing Gorge","TANK"), Player("Rookblade","ROGUE",60,"Searing Gorge","DAMAGER"),
    Player("Emberweft","MAGE",60,"Searing Gorge","DAMAGER"), Player("Flintshot","HUNTER",60,"Searing Gorge","DAMAGER") }, {101}, {0,1,0}, 18)
Listing(2, { Player("Ashfen","WARRIOR",60,"Western Plaguelands","TANK"), Player("Wildarrow","HUNTER",60,"Western Plaguelands","DAMAGER"),
    Player("Frostfern","MAGE",60,"Western Plaguelands","DAMAGER") }, {102}, {0,1,1}, 35)
Listing(3, { Player("Ironmark","WARRIOR",59,"Burning Steppes","TANK"), Player("Goldfang","ROGUE",59,"Burning Steppes","DAMAGER") }, {101}, {0,1,2}, 50)
Listing(4, { Player("Duskhollow","WARRIOR",60,"Western Plaguelands","TANK"), Player("Runewick","MAGE",60,"Western Plaguelands","DAMAGER"),
    Player("Oakshot","HUNTER",60,"Western Plaguelands","DAMAGER"), Player("Shadeleaf","ROGUE",60,"Western Plaguelands","DAMAGER") }, {102}, {0,1,0}, 68)
results[4].counts.DAMAGER_REMAINING = nil
Listing(11, { Player("Dawnmend","PRIEST",60,"Searing Gorge","HEALER") }, {101,102}, {0,0,0}, 20)
Listing(12, { Player("Thornwell","DRUID",60,"Western Plaguelands","HEALER") }, {101,102}, {0,0,0}, 40)
Listing(13, { Player("Stormward","SHAMAN",59,"Burning Steppes","HEALER") }, {101}, {0,0,0}, 60)
Listing(14, { Player("Ashwillow","PRIEST",58,"Eastern Plaguelands","HEALER") }, {102}, {0,0,0}, 80)
-- Dense, reproducible polish fixture: eleven groups and sixty-six solo recruits.
-- Names and content are synthetic; long values deliberately exercise clipping.
results[1].members[1].name = "Stoneward TheArgentDawn"
results[1].info.leaderName = results[1].members[1].name
results[11].members[1].name = "Ezes Bubblydoom"
results[11].info.leaderName = results[11].members[1].name
results[12].members[1].name = "Dawnmend-LesSentinellesÉternelles"
results[12].info.leaderName = results[12].members[1].name
results[12].members[1].lfgRoles.dps = true
local addedDungeons = {"Alcaz Prison","Blackmaw Hold","City of Dalaran","Excavation Site: Wetlands","Dire Maul (East)"}
for index, name in ipairs(addedDungeons) do
    activities[200+index] = {fullName=name,shortName=name,categoryID=2,maxNumPlayers=5,useDungeonRoleExpectations=true,
        minLevelSuggestion=55,maxLevelSuggestion=60,mapID=0}
end
activities[103].fullName = "Les profondeurs oubliées de la montagne des ombres"
for index = 1, 7 do
    local id = 100 + index
    local name = ({"Bronzewarden","Lightbloom","Nightglass","Mountainheart","Ashencrown","Starweaver","Stormbough"})[index]
    Listing(id, { Player(name,"WARRIOR",60,"Western Plaguelands","TANK"), Player("Companion"..index,"ROGUE",59,"Burning Steppes","DAMAGER") },
        index <= 4 and {200+index,index%2==0 and 102 or 101} or index == 5 and {103,101} or index == 6 and {205,102} or {102}, {0,1,2}, 90 + index)
    ids[#ids + 1] = id
end
for index = 1, 62 do
    local id = 1000 + index
    local classes = {"PRIEST","DRUID","SHAMAN"}
    Listing(id, { Player("Recruit"..string.format("%02d",index)..(index % 7 == 0 and "-LesSentinellesÉternelles" or ""),classes[(index-1)%3+1],58+(index%3),"Western Plaguelands","HEALER") },
        index % 2 == 0 and {102,101} or {101,102}, {0,0,0}, 100 + index)
    if index % 5 == 0 then results[id].members[1].lfgRoles.tank = true; results[id].members[1].lfgRoles.dps = true end
    ids[#ids + 1] = id
end
local searches, invites, whispers, lastWhisper = 0, 0, 0, nil
local lastQuery
local api = C_LFGList or {}
C_LFGList = api
api.GetAvailableCategories = function() return {2} end
api.GetLfgCategoryInfo = function(id) if id == 2 then return {name="Dungeons"} end end
api.GetAvailableActivities = function(id)
    if id ~= 2 then return {} end
    local available = {}; for activityID in pairs(activities) do available[#available+1]=activityID end
    table.sort(available); return available
end
api.GetAvailableActivityGroups = function() return {} end
api.GetActivityInfoTable = function(id) return activities[id] end
api.GetSearchResults = function() return #ids, ids end
api.GetFilteredSearchResults = api.GetSearchResults
api.GetSearchResultInfo = function(id) return results[id] and results[id].info end
api.GetSearchResultPlayerInfo = function(id,index) return results[id] and results[id].members[index] end
api.GetSearchResultLeaderInfo = function(id) return results[id] and results[id].members[1] end
api.GetSearchResultMemberCounts = function(id) return results[id] and results[id].counts end
api.GetActiveEntryInfo = function() return nil end
api.HasActiveEntryInfo = function() return false end
api.Search = function(category,filter,preferred,language,crossFaction,advanced,selected)
    searches = searches + 1
    lastQuery = {category=category,activities=selected}
end
C_LFGListRoles = { GetRoles = function() return {tank=false,healer=true,dps=false} end }
GetRealZoneText = function() return "Searing Gorge" end
GetZoneText = GetRealZoneText
GetSubZoneText = function() return "" end
GetMinimapZoneText = GetRealZoneText
IsInRaid = function() return false end
IsInGroup = function() return true end
GetNumGroupMembers = function() return 4 end
UnitIsGroupLeader = function(unit) return unit == "player" end
UnitIsGroupAssistant = function() return false end
UnitGroupRolesAssigned = function(unit) return unit == "player" and "TANK" or "DAMAGER" end
GetGroupMemberCounts = function() return { TANK=1,HEALER=0,DAMAGER=3,NONE=0 } end
local originalExists = UnitExists
UnitExists = function(unit) if unit == "player" or unit == "party1" or unit == "party2" or unit == "party3" then return true end; if unit == "party4" then return false end; return originalExists(unit) end
UnitLevel = function() return 60 end
InCombatLockdown = function() return false end
C_PartyInfo = C_PartyInfo or {}
C_PartyInfo.InviteUnit = function() invites = invites + 1 end
CanGroupWithAccount = function() return true end
ChatFrameUtil = ChatFrameUtil or {}
ChatFrameUtil.SendTell = function(name) whispers = whispers + 1; lastWhisper = name end
ChatFrame_SendTell = ChatFrameUtil.SendTell
local function Event(event,...)
    A_Admin.FireEvent(event,...)
    Lab.Settle(.1)
end
local function Complete()
    Event("LFG_LIST_SEARCH_RESULTS_RECEIVED")
end
local function RefreshClick()
    local frame = GF.Window.frame
    assert(frame and frame.refresh, "real Refresh button exposed")
    frame.refresh:Click()
end
if pose == "listing-draft" or pose == "listing-lifecycle" then
    Lab.Step("create, synchronize, update and remove one native-shaped listing", function()
        local active, request, nativeTab, grouped
        local creates, updates, removes, copies, clears = 0, 0, 0, 0, 0
        local advertised = { tank = false, healer = false, dps = false }
        LFGParentFrame = CreateFrame("Frame", nil, UIParent); LFGParentFrame:Hide()
        LFGListingFrame = { dirty = false }
        LFGVanilla_ShowFrame = function(tab) nativeTab = tab; LFGParentFrame:Show() end
        IsInGroup = function() return grouped == true end
        GetNumGroupMembers = function() return grouped and 2 or 0 end
        C_LFGInfo = C_LFGInfo or {}
        C_LFGInfo.CanPlayerUseGroupFinder = function() return true end
        api.HasActiveEntryInfo = function() return active ~= nil end
        api.GetActiveEntryInfo = function() return active end
        api.ClearCreationTextFields = function() clears = clears + 1 end
        api.CopyActiveEntryInfoToCreationFields = function() copies = copies + 1 end
        api.IsPlayerAuthenticatedForLFG = function() return true end
        api.CreateListing = function(data)
            creates = creates + 1; request = { data = data }
            return true
        end
        api.UpdateListing = function(data)
            updates = updates + 1; request = { data = data }
            return true
        end
        api.RemoveListing = function() removes = removes + 1; request = { remove = true } end
        C_LFGListRoles.GetRoles = function() return advertised end
        C_LFGListRoles.SetRoles = function(roles)
            advertised = roles
            if C_EventUtils and C_EventUtils.IsEventValid and C_EventUtils.IsEventValid("LFG_LIST_ROLE_UPDATE") then
                A_Admin.FireEvent("LFG_LIST_ROLE_UPDATE")
            end
            return true
        end
        local function Confirm(created)
            if request.remove then active = nil
            else
                active = { activityIDs = request.data.activityIDs, censored = false, comment = active and active.comment or "",
                    requiredItemLevel = request.data.requiredItemLevel or 0, autoAccept = request.data.isAutoAccept == true,
                    privateGroup = request.data.isPrivateGroup == true, voiceMode = request.data.voiceMode or 0,
                    isCrossFactionListing = request.data.isCrossFactionListing == true,
                    name = "Dungeon listing", newPlayerFriendly = request.data.newPlayerFriendly == true,
                    generalPlaystyle = request.data.generalPlaystyle }
            end
            request = nil
            Event("LFG_LIST_ACTIVE_ENTRY_UPDATE", created)
        end
        Lab.Check("state", "open the real standalone browser", true, GF.Open())
        local frame = GF.Window.frame
        Lab.Check("layout", "List Myself fits between recruitment and browse controls", true,
            frame.tabs.players:GetRight() < frame.tabs.listing:GetLeft() and frame.tabs.listing:GetRight() < frame.myRoleTitle:GetLeft())
        Lab.Check("layout", "the Healer label fits beside the new tab", true,
            frame.myRoles.HEALER.text:GetUnboundedStringWidth() <= frame.myRoles.HEALER.text:GetWidth())
        frame.tabs.listing:Click()
        local view = frame.listing
        Lab.Check("construct", "the real List Myself tab opens the form", true, view and view:IsVisible())
        Lab.Check("layout", "browse labels and tooltips stay out of the listing form", false,
            frame.roleLabel:IsShown() or frame.status:IsShown() or frame.statusArea:IsShown() or frame.live:IsShown())
        Lab.Check("state", "empty native state is named clearly", "No active listing", view.state:GetText())
        Lab.Check("state", "publish requires explicit dungeon and role choices", false, view.publish:IsEnabled())
        view.dungeons:Click()
        GF.Window.controls["list-dungeon-101"]:Click()
        GF.Window.controls["list-dungeon-102"]:Click()
        GF.Window.controls["menu-action"]:Click()
        view.roles.TANK:Click(); view.roles.DAMAGER:Click()
        Lab.Check("construct", "the two checked dungeons are summarized", "2 selected", view.dungeons.text:GetText())
        Lab.Check("state", "choosing roles does not change the existing native roles", false, advertised.tank)
        Lab.Check("state", "publish requires a native playstyle choice", false, view.publish:IsEnabled())
        local style = GF.Listing.Get().styles[2]
        view.style:Click()
        GF.Window.controls["list-style-" .. style.id]:Click()
        Lab.Check("state", "the completed draft enables publishing", true, view.publish:IsEnabled())
        Lab.Check("state", "the browsing refresh path is inactive on the listing form", false, GF.Refresh())
        Lab.Check("layout", "the main buttons fit the listing form", true,
            view.publish:GetBottom() >= view:GetBottom() and view.notesButton:GetRight() < view:GetRight())
        Lab.Check("state", "drafting does not publish, search or contact", 0, creates + updates + searches + invites + whispers)
        if pose == "listing-draft" then return end
        view.publish:Click()
        Lab.Check("state", "one native create carries both activities", true,
            creates == 1 and request and request.data.activityIDs[1] == 101 and request.data.activityIDs[2] == 102)
        Lab.Check("state", "the native create carries the chosen playstyle", style.id, request and request.data.generalPlaystyle)
        Lab.Check("state", "a pending publication cannot be sent twice", false, GF.Listing.Publish())
        Lab.Check("state", "duplicate create count stays one", 1, creates)
        Confirm(true)
        Lab.Check("state", "the authoritative active-listing event changes the status", "Listing active", view.state:GetText())
        Lab.Check("state", "the native role write preserves the two requested roles", true, advertised.tank and advertised.dps and not advertised.healer)
        Lab.Check("state", "the active status displays the confirmed roles", "Advertised: Tank + DPS", view.advertised:GetText())
        -- The ticker is phased from opening the finder, so the first tick can precede a full second listed.
        Lab.Settle(2.2)
        Lab.Check("state", "session elapsed time is shown for the confirmed listing", true,
            (tonumber(view.elapsed:GetText():match("^Listed for 0:(%d%d)$")) or 0) >= 1)
        view.notesButton:Click()
        Lab.Check("state", "notes use the native listing editor in a deliberate click", 1, nativeTab)
        Lab.Check("state", "the handoff leaves one unmodified active listing", true, active ~= nil and creates == 1 and updates == 0)
        active.comment = "Learning run. Quest detour welcome."
        Event("LFG_LIST_ACTIVE_ENTRY_UPDATE", false)
        LFGParentFrame:Hide()
        GF.Open(); frame.tabs.listing:Click()
        Lab.Check("state", "the native note shows on the same listing after reopening", active.comment, view.note:GetText())
        view.dungeons:Click(); GF.Window.controls["list-dungeon-101"]:Click(); GF.Window.controls["menu-action"]:Click()
        LFGListingFrame.dirty = true
        Lab.Check("state", "a native notes draft guards against a conflicting update", false, GF.Listing.Publish())
        LFGListingFrame.dirty = false
        Event("LFG_LIST_AVAILABILITY_UPDATE")
        view.publish:Click()
        Lab.Check("state", "an edit updates the same entry and preserves native notes", true,
            updates == 1 and creates == 1 and copies == 1 and request.data.activityIDs[1] == 102 and #request.data.activityIDs == 1)
        Confirm(false)
        Lab.Check("state", "the submitted edit is read back from the server-shaped API", "Scholomance", view.posted:GetText())
        grouped = true
        Event("GROUP_ROSTER_UPDATE")
        Lab.Check("state", "party activity reflects a new group member", true, view.party:GetText():find("2 in party", 1, true) ~= nil)
        view.remove:Click()
        Lab.Check("state", "one native delist request starts without resetting other settings", true, removes == 1 and active ~= nil)
        Confirm(false)
        Lab.Check("state", "server-confirmed removal returns to an empty form", "No active listing", view.state:GetText())
        Lab.Check("state", "the workflow sent no browser queries or contact actions", 0, searches + invites + whispers)
        active = { activityIDs = {101,102}, censored = false, comment = "Learning run. Quest detour welcome.", voiceMode = 0 }
        Event("LFG_LIST_ACTIVE_ENTRY_UPDATE", true)
        Lab.Check("state", "an external listing replaces empty state without creating another entry", true,
            view.state:GetText() == "Listing active" and creates == 1 and clears == 1)
    end)
    Lab.Finish(); return
end

if pose == "before-groups" or pose == "before-players" then
    Lab.Step("reproducible before baseline", function()
        GF.Open()
        GF.SetMode(pose == "before-players" and "players" or "groups")
        GF.ChangeFilter("activities",{[101]=true,[102]=true})
        GF.ChangeFilter("roles",{HEALER=true})
        GF.ChangeFilter("sort","newest")
        GF.ChangeFilter("needsRole",true)
        GF.ChangeFilter("minLevel",58); GF.ChangeFilter("maxLevel",60)
        RefreshClick(); Complete()
        GF.Select(pose == "before-players" and 12 or 1)
        local frame = GF.Window.frame
        frame:SetScale(1.48)
        Lab.Check("construct","baseline width",1060,frame:GetWidth())
        Lab.Check("construct","baseline height",630,frame:GetHeight())
        Lab.Check("construct","baseline row capacity",4,GF.Window.RowCount())
        Lab.Check("construct","baseline capture scale",true,math.abs(frame:GetScale()-1.48)<.0001)
        Lab.Check("construct","baseline frame visible",true,frame:IsVisible())
        Lab.Check("state","baseline expected count",pose == "before-players" and 66 or 11,#GF.rows)
        Lab.Check("state","baseline one hardware handler search",1,searches)
        Lab.Check("state","baseline successful state","ready",GF.state)
        Lab.Check("state","baseline selected survives",pose == "before-players" and 12 or 1,GF.selected and GF.selected.id)
        Lab.Check("state","baseline no automatic contact",0,invites+whispers)
    end)
    Lab.Settle(.3); Lab.Finish()
    return
end
local W = GF.Window
local function Popup() return assert(W.popup, "shared filter popup constructed") end
local function Click(key)
    local control = assert(W.controls and W.controls[key], "menu control: " .. key)
    control:Click(); Lab.Settle(.05)
end
local function Type(box, text)
    box:SetText(text)
    local changed = box:GetScript("OnTextChanged")
    if changed then changed(box, true) end
end
local function ClosePopup()
    local popup = Popup()
    if popup.close then popup.close:Click() else popup:Hide() end
end
local function InViewport(frame)
    local scale, viewport = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    return frame:GetLeft()*scale >= UIParent:GetLeft()*viewport-1
        and frame:GetRight()*scale <= UIParent:GetRight()*viewport+1
        and frame:GetTop()*scale <= UIParent:GetTop()*viewport+1
        and frame:GetBottom()*scale >= UIParent:GetBottom()*viewport-1
end
local function DrawnRows()
    local rows = {}
    for _, child in ipairs({W.frame.list:GetChildren()}) do
        if child.result and child:IsShown() then rows[#rows+1]=child end
    end
    return rows
end
Lab.Step("open and restricted-search boundary", function()
    -- Exercise the actual entry button on a simulated Blizzard Browse host.
    LFGBrowseFrame = LFGBrowseFrame or CreateFrame("Frame", nil, UIParent)
    Event("ADDON_LOADED", "Blizzard_GroupFinder_VanillaStyle")
    local entry
    for _, child in ipairs({LFGBrowseFrame:GetChildren()}) do
        if child.text and child.text.GetText and child.text:GetText() == "TwichUI Browse" then entry = child end
    end
    assert(entry, "native Browse entry"):Click()
    GF.SetMode("groups")
    Lab.Check("construct","shared window visible",true,W.IsShown())
    Lab.Check("state","open never launches search",0,searches)
    GF.SetActivities({[101]=true,[102]=true})
    GF.ChangeFilter("roles",{HEALER=true}); GF.ChangeFilter("sort","newest")
    RefreshClick()
    Lab.Check("interact","Refresh starts one query",1,searches)
    RefreshClick()
    Lab.Check("state","duplicate query suppressed",1,searches)
    Lab.Check("state","live dungeon category",2,lastQuery and lastQuery.category)
    Complete()
    Lab.Check("state","successful search state","ready",GF.state)
    Lab.Check("state","dense group fixtures",11,#GF.rows)
    Lab.Check("construct","eight pooled row controls",8,W.RowCount())
end)
Lab.Step("explicit My Role and truthful composition", function()
    local frame, drawn = W.frame, {}
    for _, row in ipairs(DrawnRows()) do drawn[row.result.id] = row end
    Lab.Check("construct", "large role artwork", 26, drawn[1].composition.slots[1].icon:GetWidth())
    Lab.Check("construct", "row summary carries no numeric group size", true, not (drawn[1].count:GetText() or ""):find("%d"))
    Lab.Check("construct", "partial composition row summary has no numeric size", true, not (drawn[4].count:GetText() or ""):find("%d"))
    Lab.Check("construct", "missing role does not become a slot", true, not drawn[4].composition.complete)
    Lab.Check("construct", "open roles have a visible marker", true, drawn[1].composition.slots[2].open:IsShown())
    Lab.Check("construct", "occupied roles lack the open marker", false, drawn[1].composition.slots[1].open:IsShown())
    Lab.Check("construct", "Auto reflects the native healer role", true, frame.myRoles.HEALER.gameRole:IsShown())
    frame.needs:Click()
    frame.myRoles.TANK:Click()
    Lab.Check("interact", "explicit Tank empty because there are no tank openings", 0, #GF.rows)
    Lab.Check("construct", "Tank is selected", true, frame.myRoles.TANK.twichSelected)
    frame.myRoles.HEALER:Click()
    Lab.Check("interact", "explicit Healer returns the groups", 11, #GF.rows)
    frame.myRoles.DAMAGER:Click()
    Lab.Check("interact", "DPS cannot satisfy the manual Healer filter", 0, #GF.rows)
    GF.ChangeFilter("roles", { DAMAGER = true })
    Lab.Check("interact", "DPS finds the groups with verified damage openings", 9, #GF.rows)
    GF.ChangeFilter("roles", { HEALER = true })
    frame.myRoles.auto:Click()
    Lab.Check("interact", "Auto restores native role matching", 11, #GF.rows)
    frame.needs:Click()
    Lab.Check("state", "role preferences never initiate another native query", 1, searches)
end)
Lab.Step("explicit selection, same-dungeon listings and whisper target agree", function()
    Lab.Check("state", "nothing is auto-selected", nil, GF.selected)
    Lab.Check("construct", "protected name token passes through for native rendering", "|Kt343|k", W.DisplayText("|Kt343|k"))
    Lab.Check("construct", "note text keeps its words around a token", "Need heals |Kg1|k pls", W.DisplayText("Need heals |Kg1|k pls"))
    Lab.Check("construct", "a truncated token fragment is omitted", "cut ", W.DisplayText("cut |Kg12"))
    Lab.Check("construct", "other markup stays literal", "||cffff0000red||r", W.DisplayText("|cffff0000red|r"))
    Lab.Check("construct", "detail asks for a selection", "Select a group", W.frame.detail.title:GetText())
    local first, second
    for _, a in ipairs(GF.rows) do
        for _, b in ipairs(GF.rows) do
            if not first and a.id ~= b.id and a.activityName == b.activityName and a.leader ~= b.leader then first, second = a, b end
        end
    end
    if not first then return end
    local function Agree(row)
        local highlighted
        for _, child in ipairs(DrawnRows()) do
            local sel = child.selection
            local ok, shown = pcall(function() return sel:IsShown() end)
            if ok and shown then highlighted = child.result end
            if not ok and GF.selected and child.result.id == GF.selected.id then highlighted = child.result end
        end
        Lab.Check("construct", "highlighted row matches selection", row.id, highlighted and highlighted.id)
        Lab.Check("construct", "detail pane shows selected dungeon", row.activityName, W.frame.detail.title:GetText())
        Lab.Check("state", "whisper target is the selected leader", row.id, GF.selected and GF.selected.id)
    end
    GF.Select(second.id); Agree(second)
    local d = W.frame.detail
    local noted = second.listingNote ~= nil
    Lab.Check("construct", "group note block only when there is something to show", true, d.noteText == nil or d.note:IsShown())
    if noted then Lab.Check("construct", "group note is labelled", true, d.noteText:find("Group note: ", 1, true) ~= nil) end
    Lab.Check("construct", "no doubled token escape in details", false, (d.noteText or ""):find("||K", 1, true) ~= nil)
    GF.Select(first.id); Agree(first)
    local before, searchesBefore = whispers, searches
    if W.frame.detail.whisper:IsEnabled() then
        W.frame.detail.whisper:Click()
        Lab.Check("interact", "whisper goes to the selected leader", first.leader, lastWhisper)
    end
    whispers = before  -- keep later "no automatic contact" counters about the rest of the scenario
    Lab.Check("construct", "action reads Whisper leader", "Whisper leader", W.frame.detail.whisper.text:GetText())
    RefreshClick(); Complete(); searches = searchesBefore
    Lab.Check("state", "selection survives refresh", first.id, GF.selected and GF.selected.id)
    for _, row in ipairs(GF.rows) do
        if row.capacity == 10 then
            local slots, complete = GF.Model.RoleSlots(row, false)
            Lab.Check("state", "ten-player listing keeps real capacity", 10, row.capacity)
            Lab.Check("construct", "ten-player summary has no invented roles", nil, GF.Model.Summary(row, {HEALER=true}).short)
            break
        end
    end
end)
Lab.Step("local filters snapshot failure and selection", function()
    local clicked = DrawnRows()[2]
    clicked:Click()
    local id = GF.selected.id
    results[id].info.isDelisted = true
    Event("LFG_LIST_SEARCH_RESULT_UPDATED", id)
    Lab.Check("state","adjacent group stays visible after delist",10,#GF.rows)
    Lab.Check("state","delist clears whisper target",false,GF.CanContact("whisper"))
    results[id].info.isDelisted = false
    -- Run the body of the shipped refresh binding with the browser open.
    GF.Refresh(); Complete()
    Lab.Check("state","binding refresh cannot select returned listing",nil,GF.selected)
    clicked:Click()
    GF.ChangeFilter("search","nobody matches this")
    W.frame.clear:Click()
    Lab.Check("state","restored rows require explicit selection",nil,GF.selected)
    local clickedID = clicked.result.id
    clicked:Click()
    Lab.Check("interact","explicit row click selects displayed target",clickedID,GF.selected.id)
    GF.ChangeFilter("search","Stoneward")
    Lab.Check("interact","leader search immediate",1,#GF.rows)
    Lab.Check("state","local search issues no query",2,searches)
    GF.ChangeFilter("search","nobody matches this")
    Lab.Check("state","filtered empty list",0,#GF.rows)
    Lab.Check("construct","clear action exposed",true,W.frame.clear:IsShown())
    W.frame.clear:Click()
    Lab.Check("interact","clear restores groups",11,#GF.rows)
    Lab.Check("state","clear preserves dungeon one",true,GF.filters.activities[101])
    Lab.Check("state","clear preserves dungeon two",true,GF.filters.activities[102])
    GF.ChangeFilter("roles",{HEALER=true}); GF.ChangeFilter("sort","newest")
    GF.Select(1)
    local identity = GF.selected.identity
    W.frame.slider:SetValue(3)
    local scroll = W.frame.slider:GetValue()
    RefreshClick(); Event("LFG_LIST_SEARCH_FAILED","Synthetic failure")
    Lab.Check("state","failure visible","failed",GF.state)
    Lab.Check("state","last good rows survive",11,#GF.rows)
    Lab.Check("state","selected listing retained",identity,GF.selected and GF.selected.identity)
    Lab.Check("state","failed snapshot has action explanation",true,type(GF.ContactReason("whisper"))=="string")
    RefreshClick(); Complete()
    Lab.Check("state","manual recovery","ready",GF.state)
    Lab.Check("state","surviving selection retained after success",identity,GF.selected and GF.selected.identity)
    Lab.Check("state","scroll retained after refresh",scroll,W.frame.slider:GetValue())
    W.frame.slider:SetValue(0)
end)
Lab.Step("recruits advertised roles and level boundaries", function()
    GF.SetMode("players"); GF.SetActivities({[101]=true,[102]=true})
    GF.ChangeFilter("roles",{HEALER=true}); GF.ChangeFilter("sort","newest")
    GF.ChangeFilter("minLevel",58); GF.ChangeFilter("maxLevel",60)
    Lab.Check("interact","dense healer recruits",66,#GF.rows)
    GF.ChangeFilter("minLevel",60)
    Lab.Check("state","minimum level inclusive",23,#GF.rows)
    GF.ChangeFilter("minLevel",58); GF.Select(11)
    Lab.Check("state","long realm-qualified name retained","Ezes Bubblydoom",GF.selected and GF.selected.leader)
    Lab.Check("state","multi-dungeon recruit",2,GF.selected and #GF.selected.activities)
    Lab.Check("state","multi-role healer flag",true,GF.selected.roles.HEALER)
    Lab.Check("state","spaced name remains actionable",true,GF.CanContact("invite"))
    Lab.Check("state","unknown damage style retained","UNKNOWN",GF.selected.style)
    Lab.Check("state","fresh spaced name has no disabled reason",nil,GF.ContactReason("invite"))
    GF.Select(12)
    Lab.Check("state","long multirole recruit retained",true,GF.selected.roles.DAMAGER)
    Lab.Check("state","no automatic contacts",0,invites+whispers)
end)
Lab.Step("structured local filters and presets", function()
    W.frame.activities:Click()
    Lab.Check("construct","picker visible",true,Popup():IsShown())
    Lab.Check("construct","picker inside viewport",true,InViewport(Popup()))
    Lab.Check("construct","discoverable new dungeon",true,W.controls["dungeon-103"]~=nil)
    Type(W.controls["picker-search"],"City of Dalaran")
    Lab.Check("interact","picker search keeps matching dungeon",true,W.controls["dungeon-203"]~=nil)
    Lab.Check("state","picker search hides other dungeons",nil,W.controls["dungeon-201"])
    Type(W.controls["picker-search"],"")
    Lab.Check("state","clearing picker search restores choices",true,W.controls["dungeon-201"]~=nil)
    ClosePopup()
    W.frame.more:Click()
    Lab.Check("construct","More filters visible",true,Popup():IsShown())
    Lab.Check("construct","More filters inside viewport",true,InViewport(Popup()))
    Click("class-PRIEST")
    Lab.Check("interact","priest class checkbox",23,#GF.rows)
    Lab.Check("state","hidden filter summary tracks class",true,GF.HiddenFilterCount()>1)
    Click("class-PRIEST")
    Lab.Check("interact","class checkbox clears",66,#GF.rows)
    ClosePopup()
    W.frame.level:Click()
    Type(W.controls["level-min"],"60"); Type(W.controls["level-max"],"60"); Click("level-apply")
    Lab.Check("interact","custom minimum control",60,GF.filters.minLevel)
    Lab.Check("state","custom level boundary",23,#GF.rows)
    W.frame.level:Click(); Type(W.controls["level-min"],"58"); Click("level-apply")
    Lab.Check("state","custom range restored",66,#GF.rows)
    W.frame.presets:Click(); Type(W.controls["preset-name"],"Healer fixture"); Click("preset-save")
    Lab.Check("interact","preset save control",1,#GF.GetPresets())
    GF.ChangeFilter("roles",{DAMAGER=true})
    Lab.Check("state","advertised DPS includes hybrids",13,#GF.rows)
    Click("preset-load-Healer fixture")
    Lab.Check("interact","preset load restores healer selection",true,GF.filters.roles.HEALER)
    Lab.Check("state","preset restores all healer matches",66,#GF.rows)
    W.frame.presets:Click(); Click("preset-remove-Healer fixture")
    Lab.Check("interact","preset remove control",0,#GF.GetPresets())
    ClosePopup()
    Lab.Check("state","local controls initiate no searches",4,searches)
end)
Lab.Step("dungeon picker query-state semantics", function()
    local explicitAll = {}; for _, activity in ipairs(GF.GetActivities()) do explicitAll[activity.id] = true end
    GF.SetActivities(explicitAll); W.frame.activities:Click()
    Lab.Check("state","explicit full scope checks All dungeons",true,W.controls["dungeon-all"].mark:GetChecked())
    GF.SetActivities({}) -- implicit all, initially every available box is selected
    W.frame.activities:Click(); Click("dungeon-101")
    Lab.Check("state","partial dungeon scope uses mixed indicator",true,W.controls["dungeon-all"].entry.mixed)
    Lab.Check("interact","unchecking implicit all materializes selection",nil,GF.filters.activities[101])
    Lab.Check("state","other dungeon remains selected",true,GF.filters.activities[102])
    Lab.Check("state","new dungeon remains selected",true,GF.filters.activities[103])
    for _, activity in ipairs(GF.GetActivities()) do
        if activity.id ~= 101 then Click("dungeon-"..activity.id) end
    end
    Lab.Check("state","unchecked final dungeon stays none",true,GF.filters.activitiesNone)
    Lab.Check("state","no selected dungeons no loaded matches",0,#GF.rows)
    local n = searches; RefreshClick()
    Lab.Check("state","none selection cannot search everything",n,searches)
    ClosePopup(); GF.SetActivities({[101]=true,[102]=true})
    GF.UpdateQueryDirty()
    Lab.Check("state","restoring queried dungeons clears dirty flag",false,GF.queryDirty)
    GF.SetActivities({[103]=true})
    Lab.Check("state","new selection marks query dirty",true,GF.queryDirty)
    Lab.Check("state","empty loaded selection has action reason",true,type(GF.ContactReason("invite"))=="string")
    GF.SetActivities({[101]=true,[102]=true})
end)
Lab.Step("final dense capture", function()
    local players = pose == "players" or pose == "filters"
    GF.SetMode(players and "players" or "groups")
    GF.SetActivities({[101]=true,[102]=true}); GF.ChangeFilter("roles",{HEALER=true})
    GF.ChangeFilter("sort","newest"); GF.ChangeFilter("needsRole",true)
    RefreshClick(); Complete(); GF.Select(players and 12 or 1)
    local frame = W.frame
    frame.slider:SetValue(0)
    frame:SetScale(pose == "small" and .75 or pose == "default" and 1 or 1.48)
    local metrics = W.Metrics()
    Lab.Check("construct","compact frame width",920,metrics.width)
    Lab.Check("construct","compact frame height",548,metrics.height)
    Lab.Check("construct","eight visible rows",8,metrics.visibleRows)
    Lab.Check("construct","eight complete row controls",8,#DrawnRows())
    Lab.Check("state","capture total matches",players and 66 or 11,#GF.rows)
    Lab.Check("state","final search count bounded",5,searches)
    Lab.Check("construct","frame fits viewport",true,InViewport(frame))
    local first, last
    for _, row in ipairs(DrawnRows()) do
        if not first or row:GetTop()>first:GetTop() then first=row end
        if not last or row:GetBottom()<last:GetBottom() then last=row end
    end
    Lab.Check("construct","first row inside list",true,first:GetTop()<=frame.list:GetTop()+1)
    Lab.Check("construct","last row fully inside list",true,last:GetBottom()>=frame.list:GetBottom()-1)
    local prior = frame.detail.section
    for _, slot in ipairs(frame.detail.slots) do
        if slot:IsShown() then
            Lab.Check("construct", "inspector slot below previous row", true, slot:GetTop() <= prior:GetBottom() + 1)
            if R.GroupFinder.mode == "players" then
                Lab.Check("construct", "inspector slot above contact actions", true, slot:GetBottom() >= frame.detail.whisper:GetTop() - 1)
            else
                Lab.Check("construct", "contact action sits above the roster", true, slot:GetTop() <= frame.detail.whisper:GetBottom() + 1)
            end
            prior = slot
        end
    end
    if pose == "picker" then
        frame.activities:Click()
        Type(W.controls["picker-search"],"")
        Lab.Check("construct","picker capture remains open",true,Popup():IsShown())
        Lab.Check("construct","picker capture in viewport",true,InViewport(Popup()))
    elseif pose == "filters" then
        frame.more:Click(); Click("class-PRIEST")
        Lab.Check("construct","filter capture in viewport",true,InViewport(Popup()))
    elseif pose == "empty" then
        GF.ChangeFilter("search","no such dungeon or player")
        Lab.Check("construct","filtered empty clear visible",true,frame.clear:IsShown())
        Lab.Check("state","empty capture has zero matches",0,#GF.rows)
    elseif pose == "stale" then
        GF.lastSuccess = GetTime()-130; Lab.Settle(1.1)
        Lab.Check("state","age produces stale status","stale",GF.state)
        Lab.Check("state","stale contacts disabled",false,GF.CanContact("whisper"))
        Lab.Check("state","stale reason available",true,type(GF.ContactReason("whisper"))=="string")
    end
end)
Lab.Settle(.3)
Lab.Finish()
