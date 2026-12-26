-- Isolated specimens use the production spell effect pool and charge renderer.
local R = TwichUI
local C = R.DesignComponents
local Gallery = {}
R.TestLab.SpellcraftEffectsReview = Gallery

local WIDTH, CARD, GAP, CARD_HEIGHT = 664, 160, 8, 156
local LOOP_TIME = 1.1

local function Label(ctx, parent, text, x, y, width, role)
    local font = C.Text(ctx, parent, role or "supporting", text)
    font:SetPoint("TOPLEFT", x, -y)
    font:SetWidth(width)
    font:SetWordWrap(false)
    return font
end

local function Ground(ctx, parent)
    local background = C.Fill(ctx, parent, "background", 1, "BACKGROUND")
    local bright = C.Fill(ctx, parent, "warmIvory", 1, "BORDER")
    local busy = C.Art(ctx, parent, "Materials/worked_iron", "BORDER")
    busy:SetAllPoints(parent)
    local strokes = {}
    for i, role in ipairs({ "moonlitSlate", "accentText", "background", "mutedSilver" }) do
        local texture = C.Fill(ctx, parent, role, .65, "ARTWORK")
        texture:ClearAllPoints()
        texture:SetSize(22 + i * 3, 48 - i * 3)
        texture:SetPoint("CENTER", parent, "CENTER", (i - 2.5) * 33, (i % 2 == 0) and -10 or 12)
        strokes[i] = texture
    end
    return function(name)
        background:Show()
        bright:SetShown(name == "Bright")
        busy:SetShown(name == "Busy")
        for _, texture in ipairs(strokes) do texture:SetShown(name == "Busy") end
    end
end

local function Specimen(ctx, stage, index)
    local K, A = R.ActionBarLook, R.ActionBars
    local host = C.Frame(ctx, "Frame", stage)
    host:SetFrameLevel(stage:GetFrameLevel() + 1)
    host:SetPoint("CENTER", stage)
    local sample = K.Sample(host, "bar1", true)
    local values = {}
    for key, setting in pairs(A.SETTINGS) do values[key] = setting.default end
    values.buttons, values.perLine, values.trimWeight, values.numbers = 1, 1, "medium", "on"
    return function(size)
        values.size = size
        host:SetSize(size, size)
        sample:Update(values, "idle", { isolated = true, variant = K.DefaultSocketVariant, iconIndex = index })
        return sample.cells[1], values
    end
end

local function PlayButton(ctx, parent, label, width, action)
    return C.Button(ctx, parent, label, width, "secondary", action)
end

function Gallery.Imbuement(ctx, parent)
    local X, W = R.Experience, R.Spellcraft
    local M, F = X.Motion, X.Effects
    local grid = C.Frame(ctx, "Frame", parent)
    grid:Hide()
    grid:SetSize(WIDTH, 70 + CARD_HEIGHT * 2 + GAP)
    local cards = {}
    local intensity, localReduced, size = R.SpellcraftConfig.Intensity(), false, 40
    local loopAge, phase, shown = 0, nil, 0

    local function StopEffects()
        for _, card in ipairs(cards) do W.StopPreview(card) end
    end
    local function Stop()
        M.Cancel(grid, "spellcraft.review")
        StopEffects()
    end
    local function Play(card, time)
        return W.Preview(card.cell, card.recipe.id, card, intensity, { time = time, reduced = localReduced })
    end
    local function PlayAll(stage)
        local count = 0
        for _, card in ipairs(cards) do
            local peak = card.recipe.peak
            local time = stage == "begin" and peak * .42 or stage == "peak" and peak or stage == "decay" and peak + .16 or nil
            if Play(card, time) then count = count + 1 end
        end
        phase, shown = stage, count
        return count
    end

    local replay = PlayButton(ctx, grid, "Replay all", 110, function() loopAge = 0; PlayAll() end)
    replay:SetPoint("TOPLEFT")
    local looping
    looping = C.Check(ctx, grid, "Loop", false, function(on)
        Stop()
        if on then
            loopAge = 0
            PlayAll()
            M.Clock(grid, "spellcraft.review", function(_, elapsed)
                if not grid:IsVisible() or X.Reduced() or localReduced then looping:SetValue(false); return false end
                loopAge = loopAge + elapsed
                if loopAge >= LOOP_TIME then loopAge = loopAge - LOOP_TIME; PlayAll() end
            end)
        end
    end, false, { plain = true })
    looping:SetWidth(100)
    looping:SetPoint("TOPLEFT", 124, 0)

    local zoom = C.Segmented(ctx, grid, 224, { { value = 40, label = "40 px" }, { value = 70, label = "70 px enlarged" } }, size,
        function(value) grid:SetSizePose(value) end)
    zoom:SetPoint("TOPRIGHT")
    local reduce = C.Check(ctx, grid, "Reduce motion", X.Reduced(), function(on)
        localReduced = on
        looping:SetValue(false)
        looping:SetEnabled(not on and not X.Reduced())
        Stop()
        PlayAll()
    end, false, { plain = true })
    reduce:SetWidth(155)
    reduce:SetPoint("TOPLEFT", 0, -34)
    reduce:SetEnabled(not X.Reduced())
    looping:SetEnabled(not X.Reduced())

    local percent = Label(ctx, grid, ("Intensity %d%%"):format(intensity * 100), 174, 42, 126)
    local amount = C.Slider(ctx, grid, 170, 0, 100, 5, intensity * 100, function(value)
        intensity = value / 100
        percent:SetText(("Intensity %d%%"):format(value))
        StopEffects()
        phase, shown = nil, 0
    end)
    amount:SetPoint("TOPLEFT", 306, -36)

    for i, recipe in ipairs(W.Recipes) do
        local tile = C.Panel(ctx, grid, true, "worked_iron")
        tile:SetSize(CARD, CARD_HEIGHT)
        tile:SetPoint("TOPLEFT", (i - 1) % 4 * (CARD + GAP), -70 - math.floor((i - 1) / 4) * (CARD_HEIGHT + GAP))
        Label(ctx, tile, recipe.name, 9, 6, CARD - 18, "controlLabel")
        local stage = C.Frame(ctx, "Frame", tile)
        stage:SetPoint("TOPLEFT", 5, -24)
        stage:SetPoint("BOTTOMRIGHT", -5, 39)
        local make = Specimen(ctx, stage, i)
        local card = { recipe = recipe, ground = Ground(ctx, stage), make = make, cell = make(size) }
        cards[i] = card
        local play = PlayButton(ctx, tile, "Play", 78, function() Play(card) end)
        play:SetPoint("BOTTOM", 0, 5)
        card.play = play
    end

    function grid:Layout() end
    function grid:SetSizePose(value)
        Stop()
        looping:SetValue(false)
        phase, shown = nil, 0
        if size ~= value then
            size = value
            for _, card in ipairs(cards) do card.cell = card.make(size) end
        end
        zoom:SetValue(size)
    end
    function grid:HoldImbuement(stage)
        Stop()
        looping:SetValue(false)
        return PlayAll(stage)
    end
    function grid:ShowGround(ground)
        for _, card in ipairs(cards) do card.ground(ground) end
        self.ground = ground
    end
    function grid:ReviewDetails() return { caption = ("Imbuement · %d logical px"):format(size) } end
    function grid:CheckFixture(t, key)
        local view = X.Resolve("actionbars")
        t:Fact(key .. ".fixture", self:ReviewDetails().caption)
        t:Fact(key .. ".imbuement.phase", phase)
        t:Fact(key .. ".imbuement.playing", shown)
        t:Fact(key .. ".imbuement.preset", view.preset)
        t:Fact(key .. ".imbuement.reduced", localReduced or view.reduced)
        t:Fact(key .. ".imbuement.intensity", intensity)
        t:Fact(key .. ".imbuement.illumination", view.illumination)
        t:Fact(key .. ".imbuement.pool.in.use", F.Stats().inUse)
        for _, card in ipairs(cards) do
            t:Check(not card.play.text:IsTruncated(), card.recipe.name .. " Play label fits")
        end
        if phase and view.decorative and view.illumination > 0 and intensity > 0 then
            t:Check(shown == #cards, "all eight effects held at their requested recipe phases")
        end
    end
    grid:HookScript("OnHide", function()
        Stop()
        looping:SetValue(false)
    end)
    return grid
end

function Gallery.Embers(ctx, parent)
    local H = R.ActionBarCharges
    local grid = C.Frame(ctx, "Frame", parent)
    grid:Hide()
    grid:SetSize(WIDTH, 295)
    local live, seats, count, phase = {}, {}, 2, "static"
    local label = Label(ctx, grid, "", 240, 9, 355)
    local function SetCount(value, from, held, mode)
        count, phase = value, mode
        for _, specimen in ipairs(live) do
            specimen.cell.Count:SetText(tostring(value))
            H.Pose(specimen.cell, value, 3, specimen.width, from, held, specimen.values)
        end
        label:SetText(("%s · %d of 3 charges"):format(phase, count))
    end
    local spend = PlayButton(ctx, grid, "Spend", 105, function() SetCount(math.max(0, count - 1), count, nil, "Spent") end)
    spend:SetPoint("TOPLEFT")
    local restore = PlayButton(ctx, grid, "Restore", 105, function() SetCount(math.min(3, count + 1), count, nil, "Rekindle") end)
    restore:SetPoint("TOPLEFT", 117, 0)

    local headings = { "Empty", "One", "Two", "Full", "Transition" }
    for column, text in ipairs(headings) do Label(ctx, grid, text, 84 + (column - 1) * 114, 43, 100) end
    for row, width in ipairs({ 28, 32, 40 }) do
        local y = 61 + (row - 1) * 73
        Label(ctx, grid, width .. " px", 0, y + 20, 68, "controlLabel")
        for column = 1, #headings do
            local tile = C.Panel(ctx, grid, true, "worked_iron")
            tile:SetSize(104, 64)
            tile:SetPoint("TOPLEFT", 74 + (column - 1) * 114, -y)
            local stage = C.Frame(ctx, "Frame", tile)
            stage:SetPoint("TOPLEFT", 3, -3)
            stage:SetPoint("BOTTOMRIGHT", -3, 3)
            local cell, values = Specimen(ctx, stage, 6)(width)
            local specimen = { cell = cell, width = width, values = values, ground = Ground(ctx, stage), charge = column - 1 }
            seats[#seats + 1] = specimen
            if column == #headings then live[#live + 1] = specimen end
        end
    end

    function grid:Layout() end
    function grid:StageEmbers(stage)
        if stage == "depleted" then SetCount(2, 3, 1, "Spent")
        elseif stage == "rekindle" then SetCount(2, 1, .24, "Rekindle peak")
        elseif stage == "decay" then SetCount(2, 1, .65, "Rekindle decay")
        else SetCount(2, nil, nil, "Static") end
    end
    function grid:ShowGround(ground)
        for _, specimen in ipairs(seats) do specimen.ground(ground) end
        self.ground = ground
    end
    function grid:ReviewDetails() return { caption = "Charge Embers · same spell · 28, 32, 40 logical px" } end
    function grid:CheckFixture(t, key)
        t:Fact(key .. ".fixture", self:ReviewDetails().caption)
        t:Fact(key .. ".charge.phase", phase)
        t:Fact(key .. ".charge.transition.count", count)
        t:Fact(key .. ".specimens", #seats)
    end
    grid:HookScript("OnShow", function()
        for _, specimen in ipairs(seats) do
            if specimen.charge < 4 then
                specimen.cell.Count:SetText(tostring(specimen.charge))
                H.Pose(specimen.cell, specimen.charge, 3, specimen.width, nil, nil, specimen.values)
            end
        end
        grid:StageEmbers()
    end)
    grid:HookScript("OnHide", function()
        for _, specimen in ipairs(seats) do H.Clear(specimen.cell) end
    end)
    return grid
end
