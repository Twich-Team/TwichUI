-- TwichUI: Echoes of Faith, what is stored
-- Echoes of Faith follows the Priest's own Prayer of Mending. This file holds the saved settings and how each one is read;
-- it touches no frame, event or unit. Model.lua decides (pure), Tracker.lua reads the game, Simulate.lua feeds the model
-- made-up events, Display.lua draws the temporary debug tracker. docs/echoes-of-faith.md has the whole design.
--
-- Stored: TwichUIDB.ui.echoes (the settings in DEFAULTS, each checked on the way in and out; a bad stored value reads
-- as its default and is left as it is) and the switch TwichUIDB.modules.echoesOfFaith (off by default).
-- Never stored: any reading of an aura, cooldown or unit, any tracking state, any preview.

local R = TwichUI
local C = {}
R.EchoesConfig = C

C.POSITION_LIMIT = 4096
C.DEFAULTS = {
    scale = 100, opacity = 100,
    visibility = "always",      -- when the tracker shows: always, only in combat, or only out of combat
    hideIdle = false,           -- hide it while no Prayer of Mending is active (it stays up for the preview)
    debug = false,              -- extra lines: where each reading came from
    vfx = true, vfxIntensity = 65,                    -- Holy Light effects on the Dawnweaver art: master switch and strength
    vfxAmbient = true, vfxDust = true, vfxCast = true, vfxBurst = true, vfxFinal = true, vfxReady = true,
    reducedMotion = false,                            -- no looping or travelling motion: soft static glow and fades only
    theme = "plain",           -- art for the native slots: plain pips or the Dawnweaver ornament around the portrait
    slotDisplay = false,        -- the game's native aura slots instead (echoes/Slots.lua); experimental, opt-in
    nativeDisplay = false,      -- the plain combat-safe display by the player portrait (echoes/Native.lua); opt-in
    -- Divine Messenger is a separate recipient display. These choices never replace the portrait theme.
    messengerEnabled = false, messengerSize = 28, messengerX = 0, messengerY = 0, messengerSide = "LEFT",
    messengerIntensity = 65, messengerAmbient = true, messengerArrival = true, messengerCount = false,
    messengerParty = true, messengerRaid = false, messengerPets = false, messengerReducedMotion = false,
    unlocked = false,           -- drag the tracker to move it
    point = "CENTER", x = 0, y = -140,
}
C.LIMITS = {
    vfxIntensity = { 0, 100 }, scale = { 50, 200 }, opacity = { 20, 100 },
    x = { -C.POSITION_LIMIT, C.POSITION_LIMIT }, y = { -C.POSITION_LIMIT, C.POSITION_LIMIT },
    messengerSize = { 16, 64 }, messengerX = { -128, 128 }, messengerY = { -128, 128 }, messengerIntensity = { 0, 100 },
}
C.CHOICES = {
    visibility = {
        { "always", "Always", "Shown whenever the feature is on." },
        { "combat", "Only in combat", "Hidden while you are out of combat." },
        { "outOfCombat", "Only out of combat", "Hidden while you are in combat." },
    },
    theme = {
        { "plain", "Plain", "Plain boxes beside the portrait." },
        { "dawnweaver", "Dawnweaver", "Ornamental border and lit crystals around a Priest's portrait. Replaces the Class Portrait Priest art while on." },
    },
    messengerSide = {
        { "LEFT", "Left", "Floats beside the frame's left edge." },
        { "RIGHT", "Right", "Floats beside the frame's right edge." },
        { "TOP", "Above", "Floats above the frame." },
        { "BOTTOM", "Below", "Floats below the frame." },
    },
    point = {
        { "CENTER", "Centre" }, { "TOP", "Top" }, { "BOTTOM", "Bottom" }, { "LEFT", "Left" }, { "RIGHT", "Right" },
        { "TOPLEFT", "Top left" }, { "TOPRIGHT", "Top right" }, { "BOTTOMLEFT", "Bottom left" }, { "BOTTOMRIGHT", "Bottom right" },
    },
}
C.ENUM = {}
for key, list in pairs(C.CHOICES) do
    local set = {}
    for _, c in ipairs(list) do set[c[1]] = true end
    C.ENUM[key] = set
end

local listeners = {}
function C.Subscribe(fn) listeners[#listeners + 1] = fn end
function C.Notify(what)
    for _, fn in ipairs(listeners) do
        local ok, err = pcall(fn, what)
        if not ok then R.Fault("echoes of faith", err) end
    end
end

local function Saved(create)
    if type(TwichUIDB) ~= "table" then return end
    if type(TwichUIDB.ui) ~= "table" then
        if not create then return end
        TwichUIDB.ui = {}
    end
    if type(TwichUIDB.ui.echoes) ~= "table" then
        if not create then return end
        TwichUIDB.ui.echoes = {}
    end
    return TwichUIDB.ui.echoes
end

local function Finite(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end

function C.Valid(key, value)
    if issecretvalue and issecretvalue(value) then return false end
    local default = C.DEFAULTS[key]
    if default == nil then return false end
    if type(default) == "boolean" then return type(value) == "boolean" end
    if type(default) == "number" then
        local lim = C.LIMITS[key]
        return Finite(value) and (not lim or (value >= lim[1] and value <= lim[2])) and (key == "x" or key == "y" or value % 1 == 0)
    end
    local set = C.ENUM[key]
    return type(value) == "string" and (not set or set[value] == true)
end

function C.Get(key)
    local saved = Saved(false)
    if saved and C.Valid(key, saved[key]) then return saved[key] end
    return C.DEFAULTS[key]
end

function C.Set(key, value)
    if not C.Valid(key, value) then return false end
    local saved = Saved(true)
    if not saved then return false end
    if saved[key] ~= value then
        saved[key] = value
        C.Notify((key == "point" or key == "x" or key == "y") and "place" or key)
    end
    return true
end

function C.SetPlace(point, x, y)
    if not (C.Valid("point", point) and C.Valid("x", x) and C.Valid("y", y)) then return false end
    local saved = Saved(true)
    if not saved then return false end
    saved.point, saved.x, saved.y = point, x, y
    C.Notify("place")
    return true
end

-- The settings as one table (a copy, made again after every change).
function C.Snapshot()
    local t = {}
    for key in pairs(C.DEFAULTS) do t[key] = C.Get(key) end
    return t
end

-- Everything but the place goes back to its default; the switch stays.
function C.ResetSettings()
    local saved = Saved(false)
    if saved then
        for key in pairs(C.DEFAULTS) do
            if key ~= "point" and key ~= "x" and key ~= "y" then saved[key] = nil end
        end
    end
    C.Notify("reset")
end

-- Holy Light effect settings only (the settings page's "Restore defaults" for effects).
function C.ResetVfx()
    local saved = Saved(false)
    if saved then
        for key in pairs(C.DEFAULTS) do
            if key:find("^vfx") or key == "reducedMotion" then saved[key] = nil end
        end
    end
    C.Notify("reset")
end

-- Only Divine Messenger preferences; Dawnweaver, the tracker and their placement are kept.
function C.ResetMessenger()
    local saved = Saved(false)
    if saved then
        for key in pairs(C.DEFAULTS) do
            if key:find("^messenger") then saved[key] = nil end
        end
    end
    C.Notify("messengerReset")
end

function C.ResetPlace()
    local saved = Saved(false)
    if saved then saved.point, saved.x, saved.y = nil, nil, nil end
    C.Notify("place")
end
