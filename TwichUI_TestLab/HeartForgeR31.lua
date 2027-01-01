-- R3.1 comparison pages: R3 as the control beside the clearer health read, the proof color preset, the cast edge and
-- the intended placement. Static fixtures only; nothing here moves a real frame or reads live values.
local R = TwichUI
local C = R.DesignComponents
local V = R.TestLab.HeartForgeView
local R31 = {}
R.TestLab.HeartForgeR31 = R31

R31.order = { "r31-materials", "r31-sigils", "r31-health70", "r31-health100", "r31-incoming", "r31-hidden",
    "r31-endpoints", "r31-casting", "r31-gameplay-idle", "r31-gameplay-cast", "r31-gameplay-below" }
R31.titles = { "Colors", "Class sigils", "At 70%", "At 100%", "Incoming", "No text", "Endpoints",
    "Casting", "Idle", "With cast", "Below" }

local margin, stride = 16, 370
local columns = { "R3 · current", "B · fitted, clear edge", "B · proof colors" }
local theme, Label

local function Token(class)
    return class == "WARRIOR" and "RAGE" or class == "ROGUE" and "ENERGY" or "MANA"
end

-- variant: 1 the R3 control, 2 the new read and left-end fit in current colors, 3 the same in the proof colors.
local function Vitals(parent, x, y, variant, fixture)
    local class = fixture.class or "PRIEST"
    local token = Token(class)
    local view = V.R3Vitals(parent, theme, fixture.width, variant > 1)
    view:SetPoint("TOPLEFT", x, -y)
    V.R3Class(view, class)
    view.power:SetStatusBarColor(R.ClassBarResources.Color(token))
    if variant == 3 then V.R3Preset(view, token) end
    local health, power = fixture.health, fixture.power or 65
    V.R3Set(view, "health", health)
    V.R3Set(view, "power", power)
    view.healthText:SetFormattedText("%d / %d", health * 50, 5000)
    if token == "MANA" then view.powerText:SetFormattedText("%d / %d", power * 35, 3500)
    else view.powerText:SetFormattedText("%d / %d", power, 100) end
    view.rim:SetShown(fixture.rim or health <= 20)
    if fixture.incoming then
        if pcall(V.R3Heal, view, fixture.incoming) then
            if variant > 1 then V.R3Mint(view) end
        else Label(parent, "Fill anchor unavailable", x, y + 58) end
    end
    local shield = fixture.shield or 0
    local ok = pcall(variant == 1 and V.R3Ward or V.R3ClearWard, view, shield)
    if not ok then Label(parent, "Protection unavailable", x, y + 58) end
    -- A capped rail cannot show more than one bar of protection, so the total is written out.
    if variant > 1 and shield > 0 then V.R3Absorb(view, fixture.total) end
    if fixture.hidden then view.readout:Hide() end
    view:Show()
    return view
end

local function Cast(parent, x, y, variant, fixture, width)
    local view = V.R3Cast(parent, theme, width)
    view:SetPoint("TOPLEFT", x, -y)
    if variant == 3 then V.R3Preset(view) end
    view.caption:SetText(fixture.name)
    if fixture.interrupted then
        view.bar:SetStatusBarColor(theme:Color("error"))
    else
        view.seconds:SetFormattedText("%.1f s", fixture.seconds)
    end
    V.R3Set(view, "bar", fixture.progress)
    if not fixture.interrupted then
        local ok = pcall(V.R3CastFlow, view, fixture.progress)
        if ok and variant > 1 then ok = pcall(V.R3CastEdge, view) end
        if not ok then Label(parent, "Fill anchor unavailable", x, y + 28) end
    end
    view:Show()
    return view
end

local function Headers(page, names)
    for i, name in ipairs(names) do Label(page, name, margin + (i - 1) * stride, 0, "body") end
end

local totals = { [0] = "", [10] = "500 absorb", [38] = "1,900 absorb", [130] = "6,500 absorb" }

local function Read(health, incoming)
    return function(page)
        Headers(page, columns)
        for i, shield in ipairs({ 0, 10, 38, 130 }) do
            local y = 20 + 88 * (i - 1)
            for column = 1, 3 do
                local x = margin + stride * (column - 1)
                Label(page, shield .. "% absorb", x, y)
                Vitals(page, x, y + 22, column, { health = health, shield = shield, incoming = incoming,
                    total = totals[shield] })
            end
        end
    end
end

local function Hidden(page)
    Headers(page, columns)
    for i, fixture in ipairs({
        { "70% health, 38% absorb", 70, 38 }, { "70% health, 130% absorb", 70, 130 },
        { "70% health, 38% absorb, 15% incoming", 70, 38, 15 }, { "100% health, 38% absorb", 100, 38 },
    }) do
        local y = 20 + 88 * (i - 1)
        for column = 1, 3 do
            local x = margin + stride * (column - 1)
            Label(page, fixture[1], x, y)
            Vitals(page, x, y + 22, column, { health = fixture[2], shield = fixture[3], incoming = fixture[4],
                total = totals[fixture[3]], hidden = true })
        end
    end
end

local function Materials(page)
    Headers(page, { "Current theme", "Proof preset", "Proof preset · no text" })
    local variants = { 1, 3, 3 }
    for i, fixture in ipairs({ { "Full", 100, 100 }, { "Partial", 68, 75 }, { "Critical", 17, 35 } }) do
        local y = 20 + 78 * (i - 1)
        for column = 1, 3 do
            local x = margin + stride * (column - 1)
            Label(page, fixture[1], x, y)
            Vitals(page, x, y + 17, variants[column],
                { health = fixture[2], power = fixture[3], hidden = column == 3 })
        end
    end
    for column = 1, 3 do
        local x = margin + stride * (column - 1)
        Label(page, "Cast · 54%", x, 254)
        local cast = V.R3Cast(page, theme)
        cast:SetPoint("TOPLEFT", x, -272)
        if variants[column] == 3 then V.R3Preset(cast) end
        cast.caption:SetText("Greater Heal")
        cast.seconds:SetText("1.1 s")
        V.R3Set(cast, "bar", 54)
        if column == 3 then cast.readout:Hide() end
        cast:Show()
    end
end

local function Sigils(page)
    local power = { WARRIOR = 66, ROGUE = 72 }
    for i, class in ipairs(V.classes) do
        local column, row = (i - 1) % 3, math.floor((i - 1) / 3)
        local x, y = margin + column * stride, row * 103
        Label(page, V.classNames[i], x, y, "body")
        Vitals(page, x, y + 21, 3, { class = class, health = 72, power = power[class] or 59 })
    end
end

-- The narrowest tested width with Last Stand forced on, unlabelled, so the ends of a fill can be told apart.
local function Endpoints(page)
    Headers(page, columns)
    for i, value in ipairs({ 0, 1, 50, 99, 100 }) do
        local y = 20 + 72 * (i - 1)
        Label(page, value .. "% health and mana · 300 wide", margin, y)
        for column = 1, 3 do
            Vitals(page, margin + stride * (column - 1), y + 14, column,
                { width = 300, health = value, power = value, rim = true, hidden = true })
        end
    end
end

local function Casting(page)
    local widths = V.r3.geometry.cast.widths
    for column, width in ipairs(widths) do Label(page, width .. " units wide", margin + stride * (column - 1), 0, "body") end
    for i, row in ipairs({
        { "R3 current · 50%", 1, { name = "Greater Heal", progress = 50, seconds = 1.2 } },
        { "B · 50%, edge behind the name", 3, { name = "Greater Heal", progress = 50, seconds = 1.2 } },
        { "B · 1%", 3, { name = "Greater Heal", progress = 1, seconds = 2.4 } },
        { "B · 99%", 3, { name = "Greater Heal", progress = 99, seconds = .1 } },
        { "B · channel draining, 38% left", 3, { name = "Mind Flay", progress = 38, seconds = 1.1 } },
        { "B · interrupted", 3, { name = "Interrupted", progress = 46, interrupted = true } },
    }) do
        local y = 20 + 57 * (i - 1)
        for column, width in ipairs(widths) do
            local x = margin + stride * (column - 1)
            Label(page, row[1], x, y)
            Cast(page, x, y + 20, row[2], row[3], width)
        end
    end
end

R31.layouts = {
    ["r31-materials"] = Materials, ["r31-sigils"] = Sigils, ["r31-health70"] = Read(70), ["r31-health100"] = Read(100),
    ["r31-incoming"] = Read(70, 15), ["r31-hidden"] = Hidden, ["r31-endpoints"] = Endpoints,
    ["r31-casting"] = Casting,
}

function R31.Use(owner, label)
    theme, Label = owner, label
end

-- The top of the player's own action bars under the middle of the screen, in UIParent units. Read only.
local barFrames = { "TwichUIActionBarStanceBar", "TwichUIActionBarPetBar", "ActionButton1",
    "MultiBarBottomLeftButton1", "MultiBarBottomRightButton1" }
for i = 1, 10 do barFrames[#barFrames + 1] = "TwichUIActionBar" .. i end

local function Rect(name)
    local frame = _G[name]
    if not frame then return end
    local ok, left, bottom, width, height = pcall(function()
        if not frame:IsVisible() then return end
        local ratio = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
        local l, b, w, h = frame:GetRect()
        return l * ratio, b * ratio, w * ratio, h * ratio
    end)
    if ok then return left, bottom, width, height end
end

function R31.Placement()
    local screenWidth, screenHeight = UIParent:GetSize()
    local top, source
    for _, name in ipairs(barFrames) do
        local left, bottom, width, height = Rect(name)
        if left and left < screenWidth / 2 + 172 and left + width > screenWidth / 2 - 172
            and bottom + height < screenHeight / 2 and (not top or bottom + height > top) then
            top, source = bottom + height, name
        end
    end
    local spec = V.r3.geometry
    local cast = top and top + 6 or V.bottom - spec.cast.gap - spec.cast.height
    local vitals = cast + spec.cast.height + spec.cast.gap
    local _, timeflow = Rect("TwichUITimeflow")
    return { barTop = top, source = source or "none found", cast = cast, vitals = vitals, timeflow = timeflow,
        overlap = timeflow ~= nil and timeflow < vitals + spec.vitals.height }
end

-- A temporary preview at the intended spot (or the earlier one below the bars). Nothing of the player's moves.
function R31.Gameplay(key)
    local spec = V.r3.geometry
    local below = key == "r31-gameplay-below"
    local place = R31.Placement()
    local cast = below and V.bottom - spec.cast.gap - spec.cast.height or place.cast
    local host = C.Frame(theme, "Frame", UIParent)
    host:SetSize(370, spec.vitals.height + spec.cast.gap + spec.cast.height)
    host:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, cast)
    host:SetFrameStrata("HIGH")
    local tile = Vitals(host, 0, 0, 3, { health = 68, power = 75 })
    tile:ClearAllPoints()
    tile:SetPoint("TOP", host, "TOP")
    if key ~= "r31-gameplay-idle" then
        local view = Cast(host, 0, 0, 3, { name = "Greater Heal", progress = 54, seconds = 1.1 })
        view:ClearAllPoints()
        view:SetPoint("BOTTOM", host, "BOTTOM")
    end
    return host
end
