-- TwichUI: Reminders, the controller
-- Puts the parts together: which reminders run here (Config.lua's views, Evaluate.lua's applicability), what they read
-- (their conditions' observation keys, handed to State.lua, which listens for exactly those), what they decide, and
-- when that is shown (Display.lua). It never equips, uses, casts or sends anything, and nothing it decides is saved.
--
-- Lifecycle:
--   * Reminders switched off: nothing listened for, every frame hidden, every timer stale.
--   * On, before the world: only PLAYER_ENTERING_WORLD.
--   * On, in the world: the observation keys the running reminders read, and nothing else. A reminder that is off,
--     invalid or for another character reads nothing (the settings window peeks for it when it is looked at).
--   * An observation that changed re-decides only the reminders that read it (the index). A change to a reminder's
--     look or place redraws only its frame; a change to its rules, its switch or the list builds the index again.
--
-- Timing (both optional, both a reminder's display settings):
--   delay    seconds its conditions must keep matching before it shows; if they stop matching first, nothing shows
--            and the wait is cancelled.
--   minShow  once shown, seconds it stays up even if its conditions stop matching (then it goes, unless they match
--            again meanwhile). Turning the reminder off, deleting it, a different character or class, Reminders
--            switched off and a profile change hide it at once: the minimum never outlasts an explicit choice.
-- Sound (optional, a reminder's own setting): played once when the reminder appears (after its delay, if it has one),
-- by CT.PlaySound. Not again while it stays up, not when only a loading screen or a settings change hid and restored it,
-- and not for a preview; it plays again after the conditions stopped matching (the reminder went away) and came back,
-- and a reminder that comes and goes quickly sounds at most once every SOUND_GAP seconds. Never while the Quiet screen
-- switch is on (QuietScreen.lua), and not afterwards for what appeared meanwhile. PlaySoundFile has no volume of
-- its own: the sound follows the game's sound-effects volume.
-- Each pending wait carries a token; anything that cancels it bumps the token, and a refresh bumps a generation, so a
-- timer from before (or from before switching off) never shows anything.
-- Time: a decision is made at obs.now (GetTime). A condition whose answer can change with time alone (a buff with less
-- than a minute left, a cooldown ending) says when through its provider's NextChange; a running reminder then keeps one
-- timer for the soonest such moment (never sooner than MIN_WAIT), and when it comes its observations are read again
-- (an expiry the game sends no event for is still seen) and it is decided again. Each decision replaces that timer, so
-- there is at most one per reminder, none for a reminder without such a condition, and nothing runs every frame.

local R = TwichUI
local RM = R.Reminders
local C = R.ReminderConditions
local E = R.ReminderEval
local ST = R.ReminderState
local D = R.ReminderDisplay
local GW = R.ReminderGlow   -- the action button glow, which follows a reminder's visibility exactly
local BV = R.ReminderBuffVisuals
local Perf = R.Perf
local CT = {}
R.ReminderController = CT

local NOMATCH = C.NOMATCH
local SOUND_GAP = 2    -- seconds a reminder waits before it may sound again
local SOUND_CHANNEL = "SFX"
local MIN_WAIT = 0.25  -- seconds: the soonest a time boundary is looked at again

local rt = {}          -- [id] = { token, visible, shownAt, wantSince, phase, out }
local index = {}       -- [observation key] = { id, ... }
local active = {}      -- [id] = true: runs here (read and decided live)
local running = false  -- on and in the world
local gen = 0
local listeners = {}
local stats = { refreshes = 0, decisions = 0, shows = 0, hides = 0, sounds = 0, soundsHeld = 0, soundsMissing = 0, soundsRefused = 0, soundsQuiet = 0,
    timeWaits = 0, timeChecks = 0 }

local function Rec(id)
    local r = rt[id]
    if not r then
        r = { token = 0, visible = false }
        rt[id] = r
    end
    return r
end

local function Cancel(r)
    r.token = r.token + 1
    r.phase, r.wantSince = nil, nil
end

-- Runs fn after `seconds` unless r's wait was cancelled, a refresh happened or Reminders stopped meanwhile.
local function After(r, seconds, fn)
    r.token = r.token + 1
    local mine, g = r.token, gen
    C_Timer.After(seconds, function()
        if r.token ~= mine or gen ~= g or not running then return end
        fn()
    end)
end

-- Plays a sound once by its name. Returns true when the game took it, or false and a short reason key:
-- "none" (no sound chosen), "missing" (the sound isn't installed), "refused" (the game would not play it).
function CT.PlaySound(name)
    if not name then return false, "none" end
    local path = R:ResolveSound(name)
    if not path then return false, "missing" end
    if not PlaySoundFile then return false, "refused" end
    if PlaySoundFile(path, SOUND_CHANNEL) then return true end
    return false, "refused"
end

local function Sound(v, r, now)
    if not v.sound or r.sounded then return end
    r.sounded = true   -- also while quiet: it is not heard afterwards for something already up
    local Q = R.QuietScreen
    if Q and Q.On() then
        stats.soundsQuiet = stats.soundsQuiet + 1
        return
    end
    if r.soundAt and now >= r.soundAt and now - r.soundAt < SOUND_GAP then
        stats.soundsHeld = stats.soundsHeld + 1
        return
    end
    r.soundAt = now
    local ok, why = CT.PlaySound(v.sound)
    if ok then
        stats.sounds = stats.sounds + 1
    elseif why == "missing" then
        stats.soundsMissing = stats.soundsMissing + 1
    else
        stats.soundsRefused = stats.soundsRefused + 1
    end
end

local function Show(v, r)
    r.phase, r.wantSince = nil, nil
    if r.visible then return end
    r.visible, r.shownAt = true, GetTime()
    stats.shows = stats.shows + 1
    D.SetLive(v, true)
    GW.Set(v.id, true)
    Sound(v, r, r.shownAt)
end

local function Hide(v, r, immediate)
    r.phase = nil
    if not r.visible then return end
    r.visible, r.shownAt = false, nil
    stats.hides = stats.hides + 1
    D.SetLive(v, false, immediate)
    GW.Set(v.id, false)
end

-- Hidden now, whatever its timing says (off, deleted, not for this character, invalid, switched off).
local function HardHide(v, r)
    Cancel(r)
    if r.visible then Hide(v, r, true) end
end

local function NativeBuff(v, r)
    if not BV then return false end
    local out = r and r.out
    local aura = ST.Observations().aura
    -- A by-ID lookup can answer nil while the full list is inaccessible.
    -- Let the native slot verify presence if Lua cannot confirm the buff.
    local useNative = out ~= nil and (out.status == "waiting" or out.status == "hidden") and not (aura and aura.HELPFUL)
    return BV.UseNative(v.id, useNative)
end

local function Tell(id)
    for _, fn in ipairs(listeners) do
        local ok, err = pcall(fn, id)
        if not ok then R.Fault("reminders view", err) end
    end
end

-- What its decision means for the screen, with its timing.
local function Act(v, r)
    local status = r.out.status
    if not running or (status ~= "showing" and status ~= "hidden" and status ~= "waiting") then
        HardHide(v, r)
        return
    end
    local now = GetTime()
    local d = v.display
    if status == "showing" then
        if r.phase == "holding" then Cancel(r) end
        if r.visible then return end
        if d.delay > 0 then
            r.wantSince = r.wantSince or now
            local left = r.wantSince + d.delay - now
            if left > 0 then
                if r.phase ~= "pending" then
                    local since = r.wantSince
                    After(r, left, function()
                        local cur = RM.Get(v.id)
                        if cur and r.out and r.out.status == "showing" then Show(cur, r); Tell(v.id) end
                    end)
                    r.phase, r.wantSince = "pending", since
                end
                return
            end
        end
        Cancel(r)
        Show(v, r)
        return
    end
    -- hidden, or unknown (which never shows): stop any wait to show, and keep it up for its minimum if it has one
    if status == "hidden" then r.sounded = nil end   -- it is genuinely not wanted now: its next appearance sounds again
    if r.phase == "pending" then Cancel(r) end
    r.wantSince = nil
    if not r.visible then return end
    local left = d.minShow > 0 and r.shownAt and (r.shownAt + d.minShow - now) or 0
    if left > 0 then
        if r.phase ~= "holding" then
            After(r, left, function()
                local cur = RM.Get(v.id)
                if cur and r.out and r.out.status ~= "showing" then Hide(cur, r); Tell(v.id) end
            end)
            r.phase = "holding"
        end
        return
    end
    Cancel(r)
    Hide(v, r)
end

-- Seconds until the soonest moment one of v's conditions can change with time alone (nil: none can).
local function NextChange(v, obs)
    local soonest
    for _, entry in ipairs(v.leaves) do
        local p = entry.provider
        if p and p.NextChange and entry.cond then
            local ok, s = pcall(p.NextChange, entry.cond, obs)
            if ok and type(s) == "number" and s == s and s >= 0 and s < math.huge and (not soonest or s < soonest) then soonest = s end
        end
    end
    return soonest
end

-- The observation keys v reads, once each.
local function KeysOf(v)
    local keys, seen = {}, {}
    for _, entry in ipairs(v.leaves) do
        entry.provider.Needs(entry.cond, function(key)
            if not seen[key] then seen[key] = true; keys[#keys + 1] = key end
        end)
    end
    return keys
end

local Decide
local function Schedule(v, r, obs)
    r.timeToken = (r.timeToken or 0) + 1
    r.timeAt = nil
    if not (running and active[v.id]) then return end
    local s = NextChange(v, obs)
    if not s then return end
    s = math.max(MIN_WAIT, s + 0.05)   -- just past the boundary, so the next look is on the other side of it
    local mine, g = r.timeToken, gen
    r.timeAt = GetTime() + s
    stats.timeWaits = stats.timeWaits + 1
    C_Timer.After(s, function()
        if r.timeToken ~= mine or gen ~= g or not running then return end
        r.timeAt = nil
        local cur = RM.Get(v.id)
        if not (cur and active[v.id]) then return end
        stats.timeChecks = stats.timeChecks + 1
        ST.Recheck(KeysOf(cur))   -- a change found here is decided through the usual telling (which replaces this timer)
        if r.timeToken == mine then
            Decide(cur, ST.Observations(), ST.Context())
            Tell(v.id)
        end
    end)
end

function Decide(v, obs, ctx)
    local pt = Perf.on and Perf.Start("reminders.decide")
    local r = Rec(v.id)
    obs.now = GetTime()
    r.out = E.Run(v, obs, ctx, r.out)
    stats.decisions = stats.decisions + 1
    if NativeBuff(v, r) then HardHide(v, r) else Act(v, r) end
    Schedule(v, r, obs)
    if pt then Perf.Stop(pt) end
end

---------------------------------------------------------------------------
-- Refresh: everything, from the top. Safe to call at any time.
---------------------------------------------------------------------------
local function Refresh()
    gen = gen + 1
    stats.refreshes = stats.refreshes + 1
    local views = RM.List()
    local present = {}
    for _, v in ipairs(views) do present[v.id] = true end
    -- gone (deleted, or not in this profile): its frame and timers go with it
    for id, r in pairs(rt) do
        if not present[id] then
            Cancel(r)
            rt[id] = nil
        end
    end
    D.Prune(present)
    GW.Prune(present)

    for k in pairs(index) do index[k] = nil end
    for k in pairs(active) do active[k] = nil end

    if not R:Enabled("reminders") then
        running = false
        ST.Stop()
        if BV then BV.Sync() end
        for _, r in pairs(rt) do Cancel(r); r.visible, r.sounded = false, nil; r.out = nil end
        D.HideAll()
        GW.Clear()
        Tell(nil)
        return
    end
    ST.Start()
    running = ST.InWorld()
    if not running then
        ST.Want({})
        if BV then BV.Sync() end
        for _, v in ipairs(views) do HardHide(v, Rec(v.id)) end
        Tell(nil)
        return
    end

    local ctx = ST.Context()
    local want = {}
    for _, v in ipairs(views) do
        if v.valid and v.enabled and E.Applies(v, ctx) ~= NOMATCH then
            active[v.id] = true
            -- every condition of every branch: which one matched last decides nothing about what must be heard
            for _, entry in ipairs(v.leaves) do
                entry.provider.Needs(entry.cond, function(key)
                    want[key] = true
                    local ids = index[key]
                    if not ids then ids = {}; index[key] = ids end
                    if ids[#ids] ~= v.id then ids[#ids + 1] = v.id end
                end)
            end
        end
    end
    if BV then BV.Sync(views, active, ctx) end
    ST.Want(want)
    local obs = ST.Observations()
    for _, v in ipairs(views) do
        if active[v.id] then
            -- the gen bump above already killed any wait's timer; its phase must not outlive it, or the wait is never
            -- started again (a reminder stuck "pending", or held up past its minimum)
            Cancel(Rec(v.id))
            Decide(v, obs, ctx)
        else
            local r = Rec(v.id)
            r.out, r.sounded = nil, nil   -- turned off, invalid or for someone else: turned on again, it sounds again
            HardHide(v, r)
        end
    end
    GW.Update(nil)   -- the glows of what shows, from the views as they are now (a profile's reminder may share an id)
    Tell(nil)
end
-- (inside a scope while TwichUI Diagnostics records; a plain call otherwise)
function CT.Refresh() return Perf.Call("reminders.refresh", Refresh) end

-- Observations changed (nil: the world was entered, read everything again).
ST.OnChange(function(changed)
    if changed == nil then
        ST.ReadAll()
        CT.Refresh()
        return
    end
    if not running then return end
    local due = {}
    for key in pairs(changed) do
        for _, id in ipairs(index[key] or {}) do due[id] = true end
    end
    local obs, ctx = ST.Observations(), ST.Context()
    for id in pairs(due) do
        local v = RM.Get(id)
        if v and active[id] then
            Decide(v, obs, ctx)
            Tell(id)
        end
    end
end)

local function UpdateBuffVisual(v, r)
    if not (BV and v) then return end
    BV.Update(v, active[v.id] and E.Applies(v, ST.Context()) == C.MATCH)
    return NativeBuff(v, r)
end

-- A reminder changed in the settings (or a profile change, id nil).
RM.Subscribe(function(id, what)
    if id and what == "foresight" then
        local view = RM.Get(id)
        if view then D.Update(view) end
        CT.Refresh()
        return
    end
    if id and what == "sound" then return end   -- read when it next appears; nothing is drawn or decided again
    if id and what == "glow" then                -- only the glow is drawn again; nothing is decided again
        UpdateBuffVisual(RM.Get(id), rt[id])
        GW.Update(id)
        Tell(id)
        return
    end
    if id == nil then D.PreviewStop() end   -- another profile's reminders: a preview of the old one ends
    if id and (what == "display" or what == "place" or what == "name") then
        local v = RM.Get(id)
        if v then
            D.Update(v)
            local r = rt[id]
            local native = UpdateBuffVisual(v, r)
            if r and r.out and active[id] then
                -- a changed delay or minimum counts from when the wait began, not from now
                local since = r.wantSince
                if r.phase then r.token, r.phase = r.token + 1, nil end
                r.wantSince = since
                if native then HardHide(v, r) else Act(v, r) end
            end
            Tell(id)
        end
        return
    end
    CT.Refresh()
end)

---------------------------------------------------------------------------
-- For the settings window: what a reminder is doing now, and why
---------------------------------------------------------------------------
-- fn(id or nil) after a reminder's live decision changed (nil: possibly all of them).
function CT.OnChange(fn)
    for _, existing in ipairs(listeners) do if existing == fn then return end end
    listeners[#listeners + 1] = fn
end

-- The status word key of a reminder, with what only the controller knows.
function CT.Status(id)
    if not R:Enabled("reminders") then return "off" end
    local v = RM.Get(id)
    if not v then return nil end
    if not v.valid then return "invalid" end
    if not v.enabled then return "disabled" end
    if not ST.InWorld() then return "world" end
    local r = rt[id]
    if r and r.phase then return r.phase end
    if r and r.out then return r.out.status end
    local applies = E.Applies(v, ST.Context())
    if applies == NOMATCH then return "notApplicable" end
    return "waiting"
end

-- The live decision of a reminder, condition by condition: the running one's own, or (one that isn't running: a draft,
-- invalid, off or for someone else) a fresh look at the game now, made into a table of its own. Never changes the
-- live observations or decisions. Returns the decision and its status key.
function CT.Inspect(id)
    local v = RM.Get(id)
    if not v then return nil end
    local r = rt[id]
    if active[id] and r and r.out then return r.out, CT.Status(id) end
    local out = E.Run(v, ST.Peek(v), ST.Context())
    return out, CT.Status(id)
end

function CT.Active(id) return active[id] == true end
function CT.Visible(id) local r = rt[id] return r ~= nil and r.visible end

-- For /tui diagnostics and the tests: counts only (no names, items or places).
function CT.Snapshot()
    local n, on, valid, act, visible, pending, holding, timed = 0, 0, 0, 0, 0, 0, 0, 0
    local conditions, groups = 0, 0   -- of the reminders running here
    for _, v in ipairs(RM.List()) do
        n = n + 1
        if v.enabled then on = on + 1 end
        if v.valid then valid = valid + 1 end
        if active[v.id] then
            act = act + 1
            conditions, groups = conditions + v.counts.conditions, groups + v.counts.groups
        end
        local r = rt[v.id]
        if r and r.visible then visible = visible + 1 end
        if r and r.phase == "pending" then pending = pending + 1 end
        if r and r.phase == "holding" then holding = holding + 1 end
        if r and r.timeAt and active[v.id] then timed = timed + 1 end
    end
    local keys = 0
    for _ in pairs(index) do keys = keys + 1 end
    local glow = GW.Snapshot()
    return { enabled = R:Enabled("reminders"), running = running, reminders = n, turnedOn = on, valid = valid,
        active = act, visible = visible, pending = pending, holding = holding, timed = timed, keys = keys, conditions = conditions, groups = groups,
        refreshes = stats.refreshes, decisions = stats.decisions, shows = stats.shows, hides = stats.hides,
        glowing = glow.glowing, glowEvents = glow.events,
        sounds = stats.sounds, soundsHeld = stats.soundsHeld, soundsMissing = stats.soundsMissing, soundsRefused = stats.soundsRefused, soundsQuiet = stats.soundsQuiet,
        timeWaits = stats.timeWaits, timeChecks = stats.timeChecks }
end

R:OnInit(function() CT.Refresh() end)
