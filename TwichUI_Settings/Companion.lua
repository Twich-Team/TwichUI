-- One settings-only sample workspace. It never pins a live notification, starts navigation, reads journal entries
-- or enables a feature. Feature renderers/style APIs draw private surfaces; only the open page may refresh them.
local R = TwichUI
local W, M = R.SettingsWidgets, R.SettingsMaterial
local C = {}
R.SettingsCompanion = C
local families = { notifications = "notification", notificationsLook = "notification", healerWatch = "healer",
    chronicle = "journal", chronicleLook = "journal", navigation = "navigation", navigationLook = "navigation",
    lootRolls = "loot", lootRules = "loot", classBars = "classbars", classBarsLayout = "classbars",
    classBarsLook = "classbars", classBarsEffects = "classbars", classPortrait = "portrait", echoesOfFaith = "echoes", adventureTrackerLook = "tracker" }
local scenes, muted, detached = {}, {}, {}
local f, active, current, updating
local WIDTH, PAD = 318, 16
local HEALER_SEQUENCE = { "normal", "low", "critical", "drinking", "normal" }
local ZOOM = { { value = "fit", label = "Fit" }, { value = "actual", label = "Actual size" },
    { value = "half", label = "50%" } }
local BACKGROUND = { { value = "dark", label = "Dark" }, { value = "bright", label = "Bright" },
    { value = "landscape", label = "Landscape" } }

function C.Supports(key)
    local family = families[key]
    if family == "tracker" then return R.Adventure and R.Adventure.Tracker and R.Adventure.Tracker.Look ~= nil end
    return family ~= nil
end
function C.Frame() return f end
function C.Active() return active end
function C.SceneCount() local n = 0; for _ in pairs(scenes) do n = n + 1 end; return n end
function C.Hits() return current and scenes[current] and scenes[current].hits end
function C.ComparisonCount()
    local count = 0
    local scene = active == "healerWatch" and scenes.healer
    for _, tile in ipairs(scene and scene.examples or {}) do if tile:IsVisible() then count = count + 1 end end
    return count
end

local function ActiveScene(page)
    if not active or (page and active ~= page) then return nil end
    return scenes[current]
end

local function PaintSelection(s)
    if not s then return end
    if not s.parts then
        for id, hit in pairs(s.hits or {}) do
            if hit.selection then hit.selection:SetShown(id == (s.hovered or s.selected)) end
        end
        return
    end
    local selected = s.parts[s.selected]
    for id, part in pairs(s.parts) do
        local on = id == (s.hovered or s.selected)
        part.rim:SetShown(on)
        part.fill:SetShown(on)
    end
    if not selected then return end
    f.component:SetValue(s.selected, selected.label)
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
    local id = s and ((s.byRow and s.byRow[row]) or (s.hitRows and s.hitRows[row]))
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
        local id = s and ((s.byRow and s.byRow[row]) or (s.hitRows and s.hitRows[row]))
        if id then s.hovered = id; PaintSelection(s) end
    end)
    local function Clear()
        local s = ActiveScene(page)
        local id = s and ((s.byRow and s.byRow[row]) or (s.hitRows and s.hitRows[row]))
        if id and s.hovered == id then s.hovered = nil; PaintSelection(s) end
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
    f.dock = W.Button(f, "Dock beside", 108, "secondary", function()
        local view = active and R.SettingsUI.View(active)
        if not view then return end
        detached[current] = f.placement == "inline"
        R.SettingsUI.Layout(view)
    end)
    f.dock:SetPoint("RIGHT", f.close, "LEFT", -6, 0)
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
        local enable = current == "healer" and "healerWatch" or current == "classbars" and "classBars" or current == "echoes" and "echoesOfFaith"
        if enable and not R:Enabled(enable) then R.SettingsUI.Navigate(enable, enable); return end
        local key = current == "notification" and "notificationsLook" or current == "journal" and "chronicleLook"
            or current == "navigation" and "navigationLook" or current == "loot" and "lootRolls"
            or current == "classbars" and "classBarsLook" or current == "portrait" and "classPortrait" or current == "echoes" and "echoesOfFaith" or current == "tracker" and "adventureTracker" or "healerWatch"
        R.SettingsUI.Navigate(key)
        local view = R.SettingsUI.View(key)
        if current == "healer" and view and view.taskButtons then
            for i, task in ipairs(view.tasks) do if task[1] == "Appearance" then view.taskButtons[i]:Click(); break end end
        end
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
    if s then
        s.hovered = nil
        s.frame:Hide()
    end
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
        s.examples = {}
        for _, state in ipairs({ { "normal", "Normal mana" }, { "low", "Low mana" }, { "critical", "Critical mana" } }) do
            local key = state[1]
            local tile = R.SettingsDesign.ChoiceTile(s.frame, state[2], 220, 100, function()
                s.sequence:Reset()
                R.HealerWatcher.SetScenario(key)
                C.Refresh()
            end)
            tile.text:ClearAllPoints(); tile.text:SetPoint("TOP", 0, -7)
            tile.sample = R.HealerDisplay.NewSurface(tile)
            tile.sample:SetPoint("CENTER", 0, -10)
            tile.key = key
            s.examples[#s.examples + 1] = tile
        end
        s.surface:SetFrameLevel(s.frame:GetFrameLevel() + 4)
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
        s.card:SetPoint("CENTER"); s.card:SetSize(266, 210)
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
    elseif family == "tracker" then
        local A = R.Adventure
        s.choice = "During run"
        s.skin = CreateFrame("Frame", nil, s.frame, "BackdropTemplate")
        s.skin:SetPoint("CENTER")
        s.face = R.CraftLook.PanelFace(s.skin, "walnut")
        s.custom = CreateFrame("Frame", nil, s.skin, "BackdropTemplate")
        s.custom:SetAllPoints()
        s.view = A.TrackerLayout.View(s.skin, nil, A.Tracker.StyleSampleText)
        s.view:SetPoint("CENTER")
    elseif family == "classbars" then
        s.group = CreateFrame("Frame", nil, s.frame)
        s.group:SetPoint("CENTER")
        s.bars, s.choice = {}, "part"
        local class = select(2, UnitClass("player"))
        for _, slot in ipairs(R.ClassBars.SlotsFor(class)) do
            s.bars[#s.bars + 1] = R.ClassBarFrame.New(s.group, slot)
        end
    elseif family == "echoes" then
        s.choice = "3"
        s.ornament = CreateFrame("Frame", nil, s.frame)
        s.ornament:SetPoint("CENTER")
        s.border = s.ornament:CreateTexture(nil, "ARTWORK")
        s.border:SetAllPoints()
        s.gems = {}
        for i = 1, 5 do s.gems[i] = s.ornament:CreateTexture(nil, "OVERLAY") end
        s.iconFrame = CreateFrame("Frame", nil, s.frame, "BackdropTemplate")
        s.iconFrame:SetPoint("CENTER"); s.iconFrame:SetSize(56, 56)
        M.PanelFace(s.iconFrame, "canvas")
        s.icon = s.iconFrame:CreateTexture(nil, "ARTWORK")
        s.icon:SetPoint("TOPLEFT", 3, -3); s.icon:SetPoint("BOTTOMRIGHT", -3, 3)
        s.icon:SetTexture(R.EchoesSpell.FALLBACK_ICON)
        s.charges = W.Text(s.iconFrame, "heading"); s.charges:SetPoint("BOTTOMRIGHT", -4, 4)
        s.note = W.Text(s.frame, "body"); s.note:SetPoint("BOTTOM", 0, 8)
    elseif family == "portrait" then
        s.portrait = R.SettingsPreviews.Portrait(s.frame, 66)
        s.portrait:SetPoint("CENTER")
        s.art = s.frame:CreateTexture(nil, "OVERLAY")
    elseif family == "loot" then
        -- the real card renderer (loot/Cards.lua), drawn from a made-up view; it reads no roll and sends nothing
        s.card = R.LootCards.NewCard(s.frame, { preview = true })
        s.card:SetPoint("CENTER", s.frame, "CENTER", 0, 0)
        s.choice = "manual"
    end
    s.hits, s.hitRows = {}, {}
    local function Hit(name, parent, region, page, row, precise)
        local hit = CreateFrame("Button", nil, parent)
        hit:SetAllPoints(region); hit:SetFrameLevel(parent:GetFrameLevel() + 2)
        if not precise then
            M.MaterialHover(hit)
            hit.selection = R.SettingsCraft.Sheet(hit, "hover-rim", { layer = "OVERLAY", sub = 4, corner = 3 })
            hit.selection:Hide()
            s.hitRows[row] = name
        end
        hit:SetScript("OnClick", function()
            s.selected, s.hovered = name, nil
            PaintSelection(s)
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
        s.selected = "healerWatch.bar"
        s.selectedRow = s.parts[s.selected].row
    elseif family == "tracker" then
        Hit("panel", s.skin, s.skin, "adventureTrackerLook", "adventureTrackerCustomLook")
    elseif family == "classbars" then
        for _, bar in ipairs(s.bars) do
            local key = bar.slot:sub(1, 1):upper() .. bar.slot:sub(2)
            Hit(bar.slot, bar.frame, bar.frame, "classBarsLayout", "classBars" .. key .. "Width")
            Hit(bar.slot .. "Text", bar.textHolder, bar.text, "classBarsLook", "classBars" .. key .. "Text")
        end
        for _, row in ipairs({ "classBarsScale", "classBarsOpacity", "classBarsTexture", "classBarsFillStyle", "classBarsColorSource" }) do s.hitRows[row] = "primary" end
        for _, row in ipairs({ "classBarsFont", "classBarsFontSize", "classBarsTextPlace", "classBarsTextColor" }) do s.hitRows[row] = "primaryText" end
    elseif family == "echoes" then
        Hit("theme", s.ornament, s.ornament, "echoesOfFaith", "echoesTheme")
        Hit("slots", s.iconFrame, s.iconFrame, "echoesOfFaith", "echoesSlotDisplay")
    elseif family == "portrait" then Hit("art", s.frame, s.art, "classPortrait", "classPortraitartwork")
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

    local configured = watcher.Config()
    local cfg = {}
    for k, v in pairs(configured) do cfg[k] = v end
    local maxW, maxH = f.canvas:GetWidth() - 16, f.canvas:GetHeight() - 16
    local comparison = s.zoom == "fit" and maxW >= 650 and (key == "normal" or key == "low" or key == "critical")
    local selectedTile
    s.surface:ClearAllPoints()
    if s.zoom == "fit" then
        cfg.scale = math.min(configured.scale * 1.25, 150)
    else
        local worldScale = UIParent:GetEffectiveScale() / f.canvas:GetEffectiveScale()
        cfg.scale = configured.scale * worldScale * (s.zoom == "half" and .5 or 1)
        maxW, maxH = math.huge, math.huge
    end
    for i, tile in ipairs(s.examples) do
        tile:SetShown(comparison)
        if comparison then
            local width = math.floor((f.canvas:GetWidth() - 24) / 3)
            tile:ClearAllPoints(); tile:SetPoint("TOPLEFT", s.frame, "TOPLEFT", 4 + (i - 1) * (width + 8), -4)
            tile:SetSize(width, f.canvas:GetHeight() - 8)
            tile.text:SetWidth(width - 12)
            tile:SetSelected(tile.key == key)
            tile.sample:SetShown(tile.key ~= key)
            if tile.key == key then
                selectedTile = tile
                maxW, maxH = width - 14, tile:GetHeight() - 30
            else
                R.HealerDisplay.DrawSurface(tile.sample, watcher.ScenarioView(tile.key), cfg, width - 14, tile:GetHeight() - 30)
            end
        end
    end
    if selectedTile then s.surface:SetPoint("CENTER", selectedTile, "CENTER", 0, -10)
    else s.surface:SetPoint("CENTER", s.frame, "CENTER") end
    local w, h, scale = R.HealerDisplay.DrawSurface(s.surface, watcher.ScenarioView(key), cfg, maxW, maxH)
    for _, part in pairs(s.parts) do ClipHit(part) end
    f.component:SetChoices(s.componentChoices)
    PaintSelection(s)
    for _, zoom in ipairs(ZOOM) do if zoom.value == s.zoom then f.zoom:SetValue(s.zoom, zoom.label) end end
    f.backdropSample:Hide()
    f.scrub:SetValue(s.sequenceIndex or 1)
    local playback = s.sequence:IsPlaying() and "pause" or (s.sequenceIndex == #HEALER_SEQUENCE and "replay" or "play")
    f.play.text:SetText((playback:gsub("^%l", string.upper)))
    if f.playGlyph then f.playGlyph(playback) end
    f.sub:SetText(comparison and "Select a state or click a component" or "Sample values · click a component")
    scale = s.surface:GetScale()
    local percent = math.floor(100 * scale * f.canvas:GetEffectiveScale() / UIParent:GetEffectiveScale() / (configured.scale / 100) + .5)
    local clipped = w * scale > f.canvas:GetWidth() or h * scale > f.canvas:GetHeight()
    f.caption:SetText(("%d%% of actual size"):format(percent) .. (clipped and " · choose Fit" or ""))
end

local EXAMPLES = {
    arrival = { "Sample Vale", "A made-up place for previews", "New places, at a glance" },
    training = { "New Training Available", "Example ability · Rank 2", "Visit a class trainer" },
    friend = { "A friend comes online", "Example character", "Made-up friend, no roster read" },
    welcome = { "Welcome Back", "Last noted: Sample Vale", "Example bookmark, no history read" },
    partydeath = { "Party member fallen", "Example healer", "Made-up party member" },
}

-- Reserve space before laying out rows so deep links land below the sample.
function C.Layout(view, top, pinned)
    local family = families[view.page.key]
    if not family then return 0 end
    local win = R.SettingsUI.Frame()
    local scale = win:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local dockHeight = family == "healer" and 284 or 490
    local dockScale = math.min(scale, (UIParent:GetWidth() - 24) / WIDTH, (UIParent:GetHeight() - 24) / dockHeight)
    view.canDock = win:GetWidth() * scale + (WIDTH + 8) * dockScale <= UIParent:GetWidth() - 24
    view.sampleTop, view.sampleHeight, view.samplePinned = top, nil, pinned
    -- On short windows dock when possible to preserve a useful editor viewport.
    local available = win:GetHeight() - top - 160
    local short = pinned and available < (family == "healer" and 234 or 310)
    -- Keep a usable viewport at the minimum window size. If no dock fits, use
    -- the existing closeable overlay and preserve the full preview aspect.
    view.sampleForcedFloat = short and available < (family == "healer" and 170 or 225)
    if muted[family] or view.sampleForcedFloat or (view.canDock and (detached[family] == true or (short and detached[family] == nil))) then return 0 end
    if family == "healer" and view.task == "Try it" then return 0 end
    view.sampleHeight = family == "healer" and 192 or (family == "journal" or family == "loot") and 250 or 210
    -- A very short or narrow client can still edit via the sample visibility button.
    if pinned and short and not view.canDock then view.sampleHeight = family == "healer" and 180 or 210 end
    return view.sampleHeight + 10
end

-- Reuse the same private scene and inspector in both placements.
local function FitScale(w, h, limit)
    return math.min(limit, (f.canvas:GetWidth() - 24) / math.max(w, 1), (f.canvas:GetHeight() - 20) / math.max(h, 1))
end

local function PlaceSample(view, inspecting, picks)
    local inline = view.sampleHeight ~= nil
    local function At(control, x, y)
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
    end
    f:ClearAllPoints()
    f.dock:SetShown(view.canDock == true and not view.sampleForcedFloat)
    f.dock.text:SetText(inline and "Dock beside" or "Show inline")
    local enable = current == "healer" and "healerWatch" or current == "classbars" and "classBars" or current == "echoes" and "echoesOfFaith"
    local disabled = enable and not R:Enabled(enable)
    f.jump:SetShown(disabled or ((not inspecting or not inline) and current ~= "portrait" and current ~= "echoes"))
    if disabled then f.jump.text:SetText("Open enable setting") end
    f:SetToplevel(not inline)
    f:SetClampedToScreen(not inline)
    if current == "healer" then
        f.setting:Hide(); f.background:Hide(); f.scrub:Hide(); f.jump:Hide()
        if inline then
            if f.placement ~= "inline" then R.RemindersPreview.RestoreAnchor() end
            local parent = view.samplePinned and view.chrome or view.frame
            f:SetParent(parent); f:SetFrameStrata(parent:GetFrameStrata()); f:SetFrameLevel(parent:GetFrameLevel() + 3)
            f:SetScale(1); f:SetSize(view.w, view.sampleHeight)
            f:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -view.sampleTop)
            f.placement = "inline"
            At(f.title, PAD, 10); At(f.sub, 112, 14); f.sub:SetWidth(math.max(120, view.w - 288))
            At(f.canvas, PAD, 38); f.canvas:SetSize(view.w - PAD * 2, view.sampleHeight - 74)
            local bottom = view.sampleHeight - 32
            f.pick:SetWidth(154); At(f.pick, PAD, bottom)
            f.zoom:SetWidth(110); At(f.zoom, PAD + 160, bottom)
            f.play:SetWidth(82); At(f.play, PAD + 276, bottom)
            f.component:SetWidth(math.max(96, math.min(174, view.w - PAD * 2 - 370))); At(f.component, PAD + 364, bottom)
            f.caption:SetWidth(math.max(1, view.w - 580)); At(f.caption, PAD + 548, bottom + 4)
            f.caption:SetShown(view.w >= 790)
        else
            f:SetParent(UIParent); f:SetFrameStrata("DIALOG"); f:SetFrameLevel(UIParent:GetFrameLevel() + 3)
            f:SetSize(WIDTH, 284); f.companionHeight = nil
            At(f.title, PAD, 12); At(f.sub, PAD, 39); f.sub:SetWidth(WIDTH - PAD * 2)
            At(f.canvas, PAD, 64); f.canvas:SetSize(WIDTH - PAD * 2, 118)
            f.pick:SetWidth(152); At(f.pick, PAD, 194)
            f.zoom:SetWidth(118); At(f.zoom, PAD + 160, 194)
            f.play:SetWidth(84); At(f.play, PAD, 228)
            f.component:SetWidth(186); At(f.component, PAD + 92, 228)
            f.caption:SetWidth(WIDTH - PAD * 2); At(f.caption, PAD, 262); f.caption:Show()
            R.RemindersPreview.Place(f)
        end
        return
    end
    At(f.title, PAD, 16); At(f.sub, PAD, 43); f.caption:Show()
    f.pick:SetWidth(WIDTH - PAD * 2)
    if inline then
        if f.placement ~= "inline" then R.RemindersPreview.RestoreAnchor() end
        local parent = view.samplePinned and view.chrome or view.frame
        f:SetParent(parent)
        f:SetFrameStrata(parent:GetFrameStrata())
        f:SetFrameLevel(parent:GetFrameLevel() + 3)
        f:SetScale(1)
        f:SetSize(view.w, view.sampleHeight)
        f:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -view.sampleTop)
        f.placement = "inline"
        local right = view.w - WIDTH + PAD
        local canvasWidth = right - PAD * 2
        local start = 65
        local step = view.sampleHeight < 270 and 29 or 34
        At(f.canvas, PAD, start)
        f.canvas:SetSize(canvasWidth, view.sampleHeight - (inspecting and 110 or 79))
        At(f.pick, right, start)
        if inspecting then
            At(f.zoom, right, start + step)
            At(f.play, right, start + step * 2)
            At(f.component, right, start + step * 3)
            At(f.setting, right, start + step * 4)
            At(f.caption, PAD + 2, view.sampleHeight - 42)
            f.caption:SetWidth(canvasWidth - 4)
        else
            At(f.caption, right, picks and 104 or 66)
            f.caption:SetWidth(WIDTH - PAD * 2)
        end
        At(f.jump, right, view.sampleHeight - 34)
    else
        f:SetParent(UIParent)
        f:SetFrameStrata("DIALOG")
        f:SetFrameLevel(UIParent:GetFrameLevel() + 3)
        f:SetSize(WIDTH, inspecting and 575 or 490)
        -- Scale the complete scene to the screen rather than shortening its fixed inspector.
        f.companionHeight = nil
        At(f.pick, PAD, 78)
        At(f.canvas, PAD, picks and 116 or 78)
        f.canvas:SetSize(WIDTH - PAD * 2, inspecting and 239 or 238)
        At(f.caption, PAD + 2, (picks and 116 or 78) + f.canvas:GetHeight() + 12)
        f.caption:SetWidth(WIDTH - PAD * 2 - 4)
        if inspecting then
            At(f.zoom, PAD, 395)
            At(f.play, PAD, 427)
            At(f.component, PAD, 461)
            At(f.setting, PAD, 491)
        end
        At(f.jump, PAD, f:GetHeight() - 46)
        R.RemindersPreview.Place(f)
    end
end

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
    if not (C.Supports(key) and UI and UI.IsPageActive(key)) then return end
    -- The artwork chooser owns this companion position until its session closes.
    if R.SettingsArtworkPicker and R.SettingsArtworkPicker.Shown() then C.Hide(); return end
    if view.sampleButton then view.sampleButton.text:SetText(muted[family] and "Show sample" or "Hide sample") end
    local ownPreview = family == "healer" and view.task == "Try it"
    if view.sampleButton then view.sampleButton:SetShown(not ownPreview) end
    if muted[family] or ownPreview then C.Hide(); return end
    local pt = R.Perf.on and R.Perf.Start("settings.companion")
    updating = true
    if not f then Build() end
    if active and current ~= family then C.Hide() end
    current, active = family, key
    if family == "healer" and not f.component then BuildInspector() end
    for other, scene in pairs(scenes) do if other ~= family then scene.frame:Hide() end end
    local s = Scene(family); s.frame:Show()
    local picks = family == "notification" or family == "healer" or family == "loot" or family == "classbars" or family == "echoes" or family == "tracker"
    local inspecting = s.parts ~= nil
    if f.component then
        for _, control in ipairs({ f.component, f.setting, f.zoom, f.background, f.play, f.scrub }) do control:SetShown(inspecting) end
        f.backdropSample:Hide()
    end
    f.pick:SetShown(picks)
    f.jump.text:SetText("Adjust appearance")
    PlaceSample(view, inspecting, picks)
    f:Show()
    if family == "healer" then
        HealerScene(s)
    elseif family == "tracker" then
        local A = R.Adventure
        local L, Store, T = A.TrackerLayout, A.Store, A.Tracker
        local choices = {}
        for _, stage in ipairs(L.SAMPLE_STAGES) do choices[#choices + 1] = { value = stage, label = stage } end
        f.pick:SetChoices(choices); f.pick:SetValue(s.choice, s.choice)
        local w, h = s.view:Paint(L.Get("floating"), L.Preview(s.choice), math.max(1, f.canvas:GetWidth() - 24))
        local padding = Store.Get("trackerPadding")
        w, h = w + padding * 2, h + padding * 2
        s.skin:SetSize(w, h)
        local custom = Store.Get("trackerCustomLook")
        s.custom:SetShown(custom)
        L.Backdrop(s.face, custom and 0 or Store.Get("trackerOpacity") / 100)
        if custom and T.Look then
            T.Look.Apply(s.custom)
            if R.FrameLook then R.FrameLook.Frame(s.custom, T.Look, Store.Get("trackerFrameScale")) end
        end
        s.skin:SetScale(FitScale(w, h, 2))
        f.sub:SetText("Dungeon Tracker · simulated run")
        f.caption:SetText("Your current floating layout, filled with an example run. Click the frame to edit its appearance; the Tracker designer changes its components.")
        f.jump.text:SetText("Edit tracker layout")
    elseif family == "classbars" then
        local CB, CBR = R.ClassBars, R.ClassBarResources
        local sampleChoices = { { value = "part", label = "Partly filled" }, { value = "full", label = "Full" }, { value = "empty", label = "Empty" } }
        f.pick:SetChoices(sampleChoices)
        for _, choice in ipairs(sampleChoices) do if choice.value == s.choice then f.pick:SetValue(choice.value, choice.label) end end
        local class = select(2, UnitClass("player"))
        local token = CBR.Plain(select(2, UnitPowerType("player"))) or "MANA"
        local maxW, h = 1, 0
        local gap = CB.Get("gap")
        local placement = CB.Get("placement")
        local above = placement == "above"
        for i = 1, #s.bars do
            local bar = s.bars[above and (#s.bars + 1 - i) or i]
            local key = bar.slot == "secondary" and "COMBO_POINTS" or bar.slot == "tertiary" and "MANA" or token
            local kind = bar.slot == "secondary" and "segmented" or "continuous"
            local style = CB.Style(bar.slot, { key = key, kind = kind }, class)
            bar:Configure(style)
            local max = kind == "segmented" and 5 or 100
            local value = s.choice == "full" and max or s.choice == "empty" and 0 or kind == "segmented" and 3 or 70
            bar:SetState(value, max, true)
            local show = CB.Get(bar.slot .. "On")
            bar:SetShown(show)
            s.hits[bar.slot .. "Text"]:SetShown(bar.text:IsShown())
            if show then
                if placement == "separate" and i == 2 and h > 0 then h = h + 18 end
                bar.frame:ClearAllPoints()
                bar.frame:SetPoint("TOP", s.group, "TOP", 0, -h)
                maxW = math.max(maxW, bar.frame:GetWidth()); h = h + bar.frame:GetHeight() + gap
            end
        end
        h = math.max(1, h - gap)
        s.group:SetSize(maxW, h)
        s.group:SetScale(FitScale(maxW, h, CB.Get("scale") / 100 * 2.5))
        s.group:SetAlpha(CB.Get("opacity") / 100)
        f.sub:SetText("Class resource bars · simulated values")
        f.caption:SetText("Click a bar or its label to edit. Use Place and preview for actual screen placement." .. (placement == "separate" and " Separate positions are shown together here." or ""))
    elseif family == "echoes" then
        local C, D = R.EchoesConfig, R.EchoesDawn
        local choices = { { value = "5", label = "Five charges" }, { value = "3", label = "Three charges" }, { value = "1", label = "Last charge" }, { value = "0", label = "No charges" } }
        f.pick:SetChoices(choices)
        for _, choice in ipairs(choices) do if choice.value == s.choice then f.pick:SetValue(choice.value, choice.label) end end
        local dawn = D and C.Get("theme") == "dawnweaver"
        local charges = tonumber(s.choice) or 3
        local canvas = math.min(f.canvas:GetWidth() - 16, f.canvas:GetHeight() - 26)
        s.ornament:SetSize(canvas, canvas)
        s.ornament:SetShown(dawn); s.iconFrame:SetShown(not dawn)
        if dawn then
            s.border:SetTexture(D.Path("border", canvas * D.Ppu(s.ornament)))
            local g = D.G
            for i, gem in ipairs(s.gems) do
                local point = g.pips[i]
                local size = g.gem * canvas / g.canvas
                gem:SetSize(size, size); gem:ClearAllPoints()
                gem:SetPoint("CENTER", s.ornament, "TOPLEFT", point[1] * canvas / g.canvas, -point[2] * canvas / g.canvas)
                gem:SetTexture(D.Path("gem", size * D.Ppu(s.ornament)))
                gem:SetShown(i <= charges)
            end
        end
        s.charges:SetText(tostring(charges))
        s.note:SetText(charges == 0 and "No prayer active" or ("%d charges · simulated"):format(charges))
        f.sub:SetText("Prayer of Mending · artwork sample")
        f.caption:SetText(dawn and "Dawnweaver ornaments for native aura slots. Choose the simulated charge count, or use Dawnweaver preview for the full effect demo." or "Example Prayer of Mending icon and charge count. Choose Dawnweaver to inspect the ornamental theme.")
    elseif family == "portrait" then
        local CP, D = R.ClassPortrait, R.ClassPortraitDisplay
        local class = D.Class() or select(2, UnitClass("player"))
        local path = CP.TexturePath(class)
        local size, x, y = CP.Placement(class, 66, 66)
        s.art:Hide()
        if size and path then
            local fit = FitScale(math.max(66, size + 2 * math.abs(x)), math.max(66, size + 2 * math.abs(y)), 2.5)
            s.portrait:SetSize(66 * fit, 66 * fit)
            s.art:SetTexture(path)
            s.art:SetSize(size * fit, size * fit)
            s.art:ClearAllPoints()
            s.art:SetPoint("CENTER", s.portrait, "CENTER", x * fit, y * fit)
            s.art:Show()
        end
        if not s.art:IsShown() then
            local fit = FitScale(66, 66, 2.5)
            s.portrait:SetSize(66 * fit, 66 * fit)
        end
        s.hits.art:SetShown(s.art:IsShown())
        f.sub:SetText("Class portrait · example")
        f.caption:SetText("Artwork from your class, fitted around a sample portrait. Click the decoration to change the artwork style.")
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
        local pad = math.max(12, NL.Look(scope).pad)
        s.title:ClearAllPoints(); s.title:SetPoint("TOP", 0, -pad)
        local w = 250 + pad * 2
        local h = s.title:GetStringHeight() + s.rule:GetHeight() + s.body:GetStringHeight() + s.detail:GetStringHeight() + 30 + pad * 2
        s.card:SetSize(w, h)
        s.card:SetScale(FitScale(w, h, 2))
        f.sub:SetText("Notifications · " .. (scope == "shared" and "shared look" or (NL.LABELS[scope] or "sample")))
        f.caption:SetText("Click the text to adjust its look. Silent sample; Try it shows the card in its real position.")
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
        local fit = FitScale(s.card:GetWidth(), h, 1.5)
        s.card:SetScale(fit)
        f.sub:SetText("Loot Rolls · sample card")
        f.caption:SetText("Click the card to adjust its appearance. Made-up items and rolls; no group or loot is read.")
    elseif family == "journal" then
        local A = R.ChronicleAppearance
        A.Sync(); A.Prepare(); A.Surface(s.card)
        R.ChronicleStyle.PaintHeader(s.card, A.palette, 4, 44)
        s.card:SetScale(FitScale(s.card:GetWidth(), s.card:GetHeight(), 1.5))
        local recording = R:Enabled("chronicle")
        local title = not recording and "A note of your own" or R:Enabled("chronicleZones") and "Arrived in Sample Vale"
            or R:Enabled("chronicleLevels") and "Reached a new level" or "An example journal entry"
        s.heading:SetText(title)
        f.sub:SetText("Journey Chronicle · example entry")
        f.caption:SetText((recording and "Automatic entries on. " or "Notes only. ") .. "Click the text to adjust its look. Example text; no entries or notes are read or written.")
    else
        s.nav:Style(); s.nav:Update(R.NavFrame.SAMPLE)
        local n = s.nav.f
        n:SetScale(FitScale(n:GetWidth(), n:GetHeight(), n:GetScale() * 2))
        n:ClearAllPoints(); n:SetPoint("CENTER", s.frame, "CENTER"); s.nav:Show()
        f.sub:SetText("Navigation · sample directions")
        f.caption:SetText("Click the sample to adjust its size. Example directions only; no route is started.")
    end
    f.connector:SetShown(f.placement ~= "overlay" and f.placement ~= "inline")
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
for _, model in ipairs({ R.HealerWatch, R.NavPrefs, R.ChronicleAppearance, R.ClassBars, R.ClassPortrait, R.EchoesConfig }) do
    if model and model.Subscribe then model.Subscribe(C.Refresh) end
end

local tracker = R.Adventure and R.Adventure.Tracker
if tracker and tracker.Look then
    tracker.Look.Subscribe(C.Refresh)
    R.Adventure.Store.OnChange("settings-tracker-sample", function(key)
        if key:find("^tracker") then C.Refresh() end
    end)
end
