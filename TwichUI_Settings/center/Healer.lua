-- Healer Watch workspace, using independent surfaces of the gameplay renderer.
local R = TwichUI
local S = R.SettingsCenter
local U = S.Components
local parts = {
    { "bar", "Mana bar", { "BarTexture", "BarHeight", "BarBorder", "ShowBar" } },
    { "value", "Mana number", { "ManaFormat", "TextSize", "ColorText" } },
    { "name", "Healer name", { "ShowName", "Font", "Outline" } },
    { "art", "Flask artwork", { "ShowArt", "ArtSize" } },
    { "status", "Status line", { "ShowManaState", "StatusPlace", "ColorDim" } },
    { "drink", "Drinking mark", { "ShowDrinking", "EffectDrinking" } },
    { "chat", "Mana message", { "ChatDisplay", "ChatExpiry", "ShowElapsed" } },
    { "panel", "Panel", { "Scale", "Opacity", "Width", "PanelBg" } },
}
local labels = {
    BarTexture = "Texture", BarHeight = "Height", BarBorder = "Border", ShowBar = "Show bar",
    ManaFormat = "Format", TextSize = "Text size", ColorText = "Text color", ShowName = "Show name",
    Font = "Font", Outline = "Outline", ShowArt = "Show artwork", ArtSize = "Artwork size",
    ShowManaState = "Show mana state", StatusPlace = "Position", ColorDim = "Secondary color",
    ShowDrinking = "Show drinking", EffectDrinking = "Effect", ChatDisplay = "Display", ChatExpiry = "Duration",
    ShowElapsed = "Show elapsed time", Scale = "Scale", Opacity = "Opacity", Width = "Width", PanelBg = "Background",
}
local function Row(name) return "healerWatch" .. name end
local function Field(parent, key, x, y, width, label)
    local _, height = U.Field(parent, Row(key), x, y, width, { compact = true, stacked = key == "BarTexture" or key == "Font", label = label or labels[key] })
    return y + (height or 34) + 4
end

S.Register("healerWatch", function(w)
    local width = w.width
    local C = R.DesignComponents
    local railWidth = 286
    local sceneWidth = width - railWidth - 12
    local preview = U.Panel(w, 0, 0, sceneWidth, 260)
    local controls = U.Panel(w, sceneWidth + 12, 0, railWidth, 260)
    local scenes = R.HealerLogic.SCENARIOS
    local selected, scenario, landscape, playing = "bar", 1, true, false
    local actualSize, zoomButton = false, nil
    U.Section(preview, "Healer preview", 14, 12, sceneWidth - 28)
    U.Text(preview, "Click an element", "caption", sceneWidth - 260, 16, 134)
    local landscapeArt = preview:CreateTexture(nil, "ARTWORK", nil, 0)
    landscapeArt:SetPoint("TOPLEFT", 4, -42)
    landscapeArt:SetPoint("BOTTOMRIGHT", -4, 4)
    landscapeArt:SetTexture([[Interface\AddOns\!!!TwichUI\media\reminders\preview-landscape.tga]])
    landscapeArt:SetVertexColor(.39, .39, .39)
    local sceneTitle = U.Text(preview, "Normal mana", "controlLabel", 20, 59, 146)
    local criticalTitle = U.Text(preview, "Critical mana", "controlLabel", 20, 157, 146)
    criticalTitle:SetTextColor(w.ctx:Color("error"))
    U.Text(preview, "Comparison", "caption", 20, 182, 146)
    local primaryAnchor = CreateFrame("Frame", nil, preview)
    local comparisonAnchor = CreateFrame("Frame", nil, preview)
    U.Place(primaryAnchor, preview, 154, 46, sceneWidth - 170, 99)
    U.Place(comparisonAnchor, preview, 154, 153, sceneWidth - 170, 99)
    local divider = C.Fill(w.ctx, preview, "separator", .9, "OVERLAY")
    U.Place(divider, preview, 14, 150, sceneWidth - 28, 1)
    local primary = R.HealerDisplay.NewSurface(primaryAnchor)
    local comparison = R.HealerDisplay.NewSurface(comparisonAnchor)
    primary:SetPoint("CENTER")
    comparison:SetPoint("CENTER")
    local inspectorTitle, scenarioText, groups, hits, selectors = nil, nil, {}, {}, {}
    local function MarkSelection()
        for _, hit in ipairs(hits) do
            local visible = hit.region:IsShown()
            hit:SetShown(visible)
            hit.paintSelected(selected == hit.key and visible)
        end
        for key, button in pairs(selectors) do button:SetSelected(key == selected) end
    end
    local function Select(key)
        selected = key
        for _, part in ipairs(parts) do
            if groups[part[1]] then groups[part[1]]:SetShown(part[1] == key) end
            if part[1] == key and inspectorTitle then inspectorTitle:SetText(part[2]) end
        end
        MarkSelection()
    end
    for _, surface in ipairs({ primary, comparison }) do
        for _, part in ipairs(parts) do
            local key = part[1]
            local region = key == "panel" and surface or surface[key]
            local hit = CreateFrame("Button", nil, surface, "BackdropTemplate")
            hit.key, hit.region = key, region
            hit:SetPoint("TOPLEFT", region, "TOPLEFT", -3, 3)
            hit:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", 3, -3)
            hit:SetFrameLevel(surface:GetFrameLevel() + (key == "panel" and 2 or 6))
            hit.paintSelected=U.PreviewCue(hit,w.ctx)
            hit:SetScript("OnClick", function() Select(key) end)
            hits[#hits + 1] = hit
        end
    end
    local function Draw()
        local cfg = {}
        for key, value in pairs(R.HealerWatcher.Config()) do cfg[key] = value end
        cfg.scale = cfg.scale * (actualSize and 1 or 2.1)
        sceneTitle:SetText(scenes[scenario][2])
        if scenarioText then scenarioText:SetText(scenes[scenario][2]) end
        landscapeArt:SetShown(landscape)
        R.HealerDisplay.DrawSurface(primary, R.HealerWatcher.ScenarioView(scenes[scenario][1]), cfg, sceneWidth - 184, 95)
        local isCritical = scenes[scenario][1] == "critical"
        criticalTitle:SetText(isCritical and "Normal mana" or "Critical mana")
        criticalTitle:SetTextColor(w.ctx:Color(isCritical and "bodyText" or "error"))
        sceneTitle:SetTextColor(w.ctx:Color(isCritical and "error" or "bodyText"))
        R.HealerDisplay.DrawSurface(comparison, R.HealerWatcher.ScenarioView(isCritical and "normal" or "critical"), cfg, sceneWidth - 184, 95)
        MarkSelection()
    end
    zoomButton=U.Button(preview,"Actual size",sceneWidth-124,8,110,function()
        actualSize=not actualSize; zoomButton:SetLabel(actualSize and "Enlarge" or "Actual size"); Draw()
    end,"secondary",27)
    local function Scenario(index)
        scenario = (index - 1) % #scenes + 1
        if R.HealerWatcher.PreviewActive() then R.HealerWatcher.SetScenario(scenes[scenario][1]) end
        Draw()
    end
    U.Section(controls, "Preview controls", 12, 12, railWidth - 24)
    local transportWidth = math.floor((railWidth - 40) / 3)
    U.Button(controls, "Play", 12, 43, transportWidth, function() preview.startPlayback() end, "primary", 32)
    U.Button(controls, "Pause", 20 + transportWidth, 43, transportWidth, function() playing = false end, nil, 32)
    U.Button(controls, "Reset", 28 + 2 * transportWidth, 43, transportWidth, function() playing = false; Scenario(1) end, nil, 32)
    U.Button(controls, "<", 12, 83, 36, function() playing = false; Scenario(scenario - 1) end, nil, 34)
    scenarioText = U.Text(controls, "", "bodySmall", 56, 87, railWidth - 112)
    scenarioText:SetJustifyH("CENTER")
    U.Button(controls, ">", railWidth - 48, 83, 36, function() playing = false; Scenario(scenario + 1) end, nil, 34)
    U.Section(controls, "Background", 12, 132, railWidth - 24)
    local landscapeButton, darkButton
    landscapeButton = U.Button(controls, "Landscape", 12, 162, 142, function() landscape = true; Draw() end, nil, 34)
    darkButton = U.Button(controls, "Dark", 162, 162, railWidth - 174, function() landscape = false; Draw() end, nil, 34)
    U.Field(controls, "healerWatch", 12, 211, railWidth - 24, { compact = true, label = "Enable Healer Watch" })
    local drawSurface = Draw
    Draw = function()
        drawSurface()
        landscapeButton:SetSelected(landscape)
        darkButton:SetSelected(not landscape)
    end
    local elapsed = 0
    local function Tick(_,dt)
        if not playing then preview:SetScript("OnUpdate",nil); return end
        elapsed=elapsed+dt
        if elapsed>=1.8 then elapsed=0; Scenario(scenario+1) end
    end
    preview:HookScript("OnHide", function() playing=false; preview:SetScript("OnUpdate",nil) end)
    preview.startPlayback=function() elapsed=0; playing=true; preview:SetScript("OnUpdate",Tick) end

    U.Section(w, "Presets", 0, 273, width)
    local tileWidth = math.floor((width - 24) / 3)
    local presetSurfaces = {}
    local presets = {
        { "compact", "Recommended" },
        { "minimal", "Minimal" },
        { "artwork", "Artwork" },
    }
    for i, p in ipairs(presets) do
        local tile = U.Tile(w, (i - 1) * (tileWidth + 12), 302, tileWidth, 90, p[2], "", nil, function()
            local row = R.SettingsKit.rowsById.healerWatchPreset
            if row and row:Enabled() then row:GetSetting():SetValue(p[1]); w:Refresh() end
        end, function() return R.HealerWatch.Get("preset") == p[1] end)
        local sample = R.HealerDisplay.NewSurface(tile)
        sample:SetPoint("CENTER", 0, -18)
        presetSurfaces[i] = sample
        if i == 1 then w.focus.healerWatchPreset = tile end
    end
    U.OnRefresh(w, function()
        for i, sample in ipairs(presetSurfaces) do
            local cfg = {}
            for key, value in pairs(R.HealerWatcher.Config()) do cfg[key] = value end
            local preset = presets[i][1]
            for key, value in pairs(R.HealerWatch.PRESETS[preset]) do cfg[key] = value end
            cfg.preset, cfg.scale = preset, 115
            local now = GetTime()
            local selection, observations = R.HealerLogic.Scenario("normal", now)
            local view = R.HealerLogic.Present(selection, observations, cfg, now)
            R.HealerDisplay.DrawSurface(sample, view, cfg, tileWidth - 30, 52)
        end
    end)
    w.selectRow = function(rowId)
        for _, part in ipairs(parts) do
            for _, row in ipairs(part[3]) do if Row(row) == rowId then Select(part[1]); return end end
        end
    end
    local top = 449
    local col = math.floor((width - 24) / 3)
    local x2, x3 = col + 12, 2 * (col + 12)
    local thresholds = U.Panel(w, 0, top, col, 258)
    U.Section(thresholds, "Thresholds", 12, 12, col - 24)
    local y = Field(thresholds, "LowAt", 12, 40, col - 24, "Low mana (%)")
    y = Field(thresholds, "CriticalAt", 12, y, col - 24, "Critical mana (%)")
    U.Text(thresholds,"Set the mana levels that change the panel’s color and status. Recovery thresholds are in Detailed settings.","caption",12,y+10,col-24)
    local watch = R.HealerWatcher
    local actionWidth = math.floor((col-30)/2)
    local screen, move, flash
    screen = U.Button(thresholds,"On-screen preview",12,183,actionWidth,function()
        if watch.PreviewActive() then watch.PreviewStop()
        else watch.SetScenario(scenes[scenario][1]); watch.PreviewStart(false) end
        w:Refresh()
    end,nil,30)
    move = U.Button(thresholds,"Move on screen",18+actionWidth,183,actionWidth,function()
        if watch.PositioningActive() then watch.PositionEnd()
        else watch.SetScenario(scenes[scenario][1]); watch.PreviewStart(true) end
        w:Refresh()
    end,nil,30)
    flash = U.Button(thresholds,"Try attention flash",12,220,col-24,function()
        local ok,why = watch.TestFlash("chat")
        if not ok then R.Print(why=="preview" and "Show the on-screen preview first." or "Attention flash cannot play with reduced motion enabled.") end
    end,nil,30)
    U.OnRefresh(w,function()
        local enabled=R:Enabled("healerWatch") and not InCombatLockdown()
        screen:SetEnabled(enabled); move:SetEnabled(enabled); flash:SetEnabled(enabled and watch.PreviewActive())
        screen:SetLabel(watch.PreviewActive() and "Hide preview" or "On-screen preview")
        move:SetLabel(watch.PositioningActive() and "Lock position" or "Move on screen")
    end)
    local shortNames = { "Mana bar", "Number", "Name", "Flask", "Status", "Drinking", "Message", "Panel" }
    local elementWidth = math.floor((width - 7 * 6) / 8)
    for i, part in ipairs(parts) do
        local key = part[1]
        selectors[key] = U.Button(w, shortNames[i], (i-1)*(elementWidth+6), 407, elementWidth, function() Select(key) end, nil, 32)
    end
    local color = U.Panel(w, x2, top, col, 258)
    U.Section(color, "Mana colors", 12, 12, col - 24)
    y = Field(color, "ColorMana", 12, 40, col - 24, "Normal mana")
    y = Field(color, "ColorLow", 12, y, col - 24, "Low mana")
    y = Field(color, "ColorCritical", 12, y, col - 24, "Critical mana")
    U.Text(color, "The mana bar, number and status reflect these colors as the healer's mana changes.", "caption", 12, y + 12, col - 24)
    local inspector=C.Floating(w.ctx,w)
    U.Place(inspector,w,x3,top,width-x3,258)
    U.Text(inspector, "Selected element", "caption", 14, 10, width - x3 - 28)
    inspectorTitle = U.Text(inspector, "Mana bar", "sectionTitle", 14, 30, width - x3 - 28)
    inspectorTitle:SetTextColor(w.ctx:Color("accentText"))
    for _, part in ipairs(parts) do
        local group = CreateFrame("Frame", nil, inspector)
        group:SetAllPoints(inspector)
        groups[part[1]] = group
        local rowY = 62
        for _, row in ipairs(part[3]) do rowY = Field(group, row, 14, rowY, width - x3 - 28) end
    end
    w.review = w.review or {}
    w.review.selectBar = function() Select("bar") end
    w.review.selectFlask = function() Select("art") end
    w.review.critical = function() playing = false; Scenario(3); Select("bar") end
    w.review.openTexture = function()
        Select("bar")
        local field = w.focus.healerWatchBarTexture
        if field and field.control:IsEnabled() and field.control.OpenMenu then
            local opened=field.control:OpenMenu(); return opened==true or (field.control.IsMenuOpen and field.control:IsMenuOpen())==true
        end
        return false
    end
    U.OnRefresh(w, Draw)
    Select("bar")
    w:SetHeight(720)
    U.AppendDetails(w,{fallback="Open phrase editing and live diagnostics (previous settings)",exclude={"healerWatchPreset"}})
end)
