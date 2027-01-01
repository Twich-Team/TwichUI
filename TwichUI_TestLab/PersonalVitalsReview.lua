-- One capture of the Personal Vitals settings work: a timed pass without screenshots, then the Interface cards, the
-- editor's selections, examples, menus, edits, undo, hidden parts and Behavior view, and sheets of the renderer. The player's own vitals settings are put back afterwards.
local R = TwichUI
local TL = R.TestLab
local Live = TL.Live
local Review = {}
TL.PersonalVitalsReview = Review

local SUITE = "personal-vitals-settings"
local capturing

local function Id(key) return "personalVitals" .. key:sub(1, 1):upper() .. key:sub(2) end

local function Copy(value)
    if type(value) ~= "table" then return value end
    local out = {}
    for k, v in pairs(value) do out[k] = Copy(v) end
    return out
end

-- The first visible button under a frame that carries this label: with art, a directory card; without, a sidebar row.
-- Never start higher than the Settings window: UIParent's children include forbidden frames.
local function Find(frame, label, card)
    if not frame or (frame.IsForbidden and frame:IsForbidden()) then return end
    if frame.GetScript and frame.Click and frame:IsVisible() and (frame.art ~= nil) == card then
        for _, region in ipairs({ frame:GetRegions() }) do
            if region.GetText and region:GetText() == label then return frame end
        end
    end
    for _, child in ipairs({ frame:GetChildren() }) do
        local found = Find(child, label, card)
        if found then return found end
    end
end

-- The poses, in groups that each stay inside a case budget. kind sorts the timings; check says what must be true of
-- the screen before it counts: a picture of the wrong selection fails.
local function Poses(S)
    local groups = { {}, {}, {}, {} }
    local group = groups[1]
    local function Pose(kind, name, prepare, check) group[#group + 1] = { kind = kind, name = name, prepare = prepare, check = check } end
    local function State(state, ...) return S.ReviewState(state, ...) end
    local function Config() return R.PersonalVitals.Config end
    local function Open() if S.Selected() ~= "personalVitals" or not S.IsShown() then S.Open("personalVitals") end end
    local function Heading(name) return function() return State("heading", name) end end
    local function On(page) return function() return S.Selected() == page end end

    Pose("open", "open-cold", function()
        if not R.SettingsCenter.IsShown() then S.Open("personalVitals") end
    end, function() return On("personalVitals")() and State("vitalsIs", "idle") end)
    Pose("open", "interface-cards", function() S.Open("category:interface"); S.ScrollToTop() end)
    Pose("open", "interface-cards-end", function() S.ScrollToBottom() end)
    Pose("menu", "card-hover", function()
        S.ScrollToTop()
        local card = Find(S.Frame(), "Personal Vitals", true)
        local enter = card and card:GetScript("OnEnter")
        if enter then enter(card) end
        return enter ~= nil
    end)
    Pose("open", "opened-from-card", function()
        S.Open("category:interface"); S.ScrollToTop()
        local card = Find(S.Frame(), "Personal Vitals", true)
        if card then card:Click() end
        return card ~= nil
    end, On("personalVitals"))
    Pose("open", "opened-from-sidebar", function()
        S.Open("category:interface")
        local row = Find(S.Frame(), "Personal Vitals", false)
        if row then row:Click() end
        return row ~= nil
    end, On("personalVitals"))
    Pose("open", "repeat-open", function() S.Close(); S.Open("personalVitals") end,
        function() return State("vitalsIs", "idle") end)
    Pose("draw", "fit-view", function() Open(); State("vitalsScene", "idle"); return State("fit") end)
    Pose("draw", "actual-size", function() Open(); State("vitalsScene", "idle"); State("actualSize") end)
    Pose("select", "select-whole", function() S.Close(); S.Open("personalVitals"); State("selectWhole") end, Heading("Whole design"))
    local parts = { { "health", "Health" }, { "power", "Power" }, { "values", "Values" }, { "class", "Class emblem" },
        { "ward", "Wardglass" }, { "cast", "Cast bar" } }
    for _, part in ipairs(parts) do   -- as "Select part" does, from the resting sample
        Pose("select", "menu-select-" .. part[1], function()
            Open(); State("vitalsScene", "idle"); State("selectObject", part[1])
        end, Heading(part[2]))
    end
    for _, hit in ipairs({ { "health", "health", "Health" }, { "cast", "cast", "Cast bar" } }) do
        Pose("select", "preview-select-" .. hit[2], function()   -- as a click on the preview does
            Open(); State("vitalsScene", "casting"); State("selectPart", hit[1])
        end, Heading(hit[3]))
    end
    for _, offer in ipairs({ { "cast", "Cast bar", "casting" }, { "ward", "Wardglass", "shield" } }) do
        Pose("scene", "offered-" .. offer[1] .. "-example", function()
            Open(); State("vitalsScene", "idle"); State("selectObject", offer[1])
            return State("offer")
        end, function() return State("vitalsIs", offer[3]) and State("heading", offer[2]) end)
    end

    group = groups[2]
    for _, key in ipairs({ "idle", "partial", "critical", "incoming", "shield", "casting", "channel", "interrupted" }) do
        Pose("scene", "example-" .. key, function() Open(); State("canvas"); State("vitalsScene", key) end,
            function() return State("vitalsIs", key) end)
    end
    Pose("menu", "class-menu", function() Open(); State("openSample", "class") end)
    for _, class in ipairs({ "WARRIOR", "ROGUE" }) do
        Pose("class", "class-" .. class:lower(), function()
            Open(); State("vitalsScene", "idle"); State("vitalsClass", class)
        end)
    end
    Pose("menu", "palette-menu", function() Open(); State("selectWhole"); return State("openField", Id("palette")) end)
    Pose("menu", "material-menu", function()
        Open(); State("selectObject", "health"); return State("openField", Id("healthMaterial"))
    end)
    Pose("menu", "parts-menu", function() Open(); State("canvas"); return State("openParts") end)

    group = groups[3]
    Pose("write", "customized", function()
        S.Close(); S.Open("personalVitals"); State("vitalsScene", "shield"); State("selectWhole")
        State("write", Id("palette"), "theme")
        State("write", Id("width"), 400)
        State("selectObject", "values")
        State("write", Id("fontSize"), 16)
    end, function()
        return Config().Get("palette") == "theme" and Config().Get("width") == 400 and Config().Get("fontSize") == 16
            and State("heading", "Values")
    end)
    Pose("write", "undone", function() State("undo"); State("undo"); State("undo") end, function()
        return Config().Get("palette") == "heartforge" and Config().Get("width") == 344 and Config().Get("fontSize") == 13
    end)
    Pose("write", "redone", function() State("redo"); State("redo"); State("redo") end, function()
        return Config().Get("width") == 400 and Config().Get("fontSize") == 16
    end)
    Pose("open", "reopened", function() S.Close(); S.Open("personalVitals") end, function()
        return Config().Get("width") == 400 and State("vitalsIs", "idle")
    end)
    Pose("write", "hidden-values", function()
        Open(); State("selectObject", "health"); State("write", Id("healthText"), "none")
        State("selectObject", "power"); State("write", Id("powerText"), "none")
        State("selectObject", "values")
    end, Heading("Values"))
    Pose("write", "hidden-cast", function()
        Open(); State("vitalsScene", "casting"); State("selectObject", "cast"); State("write", Id("showCast"), false)
    end, Heading("Cast bar"))
    Pose("select", "hidden-cast-selected", function() Open(); State("canvas"); State("selectObject", "cast") end,
        function() return State("heading", "Cast bar") and Config().Get("showCast") == false end)
    Pose("write", "reset", function() Config().Reset(); S.Refresh(); State("selectWhole") end, function()
        return Config().Get("width") == 344 and Config().Get("showCast") == true and Config().Get("healthText") == "value"
    end)
    Pose("draw", "behaviour", function() Open(); State("vitalsScene", "channel"); return State("behaviour") end)
    Pose("draw", "design-again", function() State("canvas") end, function() return State("vitalsIs", "channel") end)
    -- Text colors and inheritance, each readout's own panel, and the feedback choices.
    group = groups[4]
    local IVORY, BLUE, AMBER, WHITE = "FFF2E8CF", "FFA9D2FF", "FFFFB347", "FFFFFFFF"
    local inks = R.DesignTheme.New()
    local function Ink(text) return R.PersonalVitals.Style(inks).text[text].color end
    local function Is(text, hex)
        local c = Ink(text)
        local r, g, b = R.PersonalVitals.RGBA(hex)
        return c ~= nil and math.abs(c[1] - r) + math.abs(c[2] - g) + math.abs(c[3] - b) < .01
    end
    local function Casting() Open(); State("canvas"); State("vitalsScene", "casting") end
    Pose("write", "text-all-ivory", function()
        Config().Reset(); S.Close(); S.Open("personalVitals"); State("vitalsScene", "casting")
        State("selectObject", "values"); State("write", Id("textColor"), IVORY)
    end, function() return Is("health", IVORY) and Is("timer", IVORY) and State("heading", "Values") end)
    local readouts = { { "health", "Health numbers", "casting" }, { "power", "Power numbers", "casting" },
        { "absorb", "Shield total", "shield" }, { "spell", "Spell name", "casting" }, { "timer", "Cast timer", "casting" } }
    for _, readout in ipairs(readouts) do   -- as a click on the words in the preview does
        Pose("select", "text-click-" .. readout[1], function()
            Open(); State("canvas"); State("vitalsScene", readout[3]); State("selectPart", "text:" .. readout[1])
        end, Heading(readout[2]))
    end
    Pose("write", "text-own-colors", function()
        Casting(); State("selectObject", "text:power"); State("write", Id("powerInk"), BLUE)
        State("selectObject", "text:timer"); State("write", Id("timerInk"), AMBER)
    end, function() return Is("power", BLUE) and Is("timer", AMBER) and Is("health", IVORY) end)
    Pose("write", "text-shared-white", function()
        Casting(); State("selectObject", "values"); State("write", Id("textColor"), WHITE)
    end, function() return Is("health", WHITE) and Is("spell", WHITE) and Is("power", BLUE) and Is("timer", AMBER) end)
    Pose("draw", "text-custom-actual-size", function() Casting(); State("actualSize") end)
    Pose("menu", "text-selector", function()
        Open(); State("canvas"); State("selectObject", "text:health")
        return State("openSubject")
    end, Heading("Health numbers"))
    Pose("menu", "text-color-picker", function()
        Casting(); State("selectObject", "text:power"); return State("openPicker", Id("powerInk"))
    end, Heading("Power numbers"))
    Pose("draw", "text-color-picker-closed", function() Casting(); State("selectObject", "text:power") end,
        Heading("Power numbers"))
    Pose("write", "text-inherit-again", function()
        Casting(); State("selectObject", "text:power"); Config().Set("powerInk", ""); S.Refresh()
    end, function() return Is("power", WHITE) and Is("timer", AMBER) end)
    Pose("write", "feedback-custom", function()
        Open(); State("canvas"); State("vitalsScene", "shield"); State("selectObject", "health")
        State("write", Id("healColor"), "FF7FC8FF"); State("write", Id("healOpacity"), 100)
        State("selectObject", "text:absorb"); State("write", Id("absorbSize"), 14)
        State("selectObject", "ward"); State("write", Id("wardOpacity"), 150); State("write", Id("wardFilled"), 100)
    end, function() return Config().Get("healOpacity") == 100 and Config().Get("absorbSize") == 14 end)
    Pose("write", "cast-own-opacity", function()
        Casting(); State("selectObject", "cast"); State("write", Id("castOwnOpacity"), true)
        State("write", Id("castOpacity"), 60); State("write", Id("castTip"), "off")
    end, function() return Config().Get("castOpacity") == 60 and Config().Get("castTip") == "off" end)
    Pose("write", "text-reload-kept", function() S.Close(); S.Open("personalVitals"); State("vitalsScene", "casting") end,
        function() return Is("health", WHITE) and Is("timer", AMBER) end)
    Pose("write", "text-global-reset", function() Config().Reset(); S.Refresh(); State("selectWhole") end, function()
        return Config().Get("textColor") == "" and Config().Get("timerInk") == "" and Config().Get("castTip") == "subtle"
    end)
    return groups
end

---------------------------------------------------------------------------
-- Review sheets: the shipped renderer with made-up amounts, side by side
---------------------------------------------------------------------------
local sheets, theme = {}, nil

local function Sheet(name, width, height, build)
    if not sheets[name] then
        theme = theme or R.DesignTheme.New()
        local panel = R.DesignComponents.Panel(theme, UIParent, true)
        panel:SetSize(width, height)
        panel:SetPoint("CENTER")
        panel:SetFrameStrata("DIALOG")
        build(panel, function(text, x, y)
            local label = R.DesignComponents.Text(theme, panel, "supporting", text)
            label:SetPoint("TOPLEFT", x, -y)
        end)
        sheets[name] = panel
    end
    for other, panel in pairs(sheets) do panel:SetShown(other == name) end
    return sheets[name]
end

local function Instrument(panel, x, y, values, extra)
    local V = R.PersonalVitals
    local style = V.Style(theme)
    style.class = "PRIEST"
    for k, v in pairs(extra or {}) do style[k] = v end
    local view = V.Renderer.Vitals(panel, theme)
    view:SetPoint("TOPLEFT", x, -y)
    view:Apply(style)
    local health, absorb = values.health * 50, (values.absorb or 0) * 50
    view:Update({ health = health, healthMax = 5000, power = 2275, powerMax = 3500, incoming = values.incoming,
        absorb = absorb,
        healthText = V.Format(health, 5000, "value", values.short) .. "  " .. V.Format(health, 5000, "percent"),
        powerText = V.Format(2275, 3500, "value", values.short),
        absorbText = absorb > 0 and style.showAbsorbTotal and (absorb .. " absorb") or "" })
end

local function Endpoints()
    return Sheet("endpoints", 760, 540, function(panel, Label)
        Label("No shield", 20, 12)
        Label("30% absorb", 390, 12)
        for i, pct in ipairs({ 0, 1, 50, 99, 99.5, 100 }) do
            local y = 34 + (i - 1) * 82
            Label(pct .. "% health", 20, y)
            Instrument(panel, 20, y + 20, { health = pct, short = true })
            Instrument(panel, 390, y + 20, { health = pct, short = true, absorb = 30 })
        end
    end)
end

local function Wardglass()
    return Sheet("wardglass", 760, 620, function(panel, Label)
        local rows = { { 0 }, { 10 }, { 130 }, { 0, 750 }, { 10, 750 }, { 130, 750 } }
        for i, row in ipairs(rows) do
            local y = 10 + (i - 1) * 84
            local words = row[1] .. "% absorb" .. (row[2] and " + heal" or "")
            Label("70% health, " .. words, 20, y)
            Label("100% health, " .. words, 390, y)
            Instrument(panel, 20, y + 22, { health = 70, absorb = row[1], incoming = row[2] })
            Instrument(panel, 390, y + 22, { health = 100, absorb = row[1], incoming = row[2] })
        end
        local y = 10 + #rows * 84
        Label("130% absorb, total hidden", 20, y)
        Label("130% absorb, a health color of your own", 390, y)
        Instrument(panel, 20, y + 22, { health = 70, absorb = 130 }, { showAbsorbTotal = false })
        local colors = R.PersonalVitals.Style(theme).colors
        colors.health = { .55, .28, .62 }
        Instrument(panel, 390, y + 22, { health = 70, absorb = 130 }, { colors = colors })
    end)
end

local CASTS = { { "Smite", 20 }, { "Greater Heal", 50 }, { "Greater Heal", 62 }, { "Greater Heal", 82 },
    { "Greater Heal", 92 }, { "Greater Blessing of Sanctuary", 50 }, { "Mind Flay", 38 }, { "Interrupted", 46, true },
    { "Greater Heal", 54, false, true } }

local function Casts(name, enlarged)
    local panel = Sheet(name, 560, 40 + #CASTS * 40, function(panel, Label)
        local V = R.PersonalVitals
        Label("212 wide (narrowest)", 40, 10)
        Label("256 wide", 300, 10)
        for column, width in ipairs({ 212, 256 }) do
            for i, fixture in ipairs(CASTS) do
                local style = V.Style(theme)
                style.castWidth, style.showCastIcon = width, fixture[4] == true
                local view = V.Renderer.Cast(panel, theme)
                view:SetPoint("TOPLEFT", column == 1 and 40 or 300, -(8 + i * 38))
                view:Apply(style)
                view:Update({ progress = fixture[2], name = fixture[1], seconds = "1.1 s", interrupted = fixture[3],
                    icon = [[Interface\Icons\Spell_Holy_GreaterHeal]] })
            end
        end
    end)
    -- the game's own size, and about the size the editor fits it to
    local room = math.min((UIParent:GetHeight() - 60) / panel:GetHeight(), (UIParent:GetWidth() - 60) / panel:GetWidth())
    panel:SetScale(enlarged and math.min(1.96, room) or 1)
    return panel
end

-- The Personal Vitals icon through the shared registry, at the sizes the window draws it.
local ICON_SIZES = { 64, 32, 26 }
local function Icon()
    local panel = Sheet("icon", 300, 110, function(panel, Label)
        local textures = {}
        for i, size in ipairs(ICON_SIZES) do
            Label(size .. " units", 20 + (i - 1) * 100, 10)
            local texture = panel:CreateTexture(nil, "ARTWORK")
            texture:SetSize(size, size)
            texture:SetPoint("TOPLEFT", 20 + (i - 1) * 100, -32)
            textures[i] = texture
        end
        panel.textures = textures
    end)
    panel.drawn = {}
    for i, size in ipairs(ICON_SIZES) do panel.drawn[i] = R.Icons.Apply(panel.textures[i], "personalVitals", size) end
    return panel
end

local SHEETS = { { "icon-registry", Icon }, { "health-endpoints", Endpoints }, { "wardglass", Wardglass },
    { "cast-actual-size", function() return Casts("cast-actual", false) end },
    { "cast-enlarged", function() return Casts("cast-enlarged", true) end } }

local function HideSheets() for _, panel in pairs(sheets) do panel:Hide() end end

---------------------------------------------------------------------------
-- The run: the same poses once without screenshots, for timing, then again with them
---------------------------------------------------------------------------
local number, first, cold, peak = 0, nil, false, 0
local timings = {}
local meter = CreateFrame("Frame")
meter:Hide()
meter:SetScript("OnUpdate", function(_, elapsed) peak = math.max(peak, elapsed * 1000) end)

local function Note(key, value)
    local list = timings[key] or {}
    list[#list + 1] = value
    timings[key] = list
end

local function Prepare(t, pose, pass)
    peak = 0
    -- the canvas keeps its zoom while Settings is loaded, so a pose at actual size would pass it to all the later ones
    if R.SettingsCenter then R.SettingsCenter.ReviewState("fit") end
    local before = debugprofilestop()
    local ran, done = pcall(pose.prepare)
    local took = debugprofilestop() - before
    if not ran then t:Fact("error." .. pose.name, tostring(done)) end
    t:Wait(.25)
    local good = ran and done ~= false and (not pose.check or pose.check() == true)
    t:Check(good, "screen shows what it should: " .. pose.name)
    local kind = pose.name == "open-cold" and (cold and "cold-open" or "warm-open") or pose.kind
    Note(pass .. "." .. kind .. ".lua", took)
    t:Fact(pass .. ".lua.ms." .. pose.name, ("%.1f"):format(took))
    return good, kind
end

local function Summaries(t)
    local keys = {}
    for key in pairs(timings) do keys[#keys + 1] = key end
    table.sort(keys)
    for _, key in ipairs(keys) do
        local list = timings[key]
        table.sort(list)
        t:Fact("summary." .. key, ("median=%.1f max=%.1f n=%d"):format(list[math.ceil(#list / 2)], list[#list], #list))
    end
end

local function Memory()
    if not (UpdateAddOnMemoryUsage and GetAddOnMemoryUsage) then return end
    UpdateAddOnMemoryUsage()
    return GetAddOnMemoryUsage("!!!TwichUI") + GetAddOnMemoryUsage("TwichUI_Settings")
end

local function Timing(t)
    local S, V = R.SettingsCenter, R.PersonalVitals
    V.Config.Reset()
    meter:Show()
    for _, poses in ipairs(Poses(S)) do
        for _, pose in ipairs(poses) do
            local _, kind = Prepare(t, pose, "timing")
            Note("timing." .. kind .. ".frame", peak)
            local before = debugprofilestop()
            S.Refresh()
            Note("timing.redraw.lua", debugprofilestop() - before)
            if pose.name == "open-cold" then first = V.Renderer.created end
        end
    end
    meter:Hide()
    t:Fact("renderer.created.first", first or 0)
    t:Fact("renderer.created.after-timing", V.Renderer.created)
    t:Check(first == V.Renderer.created, "the same renderer served every pose")
    -- nothing should go on working once the window is closed
    S.Close()
    local before = Memory()
    t:Wait(3)
    local after = Memory()
    if before and after then t:Fact("closed.memory.kb.in.3s", ("%.1f"):format(after - before)) end
    if C_AddOnProfiler and Enum and Enum.AddOnProfilerMetric then
        local ok, average = pcall(C_AddOnProfiler.GetAddOnMetric, "TwichUI_Settings", Enum.AddOnProfilerMetric.RecentAverageTime)
        if ok and average then t:Fact("closed.settings.recent-average.ms", ("%.3f"):format(average)) end
    end
end

local function Screens(t, group)
    local S, V = R.SettingsCenter, R.PersonalVitals
    V.Config.Reset()
    if S.IsShown() then S.Close() end
    meter:Show()
    for _, pose in ipairs(Poses(S)[group]) do
        local _, kind = Prepare(t, pose, "capture")
        number = number + 1
        local shot = Live.Capture(t, number, pose.name, nil, function() return S.IsShown() and not InCombatLockdown() end,
            true, nil, ("pose.%02d"):format(number))
        Note("capture." .. kind .. ".frame", peak)
        if shot == false then break end
    end
    meter:Hide()
end

local function ReviewSheets(t)
    local S = R.SettingsCenter
    if S.IsShown() then S.Close() end
    for _, sheet in ipairs(SHEETS) do
        local panel = sheet[2]()
        if sheet[1] == "icon-registry" then
            for i, size in ipairs(ICON_SIZES) do
                t:Check(panel.drawn[i] == "personalVitals", "icon drawn without fallback at " .. size)
                t:Fact("icon.path." .. size, R.Icons.Path("personalVitals", size))
            end
        end
        number = number + 1
        t:Wait(.25)
        if Live.Capture(t, number, sheet[1], nil, function() return panel:IsVisible() and not InCombatLockdown() end,
            true, nil, ("pose.%02d"):format(number)) == false then break end
    end
    HideSheets()
    Summaries(t)
    Live.Diagnostics(t)
end

local function Run(t, step)
    if capturing ~= SUITE then t:Skip("Start with /tui dev heartforge review capture vitals.") end
    if step == 1 then
        local width, height = GetPhysicalScreenSize()
        t:Fact("physical.width", width)
        t:Fact("physical.height", height)
        t:Fact("ui.scale", UIParent:GetEffectiveScale())
        t:Fact("cold.open", cold and "yes" or "no: Settings had been opened since the last reload")
        if cold then
            local before = debugprofilestop()
            R:OpenSettings("personalVitals")
            Note("cold.load-and-open.lua", debugprofilestop() - before)
        end
        Timing(t)
    elseif step == 6 then ReviewSheets(t)
    else Screens(t, step - 1) end
end

local function Start()
    if TL.Runner.Active() then return false end
    cold = R.SettingsCenter == nil
    if not cold and R.SettingsCenter.IsShown() then R.SettingsCenter.Close() end
    if not Live.Begin("PERSONAL VITALS") then return false end
    capturing, number, first, timings = SUITE, 0, nil, {}
    local kept = Copy(TwichUIDB.ui.personalVitals)
    -- runs however the capture ends, so the player's own settings always go back
    local function Done(summary)
        capturing = nil
        meter:Hide()
        HideSheets()
        TwichUIDB.ui.personalVitals = kept
        R.PersonalVitals.Config.Notify()
        if R.SettingsCenter then R.SettingsCenter.Close() end
        local result = Live.End()
        if summary then Live.Finish(summary, result) end
    end
    local ok = TL.Runner.Start(TL.Select({ [SUITE] = true }), { cats = { SUITE }, onDone = Done })
    if not ok then Done() end
    return ok
end

function Review.Capture()
    if not Live.Request(Start) then R.Print("Personal Vitals capture needs an idle Test Lab outside combat.") end
end

TL.Category { id = SUITE, label = "Personal Vitals settings", optin = true }
for step, name in ipairs({ "timing", "selection", "examples", "edits", "text", "sheets" }) do
    TL.Case { id = SUITE .. "." .. step .. "." .. name, cat = SUITE, class = "owned", budget = 60,
        run = function(t) Run(t, step) end }
end
Review.Poses, Review.Sheets = Poses, SHEETS   -- for the simulator, which draws them without capturing
