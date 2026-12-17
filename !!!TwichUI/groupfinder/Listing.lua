-- Browser and Blizzard share one native listing. This controller owns only an unsaved draft.
local R = TwichUI
local GF = R.GroupFinder
local D = GF.Data
local L = {}
GF.Listing = L

local FLAGS = { TANK = "tank", HEALER = "healer", DAMAGER = "dps" }
local STYLES = { { "Learning", "Learning" }, { "FunRelaxed", "Relaxed" },
    { "FunSerious", "Serious" }, { "Expert", "Expert" } }
local SETTINGS = { newPlayerFriendly = "newPlayerFriendly", isAutoAccept = "autoAccept",
    isCrossFactionListing = "isCrossFactionListing", isPrivateGroup = "privateGroup",
    questID = "questID", playstyle = "playstyle", generalPlaystyle = "generalPlaystyle",
    requiredDungeonScore = "requiredDungeonScore", requiredItemLevel = "requiredItemLevel",
    requiredPvpRating = "requiredPvpRating", voiceMode = "voiceMode" }
local REQUIRED = { "newPlayerFriendly", "isAutoAccept", "isCrossFactionListing", "isPrivateGroup", "requiredItemLevel", "voiceMode" }
local TIMEOUT = 15
local current, draft, pending, message, mutating
local deferredCreated, deferredFailure

local function Native(name)
    return C_LFGList and C_LFGList[name]
end

local function Now()
    return GetTime()
end

local function MaxActivities()
    local limits = Constants and Constants.LFGConstsExposed
    return limits and limits.GROUP_FINDER_MAX_ACTIVITY_CAPACITY or 16
end

local function Styles()
    local enum = Enum and Enum.LFGEntryGeneralPlaystyle
    local choices = {}
    for index, style in ipairs(STYLES) do
        -- The pinned simulator omits parts of newer Forever's Enum tables.
        local id = enum and enum[style[1]] or index
        choices[#choices + 1] = { id = id, label = D.Call(GetGeneralPlaystyleString, id) or style[2] }
    end
    return choices
end

local function Copy(values)
    local copy = {}
    for key, value in pairs(values or {}) do copy[key] = value end
    return copy
end

local function Sorted(set)
    local result = {}
    for key in pairs(set) do result[#result + 1] = key end
    table.sort(result)
    return result
end

local function Equal(a, b)
    if not a or not b then return a == b end
    for k, v in pairs(a) do if b[k] ~= v then return false end end
    for k, v in pairs(b) do if a[k] ~= v then return false end end
    return true
end

local function ReadRoles(method)
    local raw = D.Call(C_LFGListRoles and C_LFGListRoles[method])
    if type(raw) ~= "table" then return end
    local result = {}
    for role, field in pairs(FLAGS) do
        local active = D.Plain(raw[field])
        if type(active) ~= "boolean" then return end
        if active then result[role] = true end
    end
    return result
end

local function Text(value)
    value = D.Plain(value)
    if type(value) == "string" then return value end
end

local function Read()
    local active = D.Call(Native("HasActiveEntryInfo"))
    if active == false then
        local roles = ReadRoles("GetRoles")
        -- Blizzard's editor initializes live roles from saved roles when it is first loaded.
        return { status = "empty", selected = {}, roles = roles or ReadRoles("GetSavedRoles") or {}, liveRoles = roles ~= nil }
    end
    if active ~= true then return end
    local raw = D.Call(Native("GetActiveEntryInfo"))
    if type(raw) ~= "table" then return end
    local ids = D.Plain(raw.activityIDs)
    if type(ids) ~= "table" then return end
    local activityLimit = MaxActivities()
    local selected, count = {}, 0
    for i = 1, activityLimit + 1 do
        local candidate = ids[i]
        if issecretvalue and issecretvalue(candidate) then return end
        local id = D.Plain(candidate)
        if id == nil then break end
        if type(id) ~= "number" or id < 1 or id % 1 ~= 0 or selected[id] then return end
        selected[id], count = true, count + 1
    end
    if count == 0 or count > activityLimit then return end
    local options, complete = {}, true
    for key, field in pairs(SETTINGS) do
        local candidate = raw[field]
        local value = D.Plain(candidate)
        if type(value) == "boolean" or (type(value) == "number" and value >= 0 and value < math.huge) then
            options[key] = value
        elseif value ~= nil or (issecretvalue and issecretvalue(candidate)) then
            complete = false
        end
    end
    for _, key in ipairs(REQUIRED) do if options[key] == nil then complete = false end end
    local censored = D.Plain(raw.censored)
    local roles = ReadRoles("GetRoles")
    return { status = "active", selected = selected, roles = roles, liveRoles = roles ~= nil, options = options,
        writable = complete and censored == false, censored = censored, title = Text(raw.name),
        note = censored == false and Text(raw.comment) or nil }
end

local function Hydrate(entry)
    draft = { selected = Copy(entry.selected), roles = Copy(entry.roles), style = entry.options and entry.options.generalPlaystyle }
end

local function EntryChanged(a, b)
    return not a or a.status ~= b.status or not Equal(a.selected, b.selected) or not Equal(a.options, b.options)
        or a.note ~= b.note or a.title ~= b.title or a.censored ~= b.censored
end

local function Changed(a, b)
    return EntryChanged(a, b) or not Equal(a.roles, b.roles)
end

local function Confirmed(entry, request)
    if request.kind == "remove" then return entry.status == "empty" end
    return entry.status == "active" and Equal(entry.selected, request.selected)
end

local function Sync(created, failed)
    local entry = Read()
    local request = pending
    if not entry then
        -- A restricted or transient read never clears a confirmed entry or in-flight request on its own.
        if request and failed then pending, message = nil, "Blizzard did not accept the listing." end
        return
    end
    local changed = Changed(current, entry)
    local settled = request and not failed and Confirmed(entry, request)
    if settled then
        pending = nil
        if not request.warning then message = nil end
    elseif request and (failed or (created and request.kind ~= "create") or EntryChanged(current, entry)) then
        pending = nil
        message = failed and "Blizzard did not accept the listing."
            or "The native listing changed. Review it before publishing again."
    elseif current and (changed or created) and not request and draft
        and (not Equal(draft.selected, current.selected) or not Equal(draft.roles, current.roles)
            or draft.style ~= (current.options and current.options.generalPlaystyle)) then
        message = "The native listing changed. Review your selections."
    end
    if entry.status == "active" then
        local new = created or not current or current.status ~= "active"
        entry.observed = new and Now() or current.observed
        entry.ownsClock = (settled and request.kind == "create") or (not new and current.ownsClock) or false
    end
    if not pending and (changed or created or settled) then Hydrate(entry) end
    current = entry
    return entry
end

local function Render()
    if GF.Window and GF.Window.RenderListing then GF.Window.RenderListing() end
end

local function NativeDraftOpen()
    return LFGListingFrame and D.Plain(LFGListingFrame.dirty) ~= false
end

local function RequestTimedOut()
    return pending ~= nil and Now() - pending.started >= TIMEOUT
end

local function Permission(entry)
    if not entry then return "Blizzard’s listing state is unavailable." end
    if pending then
        if RequestTimedOut() then return "Blizzard has not confirmed the request. Check the native finder." end
        return "Waiting for Blizzard to confirm the listing."
    end
    if D.Call(InCombatLockdown) ~= false then return "Manage your listing after combat." end
    if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and D.Call(C_ChatInfo.InChatMessagingLockdown) ~= false then
        return "Manage your listing after communication restrictions lift."
    end
    if C_LFGInfo and C_LFGInfo.CanPlayerUseGroupFinder and D.Call(C_LFGInfo.CanPlayerUseGroupFinder) ~= true then
        return "Group Finder is unavailable right now."
    end
    local grouped = D.Call(IsInGroup, LE_PARTY_CATEGORY_HOME)
    if type(grouped) ~= "boolean" then return "Your group status is unavailable." end
    if grouped and D.Call(UnitIsGroupLeader, "player", LE_PARTY_CATEGORY_HOME) ~= true then
        return "Only the group leader can manage this listing."
    end
    return nil, not grouped
end

local function Activities()
    local byID = {}
    for _, activity in ipairs(GF.GetActivities and GF.GetActivities() or D.Activities()) do byID[activity.id] = activity end
    return byID
end

local function PublishReason(entry, selected, roles, style)
    if entry.status == "active" and not entry.writable then return "Edit this listing in Blizzard’s Group Finder." end
    if not next(selected) then return "Choose at least one dungeon." end
    if not next(roles) then return "Choose at least one role." end
    if entry.status == "empty" and style == nil then return "Choose a playstyle." end
    if entry.status == "active" and Equal(selected, entry.selected) and Equal(roles, entry.roles) then
        return "Change a dungeon or role to save an update."
    end
    local activities, category, count = Activities(), nil, 0
    for id in pairs(selected) do
        local info = activities[id]
        if not info then return "A selected dungeon is no longer available." end
        if category and category ~= info.categoryID then return "Choose dungeons from one activity category." end
        category, count = info.categoryID, count + 1
    end
    if count > MaxActivities() then return ("Choose up to %d dungeons."):format(MaxActivities()) end
    local categoryInfo = D.Call(Native("GetLfgCategoryInfo"), category)
    if type(categoryInfo) == "table" and D.Plain(categoryInfo.autoChooseActivity) == true then
        return "This category needs a note in Blizzard’s Group Finder."
    end
    if not (C_LFGListRoles and type(C_LFGListRoles.SetRoles) == "function") then return "Role publishing is unavailable." end
    if entry.status == "empty" and (not Native("CreateListing") or not Native("ClearCreationTextFields"))
        or entry.status == "active" and not Equal(selected, entry.selected)
        and (not Native("UpdateListing") or not Native("CopyActiveEntryInfoToCreationFields")) then
        return "Use Blizzard’s Group Finder to publish this listing."
    end
end

function L.Get()
    local entry = Sync()
    local reason, solo = Permission(entry)
    local nativeDirty = NativeDraftOpen()
    local canRemove = reason == nil and not nativeDirty and entry.status == "active" and type(Native("RemoveListing")) == "function"
    local editorReason = reason or (nativeDirty and "Finish your draft in Blizzard’s Group Finder.")
        or (not solo and "List Myself is for solo players. Use Blizzard’s Group Finder to edit a party listing.")
        or (not entry.roles and "Your advertised roles are unavailable.")
        or (entry.status == "active" and not entry.writable and "Edit this listing in Blizzard’s Group Finder.")
    local selected, roles, style = draft and draft.selected or {}, draft and draft.roles or {}, draft and draft.style
    local actionReason = editorReason or PublishReason(entry, selected, roles, style)
    local listing
    if entry and entry.status == "active" then
        listing = { activities = Sorted(entry.selected), note = entry.note, elapsed = math.max(0, Now() - entry.observed),
            ownsClock = entry.ownsClock, roles = Copy(entry.roles) }
    end
    return { status = entry and entry.status or "unavailable", listing = listing, selected = Copy(selected), roles = Copy(roles),
        style = style, styles = Styles(),
        dirty = entry ~= nil and (not Equal(selected, entry.selected) or not Equal(roles, entry.roles)
            or style ~= (entry.options and entry.options.generalPlaystyle)),
        pending = pending ~= nil, timedOut = RequestTimedOut(), message = message, canEdit = not editorReason, canPublish = not actionReason,
        canRemove = canRemove, party = D.Party(), actionReason = actionReason }
end

function L.ToggleActivity(id)
    local view = L.Get()
    if not view.canEdit or not Activities()[id] and not draft.selected[id] then return false end
    if draft.selected[id] then draft.selected[id] = nil
    elseif #Sorted(draft.selected) < MaxActivities() then draft.selected[id] = true
    else return false end
    message = nil
    Render()
    return true
end

function L.ToggleRole(role)
    local view = L.Get()
    if not view.canEdit or not FLAGS[role] then return false end
    draft.roles[role] = not draft.roles[role] or nil
    message = nil
    Render()
    return true
end

function L.SetStyle(id)
    local view = L.Get()
    if not view.canEdit or view.status ~= "empty" then return false end
    for _, choice in ipairs(view.styles) do
        if choice.id == id then
            draft.style, message = id, nil
            Render()
            return true
        end
    end
    return false
end

function L.Reset()
    local entry = Sync()
    if not entry or pending then return false end
    Hydrate(entry)
    message = nil
    Render()
    return true
end

local function SetRoles(roles)
    local flags = {}
    for role, field in pairs(FLAGS) do flags[field] = roles[role] == true end
    return D.Call(C_LFGListRoles.SetRoles, flags) == true
end

local function Request(kind, entry)
    local api = kind == "create" and "CreateListing" or kind == "update" and "UpdateListing" or "RemoveListing"
    local request = { kind = kind, selected = Copy(draft.selected), started = Now() }
    local called, result
    mutating, pending, message = true, request, nil
    if kind == "remove" then
        called, result = pcall(Native(api))
    else
        local prepare = Native(kind == "create" and "ClearCreationTextFields" or "CopyActiveEntryInfoToCreationFields")
        local prepared, prepareResult = pcall(prepare)
        if prepared and D.Plain(prepareResult) ~= false then
            local options = Copy(entry.options)
            options.activityIDs = Sorted(request.selected)
            if kind == "create" then options.generalPlaystyle = draft.style end
            called, result = pcall(Native(api), options)
        end
    end
    result = D.Plain(result)
    local accepted = called and (result == true or (kind == "remove" and result == nil))
    if accepted and kind ~= "remove" and (not entry.liveRoles or not Equal(draft.roles, entry.roles)) and not deferredFailure then
        if D.Call(IsInGroup, LE_PARTY_CATEGORY_HOME) ~= false or not SetRoles(draft.roles) then
            request.warning = true
            message = "Blizzard accepted the listing but did not save the selected roles."
        end
    end
    if not accepted then
        pending = nil
        message = "Blizzard did not accept the listing. You can finish in the native finder."
    end
    mutating = nil
    local failed = deferredFailure
    Sync(deferredCreated, failed)
    deferredCreated, deferredFailure = nil, nil
    Render()
    return accepted and not failed or false
end

function L.Publish()
    local before = current
    local view = L.Get()
    if not view.canPublish or current.status == "active" and (not before or Changed(before, current)) then return false end
    if current.status == "active" and Equal(current.selected, draft.selected) then
        mutating = true
        local saved = SetRoles(draft.roles)
        mutating = nil
        message = not saved and "Blizzard did not save your advertised roles." or nil
        Sync(deferredCreated, deferredFailure)
        deferredCreated, deferredFailure = nil, nil
        Render()
        return saved
    end
    return Request(current.status == "active" and "update" or "create", current)
end

function L.Remove()
    local before = current
    local view = L.Get()
    if not view.canRemove or NativeDraftOpen() or not before or Changed(before, current) then return false end
    return Request("remove", current)
end

local function OnListingEvent(created, failed)
    if mutating then
        deferredCreated = deferredCreated or D.Plain(created) == true
        deferredFailure = deferredFailure or failed
        return
    end
    Sync(D.Plain(created) == true, failed)
    Render()
end

R:OnInit(function()
    local function Listen(event, handler)
        local valid = C_EventUtils and C_EventUtils.IsEventValid
        if valid then
            if D.Call(valid, event) == true then R:On(event, handler) end
        else
            -- Older client snapshots may lack either the event validity check or the event itself.
            if not pcall(R.On, R, event, handler) then pcall(R.Off, R, event, handler) end
        end
    end
    Listen("LFG_LIST_ACTIVE_ENTRY_UPDATE", OnListingEvent)
    Listen("LFG_LIST_ENTRY_CREATION_FAILED", function() OnListingEvent(false, true) end)
    for _, event in ipairs({ "LFG_LIST_ROLE_UPDATE", "LFG_LIST_AVAILABILITY_UPDATE", "LFG_LIST_ENTRY_EXPIRED_TIMEOUT",
        "LFG_LIST_ENTRY_EXPIRED_TOO_MANY_PLAYERS", "GROUP_ROSTER_UPDATE", "PARTY_LEADER_CHANGED",
        "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED" }) do
        Listen(event, function() OnListingEvent(false, false) end)
    end
end)
