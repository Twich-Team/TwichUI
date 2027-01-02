-- A unit's cast or channel, as the client hands it out. Data only: no frames, no state, nothing stored.
-- Names, icons and durations may be restricted; they are passed straight on to native widgets and never compared,
-- added up or read back. castBarID is never restricted, so it is what tells one cast from the next.
--
--   U.Read(unit, mode, out)      mode "cast" or "channel"; out.ok, out.name, out.icon, out.id
--   U.Duration(unit, mode)       the native duration object, or nil
--   U.Running(unit, mode, id)    whether that cast or channel is still going
--   U.Lag()                      the connection's latency to the world in seconds, or nil
local V = TwichUI.PersonalVitals

local U = {}
V.CastUnit = U

function U.Read(unit, mode, out)
    local name, text, icon, id, _
    if mode == "channel" then
        name, text, icon, _, _, _, _, _, _, _, id = UnitChannelInfo(unit)
    else
        name, text, icon, _, _, _, _, _, _, id = UnitCastingInfo(unit)
    end
    out.ok = type(name) ~= "nil"
    if type(text) == "string" then out.name = text else out.name = name end
    out.icon = icon
    out.id = type(id) == "number" and id or nil
    return out
end

function U.Duration(unit, mode)
    local source = mode == "channel" and UnitChannelDuration or UnitCastingDuration
    if not source then return nil end
    local ok, duration = pcall(source, unit)
    if ok and type(duration) ~= "nil" then return duration end
    return nil
end

-- The client refreshes these figures itself every so often; they are the player's own and never restricted.
function U.Lag()
    if not GetNetStats then return nil end
    local _, _, home, world = GetNetStats()
    local ms = (type(world) == "number" and world > 0) and world or home
    if type(ms) ~= "number" or ms <= 0 then return nil end
    return ms / 1000
end

local probe = {}
function U.Running(unit, mode, id)
    U.Read(unit, mode, probe)
    local going = probe.ok and (id == nil or probe.id == id)
    probe.name, probe.icon = nil, nil
    return going
end
