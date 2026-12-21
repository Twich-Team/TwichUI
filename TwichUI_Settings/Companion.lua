-- One settings-only sample workspace. It never pins a live notification, starts navigation, reads journal entries
-- or enables a feature. Feature renderers/style APIs draw private surfaces; only the open page may refresh them.
local R = TwichUI
local W, M = R.SettingsWidgets, R.SettingsMaterial
local C = {}
R.SettingsCompanion = C
local families = { notifications = "notification", notificationsLook = "notification", healerWatch = "healer",
    chronicle = "journal", chronicleLook = "journal", navigation = "navigation", navigationLook = "navigation",
    lootRolls = "loot", lootRules = "loot" }
local scenes, muted = {}, {}
local f, active, current, updating
local WIDTH, PAD = 318, 16
local HEALER_SEQUENCE = { "normal", "low", "critical", "drinking", "normal" }
local ZOOM = { { value = "fit", label = "Fit" }, { value = "actual", label = "Actual size" },
    { value = "half", label = "50%" } }
local BACKGROUND = { { value = "dark", label = "Dark" }, { value = "bright", label = "Bright" },
    { value = "landscape", label = "Landscape" } }

function C.Supports(key) return families[key] ~= nil end
function C.Frame() return f end
function C.Active() return active end
function C.SceneCount() local n = 0; for _ in pairs(scenes) do n = n + 1 end; return n end
function C.Hits() return current and scenes[current] and scenes[current].hits end

local function ActiveScene(page)
    if not active or (page and active ~= page) then return nil end
    return scenes[current]
end

local function PaintSelection(s)
    if not s or not s.parts then return end
    local selected = s.parts[s.selected]
    for id, part in pairs(s.parts) do
        local on = id == (s.hovered or s.selected)
        part.rim:SetShown(on)
        part.fill:SetShown(on)
    end
    if not selected then return end
    f.component:SetValue(s.selected, "Part: " .. selected.label)
    local row = R.SettingsKit.rowsById[s.selectedRow or selected.row]
    f.setting:SetChoices(selected.settings)
    f.setting:SetValue(row and row.id, row and row:GetName() or "Choose a setting")
end

-- IDs are independent of the rendered frame and remain valid for hidden regions.
function C.SelectedPart()
    local s = ActiveScene()
    return s and s.selected
end
function C.HighlightedPart()
    local s = ActiveScene()
    return s and (s.hovered or s.selected)
end
function C.FocusRow(page, row)
    local s = ActiveScene(page)
    local id = s and s.byRow and s.byRow[row]
    if not id then return end
    s.selected, s.selectedRow, s.hovered = id, row, nil
    PaintSelection(s)
end
function C.SelectPart(id)
    local s = ActiveScene()
    local part = s and s.parts and s.parts[id]
    if not part then return false end
    s.selected, s.selectedRow, s.hovered = id, part.row, nil
    PaintSelection(s)
    R.SettingsUI.Navigate(active, part.row)
    return true
end
function C.BindRow(page, row, frame)
    if not families[page] or not frame or frame.twichPreviewBound then return end
    frame.twichPreviewBound = true
    frame:HookScript("OnEnter", function()
        local s = ActiveScene(page)
        if s and s.byRow and s.byRow[row] then s.hovered = s.byRow[row]; PaintSelection(s) end
    end)
    local function Clear()
        local s = ActiveScene(page)
        if s and s.byRow and s.hovered and s.hovered == s.byRow[row] then s.hovered = nil; PaintSelection(s) end
    end
    frame:HookScript("OnLeave", Clear)
    frame:HookScript("OnHide", Clear)
end
function C.PlayHealerParticles(cfg)
    if active ~= "healerWatch" or not scenes.healer then return false, "page" end
    return R.HealerDisplay.PreviewParticles(scenes.healer.surface, cfg)
end

local function Build()
    f = CreateFrame("Frame", "TwichUISettingsSample", UIParent)
    f:SetSize(WIDTH, 490); f.companionHeight = 490
    f:SetFrameStrata("DIALOG"); f:SetToplevel(true); f:SetClampedToScreen(true); f:EnableMouse(true); f:Hide()
    M.Companion(f); M.HeaderBand(f, 64)
    f.connector = M.FrameConnector(f, 44)
    f.title = M.ReminderFont(W.Text(f, "heading"), 21, true)
    f.title:SetPoint("TOPLEFT", PAD, -16); f.title:SetText("Preview")
    f.sub = W.Text(f, "small"); f.sub:SetPoint("TOPLEFT", PAD, -43); f.sub:SetWidth(WIDTH - PAD * 2)
    f.close = W.Button(f, "×", 24, "secondary", function()
        if current then muted[current] = true end
        C.Hide()
        if R.SettingsUI then R.SettingsUI.Refresh() end
    end)
    f.close:SetPoint("TOPRIGHT", -12, -12)
    f.pick = W.Dropdown(f, WIDTH - PAD * 2, function(value)
        local s = scenes[current]
        if s then s.choice = value end
        if current == "healer" then
            if s.sequence then s.sequence:Reset() end
            R.HealerWatcher.SetScenario(value)
        end
        C.Refresh()
    end)
    f.pick:SetPoint("TOPLEFT", PAD, -78)
    f.canvas = CreateFrame("Frame", nil, f, "BackdropTemplate")
    f.canvas:SetPoint("TOPLEFT", PAD, -116); f.canvas:SetSize(WIDTH - PAD * 2, 238)
    M.PanelFace(f.canvas, "canvas"); f.canvas:SetClipsChildren(true)
    f.caption = W.Text(f, "small"); f.caption:SetPoint("TOPLEFT", f.canvas, "BOTTOMLEFT", 2, -12)
    f.caption:SetWidth(WIDTH - PAD * 2 - 4); f.caption:SetWordWrap(true)
    f.jump = W.Button(f, "Adjust appearance", WIDTH - PAD * 2, "secondary", function()
        local key = current == "notification" and "notificationsLook" or current == "journal" and "chronicleLook"
            or current == "navigation" and "navigationLook" or current == "loot" and "lootRolls" or "healerWatch"
        R.SettingsUI.Navigate(key)
        local view = R.SettingsUI.View(key)
        if current == "healer" and view and view.taskButtons then view.taskButtons[3]:Click() end
    end)
    f.jump:SetPoint("BOTTOMLEFT", PAD, 20)
end

local function BuildInspector()
    f.backdropSample = f.canvas:CreateTexture(nil, "ARTWORK", nil, 5)
    f.backdropSample:SetPoint("TOPLEFT", 2, -2)
    f.backdropSample:SetPoint("BOTTOMRIGHT", -2, 2)
    f.backdropSample:Hide()
    f.component = W.Dropdown(f, WIDTH - PAD * 2, C.SelectPart)
    f.component:SetPoint("BOTTOMLEFT", PAD, 88)
    f.setting = W.Dropdown(f, WIDTH - PAD * 2, function(row)
        local s = ActiveScene()
        if s and s.byRow and s.byRow[row] == s.selected then R.SettingsUI.Navigate(active, row) end
    end)
    f.setting:SetPoint("BOTTOMLEFT", PAD, 58)
    R.Interact.Tip(f.component, "Preview component", "Select a part to open its settings, including parts hidden in this scenario.")
    R.Interact.Tip(f.setting, "Component settings", "Reveal a setting in the editor. It keeps its ordinary control, availability and tooltip.")

    f.zoom = W.Dropdown(f, 138, function(value) scenes[current].zoom = value; C.Refresh() end)
    f.zoom:SetChoices(ZOOM)
    f.zoom:SetPoint("BOTTOMLEFT", PAD, 154)
    f.background = W.Dropdown(f, 138, function(value) scenes[current].background = value; C.Refresh() end)
    f.background:SetChoices(BACKGROUND)
    f.background:SetPoint("LEFT", f.zoom, "RIGHT", 10, 0)
    f.play = W.Button(f, "Play", 90, "secondary", function()
        local seq = scenes[current].sequence
        if seq:IsPlaying() then seq:Pause(); C.Refresh() else seq:Play() end
    end)
    f.play:SetPoint("BOTTOMLEFT", PAD, 122)
    if R.DesignComponents and R.DesignComponents.EditorGlyph and R.QuietForged then
        local icon, setGlyph = R.DesignComponents.EditorGlyph(R.QuietForged.Context(f.play), f.play, "play", 14, "bodyText")
        icon:SetPoint("LEFT", 10, 0)
        f.play.text:ClearAllPoints()
        f.play.text:SetPoint("LEFT", 30, 0)
        f.playGlyph = setGlyph
    end
    f.scrub = W.Slider(f, 184, function(index) scenes[current].sequence:Seek(index) end)
    f.scrub:SetRange(1, #HEALER_SEQUENCE, 1)
    f.scrub:SetPoint("LEFT", f.play, "RIGHT", 12, 0)
    R.Interact.Tip(f.play, "Sample playback", "Play, pause or replay the example mana sequence. It uses only made-up readings.")
    R.Interact.Tip(f.scrub, "Sample timeline", "Inspect a pose in the example sequence: normal, low, critical, drinking, then normal mana.")
end

function C.Hide()
    if not active then return end
    local s = ActiveScene()
    active = nil
    if s and s.sequence then s.sequence:Reset() end
    if s then s.hovered = nil end
    if f then f:Hide() end
    if scenes.healer and scenes.healer.surface then R.HealerDisplay.StopSurfaceEffects(scenes.healer.surface) end
    if R.RemindersPreview then R.RemindersPreview.RestoreAnchor() end
end
function C.Toggle(view)
    local family = families[view.page.key]
    muted[family] = active and current == family or false
    C.Hide()
    R.SettingsUI.Layout(view)
end

local function Scene(family)
    if scenes[family] then return scenes[family] end
    local s = { frame = CreateFrame("Frame", nil, f.canvas) }
    s.frame:SetAllPoints()
    if family == "healer" then
        s.surface = R.HealerDisplay.NewSurface(s.frame)
        s.surface:SetPoint("CENTER")
        s.zoom, s.background = "fit", "dark"
        s.sequence = R.SettingsPreviews.Sequence(s.frame, #HEALER_SEQUENCE, 1.4, function(index)
            s.sequenceIndex = index
            C.Refresh()
        end)
    elseif family == "notification" then
        s.card = CreateFrame("Frame", nil, s.frame)
        s.card:SetPoint("CENTER"); s.card:SetSize(264, 180)
        s.title = W.Text(s.card, "heading"); s.title:SetPoint("TOP", 0, -12); s.title:SetWidth(250)
        s.title:SetJustifyH("CENTER"); s.title:SetWordWrap(true)
        s.rule = R.Arrival.Rule(s.card, R.ChronicleStyle.palette)
        s.rule:SetPoint("TOP", s.title, "BOTTOM", 0, -10); s.rule:SetWidth(240)
        s.body = W.Text(s.card, "body"); s.body:SetPoint("TOP", s.rule, "BOTTOM", 0, -12)
        s.body:SetWidth(250); s.body:SetJustifyH("CENTER"); s.body:SetWordWrap(true)
        s.detail = W.Text(s.card, "small"); s.detail:SetPoint("TOP", s.body, "BOTTOM", 0, -8)
        s.detail:SetWidth(250); s.detail:SetJustifyH("CENTER"); s.detail:SetWordWrap(true)
        s.choice = "arrival"
    elseif family == "journal" then
        local A = R.ChronicleAppearance
        s.card = CreateFrame("Frame", nil, s.frame, "BackdropTemplate")
        s.card:SetPoint("TOPLEFT", 10, -14); s.card:SetPoint("BOTTOMRIGHT", -10, 14)
        R.ChronicleStyle.Frame(s.card, 266, 210, A.palette)
        R.ChronicleStyle.Header(s.card, 44, A.palette)
        s.title = A.Text(s.card, "GameFontNormal", "title", A.palette.titleText)
        s.title:SetPoint("TOPLEFT", 14, -18); s.title:SetWidth(230); s.title:SetText("Journey Chronicle")
        s.heading = A.Text(s.card, "GameFontNormal", "heading", A.palette.text)
        s.heading:SetPoint("TOPLEFT", s.title, "BOTTOMLEFT", 0, -24); s.heading:SetWidth(230); s.heading:SetText("Arrived in Sample Vale")
        s.body = A.Text(s.card, "GameFontHighlight", "body", A.palette.textDim)
        s.body:SetPoint("TOPLEFT", s.heading, "BOTTOMLEFT", 0, -12); s.body:SetWidth(230)
        s.body:SetText("A place for the moments you choose to keep.")
        s.meta = A.Text(s.card, "GameFontHighlightSmall", "meta", A.palette.stone)
        s.meta:SetPoint("BOTTOMLEFT", 14, 18); s.meta:SetWidth(230); s.meta:SetText("Example entry · no history read")
    elseif family == "navigation" then
        s.nav = R.NavFrame.New(true, "TwichUISettingsNavigationSample")
        s.nav.f:SetParent(s.frame); s.nav.f:SetFrameStrata("DIALOG")
    elseif family == "loot" then
        -- the real card renderer (loot/Cards.lua), drawn from a made-up view; it reads no roll and sends nothing
        s.card = R.LootCards.NewCard(s.frame, { preview = true })
        s.card:SetPoint("CENTER", s.frame, "CENTER", 0, 0)
        s.choice = "manual"
    end
    s.hits = {}
    local function Hit(name, parent, region, page, row, precise)
        local hit = CreateFrame("Button", nil, parent)
        hit:SetAllPoints(region); hit:SetFrameLevel(parent:GetFrameLevel() + 2)
        if not precise then M.MaterialHover(hit) end
        hit:SetScript("OnClick", function()
            if family == "notification" and active == "notifications" then
                if not R.NotifyLook.SetScope(s.choice) then R.NotifyLook.SetScope("shared") end
            end
            R.SettingsUI.Navigate(page, row)
        end)
        R.Interact.Tip(hit, "Adjust this part", "Opens its setting. Clicking the sample changes no saved value.")
        s.hits[name] = hit
        return hit
    end
    if family == "notification" then
        Hit("title", s.card, s.title, "notificationsLook", "notifyLookTitleFont")
        Hit("text", s.card, s.body, "notificationsLook", "notifyLookTextFont")
    elseif family == "journal" then
        Hit("title", s.card, s.title, "chronicleLook", "chronicleHeadingFont")
        Hit("text", s.card, s.body, "chronicleLook", "chronicleFont")
    elseif family == "healer" then
        s.parts, s.byRow, s.componentChoices = {}, {}, {}
        for _, def in ipairs(R.HealerWatchPage.PreviewParts) do
            local id = "healerWatch." .. def.id
            local region = def.region and s.surface[def.region] or s.surface
            local hit = Hit(def.id, s.surface, region, "healerWatch", def.row, true)
            if def.region then hit:SetFrameLevel(s.surface:GetFrameLevel() + 3) end
            hit:SetScript("OnClick", function() C.SelectPart(id) end)
            -- Thin bars and text regions need smaller corner slices than full cards.
            local corner = def.region == "bar" and 1 or (def.region and 3 or 8)
            local rim = R.SettingsCraft.Sheet(hit, "hover-rim", { layer = "OVERLAY", sub = 4, corner = corner })
            local fill = R.SettingsCraft.Sheet(hit, "selection-hot", { layer = "BACKGROUND", corner = corner })
            fill:SetAlpha(.18)
            rim:Hide(); fill:Hide()
            local settings = {}
            local function Setting(rowId)
                local row = R.SettingsKit.rowsById[rowId]
                if row then
                    s.byRow[rowId] = id
                    settings[#settings + 1] = { value = rowId, label = row:GetName() }
                end
            end
            Setting(def.row)
            for _, rowId in ipairs(def.rows or {}) do Setting(rowId) end
            s.parts[id] = { label = def.label, row = def.row, region = region, hit = hit, rim = rim, fill = fill, settings = settings }
            hit:HookScript("OnEnter", function() s.hovered = id; PaintSelection(s) end)
            local function Clear()
                if s.hovered == id then s.hovered = nil; PaintSelection(s) end
            end
            hit:HookScript("OnLeave", Clear)
            hit:HookScript("OnHide", Clear)
            s.componentChoices[#s.componentChoices + 1] = { value = id, label = def.label }
        end
        s.selected = "healerWatch.panel"
        s.selectedRow = s.parts[s.selected].row
    elseif family == "navigation" then Hit("panel", s.nav.f, s.nav.f, "navigationLook", "navigationFrameScale")
    elseif family == "loot" then Hit("card", s.frame, s.card, "lootRolls", "lootRollsScale") end
    scenes[family] = s
    return s
end

-- A child button outside a clipped canvas must not receive clicks there.
local function ClipHit(part)
    local hit, box = part.hit, f.canvas
    if not part.region:IsShown() then hit:Hide(); return end
    hit:Show()
    local l, r, t, b = hit:GetLeft(), hit:GetRight(), hit:GetTop(), hit:GetBottom()
    local bl, br, bt, bb = box:GetLeft(), box:GetRight(), box:GetTop(), box:GetBottom()
    if not (l and r and t and b and bl and br and bt and bb) then return end
    local ratio = box:GetEffectiveScale() / hit:GetEffectiveScale()
    local x1, x2 = math.max(l, bl * ratio), math.min(r, br * ratio)
    local y1, y2 = math.max(b, bb * ratio), math.min(t, bt * ratio)
    if x1 >= x2 or y1 >= y2 then hit:Hide(); return end
    hit:SetHitRectInsets(x1 - l, r - x2, t - y2, y1 - b)
end

local function HealerScene(s)
    local watcher = R.HealerWatcher
    local choices, key = {}, watcher.Scenario()
    for _, entry in ipairs(R.HealerLogic.SCENARIOS) do choices[#choices + 1] = { value = entry[1], label = entry[2] } end
    if s.sequenceIndex then key = HEALER_SEQUENCE[s.sequenceIndex] end
    local label = key
    for _, choice in ipairs(choices) do if choice.value == key then label = choice.label end end
    f.pick:SetChoices(choices); f.pick:SetValue(key, label)

    local cfg = watcher.Config()
    local maxW, maxH = f.canvas:GetWidth() - 24, f.canvas:GetHeight() - 20
    if s.zoom ~= "fit" then
        local values = {}
        for k, v in pairs(cfg) do values[k] = v end
        local worldScale = UIParent:GetEffectiveScale() / f.canvas:GetEffectiveScale()
        values.scale = cfg.scale * worldScale * (s.zoom == "half" and .5 or 1)
        cfg, maxW, maxH = values, math.huge, math.huge
    end
    local w, h, scale = R.HealerDisplay.DrawSurface(s.surface, watcher.ScenarioView(key), cfg, maxW, maxH)
    for _, part in pairs(s.parts) do ClipHit(part) end
    f.component:SetChoices(s.componentChoices)
    PaintSelection(s)
    for _, zoom in ipairs(ZOOM) do if zoom.value == s.zoom then f.zoom:SetValue(s.zoom, zoom.label) end end
    for _, bg in ipairs(BACKGROUND) do if bg.value == s.background then f.background:SetValue(bg.value, bg.label) end end
    f.backdropSample:SetShown(s.background ~= "dark")
    if s.background == "bright" then
        local color = W.pal.stone
        f.backdropSample:SetColorTexture(color[1], color[2], color[3], 1)
    elseif s.background == "landscape" then
        f.backdropSample:SetTexture(R.PATH .. [[media\reminders\preview-landscape.tga]])
    end
    f.scrub:SetValue(s.sequenceIndex or 1)
    local playback = s.sequence:IsPlaying() and "pause" or (s.sequenceIndex == #HEALER_SEQUENCE and "replay" or "play")
    f.play.text:SetText((playback:gsub("^%l", string.upper)))
    if f.playGlyph then f.playGlyph(playback) end
    f.sub:SetText("Healer Watch · simulated scenario")
    local clipped = w * scale > f.canvas:GetWidth() or h * scale > f.canvas:GetHeight()
    local wording = s.sequenceIndex and ("Sequence %d of %d. "):format(s.sequenceIndex, #HEALER_SEQUENCE) or ""
    f.caption:SetText(wording .. "Sample readings only." .. (clipped and " Edges clipped; choose Fit." or ""))
end

local EXAMPLES = {
    arrival = { "Sample Vale", "A made-up place for previews", "New places, at a glance" },
    training = { "New Training Available", "Example ability · Rank 2", "Visit a class trainer" },
    friend = { "A friend comes online", "Example character", "Made-up friend, no roster read" },
    welcome = { "Welcome Back", "Last noted: Sample Vale", "Example bookmark, no history read" },
    partydeath = { "Party member fallen", "Example healer", "Made-up party member" },
}

function C.Refresh()
    if updating then return end
    local UI = R.SettingsUI
    if not (active and f and f:IsShown() and UI and UI.IsPageActive(active)) then return end
    local view = UI.View(active)
    if view then C.Update(view) end
end
function C.Update(view)
    local key, UI = view.page.key, R.SettingsUI
    local family = families[key]
    if not (family and UI and UI.IsPageActive(key)) then return end
    -- The artwork chooser owns this companion position until its session closes.
    if R.SettingsArtworkPicker and R.SettingsArtworkPicker.Shown() then C.Hide(); return end
    if view.sampleButton then view.sampleButton.text:SetText(muted[family] and "Show sample" or "Hide sample") end
    if muted[family] then C.Hide(); return end
    local pt = R.Perf.on and R.Perf.Start("settings.companion")
    updating = true
    if not f then Build() end
    current, active = family, key
    if family == "healer" and not f.component then BuildInspector() end
    for other, scene in pairs(scenes) do if other ~= family then scene.frame:Hide() end end
    local s = Scene(family); s.frame:Show()
    local picks = family == "notification" or family == "healer" or family == "loot"
    local inspecting = s.parts ~= nil
    if f.component then
        for _, control in ipairs({ f.component, f.setting, f.zoom, f.background, f.play, f.scrub }) do control:SetShown(inspecting) end
        f.backdropSample:Hide()
    end
    if inspecting then f.companionHeight = nil else f.companionHeight = 490 end
    f:SetHeight(inspecting and 575 or 490)
    f.canvas:SetHeight(inspecting and 239 or 238)
    f.pick:SetShown(picks)
    f.canvas:ClearAllPoints()
    f.canvas:SetPoint("TOPLEFT", PAD, picks and -116 or -78)
    f:Show()
    R.RemindersPreview.Place(f)
    if family == "healer" then
        HealerScene(s)
    elseif family == "notification" then
        local NL = R.NotifyLook
        if key == "notifications" and s.task ~= view.task then
            s.choice = ({ Arrivals = "arrival", Training = "training", Friends = "friend", Party = "partydeath" })[view.task] or s.choice
            s.task = view.task
        end
        local choices = {}
        for _, info in ipairs(R.Notify.Kinds()) do choices[#choices + 1] = { value = info.kind, label = info.label } end
        local label = s.choice
        for _, choice in ipairs(choices) do if choice.value == s.choice then label = choice.label end end
        f.pick:SetChoices(choices); f.pick:SetValue(s.choice, label)
        local scope = key == "notificationsLook" and NL.Scope() or s.choice
        local example = EXAMPLES[scope] or EXAMPLES[s.choice] or EXAMPLES.arrival
        for i, fs in ipairs({ s.title, s.body, s.detail }) do
            fs:SetText(example[i]); NL.Style(scope, fs, { role = ({ "title", "body", "detail" })[i],
                path = i == 1 and R.Arrival.FONT_TITLE or R.Arrival.FONT_LINE, size = i == 1 and 23 or 15,
                fallback = i == 1 and "ZoneTextFont" or "GameFontHighlight" })
        end
        NL.PaintRule(scope, s.rule, 1)
        NL.Fit(scope, s.card, { top = s.title, bottom = s.detail, width = 250 })
        f.sub:SetText("Notifications · " .. (scope == "shared" and "shared look" or (NL.LABELS[scope] or "sample")))
        f.caption:SetText("Click the text to adjust it. Compact style sample; Try it shows the full card in its real position. Always silent, even while disabled.")
    elseif family == "loot" then
        local LC = R.LootCards
        local choices = {}
        for _, e in ipairs(LC.SAMPLES) do choices[#choices + 1] = { value = e[1], label = e[2] } end
        local label = s.choice
        for _, choice in ipairs(choices) do if choice.value == s.choice then label = choice.label end end
        f.pick:SetChoices(choices); f.pick:SetValue(s.choice, label)
        local page = R.LootRulesPage
        local rule = key == "lootRules" and page and page.Selected and page.Selected() or nil
        if key == "lootRules" and (s.task ~= key or (rule and rule.action == "none" and s.choice == "auto")) then
            s.choice = rule and rule.action == "none" and "manual" or "auto"; s.task = key
            label = s.choice == "manual" and "Waiting for your choice" or "A rule is about to roll"; f.pick:SetValue(s.choice, label)
        end
        if key ~= "lootRules" then s.task = nil end
        local h = LC.Draw(s.card, LC.SampleView(s.choice, rule))
        local fit = math.min(1, (WIDTH - PAD * 2 - 8) / 384, (238 - 12) / h)
        s.card:SetScale(fit)
        f.sub:SetText("Loot Rolls · sample card")
        f.caption:SetText("Click the card to adjust how it looks. A made-up item and rolls, drawn with your settings: nothing is rolled, no group or loot is read, and it never appears on its own.")
    elseif family == "journal" then
        local A = R.ChronicleAppearance
        A.Sync(); A.Prepare(); A.Surface(s.card)
        R.ChronicleStyle.PaintHeader(s.card, A.palette, 4, 44)
        local recording = R:Enabled("chronicle")
        local title = not recording and "A note of your own" or R:Enabled("chronicleZones") and "Arrived in Sample Vale"
            or R:Enabled("chronicleLevels") and "Reached a new level" or "An example journal entry"
        s.heading:SetText(title)
        f.sub:SetText("Journey Chronicle · example entry")
        f.caption:SetText((recording and "Automatic entries on. " or "Notes only. ") .. "Click the text to adjust its look. Example text; no entries or notes are read or written.")
    else
        s.nav:Style(); s.nav:Update(R.NavFrame.SAMPLE)
        local n = s.nav.f
        n:SetScale(math.min(n:GetScale(), 264 / n:GetWidth(), 214 / n:GetHeight()))
        n:ClearAllPoints(); n:SetPoint("CENTER", s.frame, "CENTER"); s.nav:Show()
        f.sub:SetText("Navigation · sample directions")
        f.caption:SetText("Click the sample to adjust its size. Real frame renderer, fitted here; no route is started or changed. Display keeps the placement and arrow previews.")
    end
    f.connector:SetShown(f.placement ~= "overlay")
    f.connector:ClearAllPoints()
    f.connector:SetPoint(f.placement == "left" and "LEFT" or "RIGHT", f, f.placement == "left" and "RIGHT" or "LEFT", 0, -80)
    if pt then R.Perf.Stop(pt) end
    updating = false
end

if R.OnSettingsClosed then R.OnSettingsClosed(C.Hide) end
if R.Profiles and R.Profiles.OnChange then
    R.Profiles.OnChange(function()
        local s = scenes.healer
        if s and s.sequence then s.sequence:Reset() end
    end)
end
for _, model in ipairs({ R.HealerWatch, R.NavPrefs, R.ChronicleAppearance }) do
    if model and model.Subscribe then model.Subscribe(C.Refresh) end
end
