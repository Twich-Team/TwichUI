-- R3.1 comparison pages: R3 as the control beside the clearer health read, the proof color preset, the cast edge and
-- the intended placement. Static fixtures only; nothing here moves a real frame or reads live values.
local R = TwichUI
local C = R.DesignComponents
local V = R.TestLab.HeartForgeView
local R31 = {}
R.TestLab.HeartForgeR31 = R31

R31.order = { "r31-materials", "r31-sigils", "r31-health70", "r31-hidden", "r31-health100", "r31-ends1",
    "r31-ends2", "r31-bare1", "r31-bare2", "r31-casting", "r31-gameplay-idle", "r31-gameplay-cast",
    "r31-gameplay-pressed", "r31-gameplay-below" }
R31.titles = { "Colors", "Classes", "At 70%", "No text", "At full", "Ends 1", "Ends 2", "Bare 1", "Near full",
    "Casting", "Idle", "Cast", "Pressed", "Below" }

local margin, stride = 16, 370
local markers = { { "Fine warm line", "fine" }, { "Fine, strong under shield", "adaptive" },
    { "Solid white (before)", "strong" } }
local theme, Label
local Core = R.PersonalVitals
local D = Core.Renderer

-- A fixture's style: the shipped defaults, never the player's saved settings.
function R31.Style(useTheme, variant, extra)
    local style = {}
    for key, value in pairs(Core.Config.DEFAULTS) do style[key] = value end
    style.colors = Core.Colors(useTheme, variant == 3 and "heartforge" or "theme")
    for key, value in pairs(extra or {}) do style[key] = value end
    return style
end

-- variant: 1 the R3 control, 2 the fitted candidate in current colors, 3 the same in the proof colors.
local function Vitals(parent, x, y, variant, fixture)
    local class = fixture.class or "PRIEST"
    local role = D.PowerRole(class)
    local health, power = fixture.health, fixture.power or 65
    local mana = role == "mana"
    local powerNow, powerMax = mana and math.floor(power * 35) or power, mana and 3500 or 100
    local healthText = ("%d / %d"):format(math.floor(health * 50), 5000)
    local powerText = ("%d / %d"):format(powerNow, powerMax)
    local rim = fixture.rim
    if rim == nil then rim = health <= 20 end
    local shield = fixture.shield or 0
    local view
    if variant == 1 then
        view = V.R3Vitals(parent, theme, fixture.width)
        V.R3Class(view, class)
        V.R3Color(view, "power", R.ClassBarResources.Color(role:upper()))
        V.R3Set(view, "health", health)
        V.R3Set(view, "power", power)
        view.healthText:SetText(healthText)
        view.powerText:SetText(powerText)
        view.rim:SetShown(rim)
        if fixture.incoming and not pcall(V.R3Heal, view, fixture.incoming) then
            Label(parent, "Fill anchor unavailable", x, y + 58)
        end
        if not pcall(V.R3Ward, view, shield) then Label(parent, "Protection unavailable", x, y + 58) end
    else
        view = D.Vitals(parent, theme)
        local ok = pcall(view.SetStyle, view, R31.Style(theme, variant, { width = fixture.width, class = class,
            edgeStyle = fixture.style, sigil = class == "ROGUE" and not fixture.lifted and V.R3Path("sigils/rogue") or nil }))
        -- A capped rail cannot show more than one bar of protection, so the total is written out.
        ok = ok and pcall(view.Update, view, { health = health * 50, healthMax = 5000, power = powerNow, powerMax = powerMax,
            incoming = (fixture.incoming or 0) * 50, absorb = shield * 50, rim = rim, healthText = healthText,
            powerText = powerText, absorbText = shield > 0 and fixture.total or "" })
        if not ok then Label(parent, "Fill anchor unavailable", x, y + 58) end
    end
    view:SetPoint("TOPLEFT", x, -y)
    if fixture.hidden then view.readout:Hide() end
    view:Show()
    return view
end

local function Cast(parent, x, y, variant, fixture, width)
    local view
    if variant == 1 then
        -- The control keeps the kit's streak and theme color.
        view = V.R3Cast(parent, theme, width)
        view.caption:SetText(fixture.name)
        if fixture.interrupted then view.bar:SetStatusBarColor(theme:Color("error"))
        else view.seconds:SetFormattedText("%.1f s", fixture.seconds) end
        V.R3Set(view, "bar", fixture.progress)
        if not fixture.interrupted and not pcall(V.R3CastFlow, view, fixture.progress) then
            Label(parent, "Fill anchor unavailable", x, y + 28)
        end
    else
        view = D.Cast(parent, theme)
        local ok = pcall(view.SetStyle, view, R31.Style(theme, variant, { castWidth = width }))
        ok = ok and pcall(view.Update, view, { progress = fixture.progress, name = fixture.name,
            interrupted = fixture.interrupted, seconds = fixture.seconds and ("%.1f s"):format(fixture.seconds) })
        if not ok then Label(parent, "Fill anchor unavailable", x, y + 28) end
    end
    view:SetPoint("TOPLEFT", x, -y)
    view:Show()
    return view
end

local function Headers(page, names)
    for i, name in ipairs(names) do Label(page, name, margin + (i - 1) * stride, 0, "body") end
end

local totals = { [0] = "", [38] = "1,900 absorb", [130] = "6,500 absorb" }

-- One row per fixture, the health boundary treatments side by side.
local function Markers(rows, hidden)
    return function(page)
        Headers(page, { markers[1][1], markers[2][1], markers[3][1] })
        for i, row in ipairs(rows) do
            local y = 20 + 88 * (i - 1)
            for column = 1, 3 do
                local x = margin + stride * (column - 1)
                Label(page, row[1], x, y)
                Vitals(page, x, y + 22, 3, { health = row[2], shield = row[3], incoming = row[4],
                    total = totals[row[3]], style = markers[column][2], hidden = hidden })
            end
        end
    end
end

local pressed = {
    { "70% health", 70, 0 }, { "70% health, 38% absorb", 70, 38 }, { "70% health, 130% absorb", 70, 130 },
    { "70% health, 15% incoming, 130% absorb", 70, 130, 15 },
}
local full = {
    { "100% health", 100, 0 }, { "100% health, 38% absorb", 100, 38 }, { "100% health, 130% absorb", 100, 130 },
    { "70% health, 15% incoming", 70, 0, 15 },
}

local function Materials(page)
    Headers(page, { "R3 · current theme", "Fitted · proof colors", "Fitted · no text" })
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
end

local function Sigils(page)
    local power = { WARRIOR = 66, ROGUE = 72 }
    for i, class in ipairs(V.classes) do
        local column, row = (i - 1) % 3, math.floor((i - 1) / 3)
        local x, y = margin + column * stride, row * 94
        Label(page, V.classNames[i], x, y, "body")
        Vitals(page, x, y + 20, 3, { class = class, health = 72, power = power[class] or 59 })
    end
    for i, row in ipairs({ { "Rogue · original", "ROGUE" }, { "Rogue · lifted", "ROGUE", true },
        { "Hunter", "HUNTER" } }) do
        local x = margin + (i - 1) * stride
        Label(page, row[1], x, 296, "body")
        Vitals(page, x, 316, 3, { class = row[2], lifted = row[3], health = 72, power = power[row[2]] or 59 })
    end
end

-- Health and power take different values from one list, so each is seen on its own.
local values = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 50, 98, 98.5, 99, 99.5, 100 }

local function Ends(first, bare)
    return function(page)
        local spec = V.r3.geometry.vitals.widths
        local columns, names
        if bare then
            columns = { margin, margin + stride, margin + 2 * stride }
            names = { "300 · no text", "300 · Last Stand, no text", "300 · Last Stand, numbers" }
        else
            columns = { margin, margin + spec[1] + 16, margin + spec[1] + spec[2] + 32 }
            names = { "300 units", "344 units", "410 units" }
        end
        for i, name in ipairs(names) do Label(page, name, columns[i], 0, "body") end
        for row = 1, 5 do
            local index = first + row - 1
            local health, power = values[index], values[#values + 1 - index]
            local y = 20 + 72 * (row - 1)
            Label(page, ("%s%% health, %s%% mana"):format(health, power), margin, y)
            for column = 1, 3 do
                local fixture = { health = health, power = power, rim = false, width = spec[column] }
                if bare then
                    fixture.width, fixture.rim, fixture.hidden = 300, column > 1, column < 3
                end
                Vitals(page, columns[column], y + 14, 3, fixture)
            end
        end
    end
end

local function Casting(page)
    local widths = V.r3.geometry.cast.widths
    for column, width in ipairs(widths) do Label(page, width .. " units wide", margin + stride * (column - 1), 0, "body") end
    for i, row in ipairs({
        -- Steps of one cast, so the edge is seen against each part of the name.
        { "42%", 3, { name = "Greater Heal", progress = 42, seconds = 1.4 } },
        { "46%", 3, { name = "Greater Heal", progress = 46, seconds = 1.3 } },
        { "50%", 3, { name = "Greater Heal", progress = 50, seconds = 1.2 } },
        { "54%", 3, { name = "Greater Heal", progress = 54, seconds = 1.1 } },
        { "58%", 3, { name = "Greater Heal", progress = 58, seconds = 1 } },
        { "62%", 3, { name = "Greater Heal", progress = 62, seconds = .9 } },
        { "50%, long name", 3, { name = "Greater Blessing of Sanctuary", progress = 50, seconds = 1.2 } },
    }) do
        local y = 19 + 52 * (i - 1)
        for column, width in ipairs(widths) do
            local x = margin + stride * (column - 1)
            Label(page, row[1], x, y)
            Cast(page, x, y + 18, row[2], row[3], width)
        end
    end
end

R31.layouts = {
    ["r31-materials"] = Materials, ["r31-sigils"] = Sigils, ["r31-health70"] = Markers(pressed),
    ["r31-hidden"] = Markers(pressed, true), ["r31-health100"] = Markers(full), ["r31-ends1"] = Ends(1),
    ["r31-ends2"] = Ends(6), ["r31-bare1"] = Ends(1, true), ["r31-bare2"] = Ends(11), ["r31-casting"] = Casting,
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
    local _, timeflow, _, timeflowHeight = Rect("TwichUITimeflow")
    return { barTop = top, source = source or "none found", cast = cast, vitals = vitals, timeflow = timeflow,
        timeflowTop = timeflow and timeflow + timeflowHeight,
        -- The absorb total needs room above the frame as well.
        overlap = timeflow ~= nil and timeflow < vitals + spec.vitals.height + 14 and timeflow + timeflowHeight > cast }
end

-- A temporary preview at the intended spot (or the earlier one below the bars). Nothing of the player's moves, and
-- the vitals keep their place whether or not a cast shows under them.
function R31.Gameplay(key)
    local spec = V.r3.geometry
    local below = key == "r31-gameplay-below"
    local place = R31.Placement()
    local cast = below and V.bottom - spec.cast.gap - spec.cast.height or place.cast
    local host = C.Frame(theme, "Frame", UIParent)
    host:SetSize(370, spec.vitals.height + spec.cast.gap + spec.cast.height + 16)
    host:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, cast)
    host:SetFrameStrata("HIGH")
    local fixture = { health = 68, power = 75 }
    if key == "r31-gameplay-pressed" then
        fixture = { health = 70, power = 65, incoming = 15, shield = 130, total = "6,500 absorb (sample)" }
    end
    local tile = Vitals(host, 0, 0, 3, fixture)
    tile:ClearAllPoints()
    tile:SetPoint("BOTTOM", host, "BOTTOM", 0, spec.cast.height + spec.cast.gap)
    if key == "r31-gameplay-cast" or below then
        local view = Cast(host, 0, 0, 3, { name = "Greater Heal", progress = 54, seconds = 1.1 })
        view:ClearAllPoints()
        view:SetPoint("BOTTOM", host, "BOTTOM")
    end
    return host
end
