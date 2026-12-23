-- The theme studio: choose a finish, preview it, fine-tune single properties beside a live sample.
-- Every write goes through the registered appearance rows and R.DesignAppearance.
local R = TwichUI
local S = R.SettingsCenter
local U, C = S.Components, R.DesignComponents
local A = R.DesignAppearance

local PAGE = "globalAppearance"
local RESTORE = PAGE .. ":restore-quiet-forged"
local STATUS = PAGE .. ":appearance-overrides"

local FLAT = [[Interface\Buttons\WHITE8X8]]   -- tinted: a colour texture comes out lighter in the client

-- Looks offered in the gallery. Quiet Forged is the one theme; these are its window finishes. A future
-- theme is another entry: `values` maps A.Fields paths to stored values (material names, "#RRGGBB"
-- colors, font keys). Applying an entry writes only the paths it lists.
local PRESETS = {
    { id = "charcoal", theme = "Quiet Forged", name = "Charcoal", note = "The original, a cool dark grey.",
        values = { ["material.window"] = "charcoal_panel" } },
    { id = "leather", theme = "Quiet Forged", name = "Leather", note = "The darkest, close to black.",
        values = { ["material.window"] = "charcoal_leather" } },
    { id = "iron", theme = "Quiet Forged", name = "Worked Iron", note = "Neutral, between the two above.",
        values = { ["material.window"] = "worked_iron" } },
    { id = "bronze", theme = "Quiet Forged", name = "Warm Bronze", note = "Brown-tinted, the lightest.",
        values = { ["material.window"] = "warm_charcoal_bronze" } },
}

-- What each editable property is called here and what it visibly changes.
local PARTS = {
    { id = "themeSurface", short = "Surface", title = "Surface color",
        about = "The base tone beneath panels and fills. Textured surfaces show it only faintly." },
    { id = "themeAccent", short = "Accent", title = "Accent color",
        about = "Section headings and highlights." },
    { id = "themeSelection", short = "Selection", title = "Selection color",
        about = "The background behind the thing you have selected." },
    { id = "themeText", short = "Text", title = "Text color",
        about = "Ordinary reading text and labels." },
    { id = "themeSuccess", short = "Ready", title = "Ready color",
        about = "Marks things that are ready or succeeded. Always paired with words or a shape." },
    { id = "themeWarning", short = "Warning", title = "Warning color",
        about = "Marks things that need your attention. Always paired with words or a shape." },
    { id = "themeHeadingFont", short = "Headings", title = "Heading font",
        about = "Window titles and section headings." },
    { id = "themeBodyFont", short = "Body", title = "Body font",
        about = "Labels, descriptions and lists." },
    { id = "themeWindowMaterial", short = "Finish", title = "Window finish",
        about = "The texture inside framed TwichUI windows. The forged border art stays the same." },
}

-- Places with a look of their own, edited in their own workspaces.
local OVERRIDES = {
    { "reminders", "Foresight alerts", "Reminder presentation and artwork." },
    { "notificationsLook", "Notifications", "The notification card." },
    { "classBarsLook", "Class resource bars", "Bar fill, text and border." },
    { "healerWatch", "Healer Watch", "The healer display." },
    { "buffBack", "Return the Favor", "The buff list." },
    { "adventureTrackerLook", "Dungeon Tracker", "Tracker background, border and text." },
    { "chronicleLook", "Chronicle", "The journal window." },
    { "navigationLook", "Navigation", "Waypoint guidance." },
    { "pinsLook", "Map pins", "Party pin appearance." },
    { "food", "Food and Drink", "The buttons' layout and style." },
}

S.Register(PAGE, function(w)
    local width = w.width
    local fields = {}
    for _, field in ipairs(A.Fields) do fields[field.id] = field end
    local partById = {}
    for _, part in ipairs(PARTS) do partById[part.id] = part end
    local rows = R.SettingsKit.rowsById

    local tabs, tab, selected = nil, "theme", "themeAccent"
    local pending, originals = nil, false
    local Paint, Show, Select

    -- Values ------------------------------------------------------------------
    local function Stored(path, value)
        -- the registered row's own serialized form
        if path == "material.window" then return value:match("^Materials/") and value or "Materials/" .. value end
        if value:sub(1, 1) == "#" then return "FF" .. value:sub(2) end
        return value
    end
    local function Write(id, value)
        local row = rows[id]
        if not (row and A.CanEdit() and row:Enabled()) then return false end
        row:GetSetting():SetValue(value)
        return true
    end
    local function Inherit(id)
        local field = fields[id]
        if not Write(id, Stored(field.path, field.default)) then return end
        -- an unreadable saved choice already reads as the default, so clear it at the controller
        if A.Stored(field.path) ~= nil then A.Set(field.path, field.default) end
    end
    local function CustomCount()
        local n = 0
        for _, field in ipairs(A.Fields) do
            if field.kind ~= "material" and A.Stored(field.path) ~= nil then n = n + 1 end
        end
        return n
    end
    local function Matches(preset)
        for path, value in pairs(preset.values) do
            local field
            for _, f in ipairs(A.Fields) do if f.path == path then field = f; break end end
            if not field or Stored(path, A.Get(path)) ~= Stored(path, value) then return false end
        end
        return true
    end
    local function Current()
        for _, preset in ipairs(PRESETS) do if Matches(preset) then return preset end end
    end
    local function Candidate(preset, resetOthers)
        local values = A.Overrides()
        if preset then
            if resetOthers then
                for _, field in ipairs(A.Fields) do values[field.path] = nil end
            end
            for path, value in pairs(preset.values) do values[path] = value end
        end
        return values
    end
    local function ApplyPreset()
        if not (pending and A.CanEdit()) then return end
        local preset, resetOthers = pending, originals
        pending, originals = nil, false
        if resetOthers then
            for _, field in ipairs(A.Fields) do
                if preset.values[field.path] == nil and A.Stored(field.path) ~= nil then Inherit(field.id) end
            end
        end
        for _, field in ipairs(A.Fields) do
            local value = preset.values[field.path]
            if value then Write(field.id, Stored(field.path, value)) end
        end
        w:Refresh()
    end

    -- A miniature TwichUI window drawn in its own theme context. With onSelect, each part is clickable.
    local function Mock(ctx, parent, x, y, mw, mh, onSelect)
        local marks = {}
        local function Part(owner, id, px, py, pw, ph)
            local b = CreateFrame("Button", nil, owner)
            U.Place(b, owner, px, py, pw, ph)
            if not onSelect then b:EnableMouse(false); return b end
            local edges = {}
            for i = 1, 4 do
                local edge = b:CreateTexture(nil, "OVERLAY", nil, 6)
                if i < 3 then
                    edge:SetHeight(1)
                    edge:SetPoint(i == 1 and "TOPLEFT" or "BOTTOMLEFT")
                    edge:SetPoint(i == 1 and "TOPRIGHT" or "BOTTOMRIGHT")
                else
                    edge:SetWidth(1)
                    edge:SetPoint(i == 3 and "TOPLEFT" or "TOPRIGHT")
                    edge:SetPoint(i == 3 and "BOTTOMLEFT" or "BOTTOMRIGHT")
                end
                edges[i] = edge
            end
            local over = false
            local function Edge()
                local chosen = selected == id
                for _, edge in ipairs(edges) do
                    edge:SetColorTexture(w.ctx:Color(chosen and "accentText" or "supportText"))
                    edge:SetAlpha(chosen and 1 or over and .6 or 0)
                end
            end
            marks[#marks + 1] = Edge
            b:SetScript("OnEnter", function() over = true; Edge() end)
            b:SetScript("OnLeave", function() over = false; Edge() end)
            b:SetScript("OnHide", function() over = false end)
            b:SetScript("OnClick", function()
                if R.UIFeedback then R.UIFeedback.Play("select") end
                onSelect(id)
            end)
            Edge()
            return b
        end
        local function Text(owner, role, text, color, px, py, available)
            local fs = C.Text(ctx, owner, role, text, color)
            U.Place(fs, owner, px, py, available)
            fs:SetWordWrap(false)
            return fs
        end
        local window = C.Panel(ctx, parent, true)
        U.Place(window, parent, x, y, mw, mh)
        local frame = Part(window, "themeWindowMaterial", 4, 4, mw - 8, mh - 8)
        local title = Part(frame, "themeHeadingFont", 14, 10, mw - 52, 34)
        Text(title, "windowTitle", "The journey ahead", nil, 8, 3, mw - 70)
        local navW = math.floor(mw * .28)
        local bodyH = mh - 66
        local names = { "Overview", "Selected", "Layout" }
        for i, name in ipairs(names) do
            local row = i == 2 and Part(frame, "themeSelection", 14, 52 + (i - 1) * 34, navW, 30)
                or Part(frame, "themeBodyFont", 14, 52 + (i - 1) * 34, navW, 30)
            if i == 2 then C.Fill(ctx, row, "selectionBackground", 1) end
            Text(row, "controlLabel", name, nil, 10, 8, navW - 14)
        end
        local cx = navW + 24
        local cw = mw - 8 - cx - 14
        local content = Part(frame, "themeSurface", cx, 52, cw, bodyH - 2)
        -- the window's own dark, not a colour texture (which the client draws as a flat grey block)
        local ground = content:CreateTexture(nil, "BACKGROUND", nil, -2); ground:SetAllPoints()
        ctx:Bind(content, function()
            if not S.Fill(ctx, ground, "panelBackground", 1) then ground:SetColorTexture(ctx:Color("panelBackground")) end
        end)
        local function Line(id, py, ph, role, text, color)
            local part = Part(content, id, 8, py, cw - 16, ph)
            Text(part, role, text, color, 6, 4, cw - 28)
        end
        Line("themeAccent", 8, 30, "sectionTitle", "Party readiness", "accentText")
        Line("themeText", 44, 25, "body", "Everyone is gathered at the gate.")
        Line("themeBodyFont", 72, 23, "supporting", "Descriptions use the body font.", "supportText")
        local function State(id, px, pw, state, text)
            local part = Part(content, id, px, 103, pw, 30)
            local icon = C.StatusIcon(ctx, part, state, 16)
            icon:SetPoint("LEFT", 6, 0)
            Text(part, "controlLabel", text, state, 28, 7, pw - 32)
        end
        local half = math.floor((cw - 22) / 2)
        State("themeSuccess", 8, half, "success", "Ready")
        State("themeWarning", 14 + half, half, "warning", "Repair soon")
        return window, function() for _, mark in ipairs(marks) do mark() end end
    end

    -- Tabs ---------------------------------------------------------------------
    local views = {}
    for _, key in ipairs({ "theme", "custom", "features", "prefs" }) do
        local view = CreateFrame("Frame", nil, w)
        U.Place(view, w, 0, 44, width, 1)
        view:Hide()
        views[key] = view
    end
    tabs = C.Tabs(w.ctx, w, width, {
        { value = "theme", label = "Theme" },
        { value = "custom", label = "Customize" },
        { value = "features", label = "Feature looks" },
        { value = "prefs", label = "Motion and sound" },
    }, tab, function(value) Show(value) end)
    U.Place(tabs, w, 0, 0, width)

    -- Theme: what is active, the finishes, preview then apply --------------------
    local themeView = views.theme
    local banner = U.Panel(themeView, 0, 0, width, 66)
    U.Icon(banner, "appearance", 14, 13, 40)
    local bannerTitle = U.Text(banner, "", "sectionTitle", 66, 9, width - 80)
    local bannerNote = U.Text(banner, "", "supporting", 66, 39, width - 80)
    w.focus[STATUS] = banner

    U.Section(themeView, "Choose a finish", 2, 80, 240)
    U.Text(themeView, "A finish changes the window background only. The differences are subtle.", "supporting",
        250, 85, width - 252)
    local cards = {}
    local cardW = math.floor((width - 30) / 4)
    for i, preset in ipairs(PRESETS) do
        local card = U.QuietCard(themeView, (i - 1) * (cardW + 10), 112, cardW, 152, function()
            pending = not Matches(preset) and preset or nil
            if not pending then originals = false end
            Paint()
        end)
        local ctx = R.DesignTheme.New(Candidate(preset))
        local art = C.Panel(ctx, card, true)
        U.Place(art, card, 8, 8, cardW - 16, 82)
        local line = C.Text(ctx, art, "sectionTitle", "Aa", "accentText")
        U.Place(line, art, 16, 17, 40)
        -- a small window in the finish as it is applied: heading, selected row and text over its own background
        local chosen = art:CreateTexture(nil, "ARTWORK", nil, 1)
        chosen:SetPoint("TOPLEFT", 60, -16); chosen:SetSize(cardW - 92, 22)
        ctx:Bind(art, function()
            if not S.Fill(ctx, chosen, "selectionBackground", 1) then chosen:SetColorTexture(ctx:Color("selectionBackground")) end
        end)
        U.Place(C.Text(ctx, art, "controlLabel", "Selected", "bodyText"), art, 68, 20, cardW - 104)
        U.Place(C.Text(ctx, art, "supporting", "Window background", "supportText"), art, 16, 52, cardW - 48)
        local name = U.Text(card, preset.name, "controlLabel", 10, 96, cardW - 20)
        name:SetWordWrap(false)
        local note = U.Text(card, "", "supporting", 10, 116, cardW - 20)
        note:SetMaxLines(2)
        cards[i] = { card = card, preset = preset, ctx = ctx, note = note }
    end

    -- The four backgrounds edge to edge, as the windows draw them: small steps in tone only show side by side.
    U.Text(themeView, "Side by side", "controlLabel", 2, 274, 200)
    local each = math.floor(width / #PRESETS)
    local frame = themeView:CreateTexture(nil, "BACKGROUND", nil, 2)
    frame:SetColorTexture(.55, .46, .28, .9)   -- an edge: the darkest tones are close to the page's own
    U.Place(frame, themeView, 0, 295, each * #PRESETS, 58)
    for i, preset in ipairs(PRESETS) do
        local tone = C.Art(R.DesignTheme.New(Candidate(preset)), themeView,
            "Materials/" .. preset.values["material.window"], "ARTWORK", 1)
        U.Place(tone, themeView, (i - 1) * each + (i == 1 and 1 or 0), 296, each - ((i == 1 or i == #PRESETS) and 1 or 0), 56)
        tone:SetVertexColor(.83, .83, .83)   -- the window material's own shade
        U.Text(themeView, preset.name, "supporting", (i - 1) * each, 358, each):SetJustifyH("CENTER")
    end

    local tryW = math.floor(width * .62)
    local tryBox = U.Panel(themeView, 0, 386, tryW, 232, "worked_iron")
    local tryCtx = R.DesignTheme.New(A.Overrides())
    Mock(tryCtx, tryBox, 10, 10, tryW - 20, 212)

    local sideW = width - tryW - 12
    local side = U.Panel(themeView, tryW + 12, 386, sideW, 232)
    local stepTitle = U.Text(side, "", "sectionTitle", 14, 12, sideW - 28)
    local stepNote = U.Text(side, "", "body", 14, 44, sideW - 28)
    stepNote:SetMaxLines(4)
    -- with nothing being previewed, the card says what is in use: the four main colors and the two fonts
    local inUse = CreateFrame("Frame", nil, side)
    U.Place(inUse, side, 14, 90, sideW - 28, 104)
    local swatches, each = {}, math.floor((sideW - 28) / 4)
    for i, path in ipairs({ "palette.surface", "palette.antiqueGold", "palette.moonlitSlate", "palette.warmIvory" }) do
        local field = A.Fields[i]
        local edge = inUse:CreateTexture(nil, "BACKGROUND"); edge:SetTexture(FLAT); edge:SetVertexColor(.82, .68, .38, .6)
        U.Place(edge, inUse, (i - 1) * each, 0, each - 8, 40)
        local fill = inUse:CreateTexture(nil, "ARTWORK"); fill:SetTexture(FLAT)
        U.Place(fill, inUse, (i - 1) * each + 1, 1, each - 10, 38)
        U.Text(inUse, field.label, "supporting", (i - 1) * each, 45, each - 4)
        swatches[i] = { fill = fill, path = path }
    end
    local fontNote = U.Text(inUse, "", "supporting", 0, 72, sideW - 28)
    local function PaintCurrent()
        for _, swatch in ipairs(swatches) do
            local hex = tostring(A.Get(swatch.path) or ""):match("#?(%x%x%x%x%x%x)")
            if hex then
                -- the stock surface is drawn from a file, so its swatch is too
                if not (swatch.path == "palette.surface" and S.Fill(w.ctx, swatch.fill, "panelBackground", 1)) then
                    swatch.fill:SetTexture(FLAT)
                    swatch.fill:SetVertexColor(tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255,
                        tonumber(hex:sub(5, 6), 16) / 255, 1)
                end
            end
        end
        local own = (A.Override("font.heading") or A.Override("font.body")) and "your own choice" or "the theme's own"
        fontNote:SetText("Fonts: " .. own .. ".")
    end
    local originalsCheck = C.Check(w.ctx, side, "Original colors and fonts", false, function(value)
        originals = value == true
        Paint()
    end, false, { plain = true })
    U.Place(originalsCheck, side, 14, 128, sideW - 28, 26)
    local apply = U.Button(side, "Apply this finish", 14, 164, sideW - 28, ApplyPreset, "primary", 34)
    local secondary = U.Button(side, "", 14, 204 - 2, sideW - 28, function()
        if pending then pending, originals = nil, false; Paint()
        else Show("custom") end
    end, "secondary", 26)

    -- Customize: click the sample, edit beside it --------------------------------
    local customView = views.custom
    local liveW = math.floor(width * .6)
    U.Text(customView, "Click any part of the sample to change it. Changes save to this profile.", "supporting",
        2, 0, width - 4)
    local liveBox = U.Panel(customView, 0, 24, liveW, 292, "worked_iron")
    local liveCtx = R.DesignTheme.New(A.Overrides())
    local _, paintMarks = Mock(liveCtx, liveBox, 10, 10, liveW - 20, 272, function(id) Select(id) end)

    local editW = width - liveW - 12
    local editor = U.Panel(customView, liveW + 12, 24, editW, 292)
    local editTitle = U.Text(editor, "", "sectionTitle", 14, 12, editW - 28)
    local editAbout = U.Text(editor, "", "supporting", 14, 44, editW - 28)
    editAbout:SetMaxLines(3)
    local editors = {}
    for _, part in ipairs(PARTS) do
        local field = fields[part.id]
        local options = { stacked = true, label = part.title }
        if field.kind == "color" then
            local path = field.path
            options.alpha = false
            options.previewColor = function(r, g, b)
                local hex = ("#%02X%02X%02X"):format(math.floor(r * 255 + .5), math.floor(g * 255 + .5),
                    math.floor(b * 255 + .5))
                liveCtx:Set(path, hex ~= A.Get(path) and hex or nil)
            end
        end
        editors[part.id] = U.Field(editor, part.id, 14, 110, editW - 28, options)
    end
    local editState = U.Text(editor, "", "body", 14, 190, editW - 28)
    local inherit = U.Button(editor, "Use inherited value", 14, 244, editW - 28, function()
        Inherit(selected)
        w:Refresh()
    end)

    local chips = {}
    local chipW = math.floor((width - 8 * 6) / #PARTS)
    for i, part in ipairs(PARTS) do
        local field = fields[part.id]
        local chip = U.QuietCard(customView, (i - 1) * (chipW + 6), 326, chipW, 76, function() Select(part.id) end)
        if field.kind == "color" then
            local role = ({ themeSurface = "panelBackground", themeAccent = "accentText",
                themeSelection = "selectionBackground", themeText = "bodyText",
                themeSuccess = "success", themeWarning = "warning" })[part.id]
            local fill = C.Fill(liveCtx, chip, role, 1, "ARTWORK")
            fill:ClearAllPoints(); fill:SetPoint("TOPLEFT", 8, -8); fill:SetSize(chipW - 16, 26)
        elseif field.kind == "font" then
            local heading = part.id == "themeHeadingFont"
            local sample = C.Text(liveCtx, chip, heading and "sectionTitle" or "body", "Aa")
            U.Place(sample, chip, 8, 10, chipW - 16); sample:SetJustifyH("CENTER")
        else
            local sample = C.Panel(liveCtx, chip, false)
            U.Place(sample, chip, 8, 8, chipW - 16, 26)
        end
        local name = U.Text(chip, part.short, "supporting", 2, 38, chipW - 4)
        name:SetWordWrap(false); name:SetJustifyH("CENTER")
        local state = U.Text(chip, "", "supporting", 2, 56, chipW - 4)
        state:SetWordWrap(false); state:SetJustifyH("CENTER")
        chips[part.id] = { card = chip, state = state }
    end

    -- Feature looks: separate editors, never overwritten from here ----------------
    local featureView = views.features
    U.Text(featureView, "These features have appearance choices of their own. Where you set one there, it stays "
        .. "with that feature. Open one to change it.", "body", 2, 0, width - 4)
    local shown = 0
    local tileW = math.floor((width - 10) / 2)
    for _, entry in ipairs(OVERRIDES) do
        local key = entry[1]
        if R.SettingsKit.pages[key] and S.CanOpen(key) then
            local column, line = shown % 2, math.floor(shown / 2)
            U.Tile(featureView, column * (tileW + 10), 46 + line * 70, tileW, 62, entry[2], entry[3], nil,
                function() U.Go(key) end)
            shown = shown + 1
        end
    end
    local featureHeight = 46 + math.ceil(shown / 2) * 70

    -- Motion and sound: account-wide preferences -----------------------------------
    local prefsView = views.prefs
    U.Text(prefsView, "Interface preferences apply to your whole account, not just this profile.", "body",
        2, 0, width - 4)
    local page = R.SettingsKit.pages[PAGE]
    local aliases = {}
    for _, alias in ipairs({ PAGE .. ":reduce-window-motion", PAGE .. ":interface-sounds", "overview:hear-preview" }) do
        if rows[alias] then aliases[rows[alias]] = alias end
    end
    local feedback = R.UIFeedback
    local groups = {}
    for _, row in ipairs(page.rows) do
        local section = row.section and row.section:GetName()
        local hear = aliases[row] == "overview:hear-preview"
        local audition = row.setting and row.setting.id and row.setting.id:find("uiFeedbackAudition", 1, true)
        local theme = fields[row.id] or row.id == RESTORE or row.id == STATUS
        if not (theme or hear or audition or row.kind == "header") and section then
            local group = groups[section]
            if not group then
                group = { name = section, rows = {}, header = row.section }
                groups[section] = group
                groups[#groups + 1] = group
            end
            group.rows[#group.rows + 1] = row
        end
    end
    local y = 30
    local columnW = math.floor((width - 46) / 2)
    for _, group in ipairs(groups) do
        local lines = math.ceil(#group.rows / 2)
        local height = 44 + lines * 70
        local panel = U.Panel(prefsView, 0, y, width, height)
        U.Section(panel, group.name, 14, 10, width - 28)
        for i, row in ipairs(group.rows) do
            local column, line = (i - 1) % 2, math.floor((i - 1) / 2)
            U.Field(panel, aliases[row] or row.id, 14 + column * (columnW + 18), 44 + line * 70, columnW,
                { stacked = true })
        end
        w.focus[group.header.id] = panel
        y = y + height + 10
    end
    local openSound
    if feedback then
        local audition = feedback.GetSound("select")
        local panel = U.Panel(prefsView, 0, y, width, 86)
        U.Section(panel, "Sound preview", 14, 10, width - 28)
        local allowed = {}
        for _, choice in ipairs(feedback.Choices()) do allowed[choice[1]] = true end
        local sounds = C.MediaSelector(w.ctx, panel, columnW, "sound", audition,
            function(value) audition = value end, { allowed = allowed })
        U.Place(sounds, panel, 14, 44)
        local play = U.Button(panel, "Play", columnW + 32, 44, 100, function()
            if not S.reviewPrivacy then feedback.Preview("select", audition) end
        end, "secondary", 32)
        for _, row in ipairs(page.rows) do
            if row.setting and row.setting.id and row.setting.id:find("uiFeedbackAudition", 1, true) then
                w.focus[row.id] = sounds
            end
        end
        w.focus["overview:hear-preview"] = play
        if rows["overview:hear-preview"] then w.focus[rows["overview:hear-preview"].id] = play end
        openSound = function() Show("prefs"); S.Reveal(sounds); sounds:OpenMenu(); return true end
        y = y + 96
        for _, row in ipairs(page.rows) do
            if row.kind == "header" and row:GetName() == "Sound preview" then w.focus[row.id] = panel end
        end
    end

    -- Restore everything ------------------------------------------------------------
    local restoreRow = rows[RESTORE]
    local restore = U.Button(w, "Restore Quiet Forged defaults", 0, 0, 260, function()
        if restoreRow and restoreRow:Enabled() then restoreRow.click() end
    end)
    w.focus[RESTORE] = restore
    local restoreNote = U.Text(w, "Returns this profile's finish, colors and fonts to the original.", "supporting",
        274, 0, width - 276)

    local heights = { theme = 618, custom = 402, features = featureHeight, prefs = y }
    function Show(key)
        tab = key
        tabs:SetValue(key)
        for name, view in pairs(views) do
            view:SetHeight(math.max(1, heights[name]))
            view:SetShown(name == key)
        end
        local bottom = 44 + heights[key]
        local restorable = key == "theme" or key == "custom"
        restore:SetShown(restorable); restoreNote:SetShown(restorable)
        if restorable then
            U.Place(restore, w, 0, bottom + 10)
            U.Place(restoreNote, w, 274, bottom + 17, width - 276)
            bottom = bottom + 44
        end
        w:SetHeight(bottom + 8)
        Paint()
        U.Settle(w)
    end
    function Select(id)
        if not partById[id] then return end
        selected = id
        Paint()
    end

    function Paint()
        local editable = A.CanEdit()
        local current, custom = Current(), CustomCount()
        if pending and Matches(pending) and not (originals and custom > 0) then pending, originals = nil, false end

        bannerTitle:SetText("Quiet Forged · " .. (current and current.name or "Custom") .. " finish")
        bannerNote:SetText(not editable and "Appearance can be changed once your profile is ready and combat has ended."
            or custom == 0 and "Your active theme, with its original colors and fonts."
            or ("Your active theme, with " .. custom .. (custom == 1 and " color or font" or " colors and fonts")
                .. " customized for this profile."))

        for _, item in ipairs(cards) do
            local inUse = current == item.preset
            item.ctx.global = Candidate(item.preset)
            item.ctx:Reset()
            item.card:SetSelected(pending == item.preset or not pending and inUse)
            item.note:SetText(pending == item.preset and "Previewing below" or inUse and "In use" or item.preset.note)
        end
        tryCtx.global = Candidate(pending, originals)
        tryCtx:Reset()

        stepTitle:SetText(pending and ("Preview: " .. pending.name) or "Your current look")
        stepNote:SetText(pending and (originals
                and "Applying changes the finish and returns your colors and fonts to the original."
                or "Applying changes the window finish. Your colors and fonts stay as they are.")
            or "Pick a finish above to preview it here. Nothing changes until you apply it.")
        inUse:SetShown(pending == nil)
        if pending == nil then PaintCurrent() end
        originalsCheck:SetShown(pending ~= nil and custom > 0)
        originalsCheck:SetValue(originals)
        originalsCheck:SetEnabled(editable)
        apply:SetShown(pending ~= nil)
        apply:SetEnabled(editable)
        secondary:SetLabel(pending and "Keep current look" or "Customize colors and fonts")

        local values = A.Overrides()
        local changed = false
        for _, field in ipairs(A.Fields) do
            if liveCtx.global[field.path] ~= values[field.path] then changed = true; break end
        end
        liveCtx.global = values
        if changed then liveCtx:Reset() else liveCtx:Refresh() end
        paintMarks()

        local part, field = partById[selected], fields[selected]
        editTitle:SetText(part.title)
        editAbout:SetText(part.about)
        for id, control in pairs(editors) do control:SetShown(id == selected) end
        local override, stored = A.Override(field.path), A.Stored(field.path)
        editState:SetText(override and "Customized for this profile."
            or stored ~= nil and "Your saved choice is unavailable, so Quiet Forged's is shown."
            or "Inherited from Quiet Forged.")
        inherit:SetEnabled(editable and stored ~= nil)
        for id, chip in pairs(chips) do
            chip.card:SetSelected(id == selected)
            chip.state:SetText(A.Stored(fields[id].path) ~= nil and "Custom" or "Original")
        end
        restore:SetEnabled(restoreRow ~= nil and restoreRow:Enabled())
    end

    -- Search, review capture and lifecycle ----------------------------------------
    -- Each property's editor shares one spot; the tab and selection follow the requested row.
    for _, row in ipairs(page.rows) do
        if row.kind == "header" then
            local name = row:GetName()
            if name == "Palette" or name == "Typography" or name == "Materials" then w.focus[row.id] = editor
            elseif name == "Restore defaults" then w.focus[row.id] = restore end
        end
    end
    local prefsIds = {}
    for id, frame in pairs(w.focus) do
        local parent = frame
        while parent and parent ~= w do
            if parent == prefsView then prefsIds[id] = true; break end
            parent = parent:GetParent()
        end
    end
    local headerPart = { Palette = "themeAccent", Typography = "themeHeadingFont", Materials = "themeWindowMaterial" }
    w.selectRow = function(id)
        local row = rows[id]
        local part = row and row.kind == "header" and headerPart[row:GetName()] or id
        if partById[part] then selected = part; Show("custom")
        elseif prefsIds[id] then Show("prefs")
        elseif w.focus[id] then Show("theme") end
    end
    local function Open(id)
        selected = id
        Show("custom")
        local holder = editors[id]
        local control = holder and holder.control
        if not (control and A.CanEdit() and control:IsVisible()) then return false end
        if control.OpenMenu then control:OpenMenu()
        elseif control.Open then control:Open()
        else return false end
        return true
    end
    w.review.openColor = function() return Open("themeAccent") end
    w.review.openFont = function() return Open("themeHeadingFont") end
    w.review.openMaterial = function() return Open("themeWindowMaterial") end
    w.review.openSurface = function() return Open("themeSurface") end
    w.review.openSound = openSound

    U.OnRefresh(w, function() Paint() end)
    w:HookScript("OnHide", function()
        pending, originals = nil, false
        liveCtx:Reset()
    end)
    Show("theme")
    U.AppendDetails(w, { detailsInline = true, exclude = { RESTORE, STATUS } })
end)
