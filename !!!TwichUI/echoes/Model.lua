-- TwichUI: Echoes of Faith, the tracking model (pure)
-- One Priest's own Prayer of Mending, as a state machine. Nothing here reads the game, a frame or the clock: the
-- Tracker (or the simulator) hands it what was seen, with the time, and it says what that means. The same model runs the
-- live tracker and the simulated preview, so a renderer never sees a difference in shape between them.
--
-- State (M.View returns a copy):
--   status      "active" (a prayer is out), "idle" (none is), "unknown" (nothing has been read yet)
--   confidence  "verified"  read from the game's own aura data just now
--               "estimated" worked out from events and what was last verified (a cast, a timer): possibly wrong
--               "unknown"   nothing to go on
--   source      where the values came from: "aura", "cast", "last-verified", "events", "simulation", "none"
--   recipient   { guid, name, unit } or nil          charges, maxCharges     numbers or nil (nil = not known)
--   expiresAt, duration                              seconds on the clock the tracker uses (GetTime)
--   assumed     { charges, maxCharges, duration }    which values are only the assumed defaults after a cast
--   stale       true while the values are the last verified ones and the game now hides auras
--   others      other Priests' prayers seen (number), or nil when that cannot be told
--   cooldown    { confidence, ready, start, duration, endsAt }      castable, castReason
--   remaining, cooldownLeft  seconds left, worked out for `now` (nil when unknown)
-- Events (each { type, at, ... }; renderers use them for effects, never to rebuild the state):
--   cast, replaced, confirmed, recovered, jump, consume, refreshed, consumed, expired, lost, ended,
--   degraded, restored, cooldownReady, reset

local R = TwichUI
local M = {}
R.EchoesModel = M

M.ASSUMED = { maxCharges = 5, duration = 30 }   -- used only after a cast, only until a reading says otherwise, and always labelled
M.CONFIRM_WINDOW = 1.5                          -- seconds after a cast in which "no aura seen yet" is normal
M.EXPIRY_SLACK = 1.0                            -- an aura that vanished this close to its end counts as expired
M.EVENTS = { "cast", "replaced", "confirmed", "recovered", "jump", "consume", "refreshed", "consumed", "expired", "lost",
    "ended", "degraded", "restored", "cooldownReady", "reset" }
M.LOG_SIZE = 24

local function Copy(t)
    if type(t) ~= "table" then return t end
    local c = {}
    for k, v in pairs(t) do c[k] = Copy(v) end
    return c
end

function M.New()
    return { status = "unknown", confidence = "unknown", source = "none", seq = 0, log = {}, dead = {},
        cooldown = { confidence = "unknown" } }
end

local function Push(m, events, kind, now, fields)
    local e = fields or {}
    e.type, e.at = kind, now
    events[#events + 1] = e
    m.seq = m.seq + 1
    e.seq = m.seq
    m.log[#m.log + 1] = e
    if #m.log > M.LOG_SIZE then table.remove(m.log, 1) end
end

local function Person(p)
    if not p then return nil end
    return { guid = p.guid, name = p.name, unit = p.unit }
end

local function Clear(m)
    m.recipient, m.charges, m.expiresAt, m.duration, m.assumed, m.stale, m.castAt, m.degraded = nil, nil, nil, nil, nil, false, nil, nil
end

-- A prayer ends: the state goes idle and the reason is kept for display.
local function End(m, events, now, kind, confidence, fields)
    fields = fields or {}
    fields.from, fields.charges, fields.reason = Person(m.recipient), m.charges, fields.reason or kind
    Push(m, events, kind, now, fields)
    m.lastEnd = { type = kind, at = now, reason = fields.reason, charges = m.charges, confidence = confidence }
    Clear(m)
    m.status, m.confidence = "idle", confidence
    m.source = confidence == "verified" and "aura" or "events"
end

---------------------------------------------------------------------------
-- What happened
---------------------------------------------------------------------------
-- The player cast it (a successful player cast is never hidden from addons). target: { guid, name, unit } or nil.
function M.Cast(m, now, target)
    local events = {}
    if m.status == "active" and m.recipient then
        Push(m, events, "replaced", now, { from = Person(m.recipient), charges = m.charges })
    end
    m.status, m.confidence, m.source, m.stale, m.degraded = "active", "estimated", "cast", false, nil
    m.recipient = Person(target)
    if target and target.guid then m.dead[target.guid] = nil end   -- alive enough to be cast on
    m.assumed = { charges = true, duration = true, maxCharges = m.knownMax == nil }
    m.maxCharges = m.knownMax or M.ASSUMED.maxCharges
    m.charges = m.maxCharges
    m.duration = m.knownDuration or M.ASSUMED.duration
    m.expiresAt = now + m.duration
    m.castAt = now
    Push(m, events, "cast", now, { to = Person(target) })
    return events
end

-- What the aura scan found. obs = {
--   readable   false when the game hid aura data, so absence proves nothing
--   own        { guid, name, unit, charges, maxCharges, expiresAt, duration } for the player's own prayer, or nil
--   ownCount   how many of the player's own were found (more than one is reported, the newest is followed)
--   others     other Priests' prayers seen, or nil
--   roster     set of guids in the group now (nil: not known) }
function M.Observe(m, now, obs)
    local events = {}
    m.others = obs.others
    m.ownCount = obs.ownCount
    if not obs.readable then
        if m.status == "active" then
            if m.confidence == "verified" then
                m.confidence, m.stale, m.source = "estimated", true, "last-verified"
                if not m.degraded then m.degraded = true; Push(m, events, "degraded", now, {}) end
            end
        elseif m.status == "idle" then
            m.confidence, m.source = "estimated", "events"
        end
        m.readable = false
        return events
    end
    m.readable = true
    local o = obs.own
    if o then
        local pr, pc = m.recipient, m.charges
        local wasActive = m.status == "active"
        if m.degraded then m.degraded = nil; Push(m, events, "restored", now, {}) end
        if wasActive and m.source == "cast" then
            local mismatch = pr and pr.guid and o.guid and pr.guid ~= o.guid or nil
            Push(m, events, "confirmed", now, { to = Person(o), mismatch = mismatch })
        elseif wasActive then
            local same = pr and pr.guid and o.guid and pr.guid == o.guid
            if pr and pr.guid and not same then
                local missed = (pc and o.charges) and (pc - o.charges - 1) or nil
                Push(m, events, "jump", now, { from = Person(pr), to = Person(o), charges = o.charges, missed = (missed and missed > 0) and missed or nil })
            elseif same and pc and o.charges and o.charges < pc then
                Push(m, events, "consume", now, { to = Person(o), charges = o.charges })
            elseif same and ((o.charges and pc and o.charges > pc) or (o.expiresAt and m.expiresAt and o.expiresAt > m.expiresAt + 1)) then
                Push(m, events, "refreshed", now, { to = Person(o), charges = o.charges })
            end
        elseif m.castAt and now - m.castAt <= M.CONFIRM_WINDOW then
            Push(m, events, "confirmed", now, { to = Person(o) })
        else
            Push(m, events, "recovered", now, { to = Person(o) })
        end
        if o.guid then m.dead[o.guid] = nil end
        m.status, m.confidence, m.source, m.stale, m.assumed = "active", "verified", "aura", false, nil
        -- the aura data does not give the maximum: it stays the assumed one (or the highest count ever seen), and says so
        m.recipient, m.charges = Person(o), o.charges
        m.maxCharges = o.maxCharges or math.max(m.knownMax or M.ASSUMED.maxCharges, o.charges or 0)
        m.expiresAt, m.duration, m.castAt = o.expiresAt, o.duration, nil
        if o.maxCharges then m.knownMax = o.maxCharges end
        if o.duration and o.duration > 0 then m.knownDuration = o.duration end
        if not o.maxCharges then m.assumed = { maxCharges = true } end
        return events
    end
    -- readable, and none of the player's own was found
    if m.status == "active" then
        if m.source == "cast" and m.castAt and now - m.castAt <= M.CONFIRM_WINDOW then return events end   -- not visible yet
        local rec = m.recipient
        local guid = rec and rec.guid
        if m.source == "cast" and m.confidence == "estimated" then
            End(m, events, now, "ended", "verified", { reason = "not-seen" })   -- a cast whose aura never showed
        elseif guid and obs.roster and not obs.roster[guid] then
            End(m, events, now, "lost", "verified", { reason = "departed" })
        elseif guid and m.dead[guid] then
            End(m, events, now, "lost", "verified", { reason = m.dead[guid] })
        elseif m.expiresAt and now >= m.expiresAt - M.EXPIRY_SLACK then
            End(m, events, now, "expired", "verified", { unused = m.charges })
        elseif m.charges == 1 then
            End(m, events, now, "consumed", "verified")
        else
            End(m, events, now, "ended", "verified", { reason = "unknown" })
        end
    else
        if m.status ~= "idle" or m.confidence ~= "verified" then m.status, m.confidence, m.source = "idle", "verified", "aura" end
    end
    return events
end

-- The recipient died or left the group (reason "died" or "departed").
function M.Gone(m, now, guid, reason)
    local events = {}
    if not guid then return events end
    if reason == "died" then m.dead[guid] = "died" end
    if reason == "departed" then m.dead[guid] = nil end
    if m.status == "active" and m.recipient and m.recipient.guid == guid then
        End(m, events, now, "lost", "estimated", { reason = reason })
    end
    return events
end

function M.Alive(m, guid)
    if guid then m.dead[guid] = nil end
end

-- The spell's cooldown. cd = { readable, start, duration, gcd, known }; nil or unreadable means not known.
function M.Cooldown(m, now, cd)
    local events = {}
    local before = m.cooldown and m.cooldown.ready
    if not cd or not cd.readable then
        m.cooldown = { confidence = "unknown" }
        m.castable, m.castReason = nil, "cooldown-unreadable"
        return events
    end
    local duration, start = cd.duration or 0, cd.start or 0
    local ready = duration == 0 or cd.gcd == true or start + duration <= now
    m.cooldown = { confidence = "verified", ready = ready, start = start, duration = duration, endsAt = (duration > 0 and not cd.gcd) and start + duration or nil }
    if cd.known == false then m.castable, m.castReason = false, "not-known"
    elseif not ready then m.castable, m.castReason = false, "cooldown"
    else m.castable, m.castReason = true, nil end
    if before == false and ready then Push(m, events, "cooldownReady", now, {}) end
    return events
end

-- Time alone: an estimated prayer runs out, a cooldown finishes.
function M.Tick(m, now)
    local events = {}
    if m.status == "active" and m.confidence ~= "verified" and m.expiresAt and now >= m.expiresAt and not (m.castAt and now - m.castAt <= M.CONFIRM_WINDOW) then
        End(m, events, now, "expired", "estimated", { unused = m.charges })
    end
    local cd = m.cooldown
    if cd and cd.ready == false and cd.endsAt and now >= cd.endsAt then
        cd.ready = true
        if m.castReason == "cooldown" then m.castable, m.castReason = true, nil end
        Push(m, events, "cooldownReady", now, {})
    end
    return events
end

function M.Reset(m, now, reason)
    local events = {}
    Clear(m)
    m.status, m.confidence, m.source, m.dead, m.lastEnd = "unknown", "unknown", "none", {}, nil
    m.cooldown, m.castable, m.castReason, m.others, m.ownCount, m.readable = { confidence = "unknown" }, nil, nil, nil, nil, nil
    Push(m, events, "reset", now, { reason = reason })
    return events
end

-- Seconds until the prayer's end and until the spell is ready again, for `now`; nil when not known.
function M.Remaining(m, now)
    if m.status ~= "active" or not m.expiresAt then return nil end
    return math.max(0, m.expiresAt - now)
end
function M.CooldownLeft(m, now)
    local cd = m.cooldown
    if not cd or cd.confidence ~= "verified" then return nil end
    if cd.ready or not cd.endsAt then return 0 end
    return math.max(0, cd.endsAt - now)
end

-- Which moment of these events is worth a sound: "last" (one charge left), "jump", "expired" (ran out with charges
-- unused) or "lost" (the recipient died or left); nil for none. Never from a guess: a jump or a charge needs a verified
-- reading, and an estimated end says nothing. view is the state after the events.
function M.Cue(events, view)
    local cue
    for _, ev in ipairs(events or {}) do
        if (ev.type == "jump" or ev.type == "consume") and view.confidence == "verified" then
            if ev.charges == 1 then return "last" end
            if ev.type == "jump" then cue = "jump" end
        elseif ev.type == "expired" and view.lastEnd and view.lastEnd.confidence == "verified" then cue = "expired"
        elseif ev.type == "lost" then cue = "lost" end
    end
    return cue
end

-- A copy a renderer may keep and change.
function M.View(m, now)
    local v = {
        status = m.status, confidence = m.confidence, source = m.source, stale = m.stale or false,
        recipient = Person(m.recipient), charges = m.charges, maxCharges = m.maxCharges,
        expiresAt = m.expiresAt, duration = m.duration, assumed = Copy(m.assumed),
        others = m.others, ownCount = m.ownCount, readable = m.readable,
        cooldown = Copy(m.cooldown), castable = m.castable, castReason = m.castReason,
        lastEnd = Copy(m.lastEnd), seq = m.seq, now = now,
        remaining = M.Remaining(m, now), cooldownLeft = M.CooldownLeft(m, now),
    }
    return v
end
