-- Shared scratch controls and comparison specimens for the settings and Design Studio.
local R = TwichUI
local C, D, S = R.DesignComponents, R.BarGlowDraw, R.GlowStyles

local function At(object, x, y)
    object:SetPoint("TOPLEFT", x, -y)
    return object
end

local function Label(ctx, parent, words, y)
    return At(C.Text(ctx, parent, "controlLabel", words), 0, y)
end

function C.HighlightTuning(ctx, parent, width, changed, chooseRecipe, ribbonControls)
    local frame = C.Frame(ctx, "Frame", parent)
    local scratch = S.Scratch()
    local y = 0
    local picker, look, halo, speed, trail
    local originalTint, originalColor
    local function Emit() changed(S.Scratch(scratch)) end
    local function SyncRibbon()
        if not speed then return end
        local enabled = scratch.look == S.METAL and scratch.motion == "moving"
        speed:SetEnabled(enabled)
        trail:SetEnabled(enabled)
    end
    local function ReadColor()
        local recipe = S.ByID[scratch.look]
        local _, color
        if recipe then _, color = S.Material(recipe) end
        if color and not scratch.tint then return color[1], color[2], color[3], 1 end
        local r, g, b = D.Rgb(scratch.tint or scratch.color)
        return r, g, b, 1
    end
    if chooseRecipe then
        local choices = {}
        for _, entry in ipairs(S.LIVING) do choices[#choices + 1] = { value = entry[1], label = entry[2] } end
        for _, entry in ipairs({ { "proc", "Native spell alert" }, { "ants", "Marching ants" }, { "soft", "Soft frame" }, { "pixel", "Pixel border" } }) do
            choices[#choices + 1] = { value = entry[1], label = entry[2] }
        end
        Label(ctx, frame, "Recipe", y)
        look = At(C.Dropdown(ctx, frame, width, choices, scratch.look, function(value)
            scratch.look, scratch.tint = value, nil
            picker:SetValue(ReadColor())
            halo:SetEnabled(S.ByID[value] ~= nil)
            SyncRibbon()
            Emit()
        end, { maxRows = 10 }), 0, y + 22)
        y = y + 64
    end
    Label(ctx, frame, "Color", y)
    picker = At(C.ColorPicker(ctx, frame, width, { alpha = false, preview = function(r, g, b)
        local hex = ("ff%02x%02x%02x"):format(math.floor(r * 255 + .5), math.floor(g * 255 + .5), math.floor(b * 255 + .5))
        if scratch.look == S.METAL then scratch.tint = S.MetalTint(scratch.look, hex)
        elseif S.ByID[scratch.look] then scratch.tint = hex else scratch.color = hex end
        Emit()
    end, onClose = function(committed)
        if not committed then scratch.tint, scratch.color = originalTint, originalColor; Emit() end
    end }), 0, y + 22)
    local OpenPicker = picker.Open
    function picker:Open()
        originalTint, originalColor = scratch.tint, scratch.color
        return OpenPicker(self)
    end
    y = y + 64
    local function Slider(label, field, low, high)
        Label(ctx, frame, label, y)
        local function Set(value) scratch[field] = value; Emit() end
        local slider = At(C.NumericSlider(ctx, frame, width, low, high, 1, scratch[field], nil, Set, "%"), 0, y + 22)
        y = y + 62
        return slider
    end
    local intensity = Slider("Intensity", "opacity", 10, 100)
    halo = Slider("Halo strength", "halo", 0, 150)
    Label(ctx, frame, "Motion", y)
    local motions = { { value = "moving", label = "Glint and breath" }, { value = "breathing", label = "Gentle breath" },
        { value = "still", label = "Static" } }
    local movement = At(C.Dropdown(ctx, frame, width, motions, scratch.motion, function(value)
        scratch.motion = value
        SyncRibbon()
        Emit()
    end), 0, y + 22)
    y = y + 58
    if ribbonControls then
        speed = Slider("Animation speed", "speed", unpack(S.SPEED))
        trail = Slider("Trail intensity", "trail", unpack(S.TRAIL))
    end
    frame:SetSize(width, y)
    function frame:SetStyle(style)
        local popup = picker:Picker()
        if popup and popup:Owns(picker) then popup:Cancel() end
        scratch = S.Scratch(style)
        if look then look:SetValue(scratch.look) end
        intensity:SetValue(scratch.opacity)
        halo:SetValue(scratch.halo)
        halo:SetEnabled(S.ByID[scratch.look] ~= nil)
        movement:SetValue(scratch.motion)
        if speed then
            speed:SetValue(scratch.speed)
            trail:SetValue(scratch.trail)
            SyncRibbon()
        end
        picker:SetValue(ReadColor())
    end
    function frame:GetStyle() return S.Scratch(scratch) end
    frame:SetStyle(scratch)
    return frame
end

function C.HighlightTestButton(ctx, parent, width, request)
    local T = R.HighlightTest
    local panel, tuning, note, button
    local function Begin()
        local _, query = request()
        local _, message = T.Start(button, tuning:GetStyle(), query, function() note:SetText("Test ended.") end)
        note:SetText(message)
    end
    local function Build()
        local host = parent
        while host:GetParent() and host:GetParent() ~= UIParent do host = host:GetParent() end
        panel = C.Floating(ctx, host)
        panel:SetClampedToScreen(true)
        panel:EnableMouse(true)
        panel:Hide()
        ctx.popups[#ctx.popups + 1] = panel
        C.BindFloatingDismissal(ctx, panel, button)
        panel:HookScript("OnHide", function() T.Stop(button) end)
        button:HookScript("OnHide", function() panel:Hide() end)
        At(C.Text(ctx, panel, "sectionTitle", "Test Highlight"), 12, 10)
        local close = C.CloseButton(ctx, panel, function() panel:Hide() end)
        close:SetPoint("TOPRIGHT", -8, -8)
        tuning = C.HighlightTuning(ctx, panel, 264, function(style) T.Update(button, style) end, true, true)
        At(tuning, 12, 43)
        local y = 43 + tuning:GetHeight()
        At(C.Button(ctx, panel, "Replay test", 126, "primary", Begin), 12, y)
        At(C.Button(ctx, panel, "Stop test", 128, "secondary", function() T.Stop(button) end), 148, y)
        note = At(C.Text(ctx, panel, "supporting", "", "supportText"), 12, y + 40)
        note:SetWidth(264)
        note:SetWordWrap(true)
        panel:SetSize(288, y + 85)
    end
    button = C.Button(ctx, parent, "Test Highlight", width, "secondary", function()
        if panel and panel:IsShown() then panel:Hide(); return end
        if not panel then Build() end
        local style = request()
        tuning:SetStyle(style)
        C.PlaceFloating(panel, button, nil, 6)
        C.OpenFloating(ctx, panel, button, "popup")
        ctx:Refresh(panel)
        Begin()
    end)
    function button:CloseHighlightTest() if panel then panel:Hide() end end
    return button
end

-- The middle specimen may use Blizzard's real alert on an isolated, ordinary
-- frame. Legacy clients and reduced motion can show the same atlas statically.
function C.HighlightComparison(ctx, parent, width, compareQuiet)
    local K = R.ActionBarLook
    local frame = C.Frame(ctx, "Frame", parent)
    local group = C.Frame(ctx, "Frame", frame)
    local sample = K.Sample(group, "bar1", true)
    frame:SetSize(width, 94)
    group:SetPoint("TOP", 0, -10)
    local titles = {}
    local labels = compareQuiet and { "Resting", "Blizzard glow", "Quiet", "Metal" }
        or { "Resting", "Blizzard glow", "Premium" }
    for i, text in ipairs(labels) do
        local label = C.Text(ctx, frame, "supporting", text, "supportText")
        label:SetJustifyH("CENTER")
        titles[i] = label
    end
    local manager, native, premium, quiet, values
    local style, quietStyle, active
    local NATIVE, PREMIUM = "highlightPreviewNative", "highlightPreviewPremium"
    local QUIET = "highlightPreviewQuiet"
    local function HideNative()
        if not native then return end
        if manager then manager:HideAlert(native); manager = nil end
        D.Release(NATIVE, native, true)
    end
    local function Native(restart)
        if not native or not frame:IsVisible() then return end
        local moves = not R.Experience.Reduced()
        local blizzard = moves and ActionButtonSpellAlertManager
        if manager and manager == blizzard and not restart then return end
        HideNative()
        if blizzard and blizzard.HideAlert and blizzard.ShowAlert and pcall(blizzard.ShowAlert, blizzard, native, not restart) then
            manager = blizzard
            titles[2]:SetText("Blizzard glow")
        else
            D.Request(NATIVE, native, S.Scratch({ look = "proc", color = "ffffffff", motion = moves and "moving" or "still" }))
            titles[2]:SetText(moves and "Blizzard art" or "Blizzard art (static)")
        end
    end
    function frame:Configure(v, cooldown)
        values = v
        local copy = {}
        for key, value in pairs(v) do copy[key] = value end
        local count = #labels
        copy.buttons, copy.perLine, copy.nameShow, copy.plate = count, count, false, "none"
        copy.spacing = math.max(12, math.floor((width - copy.size * count) / count))
        if cooldown then copy.numbers = "on" end
        group:SetSize(sample:Update(copy, cooldown and "cooldownAll" or "idle", { variant = K.DefaultSocketVariant, isolated = true }))
        native, premium = sample.cells[2], sample.cells[count]
        quiet = compareQuiet and sample.cells[3]
        for i, cell in ipairs(sample.cells) do
            cell.icon:SetTexture(135985)
            cell.HotKey:SetText("Q")
            cell.Count:SetText("")
            titles[i]:ClearAllPoints()
            titles[i]:SetPoint("TOP", cell, "BOTTOM", 0, -28)
        end
        if native.SpellActivationAlert then native.SpellActivationAlert:SetSize(copy.size * 1.4, copy.size * 1.4) end
        Native()
        if active and premium then D.Request(PREMIUM, premium, style) end
        if active and quiet then D.Request(QUIET, quiet, quietStyle) end
    end
    function frame:ShowHighlight(nextStyle, phase)
        style = S.Scratch(nextStyle)
        if compareQuiet then
            titles[4]:SetText(style.look == S.METAL and "Metal" or "Selected")
        end
        style.sustain = phase == "sustain" or nil
        active = phase ~= "stop"
        if not premium then return end
        if phase == "start" then
            D.Release(PREMIUM, premium, true)
            if quiet then D.Release(QUIET, quiet, true) end
            Native(true)
        end
        if active then D.Request(PREMIUM, premium, style) else D.Release(PREMIUM, premium) end
        if quiet and phase ~= "tune" then
            if active then
                quietStyle = S.Scratch({ look = S.QUIET, sustain = style.sustain })
                D.Request(QUIET, quiet, quietStyle)
            else
                D.Release(QUIET, quiet)
            end
        end
    end
    function frame:PremiumButton() return premium end
    function frame:RefreshNative() Native() end
    frame:HookScript("OnShow", function() if values then Native() end end)
    frame:HookScript("OnHide", function()
        HideNative()
        if premium then D.Release(PREMIUM, premium, true) end
        if quiet then D.Release(QUIET, quiet, true) end
        active = false
    end)
    return frame
end
