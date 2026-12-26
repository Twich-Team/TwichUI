-- Living Forge: the choices every part of TwichUI's motion, light and sound follows (!!!TwichUI/experience/Config.lua
-- owns them). Fading is chosen bar by bar, on the Action Bars page.
local R, K = TwichUI, TwichUI.SettingsKit
local function X() return R.Experience end

local function Setting(key, label)
    local default = X().DEFAULTS[key]
    local setting = K.Proxy("livingForge" .. key:sub(1, 1):upper() .. key:sub(2), type(default), label, default,
        function() return X().Get(key) end, function(value) X().Set(key, value) end)
    return setting
end
local function Check(key, label, tip) return K.Checkbox(Setting(key, label), tip) end
local function Percent(key, label, max, tip) return K.Slider(Setting(key, label), 0, max, tip) end

local function Build()
    K.Header("Experience", "How much TwichUI moves, lights up and makes itself heard.")
    K.Dropdown(Setting("preset", "Preset"), function()
        local out = {}
        for i, id in ipairs(X().PRESET_ORDER) do out[i] = { id, X().PRESETS[id].name } end
        return out
    end, "Competitive: quick and plain, only what tells you something. Refined: restrained light and movement. Cinematic: richer, within the same limits on what may run at once.")

    K.Header("Comfort", "These win over the preset.")
    Check("reducedMotion", "Reduced motion", "Nothing travels, grows or repeats. Changes of light stay, briefly, so nothing you need to know is lost.")
    Check("decorative", "Decorative effects", "Travelling sparks and destination flashes. Lit rims under the pointer stay.")
    Percent("illumination", "Light strength (%)", 150, "How brightly rims light. 0 turns it off.")
    Percent("flash", "Flash strength (%)", 100, "How far a sudden light goes, such as when a cooldown ends. 0 removes it.")
    Percent("particles", "Particles (%)", 150)

    K.Header("Surroundings")
    Check("context", "Metal follows where you are", "The trim of TwichUI's action buttons is a little quieter in a city and while exploring than in a dungeon or a fight.")

    K.Header("Sound")
    Check("sounds", "Feedback sounds", "Sounds for procs, cooldowns that end and the like. Which sound each one uses is chosen where the feature is; interface clicks are under Sound on Home.")

    K.Header("Action bars")
    for _, row in ipairs({ { "illumination", "Lit rims on the bars" }, { "sounds", "Sounds from the bars" } }) do
        local key, label = row[1], row[2]
        K.Checkbox(K.Proxy("livingForgeBars" .. key, K.BOOL, label, true,
            function() return X().ModuleGet("actionbars", key) end, function(on) X().ModuleSet("actionbars", key, on) end))
    end
    K.Link("How each bar fades", "actionBars", nil, "Dim it, under When it shows: Living fades a bar by where you are.")
end

K.Page({
    key = "livingForge", name = "Living Forge", nav = "Living Forge", icon = "livingForge", group = "appearance", order = 2,
    description = "Motion, light, surroundings and sound, for every part of TwichUI that uses them.",
    keywords = "animation motion reduced flash particles effects sound preset competitive refined cinematic light glow illumination fade context living",
    overview = { label = "Living Forge", tip = "How much TwichUI moves, lights up and makes itself heard." },
    when = function() return R.Experience ~= nil end,
    build = Build,
})
