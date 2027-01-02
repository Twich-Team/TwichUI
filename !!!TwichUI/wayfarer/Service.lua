-- Wayfarer's eyes and memory. It watches only what the client gives away: where the player stands, how fast they
-- are walking, and what a dockmaster shouts. A transport is recognised by the player being carried without walking,
-- along a route's own departure path. Nothing is sent to anyone.
--
--   W.Listen(owner, fn, options) / W.Forget(owner)   fn(state or nil) once a second while something is listening
--   W.At(route, index)   the same row for any stop, wherever the player is (seconds = nil when not known)
--   W.State(options)   { phase = "aboard"|"near"|"boarding", route, kind, destination, seconds, approx,
--                        confidence, warning, alternates = { { destination, seconds, phase } } } or nil
--   options: distance (yards, default 75), warning (seconds, 0 for none), provider (false to ignore add-ons),
--            guild (false to neither share with nor hear the guild)
local R = TwichUI
local W = R.Wayfarer
local S = W.Schedule

W.DISTANCE, W.EXIT, W.DOCK, W.SWITCH = 75, 1.35, 60, 20
local listeners = {}
local ticker, here, last, ride, candidate, still, skipped, base, loading, count

local function Plain(v)
    if (issecretvalue and issecretvalue(v)) or (canaccessvalue and not canaccessvalue(v)) then return nil end
    return v
end

-- Server time with GetTime's fraction: GetServerTime() counts whole seconds.
function W.Now()
    local offset = GetServerTime() - GetTime()
    if not base or offset > base or offset < base - 2 then base = offset end
    return GetTime() + base
end

local function Distance(n, w, n2, w2) return math.sqrt((n - n2) ^ 2 + (w - w2) ^ 2) end

local function Store()
    if type(TwichUIDB) ~= "table" then return {} end
    if type(TwichUIDB.wayfarer) ~= "table" then TwichUIDB.wayfarer = {} end
    local realm = GetRealmName and Plain(GetRealmName())
    if type(realm) ~= "string" or realm == "" then realm = "unknown" end -- Forever can give an empty name
    if type(TwichUIDB.wayfarer[realm]) ~= "table" then TwichUIDB.wayfarer[realm] = {} end
    return TwichUIDB.wayfarer[realm]
end

function W.Saved(route)
    local row = Store()[route.id]
    if type(row) == "table" and type(row.anchor) == "number" and type(row.seen) == "number"
        and type(row.source) == "string" then return row end
end

-- Where in its loop each sighting put a route, kept across restarts (last 100). If the same route keeps the same
-- phase before and after a server restart, loops are tied to the server clock and timings could be shown at login.
-- Read from saved variables by hand; nothing in the game uses it.
local function Log(route, anchor, source, now)
    if type(TwichUIDB) ~= "table" then return end
    if type(TwichUIDB.wayfarerLog) ~= "table" then TwichUIDB.wayfarerLog = {} end
    local log = TwichUIDB.wayfarerLog
    log[#log + 1] = ("%s %s %d %.1f %s"):format(GetRealmName and Plain(GetRealmName()) or "unknown", route.id, now,
        anchor % route.period, source)
    while #log > 100 do table.remove(log, 1) end
end

-- A new sighting replaces the old one. If it contradicts a sighting that should still have been good, the server
-- has restarted and every other loop on this realm has moved too.
function W.Observe(route, anchor, source, now)
    now = now or W.Now()
    local store, old = Store(), W.Saved(route)
    -- two sightings that disagree within a few minutes cannot both be right, and no restart is that quick: keep the first
    local own = old and not S.SECOND_HAND[old.source]
    if own and now - old.seen < 180
        and S.Disagrees(route, anchor, old.anchor) then return end
    local confidence = old and S.Confidence(route, old, now)
    -- only the player's own earlier ride is evidence that the server restarted
    if own and (confidence == "fresh" or confidence == "estimated") and S.Disagrees(route, anchor, old.anchor) then wipe(store) end
    store[route.id] = { anchor = anchor, seen = now, source = source }
    Log(route, anchor, source, now)
    if W.Guild then W.Guild.Share(route) end
end

-- A guildmate's sighting. It fills a gap or freshens old news; it never displaces the player's own recent ride
-- (other layers may run differently) unless it is clearly newer, and it never clears other routes.
-- A stranger's report (weak) is only taken when nothing usable is known.
function W.Heard(route, anchor, seen, now, source, weak)
    local old = W.Saved(route)
    if old then
        local known = S.Confidence(route, old, now)
        if weak and known ~= "unknown" and known ~= "uncertain" then return end
        -- a guildmate's confirmed timing replaces an unconfirmed one, however old
        if seen <= old.seen and not (old.source == "unconfirmed" and source == nil) then return end
        local mine = not S.SECOND_HAND[old.source] and S.Confidence(route, old, now) == "fresh"
        if mine and seen - old.seen < 600 then return end
    end
    Store()[route.id] = { anchor = anchor, seen = seen, source = source or "guild" }
end

-- The best timing for one stop: our own sighting, or an add-on's when ours is weak or missing.
function W.Timing(route, index, now, provider)
    local own = W.Saved(route)
    local confidence = S.Confidence(route, own, now)
    if confidence ~= "fresh" and provider ~= false and W.Provider then
        local other = W.Provider.Observation(route, index, now)
        local theirs = S.Confidence(route, other, now)
        if theirs == "synced" or theirs == "estimated" and confidence ~= "estimated" then return other, theirs end
    end
    return own, confidence
end

local function Position()
    if not UnitPosition then return end
    local ok, n, w, _, instance = pcall(UnitPosition, "player")
    n, w, instance = ok and Plain(n), ok and Plain(w), ok and Plain(instance)
    if type(n) == "number" and type(w) == "number" and type(instance) == "number" then return n, w, instance end
end

local function Read()
    -- dungeons and raids have no transports, and their positions are not given out
    if IsInInstance then
        local inside, kind = IsInInstance()
        inside, kind = Plain(inside), Plain(kind)
        if inside and (kind == "party" or kind == "raid" or kind == "pvp" or kind == "arena") then return end
    end
    local n, w, instance = Position()
    if not n then return end
    local speed = GetUnitSpeed and Plain(GetUnitSpeed("player"))
    local afloat = UnitOnTaxi and Plain(UnitOnTaxi("player")) or IsSwimming and Plain(IsSwimming())
    local other = afloat or IsFalling and Plain(IsFalling())
    return { n = n, w = w, instance = instance, at = W.Now(), speed = type(speed) == "number" and speed or nil,
        other = other and true or false, afloat = afloat and true or false }
end

local function NearestStop(route, sample, reach)
    local best, found
    for index, stop in ipairs(route.stops) do
        if stop.instance == sample.instance then
            local d = Distance(sample.n, sample.w, stop.n, stop.w)
            if d <= reach and (not best or d < best) then best, found = d, index end
        end
    end
    return found, best
end

-- Which departure explains the way the player is being carried?
local function Match(sample)
    local elapsed = sample.at - candidate.at
    if elapsed < 11 then return end
    local dn, dw = sample.n - candidate.n, sample.w - candidate.w
    local moved = Distance(0, 0, dn, dw)
    local best, second, route, index, t
    for _, option in ipairs(W.routes) do
        local i, from = NearestStop(option, candidate, W.DOCK)
        local stop = i and option.stops[i]
        -- a departure starts at the dock and leaves it: a transport coming in ends up nearer, not farther
        if stop and moved >= 45 and Distance(sample.n, sample.w, stop.n, stop.w) >= from + 30 then
            local err, at = S.Fit(stop, dn, dw, elapsed)
            if err and (not best or err < best) then second, best, route, index, t = best, err, option, i, at
            elseif err and (not second or err < second) then second = err end
        end
    end
    -- the two tram cars run side by side, so their paths agree: the starting dock settles it
    if best and best <= math.min(30, moved * .35) and (not second or second - best >= 15 or route.kind == "tram") then
        local departed = sample.at - t
        W.Observe(route, departed - route.stops[index].depart, "departure", sample.at)
        ride = { route = route, from = index, to = S.Next(route, index), departed = departed }
        candidate = nil
    elseif elapsed > 24 then
        candidate = nil
    end
end

local function EndRide() ride, still = nil, nil end

-- One position sample, once a second. Everything boarding-related is decided here.
function W.Sample(sample)
    local previous = last
    last, here = sample, sample
    if not sample then return end
    local moved, rate = 0, 0
    if previous and previous.instance == sample.instance and sample.at > previous.at then
        moved = Distance(sample.n, sample.w, previous.n, previous.w)
        rate = moved / (sample.at - previous.at)
    end
    if rate > 150 then candidate = nil; EndRide(); return end -- a teleport
    local walking = not sample.speed or sample.speed > 0
    local carried = not walking and not sample.other and rate > 2.5
    local resting = not walking and previous and previous.instance == sample.instance and moved < .6
    if resting then still = still or previous.at else still = nil end

    if ride then
        local from, to = ride.route.stops[ride.from], ride.route.stops[ride.to]
        local eta = ride.departed + S.Ride(ride.route, ride.from)
        local near = sample.instance == to.instance and Distance(sample.n, sample.w, to.n, to.w) <= 90
        if sample.instance ~= from.instance and sample.instance ~= to.instance then EndRide()
        -- a jump on deck is not leaving the ship: only a flight path or the water is
        elseif sample.afloat or sample.at > eta + 90 then EndRide()
        elseif near and still and sample.at - still >= 5 and sample.at >= eta - 25 then
            W.Observe(ride.route, still - to.arrive, "arrival", sample.at)
            EndRide()
        elseif near and walking and sample.at >= eta + 5 then EndRide()
        elseif not near and still and sample.at - still >= 12 and sample.at - ride.departed >= 20 then EndRide()
        end
        return
    end
    if candidate then
        if sample.other or sample.instance ~= candidate.instance or still and sample.at - still >= 3 then candidate = nil
        else Match(sample) end
    elseif carried and previous and not previous.other then
        for _, route in ipairs(W.routes) do
            if NearestStop(route, previous, W.DOCK) then
                candidate = { n = previous.n, w = previous.w, instance = previous.instance, at = previous.at }
                break
            end
        end
    end
end

local function Mine(route)
    local side = UnitFactionGroup and Plain(UnitFactionGroup("player"))
    return route.faction == "Neutral" or not side or route.faction == side
end

local function Stop(route, index, now, options)
    local observation, confidence = W.Timing(route, index, now, options.provider)
    local row = { route = route.id, kind = route.kind, destination = route.stops[S.Next(route, index)].name,
        origin = route.stops[index].name, confidence = confidence, phase = "near", stop = index }
    row.source = observation and observation.source
    if confidence == "fresh" or confidence == "synced" or confidence == "estimated" then
        local docked, arrive, depart = S.Status(route, index, observation.anchor, now)
        row.phase, row.seconds = docked and "boarding" or "near", docked and depart or arrive
        row.approx = confidence ~= "fresh"
    end
    return row
end

-- One stop's next call, for places that show a dock the player is not at (the map). Add-on timings are left
-- out only when every listening data bar has turned them off.
function W.At(route, index, now)
    local provider = next(listeners) == nil
    for _, entry in pairs(listeners) do provider = provider or entry.options.provider ~= false end
    return Stop(route, index, now or W.Now(), { provider = provider })
end

-- The dock the player is at: kept until they leave it, or another one is clearly closer.
local function Near(now, options, selected)
    local reach = options.distance or W.DISTANCE
    local found, chosen = {}, nil
    for _, route in ipairs(W.routes) do
        if Mine(route) then
            local index, d = NearestStop(route, here, reach * W.EXIT)
            local key = index and route.id .. ":" .. index
            if index and (d <= reach or key == selected) then
                local row = Stop(route, index, now, options)
                row.key, row.distance = key, d
                found[#found + 1] = row
                if key == selected then chosen = row end
            end
        end
    end
    table.sort(found, function(a, b)
        if math.abs(a.distance - b.distance) > W.SWITCH then return a.distance < b.distance end
        if (a.seconds or 1e9) ~= (b.seconds or 1e9) then return (a.seconds or 1e9) < (b.seconds or 1e9) end
        return a.key < b.key
    end)
    local best = found[1]
    if chosen and best and chosen.distance - best.distance <= W.SWITCH then best = chosen end
    if not best then return end
    local others = {}
    for _, row in ipairs(found) do if row ~= best then others[#others + 1] = row end end
    best.alternates = others
    return best
end

function W.State(options, selected)
    options = options or {}
    if not here then return end
    local now = W.Now()
    local state
    if ride then
        local route = ride.route
        state = { phase = "aboard", route = route.id, kind = route.kind, destination = route.stops[ride.to].name,
            seconds = math.max(0, ride.departed + S.Ride(route, ride.from) - now), confidence = "fresh",
            approx = false, alternates = {} }
    else
        state = Near(now, options, selected)
    end
    if state and state.phase == "boarding" then state.warning = state.seconds <= (options.warning or 30) end
    return state
end

-- guild sharing runs while any listener wants it
local function ShareSetting()
    local guild, voyager = false, false
    for _, entry in pairs(listeners) do
        guild = guild or entry.options.guild ~= false
        voyager = voyager or entry.options.provider ~= false
    end
    if W.Guild then W.Guild.Enable(guild) end
    if W.Voyager then W.Voyager.Enable(voyager) end
end

local function Deliver(owner, entry)
    local state = W.State(entry.options, entry.selected)
    entry.selected = state and state.key
    local ok, err = pcall(entry.fn, state, owner)
    if not ok then R.Fault("wayfarer listener", err) end
end

local function NearAnyDock()
    if not here then return false end
    for _, route in ipairs(W.routes) do
        if NearestStop(route, here, 400) then return true end
    end
end

function W.Tick()
    -- far from every dock and not travelling: look every fifth second
    count = (count or 0) + 1
    if not ride and not candidate and skipped and count % 5 ~= 0 then return end
    local sample = Read()
    if sample then W.Sample(sample) else here, last, candidate = nil, nil, nil end
    skipped = not NearAnyDock()
    for owner, entry in pairs(listeners) do Deliver(owner, entry) end
end

-- A dockmaster's call fixes the loop to the second. Text the client keeps secret is left alone.
local SHOUTS = {
    { "Windshapers Dockmaster", "Skycutter", "zephras-mulgore", 1 },
    { "High Order Dockmaster", "just arrived", "zephras-dalaran", 1 },
    { "Arcanist Laurain", "just arrived", "zephras-dalaran", 2 },
}
local function OnShout(message, sender)
    message, sender = Plain(message), Plain(sender)
    if type(message) ~= "string" or type(sender) ~= "string" then return end
    for _, shout in ipairs(SHOUTS) do
        if sender == shout[1] and message:find(shout[2], 1, true) then
            for _, route in ipairs(W.routes) do
                if route.id == shout[3] then
                    local now = W.Now()
                    W.Observe(route, now - route.stops[shout[4]].arrive, "announcement", now)
                end
            end
        end
    end
end
-- A loading screen on the way over the sea keeps the journey; only the last position is stale.
local function OnLeaving() loading, last, candidate, still = true, nil, nil, nil end
-- entering the world is also when the guild can first be asked
local function OnEntering()
    loading, last, skipped = false, nil, false
    ShareSetting()
end

local EVENTS = { CHAT_MSG_MONSTER_SAY = OnShout, CHAT_MSG_MONSTER_YELL = OnShout, PLAYER_LEAVING_WORLD = OnLeaving,
    PLAYER_ENTERING_WORLD = OnEntering }

local function Watch(on)
    if (ticker ~= nil) == on then return end
    for event, fn in pairs(EVENTS) do pcall(on and R.On or R.Off, R, event, fn) end
    if on then
        ticker = C_Timer.NewTicker(1, function() if not loading then W.Tick() end end)
    else
        ticker:Cancel()
        -- the journey is kept: a data bar rebuilt after a loading screen listens again at once, and it expires itself
        ticker, here, last, candidate, still, skipped = nil, nil, nil, nil, nil, nil
    end
end

function W.Listen(owner, fn, options)
    listeners[owner] = { fn = fn, options = options or {} }
    Watch(true)
    ShareSetting()
    local sample = Read()
    if sample then W.Sample(sample) end
    Deliver(owner, listeners[owner])
end
function W.Forget(owner)
    listeners[owner] = nil
    ShareSetting()
    if not next(listeners) then Watch(false) end
end
function W.Reset() ride, candidate, still, here, last, skipped, base, loading = nil, nil, nil, nil, nil, nil, nil, nil end
