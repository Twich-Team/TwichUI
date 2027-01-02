-- Personal Vitals on screen: the player's health and primary power in the Personal Vitals renderer, beside the game's
-- own frames. Off until the player turns it on (the "personalVitals" switch). It draws and nothing else: no mouse, no
-- secure frames, nothing of the game's or another addon's is hidden, moved or changed. It needs neither Settings nor
-- the Test Lab.
--
-- Events only mark what changed; one driver frame draws it once on the next frame and hides itself, so nothing runs
-- while nothing changes. A value event moves fills and words and never restyles. Readings are never stored (Unit.lua).
--
--   L.Refresh()     start or stop to match the switch
--   L.Hold(bool)    hidden for a review, without touching the switch; held in memory only
--   L.Stats()       counts of what happened this session: never a reading
--   L.Redraw(what)  draws at once, for the review's timings
local R = TwichUI
local V = R.PersonalVitals
local C, D, U = V.Config, V.Renderer, V.Unit
local Perf = R.Perf

local L = {}
R.PersonalVitalsLive = L
V.Live = L

local SWITCH, UNIT = "personalVitals", "player"
local ROLES = { MANA = "mana", RAGE = "rage", ENERGY = "energy" }

local UNIT_EVENTS = {
    UNIT_HEALTH = { "health" }, UNIT_MAXHEALTH = { "health" },
    UNIT_POWER_FREQUENT = { "power" }, UNIT_MAXPOWER = { "power" }, UNIT_DISPLAYPOWER = { "kind", "power" },
}
-- heard only while the design shows a pending heal or a shield
local PREDICTION_EVENTS = { "UNIT_HEAL_PREDICTION", "UNIT_ABSORB_AMOUNT_CHANGED", "UNIT_HEAL_ABSORB_AMOUNT_CHANGED" }
local GLOBAL_EVENTS = {
    PLAYER_ENTERING_WORLD = { "style" }, PLAYER_LEVEL_UP = { "health", "power" },
    PLAYER_DEAD = { "health", "power" }, PLAYER_ALIVE = { "health", "power" }, PLAYER_UNGHOST = { "health", "power" },
    PLAYER_REGEN_DISABLED = { "health", "power" }, PLAYER_REGEN_ENABLED = { "health", "power" },
    ADDON_RESTRICTION_STATE_CHANGED = { "health", "power" }, UPDATE_SHAPESHIFT_FORM = { "kind", "power" },
    UI_SCALE_CHANGED = { "style" }, DISPLAY_SIZE_CHANGED = { "style" },
}

local host, view, theme, listener, driver, style
local running, held = false, false
local dirty, health, power, prediction = {}, {}, {}, {}
local calculator, predicting, demo
-- What each fill last drew, so easing only runs between two readings of the same thing: never in from nothing, and
-- never from one kind of power to another. nil: the next reading is placed at once.
local drawnHealth, drawnPower = nil, nil
-- whether the echo may ease from where it stands; not after anything that moves the ground under it
local echoed = nil
local SNAP = { UNIT_MAXHEALTH = true, PLAYER_ENTERING_WORLD = true, PLAYER_LEVEL_UP = true, PLAYER_DEAD = true,
    PLAYER_ALIVE = true, PLAYER_UNGHOST = true, ADDON_RESTRICTION_STATE_CHANGED = true }
local stats = { starts = 0, stops = 0, events = 0, draws = 0, styles = 0, health = 0, power = 0, combatHealth = 0,
    combatPower = 0, restrictedHealth = 0, restrictedPower = 0, unavailableHealth = 0, unavailablePower = 0,
    refused = 0, faults = 0, tokens = {},
    prediction = 0, healEvents = 0, absorbEvents = 0, combatPrediction = 0, restrictedPrediction = 0,
    unavailablePrediction = 0, echoEased = 0, echoLate = 0, critical = 0, restrictedCritical = 0, unavailableCritical = 0 }

function L.Running() return running end
function L.Frames() return host, view end

function L.Stats()
    local out = { running = running, startedAtLogin = stats.startedAtLogin == true }
    for key, value in pairs(stats) do
        if key ~= "tokens" then out[key] = value end
    end
    out.tokens = {}
    for token, count in pairs(stats.tokens) do out.tokens[token] = count end
    return out
end

local function Mark(...)
    if not running then return end
    for i = 1, select("#", ...) do dirty[(select(i, ...))] = true end
    driver:Show()
end

-- The words and fills of one reading. count keys are the stats names.
local function Count(state, drawn, fought, restricted, unavailable)
    stats[drawn] = stats[drawn] + 1
    if InCombatLockdown and InCombatLockdown() then stats[fought] = stats[fought] + 1 end
    if state.restricted then stats[restricted] = stats[restricted] + 1 end
    if not state.ok then stats[unavailable] = stats[unavailable] + 1 end
end

-- TwichUI's shared "Reduce motion" holds the fills still whatever the design asks.
local function Still() return R.Experience ~= nil and R.Experience.Get("reducedMotion") == true end
local function Smooth(wanted) return wanted == true and not Still() end

-- A delayed second look, for the trail behind smooth health. One timer at most: asking again while it waits changes
-- nothing, so a run of hits cannot keep putting it off. fire takes no reading from before; it makes its own.
function L.NewTrail(fire)
    local trail, due = {}, nil
    local function Fire()
        -- a timer left over from before a Cancel is early or unwanted: the newer one is still coming
        if not due or GetTime() < due - .005 then return end
        due = nil
        fire()
    end
    function trail:Arm(seconds)
        if due then return end
        due = GetTime() + seconds
        C_Timer.After(seconds, Fire)
    end
    function trail:Cancel() due = nil end
    function trail:Waiting() return due ~= nil end
    return trail
end

local later = {}
local function Late()
    if not running or demo or not style or not style.showEcho or Still() then return end
    U.Health(UNIT, later)
    if later.ok then
        view:SetEcho(later.value, later.max, true)
        stats.echoEased = stats.echoEased + 1
        stats.echoLate = stats.echoLate + 1
    else
        view:SetEcho(nil)
        echoed = nil
    end
    later.value, later.max = nil, nil
end
local trail = L.NewTrail(function() local ok, err = pcall(Late); if not ok then stats.faults = stats.faults + 1; R.Fault("vitals.echo", err) end end)

-- The echo is a moving trail, so reduced motion takes it away; the low health warning holds still and stays.
-- With smooth health the two fills would ease together and hide the trail, so the echo reads again a moment later.
local function Effects()
    if health.ok and not Still() then
        if echoed and style.smoothHealth and style.showEcho then
            trail:Arm(V.Config.ECHO_SECONDS[style.echoDelay] or V.Config.ECHO_SECONDS.balanced)
        else
            trail:Cancel()
            view:SetEcho(health.value, health.max, echoed == true)
            if echoed and style.showEcho then stats.echoEased = stats.echoEased + 1 end
        end
        echoed = true
    else
        trail:Cancel()
        view:SetEcho(nil)
        echoed = nil
    end
    local alpha, restricted
    if style.showLastStand and health.ok and not (UnitIsDeadOrGhost and UnitIsDeadOrGhost(UNIT)) then
        alpha, restricted = U.Critical(UNIT)
        if alpha == nil then stats.unavailableCritical = stats.unavailableCritical + 1
        else
            stats.critical = stats.critical + 1
            if restricted then stats.restrictedCritical = stats.restrictedCritical + 1 end
        end
    end
    view:SetCritical(alpha)
end

local function Health()
    U.Health(UNIT, health)
    Count(health, "health", "combatHealth", "restrictedHealth", "unavailableHealth")
    view:SetHealth(health.value, health.max, drawnHealth == true and Smooth(style.smoothHealth))
    drawnHealth = health.ok or nil
    Effects()
    if not U.Write(view.healthText, health, style.healthText, style.text.health.abbreviate) then stats.refused = stats.refused + 1 end
end

local function Power()
    U.Power(UNIT, power)
    Count(power, "power", "combatPower", "restrictedPower", "unavailablePower")
    if power.token then stats.tokens[power.token] = (stats.tokens[power.token] or 0) + 1 end
    view:SetPower(power.value, power.max, drawnPower == power.powerType and Smooth(style.smoothPower))
    drawnPower = power.ok and power.powerType or nil
    if not U.Write(view.powerText, power, style.powerText, style.text.power.abbreviate) then stats.refused = stats.refused + 1 end
end

local function Prediction()
    U.Prediction(UNIT, calculator, prediction)
    Count(prediction, "prediction", "combatPrediction", "restrictedPrediction", "unavailablePrediction")
    view:SetPrediction(prediction.max, prediction.incoming, prediction.absorb, prediction.total)
    prediction.max, prediction.incoming, prediction.absorb, prediction.total = nil, nil, nil, nil
end

-- Hears the prediction events and asks the calculator only while the design shows something from them.
local function Listen(want)
    if want and calculator == nil then calculator = U.NewCalculator() or false end
    want = want and calculator and true or false
    if want == predicting then return end
    predicting = want
    for _, event in ipairs(PREDICTION_EVENTS) do
        if want then pcall(listener.RegisterUnitEvent, listener, event, UNIT)
        else listener:UnregisterEvent(event) end
    end
    if not want then view:SetPrediction(nil) end
end

-- The color of the power the client reports: the design's own for mana, rage and energy, the class resource color
-- for any other.
local function PowerRole()
    local _, token = U.PowerKind(UNIT)
    local role = token and ROLES[token]
    if role then return role end
    if token then
        local r, g, b = R.ClassBarResources.Color(token)
        style.colors.other = { r, g, b }
        return "other"
    end
    return "mana"
end

local function Kind()
    local role = PowerRole()
    if role ~= style.powerRole or role == "other" then
        style.powerRole = role
        view:SetPowerRole(role)
    end
end

local function Style()
    stats.styles = stats.styles + 1
    echoed = nil
    trail:Cancel()
    style = V.Style(theme)
    local _, class = UnitClass(UNIT)
    local known = false
    for _, token in ipairs(D.CLASSES) do known = known or token == class end
    style.class = known and class or "PRIEST"
    style.powerRole = PowerRole()
    view:SetStyle(style)
    local scale = style.scale / 100
    host:SetScale(scale)
    host:SetSize(style.width, D.geometry.vitals.height)
    host:ClearAllPoints()
    host:SetPoint("CENTER", UIParent, "CENTER", style.x / scale, style.y / scale)
    Listen(style.showIncoming or style.showWard)
end

local faulted = {}
local function Step(name, fn)
    local pt = Perf.on and Perf.Start(name)
    local ok, err = pcall(fn)
    if pt then Perf.Stop(pt) end
    if not ok then
        stats.faults = stats.faults + 1
        if not faulted[name] then faulted[name] = true; R.Fault(name, err) end
    end
end

-- Draws what is marked, once.
function L.Draw()
    driver:Hide()
    if not running then return end
    stats.draws = stats.draws + 1
    local restyle, kind, h, p, heal = dirty.style, dirty.kind, dirty.health, dirty.power, dirty.prediction
    dirty.style, dirty.kind, dirty.health, dirty.power, dirty.prediction = nil, nil, nil, nil, nil
    if restyle or not style then Step("vitals.style", Style); h, p = true, true
    elseif kind then Step("vitals.kind", Kind) end
    if not style then return end
    -- a demonstration stands until it is ended: no reading draws over it
    if demo then h, heal = nil, nil
    elseif h then heal = true end
    if h then Step("vitals.health", Health) end
    if heal and predicting then Step("vitals.prediction", Prediction) end
    if p then Step("vitals.power", Power) end
end

-- For a review: marks as an event would and draws at once. what: "health", "power", "burst" or "style".
function L.Redraw(what)
    if what == "burst" then Mark("kind", "health", "power") else Mark(what) end
    L.Draw()
end

local HEARD = { UNIT_HEAL_PREDICTION = "healEvents", UNIT_ABSORB_AMOUNT_CHANGED = "absorbEvents" }
local function OnEvent(_, event)
    stats.events = stats.events + 1
    if HEARD[event] then stats[HEARD[event]] = stats[HEARD[event]] + 1 end
    if event == "UNIT_HEAL_ABSORB_AMOUNT_CHANGED" or HEARD[event] then Mark("prediction") return end
    if SNAP[event] then echoed = nil; trail:Cancel() end
    local marks = UNIT_EVENTS[event] or GLOBAL_EVENTS[event]
    if marks then Mark(unpack(marks)) end
end

local function Create()
    if host then return end
    local before = D.created
    local t = Perf.on and Perf.Start("vitals.create")
    host = CreateFrame("Frame", nil, UIParent)
    host:SetFrameStrata("LOW")
    host:EnableMouse(false)
    host:SetSize(D.geometry.vitals.width, D.geometry.vitals.height)
    host:SetPoint("CENTER")
    host:Hide()
    theme = R.QuietForged.Context(host)
    view = D.Vitals(host, theme)
    view:SetPoint("TOPLEFT")
    listener = CreateFrame("Frame")
    driver = CreateFrame("Frame")
    driver:Hide()
    driver:SetScript("OnUpdate", L.Draw)
    -- a theme or font change repaints the words itself; bar colors from the theme palette need a restyle
    theme:Bind(host, function() Mark("style") end)
    if t then Perf.Stop(t) end
    stats.regions = D.created - before
end

local function Start()
    Create()
    running = true
    stats.starts = stats.starts + 1
    for event in pairs(UNIT_EVENTS) do pcall(listener.RegisterUnitEvent, listener, event, UNIT) end
    for event in pairs(GLOBAL_EVENTS) do pcall(listener.RegisterEvent, listener, event) end
    listener:SetScript("OnEvent", OnEvent)
    host:Show()
    Mark("style")
end

local function Stop()
    running = false
    drawnHealth, drawnPower, echoed = nil, nil, nil
    trail:Cancel()
    stats.stops = stats.stops + 1
    listener:UnregisterAllEvents()
    listener:SetScript("OnEvent", nil)
    driver:Hide()
    predicting, demo = nil, nil
    view:SetPrediction(nil)
    dirty.style, dirty.kind, dirty.health, dirty.power, dirty.prediction = nil, nil, nil, nil, nil
    host:Hide()
    -- nothing stale is left for the next start to flash
    view:SetHealth(nil, nil)
    view:SetPower(nil, nil)
    view:SetEcho(nil)
    view:SetCritical(nil)
    view.healthText:SetText("")
    view.powerText:SetText("")
    style = nil
end

-- For a review only: made-up health, heal and shield on the real frame, through the same calls the client's readings
-- take, with the amounts already clamped as the calculator would. echo is where the trail stands and critical lights
-- the warning. nil ends it and the readings draw again.
function L.Demo(sample)
    if not running then return false end
    if dirty.style then L.Draw() end
    demo, echoed = sample, nil
    trail:Cancel()
    if not sample then Mark("health", "prediction") return true end
    view:SetEcho(sample.echo or sample.health, sample.max)
    view:SetCritical(sample.critical and 1 or nil)
    view:SetHealth(sample.health, sample.max)
    view.healthText:SetText(V.Format(sample.health, sample.max, style.healthText, style.text.health.abbreviate))
    view:SetPrediction(sample.max, sample.incoming or 0, sample.absorb or 0, sample.total or sample.absorb or 0)
    return true
end

function L.Refresh()
    local want = not held and TwichUIDB ~= nil and R:Enabled(SWITCH)
    if want and not running then Start()
    elseif not want and running then Stop() end
end

function L.Hold(on)
    held = on == true
    L.Refresh()
end

C.Subscribe(function() Mark("style") end)
if R.Profiles and R.Profiles.OnApply then
    R.Profiles.OnApply("views", "personal-vitals-live", function() L.Refresh(); Mark("style") end)
end
R:OnInit(function()
    L.Refresh()
    stats.startedAtLogin = running
end)
