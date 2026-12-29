-- Interactive, isolated comparisons. All authored light is the runtime renderer.
local R = TwichUI
local C, TL = R.DesignComponents, R.TestLab
local Gallery = {}
TL.LivingHighlightsGallery = Gallery

function Gallery.Available()
    return C and C.HighlightComparison and C.HighlightTuning and R.GlowStyles and R.GlowStyles.METAL
        and R.ActionBarLook ~= nil
end

local function At(region, x, y)
    region:SetPoint("TOPLEFT", x, -y)
    return region
end

function Gallery.Build(ctx, parent)
    local D, S, K, A = R.BarGlowDraw, R.GlowStyles, R.ActionBarLook, R.ActionBars
    local recipes = S.LIVING
    local width = math.min(690, parent:GetWidth())
    local left, right = math.floor(width * .54), math.floor(width * .46) - 24
    local values = A.Values(A.SHARED)
    values.frame, values.trimWeight, values.size = "iron", "medium", 36
    values.keyCorner, values.countCorner, values.nameShow = "TOPLEFT", "BOTTOMRIGHT", false
    At(C.Text(ctx, parent, "sectionTitle", "Living Highlights"), 0, 0)
    local stage = At(C.Panel(ctx, parent, false, "worked_iron"), 0, 46)
    stage:SetSize(left, 171)
    local comparison = At(C.HighlightComparison(ctx, stage, left, true), 0, 10)
    local sizePixels, cooldown = 36, false
    local function Fit()
        values.size = sizePixels / R.DesignTheme.PixelsPerUnit(comparison)
        comparison:Configure(values, cooldown)
    end
    Fit()
    local phase, tuning, status = "stop"
    status = At(C.Text(ctx, stage, "supporting", "Premium off", "supportText"), 14, 108)
    local function Choose(nextPhase)
        phase = nextPhase
        status:SetText(phase == "stop" and "Premium off" or phase == "start" and "Activation and sustain" or "Sustained illumination")
        comparison:ShowHighlight(tuning:GetStyle(), phase)
    end
    tuning = At(C.HighlightTuning(ctx, parent, right, function(style)
        comparison:ShowHighlight(style, phase == "start" and "tune" or phase)
    end, false, true), left + 24, 46)
    tuning:SetStyle({ look = S.METAL })
    local actionWidth = math.floor((left - 16) / 3)
    for i, label in ipairs({ "Start", "Sustain", "Stop" }) do
        At(C.Button(ctx, stage, label, actionWidth, i == 1 and "primary" or "secondary", function()
            Choose(label:lower())
        end), 4 + (i - 1) * (actionWidth + 4), 132)
    end
    local size = { { value = 28, label = "28 px" }, { value = 36, label = "36 px" }, { value = 44, label = "44 px" } }
    At(C.Segmented(ctx, parent, left, size, 36, function(value)
        sizePixels = value
        Fit()
    end), 0, 234)
    At(C.Check(ctx, parent, "Show cooldowns", false, function(on) cooldown = on; Fit() end, true), 0, 267)
    At(C.HighlightTestButton(ctx, parent, 144, function() return tuning:GetStyle() end), left - 144, 266)

    local y = math.max(312, 46 + tuning:GetHeight() + 22)
    At(C.Text(ctx, parent, "sectionTitle", "Recipes"), 0, y)
    local cards, selected = {}, 1
    local function Select(index)
        selected = index
        for i, entry in ipairs(cards) do entry.button:SetSelected(i == selected) end
        tuning:SetStyle({ look = recipes[index][1] })
        Choose("sustain")
    end
    local gap, cardHeight = 8, 103
    local cols = width >= 560 and 4 or 3
    local cardWidth = math.floor((width - gap * (cols - 1)) / cols)
    local entryValues = A.Values(A.SHARED)
    entryValues.size, entryValues.buttons, entryValues.perLine = 32, 1, 1
    entryValues.frame, entryValues.trimWeight, entryValues.keyCorner, entryValues.nameShow = "iron", "medium", "TOPLEFT", false
    for i, recipe in ipairs(recipes) do
        local index = i
        local card = At(C.Panel(ctx, parent, false, "worked_iron"), (i - 1) % cols * (cardWidth + gap),
            y + 34 + math.floor((i - 1) / cols) * cardHeight)
        card:SetSize(cardWidth, cardHeight - 8)
        local holder = C.Frame(ctx, "Frame", card)
        holder:SetPoint("TOP", 0, -9)
        local sample = K.Sample(holder, "bar1", true)
        holder:SetSize(sample:Update(entryValues, "idle", { variant = K.DefaultSocketVariant, isolated = true }))
        local cell = sample.cells[1]
        cell.icon:SetTexture(135985)
        local name = recipe[2]
        local button = C.Button(ctx, card, name, cardWidth - 12, "secondary", function() Select(index) end)
        button:SetPoint("BOTTOM", 0, 7)
        cards[i] = { cell = cell, button = button, style = S.Scratch({ look = recipe[1], motion = "still" }) }
    end
    local function Show()
        for i, entry in ipairs(cards) do
            entry.button:SetSelected(i == selected)
            D.Request("highlightPreviewPalette", entry.cell, entry.style)
        end
    end
    parent:HookScript("OnShow", Show)
    parent:HookScript("OnHide", function()
        for _, entry in ipairs(cards) do D.Release("highlightPreviewPalette", entry.cell, true) end
        phase = "stop"
        status:SetText("Premium off")
    end)
    if parent:IsVisible() then Show() end
    return y + 34 + math.ceil(#cards / cols) * cardHeight
end
