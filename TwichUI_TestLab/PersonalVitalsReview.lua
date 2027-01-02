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
    local function View() return S.ReviewValue("view") or {} end

    Pose("open", "open-cold", function()
        if not R.SettingsCenter.IsShown() then S.Open("personalVitals") end
    end, function()
        local v = View()
        return On("personalVitals")() and State("vitalsIs", "idle") and v.tabs and v.mode == "design" and v.zoom > 1.2
    end)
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
    Pose("draw", "fit-view", function() Open(); State("vitalsScene", "idle"); return State("fit") end,
        function()
            local v = View()
            return v.zoom > 1.2 and v.fitted and v.percent == math.floor(v.zoom * 100 + .5) .. "%"
        end)
    Pose("draw", "actual-size", function() Open(); State("vitalsScene", "idle"); return State("actualSize") end, function()
        local v, vitals = View(), S.ReviewValue("vitalsSample")
        if not vitals then return false end
        -- as wide on screen as the frame would be in game
        local drawn, game = vitals:GetWidth() * vitals:GetEffectiveScale(), Config().Get("width") * UIParent:GetEffectiveScale()
        return math.abs(v.zoom - 1) < .01 and math.abs(drawn - game) < 1 and v.percent == "100%" and not v.fitted
    end)
    Pose("select", "select-whole", function() S.Close(); S.Open("personalVitals"); State("selectWhole") end, Heading("Whole design"))
    local parts = { { "health", "Health" }, { "power", "Power" }, { "values", "Values" }, { "class", "Class emblem" },
        { "ward", "Wardglass" }, { "cast", "Cast bar" } }
    for _, part in ipairs(parts) do   -- as "Select part" does, from the resting sample
        Pose("select", "menu-select-" .. part[1], function()
            Open(); State("vitalsScene", "idle"); State("selectObject", part[1])
        end, Heading(part[2]))
    end
    Pose("select", "cast-inspector-end", function()
        Open(); State("vitalsScene", "casting"); State("selectObject", "cast"); return State("scrollInspector", 1)
    end, Heading("Cast bar"))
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
    Pose("draw", "behaviour", function()
        Open(); State("vitalsScene", "channel"); State("vitalsClass", "ROGUE"); return State("behaviour")
    end, function()
        local v = View()
        return v.tabs and v.mode == "behaviour" and not v.design and v.rows == 2 and not v.scenario and v.samples == 0
            and not v.actual
    end)
    Pose("draw", "design-again", function() State("canvas") end, function()
        local v = View()
        local scene, class = S.ReviewValue("vitalsState")
        return v.mode == "design" and v.design and v.scenario and v.samples == 1 and v.actual
            and State("vitalsIs", "channel") and class == "ROGUE"
    end)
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
        Casting(); State("selectObject", "text:power")
        return State("click", R.PersonalVitalsSettings.clear.powerInk)
    end, function() return Is("power", WHITE) and Is("timer", AMBER) end)
    Pose("write", "text-pinned-same-color", function()
        Casting(); State("selectObject", "text:health"); State("write", Id("healthInk"), WHITE)
        State("selectObject", "values"); State("write", Id("textColor"), IVORY)
    end, function() return Is("health", WHITE) and Is("spell", IVORY) and Is("timer", AMBER) end)
    Pose("write", "feedback-custom", function()
        Open(); State("canvas"); State("vitalsScene", "shield"); State("selectObject", "health")
        State("write", Id("healColor"), "FF7FC8FF"); State("write", Id("healOpacity"), 100)
        State("selectObject", "text:absorb"); State("write", Id("absorbSize"), 14)
        State("selectObject", "ward"); State("write", Id("wardOpacity"), 150); State("write", Id("wardFilled"), 100)
    end, function() return Config().Get("healOpacity") == 100 and Config().Get("absorbSize") == 14 end)
    Pose("write", "cast-own-opacity", function()
        Casting(); State("selectObject", "cast"); State("write", Id("castOwnOpacity"), true)
        State("write", Id("castOpacity"), 60); State("write", Id("castTip"), "subtle")
    end, function() return Config().Get("castOpacity") == 60 and Config().Get("castTip") == "subtle" end)
    Pose("write", "text-reopen-kept", function() S.Close(); S.Open("personalVitals"); State("vitalsScene", "casting") end,
        function() return Is("health", WHITE) and Is("spell", IVORY) and Is("timer", AMBER) end)
    Pose("write", "text-global-reset", function() Config().Reset(); S.Refresh(); State("selectWhole") end, function()
        return Config().Get("textColor") == "" and Config().Get("timerInk") == "" and Config().Get("castTip") == "off"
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
    view:SetStyle(style)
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
                view:SetStyle(style)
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
    for i, size in ipairs(ICON_SIZES) do
        local path = R.Icons.Path("personalVitals", size)
        panel.drawn[i] = panel.textures[i]:SetTexture(path) ~= false and path:find("personalVitals", 1, true) ~= nil
    end
    return panel
end

-- The cast tip before this change, off, and as Subtle draws it now: the same casts, widths and progress in each.
local PREVIOUS = { { -1, 2.5, 2, 1 }, { 10.5, 2.5, 2, 1 } }
local SWEEP = { { "Smite", 20 }, { "Greater Heal", 30 }, { "Greater Heal", 50 }, { "Greater Heal", 62 },
    { "Greater Heal", 78 }, { "Greater Heal", 82 }, { "Greater Heal", 86 }, { "Greater Heal", 90 },
    { "Greater Heal", 94 }, { "Greater Blessing of Sanctuary", 50 }, { "Mind Flay", 38 }, { "Interrupted", 46, true },
    { "Greater Heal", 54, false, true } }
local function Tips(width)
    return Sheet("tips-" .. width, 3 * (width + 56) + 24, 40 + #SWEEP * 38, function(panel, Label)
        local V = R.PersonalVitals
        for column, variant in ipairs({ { "A: previous tip", nil, PREVIOUS }, { "B: tip off", "off" }, { "C: Subtle (bevel only)" } }) do
            local x = 44 + (column - 1) * (width + 56)
            Label(variant[1] .. ", " .. width .. " wide", x, 10)
            for i, fixture in ipairs(SWEEP) do
                local style = V.Style(theme)
                style.castWidth, style.showCastIcon = width, fixture[4] == true
                style.castTip, style.tips = variant[2] or "subtle", variant[3]
                local view = V.Renderer.Cast(panel, theme)
                view:SetPoint("TOPLEFT", x, -(8 + i * 38))
                view:SetStyle(style)
                view:Update({ progress = fixture[2], name = fixture[1], seconds = "1.1 s", interrupted = fixture[3],
                    icon = [[Interface\Icons\Spell_Holy_GreaterHeal]] })
            end
        end
    end)
end

local SHEETS = { { "icon-registry", Icon }, { "health-endpoints", Endpoints }, { "wardglass", Wardglass },
    { "cast-actual-size", function() return Casts("cast-actual", false) end },
    { "cast-tips-212", function() return Tips(212) end }, { "cast-tips-256", function() return Tips(256) end },
    { "cast-tips-322", function() return Tips(322) end },
    { "cast-enlarged", function() return Casts("cast-enlarged", true) end } }

local function HideSheets() for _, panel in pairs(sheets) do panel:Hide() end end

---------------------------------------------------------------------------
-- Targets: a click on the first, middle and last letters of each readout, at its real place on screen
---------------------------------------------------------------------------
local LONG = "Greater Blessing of Sanctuary"
local TARGETS = {
    { "short", "casting", "Smite" }, { "heal", "casting" }, { "long", "casting", LONG },
    { "no-timer", "casting", LONG, { showCastTime = false } }, { "icon", "casting", nil, { showCastIcon = true } },
    { "big", "casting", nil, { spellSize = 18, timerSize = 18, healthSize = 18, powerSize = 18 } },
    { "moved", "casting", nil, { spellX = 12, spellY = 4, timerX = -4, timerY = -4, healthX = -24, powerX = 24 } },
    { "cast-large", "casting", nil, { castScale = 150 } }, { "cast-small", "casting", LONG, { castScale = 60 } },
    { "left", "casting", nil, { textAlign = "LEFT" } }, { "right", "casting", nil, { textAlign = "RIGHT" } },
    { "shield", "shield" }, { "shield-big", "shield", nil, { absorbSize = 18, absorbX = -120, absorbY = 8 } },
}

local function Targets(t)
    local S, C, D = R.SettingsCenter, R.PersonalVitals.Config, R.PersonalVitals.Renderer
    local tried, missed = 0, 0
    local function Expect(name, x, y, key)
        tried = tried + 1
        local got = S.ReviewValue("targetAt", x, y)
        if got ~= key then
            missed = missed + 1
            t:Check(false, ("a click %s reaches %s, not %s"):format(name, tostring(got), key))
        end
    end
    S.Open("personalVitals")
    for _, zoom in ipairs({ "fit", "actualSize" }) do
        for _, fixture in ipairs(TARGETS) do
            C.Reset()
            for key, value in pairs(fixture[4] or {}) do C.Set(key, value) end
            S.ReviewState("canvas")
            S.ReviewState("vitalsScene", fixture[2])
            S.ReviewState("vitalsCast", fixture[3])
            S.ReviewState(zoom)
            S.Refresh()
            t:Wait(.15)
            local vitals, cast = S.ReviewValue("vitalsSample")
            if not vitals then t:Check(false, "the editor is open"); return end
            local where = fixture[1] .. " at " .. zoom
            for _, readout in ipairs({ { "health", vitals.healthText }, { "power", vitals.powerText },
                { "absorb", vitals.absorb }, { "spell", cast.caption }, { "timer", cast.seconds } }) do
                local region = readout[2]
                if region:IsVisible() and (region:GetText() or "") ~= "" and region:GetLeft() then
                    local scale = region:GetEffectiveScale()
                    local from, width = D.TextSpan(region:GetWidth(), region:GetStringWidth(), region:GetJustifyH())
                    local left = (region:GetLeft() + from) * scale
                    local middle = (region:GetTop() + region:GetBottom()) / 2 * scale
                    local reach = (region:GetTop() - region:GetBottom()) * .3 * scale
                    for i, x in ipairs({ left + 2, left + width * scale / 2, left + width * scale - 2 }) do
                        Expect(("%s %s letter %d"):format(where, readout[1], i), x, middle, "text:" .. readout[1])
                    end
                    -- the upper and lower parts of the letters too: a box set too high or low passes the middle alone
                    for _, y in ipairs({ middle + reach, middle - reach }) do
                        Expect(("%s %s %s"):format(where, readout[1], y > middle and "top" or "bottom"),
                            left + width * scale / 2, y, "text:" .. readout[1])
                    end
                end
            end
            if cast:IsVisible() and cast:GetLeft() then
                local scale = cast:GetEffectiveScale()
                Expect(where .. " empty rail", (cast:GetLeft() + 20) * scale, (cast:GetTop() + cast:GetBottom()) / 2 * scale, "cast")
            end
        end
    end
    C.Reset()
    S.ReviewState("vitalsCast")
    t:Fact("targets.clicks", tried)
    t:Fact("targets.missed", missed)
    t:Check(missed == 0 and tried > 100, "every readout is hit on its own letters, and the empty rail is the cast bar")
    S.Close()
end

---------------------------------------------------------------------------
-- A real reload, on a throwaway design beside the player's own: the first run of the command saves one and asks for
-- the reload, the second reads it back and removes it before capturing.
---------------------------------------------------------------------------
local SCRATCH, armed = "personalVitalsReloadCheck", false
-- The whole run reads and writes this throwaway design, never the player's. The redirect is held in memory, so a
-- reload in the middle of a run comes back to the player's own; what it left behind is removed here.
local RUN, owner = "personalVitalsReviewRun", nil
R.PersonalVitals.Config.Discard(RUN)
local KEPT = { textColor = "FFF2E8CF", healthInk = "FFF2E8CF", powerInk = "FFA9D2FF", timerSize = 16, spellX = 6,
    width = 380, castTip = "off", showAbsorbTotal = false }

local function Print(value)
    if type(value) ~= "table" then return tostring(value) end
    local keys, out = {}, {}
    for key in pairs(value) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, key in ipairs(keys) do out[#out + 1] = tostring(key) .. "=" .. Print(value[key]) end
    return "{" .. table.concat(out, ",") .. "}"
end

local function Arm()
    local C = R.PersonalVitals.Config
    if not C.CanEdit() then return false end
    local design = Print(C.Peek())
    local was = C.Use(SCRATCH)
    local ok = true
    for key, value in pairs(KEPT) do ok = C.Set(key, value) and ok end
    C.Use(was)
    local scratch = C.Peek(SCRATCH)
    if not (ok and scratch) then C.Discard(SCRATCH) return false end
    scratch.review = { owner = design }
    armed = true
    return true
end

local function CheckKept(t)
    local V, C = R.PersonalVitals, R.PersonalVitals.Config
    local scratch = C.Peek(SCRATCH)
    if not scratch then t:Fact("reload.check", "not run"); return end
    local design = scratch.review and scratch.review.owner
    local inks = R.DesignTheme.New()
    local was = C.Use(SCRATCH)
    local kept = true
    for key, value in pairs(KEPT) do
        if C.Get(key) ~= value then kept = false; t:Check(false, "kept across the reload: " .. key) end
    end
    C.Set("textColor", "FFFFFFFF")
    local text = V.Style(inks).text
    local pinned = text.health.color[3] < .9 and text.spell.color[3] == 1
    C.Use(was)
    local untouched = Print(C.Peek()) == design
    C.Discard(SCRATCH)
    C.Notify()
    t:Fact("reload.values.kept", kept and "yes" or "no")
    t:Fact("reload.pinned.same.color", pinned and "stayed" or "followed")
    t:Fact("reload.owner.design", untouched and "unchanged" or "changed")
    t:Check(kept and pinned and untouched and C.Peek(SCRATCH) == nil,
        "a design survives a real reload, its own color stays, and the player's is untouched")
end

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

-- The editor's own frames, the same tables from the first screen to the last: after poses, edits and reopening.
local instance, instanceChecks, replaced = nil, 0, false
local function SameRenderer(t, where)
    local S = R.SettingsCenter
    if not (S and S.IsShown()) then return end
    local vitals, cast = S.ReviewValue("vitalsSample")
    if not vitals then return end
    instance = instance or { vitals = vitals, cast = cast }
    instanceChecks = instanceChecks + 1
    if instance.vitals ~= vitals or instance.cast ~= cast then
        replaced = true
        t:Check(false, "the editor's renderer was replaced at " .. where)
    end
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
    SameRenderer(t, pass .. " " .. pose.name)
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

-- One editor action at a time, its setup outside the clock: milliseconds and renderer layouts per step.
local function Action(t, name, times, step, setup)
    local D = R.PersonalVitals.Renderer
    local total, worst, layouts = 0, 0, 0
    for i = 1, times do
        if setup then setup(i) end
        local applied, before = D.applied, debugprofilestop()
        step(i)
        local took = debugprofilestop() - before
        total, worst, layouts = total + took, math.max(worst, took), layouts + D.applied - applied
    end
    t:Fact("action." .. name, ("mean=%.2f max=%.2f n=%d layouts=%.2f"):format(total / times, worst, times, layouts / times))
    t:Wait(.05)
end

local function Actions(t)
    local S, C = R.SettingsCenter, R.PersonalVitals.Config
    local function Whole() S.ReviewState("selectWhole") end
    local function Fresh() C.Reset(); S.Refresh() end
    C.Reset()
    S.Open("personalVitals")
    Whole()
    Action(t, "setting-change", 10, function(i) C.Set("width", 320 + i); S.Refresh() end)
    Action(t, "inspector-edit", 10, function(i) S.ReviewState("write", Id("width"), 330 + i) end)
    local objects = { "health", "power", "cast", "ward", "whole" }
    Action(t, "selection", 20, function(i) S.ReviewState("selectObject", objects[(i - 1) % #objects + 1]) end)
    Whole()
    for i = 1, 10 do S.ReviewState("write", Id("width"), 350 + i) end
    Action(t, "undo", 10, function() S.ReviewState("undo") end)
    Action(t, "redo", 10, function() S.ReviewState("redo") end)
    Action(t, "reset", 10, Fresh, function() C.Set("width", 400); S.Refresh() end)
    Whole()
    local depth = S.ReviewValue("depth") or 0
    Action(t, "slider-step", 30, function(i) S.ReviewState("write", Id("width"), 300 + i * 3) end)
    t:Fact("action.slider.undo-steps", (S.ReviewValue("depth") or 0) - depth)
    Action(t, "reopen", 10, function() S.Open("personalVitals") end, function() S.Close() end)
    SameRenderer(t, "reopening")
    Fresh()
end

-- The renderer's own pieces, on a second renderer built for the purpose. It is kept, so running the capture again
-- in one session adds no frames.
local probe
local function Parts(t)
    local V = R.PersonalVitals
    local D, theme = V.Renderer, R.DesignTheme.New()
    local function Mean(name, step)
        local before = debugprofilestop()
        for i = 1, 10 do step(i) end
        t:Fact("part." .. name .. ".ms", ("%.2f"):format((debugprofilestop() - before) / 10))
    end
    if not probe then
        local host = CreateFrame("Frame", nil, UIParent)
        host:Hide()
        local before = debugprofilestop()
        probe = D.Vitals(host, theme)
        D.Cast(host, theme)
        t:Fact("part.renderer-create.ms", ("%.2f"):format(debugprofilestop() - before))
    end
    local style = V.Style(theme)
    Mean("theme-context", function() R.DesignTheme.New() end)
    Mean("resolve-style", function() V.Style(theme) end)
    Mean("renderer-apply", function() probe:SetStyle(style) end)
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
    local build = S.ReviewValue("built")
    for name, ms in pairs(build or {}) do t:Fact("build." .. name .. ".ms", ("%.1f"):format(ms)) end
    -- read before Parts, which builds its own renderer to time one
    local served = V.Renderer.created
    t:Fact("renderer.created.first", first or 0)
    t:Fact("renderer.created.after-timing", served)
    t:Check(first == served, "the same renderer served every pose")
    Actions(t)
    t:Fact("renderer.created.after-actions", V.Renderer.created)
    t:Check(served == V.Renderer.created, "the same renderer served every edit, undo, reset and reopening")
    local own = V.Renderer.created
    Parts(t)
    t:Fact("renderer.created.timing-probe", V.Renderer.created - own)
    -- nothing should go on working once the window is closed
    S.Close()
    local before, applied = Memory(), V.Renderer.applied
    t:Wait(3)
    local after = Memory()
    t:Fact("closed.layouts.in.3s", V.Renderer.applied - applied)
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
                t:Check(panel.drawn[i] == true, "icon drawn without fallback at " .. size)
                t:Fact("icon.path." .. size, R.Icons.Path("personalVitals", size))
            end
        end
        number = number + 1
        t:Wait(.25)
        if Live.Capture(t, number, sheet[1], nil, function() return panel:IsVisible() and not InCombatLockdown() end,
            true, nil, ("pose.%02d"):format(number)) == false then break end
    end
    HideSheets()
    local C = R.PersonalVitals.Config
    t:Fact("renderer.same-instance", replaced and "no" or "yes")
    t:Fact("renderer.instance.checks", instanceChecks)
    t:Fact("owner.design.during-run", Print(C.Peek()) == owner and "unchanged" or "changed")
    t:Check(Print(C.Peek()) == owner, "the player's own design is as it was before the run")
    Summaries(t)
    Live.Diagnostics(t)
end

local function Run(t, step)
    if capturing ~= SUITE then t:Skip("Start with /tui dev heartforge review capture vitals.") end
    if step == 6 then return Targets(t) end
    if step == 1 then
        local width, height = GetPhysicalScreenSize()
        t:Fact("physical.width", width)
        t:Fact("physical.height", height)
        t:Fact("ui.scale", UIParent:GetEffectiveScale())
        t:Fact("runtime", table.concat({ GetBuildInfo() }, "/", 1, 2))
        local meta = C_AddOns and C_AddOns.GetAddOnMetadata
        t:Fact("x-build", meta and meta("!!!TwichUI", "X-Build") or "unknown")
        CheckKept(t)
        t:Fact("cold.open", cold and "yes" or "no: Settings had been opened since the last reload")
        if cold then
            local loading = debugprofilestop()
            R.SettingsLauncher.Load()
            t:Fact("cold.settings-addon-load.ms", ("%.1f"):format(debugprofilestop() - loading))
            local before = debugprofilestop()
            R:OpenSettings("personalVitals")
            Note("cold.page-open.lua", debugprofilestop() - before)
        end
        Timing(t)
    elseif step == 7 then ReviewSheets(t)
    else Screens(t, step - 1) end
end

local function Start()
    if TL.Runner.Active() then return false end
    cold = R.SettingsCenter == nil
    if not cold and R.SettingsCenter.IsShown() then R.SettingsCenter.Close() end
    if not Live.Begin("PERSONAL VITALS") then return false end
    capturing, number, first, timings = SUITE, 0, nil, {}
    instance, instanceChecks, replaced = nil, 0, false
    local C = R.PersonalVitals.Config
    owner = Print(C.Peek())
    C.Discard(RUN)
    C.Use(RUN)
    -- runs however the capture ends: back to the player's design, and the throwaway one removed
    local function Done(summary)
        capturing = nil
        meter:Hide()
        HideSheets()
        C.Use()
        C.Discard(RUN)
        C.Notify()
        if Print(C.Peek()) ~= owner then R.Print("Personal Vitals: your design differs from before the capture.") end
        if R.SettingsCenter then R.SettingsCenter.Close() end
        local result = Live.End()
        if summary then Live.Finish(summary, result) end
    end
    local ok = TL.Runner.Start(TL.Select({ [SUITE] = true }), { cats = { SUITE }, onDone = Done })
    if not ok then Done() end
    return ok
end

function Review.Capture()
    if TL.Runner.Active() or InCombatLockdown() then
        R.Print("Personal Vitals capture needs an idle Test Lab outside combat.")
        return
    end
    if armed then R.Print("Personal Vitals: type /reload, then run the same command again.") return end
    if not R.PersonalVitals.Config.Peek(SCRATCH) then
        if not Arm() then R.Print("Personal Vitals: the reload check could not be set up.") return end
        R.Print("Personal Vitals: reload now, then run the same command again to capture.")
        R.Interact.Confirm("TWICHUI_VITALS_RELOAD_CHECK", "Reload the UI, then run the same command again. Your own design is not touched.",
            function() ReloadUI() end, { accept = "Reload UI" })
        return
    end
    if not Live.Request(Start) then R.Print("Personal Vitals capture needs an idle Test Lab outside combat.") end
end

TL.Category { id = SUITE, label = "Personal Vitals settings", optin = true }
for step, name in ipairs({ "timing", "selection", "examples", "edits", "text", "targets", "sheets" }) do
    TL.Case { id = SUITE .. "." .. step .. "." .. name, cat = SUITE, class = "owned", budget = 60,
        run = function(t) Run(t, step) end }
end
Review.Poses, Review.Sheets = Poses, SHEETS
Review.Timing, Review.Targets, Review.Arm, Review.CheckKept = Timing, Targets, Arm, CheckKept
Review.Start = Start   -- for the simulator, which draws them without capturing
