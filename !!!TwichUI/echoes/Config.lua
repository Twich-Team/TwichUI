-- TwichUI: Echoes of Faith, what is stored
-- Echoes of Faith follows the Priest's own Prayer of Mending. This file holds the saved settings and how each one is read;
-- it touches no frame, event or unit. Model.lua decides (pure), Tracker.lua reads the game, Simulate.lua feeds the model
-- made-up events, Native.lua, Slots.lua and Dawnweaver.lua draw it by the portrait. docs/echoes-of-faith.md has the whole design.
--
-- Stored: TwichUIDB.ui.echoes (the settings in DEFAULTS, each checked on the way in and out; a bad stored value reads
-- as its default and is left as it is) and the switch TwichUIDB.modules.echoesOfFaith (off by default).
-- Never stored: any reading of an aura, cooldown or unit, any tracking state, any preview.

local R = TwichUI
local C = {}
R.EchoesConfig = C

-- TEMPORARY (Dec 25): the party sprite is switched off for everyone while a battleground error is tracked down
-- (docs/echoes-divine-messenger.md). Nothing of it starts, whatever the saved setting says; the settings are kept.
-- To bring it back, set this to false.
C.SPRITE_PAUSED = true

C.DEFAULTS = {
    scale = 100, opacity = 100,
    vfx = true, vfxIntensity = 65,                    -- Holy Light effects on the Dawnweaver art: master switch and strength
    vfxAmbient = true, vfxDust = true, vfxCast = true, vfxBurst = true, vfxFinal = true, vfxReady = true,
    reducedMotion = false,                            -- no looping or travelling motion: soft static glow and fades only
    theme = "plain",           -- art for the native slots: plain pips or the Dawnweaver ornament around the portrait
    slotDisplay = false,        -- the game's native aura slots instead (echoes/Slots.lua); experimental, opt-in
    nativeDisplay = true,       -- the plain combat-safe display by the player portrait (echoes/Native.lua)
    soundJump = "none", soundLast = "none", soundExpired = "none", soundLost = "none",   -- a sound per moment, off by default
    -- Divine Messenger is a separate recipient display. These choices never replace the portrait theme.
    messengerEnabled = false, messengerSize = 28, messengerX = 0, messengerY = 0, messengerSide = "LEFT",
    messengerPlacement = "outside", messengerPoint = "CENTER",
    messengerIntensity = 65, messengerAmbient = true, messengerArrival = true, messengerCount = false,
    messengerParty = true, messengerRaid = false, messengerPets = false, messengerReducedMotion = false,
}
C.LIMITS = {
    vfxIntensity = { 0, 100 }, scale = { 50, 200 }, opacity = { 20, 100 },
    messengerSize = { 16, 64 }, messengerX = { -128, 128 }, messengerY = { -128, 128 }, messengerIntensity = { 0, 100 },
}
C.CHOICES = {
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
    messengerPlacement = {
        { "outside", "Beside frame", "Floats outside one edge of the recipient's frame." },
        { "overlay", "On frame", "Places the messenger within the recipient's frame." },
    },
    messengerPoint = {
        { "CENTER", "Center" }, { "LEFT", "Left edge" }, { "RIGHT", "Right edge" },
        { "TOP", "Top edge" }, { "BOTTOM", "Bottom edge" },
        { "TOPLEFT", "Top left corner" }, { "TOPRIGHT", "Top right corner" },
        { "BOTTOMLEFT", "Bottom left corner" }, { "BOTTOMRIGHT", "Bottom right corner" },
    },
}
C.ENUM = {}
-- the moment -> its setting (Model.lua's Cue names the moment; Sound.lua plays it)
C.CUES = { jump = "soundJump", last = "soundLast", expired = "soundExpired", lost = "soundLost" }
C.NO_SOUND = "none"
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
        return Finite(value) and (not lim or (value >= lim[1] and value <= lim[2])) and value % 1 == 0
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
        C.Notify(key)
    end
    return true
end

-- The settings as one table (a copy, made again after every change).
function C.Snapshot()
    local t = {}
    for key in pairs(C.DEFAULTS) do t[key] = C.Get(key) end
    return t
end

-- Recipient-frame placement only: no frame, unit or UI-scale reads. An explicit snapshot is self-contained and never
-- falls through to a different profile. Old settings without a placement choice retain their exact outside geometry.
function C.MessengerAnchor(snapshot)
    local function Value(key)
        if snapshot == nil then return C.Get(key) end
        local value = type(snapshot) == "table" and snapshot[key] or nil
        if C.Valid(key, value) then return value end
        return C.DEFAULTS[key]
    end
    local x, y = Value("messengerX"), Value("messengerY")
    if Value("messengerPlacement") == "overlay" then
        local point = Value("messengerPoint")
        return point, point, x, y
    end
    local side = Value("messengerSide")
    if side == "RIGHT" then return "LEFT", "RIGHT", x + 3, y end
    if side == "TOP" then return "BOTTOM", "TOP", x, y + 3 end
    if side == "BOTTOM" then return "TOP", "BOTTOM", x, y - 3 end
    return "RIGHT", "LEFT", x - 3, y
end

-- Every setting goes back to its default; the switch stays.
function C.ResetSettings()
    local saved = Saved(false)
    if saved then
        for key in pairs(C.DEFAULTS) do
            saved[key] = nil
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

-- Only Divine Messenger preferences; the portrait display's are kept.
function C.ResetMessenger()
    local saved = Saved(false)
    if saved then
        for key in pairs(C.DEFAULTS) do
            if key:find("^messenger") then saved[key] = nil end
        end
    end
    C.Notify("messengerReset")
end

-- Placement only: preserve the messenger's enable, size and effects choices and all existing portrait preferences.
function C.ResetMessengerPlacement()
    local saved = Saved(false)
    if saved then
        saved.messengerPlacement, saved.messengerPoint, saved.messengerSide = nil, nil, nil
        saved.messengerX, saved.messengerY = nil, nil
    end
    C.Notify("messengerPlacementReset")
end
