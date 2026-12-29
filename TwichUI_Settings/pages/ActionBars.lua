-- The action bars' settings rows (!!!TwichUI/actionbars/Config.lua owns the values). Every row edits one bar at a time,
-- the one Page.bar names, or the shared look ("all"); center/ActionBars.lua presents them and chooses the bar.
local R, K = TwichUI, TwichUI.SettingsKit
local Page = { objects = {}, headings = {}, keys = {}, bar = "bar1" }
R.ActionBarSettings = Page

local function A() return R.ActionBars end
local function Shared() return Page.bar == A().SHARED end
local function Get(key) return A().Get(Page.bar, key) end

local CORNER_NAMES = { TOPLEFT = "Top left", TOP = "Top", TOPRIGHT = "Top right", CENTER = "Middle", BOTTOMLEFT = "Bottom left",
    BOTTOM = "Bottom", BOTTOMRIGHT = "Bottom right" }
local OUTLINES = { bar = "As the bar", OUTLINE = "Outline", THICKOUTLINE = "Thick outline", SHADOW = "Shadow", OUTLINESHADOW = "Outline and shadow", NONE = "None" }
local CHOICES = {
    show = { { "always", "Always" }, { "combat", "In combat" }, { "peace", "Out of combat" }, { "target", "With a target" },
        { "group", "In a group" }, { "never", "Never (keys still work)" } },
    fade = { { "never", "Never" }, { "mouse", "Unless the pointer is on it" }, { "combat", "Out of combat, unless the pointer is on it" },
        { "living", "Living: by where you are" } },
    livingRole = { { "standard", "Standard" }, { "utility", "Utility" }, { "combat", "Combat" } },
    fadeWait = { { "short", "At once" }, { "medium", "After a second" }, { "long", "After three seconds" } },
    fadeSpeed = { { "quick", "Quickly" }, { "soft", "Softly" }, { "slow", "Slowly" } },
    layer = { { "low", "Below most things" }, { "medium", "As usual" }, { "high", "Above most things" } },
    tooltip = { { "always", "Always" }, { "peace", "Out of combat" }, { "never", "Never" } },
    frame = { { "iron", "Dark Iron" }, { "brass", "Antique Brass" }, { "minimal", "Minimal Charcoal" }, { "none", "None" } },
    trimWeight = { { "slim", "Slim" }, { "medium", "Medium" }, { "broad", "Broad" } },
    readyAccent = { { "none", "Just the flash" }, { "flare", "Flare of light" }, { "sparks", "Forge sparks" }, { "mist", "Cooling steam" } },
    plate = { { "none", "None" }, { "panel", "Dark panel" } },
    numbers = { { "game", "As in the game's options" }, { "on", "Shown" }, { "off", "Hidden" } },
    global = { { "soft", "Lighter" }, { "same", "Like any other" }, { "none", "Hidden" } },
    range = { { "button", "The whole icon turns red" }, { "key", "Only the key turns red" } },
    proc = { { "proc", "Native spell alert" }, { "ants", "Running edge" }, { "soft", "Soft halo" }, { "pixel", "Clean outline" }, { "none", "Nothing" } },
    procTint = { { "gold", "Holy gold" }, { "class", "Class color" }, { "color", "Your own color" } },
    procMotion = { { "moving", "Moving" }, { "breathing", "Breathing" }, { "still", "Still" } },
    ready = { { "shimmer", "A band of light" }, { "pulse", "A soft flash" }, { "none", "Nothing" } },
    press = { { "soft", "Gives a little" }, { "strong", "Gives a lot" }, { "none", "Nothing" } },
    hover = { { "soft", "Soft light" }, { "bright", "Bright light" }, { "none", "Nothing" } },
    outline = { { "OUTLINE", "Outline" }, { "THICKOUTLINE", "Thick outline" }, { "SHADOW", "Shadow" }, { "OUTLINESHADOW", "Outline and shadow" }, { "NONE", "None" } },
}

if R.GlowStyles then R.GlowStyles.Append(CHOICES.proc) end

local function Id(key) return "actionBars" .. key:sub(1, 1):upper() .. key:sub(2) end
Page.Id = Id

-- shown(): whether the row means anything with the other settings as they are.
local function Row(object, key, label, tip, heading, shown)
    local spec = A().SETTINGS[key]
    local setting = K.Proxy(Id(key), type(spec.default), label, spec.default, function() return Get(key) end,
        function(value) A().Set(Page.bar, key, value) end)
    -- what "reset" means depends on the bar: the shared look for a bar, the shipped one for the shared look
    function setting:GetDefaultValue() return A().Default(Page.bar, key) end
    local row
    if spec.flag then row = K.Checkbox(setting, tip)
    elseif spec.low then
        local high = (key == "buttons" or key == "perLine") and A().PER_BAR or spec.high
        row = K.Slider(setting, spec.low, high, tip)
    elseif spec.color then row = K.Swatch(setting, tip)
    else
        row = K.Dropdown(setting, function()
            if key == "procSound" or key == "readySound" then
                local now = Get(key)
                local list = { { "none", "No sound" } }
                for _, choice in ipairs(R:SoundChoices(now ~= "none" and now or nil)) do list[#list + 1] = choice end
                return list
            end
            if spec.text then
                local first = spec.default == "bar" and { "bar", "The bar's font" } or { "default", "Quiet Forged (default)" }
                return R.MenuStyle.Fonts.Choices(Get(key), { first })
            end
            if CHOICES[key] then return CHOICES[key] end
            local out = {}
            for i, value in ipairs(spec.values) do
                local other = A().byId[value]
                out[i] = { value, CORNER_NAMES[value] or OUTLINES[value] or other and other.name or "Its own" }
            end
            return out
        end, tip)
    end
    if not row then return end
    if not spec.shared then row:AddShownPredicate(function() return not Shared() end) end
    if shown then row:AddShownPredicate(shown) end
    Page.objects[row.id], Page.headings[row.id], Page.keys[row.id] = object, heading, key
    return row
end

-- Who provides the bars is chosen in Interface ownership; without TwichUI's there is nothing to move or bind.
local function Running() return A().status == "running" end
local function Build()
    K.Header("Action bars", "TwichUI's own action bars, in place of the game's or another addon's. Your spells, items, macros and key bindings stay exactly as they are.")
    Page.move = K.Button("Position", "Open Unlock Mode", function() R.Unlock.Toggle() end,
        "Drag each bar where you want it, with snapping, guides and undo. Needs TwichUI's bars, which you choose in Interface ownership.").id
    local move = K.rowsById and K.rowsById[Page.move]
    if move then move:AddModifyPredicate(function() return Running() end) end
    Page.bind = K.Button("Keys", "Bind keys on the bars", function()
        local ok, why = R.QuickBind.Open()
        if not ok then R.Print(why == "combat" and "keys can't be bound during combat." or "choose TwichUI's action bars in Interface ownership first.") end
    end, "Point at a button and press the key you want there. Nothing is kept until you save. Needs TwichUI's bars, which you choose in Interface ownership.").id
    local bind = K.rowsById and K.rowsById[Page.bind]
    if bind then bind:AddModifyPredicate(Running) end
    Page.adopt = K.Button("EllesmereUI's layout", "Bring it over again", function()
        local D = R.ActionBarAdopt
        R.Interact.Confirm("TWICHUI_ACTION_BARS_ADOPT", "Set TwichUI's bars out as EllesmereUI has them: which bars are on, their places, rows, number of buttons, sizes and when they show?\n\nTheir look, your spells and your keys stay as they are. EllesmereUI's settings are only read.", function()
            local plan = D.Read()
            if not plan then R.Print("EllesmereUI's layout could not be read. Nothing was changed.") return end
            local lost = D.Apply(plan)
            if #lost > 0 then R.Print("EllesmereUI's layout is in place, but it doesn't say where these go, so they stayed put: %s.", table.concat(lost, ", ")) end
            R.SettingsCenter.Refresh()
        end, { accept = "Bring it over", combat = true })
    end, "Reads the layout of the EllesmereUI profile you use now. EllesmereUI's Action Bars can stay off.").id
    local adopt = K.rowsById and K.rowsById[Page.adopt]
    if adopt then adopt:AddShownPredicate(function() return R.ActionBarAdopt ~= nil and R.ActionBarAdopt.Available() end) end
    Page.reset = K.Button("Look and shape", "Reset every bar", function()
        R.Interact.Confirm("TWICHUI_ACTION_BARS_RESET", "Put the look and shape of every TwichUI action bar back to how it shipped? Your spells, keys and the places of the bars stay.",
            function() A().Reset() R.SettingsCenter.Refresh() end, { accept = "Reset the bars" })
    end, "Puts every bar's look and shape back to how it shipped. Places and keys stay.").id

    K.Header("The bar")
    Row("whole", "size", "Button size", nil, "Shape")
    Row("whole", "spacing", "Space between buttons", nil, "Shape")
    Row("whole", "buttons", "Number of buttons", "How many of the bar's slots are shown. The others keep what is on them.", "Shape")
    Row("whole", "perLine", "Buttons in a row", "1 makes the bar stand upright.", "Shape")
    Row("whole", "growUp", "Next row goes above", nil, "Shape", function() return Get("perLine") < Get("buttons") end)
    Row("whole", "growLeft", "First button on the right", nil, "Shape")
    Row("whole", "show", "On screen", "The game itself shows and hides the bar, so this works in a fight. A bar that is away takes no clicks; its keys keep working.", "When it shows")
    Row("whole", "empties", "Show empty slots", "Off, an empty slot also lets clicks through to the world. It comes back while you carry a spell or item.", "When it shows")
    Row("whole", "tooltip", "Tooltips", nil, "When it shows")
    Row("whole", "opacity", "Opacity (%)", nil, "When it shows")
    Row("whole", "fade", "Dim it", "A dimmed bar comes back when the pointer reaches it. Its keys always work.", "When it shows")
    Row("whole", "restOpacity", "Opacity while dimmed (%)", "0 makes it invisible until it is needed.", "When it shows",
        function() return Get("fade") == "mouse" or Get("fade") == "combat" end)
    Row("whole", "livingRole", "Living role", "Utility bars ease back in combat and instances. Combat bars ease back out of combat. Point at either bar or pick up an action to bring it forward.", "When it shows",
        function() return Get("fade") == "living" end)
    Row("whole", "quietOpacity", "Quiet opacity (%)", "The opacity of a living bar at its quietest. Utility and combat roles keep a visible minimum.", "When it shows",
        function() return Get("fade") == "living" end)
    Row("whole", "fadeWait", "Waits before dimming", nil, "When it shows", function() return Get("fade") ~= "never" end)
    Row("whole", "fadeSpeed", "How fast it dims", nil, "When it shows", function() return Get("fade") ~= "never" end)
    local function First() return Page.bar == "bar1" end
    local turned = "The bar shows that bar's actions meanwhile, in a fight too. A key you bound together with this one still does its own thing."
    Row("whole", "turnShift", "While Shift is held", turned, "Another bar's actions", First)
    Row("whole", "turnCtrl", "While Ctrl is held", turned, "Another bar's actions", First)
    Row("whole", "turnAlt", "While Alt is held", turned, "Another bar's actions", First)
    Row("whole", "turnFriend", "With a friendly target", "For healing on the same keys as harm.", "Another bar's actions", First)
    Row("whole", "layer", "Layer", "Where the bar lies when something else is in the same place.", "Overlap")
    Row("whole", "font", "Font", "Used for keys, counts, names and cooldown numbers of TwichUI's own.", "Text")
    Row("whole", "outline", "Outline or shadow", "For keys, counts, macro names and TwichUI's own cooldown numbers.", "Text")

    K.Header("Behind the bar")
    Row("background", "plate", "Behind the bar")
    local function Plate() return Get("plate") ~= "none" end
    Row("background", "platePadding", "Room around the buttons", nil, nil, Plate)
    Row("background", "plateOpacity", "Panel opacity (%)", nil, nil, Plate)

    K.Header("Buttons")
    Row("icon", "frame", "Button trim")
    Row("icon", "trimWeight", "Border thickness", nil, nil, function() return Get("frame") ~= "none" end)
    Row("icon", "quality", "Item quality line", "A thin line in the color of an uncommon or better item.")
    Row("icon", "zoom", "Cut the icon's edge (%)", "Icons have a rim of their own; a little is cut away so only TwichUI's shows.")
    Row("icon", "range", "Out of range")

    Row("icon", "hover", "Under the pointer")
    Row("icon", "light", "Glowing border", "The button's own trim warms from bronze to champagne under the pointer, on a press and when a cooldown ends, and turns muted blue while the button is checked.")
    Row("icon", "cooldownLight", "Cold on cooldown", "The border goes cold while a spell is on cooldown, warms over the last seconds and flashes when it is ready. The global cooldown is ignored.", nil, function() return Get("frame") ~= "none" end)
    Row("icon", "readyAccent", "Ready accent", "Something extra around a button as its cooldown ends. Follows the experience preset and reduced motion; the Competitive preset shows none that moves.")
    Row("icon", "press", "When pressed", "Only the picture moves, by key or mouse. The button's size and place never change.")

    K.Header("Procs")
    local function Proc() return Get("proc") ~= "none" end
    local function ProcColor() return Proc() and (not R.GlowStyles or R.GlowStyles.UsesColor(Get("proc"))) end
    local function ProcHalo() return R.GlowStyles and R.GlowStyles.ByID[Get("proc")] ~= nil end
    local function ProcTrail() return R.GlowStyles and Get("proc") == R.GlowStyles.METAL and Get("procMotion") == "moving" end
    Row("proc", "proc", "A proc shows as", "When the game lights up a spell. A Reminder or an Action Bar Glow of yours on the same button shows in its place, so you never see two.", "Procs")
    Row("proc", "procTint", "Color", nil, "Procs", ProcColor)
    Row("proc", "procColor", "Your color", nil, "Procs", function() return ProcColor() and Get("procTint") == "color" end)
    Row("proc", "procMotion", "Motion", "TwichUI's reduced motion setting always wins.", "Procs", Proc)
    Row("proc", "procSpeed", "Speed (%)", nil, "Procs", function() return Proc() and Get("procMotion") ~= "still" end)
    Row("proc", "procSize", "Size (%)", "For Living Highlights, this adjusts the halo only. The metal follows Button trim.", "Procs", Proc)
    Row("proc", "procOpacity", "Strength (%)", nil, "Procs", Proc)
    Row("proc", "procHalo", "Halo strength (%)", "Light outside the socket.", "Procs", ProcHalo)
    Row("proc", "procTrail", "Trail intensity (%)", "The wake behind Illuminated Metal's moving ribbon.", "Procs", ProcTrail)
    Row("proc", "procThickness", "Thickness", nil, "Procs", function() return Get("proc") == "pixel" end)
    Row("proc", "procSound", "Sound", "Once for each proc, and never more than once in a second and a half.", "Procs")

    K.Header("Cooldowns")
    Row("cooldown", "swipe", "Darkness (%)")
    Row("cooldown", "numbers", "Numbers", "Seconds counted down on the button.")
    Row("cooldown", "numbersSize", "Number size (%)", nil, nil, function() return Get("numbers") ~= "off" end)
    Row("cooldown", "ready", "When it ends", "The global cooldown never does this.")
    Row("cooldown", "readySound", "Sound", "Never more than once a second.")
    Row("cooldown", "readyCharge", "Also when a charge returns", nil, nil, function() return Get("ready") ~= "none" end)
    Row("cooldown", "global", "Global cooldown", "The short pause after every spell. Lighter, it is never mistaken for a spell's own cooldown.")
    Row("cooldown", "edge", "Bright edge", "A line that runs with the cooldown.")
    Row("cooldown", "reverse", "Fill instead of clear", "The dark part grows until the spell is ready.")

    K.Header("Labels")
    for _, label in ipairs({ { "key", "Key" }, { "count", "Count" }, { "name", "Macro name" } }) do
        local object, name = label[1], label[2]
        local function On() return Get(object .. "Show") end
        Row(object, object .. "Show", "Show the " .. name:lower())
        Row(object, object .. "Size", name .. " size (%)", nil, nil, On)
        Row(object, object .. "Color", name .. " color", nil, nil, On)
        Row(object, object .. "Corner", name .. " place", nil, nil, On)
        Row(object, object .. "X", name .. " right or left", nil, nil, On)
        Row(object, object .. "Y", name .. " up or down", nil, nil, On)
        Row(object, object .. "Font", name .. " font", nil, nil, On)
        Row(object, object .. "Outline", name .. " outline or shadow", nil, nil, On)
    end
end

K.Page({
    key = "actionBars", name = "Action Bars", nav = "Action Bars", icon = "actionBars", group = "interface", order = 7,
    description = "TwichUI's own action bars: which ones, where and how they look.",
    keywords = "effects proc glow shimmer press sound action bars bar buttons stance pet extra page hide fade mouseover combat size spacing rows keybind hotkey count macro cooldown border frame ellesmere bartender",
    overview = { label = "Action Bars", tip = "TwichUI's own action bars, with your spells and keys as they are." },
    when = function() return R.ActionBars ~= nil end,
    build = Build,
})
