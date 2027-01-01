-- Personal Vitals' settings rows (!!!TwichUI/vitals/Config.lua owns the values); center/PersonalVitals.lua presents
-- them on the shared canvas.
local R, K = TwichUI, TwichUI.SettingsKit
local Page = { objects = {}, keys = {}, theme = nil }
R.PersonalVitalsSettings = Page

local function V() return R.PersonalVitals end
local function C() return V().Config end
local function Editable() return C().CanEdit() end
local function Id(key) return "personalVitals" .. key:sub(1, 1):upper() .. key:sub(2) end
Page.Id = Id

-- the theme palette colors are read from; the canvas gives its own context once it exists
local function Theme()
    Page.theme = Page.theme or R.DesignTheme.New()
    return Page.theme
end

local function Row(object, key, label, kind, tip)
    local default = C().DEFAULTS[key]
    local color = C().COLORS[key] ~= nil
    local setting = K.Proxy(Id(key), type(default), label, color and C().PaletteHex(Theme(), key) or default,
        function()
            local value = C().Get(key)
            if color and value == "" then return C().PaletteHex(Theme(), key) end
            return value
        end,
        function(value)
            -- picking the palette's own color keeps following the palette
            if color and value:upper() == C().PaletteHex(Theme(), key) then value = "" end
            C().Set(key, value)
        end)
    if color then function setting:GetDefaultValue() return C().PaletteHex(Theme(), key) end end
    local row
    if kind == "check" then row = K.Checkbox(setting, tip)
    elseif kind == "slider" then row = K.Slider(setting, C().LIMITS[key][1], C().LIMITS[key][2], tip)
    elseif kind == "color" then row = K.Swatch(setting, tip)
    else
        row = K.Dropdown(setting, function()
            if kind == "material" then return R.StatusBarMaterials and R.StatusBarMaterials.materials or {} end
            if kind == "font" then return R.MenuStyle.Fonts.Choices(C().Get(key), { { "default", "Quiet Forged (default)" } }) end
            return C().CHOICES[key]
        end, tip)
    end
    if not row then return end
    row:AddModifyPredicate(Editable)
    Page.objects[row.id], Page.keys[row.id] = object, key
    return row
end

local function Build()
    K.Header("Personal Vitals", "Your health, resource and cast bar. The frame on screen is not built yet: this is where it is designed.")

    Row("whole", "palette", "Colors", nil, "Heart Forge's own colors, or the ones your theme and class resource settings use. A color you pick for one bar stays with either.")
    Row("whole", "width", "Width", "slider")
    Row("whole", "scale", "Scale (%)", "slider")
    Row("whole", "opacity", "Opacity (%)", "slider")

    Row("health", "healthMaterial", "Health texture", "material")
    Row("health", "healthColor", "Health color", "color")
    Row("health", "healthText", "Health numbers")
    Row("health", "showIncoming", "Show incoming healing", "check")

    Row("power", "powerMaterial", "Power texture", "material")
    Row("power", "manaColor", "Mana color", "color")
    Row("power", "rageColor", "Rage color", "color")
    Row("power", "energyColor", "Energy color", "color")
    Row("power", "powerText", "Power numbers")

    Row("values", "font", "Font", "font")
    Row("values", "fontSize", "Size", "slider")
    Row("values", "outline", "Outline or shadow")
    Row("values", "textAlign", "Alignment")
    Row("values", "abbreviate", "Shorten large numbers", "check", "Writes 3400 as 3.4k.")

    Row("class", "showEmblem", "Show the class emblem", "check")
    Row("class", "emblemOpacity", "Emblem opacity (%)", "slider")
    Row("class", "emblemSize", "Emblem size (%)", "slider", "The emblem stays inside its diamond.")

    Row("ward", "showWard", "Show shields", "check")
    Row("ward", "wardOpacity", "Crystal opacity (%)", "slider")
    Row("ward", "showAbsorbTotal", "Show the shield total", "check")

    Row("cast", "showCast", "Show the cast bar", "check")
    Row("cast", "castWidth", "Cast bar width", "slider")
    Row("cast", "castScale", "Cast bar scale (%)", "slider")
    Row("cast", "castMaterial", "Cast texture", "material")
    Row("cast", "castColor", "Cast color", "color")
    Row("cast", "interruptColor", "Interrupted color", "color")
    Row("cast", "showCastName", "Show the spell name", "check")
    Row("cast", "showCastTime", "Show the time left", "check")
    Row("cast", "showCastIcon", "Show the spell icon", "check")

    local resettable = {}
    for id in pairs(Page.objects) do resettable[#resettable + 1] = { setting = K.rowsById[id]:GetSetting() } end
    local reset = K.ResetButton("Reset the look", resettable, function() C().Reset() end,
        "Puts Personal Vitals' look back to how it shipped. Screen positions stay.")
    if reset then Page.objects[reset.id] = "whole" end

    local motion = K.Proxy(Id("reducedMotion"), K.BOOL, "Reduce motion", false,
        function() return R.Experience ~= nil and R.Experience.Get("reducedMotion") == true end,
        function(value) if R.Experience then R.Experience.Set("reducedMotion", value) end end)
    local quiet = K.Checkbox(motion, "TwichUI's shared setting: it applies everywhere.")
    if quiet then Page.objects[quiet.id] = "behaviour" end
    local function Pending(label, detail)
        local row = K.Status(label, function() return "Not available yet" end, detail)
        if row then Page.objects[row.id] = "behaviour" end
    end
    Pending("Replace the game's player frame", "The live frame is not built yet. The game's own stays.")
    Pending("Replace the game's cast bar", "The live cast bar is not built yet. The game's own stays.")
    Pending("Screen position", "Layout Studio will move the vitals and the cast bar separately once they are on screen.")
end

K.Page({
    key = "personalVitals", name = "Personal Vitals", nav = "Personal Vitals", icon = "reminderShow", group = "interface", order = 7.5,
    description = "Design your health, resource and cast bar.",
    keywords = "personal vitals health power player frame unit frame cast bar shield absorb incoming heal emblem heart forge",
    overview = { label = "Personal Vitals", tip = "Design your health, resource and cast bar.",
        status = function() return "Design only" end },
    when = function() return R.PersonalVitals ~= nil end,
    build = Build,
})
