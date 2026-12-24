-- TwichUI: Echoes of Faith, the simulated preview
-- Drives a second model with made-up events so a renderer (and a tester) can see every state without a Priest, a group or
-- a fight. It is a fake world, not a fake model: each action changes the made-up "world" (who has the prayer, how many
-- charges, whether the game would hide auras) and then hands the model the same observation shape Tracker.Scan builds, so
-- the model runs the same code as in the game. Nothing here touches a unit, a chat channel or a saved setting.
--
--   Sim.Start(), Sim.Stop(), Sim.Active()
--   Sim.Play()       Start, then loop through a cast, jumps, spent charges and the cooldown until Stop
--   Sim.Do(action)   cast, jump, consume, final, expire, recast, lose, hide, show, cooldown, ready, reset
--   Sim.ACTIONS      { { key, label, help }, ... } for a settings button row

local R = TwichUI
local E, M = R.Echoes, R.EchoesModel
local Sim = {}
R.EchoesSim = Sim

Sim.PEOPLE = {
    { guid = "Sim-Player-1", name = "Elyndra", unit = "party1" },
    { guid = "Sim-Player-2", name = "Brannock", unit = "party2" },
    { guid = "Sim-Player-3", name = "Sorrel", unit = "party3" },
    { guid = "Sim-Pet-1", name = "Ash (pet)", unit = "partypet1" },
}
Sim.ACTIONS = {
    { "cast", "Cast", "Cast Prayer of Mending on the first person." },
    { "jump", "Jump", "It jumps to the next person and loses a charge." },
    { "consume", "Use a charge", "The same person is healed again and loses a charge." },
    { "final", "Last charge", "The last charge is used and the prayer ends." },
    { "expire", "Expire", "Time runs out with charges unused." },
    { "recast", "Recast", "Cast again on someone else while one is active." },
    { "lose", "Recipient dies", "The person holding it dies." },
    { "hide", "Hide auras", "The game starts hiding auras (as in some fights): values become estimated." },
    { "show", "Show auras", "Auras are readable again." },
    { "cooldown", "Start cooldown", "The spell goes on a short cooldown." },
    { "ready", "Cooldown done", "The cooldown finishes." },
    { "reset", "Reset", "Back to nothing active." },
}

local DURATION, CHARGES, CD = 30, 5, 12
local world, ticker, demo

local function Fresh() return { who = nil, charges = nil, expiresAt = nil, hidden = false, cdUntil = nil } end

local function Now() return E.Now() end

local function Obs()
    local o = { readable = not world.hidden, ownCount = world.who and 1 or 0, others = 0, roster = {} }
    for _, p in ipairs(Sim.PEOPLE) do o.roster[p.guid] = true end
    if world.who and not world.hidden then
        local p = Sim.PEOPLE[world.who]
        o.own = { guid = p.guid, name = p.name, unit = p.unit, charges = world.charges, duration = DURATION, expiresAt = world.expiresAt }
    end
    return o
end

local function CooldownInfo()
    if world.cdUntil then return { readable = true, start = world.cdUntil - CD, duration = CD, known = true } end
    return { readable = true, start = 0, duration = 0, known = true }
end

local function Out(events) E.Publish("sim", events) end

local function See() Out(M.Observe(E.sim, Now(), Obs())) end

function Sim.Active() return E.sim ~= nil end

function Sim.Start()
    E.StartPreview()
    world = Fresh()
    M.Reset(E.sim, Now(), "simulation")
    See()
    Out(M.Cooldown(E.sim, Now(), CooldownInfo()))
    if not ticker then
        ticker = C_Timer.NewTicker(0.5, function()
            if not E.sim then return end
            Out(M.Tick(E.sim, Now()))
        end)
    end
end

function Sim.Stop()
    if ticker then ticker:Cancel(); ticker = nil end
    if demo then demo:Cancel(); demo = nil end
    world = nil
    E.StopPreview()
end

local function Cast(person)
    world.who, world.charges, world.expiresAt = person, CHARGES, Now() + DURATION
    local p = Sim.PEOPLE[person]
    Out(M.Cast(E.sim, Now(), p))
    -- the game shows the aura a moment later; the model is told the way Tracker.Rescan tells it
    E.simOffset = E.simOffset + 0.3
    See()
    world.cdUntil = Now() + CD
    Out(M.Cooldown(E.sim, Now(), CooldownInfo()))
end

local function Lose()
    world.who, world.charges, world.expiresAt = nil, nil, nil
end

-- Moves the clock on by seconds, so an expiry needs no waiting.
local function Skip(seconds)
    E.simOffset = E.simOffset + seconds
end

function Sim.Do(action)
    if not E.sim then Sim.Start() end
    if not world then world = Fresh() end
    local active = world.who ~= nil
    if action == "cast" then
        Cast(1)
    elseif action == "recast" then
        Cast(active and (world.who % #Sim.PEOPLE) + 1 or 2)
    elseif action == "jump" then
        if not active then return false, "Cast first." end
        if world.charges <= 1 then return Sim.Do("final") end
        world.who = (world.who % #Sim.PEOPLE) + 1
        world.charges = world.charges - 1
        Skip(1.5)
        See()
    elseif action == "consume" then
        if not active then return false, "Cast first." end
        if world.charges <= 1 then return Sim.Do("final") end
        world.charges = world.charges - 1
        Skip(1.5)
        See()
    elseif action == "final" then
        if not active then return false, "Cast first." end
        Lose()
        Skip(1.5)
        See()
    elseif action == "expire" then
        if not active then return false, "Cast first." end
        Skip(math.max(0, world.expiresAt - Now()) + 0.5)
        Lose()
        See()
    elseif action == "lose" then
        if not active then return false, "Cast first." end
        local p = Sim.PEOPLE[world.who]
        Out(M.Gone(E.sim, Now(), p.guid, "died"))
        Lose()
        See()
    elseif action == "hide" then
        world.hidden = true
        See()
    elseif action == "show" then
        world.hidden = false
        See()
    elseif action == "cooldown" then
        world.cdUntil = Now() + CD
        Out(M.Cooldown(E.sim, Now(), CooldownInfo()))
    elseif action == "ready" then
        Skip(math.max(0, (world.cdUntil or Now()) - Now()) + 0.1)
        world.cdUntil = nil
        Out(M.Cooldown(E.sim, Now(), CooldownInfo()))
    elseif action == "reset" then
        world = Fresh()
        E.simOffset = 0
        M.Reset(E.sim, Now(), "simulation")
        See()
        Out(M.Cooldown(E.sim, Now(), CooldownInfo()))
    else
        return false, "Unknown action."
    end
    return true
end

local DEMO = { "cast", "ready", "jump", "consume", "jump", "consume", "final", "reset" }

function Sim.Play()
    Sim.Start()
    if demo then return end
    local step = 0
    demo = C_Timer.NewTicker(1.6, function()
        if not E.sim then return end
        step = step % #DEMO + 1
        Sim.Do(DEMO[step])
    end)
end
