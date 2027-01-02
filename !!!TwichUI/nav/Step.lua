-- TwichUI: Navigation, the next step in a few words
-- For a view with room for one line (the adaptive centerpiece): where to go next, with no distances, turns or times.
-- NS.Listen(owner, fn) calls fn(value) now and whenever the step changes; value is nil when nothing is being navigated,
-- else { text, destination, icon, arrow }. `arrow` is true while there is a direction to point in (nav/Arrow.lua turns it).

local R = TwichUI
local NV = R.Nav
local NS = {}
R.NavStep = NS

local ICONS = { boat = "forged_context_boat", zeppelin = "forged_context_zeppelin", airship = "forged_context_zeppelin" }
local DEFAULT_ICON = "forged_context_exploration"

function NS.Value(s)
    local dest = s.dest
    if not dest then return nil end
    local legs = s.legs
    local L = legs and legs[s.leg or 1] or nil
    local text, icon, arrow = nil, DEFAULT_ICON, nil
    if s.state == "arrived" then text = "Arrived"
    elseif s.state == "loading" then text = "Loading the route…"
    elseif s.state == "unavailable" then text = "Position unavailable"
    elseif s.state == "riding" then text = s.reason == "taxi" and "In flight" or "Stay aboard"
    elseif s.state == "noroute" then
        arrow = s.fallback or nil
        text = s.fallback and ("Head toward " .. dest.name) or "No route"
    elseif not L or (L.kind == "walk" and not L.route) then text = "Finding a route…"
    elseif L.kind == "walk" then
        arrow = true
        local to = (not L.to or L.to == "G") and dest.name or ("the " .. (L.toLabel or L.toName))
        local swim = L.route.swim and L.route.swim[s.seg or 1]
        text = (swim and "Swim to " or "Walk to ") .. to
    else
        icon = L.kind == "ferry" and ICONS[L.transport] or DEFAULT_ICON
        text = L.kind == "flight" and ("Fly to " .. L.toName) or s.instruction
    end
    return { text = text or "Finding a route…", destination = dest.name, icon = icon, arrow = arrow }
end

local listeners = {}
local current, key

local function Key(v) return v and table.concat({ v.text, v.destination, v.icon, tostring(v.arrow) }, "\n") or "" end

local function Update()
    if not next(listeners) then return end
    local value = NV.Active() and NS.Value(NV.Snapshot()) or nil
    local k = Key(value)
    if k == key then return end
    current, key = value, k
    for _, fn in pairs(listeners) do
        local ok, err = pcall(fn, value)
        if not ok then R.Fault("navigation step", err) end
    end
end

function NS.Listen(owner, fn)
    if not next(listeners) then
        current = NV.Active() and NS.Value(NV.Snapshot()) or nil
        key = Key(current)
    end
    listeners[owner] = fn
    fn(current)
end

function NS.Forget(owner) listeners[owner] = nil end

NV.Subscribe(function(event) if event ~= "position" then Update() end end)
