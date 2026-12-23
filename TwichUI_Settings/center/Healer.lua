-- Healer Watch settings use isolated surfaces of the gameplay renderer.
local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U = S.Components
local function Rows(...)
    local ids = {}
    for i = 1, select("#", ...) do ids[i] = "healerWatch" .. select(i, ...) end
    return ids
end

local function Presets(parent, width, w)
    local presets = {
        { "compact", "Recommended" }, { "minimal", "Minimal" }, { "artwork", "Artwork" },
    }
    U.Section(parent, "Presets", 0, 0, width)
    local tileWidth = math.floor((width - 16) / 3)
    local surfaces = {}
    for i, p in ipairs(presets) do
        local tile = U.Tile(parent, (i - 1) * (tileWidth + 8), 30, tileWidth, 103, p[2], "", nil, function()
            local row = R.SettingsKit.rowsById.healerWatchPreset
            if not S.reviewPrivacy and row:Enabled() then row:GetSetting():SetValue(p[1]); w:Refresh() end
        end, function() return R.HealerWatch.Get("preset") == p[1] end)
        local sample = R.HealerDisplay.NewSurface(tile)
        sample:SetPoint("CENTER", 0, -11)
        surfaces[i] = sample
        if i == 1 then w.focus.healerWatchPreset = tile end
        U.OnRefresh(parent, function()
            tile:SetEnabled(R.SettingsKit.rowsById.healerWatchPreset:Enabled())
        end)
    end
    U.OnRefresh(parent, function()
        for i, sample in ipairs(surfaces) do
            local cfg = {}
            for key, value in pairs(R.HealerWatcher.Config()) do cfg[key] = value end
            for key, value in pairs(R.HealerWatch.PRESETS[presets[i][1]]) do cfg[key] = value end
            cfg.preset, cfg.scale = presets[i][1], 115
            local now = GetTime()
            local selection, observations = R.HealerLogic.Scenario("normal", now)
            local view = R.HealerLogic.Present(selection, observations, cfg, now)
            R.HealerDisplay.DrawSurface(sample, view, cfg, tileWidth - 26, 65)
        end
    end)
    return 145
end

local function Phrases(parent, width, w)
    local hw, watch = R.HealerWatch, R.HealerWatcher
    local outer = U.Panel(parent, 0, 0, width, 1)
    local inner = width - 28
    U.Section(outer, "Chat phrases", 14, 12, inner)
    local note = U.Text(outer, 'Literal matching. "Not oom" still matches "oom". Only the watched healer’s messages count.', "caption", 14, 42, inner)
    local status = U.Text(outer, "", "caption", 14, 0, inner)
    local result = U.Text(outer, "", "body", 14, 0, inner)
    local rows = {}
    local modeChoices = {}
    for _, mode in ipairs(hw.PHRASE_MODES) do
        modeChoices[#modeChoices + 1] = {value = mode[1], label = mode[2], tooltip = mode[3]}
    end
    local function Tell(ok, why)
        status:SetText(ok and (why or "Saved.") or (why or "Unable to save."))
        status:SetTextColor(w.ctx:Color(ok and "bodyText" or "error"))
        w:Refresh()
    end
    local modeWidth = 150
    local removeWidth = 82
    for i = 1, hw.MAX_PHRASES do
        local row = CreateFrame("Frame", nil, outer)
        row:SetSize(inner, 37)
        local name = U.Text(row, "", "body", 0, 8, inner - modeWidth - removeWidth - 18)
        local picker = C.Dropdown(w.ctx, row, modeWidth, modeChoices, "word", function(value)
            if S.reviewPrivacy then return end
            local ok, why = hw.SetPhraseMode(i, value)
            Tell(ok, why)
        end)
        U.Place(picker, row, inner - modeWidth - removeWidth - 10, 1)
        local remove = U.Button(row, "Remove", inner - removeWidth, 1, removeWidth, function()
            if S.reviewPrivacy then return end
            local ok, why = hw.RemovePhrase(i)
            Tell(ok, why)
        end)
        rows[i] = {frame = row, name = name, picker = picker, remove = remove}
    end
    local box = C.Input(w.ctx, outer, inner - modeWidth - removeWidth - 18, "")
    box:SetMaxLetters(hw.PHRASE_MAX * 4)
    local addMode = "word"
    local modePicker = C.Dropdown(w.ctx, outer, modeWidth, modeChoices, addMode, function(value) addMode = value end)
    local function Add()
        if S.reviewPrivacy then return end
        local ok, why = hw.AddPhrase(box:GetText(), addMode)
        if ok then box:SetText("") end
        Tell(ok, why or (ok and "Phrase added."))
    end
    box:SetScript("OnEnterPressed", function() Add(); box:ClearFocus() end)
    local add = U.Button(outer, "Add", 0, 0, removeWidth, Add, "primary")
    local addLabel = U.Text(outer, "Add a phrase", "controlLabel", 14, 0, inner)
    local broad = U.Button(outer, 'Add "mana" (broad)', 0, 0, 171, function()
        if S.reviewPrivacy then return end
        local p = hw.BROAD_PHRASE
        local ok, why = hw.AddPhrase(p.text, p.mode)
        Tell(ok, why or (ok and 'Added "mana". It also matches mentions such as "mana potion".'))
    end)
    local reset = U.Button(outer, "Reset phrases", 0, 0, 135, function()
        if S.reviewPrivacy then return end
        R.Interact.Confirm("TWICHUI_HEALER_PHRASES_RESET", 'Restore the default chat phrases ("oom", "out of mana", "need mana")?', function()
            hw.ResetPhrases()
            Tell(true, "Phrases reset.")
        end, {accept = "Reset"})
    end, "destructive")
    local testLabel = U.Text(outer, "Try a message", "controlLabel", 14, 0, inner)
    local function Test(text)
        if text == "" then result:SetText("Type a message to see which phrase it matches."); return end
        local index, phrase = watch.TestPhrase(text)
        result:SetText(index and ('Matches "%s" · Said “%s”'):format(phrase.text, R.HealerLogic.Excerpt(text, 40))
            or "No matching phrase.")
    end
    local testBox = C.Input(w.ctx, outer, inner, "", Test)
    testBox:SetMaxLetters(255)
    local function Layout()
        local list = hw.Phrases()
        local y = 42 + math.max(20, note:GetStringHeight()) + 12
        for i, row in ipairs(rows) do
            local p = list[i]
            row.frame:SetShown(p ~= nil)
            if p then
                U.Place(row.frame, outer, 14, y)
                row.name:SetText(p.text)
                row.picker:SetValue(p.mode)
                y = y + 39
            end
        end
        U.Place(addLabel, outer, 14, y + 5)
        U.Place(box, outer, 14, y + 30)
        U.Place(modePicker, outer, width - 14 - modeWidth - removeWidth - 10, y + 30)
        U.Place(add, outer, width - 14 - removeWidth, y + 30)
        add:SetEnabled(#list < hw.MAX_PHRASES)
        U.Place(broad, outer, 14, y + 71)
        U.Place(reset, outer, 193, y + 71)
        y = y + 116
        U.Place(status, outer, 14, y)
        y = y + math.max(16, status:GetStringHeight()) + 12
        U.Place(testLabel, outer, 14, y)
        U.Place(testBox, outer, 14, y + 24)
        U.Place(result, outer, 14, y + 65)
        Test(testBox:GetText() or "")
        y = y + 65 + math.max(64, result:GetStringHeight()) + 16
        outer:SetHeight(y)
        parent:SetHeight(y + 8)
    end
    U.OnRefresh(parent, Layout)
    Layout()
    return parent:GetHeight()
end

local function Diagnostics(parent, width, w)
    local panel = U.Panel(parent, 0, 0, width, 1)
    U.Section(panel, "Live diagnostics", 14, 12, width - 28)
    local details = U.Text(panel, "", "body", 14, 44, width - 28)
    local refresh = U.Button(panel, "Refresh", width - 100, 8, 86, function() w:Refresh() end)
    local function Paint()
        details:SetText(S.reviewPrivacy and "Live group diagnostics are hidden during design review." or R.HealerWatchPage.DiagnosticText())
        local height = 58 + math.max(60, details:GetStringHeight())
        panel:SetHeight(height)
        parent:SetHeight(height + 8)
    end
    local pending
    R.HealerWatcher.OnChange(function()
        if not panel:IsVisible() or pending or S.reviewPrivacy then return end
        pending = C_Timer.NewTimer(.1, function()
            pending = nil
            if panel:IsVisible() then Paint() end
        end)
    end)
    panel:HookScript("OnHide", function()
        if pending then pending:Cancel(); pending = nil end
    end)
    U.OnRefresh(parent, Paint)
    Paint()
    return parent:GetHeight()
end

-- The panel itself on the design canvas: the gameplay renderer draws it with sample readings, and its own
-- regions are what you click.
local ELEMENT_ROWS = {
    art = {"ShowArt", "ArtSize"}, name = {"ShowName", "Font", "TextSize", "Outline", "ColorText"}, value = {"ManaFormat"},
    bar = {"ShowBar", "BarTexture", "BarHeight", "BarBorder", "BarBorderTexture", "BarBorderSize", "BarBorderColor", "BarBorderOpacity", "ColorMana", "ColorLow", "ColorCritical"},
    status = {"ShowManaState", "StatusPlace", "ColorDim"}, drink = {"ShowDrinking"}, chat = {"ChatDisplay"},
    background = {"PanelBg"}, border = {"PanelBorder"}, whole = {"Scale", "Opacity", "Width"},
}
local function Design(pane, height)
    local watch, objects = R.HealerWatcher, {}
    for object, keys in pairs(ELEMENT_ROWS) do
        for _, key in ipairs(keys) do objects["healerWatch" .. key] = object end
    end
    local scenes, scene = R.HealerLogic.SCENARIOS, "normal"
    local list = {}
    for i, entry in ipairs(scenes) do list[i] = { entry[1], entry[2] } end
    local names = {}
    for _, part in ipairs(R.HealerWatchPage.PreviewParts) do names[part.id] = part.label end
    S.VisualEditor(pane, {
        page = "healerWatch", name = "Healer Watch", whole = "Whole panel", height = height - 48, single = true,
        margins = { 60, 60 },
        include = function(row) return objects[row.id] ~= nil end,
        classify = function(row) return objects[row.id] end,
        objectName = function(key) return names[key] end,
        quick = { whole = { { "healerWatchScale", "Size" }, { "healerWatchWidth", "Width" } } },
        scenarios = { list = list, get = function() return scene end, set = function(key) scene = key end },
        render = function(box)
            local surface = R.HealerDisplay.NewSurface(box)
            return {
                scale = function() return 1 end,
                update = function()
                    local cfg = {}
                    for key, value in pairs(watch.Config()) do cfg[key] = value end
                    surface:ClearAllPoints(); surface:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
                    local w, h, fit = R.HealerDisplay.DrawSurface(surface, watch.ScenarioView(scene), cfg, 900, 600)
                    surface:Show()
                    local k = math.max(0.25, fit or 1)
                    local parts, left, top = {}, surface:GetLeft(), surface:GetTop()
                    for _, part in ipairs(R.HealerWatchPage.PreviewParts) do
                        local region = part.region and surface[part.region]
                        if region and region:IsShown() and left and region:GetLeft() then
                            parts[#parts + 1] = { key = part.id, object = part.id, title = part.label,
                                x = (region:GetLeft() - left) * k, y = (top - region:GetTop()) * k,
                                w = region:GetWidth() * k, h = region:GetHeight() * k }
                        end
                    end
                    return w * k, h * k, parts
                end,
            }
        end,
    })
end

S.Register("healerWatch", function(w)
    local watch = R.HealerWatcher
    local scenes = R.HealerLogic.SCENARIOS
    local selected, scenario, landscape, playing = "bar", 1, true, false
    local primary, comparison
    local function Select(id)
        selected = id
        local rows = {
            bar = "healerWatchBarTexture", value = "healerWatchManaFormat",
            name = "healerWatchShowName", art = "healerWatchArtSize",
            status = "healerWatchStatusPlace", drink = "healerWatchShowDrinking",
            chat = "healerWatchChatDisplay", panel = "healerWatchScale",
        }
        if w.FocusSetting then w:FocusSetting(rows[id]) else
            w.selectRow(rows[id]); S.Reveal(w.focus[rows[id]])
        end
    end
    U.CombatWorkspace(w, {
        previewTitle = "Healer preview",
        previewWidth = 430,
        previewHeight = 456,
        tabs = {
            {key = "overview", label = "Overview", ids = {"healerWatchPreset"}, build = Presets, buildFirst = true, groups = {
                {title = "Who to watch", rows = {"healerWatch", "healerWatch:watching", "healerWatchHealer", "healerWatch:right-now"},
                    description = "Automatic watches the one member with the Healer role. Your manual choice lasts for this group session."},
                {title = "Mana thresholds", rows = Rows("LowAt", "CriticalAt", "LowClear", "CriticalClear"),
                    description = "Set the points where mana changes state. Separate recovery thresholds prevent flicker."},
            }},
            {key = "appearance", label = "Design", canvas = Design},
            {key = "behavior", label = "Behavior", ids={"healerWatch:preview-particles"}, groups = {
                {title = "Drinking and mana messages", rows = Rows("ChatExpiry", "ShowElapsed")},
                {title = "Chat channels", rows = Rows("ChatParty", "ChatInstance", "ChatSay", "ChatWhisper")},
                {title = "Sounds", rows = Rows("ChatSound", "ChatSoundName")},
                {title = "Attention effects", rows = Rows("Fade", "EffectChat", "EffectCritical", "EffectDrinking", "ParticleColor", "ParticleIntensity", "Pulse")},
            }},
            {key = "visibility", label = "Visibility", groups = {
                {title = "Position", rows = {"healerWatchPoint", "healerWatchX", "healerWatchY", "healerWatch:reset-position"}},
                {title = "When the panel appears", rows = Rows("Visibility", "Scope", "ShowInCombat", "ShowOutOfCombat", "HideWhenHealer", "ShowSetup")},
                {title = "Attention conditions", rows = Rows("AttnLow", "AttnCritical", "AttnDrinking", "AttnChat")},
            }},
            {key = "phrases", label = "Chat phrases", build = Phrases},
            {key = "diagnostics", label = "Diagnostics", build = Diagnostics, groups = {
                {title = "Reset", rows = {"healerWatch:healer-watch-settings"}},
            }},
        },
        preview = function(parent, width, height)
            local inner = width - 28
            U.Text(parent, "Sample readings · click an element to inspect", "caption", 14, 8, inner)
            local stage = U.Panel(parent, 14, 61, inner, 250, "worked_iron")
            local sceneArt = stage:CreateTexture(nil, "ARTWORK", nil, 0)
            sceneArt:SetPoint("TOPLEFT", 3, -3); sceneArt:SetPoint("BOTTOMRIGHT", -3, 3)
            sceneArt:SetTexture([[Interface\AddOns\!!!TwichUI\media\reminders\preview-landscape.tga]])
            sceneArt:SetVertexColor(.38, .38, .38)
            local first = U.Text(stage, "", "controlLabel", 12, 10, inner - 24)
            local second = U.Text(stage, "", "controlLabel", 12, 135, inner - 24)
            local primaryAnchor = CreateFrame("Frame", nil, stage)
            local comparisonAnchor = CreateFrame("Frame", nil, stage)
            U.Place(primaryAnchor, stage, 8, 34, inner - 16, 86)
            U.Place(comparisonAnchor, stage, 8, 157, inner - 16, 86)
            primary = R.HealerDisplay.NewSurface(primaryAnchor)
            comparison = R.HealerDisplay.NewSurface(comparisonAnchor)
            primary:SetPoint("CENTER"); comparison:SetPoint("CENTER")
            local hits, Draw = {}, nil
            local parts = R.HealerWatchPage.PreviewParts
            for _, surface in ipairs({ primary, comparison }) do
                for _, part in ipairs(parts) do
                    local region = part.region and surface[part.region] or surface
                    local hit = CreateFrame("Button", nil, surface)
                    hit.key, hit.region = part.id, region
                    hit:SetPoint("TOPLEFT", region, "TOPLEFT", -3, 3)
                    hit:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", 3, -3)
                    hit:SetFrameLevel(surface:GetFrameLevel() + (part.id == "panel" and 2 or 6))
                    hit.paint = U.PreviewCue(hit, w.ctx)
                    hit:SetScript("OnClick", function() Select(part.id); Draw() end)
                    hits[#hits + 1] = hit
                end
            end
            local actualSize, scenePicker, elementPicker, toolbar
            Draw = function()
                local cfg = {}
                for key, value in pairs(watch.Config()) do cfg[key] = value end
                cfg.scale = cfg.scale * (actualSize and 1 or 1.75)
                first:SetText(scenes[scenario][2])
                local critical = scenes[scenario][1] == "critical"
                second:SetText(critical and "Normal mana" or "Critical mana")
                first:SetTextColor(w.ctx:Color(critical and "error" or "bodyText"))
                second:SetTextColor(w.ctx:Color(critical and "bodyText" or "error"))
                sceneArt:SetShown(landscape)
                R.HealerDisplay.DrawSurface(primary, watch.ScenarioView(scenes[scenario][1]), cfg, inner - 24, 86)
                R.HealerDisplay.DrawSurface(comparison, watch.ScenarioView(critical and "normal" or "critical"), cfg, inner - 24, 86)
                for _, hit in ipairs(hits) do
                    hit:SetShown(hit.region:IsShown())
                    hit.paint(hit.key == selected and hit.region:IsShown())
                end
                if elementPicker then elementPicker:SetValue(selected) end
                if scenePicker then scenePicker:SetValue(scenario) end
                if toolbar then toolbar:Refresh() end
            end
            local function Scenario(index)
                scenario = (index - 1) % #scenes + 1
                if watch.PreviewActive() then watch.SetScenario(scenes[scenario][1]) end
                Draw()
            end
            local selectors = {{value="bar",label="Mana bar"},{value="value",label="Mana value"},{value="name",label="Name"},
                {value="art",label="Flask"},{value="status",label="Status"},{value="drink",label="Drinking"},{value="chat",label="Message"},{value="panel",label="Panel"}}
            local half=math.floor((inner-6)/2)
            U.Text(parent,"Sample situation","caption",14,320,half)
            local choices={}
            for i,scene in ipairs(scenes) do choices[i]={value=i,label=scene[2]} end
            scenePicker=C.Dropdown(w.ctx,parent,half,choices,scenario,function(value) playing=false;Scenario(value) end)
            U.Place(scenePicker,parent,14,343)
            elementPicker=C.Dropdown(w.ctx,parent,half,selectors,selected,function(value) Select(value);Draw() end)
            U.Place(elementPicker,parent,20+half,343)
            -- the sample is clicked directly; the list of parts stays only for the capture tool
            elementPicker:Hide()
            local elapsed=0
            local function Play()
                playing=not playing
                if playing then
                    elapsed=0
                    stage:SetScript("OnUpdate",function(_,dt)
                        if not playing then stage:SetScript("OnUpdate",nil);return end
                        elapsed=elapsed+dt
                        if elapsed>=1.8 then elapsed=0;Scenario(scenario+1) end
                    end)
                else stage:SetScript("OnUpdate",nil) end
                toolbar:Refresh()
            end
            local function Place()
                if S.reviewPrivacy or not R:Enabled("healerWatch") or InCombatLockdown() then return end
                if watch.PositioningActive() then watch.PositionEnd() else watch.SetScenario(scenes[scenario][1]);watch.PreviewStart(true) end
                w:Refresh()
            end
            local function Screen()
                if S.reviewPrivacy or not R:Enabled("healerWatch") or InCombatLockdown() then return end
                if watch.PreviewActive() then watch.PreviewStop() else watch.SetScenario(scenes[scenario][1]);watch.PreviewStart(false) end
                w:Refresh()
            end
            local function Flash()
                if S.reviewPrivacy then return end
                local ok,why=watch.TestFlash("chat")
                if not ok then R.Print(why=="preview" and "Show the on-screen preview first." or "Attention flash cannot play with reduced motion enabled.") end
            end
            local function Particles()
                local cfg=watch.Config();local ok=R.HealerDisplay.PreviewParticles(primary,cfg)
                if not ok then R.Print("Nothing played: Reduced motion is on in Notifications.") end
                if ok and not S.reviewPrivacy and watch.PreviewActive() and R.HealerDisplay.Frame() then R.HealerDisplay.PreviewParticles(R.HealerDisplay.Frame(),cfg) end
            end
            toolbar=U.PreviewToolbar(parent,14,388,inner,{play=Play,playing=function()return playing end,
                replay=function()playing=false;stage:SetScript("OnUpdate",nil);Scenario(1) end,
                controls={
                    {label=function()return landscape and "Scene" or "Dark" end,title="Background",width=70,click=function()landscape=not landscape;Draw()end},
                    {label=function()return actualSize and "Actual" or "Fit" end,title="Preview sizing",width=67,click=function()actualSize=not actualSize;Draw()end},
                    {label=function()return watch.PositioningActive() and "Lock" or "Place" end,title="Move on screen",width=65,click=Place,enabled=function()return R:Enabled("healerWatch") and not InCombatLockdown()end},
                },menu=function()
                    local enabled=R:Enabled("healerWatch") and not InCombatLockdown()
                    return {{label=watch.PreviewActive() and "Hide on-screen preview" or "Show on-screen preview",action=Screen,disabled=not enabled},
                        {label="Try attention flash",action=Flash,disabled=not enabled or not watch.PreviewActive()},
                        {label="Preview particles",action=Particles}}
                end})
            w.focus["healerWatch:preview-particles"]=toolbar.menu
            parent:HookScript("OnHide", function()
                playing = false; stage:SetScript("OnUpdate", nil)
                R.HealerDisplay.StopSurfaceEffects(primary)
                R.HealerDisplay.StopSurfaceEffects(comparison)
            end)
            U.OnRefresh(parent,Draw)
            w.review.selectBar = function() selected = "bar"; w:SelectCombatTab("overview"); Draw() end
            w.review.selectFlask = function() Select("art"); Draw() end
            w.OnPreviewSettingFocus=function(_,id)
                local part=({healerWatchBarTexture="bar",healerWatchBarHeight="bar",healerWatchManaFormat="value",
                    healerWatchShowName="name",healerWatchArtSize="art",healerWatchStatusPlace="status",
                    healerWatchShowDrinking="drink",healerWatchChatDisplay="chat",healerWatchScale="panel"})[id]
                if part then selected=part;Draw() end
            end
            w.review.critical = function() playing = false; selected = "bar"; w:SelectCombatTab("overview"); Scenario(3) end
            w.review.openScenario = function() scenePicker:OpenMenu(); return true end
            w.review.openTexture = function()
                Select("bar")
                local field = w.focus.healerWatchBarTexture
                if field and field.control:IsEnabled() and field.control.OpenMenu then
                    local opened = field.control:OpenMenu()
                    return opened == true or (field.control.IsMenuOpen and field.control:IsMenuOpen()) == true
                end
                return false
            end
        end,
    })
    w.review.phrases = function() return w:SelectCombatTab("phrases") end
    w.review.diagnostics = function() return w:SelectCombatTab("diagnostics") end
end)
