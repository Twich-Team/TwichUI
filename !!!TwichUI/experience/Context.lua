-- The Living Forge: what is true about the player and the place, in one place. The facts have the shape the rule
-- conditions already read (reminders/Conditions.lua, type "player"), so a presentation policy is an ordinary rule
-- and there is no second rule engine. Nothing is registered until somebody listens.
--
--   K.Listen(owner, fn) / K.Forget(owner)    fn(state, facts) now and after a change
--   K.State()      { environment = "sanctuary"|"adventure"|"delve", combat = bool, presentation = "battle"|environment }
--   K.Facts()      { combat, life, mounted, resting, place, target, group, vehicle }  nil = the game has not said
--   K.Resolve(facts) -> state      pure, for previews and tests
--
-- Entering combat counts at once. Leaving it, and moving between places, waits a moment, so nothing flickers.
-- "Peril" is a look the gallery previews; no fact sets it here, because this client can hide the health it would need.

local R = TwichUI
local X = R.Experience
local K = {}
X.Context = K

K.LEAVE_COMBAT = 2     -- seconds calm before a fight counts as over
K.SETTLE = 0.5         -- seconds a new place must hold
K.PRESENTATIONS = { "sanctuary", "adventure", "delve", "battle", "peril" }
K.NAMES = { sanctuary = "Sanctuary", adventure = "Adventure", delve = "Delve", battle = "Battle", peril = "Peril" }
K.stats = { reads = 0, changes = 0 }

local function Plain(v)
    if (issecretvalue and issecretvalue(v)) or (canaccessvalue and not canaccessvalue(v)) then return nil end
    return v
end

function K.Resolve(facts)
    local environment = "adventure"
    if facts.place == "dungeon" or facts.place == "raid" or facts.place == "other" then environment = "delve"
    elseif facts.resting == true then environment = "sanctuary" end
    local combat = facts.combat == true
    local kind = facts.instanceKind
    local activity = kind == "pvp" and "battleground" or kind == "arena" and "arena"
        or facts.place == "dungeon" and "dungeon" or facts.place == "raid" and "raid"
        or facts.place == "other" and "activity"
        or facts.resting and "city" or facts.place == "none" and "world" or "unknown"
    return { environment = environment, combat = combat,
        activity = activity, instanceKind = kind, encounter = facts.encounter,
        presentation = facts.peril and "peril" or combat and "battle" or environment }
end

local function RecoverEncounter()
    local active = C_InstanceEncounter and C_InstanceEncounter.IsEncounterInProgress
    if not active then return end
    local ok, running = pcall(active)
    if not ok or Plain(running) ~= true then return end
    local adventure = R.Adventure
    local run = adventure and adventure.active and adventure.Runs and adventure.Runs.inside and adventure.Runs.Current()
    local encounter = run and run.encounter
    local name, at = encounter and Plain(encounter.name), encounter and Plain(encounter.at)
    return { name = type(name) == "string" and name ~= "" and name or nil,
        id = encounter and encounter.id, started = type(at) == "number" and GetTime() - math.max(0, time() - at) or nil }
end

local function Read(facts, combat)
    K.stats.reads = K.stats.reads + 1
    if combat ~= nil then facts.combat = combat else facts.combat = Plain(UnitAffectingCombat("player")) == true end
    if UnitIsDeadOrGhost then
        facts.life = Plain(UnitIsDeadOrGhost("player")) and (Plain(UnitIsGhost and UnitIsGhost("player")) and "ghost" or "dead") or "alive"
    end
    if IsMounted then facts.mounted = Plain(IsMounted()) == true end
    if IsResting then facts.resting = Plain(IsResting()) == true end
    if IsInInstance then
        local inside, kind = IsInInstance()
        inside, kind = Plain(inside), Plain(kind)
        local previous = facts.instanceKind
        facts.instanceKind = inside == true and type(kind) == "string" and kind or inside == false and "none" or nil
        facts.place = inside == false and "none" or inside == true
            and (kind == "party" and "dungeon" or kind == "raid" and "raid" or "other") or nil
        if previous and previous ~= facts.instanceKind then facts.encounter = nil end
    end
    if UnitExists then facts.target = Plain(UnitExists("target")) and true or false end
    if IsInGroup then facts.group = Plain(IsInGroup()) end
    -- the bar is showing a vehicle's or a fight's own actions: the same questions the paging asks
    facts.vehicle = (HasVehicleActionBar and Plain(HasVehicleActionBar()) == true)
        or (HasOverrideActionBar and Plain(HasOverrideActionBar()) == true) or false
    return facts
end

local facts, state = {}, nil
local listeners, listening = {}, false
local pending, leaving, recoverOnWorld = nil, 0, nil

local function Tell()
    for owner, fn in pairs(listeners) do
        local ok, err = pcall(fn, state, facts, owner)
        if not ok then R.Fault("context listener", err) end
    end
end

local function Apply(force)
    local next_ = K.Resolve(facts)
    if not force and state and next_.presentation == state.presentation and next_.environment == state.environment
        and next_.combat == state.combat and facts.target == state.target and facts.vehicle == state.vehicle
        and facts.group == state.group and facts.place == state.place and facts.mounted == state.mounted
        and facts.life == state.life and facts.resting == state.resting and next_.activity == state.activity
        and next_.instanceKind == state.instanceKind and next_.encounter == state.encounter then return end
    next_.target, next_.vehicle = facts.target, facts.vehicle
    next_.group, next_.place = facts.group, facts.place
    next_.mounted, next_.life, next_.resting = facts.mounted, facts.life, facts.resting
    state = next_
    K.stats.changes = K.stats.changes + 1
    X.Events.Emit("context.changed", { presentation = state.presentation, environment = state.environment, combat = state.combat })
    Tell()
end

-- One read after the events of a moment; a later change starts the wait again.
local function Later(seconds)
    local token = (pending or 0) + 1
    pending = token
    C_Timer.After(seconds, function()
        if pending ~= token or not listening then return end
        Read(facts, facts.combat)
        if recoverOnWorld then
            recoverOnWorld = nil
            facts.encounter = facts.encounter or RecoverEncounter()
        end
        Apply()
    end)
end

-- R:On passes a listener the event's arguments and not its name, and these two have none: one handler each.
local function OnCombatStart()
    leaving = leaving + 1
    pending = (pending or 0) + 1
    Read(facts, true)
    Apply()
end
local function OnCombatEnd()
    leaving = leaving + 1
    local token = leaving
    C_Timer.After(K.LEAVE_COMBAT, function()
        if leaving ~= token or not listening then return end
        Read(facts, false)
        Apply()
    end)
end
local function OnTarget()
    facts.target = Plain(UnitExists("target")) and true or false
    Apply()
end
local function OnPlace() Later(K.SETTLE) end
local function OnWorld()
    recoverOnWorld = true
    OnPlace()
end
local function OnEncounterStart(id, name)
    id, name = Plain(id), Plain(name)
    facts.encounter = { id = type(id) == "number" and id or nil,
        name = type(name) == "string" and name ~= "" and name:sub(1, 100) or nil, started = GetTime() }
    Apply()
end
local function OnEncounterEnd(id)
    id = Plain(id)
    if facts.encounter and (not id or not facts.encounter.id or id == facts.encounter.id) then
        facts.encounter = nil
        Apply()
    end
end
local function OnLeaving()
    pending = (pending or 0) + 1
    recoverOnWorld = nil
    facts.encounter, facts.instanceKind = nil, nil
end

local EVENTS = {
    PLAYER_REGEN_DISABLED = OnCombatStart, PLAYER_REGEN_ENABLED = OnCombatEnd, PLAYER_TARGET_CHANGED = OnTarget,
    PLAYER_UPDATE_RESTING = OnPlace, PLAYER_ENTERING_WORLD = OnWorld, ZONE_CHANGED_NEW_AREA = OnPlace,
    PLAYER_MOUNT_DISPLAY_CHANGED = OnPlace, GROUP_ROSTER_UPDATE = OnPlace, PLAYER_DEAD = OnPlace, PLAYER_ALIVE = OnPlace,
    PLAYER_UNGHOST = OnPlace, UPDATE_VEHICLE_ACTIONBAR = OnPlace, UPDATE_OVERRIDE_ACTIONBAR = OnPlace,
    ENCOUNTER_START = OnEncounterStart, ENCOUNTER_END = OnEncounterEnd, PLAYER_LEAVING_WORLD = OnLeaving,
}

local function Watch(on)
    if listening == on then return end
    listening = on
    -- (a client without one of these says so when it is asked for; the others are still heard)
    for event, fn in pairs(EVENTS) do pcall(on and R.On or R.Off, R, event, fn) end
    if not on then pending, state, recoverOnWorld = (pending or 0) + 1, nil, nil end
end

function K.State()
    if listening and state then return state end
    local current = Read({})
    current.encounter = RecoverEncounter()
    return K.Resolve(current)
end
function K.Facts()
    if listening then return facts end
    return Read({})
end
function K.Listen(owner, fn)
    listeners[owner] = fn
    if not listening then
        Watch(true)
        wipe(facts)
        Read(facts)
        facts.encounter = RecoverEncounter()
        state = nil
        Apply(true)
    else
        local ok, err = pcall(fn, state, facts, owner)
        if not ok then R.Fault("context listener", err) end
    end
end
function K.Forget(owner)
    listeners[owner] = nil
    if not next(listeners) then Watch(false) end
end
function K.Listening() return listening end
