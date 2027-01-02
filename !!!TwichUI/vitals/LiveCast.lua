-- The player's cast and channel bar on screen, in the Personal Vitals renderer, beside the game's own cast bar. Off
-- until the player turns it on (the "personalCast" switch). It needs neither health and power on screen, Settings nor
-- the Test Lab, takes no mouse, and hides, moves or changes nothing of the game's or another addon's.
--
-- The client's own duration object drives the bar and the time left, so nothing runs in Lua while a cast progresses.
-- Endings are noted as they arrive and drawn together on the next frame (CastFlow.lua).
--
--   L.Refresh()     start or stop to match the switch
--   L.Hold(bool)    hidden for a review, without touching the switch; held in memory only
--   L.Stats()       counts of what happened this session: never a name or a time
local R = TwichUI
local V = R.PersonalVitals
local C, D, U = V.Config, V.Renderer, V.CastUnit
local Perf = R.Perf

local L = {}
R.PersonalCastLive = L
V.LiveCast = L

local SWITCH, UNIT = "personalCast", "player"

local UNIT_EVENTS = {
    "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_SUCCEEDED",
    "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
    "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_CHANNEL_STOP",
}
local GLOBAL_EVENTS = { "PLAYER_ENTERING_WORLD", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }

-- how long each ending stays, then how long it takes to leave (seconds)
local LEAVE = {
    success = { .12, .18 }, interrupted = { .45, .2 }, failed = { .45, .2 }, cancelled = { 0, .12 }, done = { 0, .12 },
}

local host, view, theme, listener, driver, binding, style
local running, held, restyle = false, false, false
local flow = V.CastFlow.New()
local read = {}
local stats = { starts = 0, stops = 0, events = 0, casts = 0, channels = 0, updates = 0, success = 0,
    interrupted = 0, failed = 0, cancelled = 0, done = 0, ignored = 0, combat = 0, untimed = 0, unworded = 0,
    resumed = 0, faults = 0, lagMarked = 0 }

function L.Running() return running end
function L.Frames() return host, view end
function L.Flow() return flow end

function L.Stats()
    local out = { running = running }
    for key, value in pairs(stats) do out[key] = value end
    return out
end

local faulted = {}
local function Step(name, fn, ...)
    local pt = Perf.on and Perf.Start(name)
    local ok, err = pcall(fn, ...)
    if pt then Perf.Stop(pt) end
    if not ok then
        stats.faults = stats.faults + 1
        if not faulted[name] then faulted[name] = true; R.Fault(name, err) end
    end
end

local function SetAlpha(frame, value) frame:SetAlpha(value) end
local function Gone(frame, finished)
    if finished then frame:Hide() end
end
local leave = { from = 1, to = 0, ease = "out", apply = SetAlpha, done = Gone }

local function Motion() return R.Experience.Motion end

local function Quiet()
    if binding then pcall(binding.SetEnabled, binding, false) end
    view.seconds:SetText("")
end

local function Clear()
    flow:Reset()
    Motion().Cancel(host, "cast-out")
    Quiet()
    view.caption:SetText("")
    view.icon:SetTexture(nil)
    view.lag:Hide()
    host:Hide()
end

-- Marks the stretch at the end of the cast that the connection's latency covers.
local function Lag(mode, duration)
    local lag = style and style.showLag ~= false and U.Lag()
    local ok, total
    if lag and duration then ok, total = pcall(duration.GetTotalDuration, duration) end
    if ok and pcall(view.SetLag, view, total, lag, mode == "channel") then
        if view.lag:IsShown() then stats.lagMarked = stats.lagMarked + 1 end
    else view:SetLag(nil) end
end

-- Hands the client's duration to the bar and the time text. Where the client gives none, the bar stands full with no
-- time: nothing is worked out here in its place.
local function Time(mode, duration)
    local direction = Enum.StatusBarTimerDirection
    local driven = duration ~= nil and pcall(view.bar.SetTimerDuration, view.bar, duration,
        Enum.StatusBarInterpolation.Immediate, mode == "channel" and direction.RemainingTime or direction.ElapsedTime)
    if not driven then
        stats.untimed = stats.untimed + 1
        view.bar:SetMinMaxValues(0, 1)
        view.bar:SetValue(1)
        view:SetLag(nil)
        Quiet()
        return
    end
    Lag(mode, duration)
    if not (binding and pcall(binding.SetDuration, binding, duration) and pcall(binding.SetEnabled, binding, true)) then
        stats.unworded = stats.unworded + 1
        Quiet()
    end
end

local function Begin(mode)
    U.Read(UNIT, mode, read)
    if not read.ok then return false end
    flow:Begin(mode, read.id)
    Motion().Cancel(host, "cast-out")
    host:SetAlpha(1)
    view:Begin(read.name, read.icon)
    read.name, read.icon = nil, nil
    Time(mode, U.Duration(UNIT, mode))
    host:Show()
    local count = mode == "channel" and "channels" or "casts"
    stats[count] = stats[count] + 1
    if InCombatLockdown and InCombatLockdown() then stats.combat = stats.combat + 1 end
    return true
end

-- Pushback, a channel cut short or lengthened: the same cast on a new duration.
local function Retime(mode, id)
    if not flow.active or flow.mode ~= mode or (flow.id and id ~= flow.id) then
        stats.ignored = stats.ignored + 1
        return
    end
    stats.updates = stats.updates + 1
    Time(mode, U.Duration(UNIT, mode))
end

-- What the client says is going on now: after loading, a reload or being switched on mid-cast.
local function Sync()
    if Begin("cast") or Begin("channel") then stats.resumed = stats.resumed + 1
    else Clear() end
end

local function Finish(outcome, hold)
    stats[outcome] = stats[outcome] + 1
    Quiet()
    local label
    if outcome == "interrupted" then label = INTERRUPTED or "Interrupted"
    elseif outcome == "failed" then label = FAILED or "Failed" end
    view:Finish(outcome, label)
    local times = LEAVE[outcome]
    leave.delay, leave.duration = hold or times[1], times[2]
    leave.rank = Motion().RANK.functional
    host:SetAlpha(1)
    Motion().Play(host, "cast-out", leave)
end

local function Style()
    style = V.Style(theme)
    view:SetStyle(style)
    local scale = style.castScale / 100
    host:SetScale(scale)
    host:SetSize(style.castWidth, D.geometry.cast.height)
    host:ClearAllPoints()
    host:SetPoint("CENTER", UIParent, "CENTER", style.castX / scale, style.castY / scale)
    if flow.active then view:Tint() end
end

function L.Draw()
    driver:Hide()
    if not running then return end
    if restyle then restyle = false; Step("cast.style", Style) end
    if not flow.active then return end
    if U.Running(UNIT, flow.mode, flow.id) then flow:Keep(); return end
    local outcome = flow:Resolve()
    if outcome then Step("cast.finish", Finish, outcome) end
end

local function Note(kind, id, byOther)
    if flow:Event(kind, id, byOther) then driver:Show()
    else stats.ignored = stats.ignored + 1 end
end

-- a guid of whoever did it, possibly restricted: only its presence is used
local function Named(by)
    if type(by) ~= "string" then return false end
    return (issecretvalue and issecretvalue(by)) or by ~= ""
end

-- A stop that names no cast this bar knows still ends the bar if the client has nothing going.
local function Stopped(mode, id)
    if flow.active and flow.mode == mode and flow.id and id ~= flow.id
        and not U.Running(UNIT, "cast") and not U.Running(UNIT, "channel") then
        id = flow.id
    end
    if flow.mode ~= mode then stats.ignored = stats.ignored + 1 return end
    Note("stopped", id)
end

local HANDLERS = {
    UNIT_SPELLCAST_START = function() Begin("cast") end,
    UNIT_SPELLCAST_CHANNEL_START = function() Begin("channel") end,
    UNIT_SPELLCAST_DELAYED = function(_, _, id) Retime("cast", id) end,
    UNIT_SPELLCAST_CHANNEL_UPDATE = function(_, _, id) Retime("channel", id) end,
    UNIT_SPELLCAST_STOP = function(_, _, id) Stopped("cast", id) end,
    UNIT_SPELLCAST_CHANNEL_STOP = function(_, _, by, id)
        if Named(by) then Note("interrupted", id, true) end
        Stopped("channel", id)
    end,
    UNIT_SPELLCAST_SUCCEEDED = function(_, _, id) Note("succeeded", id) end,
    UNIT_SPELLCAST_FAILED = function(_, _, id) Note("failed", id) end,
    UNIT_SPELLCAST_INTERRUPTED = function(_, _, by, id) Note("interrupted", id, Named(by)) end,
}

local function OnEvent(_, event, unit, a, b, c, d)
    stats.events = stats.events + 1
    local handler = HANDLERS[event]
    if handler then Step("cast.event", handler, a, b, c, d)
    elseif event == "PLAYER_ENTERING_WORLD" then Step("cast.sync", Sync)
    else restyle = true; driver:Show() end
end

-- One binding for the life of the bar: the client writes the time left into the timer text.
local function Bind()
    local ok, made = pcall(function()
        local formatter = C_StringUtil.CreateNumericRuleFormatter()
        formatter:SetBreakpoints({ { threshold = 0, step = .1, rounding = Enum.NumericRuleFormatRounding.Up,
            format = "%.1f" } })
        local new = C_DurationUtil.CreateDurationTextBinding()
        new:SetFontString(view.seconds)
        new:SetFormatter(formatter)
        new:SetUpdateInterval(.05)
        return new
    end)
    if ok then binding = made end
end

local function Create()
    if host then return end
    local before = D.created
    local t = Perf.on and Perf.Start("cast.create")
    host = CreateFrame("Frame", nil, UIParent)
    host:SetFrameStrata("HIGH")   -- over action buttons placed near it, as the game's cast bar is
    host:EnableMouse(false)
    host:SetSize(D.geometry.cast.width, D.geometry.cast.height)
    host:SetPoint("CENTER")
    host:Hide()
    theme = R.QuietForged.Context(host)
    view = D.Cast(host, theme)
    view:SetPoint("TOPLEFT")
    Bind()
    listener = CreateFrame("Frame")
    driver = CreateFrame("Frame")
    driver:Hide()
    driver:SetScript("OnUpdate", L.Draw)
    theme:Bind(host, function() restyle = true; driver:Show() end)
    if t then Perf.Stop(t) end
    stats.regions = D.created - before
end

local function Start()
    Create()
    running = true
    stats.starts = stats.starts + 1
    for _, event in ipairs(UNIT_EVENTS) do pcall(listener.RegisterUnitEvent, listener, event, UNIT) end
    for _, event in ipairs(GLOBAL_EVENTS) do pcall(listener.RegisterEvent, listener, event) end
    listener:SetScript("OnEvent", OnEvent)
    Step("cast.style", Style)
    Step("cast.sync", Sync)
end

local function Stop()
    running, restyle = false, false
    stats.stops = stats.stops + 1
    listener:UnregisterAllEvents()
    listener:SetScript("OnEvent", nil)
    driver:Hide()
    Clear()
    style = nil
end

-- For a review only: a made-up cast on the real bar, with a duration the review built, so the client's own timer and
-- time text are what is pictured. A real cast replaces it. hold keeps an ending on screen for a picture.
function L.Demo(mode, name, icon, duration)
    if not running then return false end
    -- a look set just before is on the bar before the demonstration starts
    if restyle then restyle = false; Step("cast.style", Style) end
    flow:Reset()
    Motion().Cancel(host, "cast-out")
    host:SetAlpha(1)
    view:Begin(name, icon)
    Time(mode, duration)
    host:Show()
    return true
end

function L.DemoEnd(outcome, hold)
    if running then Finish(outcome, hold) end
end

function L.Refresh()
    local want = not held and TwichUIDB ~= nil and R:Enabled(SWITCH) and C.Get("showCast")
    if want and not running then Start()
    elseif not want and running then Stop() end
end

function L.Hold(on)
    held = on == true
    L.Refresh()
end

C.Subscribe(function()
    L.Refresh()
    if running then restyle = true; driver:Show() end
end)
if R.Profiles and R.Profiles.OnApply then
    R.Profiles.OnApply("views", "personal-cast-live", function()
        L.Refresh()
        if running then restyle = true; driver:Show() end
    end)
end
R:OnInit(L.Refresh)
