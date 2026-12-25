-- Performance Observatory: recording. The capture itself is TwichUI_Diagnostics' (frames, operation timings, events,
-- memory, errors). This adds the recording modes, a context timeline, bookmarks and the saved sessions that
-- tools/diagnostics_export.py reads (docs/observatory-capture.md). Nothing is registered or scripted until you record.
local R = TwichUI
local DL = R.DevLab
local O = DL.Observatory
local St = O.Stats

O.SCHEMA = 1
O.KEEP = 5                 -- saved sessions
O.MAX_EVENTS = 600
O.MAX_BOOKMARKS = 30
O.BEFORE, O.AFTER = 30, 10 -- seconds of the timeline kept around a bookmark
O.SAVED_BUCKETS = 1800     -- the saved timeline: one second each up to 30 minutes, then merged

-- What each mode asks of the capture engine. An empty filter times no operation at all.
O.MODES = {
    { key = "passive", name = "Passive", minutes = 120, memorySeconds = 60, gaugeSeconds = 30, filter = {}, gauges = { "core" },
        what = "Long sessions: frame times, memory, errors and context. No operation timing.",
        cost = "Lowest: a few client reads each frame, a memory read every minute (a small hitch)." },
    { key = "diagnostic", name = "Diagnostic", minutes = 90, memorySeconds = 30, gaugeSeconds = 10,
        what = "The default for a dungeon: module timings, event activity and the timeline.",
        cost = "Low: bookkeeping around each TwichUI operation, a memory read every 30 seconds." },
    { key = "deep", name = "Deep profiling", minutes = 10, memorySeconds = 10, gaugeSeconds = 2, stacks = true,
        what = "A short look at one problem: slow calls keep their call path.",
        cost = "Affects what it measures: call paths, frequent memory reads and gauges. Ten minutes at most." },
}

function O.Mode(key)
    for _, m in ipairs(O.MODES) do if m.key == key then return m end end
end

local function Kit()
    if not R.DiagnosticsKit and C_AddOns and C_AddOns.LoadAddOn then pcall(C_AddOns.LoadAddOn, "TwichUI_Diagnostics") end
    local DX = R.DiagnosticsKit
    if DX and DX.PRESETS and not DX.observatoryPresets then
        DX.observatoryPresets = true
        for _, m in ipairs(O.MODES) do
            DX.PRESETS[#DX.PRESETS + 1] = { key = "observatory-" .. m.key, name = "Observatory: " .. m.name, mode = "standard",
                minutes = m.minutes, maxMinutes = m.minutes, memorySeconds = m.memorySeconds, gaugeSeconds = m.gaugeSeconds,
                filter = m.filter, gauges = m.gauges, stacks = m.stacks, hidden = true, what = m.what, cost = m.cost }
        end
    end
    return DX
end
O.Kit = Kit

function O.DB()
    TwichUIDeveloperLabDB = type(TwichUIDeveloperLabDB) == "table" and TwichUIDeveloperLabDB or {}
    local db = TwichUIDeveloperLabDB.observatory
    if type(db) ~= "table" or db.schema ~= O.SCHEMA then
        db = { schema = O.SCHEMA, sessions = {}, settings = {} }
        TwichUIDeveloperLabDB.observatory = db
    end
    db.sessions, db.settings = db.sessions or {}, db.settings or {}
    return db
end

local live      -- the session being recorded
local frame
local serial = 0
local listeners = {}
function O.OnChange(fn) listeners[#listeners + 1] = fn end
local function Changed() for _, fn in ipairs(listeners) do local ok, err = pcall(fn) if not ok then R.Fault("observatory", err) end end end

function O.Live() return live end
function O.State()
    if not live then return "stopped" end
    local DX = R.DiagnosticsKit
    return DX.Paused() and "paused" or "recording"
end

local function Secret(v) return issecretvalue ~= nil and issecretvalue(v) or false end
local function Plain(v) if v == nil or Secret(v) then return nil end return v end

-- seconds since the recording began, on the capture's clock
local function At()
    local DX = R.DiagnosticsKit
    return math.floor((DX.Now() - live.t0) * 100 + 0.5) / 100
end

---------------------------------------------------------------------------
-- The context timeline
---------------------------------------------------------------------------
function O.Event(cat, kind, detail)
    if not live then return end
    if #live.timeline >= O.MAX_EVENTS then live.timelineDropped = live.timelineDropped + 1 return end
    live.timeline[#live.timeline + 1] = { t = At(), cat = tostring(cat), kind = tostring(kind),
        detail = detail ~= nil and tostring(detail):sub(1, 120) or nil }
end

local function Count(name) live.eventCounts[name] = (live.eventCounts[name] or 0) + 1 end

local function Instance()
    if not GetInstanceInfo then return nil end
    local name, kind, difficulty, difficultyName = GetInstanceInfo()
    return Plain(kind) or "?", Plain(difficultyName) or tostring(Plain(difficulty) or "?"), kind ~= "none" and Plain(name) or nil
end

local function Group()
    local n = GetNumGroupMembers and Plain(GetNumGroupMembers()) or 0
    local roles = {}
    if n > 1 and UnitGroupRolesAssigned then
        for i = 0, n - 1 do
            local role = Plain(UnitGroupRolesAssigned(i == 0 and "player" or "party" .. i))
            if role then roles[#roles + 1] = tostring(role):sub(1, 1) end
        end
        table.sort(roles)
    end
    return n, table.concat(roles)
end

local function Context()
    local kind, difficulty, name = Instance()
    return { instance = name or kind, difficulty = difficulty, group = (Group()) }
end

-- events only counted (too frequent to list)
local COUNTED = { SPELL_UPDATE_COOLDOWN = true, ACTIONBAR_UPDATE_COOLDOWN = true, ACTIONBAR_SLOT_CHANGED = true,
    ACTIONBAR_UPDATE_STATE = true, ACTIONBAR_UPDATE_USABLE = true, SPELL_UPDATE_CHARGES = true,
    UNIT_SPELLCAST_SUCCEEDED = true, UNIT_SPELLCAST_START = true, UNIT_SPELLCAST_CHANNEL_START = true,
    SPELL_ACTIVATION_OVERLAY_GLOW_SHOW = true }
local LISTED = {
    PLAYER_REGEN_DISABLED = { "combat", "start" }, PLAYER_REGEN_ENABLED = { "combat", "end" },
    PLAYER_DEAD = { "player", "died" }, PLAYER_ALIVE = { "player", "alive" }, PLAYER_UNGHOST = { "player", "resurrected" },
    ENCOUNTER_START = { "instance", "encounter start" }, ENCOUNTER_END = { "instance", "encounter end" },
    LFG_COMPLETION_REWARD = { "instance", "dungeon complete" }, PLAYER_ENTERING_WORLD = { "instance", "entered" },
    GROUP_ROSTER_UPDATE = { "group", "changed" },
    ADDON_ACTION_BLOCKED = { "error", "action blocked" }, ADDON_ACTION_FORBIDDEN = { "error", "action forbidden" },
    ADDON_RESTRICTION_STATE_CHANGED = { "restriction", "changed" },
    ACTIONBAR_PAGE_CHANGED = { "actionbar", "page" }, UPDATE_SHAPESHIFT_FORM = { "actionbar", "form" },
    UPDATE_BONUS_ACTIONBAR = { "actionbar", "bonus bar" }, UPDATE_OVERRIDE_ACTIONBAR = { "actionbar", "override bar" },
    UPDATE_VEHICLE_ACTIONBAR = { "actionbar", "vehicle bar" }, PLAYER_SPECIALIZATION_CHANGED = { "player", "specialization" },
}

local function OnEvent(_, event, a1, a2)
    if event == "PLAYER_LOGOUT" then O.Stop("logout") return end
    if not live then return end
    if COUNTED[event] then Count(event) return end
    local what = LISTED[event]
    if not what then return end
    Count(event)
    local detail
    if event == "PLAYER_ENTERING_WORLD" then
        local kind, difficulty, name = Instance()
        detail = (name or kind or "?") .. (kind ~= "none" and (" (" .. tostring(difficulty) .. ")") or "")
    elseif event == "GROUP_ROSTER_UPDATE" then
        local n, roles = Group()
        detail = n .. (roles ~= "" and (" " .. roles) or "")
        if detail == live.group then return end
        live.group = detail
    elseif event == "ENCOUNTER_START" or event == "ENCOUNTER_END" then
        detail = tostring(Plain(a2) or Plain(a1) or "?")
    elseif event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        detail = tostring(Plain(a1) or "?") .. " " .. tostring(Plain(a2) or "?")
    elseif event == "ADDON_RESTRICTION_STATE_CHANGED" then
        detail = tostring(Plain(a1)) .. "=" .. tostring(Plain(a2))
    elseif event == "ACTIONBAR_PAGE_CHANGED" then
        detail = GetActionBarPage and tostring(Plain(GetActionBarPage())) or nil
    end
    O.Event(what[1], what[2], detail)
end

---------------------------------------------------------------------------
-- Where the session was made
---------------------------------------------------------------------------
function O.Client()
    local out = { flavor = R.Client and R.Client.flavor or "forever", project = WOW_PROJECT_ID }
    if GetBuildInfo then
        local v, build, _, toc = GetBuildInfo()
        out.version, out.build, out.interface = v, build, toc
    end
    return out
end

local function Meta(field) return R.DiagnosticsKit.Metadata("!!!TwichUI", field) end

local function Display()
    local DX, out = R.DiagnosticsKit, {}
    if GetPhysicalScreenSize then out.width, out.height = GetPhysicalScreenSize() end
    out.uiScale = UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or nil
    for key, cvar in pairs({ maxFPS = "maxFPS", maxFPSBk = "maxFPSBk", vsync = "vsync", graphicsQuality = "graphicsQuality" }) do
        out[key] = DX.CVar(cvar)
    end
    return out
end

local function LoadedAddons()
    local out = {}
    if C_AddOns and C_AddOns.GetNumAddOns then
        for i = 1, C_AddOns.GetNumAddOns() do
            if C_AddOns.IsAddOnLoaded(i) then out[#out + 1] = (C_AddOns.GetAddOnInfo(i)) end
        end
    end
    return out
end

---------------------------------------------------------------------------
-- Controls
---------------------------------------------------------------------------
local Finished

local function Begin(mode, name)
    if live then return false, "a session is already recording" end
    mode = mode and mode ~= "" and mode or O.DB().settings.mode or "diagnostic"
    if not O.Mode(mode) then return false, "the modes are passive, diagnostic and deep" end
    local DX = Kit()
    if not DX then return false, "TwichUI_Diagnostics could not be loaded (is it turned on?)" end
    local ok, why = DX.Start("observatory-" .. mode, { note = name })
    if not ok then return false, DX.WHY[why] or why end
    serial = serial + 1
    local started = time and time() or 0
    live = { schema = O.SCHEMA, uid = ("%d-%d"):format(started, serial), mode = mode,
        name = name and name ~= "" and DX.UserText(name, 60) or (O.Mode(mode).name .. " session"),
        captureUid = DX.Live().uid, t0 = DX.Live().t0 / 1000,
        client = O.Client(), twichui = { version = Meta("Version"), release = Meta("X-Release"), build = Meta("X-Build") },
        startedAt = date and date("%Y-%m-%d %H:%M:%S") or "?", startedUnix = started, display = Display(),
        addons = LoadedAddons(), timeline = {}, timelineDropped = 0, bookmarks = {}, pauses = {}, eventCounts = {} }
    frame = frame or CreateFrame("Frame")
    frame:SetScript("OnEvent", OnEvent)
    for event in pairs(COUNTED) do
        if event:match("^UNIT_") then pcall(frame.RegisterUnitEvent, frame, event, "player") else pcall(frame.RegisterEvent, frame, event) end
    end
    for event in pairs(LISTED) do pcall(frame.RegisterEvent, frame, event) end
    pcall(frame.RegisterEvent, frame, "PLAYER_LOGOUT")
    R.Perf.Event = O.Event
    local c = Context()
    live.group = tostring(c.group)
    O.Event("session", "start", ("%s, %s (%s), group %d"):format(mode, c.instance or "?", c.difficulty or "?", c.group or 0))
    Changed()
    return true
end

function O.Pause()
    if not live or not R.DiagnosticsKit.Pause() then return false end
    live.pauses[#live.pauses + 1] = { from = At() }
    O.Event("session", "paused")
    Changed()
    return true
end

function O.Resume()
    if not live or not R.DiagnosticsKit.Resume() then return false end
    local p = live.pauses[#live.pauses]
    if p then p.to = At() end
    O.Event("session", "resumed")
    Changed()
    return true
end

-- The timeline seconds around a mark; the seconds after it are filled in once they have passed.
local function Fill(mark, tl)
    mark.before = St.Slice(tl, mark.t - O.BEFORE, mark.t)
    mark.after = St.Slice(tl, mark.t + 0.01, mark.t + O.AFTER)
    mark.events = {}
    for _, e in ipairs(live and live.timeline or mark.timeline or {}) do
        if e.t >= mark.t - O.BEFORE and e.t <= mark.t + O.AFTER then mark.events[#mark.events + 1] = e end
    end
end

function O.Mark(note)
    if not live then return false, "nothing is recording (/tui dev obs start)" end
    if #live.bookmarks >= O.MAX_BOOKMARKS then return false, "this session's bookmarks are full" end
    local DX = R.DiagnosticsKit
    local capture = DX.Live()
    local mark = { id = #live.bookmarks + 1, t = At(), unix = time and time() or 0,
        note = note and note ~= "" and DX.UserText(note, 200) or nil, combat = DX.InCombat(), context = Context(), errors = {} }
    for i, e in ipairs(capture.errors or {}) do
        if i > 10 then break end
        mark.errors[i] = { kind = e.kind, source = e.source, text = e.text, n = e.n }
    end
    live.bookmarks[#live.bookmarks + 1] = mark
    Fill(mark, capture.timeline)
    DX.Mark("bookmark " .. mark.id)
    O.Event("bookmark", tostring(mark.id), mark.note)
    if O.DB().settings.screenshot ~= false and Screenshot then
        mark.screenshot = true
        Screenshot()
    end
    local session = live
    if C_Timer and C_Timer.After then
        C_Timer.After(O.AFTER + 1, function()
            if live == session then Fill(mark, DX.Live().timeline) end
        end)
    end
    Changed()
    return true, mark
end

-- the latest bookmark's words, added afterwards
function O.Note(text)
    local session = live or O.DB().sessions[#O.DB().sessions]
    local mark = session and session.bookmarks[#session.bookmarks]
    if not mark then return false, "there is no bookmark to put a note on" end
    mark.note = Kit().UserText(text, 200)
    Changed()
    return true
end

Finished = function(session, rec)
    local DX = R.DiagnosticsKit
    for _, mark in ipairs(session.bookmarks) do
        mark.timeline = session.timeline
        Fill(mark, rec.timeline)
        mark.timeline = nil
    end
    local capture = {}
    for k, v in pairs(rec) do capture[k] = v end
    capture.timeline = DX.MergeTimeline(rec.timeline, O.SAVED_BUCKETS)
    capture.saved = nil
    session.capture, session.duration, session.stopReason = capture, rec.duration, rec.stopReason
    session.captureUid, session.t0, session.group = nil, nil, nil
    local list = O.DB().sessions
    list[#list + 1] = session
    while #list > O.KEEP do table.remove(list, 1) end
end

local waiting   -- stopped, the capture still being put together
local watched
local function Watch(DX)
    if watched then return end
    watched = true
    DX.OnChange(function(what)
        if what == "stopping" and live then
            -- also the engine's own stops (length or storage limit)
            local p = live.pauses[#live.pauses]
            if p and not p.to then p.to = At() end
            O.Event("session", "stop", DX.Live().stopReason)
            waiting, live = live, nil
            -- logout is still watched: a capture stopped in combat is put together when combat ends, or here
            if frame then frame:UnregisterAllEvents(); pcall(frame.RegisterEvent, frame, "PLAYER_LOGOUT") end
            R.Perf.Event = function() end
            Changed()
        elseif what == "finished" and waiting then
            for _, rec in ipairs(DX.Sessions()) do
                if rec.uid == waiting.captureUid then Finished(waiting, rec) break end
            end
            waiting = nil
            Changed()
        elseif what == "cancelled" then
            waiting = nil
        end
    end)
end

function O.Start(mode, name)
    local DX = Kit()
    if DX then Watch(DX) end
    return Begin(mode, name)
end

function O.Stop(reason)
    local DX = R.DiagnosticsKit
    if not (live or waiting) then return false end
    if live then DX.Stop(reason or "manual") end
    if reason == "logout" and waiting then DX.Finish() end   -- no later frame: put it together before the data is written
    return true
end

---------------------------------------------------------------------------
-- What the window shows while recording (read on demand; nothing is kept up to date behind its back)
---------------------------------------------------------------------------
function O.Snapshot()
    local DX = R.DiagnosticsKit
    if live and DX and DX.Live() then
        local s = DX.Live()
        local ops = DX.Instrument.Live()
        local modules, sum = St.Modules(ops)
        local memory = s.memory and s.memory.n > 0 and s.memory[(s.memory.first + s.memory.n - 2) % s.memory.cap + 1]
        local first = s.memory and s.memory.n > 0 and s.memory[s.memory.first]
        return { live = true, name = live.name, mode = live.mode, seconds = At(), timeline = s.timeline,
            frames = St.Frames(DX.Hist, s.frameHist, s.frameCount, s.frameMs, s.frameMaxMs), spikes = s.spikeCount,
            modules = modules, moduleMs = sum, ops = ops, errors = s.errors, errorCount = s.errorCount, blocked = s.otherBlocked,
            memory = memory or nil, memoryStart = first or nil, events = live.eventCounts,
            markers = #live.bookmarks, dropped = live.timelineDropped }
    end
    local list = O.DB().sessions
    local saved = list[#list]
    if not saved then return nil end
    local rec = saved.capture
    local modules, sum = St.Modules(rec.ops)
    local f = rec.frames
    local hist = { n = 0 }
    for _, pair in ipairs(f.hist and f.hist.buckets or {}) do
        local i = math.floor(math.log(pair[1] / DX.Hist.BASE) / math.log(DX.Hist.STEP) + 0.5)
        hist[i], hist.n = pair[2], hist.n + pair[2]
    end
    return { live = false, name = saved.name, mode = saved.mode, seconds = saved.duration, timeline = rec.timeline,
        frames = St.Frames(DX.Hist, hist, f.count, f.ms, f.max), spikes = f.spikeCount, modules = modules, moduleMs = sum,
        ops = rec.ops, errors = rec.errors, errorCount = rec.errorCount, blocked = rec.otherBlocked,
        memory = rec.memory[#rec.memory], memoryStart = rec.memory[1], events = saved.eventCounts, markers = #saved.bookmarks,
        dropped = saved.timelineDropped }
end

---------------------------------------------------------------------------
-- The bookmark key: an override binding, set out of combat and remembered; never saved into the game's bindings
---------------------------------------------------------------------------
local keyButton, keyOwner
function O.SetKey(key)
    if InCombatLockdown() then return false, "keys can't change in combat" end
    local db = O.DB()
    if not keyButton then
        keyButton = CreateFrame("Button", "TwichUIObservatoryMark", UIParent)
        keyButton:SetScript("OnClick", function()
            local ok, why = O.Mark()
            R.Print(ok and ("Observatory: bookmark " .. why.id .. ".") or ("Observatory: " .. why .. "."))
        end)
        keyOwner = CreateFrame("Frame")
    end
    ClearOverrideBindings(keyOwner)
    key = key and key ~= "" and key:upper() or nil
    db.settings.markKey = key
    if key then SetOverrideBindingClick(keyOwner, true, key, "TwichUIObservatoryMark") end
    return true
end
function O.ApplyKey()
    local key = O.DB().settings.markKey
    if key and not InCombatLockdown() then O.SetKey(key) end
end
