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
            if C().INKS[key] then value = value:upper() end
            C().Set(key, value)
        end)
    if color then
        function setting:GetDefaultValue() return C().PaletteHex(Theme(), key) end
        setting.noAlpha = true   -- bar colors are drawn solid
    end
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

local function ThemeInk()
    local r, g, b = Theme():Color("bodyText")
    return ("FF%02X%02X%02X"):format(math.floor(r * 255 + .5), math.floor(g * 255 + .5), math.floor(b * 255 + .5))
end

-- A text color. The saved value is "" while it is inherited, and that is what history keeps; the swatch shows the
-- color in use. The row under it says where that color comes from and puts inheritance back.
local function Ink(object, key, label, shared)
    local setting = K.Proxy(Id(key), "string", label, "", function() return C().Get(key) end,
        function(value) C().Set(key, value:upper()) end)
    setting.display = function()
        local own = C().Get(key)
        if own ~= "" then return own end
        local all = shared and C().Get("textColor") or ""
        return all ~= "" and all or ThemeInk()
    end
    local row = K.Swatch(setting, shared and "Uses the shared text color until you pick one here."
        or "Every readout without a color of its own follows this one.")
    if not row then return end
    row:AddModifyPredicate(Editable)
    Page.objects[row.id], Page.keys[row.id] = object, key

    local source = shared and "shared color" or "theme color"
    local clear
    clear = K.Button(shared and (label .. " source") or "Text color source", function()
        return C().Get(key) == "" and ("Using " .. source) or ("Use " .. source)
    end, function()
        local function Put() setting:SetValue("") end
        if clear.around then clear.around(Put) else Put() end
    end)
    if not clear then return end
    Page.clear = Page.clear or {}
    Page.clear[key] = clear.id
    clear.why = "Already inherited."
    clear:AddModifyPredicate(function() return Editable() and C().Get(key) ~= "" end)
    Page.objects[clear.id] = object
end

-- A list whose first entry is "inherit", named after what that currently is.
local function Inherits(object, key, label, inherited, choices, tip)
    local default = C().DEFAULTS[key]
    local setting = K.Proxy(Id(key), type(default), label, default, function() return C().Get(key) end,
        function(value) C().Set(key, value) end)
    setting.live = true   -- the first entry's words change with what it inherits
    local row = K.Dropdown(setting, function()
        local out = { { default, inherited() } }
        for _, choice in ipairs(choices()) do out[#out + 1] = choice end
        return out
    end, tip)
    if not row then return end
    row:AddModifyPredicate(Editable)
    Page.objects[row.id], Page.keys[row.id] = object, key
end

local function ChoiceName(list, value)
    for _, choice in ipairs(list) do if choice[1] == value then return choice[2] end end
    return value
end

local function FontChoices(current)
    return R.MenuStyle.Fonts.Choices(current, { { "default", "Quiet Forged (default)" } })
end

local function TextRows(text)
    local object, name = "text:" .. text, C().TEXT_NAMES[text]
    Ink(object, text .. "Ink", name .. " color", true)
    Inherits(object, text .. "Size", name .. " size", function()
        return text == "absorb" and "Supporting size" or ("Shared (" .. C().Get("fontSize") .. ")")
    end, function()
        local out = {}
        for size = C().SIZES[1], C().SIZES[2] do out[#out + 1] = { size, tostring(size) } end
        return out
    end)
    Inherits(object, text .. "Font", name .. " font", function()
        return "Shared (" .. ChoiceName(FontChoices(C().Get("font")), C().Get("font")) .. ")"
    end, function() return FontChoices(C().Get(text .. "Font")) end)
    Inherits(object, text .. "Outline", name .. " outline", function()
        return "Shared (" .. ChoiceName(C().CHOICES.outline, C().Get("outline")) .. ")"
    end, function() return C().CHOICES.outline end)
    if text == "health" or text == "power" then
        Inherits(object, text .. "Align", name .. " alignment", function()
            return "Shared (" .. ChoiceName(C().CHOICES.textAlign, C().Get("textAlign")) .. ")"
        end, function() return C().CHOICES.textAlign end)
        Inherits(object, text .. "Short", name .. " shortening", function()
            return "Shared (" .. (C().Get("abbreviate") and "Shortened" or "Written out") .. ")"
        end, function() return C().CHOICES[text .. "Short"] end)
    end
    if text == "spell" then
        Row(object, "spellPlace", "Spell name placement", nil, "Inside the bar, or just above or below it. The offsets below move it from there.")
        Row(object, "spellAlign", "Spell name alignment")
    end
    Row(object, text .. "X", name .. " sideways", "slider", "Moves the text right or, below zero, left.")
    Row(object, text .. "Y", name .. " up or down", "slider", "Moves the text up or, below zero, down.")
end

local function Build()
    K.Header("Personal Vitals", "Your health, resource and cast bar. Each can be shown on screen from the Behavior tab.")

    Row("whole", "palette", "Colors", nil, "Heart Forge's own colors, or the ones your theme and class resource settings use. A color you pick for one bar stays with either.")
    Row("whole", "width", "Width", "slider")
    Row("whole", "scale", "Scale (%)", "slider")
    Row("whole", "opacity", "Opacity (%)", "slider")

    Row("health", "healthMaterial", "Health texture", "material")
    Row("health", "healthColor", "Health color", "color")
    Row("health", "healthText", "Health numbers")
    Row("health", "showIncoming", "Show incoming healing", "check")
    Row("health", "healColor", "Incoming heal tint", "color")
    Row("health", "healOpacity", "Incoming heal opacity (%)", "slider")
    Row("health", "showEcho", "Show recent damage", "check",
        "Vital Echo: health just lost fades down behind the bar, with or without smooth health (Behavior tab). Reduce motion turns it off.")
    local delay = Row("health", "echoDelay", "Recent damage delay", nil,
        "How long the trail waits before following your smooth health bar. Shown while smooth health is on.")
    if delay then delay:AddShownPredicate(function() return C().Get("showEcho") and C().Get("smoothHealth") end) end
    Row("health", "showLastStand", "Warn at low health", "check",
        "Last Stand: the class emblem's socket heats at a fifth of your health and below.")

    Row("power", "powerMaterial", "Power texture", "material")
    Row("power", "manaColor", "Mana color", "color")
    Row("power", "rageColor", "Rage color", "color")
    Row("power", "energyColor", "Energy color", "color")
    Row("power", "powerText", "Power numbers")

    Ink("values", "textColor", "Text color", false)
    Row("values", "font", "Font", "font")
    Row("values", "fontSize", "Size", "slider")
    Row("values", "outline", "Outline or shadow")
    Row("values", "textAlign", "Alignment")
    Row("values", "abbreviate", "Shorten large numbers", "check", "Writes 3400 as 3.4k.")

    Row("class", "showEmblem", "Show the class icon", "check", "Hides the class picture. Its diamond setting stays.")
    Row("class", "emblemOpacity", "Emblem opacity (%)", "slider")
    Row("class", "emblemSize", "Emblem size (%)", "slider", "The emblem stays inside its diamond.")

    Row("ward", "showWard", "Show shields", "check")
    Row("ward", "wardOpacity", "Crystal strength (%)", "slider", "How strong the crystal is. Above 100% is stronger than designed, not a bigger shield.")
    Row("ward", "wardFilled", "Strength over filled health (%)", "slider", "The softer overlay on health you still have, as a share of the crystal's strength.")
    Row("ward", "showAbsorbTotal", "Show the shield total", "check")

    Row("cast", "showCast", "Show the cast bar", "check")
    Row("cast", "castOwnOpacity", "Own opacity for the cast bar", "check", "Off: the cast bar follows the whole design's opacity.")
    local opacity = Row("cast", "castOpacity", "Cast bar opacity (%)", "slider")
    if opacity then opacity:AddShownPredicate(function() return C().Get("castOwnOpacity") end) end
    Row("cast", "castTip", "Moving edge")
    Row("cast", "castWidth", "Cast bar width", "slider")
    Row("cast", "castScale", "Cast bar scale (%)", "slider")
    Row("cast", "castMaterial", "Cast texture", "material")
    Row("cast", "castColor", "Cast color", "color")
    Row("cast", "interruptColor", "Interrupted color", "color")
    Row("cast", "showLag", "Show your lag", "check",
        "Marks the end of each cast by your current latency, as a guide for pressing the next spell.")
    Row("cast", "lagColor", "Lag color", "color")
    Row("cast", "showCastName", "Show the spell name", "check")
    Row("cast", "showCastTime", "Show the time left", "check")
    Row("cast", "showCastIcon", "Show the spell icon", "check")

    for _, text in ipairs(C().TEXTS) do TextRows(text) end

    local resettable = {}
    for id in pairs(Page.objects) do
        local setting = K.rowsById[id]:GetSetting()
        if setting then resettable[#resettable + 1] = { setting = setting } end
    end
    local reset = K.ResetButton("Reset the look", resettable, function() C().Reset() end,
        "Puts Personal Vitals' look back to how it shipped. Screen positions stay.")
    if reset then Page.objects[reset.id] = "whole" end

    -- on or off: its own row, outside Reset and undo, which are about the look
    local live = K.Toggle("personalVitals", "Show health and power on screen",
        "Shows your live health and power in this design, beside the game's own frames, which stay as they are.")
    if live then Page.objects[live.id] = "behaviour" end
    local cast = K.Toggle("personalCast", "Show your cast bar on screen",
        "Shows your live casts and channels in this design, with or without health and power. The game's own cast bar stays as it is.")
    if cast then Page.objects[cast.id] = "behaviour" end
    Row("behaviour", "smoothHealth", "Smooth health movement", "check", "On screen, the health bar glides to its new amount instead of jumping. The numbers change at once. Recent damage then waits a moment before following; set the wait under Health. Reduce motion holds it still.")
    Row("behaviour", "smoothPower", "Smooth power movement", "check", "On screen, the power bar glides to its new amount instead of jumping. The numbers change at once. Reduce motion holds it still.")
    local motion = K.Proxy(Id("reducedMotion"), K.BOOL, "Reduce motion (all of TwichUI)", false,
        function() return R.Experience ~= nil and R.Experience.Get("reducedMotion") == true end,
        function(value) if R.Experience then R.Experience.Set("reducedMotion", value) end end)
    local quiet = K.Checkbox(motion, "TwichUI's shared setting: it applies everywhere.")
    if quiet then Page.objects[quiet.id] = "behaviour" end
    local beside = K.Status("Beside the game's frames", function() return "Nothing is replaced" end,
        "Your player frame and cast bar from the game stay as they are. Move these in Layout Studio once they are on screen.")
    if beside then Page.objects[beside.id] = "behaviour" end
end

K.Page({
    key = "personalVitals", name = "Personal Vitals", nav = "Personal Vitals", icon = "personalVitals", group = "interface", order = 7.5,
    description = "Design your health, resource and cast bar.",
    keywords = "personal vitals health power player frame unit frame cast bar shield absorb incoming heal emblem heart forge",
    overview = { label = "Personal Vitals", tip = "Design your health, resource and cast bar.",
        status = function() return R:Enabled("personalVitals") and "Enabled" or "Disabled" end },
    when = function() return R.PersonalVitals ~= nil end,
    build = Build,
})
