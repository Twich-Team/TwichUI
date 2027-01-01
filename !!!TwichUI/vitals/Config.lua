-- Personal Vitals settings (db.ui.personalVitals). Appearance only: nothing here holds health, power or cast data.
local R = TwichUI
local V = { VERSION = 1, live = false }   -- live: no frame replaces the player's yet
R.PersonalVitals = V

local C = {}
V.Config = C

C.DEFAULTS = {
    palette = "heartforge", width = 344, scale = 100, opacity = 100,
    healthMaterial = "living_vitals", healthColor = "", healthText = "value", showIncoming = true,
    powerMaterial = "refined_satin", manaColor = "", rageColor = "", energyColor = "", powerText = "value",
    abbreviate = false, font = "default", fontSize = 13, outline = "shadow", textAlign = "CENTER",
    showEmblem = true, emblemOpacity = 100, emblemSize = 100,
    showWard = true, wardOpacity = 100, showAbsorbTotal = true,
    showCast = true, castWidth = 256, castScale = 100, castMaterial = "gilded_enamel", castColor = "",
    interruptColor = "", showCastName = true, showCastTime = true, showCastIcon = false,
    x = 0, y = -175, castX = 0, castY = -215,
}
C.LIMITS = {
    width = { 300, 410 }, scale = { 60, 150 }, opacity = { 30, 100 }, fontSize = { 11, 16 }, emblemOpacity = { 20, 100 },
    emblemSize = { 70, 100 }, wardOpacity = { 40, 150 }, castWidth = { 212, 322 }, castScale = { 60, 150 },
    x = { -4000, 4000 }, y = { -4000, 4000 }, castX = { -4000, 4000 }, castY = { -4000, 4000 },
}
local FORMATS = { { "value", "Current / maximum" }, { "current", "Current" }, { "percent", "Percent" },
    { "both", "Current and percent" }, { "none", "Hidden" } }
C.CHOICES = {
    palette = { { "heartforge", "Heart Forge" }, { "theme", "My theme colors" } },
    healthText = FORMATS, powerText = FORMATS,
    outline = { { "shadow", "Shadow" }, { "outline", "Outline" }, { "thick", "Thick outline" }, { "none", "None" } },
    textAlign = { { "LEFT", "Left" }, { "CENTER", "Middle" }, { "RIGHT", "Right" } },
}
-- each color setting and its role in a palette
C.COLORS = { healthColor = "health", manaColor = "mana", rageColor = "rage", energyColor = "energy", castColor = "cast",
    interruptColor = "interrupted" }
local MATERIALS = { healthMaterial = true, powerMaterial = true, castMaterial = true }
-- what Reset leaves alone: where things sit
C.PLACE = { x = true, y = true, castX = true, castY = true }

local listeners = {}
local function Store(create)
    local db = TwichUIDB
    if type(db) ~= "table" then return nil end
    if type(db.ui) ~= "table" then if not create then return nil end; db.ui = {} end
    local saved = db.ui.personalVitals
    if type(saved) ~= "table" then
        if not create then return nil end
        saved = { version = V.VERSION }
        db.ui.personalVitals = saved
    end
    return saved
end

function C.CanEdit()
    local saved = Store(false)
    if saved and saved.version ~= nil and saved.version ~= V.VERSION then return false end
    return not (R.Persist and R.Persist.IsHeld and R.Persist.IsHeld("TwichUIDB"))
end

function C.Valid(key, value)
    local default = C.DEFAULTS[key]
    if default == nil or type(value) ~= type(default) then return false end
    if type(default) == "number" then
        local limit = C.LIMITS[key]
        return value % 1 == 0 and value >= limit[1] and value <= limit[2]
    end
    if type(default) == "boolean" then return true end
    if C.COLORS[key] then return value == "" or (#value == 8 and value:match("^%x+$") ~= nil) end
    if key == "font" then return #value > 0 and #value <= 80 and not value:find("[%c|]") end
    if MATERIALS[key] then return R.StatusBarMaterials.Path(value) ~= nil end
    for _, choice in ipairs(C.CHOICES[key] or {}) do if choice[1] == value then return true end end
    return false
end

function C.Get(key)
    local saved = Store(false)
    if saved and (saved.version == nil or saved.version == V.VERSION) then
        local value = saved[key]
        if value ~= nil and C.Valid(key, value) then return value end
    end
    return C.DEFAULTS[key]
end

function C.Subscribe(fn) listeners[#listeners + 1] = fn end
function C.Notify(key)
    for _, fn in ipairs(listeners) do
        local ok, err = pcall(fn, key)
        if not ok then R.Fault("Personal Vitals configuration", err) end
    end
end

function C.Set(key, value)
    if not C.CanEdit() or not C.Valid(key, value) then return false end
    if C.Get(key) == value then return true end
    local saved = Store(true)
    if not saved then return false end
    saved[key] = value
    C.Notify(key)
    return true
end

-- Appearance back to how it shipped. Places stay.
function C.Reset()
    if not C.CanEdit() then return false end
    local saved = Store(false)
    if saved then
        for key in pairs(C.DEFAULTS) do if not C.PLACE[key] then saved[key] = nil end end
        C.Notify(nil)
    end
    return true
end

---------------------------------------------------------------------------
-- Colors: a palette, with the player's own color over it where one is set
---------------------------------------------------------------------------
local TOKENS = { mana = "MANA", rage = "RAGE", energy = "ENERGY" }

-- r, g, b of one role in a palette. "theme" is what the player's theme and class resource colors already say.
function V.PaletteColor(theme, palette, role)
    if palette ~= "theme" then return R.DesignTheme.PaletteColor("heartForge", role) end
    if TOKENS[role] then
        local r, g, b = R.ClassBarResources.Color(TOKENS[role])
        return r, g, b
    end
    if role == "heal" then
        local r, g, b = theme:Color("success")
        local tr, tg, tb = theme:Color("bodyText")
        return r + (tr - r) * .44, g + (tg - g) * .44, b + (tb - b) * .44
    end
    local roles = { health = "success", cast = "frameAccent", edge = "accentText", interrupted = "error" }
    local r, g, b = theme:Color(roles[role])
    return r, g, b
end

local function Byte(n) return math.floor(math.max(0, math.min(1, n)) * 255 + .5) end
function C.PaletteHex(theme, key)
    local r, g, b = V.PaletteColor(theme, C.Get("palette"), C.COLORS[key])
    return ("FF%02X%02X%02X"):format(Byte(r), Byte(g), Byte(b))
end

-- Every role the renderer paints, as { r, g, b }.
function V.Colors(theme, palette, own)
    local out = {}
    for _, role in ipairs({ "health", "mana", "rage", "energy", "cast", "heal", "edge", "interrupted" }) do
        out[role] = { V.PaletteColor(theme, palette, role) }
    end
    for key, hex in pairs(own or {}) do
        if hex ~= "" and C.COLORS[key] then
            out[C.COLORS[key]] = { tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255,
                tonumber(hex:sub(7, 8), 16) / 255 }
        end
    end
    return out
end

-- The saved settings as the renderer takes them.
function V.Style(theme)
    local style = {}
    for key in pairs(C.DEFAULTS) do style[key] = C.Get(key) end
    local own = {}
    for key in pairs(C.COLORS) do own[key] = style[key] end
    style.colors = V.Colors(theme, style.palette, own)
    return style
end

---------------------------------------------------------------------------
-- Numbers as words, from plain values
---------------------------------------------------------------------------
local function Short(n, abbreviate)
    if abbreviate and n >= 1000 then
        local text = ("%.1f"):format(n / 1000):gsub("%.0$", "")
        return text .. "k"
    end
    return ("%d"):format(n)
end

function V.Format(value, maximum, format, abbreviate)
    if format == "none" or maximum <= 0 then return "" end
    local percent = math.floor(value / maximum * 100 + .5)
    -- 100% means full and 0% means empty, never a rounding of nearly either
    if value < maximum then percent = math.min(percent, 99) end
    if value > 0 then percent = math.max(percent, 1) end
    if format == "percent" then return percent .. "%" end
    -- shortened amounts that read the same while they differ are written out
    if abbreviate and value ~= maximum and Short(value, true) == Short(maximum, true) then abbreviate = false end
    if format == "current" then return Short(value, abbreviate) end
    if format == "both" then return Short(value, abbreviate) .. "  " .. percent .. "%" end
    return Short(value, abbreviate) .. " / " .. Short(maximum, abbreviate)
end

---------------------------------------------------------------------------
-- Layout Studio: two elements, listed once a live frame exists to move
---------------------------------------------------------------------------
local function Register(id, name, xKey, yKey, size)
    R.Unlock.Register({
        id = id, name = name, category = "Interface", icon = "personalVitals", page = "personalVitals",
        available = function() return V.live end,
        position = function() return C.Get(xKey), C.Get(yKey) end,
        setPosition = function(x, y) C.Set(xKey, math.floor(x + .5)); C.Set(yKey, math.floor(y + .5)) end,
        default = function() return C.DEFAULTS[xKey], C.DEFAULTS[yKey] end,
        size = size,
    })
end

function V.RegisterElements()
    Register("twichui.personalVitals", "Personal Vitals", "x", "y", function()
        local s = C.Get("scale") / 100
        return C.Get("width") * s, 56 * s
    end)
    Register("twichui.personalCast", "Personal cast bar", "castX", "castY", function()
        local s = C.Get("castScale") / 100
        return C.Get("castWidth") * s, 26 * s
    end)
end

V.RegisterElements()
