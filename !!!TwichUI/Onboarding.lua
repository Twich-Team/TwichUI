-- TwichUI: the first-install experience
-- On a new installation Layout Studio's Guided setup is offered once: features, a layout and a window finish, each
-- optional and undoable. docs/unlock-mode.md says where it lives; this is the only part of it that runs at login.
--
-- The record (TwichUIDB.onboarding, account-wide; Persist.lua makes it and repairs it narrowly):
--   { v = 1, state, offers, why }
--   state   "new"       a new installation; the setup has not been offered yet
--           "done"      offered
--           "existing"  an installation from before onboarding: never offered by itself
--           Older builds' setup window also left "started", "deferred", "installing" and "skipped": none is offered again.
--
-- When it opens: once, out of combat and off a flight path, with no game banner, cinematic, hidden interface or TwichUI
-- card in the way, and not over EllesmereUI's own first-run picker. Waiting is bounded (O.MAX_TRIES looks per world
-- entry, again after combat); nothing polls. An offered or older installation reads one field at login and nothing else.

local R = TwichUI
local O = {}
R.Onboarding = O

O.VERSION = 1
O.MAX_TRIES = 15            -- looks per world entry while something is in the way
local SETTLE = 4            -- seconds after entering the world before the first look
local RETRY = 2             -- seconds between looks

-- This session only; nothing here is saved.
local session = { waiting = false, tries = 0, token = 0, offered = false, lastWait = nil }
local active = {}           -- [event] = handler, while listening

local function Rec()
    local db = TwichUIDB
    local o = type(db) == "table" and db.onboarding
    if type(o) ~= "table" then return nil, "none" end
    if type(o.v) == "number" and o.v > O.VERSION then return nil, "newer" end   -- a newer TwichUI's: read nothing, write nothing
    return o
end

function O.State() local o = Rec() return o and o.state or nil end

local function Toasting()
    local toast = EventToastManagerFrame
    return toast and toast.IsCurrentlyToasting and toast:IsCurrentlyToasting() and true or false
end

local function Cinematic()
    for _, f in ipairs({ CinematicFrame, MovieFrame }) do
        if f and f.IsShown and f:IsShown() then return true end
    end
    return false
end

local function CardsUp()
    local N = R.Notify
    if not (N and N.Snapshot) then return false end
    local s = N.Snapshot()
    return s.queued > 0 or next(s.active) ~= nil
end

-- A short reason code for what is in the way of opening by itself, or nil when it is clear.
function O.InTheWay()
    if not (R.Life and R.Life.configReady) then return "settings" end
    if not R.Life.InWorld() then return "world" end
    if InCombatLockdown() then return "combat" end
    if UnitOnTaxi and UnitOnTaxi("player") then return "flight" end
    if UIParent and UIParent.IsShown and not UIParent:IsShown() then return "interface-hidden" end
    if Toasting() or Cinematic() then return "banner" end
    local center = R.SettingsCenter
    if center and center.IsShown and center.IsShown() then return "settings-open" end   -- never pull them off a page
    if CardsUp() then return "cards" end
    local E = rawget(_G, "EllesmereUI")
    if type(E) == "table" and rawget(E, "_firstInstallPending") == true then return "ellesmereui-setup" end
    return nil
end

local function Due() return not session.offered and O.State() == "new" end

local Refresh, Schedule

local function Cancel()
    session.token = session.token + 1
    session.waiting = false
end

function O.OpenNow()
    local o = Rec()
    if not (o and R.LayoutStudio) then return false, "none" end
    session.offered = true
    R.LayoutStudio.openMode = "setup"
    local ok = R:OpenSettings("layoutStudio")
    if ok then
        o.state, o.why, o.offers = "done", "offered", (tonumber(o.offers) or 0) + 1
    else
        R.LayoutStudio.openMode = nil
        if R.Life then R.Life.Note("onboarding-load-failed") end
    end
    Refresh()
    return ok and true or false
end

local function Attempt(mine)
    if mine ~= session.token then return end
    session.waiting = false
    if not Due() then Refresh() return end
    local why = O.InTheWay()
    if why then
        session.lastWait = why
        if R.Life then R.Life.Note("onboarding-waited") end
        session.tries = session.tries + 1
        if session.tries < O.MAX_TRIES then Schedule(RETRY) end   -- else the next world entry or end of combat
        return
    end
    O.OpenNow()
end

function Schedule(delay)
    if session.waiting or not Due() then return end
    session.waiting = true
    local mine = session.token
    C_Timer.After(delay, function() Attempt(mine) end)
end

local function OnEnteringWorld()
    Cancel()
    session.tries = 0
    Schedule(SETTLE)
end

local function OnLeavingWorld() Cancel() end

local function OnCombatEnded()
    if session.tries >= O.MAX_TRIES then session.tries = 0 end
    Schedule(1)
end

local function Want(event, handler, wanted)
    if wanted and not active[event] then
        active[event] = handler
        R:On(event, handler)
    elseif not wanted and active[event] then
        R:Off(event, active[event])
        active[event] = nil
    end
end

-- Listens only while the offer could still happen this session. Safe to call any time.
function Refresh()
    local owed = Due()
    Want("PLAYER_ENTERING_WORLD", OnEnteringWorld, owed)
    Want("PLAYER_LEAVING_WORLD", OnLeavingWorld, owed)
    Want("PLAYER_REGEN_ENABLED", OnCombatEnded, owed)
    if not owed then Cancel() end
end
O.Refresh = Refresh

-- /tui layout firstrun [reset]
function O.Command(rest)
    local word = ((rest or ""):match("^(%S*)") or ""):lower()
    local o, why = Rec()
    if word == "reset" then
        if why == "newer" then
            R.Print("first-run setup: its record was made by a newer TwichUI, so it is left as it is.")
            return
        end
        if InCombatLockdown() then R.Print("first-run setup: not during combat. Nothing was changed.") return end
        TwichUIDB.onboarding = { v = O.VERSION, state = "new", offers = 0, why = "reset" }
        R.Print("first-run setup reset: it opens as for a new installation at your next login or reload. Nothing else was changed.")
        return
    end
    if not o then
        R.Print("first-run setup: %s.", why == "newer" and "its record was made by a newer TwichUI" or "no record")
        return
    end
    R.Print("first-run setup: %s (%s). /tui layout firstrun reset starts it again (for testing).",
        o.state == "new" and "not offered yet" or "not offered again", tostring(o.why or o.state))
end

-- Read only: states, counts and fixed codes.
function O.Snapshot()
    local o, why = Rec()
    return { state = o and o.state or why, offers = o and o.offers or 0, why = o and o.why or nil,
        offered = session.offered, listening = next(active) ~= nil, waiting = session.waiting, tries = session.tries,
        lastWait = session.lastWait }
end

R:OnInit(function() Refresh() end)
