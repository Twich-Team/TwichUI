-- The Living Forge: what the player chose about motion, light, particles and sound (docs/living-forge.md).
-- Saved in the profile as TwichUIDB.ui.experience, only what the player changed.
--
--   X.Get(key) / X.Set(key, value)     the player's own choice (or its default)
--   X.Resolve(module)                  what a module should actually do; a fresh view is made only after a change
--   X.OnChange(fn)
--
-- Precedence, weakest first: the preset, the player's global choices, a module's switches, the context (Presence and
-- materials multiply what is left), then accessibility. Reduced motion and "no decorative effects" always win.

local R = TwichUI
local X = {}
R.Experience = X

-- budget: the most that may run at once. sounds: "essential" keeps only what tells the player something.
X.PRESETS = {
    competitive = { name = "Competitive", time = 0.6, decorative = false, illumination = 0.75, flash = 0.6,
        effects = 8, particles = 0, travel = 0, loops = 1, sounds = "essential" },
    refined = { name = "Refined", time = 1, decorative = true, illumination = 1, flash = 1,
        effects = 24, particles = 24, travel = 4, loops = 6, sounds = "standard" },
    cinematic = { name = "Cinematic", time = 1.25, decorative = true, illumination = 1.2, flash = 1,
        effects = 48, particles = 64, travel = 8, loops = 12, sounds = "rich" },
}
X.PRESET_ORDER = { "competitive", "refined", "cinematic" }
X.HARD_LIMIT = 96   -- pooled textures, whatever the preset

local DEFAULTS = {
    preset = "refined",
    reducedMotion = false,
    decorative = true,
    illumination = 100,   -- percent of the preset's
    flash = 100,
    particles = 100,
    sounds = true,
    context = true,       -- materials follow where you are and whether you fight
}
local LIMITS = { illumination = { 0, 150 }, flash = { 0, 100 }, particles = { 0, 150 } }
X.DEFAULTS = DEFAULTS
local MODULE_KEYS = { illumination = true, sounds = true }

local function Saved(create)
    local db = TwichUIDB
    if type(db) ~= "table" then return nil end
    if type(db.ui) ~= "table" then if not create then return nil end db.ui = {} end
    if type(db.ui.experience) ~= "table" then if not create then return nil end db.ui.experience = {} end
    return db.ui.experience
end

local function Valid(key, value)
    local default = DEFAULTS[key]
    if default == nil or type(value) ~= type(default) then return false end
    if key == "preset" then return X.PRESETS[value] ~= nil end
    local limit = LIMITS[key]
    if limit then return value >= limit[1] and value <= limit[2] end
    return true
end

-- A light color of the design tokens ("champagne", "forged" ...), as three numbers.
local lights = {}
function X.Light(role)
    local c = lights[role]
    if not c then
        local hex = R.DesignTheme.Tokens.light[role] or R.DesignTheme.Tokens.light.neutral
        c = { tonumber(hex:sub(2, 3), 16) / 255, tonumber(hex:sub(4, 5), 16) / 255, tonumber(hex:sub(6, 7), 16) / 255 }
        lights[role] = c
    end
    return c[1], c[2], c[3]
end

function X.Get(key)
    local saved = Saved()
    local value = saved and saved[key]
    if value ~= nil and Valid(key, value) then return value end
    return DEFAULTS[key]
end

local listeners, views = {}, {}
function X.OnChange(fn) listeners[#listeners + 1] = fn end
function X.Changed(key)
    wipe(views)
    for _, fn in ipairs(listeners) do
        local ok, err = pcall(fn, key)
        if not ok then R.Fault("experience settings", err) end
    end
end

function X.Set(key, value)
    if not Valid(key, value) or X.Get(key) == value then return false end
    local saved = Saved(true)
    if not saved then return false end
    if value == DEFAULTS[key] then saved[key] = nil else saved[key] = value end
    X.Changed(key)
    return true
end

-- A module's own switch: false turns that part off for it; nil and true follow the global choice.
function X.ModuleGet(module, key)
    local saved = Saved()
    local one = saved and type(saved.modules) == "table" and saved.modules[module]
    return not (type(one) == "table" and one[key] == false)
end
function X.ModuleSet(module, key, on)
    if not MODULE_KEYS[key] or type(module) ~= "string" or X.ModuleGet(module, key) == (on and true or false) then return false end
    local saved = Saved(true)
    if not saved then return false end
    if type(saved.modules) ~= "table" then saved.modules = {} end
    local one = type(saved.modules[module]) == "table" and saved.modules[module] or {}
    if on then one[key] = nil else one[key] = false end
    saved.modules[module] = next(one) and one or nil
    if not next(saved.modules) then saved.modules = nil end
    X.Changed(key)
    return true
end

-- A gallery tries a preset or reduced motion without saving either; X.Preview() puts the player's own back.
function X.Preview(preset, reduced)
    preset = X.PRESETS[preset] and preset or nil
    reduced = reduced and true or nil
    if X.previewing == preset and X.previewReduced == reduced then return end
    X.previewing, X.previewReduced = preset, reduced
    X.Changed("preview")
end

-- Motion the player turned off anywhere in TwichUI counts here too.
function X.Reduced()
    return X.previewReduced or X.Get("reducedMotion") or not R.Look.Motion.Enabled()
end

-- What applies to `module` now. override (a preset id) lets a preview compare presets without saving anything.
function X.Compose(module, override, reduced)
    override = override or X.previewing
    local preset = X.PRESETS[override or X.Get("preset")]
    local v = {}
    v.preset = override or X.Get("preset")
    v.reduced = reduced
    if v.reduced == nil then v.reduced = X.Reduced() end
    v.decorative = preset.decorative and X.Get("decorative")
    local light = not module or X.ModuleGet(module, "illumination")
    v.illumination = light and preset.illumination * X.Get("illumination") / 100 or 0
    v.flash = preset.flash * X.Get("flash") / 100
    v.time = preset.time
    v.effects, v.loops = preset.effects, v.reduced and 0 or preset.loops
    v.particles = (v.decorative and not v.reduced) and math.min(X.HARD_LIMIT, math.floor(preset.particles * X.Get("particles") / 100)) or 0
    v.travel = v.particles > 0 and preset.travel or 0
    v.sounds = X.Get("sounds") and (not module or X.ModuleGet(module, "sounds"))
    v.soundLevel = preset.sounds
    v.context = X.Get("context")
    return v
end
function X.Resolve(module)
    local key = module or ""
    local v = views[key]
    local reduced = X.Reduced()   -- the settings window's own reduced motion changes without telling us
    if not v or v.reduced ~= reduced then
        v = X.Compose(module, nil, reduced)
        views[key] = v
    end
    return v
end

if R.Profiles and R.Profiles.OnApply then
    R.Profiles.OnApply("views", "experience", function() X.Changed() end)
end
