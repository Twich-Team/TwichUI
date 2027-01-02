-- Wayfarer: boats, zeppelins, airships and the tram. This file is the arithmetic only: no events, no client reads.
-- A route is a loop of `period` seconds; each stop says when in the loop the transport arrives and leaves. One
-- sighting fixes the loop to the server clock (`anchor`: a server time at which the loop was at zero).
local R = TwichUI
local W = R.Wayfarer or {}
R.Wayfarer = W
W.routes = W.routes or {}
local S = {}
W.Schedule = S

S.FRESH_AGE, S.MAX_ESTIMATE_AGE, S.EXPIRY = 45 * 60, 6 * 3600, 12 * 3600

function S.Next(route, stop) return stop % #route.stops + 1 end
function S.Ride(route, from) return (route.stops[S.Next(route, from)].arrive - route.stops[from].depart) % route.period end

function S.Status(route, index, anchor, now)
    local stop, period = route.stops[index], route.period
    local at = (now - anchor) % period
    local docked = (at - stop.arrive) % period < (stop.depart - stop.arrive) % period
    return docked, (stop.arrive - at) % period, (stop.depart - at) % period
end

-- sightings the player did not make, and the error in seconds each starts with
S.SECOND_HAND = { provider = 8, guild = 3, voyager = 5, unconfirmed = 6 }

-- How far a sighting can be trusted. The error grows with every lap since it was made.
--   "fresh"      seen by this character lately        "synced"    another add-on's timing
--   "estimated"  older, shown with ~                  "uncertain" too old for a number
--   "unknown"    nothing usable
function S.Confidence(route, observation, now)
    if not observation then return "unknown" end
    local age = math.max(0, now - observation.seen)
    if age >= S.EXPIRY then return "unknown" end
    local source = observation.source
    local provider = S.SECOND_HAND[source]
    local err = (S.SECOND_HAND[source] or 2) + age / route.period * (route.drift or 1)
    if age < S.FRESH_AGE and err <= 5 and not provider then return "fresh", err end
    if age < S.FRESH_AGE and err <= 12 then return "synced", err end
    if age < S.MAX_ESTIMATE_AGE and err <= 20 then return "estimated", err end
    if err <= 60 then return "uncertain", err end
    return "unknown", err
end

-- Do two anchors describe different loops? (more than `slack` seconds apart around the circle)
function S.Disagrees(route, a, b, slack)
    local d = (a - b) % route.period
    return math.min(d, route.period - d) > (slack or 30)
end

-- Where a stop's outbound path is `t` seconds after leaving: yards north and west of the dock.
function S.Out(stop, t)
    local pt, pn, pw = 0, 0, 0
    for _, sample in ipairs(stop.out or {}) do
        if t <= sample[1] then
            local share = (t - pt) / (sample[1] - pt)
            return pn + (sample[2] - pn) * share, pw + (sample[3] - pw) * share
        end
        pt, pn, pw = sample[1], sample[2], sample[3]
    end
end

-- The seconds since departure that best explain a displacement seen about `elapsed` seconds after motion began.
function S.Fit(stop, dn, dw, elapsed)
    local best, at
    for t = math.max(1, elapsed - 3), elapsed + 5, .5 do
        local n, w = S.Out(stop, t)
        if n then
            local err = math.sqrt((n - dn) ^ 2 + (w - dw) ^ 2)
            if not best or err < best then best, at = err, t end
        end
    end
    return best, at
end
