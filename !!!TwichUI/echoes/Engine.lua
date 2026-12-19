-- TwichUI: Echoes of Faith, the engine and its renderer contract
-- Holds the live model (Tracker.lua feeds it from the game) and the simulated one (Simulate.lua feeds it made-up
-- events), says which of them a renderer should show, and tells subscribers when anything changed. A renderer only
-- ever calls the functions below; it never reads a unit, an aura or the combat log itself.
--
--   E.GetState()            a fresh copy of the state now (the simulation's while it is previewing); see Model.lua
--   E.Subscribe(fn)         fn(view, events): after every change. events lists what happened ({ type, at, ... }), and is
--                           empty for a plain refresh (a timer tick, a setting). Returns a function that unsubscribes.
--   E.Now()                 the clock the model runs on (GetTime)
--   E.IsPreview()           true while the state shown is simulated
--   E.Available()           true when the feature can run for this character (a Priest)
--   E.Config                the settings (Config.lua)
--   E.EVENTS                the event names

local R = TwichUI
local M = R.EchoesModel
local E = {}
R.Echoes = E

E.EVENTS, E.Config = M.EVENTS, R.EchoesConfig
E.live, E.sim = M.New(), nil
local subscribers = {}

E.simOffset = 0   -- seconds the simulation has skipped ahead; zero outside a preview
function E.Now() return (GetTime and GetTime() or 0) + (E.sim and E.simOffset or 0) end

function E.IsPreview() return E.sim ~= nil end

local function Active() return E.sim or E.live end

function E.GetState() return M.View(Active(), E.Now()) end

function E.Subscribe(fn)
    subscribers[#subscribers + 1] = fn
    return function()
        for i, f in ipairs(subscribers) do if f == fn then table.remove(subscribers, i) break end end
    end
end

-- source: "live" or "sim" (what changed). Events from the model not on show are not passed on.
function E.Publish(source, events)
    local showing = (source == "sim") == (E.sim ~= nil)
    if not showing and #(events or {}) > 0 then return end
    local view = E.GetState()
    for _, fn in ipairs(subscribers) do
        local ok, err = pcall(fn, view, events or {})
        if not ok then R.Fault("echoes of faith", err) end
    end
end

function E.Available()
    if E.testClass ~= nil then return E.testClass == "PRIEST" end
    if not UnitClass then return false end
    local _, class = UnitClass("player")
    return class == "PRIEST"
end

function E.Enabled() return R:Enabled("echoesOfFaith") end

-- Simulation: a second model, driven by Simulate.lua, shown in place of the live one.
function E.StartPreview()
    if E.sim then return E.sim end
    E.sim = M.New()
    E.Publish("sim", {})
    return E.sim
end

function E.StopPreview()
    if not E.sim then return end
    E.sim, E.simOffset = nil, 0
    E.Publish("live", {})
end
