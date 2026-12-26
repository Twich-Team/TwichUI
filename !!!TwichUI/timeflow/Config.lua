-- Timeflow owns configuration only (db.ui.timeflow). No cooldown, timing or preview data is ever saved.
-- docs/timeflow.md
local R = TwichUI
local C = { VERSION = 1 }
R.TimeflowConfig = C

C.DEFAULTS = {
    presentation = "living", ambientMotion = true, wakeIntensity = 100,
    preset = "precision", theme = "painted", classArt = true, particles = true, flashes = true, sounds = true,
    reducedMotion = false, intensity = 70, currentSpeed = 100, currentSpread = 18,
    convergenceSize = 100, convergenceIntensity = 100, orbitalMotion = 100,
    convergenceParticles = 3, convergenceRelease = 100,
    width = 440, iconSize = 28, laneHeight = 40, iconGap = 2, direction = "left", nowPosition = 16,
    horizon = "120", scale = "adaptive", history = 56, layering = "stagger", visibility = "always",
    countdown = true, ticks = true, nowLabel = false, nowText = "NOW", nowSize = 12,
    textOutline = "outline", textShadow = true, textShadowColor = "FF000000",
    nowOutline = "outline", nowShadow = true, tickOutline = "outline", tickShadow = true,
    dockOutline = "outline", dockShadow = true, laneOutline = "outline", laneShadow = true,
    tickFont = "same", tickSize = 9, tickColor = "FFF2E6C8", tickOpacity = 80, tickLength = 6, tickPosition = "below",
    tickText = true, tick5 = true, tick10 = true, tick15 = true, tick30 = true, tick60 = true, tick120 = true,
    tick180 = true, tickEnd = true, iconOpacity = 100, dockLabel = true, font = "Friz Quadrata TT", fontSize = 11, textColor = "FFF2E6C8",
    nowColor = "theme", iconBorder = "antique", background = 0, railOpacity = 90,
    dock = true, dockSide = "before", laneCore = true, laneDefensive = true, laneUtility = true,
    lingerDuration = 2, calmEnergy = true,
    hideMounted = false, hideDead = false, instanceOnly = false, groupOnly = false, idleOpacity = 100,
    laneCoreName = "Core", laneDefensiveName = "Defensive", laneUtilityName = "Utility",
    autoTrack = true, minCooldown = 3, items = false, readySound = "timeflow.convergence.b02",
    importantSound = "timeflow.ascendant.04", multipleSound = "timeflow.alignment.02",
    warningSound = "timeflow.approaching_now.04", ambientSound = "timeflow.conduit.01",
    soundLevel = "normal", advanceWarning = false, warningLead = 3,
    rippleIntensity = 85, idleIntensity = 100, timerGap = 2,
    x = 0, y = -190, frameScale = 100, unlockMode = false,
}
C.LIMITS = {
    lingerDuration = { 0, 10 },
    wakeIntensity = { 0, 100 },
    rippleIntensity = { 0, 140 }, idleIntensity = { 10, 100 }, timerGap = { 0, 6 }, warningLead = { 2, 8 },
    convergenceSize = { 50, 160 }, convergenceIntensity = { 0, 140 }, orbitalMotion = { 0, 200 },
    convergenceParticles = { 0, 5 }, convergenceRelease = { 0, 140 },
    intensity = { 0, 100 }, currentSpeed = { 25, 200 }, currentSpread = { 6, 32 }, width = { 220, 800 }, iconSize = { 16, 48 }, laneHeight = { 28, 72 }, iconGap = { 0, 16 },
    nowPosition = { 8, 35 }, history = { 0, 120 }, fontSize = { 8, 18 }, background = { 0, 100 },
    railOpacity = { 10, 100 }, iconOpacity = { 10, 100 }, nowSize = { 8, 24 }, idleOpacity = { 10, 100 }, tickSize = { 6, 18 }, tickOpacity = { 10, 100 }, tickLength = { 0, 20 }, minCooldown = { 2, 120 }, x = { -3000, 3000 }, y = { -2000, 2000 }, frameScale = { 50, 200 },
}
C.CHOICES = {
    presentation = { { "restrained", "Restrained" }, { "living", "Living" }, { "ascendant", "Ascendant" } },
    soundLevel = { { "normal", "Normal" }, { "quiet", "Quiet (−6 dB)" }, { "subtle", "Subtle (−12 dB)" }, { "off", "Off" } },
    preset = { { "minimal", "Minimal" }, { "precision", "Precision (recommended)" }, { "command", "Command" } },
    theme = { { "auto", "Match my class" }, { "neutral", "Quiet Forged" }, { "chronomancy", "Chronomancy (pilot)" },
        { "painted", "Painted Chronomancy" }, { "priest", "Priest" }, { "druid", "Druid" },
        { "mage", "Mage" }, { "warrior", "Warrior" }, { "rogue", "Rogue" }, { "warlock", "Warlock" },
        { "paladin", "Paladin" }, { "hunter", "Hunter" }, { "shaman", "Shaman" } },
    direction = { { "left", "Right to left" }, { "right", "Left to right" } },
    horizon = { { "30", "30 seconds" }, { "60", "1 minute" }, { "120", "2 minutes" }, { "300", "5 minutes" } },
    scale = { { "adaptive", "Adaptive (more room for soon)" }, { "linear", "Linear (even time)" } },
    layering = { { "flat", "One line" }, { "stagger", "Two rows" }, { "triple", "Three rows" } },
    visibility = { { "always", "Always" }, { "busy", "When cooling down or in combat" }, { "combat", "Only in combat" },
        { "linger", "Cooldowns + Temporal Linger" } },
    iconBorder = { { "antique", "Antique brass socket" }, { "iron", "Dark iron socket" },
        { "charcoal", "Minimal charcoal socket" }, { "none", "None" } },
    textOutline = { { "none", "None" }, { "outline", "Outline" }, { "thick", "Thick outline" } },
    tickPosition = { { "below", "Under the rail" }, { "on", "Across the rail" } },
    nowText = { { "NOW", "NOW" }, { "Now", "Now" }, { "READY", "READY" }, { "GO", "GO" }, { "0s", "0s" } },
    dockSide = { { "before", "Beside NOW" }, { "above", "Above" }, { "below", "Below" } },
    nowColor = { { "theme", "Theme color" }, { "FFFFF4D6", "Ivory" }, { "FFE9B856", "Gold" }, { "FF8FD3FF", "Frost" },
        { "FF9BE27A", "Verdant" }, { "FFC39BFF", "Violet" } },
}
C.STRINGS = { laneCoreName = true, laneDefensiveName = true, laneUtilityName = true, tickFont = true, font = true, readySound = true,
    importantSound = true, multipleSound = true, warningSound = true, ambientSound = true }
for _, part in ipairs({ "now", "tick", "dock", "lane" }) do C.CHOICES[part .. "Outline"] = C.CHOICES.textOutline end
C.LANES = { { "core", "Core" }, { "defensive", "Defensive" }, { "utility", "Utility" } }
C.BEHAVIORS = { { "fade", "Fade" }, { "pulse", "Pulse & fade" }, { "important", "Important" }, { "sound", "Sound & fade" }, { "dock", "Ready dock" } }

-- Display layouts own dimensions and detail. The motion presentation owns particles and intensity.
C.PRESETS = {
    minimal = { width = 360, iconSize = 22, laneHeight = 32, countdown = false, ticks = false, nowLabel = false,
        background = 0, iconBorder = "charcoal", history = 32, layering = "flat", dock = false },
    precision = { width = 440, iconSize = 28, laneHeight = 40, countdown = true, ticks = true, nowLabel = false,
        background = 0, iconBorder = "antique", history = 56, layering = "stagger", dock = true },
    command = { width = 520, iconSize = 26, laneHeight = 34, countdown = true, ticks = true, nowLabel = false,
        background = 30, iconBorder = "antique", history = 56, layering = "flat", dock = true },
}

C.PRESENTATIONS = {
    restrained = { theme="painted", ambientMotion=false, particles=false, convergenceParticles=0,
        wakeIntensity=32, convergenceRelease=56, rippleIntensity=48, idleIntensity=64 },
    living = { theme="painted", ambientMotion=true, particles=true, convergenceParticles=3,
        wakeIntensity=100, convergenceRelease=100, rippleIntensity=85, idleIntensity=100 },
    ascendant = { theme="painted", ambientMotion=true, particles=true, convergenceParticles=5,
        currentSpread=21, orbitalMotion=110, wakeIntensity=100, convergenceRelease=116, rippleIntensity=95 },
}

local listeners = {}
local function Store(create)
    local db = TwichUIDB
    if type(db) ~= "table" then return nil end
    if type(db.ui) ~= "table" then if not create then return nil end; db.ui = {} end
    local saved = db.ui.timeflow
    if type(saved) ~= "table" then
        if not create then return nil end
        saved = { version = C.VERSION, presentation = C.DEFAULTS.presentation }; db.ui.timeflow = saved
    end
    return saved
end
function C.CanEdit()
    local saved = Store(false)
    if saved and saved.version ~= nil and saved.version ~= C.VERSION then return false end
    return not (R.Persist and R.Persist.IsHeld and R.Persist.IsHeld("TwichUIDB"))
end
local function Readable()
    local saved = Store(false)
    if saved and (saved.version == nil or saved.version == C.VERSION) then return saved end
end

function C.Valid(key, value)
    local default = C.DEFAULTS[key]
    if default == nil or type(value) ~= type(default) then return false end
    if type(default) == "number" then
        local limit = C.LIMITS[key]
        return value % 1 == 0 and value >= limit[1] and value <= limit[2]
    end
    if type(default) == "boolean" then return true end
    if key == "ambientSound" then
        local cue = R.MediaTimeflowSounds and R.MediaTimeflowSounds[value]
        return cue and cue.ambient == true or false
    end
    if C.STRINGS[key] then return #value > 0 and #value <= 80 and not value:find("[%c|]") end
    if key == "textColor" or key == "tickColor" or key == "textShadowColor" then return #value == 8 and value:match("^%x+$") ~= nil end
    for _, choice in ipairs(C.CHOICES[key] or {}) do if choice[1] == value then return true end end
    return false
end
function C.Get(key)
    local saved = Readable()
    local value = saved and saved[key]
    if value ~= nil and C.Valid(key, value) then return value end
    local presentation = saved and C.PRESENTATIONS[saved.presentation]
    if presentation and presentation[key] ~= nil then return presentation[key] end
    if saved and not presentation and key=="theme" then return "auto" end
    return C.DEFAULTS[key]
end

-- a lane as the player calls it
function C.LaneKey(id) return "lane" .. id:sub(1, 1):upper() .. id:sub(2) .. "Name" end
function C.LaneName(id) return C.Get(C.LaneKey(id)) end

function C.Subscribe(fn) listeners[#listeners + 1] = fn end
function C.Notify(key)
    for _, fn in ipairs(listeners) do
        local ok, err = pcall(fn, key)
        if not ok then R.Fault("Timeflow configuration", err) end
    end
end
function C.Set(key, value)
    if not C.CanEdit() or not C.Valid(key, value) then return false end
    if key ~= "presentation" and C.Get(key) == value then return true end
    local saved = Store(true)
    if not saved then return false end
    if saved[key] == value then return true end
    saved[key] = value
    C.Notify(key)
    return true
end
function C.ApplyPreset(id)
    local preset = C.PRESETS[id]
    if not preset or not C.CanEdit() then return false end
    local saved = Store(true)
    if not saved then return false end
    saved.preset = id
    for key, value in pairs(preset) do saved[key] = value end
    C.Notify(nil)
    return true
end

function C.InheritPresentation()
    if not C.CanEdit() then return false end
    local saved=Store(false)
    if not saved then return true end
    for _,preset in pairs(C.PRESENTATIONS) do
        for key in pairs(preset) do saved[key]=nil end
    end
    saved.presentation=saved.presentation or C.DEFAULTS.presentation
    C.Notify("presentation")
    return true
end

---------------------------------------------------------------------------
-- Per-ability rules, keyed by spell name so a new rank keeps its settings
---------------------------------------------------------------------------
local RULE = {
    track = "boolean", countdown = "boolean", sound = "boolean", removed = "boolean", item = "number", shadow = "boolean", outline = { none = true, outline = true, thick = true }, id = "number", -- id: a spell the player added by hand
    lane = { core = true, defensive = true, utility = true },
    ready = { fade = true, pulse = true, important = true, sound = true, dock = true },
}
function C.SoundRule(value)
    local cue = R.MediaTimeflowSounds and R.MediaTimeflowSounds[value]
    return type(value) == "boolean" or (cue ~= nil and not cue.ambient)
end
local function ValidRule(field, value)
    if field == "sound" then return C.SoundRule(value) end
    local kind = RULE[field]
    if type(kind) == "table" then return kind[value] == true end
    return kind ~= nil and type(value) == kind
end
function C.Rules()
    local saved, out = Readable(), {}
    local spells = saved and saved.spells
    if type(spells) ~= "table" then return out end
    for name, rule in pairs(spells) do
        if type(name) == "string" and type(rule) == "table" then out[name] = rule end
    end
    return out
end
function C.Rule(name, field)
    local saved = Readable()
    local rule = saved and type(saved.spells) == "table" and saved.spells[name]
    if type(rule) ~= "table" then return nil end
    local value = rule[field]
    if value ~= nil and ValidRule(field, value) then return value end
end
function C.SetRule(name, field, value)
    if type(name) ~= "string" or name == "" or #name > 80 or not C.CanEdit() then return false end
    if value ~= nil and not ValidRule(field, value) then return false end
    if RULE[field] == nil then return false end
    local saved = Store(true)
    if not saved then return false end
    if type(saved.spells) ~= "table" then saved.spells = {} end
    local rule = type(saved.spells[name]) == "table" and saved.spells[name] or {}
    rule[field] = value
    saved.spells[name] = next(rule) and rule or nil
    C.Notify("spells")
    return true
end
-- Keep identity, tracking and removal independent of how one entry looks
-- or announces readiness. Notify the provider once for the whole change.
function C.ResetAbility(name)
    if not C.CanEdit() then return false end
    local saved = Readable()
    local spells = saved and saved.spells
    local rule = type(spells) == "table" and spells[name]
    if type(rule) ~= "table" then return true end
    for _, field in ipairs({ "lane", "ready", "countdown", "outline", "shadow", "sound" }) do rule[field] = nil end
    if not next(rule) then spells[name] = nil end
    C.Notify("spells")
    return true
end

function C.ResetPlacement()
    if not C.CanEdit() then return false end
    local saved = Readable()
    if saved then
        saved.x, saved.y, saved.width, saved.frameScale = nil, nil, nil, nil
        C.Notify(nil)
    end
    return true
end

function C.Reset()
    if not C.CanEdit() then return false end
    local saved = Store(false)
    if not saved then return true end
    local spells, x, y = saved.spells, saved.x, saved.y
    for key in pairs(saved) do saved[key] = nil end
    saved.version, saved.spells, saved.x, saved.y = C.VERSION, spells, x, y
    saved.presentation = C.DEFAULTS.presentation
    C.Notify(nil)
    return true
end

if R.Profiles and R.Profiles.OnApply then
    R.Profiles.OnApply("look", "timeflow", function() C.Notify(nil) end)
end
