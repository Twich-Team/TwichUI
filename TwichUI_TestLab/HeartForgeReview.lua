-- Static, gameplay-scale fixtures for the Heart Forge material review.
local R = TwichUI
local C, Theme = R.DesignComponents, R.DesignTheme
local TL = R.TestLab
local V, E, Live = TL.HeartForgeView, TL.HeartForgeEffects, TL.Live
local R31 = TL.HeartForgeR31
local Review = {}
TL.HeartForgeReview = Review

local signature, previous = V.profiles.signature, V.reconstructedSignature
local order = { "assembly", "endpoints", "overlays", "type", "sigils", "casting", "gameplay" }
local layeredOrder = { "v2-assembly", "v2-endpoints", "v2-sigils", "v2-casting", "v2-ward", "v2-wardamount",
    "v2-gameplay" }
local titles = { assembly = "Assembly", endpoints = "Endpoints", overlays = "Wardglass", type = "Numbers",
    sigils = "Class sigils", casting = "Casting", gameplay = "Gameplay" }
local layeredTitles = { "Assembly", "Endpoints", "Class sigils", "Casting", "Wardglass", "Amounts",
    "Gameplay" }
local r3Order = { "r3-assembly", "r3-endpoints", "r3-widths", "r3-sigils", "r3-casting", "r3-states", "r3-gameplay" }
local r3Titles = { "Assembly", "Endpoints", "Widths", "Class sigils", "Casting", "States", "Gameplay" }
local pages, buttons, gameplay = {}, {}, {}
local panel, heading, stageToggle, theme, capturing
local suite = "heart-forge-second-forging"
local layeredSuite = "heart-forge-v2-layered"
local r3Suite = "heart-forge-r3"
local r31Suite = "heart-forge-r31"
local margin, gutter = 16, 18
local stride = previous.width + gutter
local fits = {}

local function Stage(key)
    local prefix = key:sub(1, 3)
    return prefix == "v2-" and "v2" or prefix == "r3-" and "r3" or prefix == "r31" and "r31" or "v1"
end

local function IsLayered(key)
    return Stage(key) == "v2"
end

local function Label(parent, text, x, y, style)
    local label = C.Text(theme, parent, style or "supporting", text)
    label:SetPoint("TOPLEFT", x, -y)
    return label
end

local function FixtureBar(bar, value)
    bar:SetMinMaxValues(0, 100)
    bar:SetValue(value)
end

local function Fit(view, kind)
    local ok, applied = pcall(V.FitProbe, view, kind)
    local outcome = ok and applied == true and "attached" or "bounded"
    if fits[kind] ~= "bounded" then fits[kind] = outcome end
    return outcome == "attached"
end

local function Vitals(parent, x, y, profile, class, health, power, incoming, shield)
    local view = profile.layered and V.LayeredVitals(parent, theme) or V.Vitals(parent, theme, false, profile)
    view:SetPoint("TOPLEFT", x, -y)
    V.SetClass(view, class)
    local token = class == "WARRIOR" and "RAGE" or class == "ROGUE" and "ENERGY" or "MANA"
    V.SetPowerColor(view, R.ClassBarResources.Color(token))
    FixtureBar(view.health, health)
    FixtureBar(view.power, power)
    if view.incoming then FixtureBar(view.incoming, incoming or 0) end
    if view.shield then FixtureBar(view.shield, shield or 0) end
    view.healthText:SetFormattedText("%d / %d", health * 50, 5000)
    if view.powerText then view.powerText:SetFormattedText("%d / %d", power * 35, 3500) end
    local criticalAlpha = math.max(0, math.min(1, (25 - health) / 5))
    if profile.layered then view.critical:SetAlpha(criticalAlpha) else E.LastStand(view, criticalAlpha) end
    view:Show()
    return view
end

local function Cast(parent, x, y, profile, text, progress, remaining, fitted)
    local view = profile.layered and V.LayeredCast(parent, theme) or V.Cast(parent, theme, profile)
    view:SetPoint("TOPLEFT", x + (profile.width - profile.castWidth) / 2, -y)
    if fitted and not Fit(view, "cast") then Label(parent, "Mask unavailable", x, y + 24) end
    view.caption:SetText(text)
    if view.castTime and remaining then
        view.caption:ClearAllPoints()
        view.caption:SetPoint("CENTER", view.bar, "CENTER", -17, 0)
        view.caption:SetWidth(view.trackWidth - 72)
        view.castTime:SetFormattedText("%.1f s", remaining)
        view.castTime:Show()
    end
    FixtureBar(view.bar, progress)
    view:Show()
    if fitted then
        local ok = pcall(V.CastEdge, view, false)
        if ok then
            view.flowEdge:SetShown(progress > 0)
        else
            Label(parent, "Fill anchor unavailable", x, y + 31)
        end
    end
    return view
end

local function Headers(page, ...)
    for i, title in ipairs({ ... }) do Label(page, title, margin + (i - 1) * stride, 0, "body") end
end

local function Assembly(page)
    local mid, right = margin + stride, margin + 2 * stride
    Headers(page, "Original artwork", "Reconstructed Signature", "Revised Signature")
    local shell, cast = V.SourceArtwork(page, theme)
    shell:SetPoint("TOPLEFT", margin, -47)
    cast:SetPoint("TOPLEFT", margin + (signature.width - signature.castWidth) / 2, -115)
    Label(page, "Kit housing, socket and sigil without fills", margin, 156)
    Label(page, "Wardglass", margin, 203)
    V.SourceForecast(page, margin, 221, "wardglass")
    Label(page, "Healing prediction", margin + 162, 203)
    V.SourceForecast(page, margin + 162, 221, "healing-prediction")
    local rows = {
        { "63% health · 48% mana · incoming heal and absorb", 63, 48, 21, 32 },
        { "100% health · 100% mana · absorb", 100, 100, 0, 44 },
        { "17% health · 32% mana · critical", 17, 32, 0, 0 },
    }
    for i, fixture in ipairs(rows) do
        local y = 28 + (i - 1) * 93
        Label(page, fixture[1], mid, y)
        Label(page, fixture[1], right, y)
        Vitals(page, mid, y + 19, previous, "PRIEST", unpack(fixture, 2, 5))
        Vitals(page, right, y + 19, signature, "PRIEST", unpack(fixture, 2, 5))
    end
    Label(page, "Mint · incoming healing   Blue · Wardglass", right, 302)
end

local function Endpoints(page)
    Headers(page, "Reconstructed Signature", "Revised · bounded fill", "Revised · fitted window probe")
    for i, value in ipairs({ 0, 1, 50, 99, 100 }) do
        local y = 22 + (i - 1) * 67
        Label(page, value .. "% health and mana", margin, y)
        Vitals(page, margin, y + 14, previous, "PRIEST", value, value)
        Vitals(page, margin + stride, y + 14, signature, "PRIEST", value, value)
        local view = Vitals(page, margin + 2 * stride, y + 14, signature, "PRIEST", value, value)
        local health, power = Fit(view, "health"), Fit(view, "power")
        if not (health and power) then Label(page, "Mask unavailable for one or more channels", margin + 2 * stride, y) end
    end
end

local function Sigils(page, profile)
    for i, class in ipairs(V.classes) do
        local column, row = (i - 1) % 3, math.floor((i - 1) / 3)
        local x, y = margin + column * stride, row * 103
        Label(page, V.classNames[i], x, y, "body")
        Vitals(page, x, y + 21, profile or signature, class, 72, 59, 14, 29)
    end
end

local function ForecastProbe(view, amount)
    local ok, edge = pcall(V.Edge, view)
    if ok then
        FixtureBar(edge, amount)
        edge:Show()
        view.incoming:Hide()
    end
end

local function Overlays(page)
    Headers(page, "A · Crystal sheath", "B · Crystal extension + inset", "C · Crystal inset")
    local rows = {
        { "35% health · 23% incoming · 40% absorb", 35, 23, 40 },
        { "70% health · 30% incoming · 20% absorb", 70, 30, 20 },
        { "100% health · 38% absorb", 100, 0, 38 },
    }
    for i, fixture in ipairs(rows) do
        local y = 26 + (i - 1) * 98
        for j = 1, 3 do
            local x = margin + (j - 1) * stride
            Label(page, fixture[1], x, y)
            local view = Vitals(page, x, y + 19, signature, "PRIEST", fixture[2], 65, fixture[3], fixture[4])
            ForecastProbe(view, fixture[3])
            if j ~= 1 then
                local inset = V.ReviewWard(view, "inset")
                FixtureBar(inset, fixture[4])
                view.shield:Hide()
            end
            if j == 2 then
                local ok, edge = pcall(V.ReviewWard, view, "extension")
                if ok then FixtureBar(edge, fixture[4]) end
            end
        end
    end
    Label(page, "The inset preserves total shield coverage when the extension reaches the cap.", margin, 313)
end

local function Numbers(page)
    Headers(page, "Centered current / max", "Right-aligned current / max", "Centered percent")
    for i, value in ipairs({ 100, 65, 17 }) do
        local y = 30 + (i - 1) * 92
        for j = 1, 3 do
            local x = margin + (j - 1) * stride
            local view = Vitals(page, x, y, signature, "PRIEST", value, 62, value == 100 and 0 or 23, 27)
            ForecastProbe(view, value == 100 and 0 or 23)
            if j == 2 then
                for _, number in ipairs({ { view.healthText, view.health }, { view.powerText, view.power } }) do
                    number[1]:ClearAllPoints()
                    number[1]:SetPoint("RIGHT", number[2], "RIGHT", -7, 0)
                    number[1]:SetJustifyH("RIGHT")
                end
            elseif j == 3 then
                view.healthText:SetFormattedText("%d%%", value)
                view.powerText:SetFormattedText("%d%%", 62)
            end
        end
    end
    Label(page, "Reduced numbers", margin, 301, "body")
    local view = Vitals(page, margin + stride, 280, signature, "PRIEST", 65, 62, 23, 27)
    view.healthText:SetFormattedText("%d", 3250)
    view.powerText:Hide()
end

local function Casting(page)
    Headers(page, "Reconstructed Signature", "Revised · bounded fill", "Revised · fitted window probe")
    local probeX = margin + 2 * stride
    local rows = {
        { "Cast · 0% elapsed", "Greater Heal", 0, 2.4 },
        { "Cast · 1% elapsed", "Greater Heal", 1, 2.4 },
        { "Cast · 50% elapsed", "Greater Heal", 50, 1.2 },
        { "Channel · 38% remaining", "Mind Flay", 38, 1.1 },
        { "Cast · 99% elapsed", "Greater Heal", 99, .1 },
        { "Cast · 100% elapsed", "Greater Heal", 100, 0 },
    }
    for i, fixture in ipairs(rows) do
        local y = 24 + (i - 1) * 55
        for j = 1, 3 do Label(page, fixture[1], margin + (j - 1) * stride, y) end
        Cast(page, margin, y + 16, previous, fixture[2], fixture[3])
        Cast(page, margin + stride, y + 16, signature, fixture[2], fixture[3], fixture[4])
        Cast(page, probeX, y + 16, signature, fixture[2], fixture[3], fixture[4], true)
    end
end

local function LightGround(page, x, y, width, height)
    local ground = C.Fill(theme, page, "supportText", .70, "BACKGROUND")
    ground:ClearAllPoints()
    ground:SetPoint("TOPLEFT", x, -y)
    ground:SetSize(width, height)
end

local function LayeredAssembly(page)
    Headers(page, "Reconstructed V1", "Second Forging V1", "V2.2 · trim only")
    for i, fixture in ipairs({
        { "Full health and power", 100, 100 }, { "Partial health and power", 68, 75 }, { "Critical health", 17, 35 },
    }) do
        local y = 28 + 92 * (i - 1)
        for column, profile in ipairs({ previous, signature, V.layered }) do
            local x = margin + stride * (column - 1)
            Label(page, fixture[1], x, y)
            Vitals(page, x, y + 17, profile, "PRIEST", fixture[2], fixture[3])
        end
    end
end

local function LayeredEndpoints(page)
    Headers(page, "V1 · bounded fill", "V2.2 · trim only", "V2.2 · light surface")
    for i, value in ipairs({ 0, 1, 50, 99, 100 }) do
        local y = 22 + 67 * (i - 1)
        Label(page, value .. "% health and mana", margin, y)
        LightGround(page, margin + 2 * stride - 3, y + 12, 350, 56)
        Vitals(page, margin, y + 13, signature, "PRIEST", value, value)
        Vitals(page, margin + stride, y + 13, V.layered, "PRIEST", value, value)
        Vitals(page, margin + 2 * stride, y + 13, V.layered, "PRIEST", value, value)
    end
end

local function LayeredCasting(page)
    Headers(page, "V1 · bounded fill", "V2.2 · trim only", "V2.2 · light surface")
    for i, value in ipairs({ 0, 1, 50, 38, 99, 100 }) do
        local y = 23 + 55 * (i - 1)
        local caption = i == 4 and "Mind Flay" or "Greater Heal"
        local label = i == 4 and "Channel · 38% remaining" or ("Cast · %d%% elapsed"):format(value)
        for column, profile in ipairs({ signature, V.layered, V.layered }) do
            local x = margin + stride * (column - 1)
            Label(page, label, x, y)
            if column == 3 then LightGround(page, x + 36, y + 14, 272, 31) end
            Cast(page, x, y + 17, profile, caption, value)
        end
    end
end

-- Synthetic quantities only. Incoming healing starts at the health edge; protection is shown three ways.
local function WardComparison(page, rows)
    Headers(page, "A · Crystal extension", "B · Crystal laminate", "C · Separate total inset")
    for i, fixture in ipairs(rows) do
        local y = 22 + 86 * (i - 1)
        local health, incoming, shield = fixture[2], fixture[3], fixture[4]
        for column = 1, 3 do
            local x = margin + stride * (column - 1)
            Label(page, fixture[1], x, y)
            local view = Vitals(page, x, y + 15, V.layered, "PRIEST", health, 65)
            local heal
            if incoming > 0 then
                local ok, bar = pcall(V.LayeredProjection, view, "healing-prediction-v2")
                if ok then heal = bar; FixtureBar(heal, incoming) else Label(page, "Fill anchor unavailable", x, y + 70) end
            end
            if column == 1 then
                local ok, bar = pcall(V.LayeredProjection, view, "wardglass-v2", heal)
                if ok then FixtureBar(bar, shield) end
            elseif column == 2 then
                local ok, bar = pcall(V.LayeredLaminate, view)
                if not ok then
                    Label(page, "Reverse fill unavailable", x, y + 70)
                else
                    FixtureBar(bar, shield)
                    if shield > 0 then
                        local amount = C.Text(theme, view.readout, "gameplayValue", "", "bodyText")
                        amount:SetPoint("RIGHT", view.health, "RIGHT", -12, 0)
                        amount:SetFormattedText("Ward %d", shield * 50)
                        C.TextShadow(amount, 2)
                    end
                end
            else
                FixtureBar(V.LayeredInset(view), shield)
            end
        end
    end
end

local function LayeredWard(page)
    WardComparison(page, {
        { "0% health · 38% absorb", 0, 0, 38 },
        { "35% health · 23% incoming · 38% absorb", 35, 23, 38 },
        { "70% health · 20% incoming · 38% absorb", 70, 20, 38 },
        { "100% health · 38% absorb", 100, 0, 38 },
    })
end

local function LayeredWardAmounts(page)
    WardComparison(page, {
        { "100% health · no absorb", 100, 0, 0 },
        { "100% health · 10% absorb", 100, 0, 10 },
        { "70% health · 30% incoming · 10% absorb", 70, 30, 10 },
        { "100% health · 130% absorb", 100, 0, 130 },
    })
end

local function R3Vitals(page, x, y, class, health, power, width)
    local view = V.R3Vitals(page, theme, width)
    view:SetPoint("TOPLEFT", x, -y)
    V.R3Class(view, class)
    local token = class == "WARRIOR" and "RAGE" or class == "ROGUE" and "ENERGY" or "MANA"
    view.power:SetStatusBarColor(R.ClassBarResources.Color(token))
    V.R3Set(view, "health", health)
    V.R3Set(view, "power", power)
    view.healthText:SetFormattedText("%d / %d", health * 50, 5000)
    view.powerText:SetFormattedText("%d / %d", power * 35, 3500)
    view.rim:SetShown(health <= 20)
    view:Show()
    return view
end

local function R3Cast(page, x, y, caption, progress, remaining, width)
    local view = V.R3Cast(page, theme, width)
    view:SetPoint("TOPLEFT", x, -y)
    view.caption:SetText(caption)
    view.seconds:SetFormattedText("%.1f s", remaining)
    V.R3Set(view, "bar", progress)
    local ok = pcall(V.R3CastFlow, view, progress)
    view:Show()
    if not ok then Label(page, "Fill anchor unavailable", x, y + 27) end
    return view
end

local function R3Assembly(page)
    Headers(page, "V2.2", "R3", "R3 · light surface")
    for i, fixture in ipairs({
        { "Full health and power", 100, 100 }, { "Partial health and power", 68, 75 }, { "Critical health", 17, 35 },
    }) do
        local y = 28 + 92 * (i - 1)
        for column = 1, 3 do
            local x = margin + stride * (column - 1)
            Label(page, fixture[1], x, y)
            if column == 1 then
                Vitals(page, x, y + 17, V.layered, "PRIEST", fixture[2], fixture[3])
            else
                if column == 3 then LightGround(page, x - 3, y + 16, 350, 58) end
                R3Vitals(page, x, y + 17, "PRIEST", fixture[2], fixture[3])
            end
        end
    end
end

local function R3Endpoints(page)
    Headers(page, "R3", "R3 · no text", "R3 · light surface")
    for i, value in ipairs({ 0, 1, 50, 99, 100 }) do
        local y = 22 + 67 * (i - 1)
        Label(page, value .. "% health and mana", margin, y)
        LightGround(page, margin + 2 * stride - 3, y + 12, 350, 56)
        R3Vitals(page, margin, y + 13, "PRIEST", value, value)
        local bare = R3Vitals(page, margin + stride, y + 13, "PRIEST", value, value)
        bare.readout:Hide()
        R3Vitals(page, margin + 2 * stride, y + 13, "PRIEST", value, value)
    end
end

local function R3Widths(page)
    local widths = V.r3.geometry.vitals.widths
    local columns = { margin, margin + widths[1] + 16, margin + widths[1] + widths[2] + 32 }
    for column, width in ipairs(widths) do Label(page, width .. " units wide", columns[column], 0, "body") end
    for i, value in ipairs({ 0, 1, 50, 99, 100 }) do
        local y = 22 + 67 * (i - 1)
        Label(page, value .. "%", margin, y)
        for column, width in ipairs(widths) do R3Vitals(page, columns[column], y + 13, "PRIEST", value, value, width) end
    end
end

local function R3Sigils(page)
    for i, class in ipairs(V.classes) do
        local column, row = (i - 1) % 3, math.floor((i - 1) / 3)
        local x, y = margin + column * stride, row * 103
        Label(page, V.classNames[i], x, y, "body")
        R3Vitals(page, x, y + 21, class, 72, 59)
    end
end

local function R3Casting(page)
    local widths = V.r3.geometry.cast.widths
    for column, width in ipairs(widths) do Label(page, width .. " units wide", margin + stride * (column - 1), 0, "body") end
    for i, fixture in ipairs({
        { "Greater Heal", 0, 2.4 }, { "Greater Heal", 1, 2.4 }, { "Greater Heal", 50, 1.2 }, { "Mind Flay", 38, 1.1 },
        { "Greater Heal", 99, .1 }, { "Greater Heal", 100, 0 },
    }) do
        local y = 23 + 55 * (i - 1)
        local label = i == 4 and "Channel · 38% remaining" or ("Cast · %d%% elapsed"):format(fixture[2])
        for column, width in ipairs(widths) do
            local x = margin + stride * (column - 1)
            Label(page, label, x, y)
            R3Cast(page, x, y + 17, fixture[1], fixture[2], fixture[3], width)
        end
    end
end

-- Synthetic protection and healing, including the overlap and over-maximum cases.
local function R3States(page)
    Headers(page, "Full health", "70% health", "70% health · 15% incoming")
    for i, shield in ipairs({ 0, 10, 38, 130 }) do
        local y = 22 + 86 * (i - 1)
        for column = 1, 3 do
            local x = margin + stride * (column - 1)
            Label(page, shield .. "% absorb", x, y)
            local view = R3Vitals(page, x, y + 17, "PRIEST", column == 1 and 100 or 70, 65)
            if column == 3 and not pcall(V.R3Heal, view, 15) then Label(page, "Fill anchor unavailable", x, y + 74) end
            if not pcall(V.R3Ward, view, shield) then Label(page, "Reverse fill unavailable", x, y + 74) end
        end
    end
end

local layouts = { assembly = Assembly, endpoints = Endpoints, overlays = Overlays, type = Numbers, sigils = Sigils, casting = Casting,
    ["v2-assembly"] = LayeredAssembly, ["v2-endpoints"] = LayeredEndpoints,
    ["v2-sigils"] = function(page) Sigils(page, V.layered) end, ["v2-casting"] = LayeredCasting,
    ["v2-ward"] = LayeredWard, ["v2-wardamount"] = LayeredWardAmounts,
    ["r3-assembly"] = R3Assembly, ["r3-endpoints"] = R3Endpoints, ["r3-widths"] = R3Widths, ["r3-sigils"] = R3Sigils,
    ["r3-casting"] = R3Casting, ["r3-states"] = R3States }
for key, layout in pairs(R31.layouts) do layouts[key] = layout end

local function ShowPage(key)
    local stage = Stage(key)
    heading:SetText(stage == "r31" and "Heart Forge · R3.1 comparison" or stage == "r3" and "Heart Forge · R3 candidate" or stage == "v2" and "Heart Forge · V2 Layered"
        or "Heart Forge · Material review")
    panel.stage = stage
    stageToggle:SetText(stage == "r31" and "R3 candidate" or stage == "r3" and "V2 Layered" or stage == "v2" and "Second Forging"
        or "R3.1")
    for name, page in pairs(pages) do page:SetShown(name == key) end
    for name, button in pairs(buttons) do
        button:SetShown(Stage(name) == stage)
        button:SetSelected(name == key)
    end
    if pages[key] then return end
    local page = C.Frame(theme, "Frame", panel)
    page:SetPoint("TOPLEFT", 0, -101)
    page:SetPoint("BOTTOMRIGHT")
    layouts[key](page)
    page:Show()
    pages[key] = page
end

local function Make()
    theme = Theme.New()
    R31.Use(theme, Label)
    panel = C.Panel(theme, UIParent, true)
    panel:SetSize(margin * 2 + 3 * previous.width + 2 * gutter, 481)
    panel:SetFrameStrata("HIGH")
    panel:SetPoint("CENTER")
    heading = Label(panel, "Heart Forge · Material review", margin, 13, "sectionTitle")
    Label(panel, "Static Test Lab fixtures at the current game scale", margin, 42)
    local x = margin
    for _, key in ipairs(order) do
        local button = C.Button(theme, panel, titles[key], 99, "secondary", function() Review.Show(key) end, 24)
        button:SetPoint("TOPLEFT", x, -63)
        x = x + 105
        buttons[key] = button
    end
    for i, key in ipairs(layeredOrder) do
        local button = C.Button(theme, panel, layeredTitles[i], 99, "secondary", function() Review.Show(key) end, 24)
        button:SetPoint("TOPLEFT", margin + (i - 1) * 105, -63)
        buttons[key] = button
    end
    for i, key in ipairs(r3Order) do
        local button = C.Button(theme, panel, r3Titles[i], 99, "secondary", function() Review.Show(key) end, 24)
        button:SetPoint("TOPLEFT", margin + (i - 1) * 105, -63)
        buttons[key] = button
    end
    for i, key in ipairs(R31.order) do
        local button = C.Button(theme, panel, R31.titles[i], 75, "secondary", function() Review.Show(key) end, 24)
        button:SetPoint("TOPLEFT", margin + (i - 1) * 78, -63)
        buttons[key] = button
    end
    local close = C.Button(theme, panel, "Close", 75, "secondary", function() panel:Hide() end, 24)
    close:SetPoint("TOPRIGHT", -margin, -13)
    stageToggle = C.Button(theme, panel, "V2 Layered", 134, "secondary", function()
        Review.Show(panel.stage == "r31" and "r3-assembly" or panel.stage == "r3" and "v2-assembly"
            or panel.stage == "v2" and "assembly" or "r31-materials")
    end, 24)
    stageToggle:SetPoint("RIGHT", close, "LEFT", -8, 0)
end

local function Gameplay(key)
    if Stage(key) == "r31" then
        -- Rebuilt each time: the action bars or the scale may have moved.
        if not theme then theme = Theme.New(); R31.Use(theme, Label) end
        gameplay[key] = R31.Gameplay(key)
        gameplay[key]:Show()
        return
    end
    if gameplay[key] then gameplay[key]:Show(); return end
    if Stage(key) == "r3" then
        -- The cast sits centered under the vitals with the kit's clear space, as its own frame.
        local host = C.Frame(theme, "Frame", UIParent)
        gameplay[key] = host
        host:SetSize(370, 116)
        local bottom = V.bottom - V.r3.geometry.cast.gap - V.r3.geometry.cast.height
        host:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, bottom)
        host:SetFrameStrata("HIGH")
        local tile = R3Vitals(host, 0, 0, "PRIEST", 68, 75)
        tile:ClearAllPoints()
        tile:SetPoint("BOTTOM", host, "BOTTOM", 0, V.bottom - bottom)
        local cast = R3Cast(host, 0, 0, "Greater Heal", 54, 1.1)
        cast:ClearAllPoints()
        cast:SetPoint("BOTTOM", host, "BOTTOM")
        local label = C.Text(theme, host, "supporting", "R3 · Static fixture", "bodyText")
        label:SetPoint("BOTTOM", tile, "TOP", 0, 1)
        C.TextShadow(label, 2)
        host:Show()
        return
    end
    local layered = IsLayered(key)
    local profile = layered and V.layered or signature
    local host = C.Frame(theme, "Frame", UIParent)
    gameplay[key] = host
    host:SetSize(370, 116)
    host:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, V.castBottom)
    host:SetFrameStrata("HIGH")
    local tile = Vitals(host, 13, 25, profile, "PRIEST", 68, 75, 19, 32)
    tile:ClearAllPoints()
    tile:SetPoint("BOTTOM", host, "BOTTOM", 0, V.bottom - V.castBottom)
    if not layered then ForecastProbe(tile, 19) end
    Cast(host, 13, 90, profile, "Greater Heal", 54, 1.1)
    local label = C.Text(theme, host, "supporting", layered and "V2.2 Artisan Iron · Static fixture" or "Heart Forge · Static fixture", "bodyText")
    label:SetPoint("BOTTOM", tile, "TOP", 0, 1)
    C.TextShadow(label, 2)
    host:Show()
end

function Review.Show(key)
    for _, host in pairs(gameplay) do host:Hide() end
    if key == "hide" then
        if panel then panel:Hide() end
        return
    end
    if key == "" then key = "assembly" end
    if key == "v2" then key = "v2-assembly" end
    if key == "r3" then key = "r3-assembly" end
    if key == "r31" then key = "r31-materials" end
    local isGameplay = key == "gameplay" or key == "v2-gameplay" or key == "r3-gameplay" or key:sub(1, 13) == "r31-gameplay-"
    if not isGameplay and not layouts[key] then return R.Print("Heart Forge review: assembly, v2, r3, r31, gameplay, v2-gameplay, r3-gameplay, capture [v2|r3|r31], hide.") end
    if not panel then Make() end
    if isGameplay then panel:Hide(); Gameplay(key); return end
    ShowPage(key)
    panel:Show()
end

local function StartCapture(stage)
    if TL.Runner.Active() then return false end
    if not panel then Make(); panel:Hide() end
    local title = stage == "r31" and "HEART FORGE R31" or stage == "r3" and "HEART FORGE R3" or stage == "v2" and "HEART FORGE V2" or "HEART FORGE"
    if not Live.Begin(title) then return false end
    local target = stage == "r31" and r31Suite or stage == "r3" and r3Suite or stage == "v2" and layeredSuite or suite
    capturing = target
    local cats = { [target] = true }
    local function Done(summary)
        capturing = nil
        panel:Hide()
        for _, host in pairs(gameplay) do host:Hide() end
        local result = Live.End()
        if summary then Live.Finish(summary, result) end
    end
    local ok = TL.Runner.Start(TL.Select(cats), { cats = { target }, onDone = Done })
    if not ok then Done() end
    return ok
end

function Review.Capture(stage)
    if not Live.Request(StartCapture, stage) then R.Print("Heart Forge capture needs an idle Test Lab outside combat.") end
end

-- Reads the fills back from the client, current theme beside the proof preset, so a second tint or a theme override
-- would show. Also records where the preview was put against the player's own bars and Timeflow.
local function Audit(t)
    if not theme then return end
    local host = C.Frame(theme, "Frame", UIParent)
    for _, set in ipairs({ "current", "proof" }) do
        for _, token in ipairs({ "MANA", "RAGE", "ENERGY" }) do
            local D = R.PersonalVitals.Renderer
            local vitals, cast = D.Vitals(host, theme), D.Cast(host, theme)
            local style = R31.Style(theme, set == "proof" and 3 or 2,
                { class = token == "RAGE" and "WARRIOR" or token == "ENERGY" and "ROGUE" or "PRIEST" })
            vitals:SetStyle(style)
            cast:SetStyle(style)
            cast:Update({ progress = 54 })
            local rows = { power = vitals.power }
            if token == "MANA" then
                rows.health, rows.cast = vitals.health, cast.bar
                rows["health-grain"], rows["power-grain"] = vitals.grain.health, vitals.grain.power
                rows["cast-grain"] = cast.grain.bar
            end
            for name, bar in pairs(rows) do
                local ok, value = pcall(V.R3Audit, bar)
                t:Fact(("audit.%s.%s.%s"):format(set, name, token:lower()), ok and value or "unreadable")
            end
        end
    end
    host:Hide()
    for _, row in ipairs({ { "health", "living_vitals" }, { "power", "refined_satin" }, { "cast", "gilded_enamel" } }) do
        t:Fact("audit.material." .. row[1], row[2] .. " " .. R.StatusBarMaterials.Path(row[2]):gsub("%s", "_"))
    end
    local place = R31.Placement()
    t:Fact("placement.source", place.source)
    t:Fact("placement.bar.top", place.barTop or "none")
    t:Fact("placement.cast.bottom", place.cast)
    t:Fact("placement.vitals.bottom", place.vitals)
    t:Fact("placement.timeflow.bottom", place.timeflow or "not visible")
    t:Fact("placement.timeflow.top", place.timeflowTop or "not visible")
    t:Fact("placement.timeflow.overlap", tostring(place.overlap))
    local probe = C.Frame(theme, "Frame", UIParent):CreateTexture()
    t:Fact("fill.shear.supported", tostring(probe.SetVertexOffset ~= nil))
end

local function Capture(t, target, poses)
    if capturing ~= target then t:Skip("Start with /tui dev heartforge review capture [v2|r3|r31].") end
    local width, height = GetPhysicalScreenSize()
    t:Fact("physical.width", width)
    t:Fact("physical.height", height)
    t:Fact("ui.scale", UIParent:GetEffectiveScale())
    t:Fact("capture.expected", #poses)
    t:Fact("capture.fixture", "Native client, static synthetic Heart Forge values")
    if target == r3Suite then
        local assigned = 0
        for _, result in pairs(V.CheckR3Assets()) do
            if result == "assigned" then assigned = assigned + 1 end
        end
        t:Fact("r3.texture.assignments", assigned)
        t:Fact("r3.construction", "R3 kit geometry, static fixtures")
        t:Check(assigned == 29, "all R3 texture assignments accepted")
    end
    if target == r31Suite then
        local assigned = 0
        for _, result in pairs(V.CheckR3Assets()) do
            if result == "assigned" then assigned = assigned + 1 end
        end
        t:Fact("r3.texture.assignments", assigned)
        t:Check(assigned == 29, "all R3 texture assignments accepted")
        Audit(t)
    end
    if target == layeredSuite then
        local assigned = 0
        for _, result in pairs(V.CheckLayeredAssets()) do
            if result == "assigned" then assigned = assigned + 1 end
        end
        t:Fact("v2.texture.assignments", assigned)
        t:Fact("v2.construction", "V2.2 Artisan Iron art, trim-only, with static Wardglass comparisons")
        t:Check(assigned == 27, "all V2 texture assignments accepted")
    end
    for i, key in ipairs(poses) do
        Review.Show(key)
        local host = gameplay[key] or panel
        local function Visible()
            return host:IsVisible() and (gameplay[key] or pages[key]:IsVisible()) and not InCombatLockdown()
        end
        local function Bounds()
            local left, bottom, w, h = host:GetRect()
            local screenW, screenH = UIParent:GetSize()
            t:Fact(("pose.%02d.bounds"):format(i),
                ("%.6f,%.6f,%.6f,%.6f"):format(left / screenW, bottom / screenH, w / screenW, h / screenH))
            return true
        end
        if Live.Capture(t, i, key, nil, Visible, true, Bounds, ("pose.%02d"):format(i), { requireUnobstructed = true }) == false then return end
    end
    if target == suite then
        for _, kind in ipairs({ "health", "power", "cast" }) do t:Fact("mask." .. kind, fits[kind] or "unattempted") end
    end
    Live.Diagnostics(t)
end

TL.Category { id = suite, label = "Heart Forge material review", optin = true }
TL.Case { id = suite .. ".capture", cat = suite, class = "owned", budget = 35,
    run = function(t) Capture(t, suite, order) end }
TL.Category { id = layeredSuite, label = "Heart Forge V2 static review", optin = true }
TL.Case { id = layeredSuite .. ".capture", cat = layeredSuite, class = "owned", budget = 55,
    run = function(t) Capture(t, layeredSuite, layeredOrder) end }
TL.Category { id = r3Suite, label = "Heart Forge R3 static review", optin = true }
TL.Case { id = r3Suite .. ".capture", cat = r3Suite, class = "owned", budget = 55,
    run = function(t) Capture(t, r3Suite, r3Order) end }
TL.Category { id = r31Suite, label = "Heart Forge R3.1 comparison", optin = true }
TL.Case { id = r31Suite .. ".capture", cat = r31Suite, class = "owned", budget = 55,
    run = function(t) Capture(t, r31Suite, R31.order) end }
