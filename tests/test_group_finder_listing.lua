local calls, events, updates = {}, {}, 0
local clock, loading, combat = 100, false, false
local groupCount, groupLeader = 1, true
local flags = { tank = false, healer = false, dps = false }
local data, queued, draftNote, refuse
local SECRET = {}
local choices = {
    [10] = { name = "Deadmines", maxNumPlayers = 5, useDungeonRoleExpectations = true },
    [11] = { name = "Wailing Caverns", maxNumPlayers = 5, useDungeonRoleExpectations = true },
    [12] = { name = "Unrelated five-player activity", maxNumPlayers = 5, useDungeonRoleExpectations = true },
}

local function Called(action)
    calls[#calls + 1] = action
end

local function Fire(event, ...)
    events[event](...)
end

local function Entry(ids, note)
    return { activityIDs = ids, comment = note or "", name = "Dungeon listing", censored = false,
        newPlayerFriendly = true, autoAccept = false, privateGroup = true, isCrossFactionListing = false,
        requiredItemLevel = 42, requiredDungeonScore = 21, voiceMode = 3, generalPlaystyle = 2, duration = 1710 }
end

GetTime = function() return clock end
IsInGroup = function() return groupCount > 1 end
IsInRaid = function() return false end
InCombatLockdown = function() return combat end
GetNumGroupMembers = function() return groupCount end
UnitIsGroupLeader = function() return groupLeader end
UnitGroupRolesAssigned = function(unit) return unit == "player" and "TANK" or "DAMAGER" end
issecretvalue = function(value) return value == SECRET end
C_LFGInfo = { CanPlayerUseGroupFinder = function() return true end }
C_LFGList = {
    GetAvailableCategories = function() return { 2, 3 } end,
    GetAvailableActivities = function(category) return category == 2 and { 10, 11 } or { 12 } end,
    GetLfgCategoryInfo = function(category) return { autoChooseActivity = category == 3 } end,
    GetActivityInfoTable = function(id)
        local info = choices[id]
        if info then info.fullName = info.name end
        return info
    end,
    HasActiveEntryInfo = function() return data ~= nil end,
    GetActiveEntryInfo = function() if not loading then return data end end,
    ClearCreationTextFields = function() Called("clear"); draftNote = "" end,
    CopyActiveEntryInfoToCreationFields = function() Called("copy"); draftNote = data.comment end,
    CreateListing = function(options)
        Called("create")
        assert(options.generalPlaystyle == 2, "pass the explicitly selected native playstyle")
        if refuse then return false end
        assert(not data and not queued, "a duplicate native creation was attempted")
        queued = Entry(options.activityIDs, draftNote)
        return true
    end,
    UpdateListing = function(options)
        Called("update")
        assert(options.isPrivateGroup == true and options.requiredItemLevel == 42 and options.requiredDungeonScore == 21
            and options.newPlayerFriendly == true and options.voiceMode == 3 and options.generalPlaystyle == 2,
            "preserve native listing options")
        data = Entry(options.activityIDs, draftNote)
        Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE", false)
        return true
    end,
    RemoveListing = function() Called("remove"); data = nil; Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE", false) end,
}
C_LFGListRoles = {
    GetRoles = function() return flags end,
    SetRoles = function(value)
        Called("roles"); flags = value; Fire("LFG_LIST_ROLE_UPDATE"); return true
    end,
}
TwichUI = { GroupFinder = { Window = { RenderListing = function() updates = updates + 1 end } },
    OnInit = function(_, f) f() end, On = function(_, event, f) events[event] = f end }
dofile(ROOT .. "groupfinder/Data.lua")
TwichUI.GroupFinder.Art = { ForActivity = function() return "icon" end }
dofile(ROOT .. "groupfinder/Listing.lua")
local L = TwichUI.GroupFinder.Listing

local view = L.Get()
assert(view.status == "empty" and view.canEdit and not view.canPublish and not view.canRemove)
assert(L.ToggleActivity(10) and L.ToggleActivity(11) and L.ToggleRole("TANK") and L.ToggleRole("HEALER"))
assert(not L.Get().canPublish and not L.SetStyle(100), "a deliberate native playstyle is required")
assert(L.SetStyle(L.Get().styles[2].id))
assert(L.Get().canPublish and L.Get().dirty and #calls == 0, "opening and editing a draft do not publish")
L.ToggleActivity(12)
assert(not L.Publish() and #calls == 0, "list a set from one native category")
L.ToggleActivity(10)
L.ToggleActivity(11)
assert(not L.Publish() and L.Get().actionReason:find("needs a note", 1, true),
    "a native category with mandatory secure notes cannot be published with an empty note")
L.ToggleActivity(12)
L.ToggleActivity(10)
L.ToggleActivity(11)
LFGListingFrame = { dirty = true }
assert(not L.Publish() and #calls == 0, "a native draft must remain untouched")
LFGListingFrame.dirty = false
draftNote = "stale native text"
assert(L.Publish())
assert(table.concat(calls, ",") == "clear,create,roles" and queued.comment == "")
view = L.Get()
assert(view.pending and not view.canPublish and not L.Publish() and #calls == 3,
    "a role update can arrive before the listing and must not release the pending create")
clock = clock + 18
assert(L.Get().timedOut and L.Get().actionReason:find("has not confirmed", 1, true) and not L.Publish(), "timeouts never retry the write")
data, queued = queued, nil
Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE", true)
view = L.Get()
assert(view.status == "active" and not view.pending and view.listing.ownsClock and view.listing.elapsed == 0)
assert(#view.listing.activities == 2 and not view.dirty)
clock = clock + 12
assert(L.Get().listing.elapsed == 12, "elapsed time tracks observation, never treats native duration as age")

data.comment = "Native note to preserve"
Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE", false)
assert(L.Get().listing.note == "Native note to preserve")
L.ToggleActivity(11)
assert(L.Publish() and table.concat(calls, ",") == "clear,create,roles,copy,update")
assert(data.comment == "Native note to preserve" and L.Get().listing.elapsed == 12,
    "an activity edit preserves the public note and elapsed lifetime")
L.ToggleRole("DAMAGER")
assert(L.Publish() and calls[#calls] == "roles" and #calls == 6, "role-only edits do not touch secure listing fields")

loading = true
assert(L.Get().status == "unavailable" and not L.Remove() and not L.Publish(), "read gaps cannot remove or replace a listing")
loading = false
assert(L.Get().status == "active" and L.Get().listing.elapsed == 12)
L.ToggleActivity(11)
data = Entry({ 11 }, "External replacement")
assert(not L.Publish() and #calls == 6, "do not overwrite an external replacement on a stale click")
assert(L.Get().listing.note == "External replacement" and L.Get().selected[11] and not L.Get().selected[10])
Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE", true)
assert(not L.Get().listing.ownsClock, "external entries use a first-observed clock")
data.comment = SECRET
Fire("LFG_LIST_ACTIVE_ENTRY_UPDATE", false)
assert(L.Get().listing.note == nil, "secret native data cannot reach the listing view")
data.activityIDs = { 11, SECRET }
assert(L.Get().status == "unavailable" and not L.Remove(), "a secret activity ID cannot truncate a writable snapshot")
data.activityIDs = { 11 }
data.questID = SECRET
assert(L.Get().status == "active" and not L.Get().canEdit, "secret settings prevent overwriting native metadata")

groupCount, groupLeader = 2, false
Fire("GROUP_ROSTER_UPDATE")
assert(L.Get().party.count == 2 and not L.Get().canEdit and not L.Remove())
groupLeader, combat = true, true
Fire("PARTY_LEADER_CHANGED")
assert(not L.Remove(), "even a leader cannot send listing actions during combat")
combat = false
assert(L.Get().canRemove and not L.Get().canEdit and L.Remove() and calls[#calls] == "remove",
    "the owner can remove a listing after a recruit joins")
assert(L.Get().status == "empty" and not L.Get().pending and updates > 0)

groupCount = 1
L.ToggleActivity(10)
L.SetStyle(L.Get().styles[2].id)
refuse = true
assert(not L.Publish() and not L.Get().pending and L.Get().selected[10] and calls[#calls] == "create", "refusal keeps the draft")
refuse = false
assert(L.Publish() and L.Get().pending)
queued = nil
Fire("LFG_LIST_ENTRY_CREATION_FAILED")
assert(not L.Get().pending and L.Get().selected[10], "a terminal native failure permits a deliberate retry")
C_LFGListRoles.GetRoles = function() return nil end
C_LFGListRoles.GetSavedRoles = function() return { tank = false, healer = true, dps = false } end
assert(L.Reset() and L.Get().roles.HEALER, "seed a fresh draft even if Blizzard's editor has never initialized current roles")
L.ToggleActivity(11)
L.SetStyle(L.Get().styles[2].id)
local beforeCreate = #calls
assert(L.Publish() and calls[beforeCreate + 2] == "create" and calls[beforeCreate + 3] == "roles",
    "commit saved roles explicitly when the authoritative roles were not initialized")
C_EventUtils = { IsEventValid = function(event) return event ~= "LFG_LIST_ROLE_UPDATE" end }
events = {}
dofile(ROOT .. "groupfinder/Listing.lua")
assert(events.LFG_LIST_ACTIVE_ENTRY_UPDATE and not events.LFG_LIST_ROLE_UPDATE,
    "older simulator builds may omit the role update event")
print("group finder listing: OK")
