-- Owns the browser's session. Listing mutations and the native editor are separate click paths.
-- Search is called only by Refresh's click/key path. Events and the age ticker
-- read public results; neither can initiate a server search or contact a player.
local R = TwichUI
local GF = R.GroupFinder
local D, M = GF.Data, GF.Model
GF.mode, GF.rows, GF.snapshot, GF.state = "groups", {}, {}, "idle"
GF.contacted = {}
local contactOrder = {}
local pending, dispatching, hooked, ticker, query, revision = false, false, false, nil, nil, 0
local MAX_RESULTS, STALE_AFTER, TIMEOUT = 500, 120, 30
local externalPending, ambiguous = false, false
local activityCache
local lastSuccessfulActivities
local previousMode
local liveTimer, liveQuery, liveFull
local recruitSeen, recruitOrder, recruitPulse = {}, {}, 0
local function Now() return GetTime() end
local function Shown() return GF.Window and GF.Window.IsShown() end
local function Render() if Shown() then R.Perf.Call("groupFinder.render", GF.Window.Render) end end
local function Copy(t)
    local out = {}
    for k, v in pairs(t or {}) do out[k] = type(v) == "table" and Copy(v) or v end
    return out
end
local function WhisperAPI()
    return ChatFrameUtil and ChatFrameUtil.SendTell or ChatFrame_SendTell
end
function GF.PlayRecruitSound(choice)
    local file = M.SOUND_FILES[choice or M.GetOption("recruitSound")]
    if not file or not (PlaySoundFile and R.SoundPath) then return false end
    local ok, played = pcall(PlaySoundFile, R:SoundPath(file), "SFX")
    return ok and played == true
end

local function RecruitMatches(notify)
    if GF.mode ~= "players" or not M.GetOption("recruitAlerts") or GF.state ~= "ready" or not Shown() then return end
    local opts = { recruitTank = M.GetOption("recruitTank"), recruitHealer = M.GetOption("recruitHealer"), recruitDamage = M.GetOption("recruitDamage") }
    local matched, other, play = {}, {}, false
    for _, row in ipairs(GF.rows) do
        local reason, signature = M.RecruitMatch(row, GF.filters.roles, opts)
        row.recruitMatch = reason
        if reason then
            local key = row.identity .. "\001" .. signature
            if not recruitSeen[key] then
                recruitSeen[key] = true
                recruitOrder[#recruitOrder + 1] = key
                if #recruitOrder > MAX_RESULTS * 2 then recruitSeen[table.remove(recruitOrder, 1)] = nil end
                if notify then
                    recruitPulse = recruitPulse + 1
                    row.recruitPulse, row.recruitTime = recruitPulse, Now()
                    row.recruitUnread = true
                    play = true
                end
            end
            matched[#matched + 1] = row
        else
            other[#other + 1] = row
        end
    end
    if play then GF.PlayRecruitSound() end
    if M.GetOption("recruitPrioritize") and #matched > 0 then
        for i, row in ipairs(matched) do GF.rows[i] = row end
        for i, row in ipairs(other) do GF.rows[#matched + i] = row end
    end
end

local function Refilter(notify)
    local anchor = notify and GF.Window and GF.Window.ScrollAnchor and GF.Window.ScrollAnchor()
    GF.party = D.Party()
    GF.availableCount = 0
    for _, row in ipairs(GF.snapshot) do
        if row.solo == (GF.mode == "players") and not row.hasSelf then GF.availableCount = GF.availableCount + 1 end
    end
    GF.rows = M.Filter(GF.snapshot, GF.filters, GF.mode, GF.party)
    local adventure = R.Adventure
    if GF.mode == "groups" and GF.filters and GF.filters.sort == "default" and GF.Window and GF.Window.IsEmbedded
        and GF.Window.IsEmbedded() and adventure and adventure.active and adventure.GroupLevelFit then
        -- Keep the normal ordering within each tier and compute relevance once per listing.
        local tiers, level = { {}, {}, {}, {} }, adventure.Recommend.Level()
        for _, row in ipairs(GF.rows) do
            local _, _, rank = adventure.GroupLevelFit(row, level)
            tiers[rank][#tiers[rank] + 1] = row
        end
        local index = 0
        for _, tier in ipairs(tiers) do
            for _, row in ipairs(tier) do index = index + 1; GF.rows[index] = row end
        end
    end
    GF.UpdateQueryDirty()
    local previous, selected = GF.selected, nil
    for _, row in ipairs(GF.rows) do
        row.recruitMatch = nil
        row.contacted = row.identity and GF.contacted[row.identity] or nil
        if previous and previous.identity and row.id == previous.id and row.identity == previous.identity then selected = row end
    end
    GF.selected = selected
    RecruitMatches(notify)
    if anchor and GF.Window.RestoreScroll then GF.Window.RestoreScroll(anchor, GF.rows) end
    Render()
end
GF.Refilter = function(notify) R.Perf.Call("groupFinder.filter", Refilter, notify) end

local function CancelLive()
    if liveTimer then liveTimer:Cancel(); liveTimer = nil end
    liveQuery, liveFull = nil, nil
end

local function Invalidate(message)
    revision = revision + 1
    CancelLive()
    pending, query = false, nil
    GF.state, GF.message = "stale", message or "Search results changed elsewhere. Refresh to use this browser."
    Render()
end

-- C_LFGList has one shared result set and no request token. The hook detects
-- foreign dispatches it observes. Once requests overlap, untagged events
-- cannot reliably drain or disambiguate them during this UI session.
local function AttachSearch()
    if hooked or not (C_LFGList and type(C_LFGList.Search) == "function") then return end
    hooked = true
    hooksecurefunc(C_LFGList, "Search", function()
        if not dispatching then
            ambiguous = ambiguous or pending or externalPending
            externalPending = true
            if query or pending then Invalidate(ambiguous and "Shared searches overlapped. Reload UI, then search again." or nil) end
        end
    end)
end

local catalogActivities, catalogSource
function GF.GetActivities()
    if not activityCache then activityCache = D.Activities() end
    local adventure = R.Adventure
    if not (adventure and adventure.active and adventure.Recommend and adventure.Recommend.IsListingActivityAvailable
        and GF.Window and GF.Window.IsEmbedded and GF.Window.IsEmbedded()) then
        return activityCache
    end
    if activityCache ~= catalogSource then
        catalogSource, catalogActivities = activityCache, {}
        for _, activity in ipairs(activityCache) do
            if adventure.Recommend.IsListingActivityAvailable(activity) then catalogActivities[#catalogActivities + 1] = activity end
        end
    end
    return catalogActivities
end
local function SelectedActivities()
    local selected, filters = {}, GF.filters and GF.filters.activities or {}
    if GF.filters and GF.filters.activitiesNone then return selected end
    local all = next(filters) == nil
    for _, activity in ipairs(GF.GetActivities()) do
        if all or filters[activity.id] then selected[activity.id] = true end
    end
    return selected
end
function GF.UpdateQueryDirty()
    local selected = SelectedActivities()
    GF.queryDirty = lastSuccessfulActivities == nil
    if not GF.queryDirty then
        for id in pairs(selected) do if not lastSuccessfulActivities[id] then GF.queryDirty = true; break end end
        if not GF.queryDirty then
            for id in pairs(lastSuccessfulActivities) do if not selected[id] then GF.queryDirty = true; break end end
        end
    end
    return GF.queryDirty
end
function GF.HiddenFilterCount()
    local f, count = GF.filters or {}, 0
    if GF.mode == "players" then for _, on in pairs(f.classes or {}) do if on then count = count + 1 end end end
    for _, key in ipairs({ "playstyle", "maxAge", "friendsOnly", "guildOnly" }) do if f[key] then count = count + 1 end end
    if f.sort and f.sort ~= "default" then count = count + 1 end
    return count
end
local function StoreFilters(filters)
    GF.filters = previousMode and M.Sanitize(filters) or M.Set(GF.mode, filters)
end
function GF.ClearFilters()
    local filters = M.Defaults(GF.mode)
    filters.activities = Copy(GF.filters and GF.filters.activities)
    filters.activitiesNone = GF.filters and GF.filters.activitiesNone == true or false
    StoreFilters(filters)
    GF.message = "Local filters cleared. Dungeon selection kept."
    GF.Refilter()
end
local function UpdatedAge()
    if not GF.lastSuccess then return nil end
    local seconds = math.max(0, Now() - (GF.lastLive or GF.lastSuccess))
    if seconds < 60 then return "<1m" end
    if seconds < 3600 then return math.floor(seconds / 60) .. "m" end
    return math.floor(seconds / 3600) .. "h"
end
function GF.GetLiveStatus()
    if not M.GetOption("liveUpdates") then return nil end
    if GF.state == "searching" then return "Searching…" end
    if liveTimer then return "Updating…" end
    if GF.state == "ready" then return "Live updates" end
    return "Live updates paused"
end
function GF.SetOption(key, value)
    if not M.SetOption(key, value) then return false end
    if key == "liveUpdates" or key == "liveInterval" then CancelLive() end
    if Shown() then GF.Refilter() end
    return true
end
function GF.GetStatus()
    GF.UpdateQueryDirty()
    local updated = UpdatedAge()
    local suffix = updated and " · Updated " .. updated .. " ago" or ""
    if GF.state == "searching" then return GF.lastSuccess and "Previous results · Searching…" or "Searching…", "Waiting for the selected dungeon query. Local filter changes do not start another search." end
    if GF.state == "failed" then return "Search failed" .. suffix, GF.message or "Refresh to retry. Previous results are kept." end
    local old = GF.lastSuccess and Now() - GF.lastSuccess > STALE_AFTER
    if GF.state == "stale" or old then
        return "Stale" .. suffix, old and "These results are over two minutes old. Refresh before contacting a listing."
            or GF.message or "Refresh before contacting a listing."
    end
    if GF.state == "idle" then return "Ready to search", GF.message or "Choose dungeons, then search." end
    if GF.queryDirty then return "Selection changed · Search", "Showing loaded results only. Search selected dungeons to fetch this selection." end
    return updated and "Updated " .. updated .. " ago" or "Ready to search", GF.message
end
function GF.GetPresets()
    local names = {}
    for name in pairs(M.GetPresets(GF.mode)) do names[#names + 1] = name end
    table.sort(names)
    return names
end
function GF.SetMode(mode)
    mode = mode == "players" and "players" or "groups"
    previousMode = nil
    GF.mode, GF.filters, GF.selected = mode, M.Get(mode), nil
    M.Settings().mode = mode
    GF.Refilter()
end
function GF.ChangeFilter(key, value)
    if key == "activities" then return GF.SetActivities(value, false) end
    local filters = Copy(GF.filters or M.Get(GF.mode))
    filters[key] = value
    StoreFilters(filters)
    GF.Refilter()
end
function GF.SetActivities(selected, none)
    local filters = Copy(GF.filters)
    filters.activities, filters.activitiesNone = Copy(selected), none == true
    StoreFilters(filters)
    GF.message = none and "Choose at least one dungeon to search." or "Dungeon selection changed. Search to fetch this selection."
    GF.Refilter()
end
-- Journal shortcuts search in a temporary browsing session. Back, a mode change or closing
-- restores the normal browser. A contextual click never initiates a native search.
function GF.SetContextActivities(selected)
    if type(selected) ~= "table" or not next(selected) then return false end
    previousMode = previousMode or GF.mode
    GF.mode, GF.filters, GF.selected = "groups", M.Defaults(), nil
    GF.filters.activities = M.Sanitize({ activities = selected }).activities
    GF.message = "Adventure scope selected. Search to fetch groups."
    GF.Refilter()
    return true
end
function GF.HasContext()
    return previousMode ~= nil
end
local function RestoreContext()
    if not previousMode then return end
    GF.mode, previousMode = previousMode, nil
    GF.filters, GF.selected = M.Get(GF.mode), nil
    GF.message = "Saved browsing filters restored."
end
function GF.ClearContext()
    RestoreContext()
    GF.Refilter()
end
function GF.RecruitUnread()
    if GF.mode ~= "players" or GF.state ~= "ready" or not M.GetOption("recruitAlerts") then return 0 end
    local count, first = 0
    for i, row in ipairs(GF.rows) do
        if row.recruitMatch and row.recruitUnread then
            count = count + 1
            first = first or i
        end
    end
    return count, first
end

function GF.Select(id)
    for _, row in ipairs(GF.rows) do
        if row.id == id then
            row.recruitUnread = nil
            GF.selected = row
            Render()
            return
        end
    end
end

function GF.OpenRecruitMatch(identity)
    local count, index = GF.RecruitUnread()
    if count > 0 and identity then
        index = nil
        for i, row in ipairs(GF.rows) do
            if row.identity == identity and row.recruitMatch and row.recruitUnread then index = i; break end
        end
    end
    if not index then return false end
    if GF.Window and GF.Window.RevealRow then GF.Window.RevealRow(index) end
    GF.Select(GF.rows[index].id)
    return true
end
function GF.SavePreset(name)
    local ok, reason = M.SavePreset(GF.mode, name, GF.filters)
    GF.message = ok and "Preset saved." or reason
    Render()
    return ok, reason
end
function GF.LoadPreset(name)
    local filters, reason = M.LoadPreset(GF.mode, name, GF.GetActivities())
    if not filters then GF.message = reason; Render(); return false end
    if previousMode then previousMode = nil; M.Settings().mode = GF.mode end
    GF.filters, GF.message = filters, "Preset loaded."
    GF.Refilter()
    return true
end
function GF.DeletePreset(name)
    local ok = M.DeletePreset(GF.mode, name)
    GF.message = ok and "Preset removed." or "Preset unavailable."
    Render()
    return ok
end

function GF.Refresh()
    if not Shown() or pending or (GF.Window.IsListingShown and GF.Window.IsListingShown()) then return false end
    if ambiguous then
        Invalidate("Shared searches overlapped or timed out. Reload UI, then search again.")
        return false
    end
    if externalPending then
        GF.message = "Wait for the pending search, or reload UI and search again."
        Render(); return false
    end
    if GF.filters.activitiesNone then GF.message = "Choose at least one dungeon to search."; Render(); return false end
    if InCombatLockdown and InCombatLockdown() then GF.message = "Refresh after combat."; Render(); return false end
    AttachSearch()
    if not hooked then GF.message = "The Group Finder search API is unavailable."; Render(); return false end
    activityCache = nil
    local activities, category, selected = GF.GetActivities(), nil, {}
    local filters = GF.filters.activities or {}
    local hasSelection = next(filters) ~= nil
    for _, activity in ipairs(activities) do
        if (not hasSelection or filters[activity.id]) and (not category or category == activity.categoryID) then
            category = category or activity.categoryID
            selected[#selected + 1] = activity.id
        end
    end
    if not category or #selected == 0 then
        GF.message = "No selected dungeons are available. Choose dungeons and try again."
        Render(); return false
    end
    revision = revision + 1
    CancelLive()
    query = { revision = revision, activities = Copy(selected), categoryID = category, started = Now() }
    query.scope = {}
    for _, id in ipairs(selected) do query.scope[id] = true end
    pending, GF.state, GF.message = true, "searching", nil
    dispatching = true
    local ok = pcall(C_LFGList.Search, category, 0, 0, nil, false, nil, selected)
    dispatching = false
    if not ok then
        pending, query = false, nil
        GF.state, GF.message = "failed", "Search could not start. Click Refresh to try again."
    end
    Render()
    return ok
end

local function InScope(row)
    for _, id in ipairs(row.activities) do
        if query.scope[id] then return true end
    end
    return false
end

local function CopyMatchCue(current, previous)
    if previous and previous.identity == current.identity then
        current.recruitPulse, current.recruitTime = previous.recruitPulse, previous.recruitTime
        current.recruitUnread = previous.recruitUnread
    end
end

local function RefreshOwnedBatch()
    local scheduled, readAll = liveQuery, liveFull
    liveTimer, liveQuery, liveFull = nil, nil, nil
    if not Shown() or scheduled ~= query or GF.state ~= "ready" or pending then return end
    if not M.GetOption("liveUpdates") or Now() - GF.lastSuccess > STALE_AFTER then Render(); return end
    if not readAll then
        GF.lastLive = Now()
        GF.Refilter(true)
        return
    end
    local results, ids, unavailable = D.Results()
    if not results then Render(); return end
    local old, nextRows = {}, {}
    for _, r in ipairs(GF.snapshot) do old[r.id] = r end
    for _, r in ipairs(results) do
        if not InScope(r) then
            Invalidate("Live results differ from the requested dungeons. Search to try again.")
            return
        end
        local previous = old[r.id]
        if previous and previous.identity and not r.identity then
            nextRows[#nextRows + 1] = previous
        else
            CopyMatchCue(r, previous)
            nextRows[#nextRows + 1] = r
        end
    end
    query.members = {}
    for _, id in ipairs(ids) do
        query.members[id] = true
        if unavailable[id] and old[id] then nextRows[#nextRows + 1] = old[id] end
    end
    GF.snapshot, GF.lastLive = nextRows, Now()
    GF.Refilter(true)
end

local function QueueLive(readAll)
    if not Shown() or not query or pending or externalPending or GF.state ~= "ready" then return end
    if not M.GetOption("liveUpdates") or not (C_Timer and C_Timer.NewTimer) then return end
    liveFull = liveFull or readAll
    if liveTimer then return end
    liveQuery = query
    liveTimer = C_Timer.NewTimer(M.GetOption("liveInterval"), R.Perf.Wrap("groupFinder.liveBatch", RefreshOwnedBatch))
    if GF.Window.UpdateStatus then GF.Window.UpdateStatus() end
end

local function ResultsReceived()
    externalPending = false
    -- A terminal event cannot replace a committed batch. The Search hook handles
    -- observed foreign dispatches, and the per-listing events enrich owned results.
    if not pending or not query then return end
    local results, ids = D.Results()
    if not results then
        pending, query = false, nil
        GF.state, GF.message = "failed", "Search results unavailable. Click Refresh to retry."
        Render(); return
    end
    for _, row in ipairs(results) do
        if not InScope(row) then
            Invalidate("Results differ from the requested dungeons. Refresh to try again.")
            return
        end
    end
    local previous = {}
    for _, row in ipairs(GF.snapshot) do
        if row.recruitPulse then previous[row.id] = row end
    end
    GF.snapshot = {}
    for i = 1, math.min(#results, MAX_RESULTS) do
        local row = results[i]
        CopyMatchCue(row, previous[row.id])
        GF.snapshot[i] = row
    end
    query.members = {}
    for _, id in ipairs(ids) do query.members[id] = true end
    pending = false
    lastSuccessfulActivities = {}
    for _, id in ipairs(query.activities) do lastSuccessfulActivities[id] = true end
    GF.lastSuccess, GF.lastLive, GF.state, GF.message = Now(), nil, "ready", nil
    GF.Refilter(true)
end
local function SearchFailed(reason)
    externalPending = false
    if not pending then return end
    pending, query = false, nil
    GF.state, GF.message = "failed", "Search failed. Click Refresh to retry."
    reason = D.Plain(reason)
    if type(reason) == "string" and reason ~= "" then GF.message = "Search failed · " .. reason:sub(1, 160) end
    Render()
end
local function ResultUpdated(id)
    id = D.Plain(id)
    if not Shown() or not query or pending or type(id) ~= "number" or GF.state ~= "ready" then return end
    -- Unknown IDs may have joined the client's published result set. Re-read that set,
    -- rather than trusting an individual notification as proof of membership.
    if not query.members[id] then QueueLive(true); return end
    local current, status = D.Read(id)
    for i, old in ipairs(GF.snapshot) do
        if old.id == id then
            -- The client can announce a change before all fields are readable.
            -- Keep the displayed row, but ContactCheck always validates live data.
            if status == "unavailable" or (current and old.identity and not current.identity) then
                if GF.selected and GF.selected.id == id then Render() end
                return
            end
            if current and InScope(current) and (not old.identity or current.identity == old.identity) then
                if not M.GetOption("liveUpdates") then return end
                CopyMatchCue(current, old)
                GF.snapshot[i] = current
                QueueLive(false)
            else
                table.remove(GF.snapshot, i)
                query.members[id] = nil
                GF.Refilter(true)
            end
            return
        end
    end
    -- An ID published by the owned search can become readable after the batch.
    if current and InScope(current) and #GF.snapshot < MAX_RESULTS and M.GetOption("liveUpdates") then
        GF.snapshot[#GF.snapshot + 1] = current
        QueueLive(false)
    end
end

local function ContactCheck(kind, row)
    if kind ~= "whisper" and kind ~= "invite" then return "That contact action is unavailable." end
    row = row or GF.selected
    if not row then return "Select a listing first." end
    if pending or GF.state == "searching" then return "Wait for the search to finish." end
    if GF.lastSuccess and Now() - GF.lastSuccess > STALE_AFTER then return "These results are over two minutes old. Refresh first." end
    if GF.state == "failed" then return "The search failed. Refresh before contacting a listing." end
    if not query then return "Another search replaced these results. Refresh first." end
    if GF.state ~= "ready" then return "Refresh before contacting a listing." end
    if not row.identity then return "The listing identity is unavailable. Refresh and select it again." end
    local live = D.Read(row.id)
    if not live then return "This listing is no longer available. Refresh first." end
    if not live.identity then return "The listing identity is unavailable. Refresh and select it again." end
    if live.identity ~= row.identity or live.leader ~= row.leader then return "This listing changed. Refresh and select it again." end
    if not InScope(live) then return "This listing changed dungeons. Refresh first." end
    if live.hasSelf then return "This is your own listing." end
    if live.actionable ~= true then return "The game's listing validity data is unavailable. Refresh first." end
    -- Forever's native full names can contain spaces. Pass the verified native
    -- name through unchanged, while rejecting empty, formatting and control text.
    if type(live.leader) ~= "string" or not live.leader:find("%S") or live.leader:find("[|%c]") then
        return "The contact target is unavailable."
    end
    if kind == "invite" then
        if GF.mode ~= "players" or not live.solo then return "Select a solo player to invite." end
        if not (C_PartyInfo and type(C_PartyInfo.InviteUnit) == "function") then return "The game's invite action is unavailable." end
        local combat, raid, grouped = D.Call(InCombatLockdown), D.Call(IsInRaid), D.Call(IsInGroup)
        if combat == true then return "Invite after combat." end
        if combat ~= false then return "Combat status is unavailable." end
        if raid == true then return "Invites here require a five-player party." end
        if raid ~= false or (grouped ~= true and grouped ~= false) then return "Party status is unavailable." end
        if grouped then
            local count = D.Call(GetNumGroupMembers)
            if type(count) ~= "number" then return "Party size is unavailable." end
            if count >= 5 then return "Your party is full." end
            if D.Call(UnitIsGroupLeader, "player") ~= true and D.Call(UnitIsGroupAssistant, "player") ~= true then
                return "Only the party leader or an assistant can invite."
            end
        end
        local party = D.Party()
        if party.canInvite ~= true then return "Invite eligibility is unavailable." end
        return nil, live
    end
    if type(WhisperAPI()) ~= "function" then return "The game's whisper action is unavailable." end
    return nil, live
end
function GF.ContactReason(kind, row)
    return (ContactCheck(kind, row))
end
function GF.CanContact(kind, row)
    local reason, live = ContactCheck(kind, row)
    return reason == nil, live
end
function GF.Contact(kind)
    if kind ~= "invite" and kind ~= "whisper" then return false end
    local reason, row = ContactCheck(kind)
    if reason then
        GF.message = reason
        Render(); return false
    end
    local ok
    if kind == "invite" then ok = pcall(C_PartyInfo.InviteUnit, row.leader)
    else ok = pcall(WhisperAPI(), row.leader) end
    if ok then
        -- The marker records intentional contact, never delivery/acceptance.
        -- Opening an empty whisper alone is not a sent message.
        if kind == "invite" then GF.MarkContact(row.identity, "Invite requested") end
        GF.message = kind == "invite" and "Invitation requested." or "Whisper opened."
    else GF.message = "The game could not complete that action." end
    GF.Refilter()
    return ok
end

local function Tick()
    if not Shown() then return end
    if pending and query and Now() - query.started >= TIMEOUT then
        SearchFailed()
        externalPending = true
        GF.message = "Timed out. Wait for completion or reload UI, then refresh."
        Render()
    elseif GF.state == "ready" and GF.lastSuccess and Now() - GF.lastSuccess > STALE_AFTER then
        CancelLive()
        GF.state, GF.message = "stale", "Results are old. Refresh before contacting a listing."
        Render(); return
    end
    if (GF.filters.maxAge or GF.filters.needsRole) and not pending and GF.state == "ready" then GF.Refilter()
    elseif GF.Window.UpdateStatus then GF.Window.UpdateStatus() end
end
function GF.OnWindowHidden()
    if ticker then ticker:Cancel(); ticker = nil end
    CancelLive()
    RestoreContext()
end
function GF.Close()
    GF.OnWindowHidden()
    -- Embedded in the Adventure Center, closing the browser closes the window around it.
    local embedded = GF.Window and GF.Window.IsEmbedded and GF.Window.IsEmbedded()
    if GF.Window then GF.Window.Hide() end
    if embedded and R.Adventure and R.Adventure.Window then R.Adventure.Window.Hide() end
end
function GF.ReturnToNative()
    GF.Close()
    if LFGParentFrame then
        if ShowUIPanel then ShowUIPanel(LFGParentFrame) else LFGParentFrame:Show() end
    end
end
function GF.OpenNativeListing()
    if InCombatLockdown and D.Call(InCombatLockdown) ~= false then return false end
    if not LFGVanilla_ShowFrame and C_AddOns and C_AddOns.LoadAddOn then
        pcall(C_AddOns.LoadAddOn, "Blizzard_GroupFinder_VanillaStyle")
    end
    if type(LFGVanilla_ShowFrame) ~= "function" or not LFGParentFrame then return false end
    local ok = pcall(LFGVanilla_ShowFrame, 1)
    if not ok or not LFGParentFrame:IsShown() then return false end
    if Shown() then GF.Close() end
    return true
end
-- host: the Adventure Center page that embeds the browser. Without one, an enabled Adventure Center opens on its
-- Group Finder page; a disabled one leaves the standalone window exactly as before.
function GF.Open(host)
    if not host and R.Adventure and R.Adventure.Enabled and R.Adventure.Enabled() and R.Adventure.Window then
        return R.Adventure.Open("groupFinder")
    end
    if InCombatLockdown and InCombatLockdown() then return false, "Open the Group Finder after combat." end
    RestoreContext()
    AttachSearch()
    activityCache = nil
    GF.filters = M.Get(GF.mode)
    GF.party = D.Party()
    if LFGParentFrame and LFGParentFrame:IsShown() then
        if HideUIPanel then HideUIPanel(LFGParentFrame) else LFGParentFrame:Hide() end
    end
    GF.Window.Show(host)
    if not ticker and C_Timer and C_Timer.NewTicker then ticker = C_Timer.NewTicker(1, R.Perf.Wrap("groupFinder.age", Tick)) end
    GF.Refilter()
    return true
end

local entry
local function AttachNative()
    AttachSearch()
    if entry or not LFGBrowseFrame then return end
    entry = R.FrameLook.Button(LFGBrowseFrame, "TwichUI Browse", 124, "secondary", function() GF.Open() end)
    entry:SetHeight(24)
    entry:SetPoint("TOPRIGHT", LFGBrowseFrame, "TOPRIGHT", -12, -28)
    if LFGParentFrame and LFGParentFrame.HookScript then
        LFGParentFrame:HookScript("OnShow", function() if Shown() then GF.Close() end end)
    end
end
function GF.MarkContact(identity, label)
    if not GF.contacted[identity] then
        contactOrder[#contactOrder + 1] = identity
        if #contactOrder > MAX_RESULTS then GF.contacted[table.remove(contactOrder, 1)] = nil end
    end
    GF.contacted[identity] = label
end
local function WhisperSent(_, target)
    target = D.Plain(target)
    if type(target) ~= "string" or not query or GF.state ~= "ready" then return end
    for _, row in ipairs(GF.snapshot) do
        if row.identity and row.leader == target and GF.CanContact("whisper", row) then GF.MarkContact(row.identity, "Whispered") end
    end
    GF.Refilter()
end

R:OnInit(function()
    GF.mode = M.Settings().mode == "players" and "players" or "groups"
    GF.filters, GF.party = M.Get(GF.mode), D.Party()
    AttachNative()
    R:On("ADDON_LOADED", function(name) if name == "Blizzard_GroupFinder_VanillaStyle" then AttachNative() end end)
    R:On("LFG_LIST_SEARCH_RESULTS_RECEIVED", R.Perf.Wrap("groupFinder.results", ResultsReceived))
    R:On("LFG_LIST_SEARCH_FAILED", SearchFailed)
    R:On("LFG_LIST_SEARCH_RESULT_UPDATED", R.Perf.Wrap("groupFinder.results", ResultUpdated))
    R:On("LFG_LIST_UPDATE_SEARCH_RESULTS", function() QueueLive(true) end)
    for _, event in ipairs({ "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED", "ROLE_CHANGED_INFORM", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED" }) do
        R:On(event, function() if Shown() then GF.Refilter() end end)
    end
    R:On("LFG_LIST_AVAILABILITY_UPDATE", function() activityCache = nil; if Shown() then GF.Refilter() end end)
    local zoneQueued = false
    for _, event in ipairs({ "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS" }) do
        R:On(event, function()
            if not Shown() or zoneQueued then return end
            zoneQueued = true
            C_Timer.After(0, function()
                zoneQueued = false
                -- Run after GroupFinderZones clears its shared same-area cache.
                if Shown() then GF.Refilter() end
            end)
        end)
    end
    R:On("CHAT_MSG_WHISPER_INFORM", WhisperSent)
end)

_G.BINDING_NAME_TWICHUI_GROUP_FINDER_REFRESH = "Refresh TwichUI Group Finder"
R.Perf.Gauge("groupFinder.results", { label = "Group Finder retained listings", unit = "count", kind = "cache", read = function() return #GF.snapshot end })
R.Perf.Gauge("groupFinder.shown", { label = "Group Finder shown", unit = "bool", kind = "state", read = function() return Shown() and 1 or 0 end })
