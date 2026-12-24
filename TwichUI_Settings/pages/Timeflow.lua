-- Timeflow's settings rows: every value is registered once here (search, reset, profile refresh); the
-- workspace and canvas in center/Timeflow.lua present them.
local R, K = TwichUI, TwichUI.SettingsKit
local Page = { keys = {}, objects = {}, headings = {}, sections = {}, selected = nil }
R.TimeflowSettings = Page

local function C() return R.TimeflowConfig end
local function Editable() return C().CanEdit() end
local function Id(key) return "timeflow" .. key:sub(1, 1):upper() .. key:sub(2) end
Page.Id = Id

local function StatusLabel()
    if C() and not C().CanEdit() then return "Read-only: protected or newer profile" end
    local T = R.Timeflow
    if not R:Enabled("timeflow") then return "Off: preview still works" end
    if not T or not T.Supported() then return "Unavailable on this client" end
    local n = #R.TimeflowProvider.entries
    return n == 1 and "Tracking 1 ability" or ("Tracking " .. n .. " abilities")
end

local section
local function Row(object, key, label, kind, tip, heading)
    local default = C().DEFAULTS[key]
    local setting = K.Proxy(Id(key), type(default), label, default,
        function() return C().Get(key) end, function(v) C().Set(key, v) end)
    local row
    if kind == "check" then row = K.Checkbox(setting, tip)
    elseif kind == "slider" then row = K.Slider(setting, C().LIMITS[key][1], C().LIMITS[key][2], tip)
    elseif kind == "color" then row = K.Swatch(setting, tip)
    else
        row = K.Dropdown(setting, function()
            if key == "readySound" then return R:SoundChoices(setting:GetValue()) end
            if key == "font" or key == "tickFont" then
                local out, lib = {}, LibStub and LibStub("LibSharedMedia-3.0", true)
                if key == "tickFont" then out[1] = { "same", "Same as countdowns" } end
                for _, name in ipairs(lib and lib:List("font") or { C().DEFAULTS.font }) do out[#out + 1] = { name, name } end
                return out
            end
            return C().CHOICES[key]
        end, tip)
    end
    if not row then return end
    row:AddModifyPredicate(Editable)
    if object then
        Page.objects[row.id], Page.headings[row.id], Page.keys[row.id] = object, heading, key
    else
        Page.sections[section] = Page.sections[section] or {}
        table.insert(Page.sections[section], row.id)
    end
    return row
end

local function Button(label, text, tip, click)
    local row = K.Button(label, text, click, tip)
    row:AddModifyPredicate(Editable)
    Page.sections[section] = Page.sections[section] or {}
    table.insert(Page.sections[section], row.id)
    return row
end

local function Build()
    K.Header("Timeflow")
    local master = K.Toggle("timeflow", "Enable Timeflow", "A timeline of your own cooldowns. It only shows them; you do the casting.")
    master:AddModifyPredicate(Editable)
    local status = K.Status("Timeline", StatusLabel)
    Page.master, Page.statusRow = master.id, status.id

    -- Design canvas: the whole display, then the parts
    local preset = K.Proxy(Id("preset"), K.STRING, "Display preset", C().DEFAULTS.preset,
        function() return C().Get("preset") end, function(v) C().ApplyPreset(v) end)
    local presetRow = K.Dropdown(preset, function() return C().CHOICES.preset end, "Sets size and detail. Your abilities and position stay.")
    presetRow:AddModifyPredicate(Editable)
    Page.objects[presetRow.id], Page.headings[presetRow.id] = "whole", "Look"
    Row("whole", "theme", "Theme", "choice", "Colors and particles. \"Match my class\" uses your class when class artwork is on.", "Look")
    Row("whole", "width", "Width", "slider", nil, "Size")
    Row("whole", "iconSize", "Icon size", "slider", nil, "Size")
    Row("whole", "laneHeight", "Lane spacing", "slider", nil, "Size")
    Row("whole", "frameScale", "Scale (%)", "slider", nil, "Size")
    Row("whole", "background", "Background opacity", "slider", "0 removes the backing.", "Background")
    Row("rail", "direction", "Direction", "choice", "Which way cooldowns travel toward NOW.", "Time")
    Row("rail", "horizon", "Time horizon", "choice", "Longer cooldowns wait at the far end.", "Time")
    Row("rail", "scale", "Time scale", "choice", "Adaptive gives the next 15 seconds half of the rail. The marks follow the same curve.", "Time")
    Row("rail", "layering", "Icon rows", "choice", "With two or three rows, icons that would cover each other shrink and stack. In combat the game hides exact timers, so this is judged from each cooldown's usual length. One line never stacks.", "Icons")
    Row("dock", "iconGap", "Dock spacing", "slider", nil, "Ready dock")
    Row("rail", "railOpacity", "Rail opacity", "slider", nil, "Rail")
    Row("rail", "laneOutline", "Lane name outline", "choice", nil, "Lanes")
    Row("rail", "laneShadow", "Lane name shadow", "check", nil, "Lanes")
    Row("rail", "laneCore", "Core lane", "check", "Lanes show with the Command preset.", "Lanes")
    Row("rail", "laneDefensive", "Defensive lane", "check", nil, "Lanes")
    Row("rail", "laneUtility", "Utility lane", "check", nil, "Lanes")
    Row("now", "nowPosition", "NOW position (%)", "slider", nil, "NOW marker")
    Row("now", "nowLabel", "Show the NOW label", "check", nil, "NOW marker")
    Row("now", "nowText", "Label text", "choice", nil, "NOW marker")
    Row("now", "nowSize", "Label size", "slider", nil, "NOW marker")
    Row("now", "nowOutline", "Label outline", "choice", nil, "NOW marker")
    Row("now", "nowShadow", "Label shadow", "check", nil, "NOW marker")
    Row("now", "nowColor", "Marker color", "choice", nil, "NOW marker")
    Row("now", "history", "History length", "slider", "How far a finished ability drifts and fades.", "History")
    Row("dock", "dock", "Ready dock", "check", "Abilities set to \"Ready dock\" wait here until used again.", "Ready dock")
    Row("dock", "dockSide", "Dock position", "choice", nil, "Ready dock")
    Row("dock", "dockLabel", "Show READY under docked icons", "check", nil, "Ready dock")
    Row("dock", "dockOutline", "READY outline", "choice", nil, "Ready dock")
    Row("dock", "dockShadow", "READY shadow", "check", nil, "Ready dock")
    Row("icon", "iconOpacity", "Icon opacity (%)", "slider", nil, "Icons")
    Row("icon", "iconBorder", "Icon border", "choice", nil, "Icons")
    Row("icon", "countdown", "Countdown text", "check", nil, "Countdown")
    Row("icon", "font", "Font", "choice", nil, "Countdown")
    Row("icon", "fontSize", "Text size", "slider", nil, "Countdown")
    Row("icon", "textColor", "Text color", "color", nil, "Countdown")
    Row("icon", "textOutline", "Text outline", "choice", "One ability can have its own, on the Abilities tab.", "Countdown")
    Row("icon", "textShadow", "Text shadow", "check", "One ability can have its own, on the Abilities tab.", "Countdown")
    Row("icon", "textShadowColor", "Shadow color", "color", nil, "Countdown")
    Row("ticks", "ticks", "Show time marks", "check", nil, "Time marks")
    Row("ticks", "tickText", "Show the times", "check", nil, "Time marks")
    Row("ticks", "tickFont", "Font", "choice", nil, "Time marks")
    Row("ticks", "tickSize", "Text size", "slider", nil, "Time marks")
    Row("ticks", "tickColor", "Text color", "color", nil, "Time marks")
    Row("ticks", "tickOutline", "Text outline", "choice", nil, "Time marks")
    Row("ticks", "tickShadow", "Text shadow", "check", nil, "Time marks")
    Row("ticks", "tickOpacity", "Opacity (%)", "slider", nil, "Time marks")
    Row("ticks", "tickLength", "Tick length", "slider", "0 leaves only the times.", "Time marks")
    Row("ticks", "tickPosition", "Tick position", "choice", nil, "Time marks")
    for _, mark in ipairs({ { 5, "5 seconds" }, { 10, "10 seconds" }, { 15, "15 seconds" }, { 30, "30 seconds" },
        { 60, "1 minute" }, { 120, "2 minutes" }, { 180, "3 minutes" } }) do
        Row("ticks", "tick" .. mark[1], "Mark " .. mark[2], "check", "Shown when it fits inside the time horizon.", "Time marks")
    end
    Row("ticks", "tickEnd", "Mark the far end", "check", nil, "Time marks")

    K.Header("Effects")
    section = "effects"
    Row(nil, "flashes", "Ready flash", "check", "A short burst at NOW when a cooldown ends.")
    Row(nil, "particles", "Particles", "check", "Motes or leaves with the flash.")
    Row(nil, "intensity", "Effect strength", "slider")
    Row(nil, "classArt", "Class theme", "check", "Off keeps the neutral Quiet Forged colors when the theme follows your class.")
    Row(nil, "reducedMotion", "Reduced motion", "check", "Finished abilities fade where they are: no pop, drift or particles.")
    section = "sound"
    Row(nil, "sounds", "Ready sounds", "check", "For abilities set to \"Sound & fade\".")
    Row(nil, "readySound", "Sound", "choice")
    Button("Hear the sound", "Play", nil, function() R.Timeflow.ReadySound(true) end)

    K.Header("Visibility and placement")
    section = "visibility"
    Row(nil, "visibility", "Show", "choice")
    Row(nil, "hideMounted", "Hide while mounted or on a flight", "check")
    Row(nil, "hideDead", "Hide while dead", "check")
    Row(nil, "instanceOnly", "Only in dungeons, raids and battlegrounds", "check")
    Row(nil, "groupOnly", "Only in a group", "check")
    Row(nil, "idleOpacity", "Opacity out of combat (%)", "slider", "Lower it to let the timeline recede until a fight starts.")
    section = "place"
    Button("Move Timeflow", "Move", "Drag it on screen, then right-click to save. Not available in combat.", function()
        if not R.Timeflow.Move(true) then R.Print("Turn Timeflow on and leave combat to move it.") end
    end)
    Row(nil, "x", "Move left or right", "slider")
    Row(nil, "y", "Move up or down", "slider")
    Row(nil, "unlockMode", "Use EllesmereUI Unlock Mode", "check", "Adds a Timeflow mover to EllesmereUI's Unlock Mode.")
    Button("Restore defaults", "Restore", "Appearance and behavior. Your tracked abilities and position stay.", function()
        R.Interact.Confirm("TWICHUI_TIMEFLOW_RESET", "Restore Timeflow's appearance and behavior?", function()
            C().Reset()
            R.SettingsCenter.Refresh()
        end, { accept = "Restore defaults" })
    end)

    K.Header("Tracked abilities")
    section = "abilities"
    Row(nil, "autoTrack", "Track my cooldowns automatically", "check", "Spells with a cooldown at least as long as below. Switch any one off in the list.")
    Row(nil, "minCooldown", "Shortest cooldown to track (seconds)", "slider")
    Row(nil, "items", "Items on my action bars", "check",
        "Also finds usable items on your bars. Potions added with the button on the Abilities tab work in game; trinkets and bar items are not yet confirmed.")
end

K.Page({
    key = "timeflow", name = "Timeflow", nav = "Timeflow", icon = "timeflow", group = "addons", order = 99,
    description = "See when your tracked abilities will be ready.",
    keywords = "timeflow cooldown timeline timer now rail lanes ready dock charges abilities trinket priest druid effects countdown",
    overview = { label = "Timeflow", tip = "Your cooldowns travelling toward NOW.", status = StatusLabel },
    when = function() return C() ~= nil end,
    build = Build,
})
