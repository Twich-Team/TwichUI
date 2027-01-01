-- Static, gameplay-scale fixtures for the Heart Forge material review.
local R = TwichUI
local C, Theme = R.DesignComponents, R.DesignTheme
local TL = R.TestLab
local V, E, Live = TL.HeartForgeView, TL.HeartForgeEffects, TL.Live
local Review = {}
TL.HeartForgeReview = Review

local signature, previous = V.profiles.signature, V.reconstructedSignature
local order = { "assembly", "endpoints", "overlays", "type", "sigils", "casting", "gameplay" }
local layeredOrder = { "v2-assembly", "v2-endpoints", "v2-sigils", "v2-casting", "v2-mask", "v2-maskcast", "v2-ward",
    "v2-gameplay" }
local titles = { assembly = "Assembly", endpoints = "Endpoints", overlays = "Wardglass", type = "Numbers",
    sigils = "Class sigils", casting = "Casting", gameplay = "Gameplay" }
local layeredTitles = { "Assembly", "Endpoints", "Class sigils", "Casting", "Masked vitals", "Masked cast", "Wardglass",
    "Gameplay" }
local pages, buttons, gameplay = {}, {}, {}
local panel, heading, stageToggle, theme, capturing
local suite = "heart-forge-second-forging"
local layeredSuite = "heart-forge-v2-layered"
local margin, gutter = 16, 18
local stride = previous.width + gutter
local fits = {}

local function IsLayered(key)
    return key:sub(1, 3) == "v2-"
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
    Headers(page, "Reconstructed V1", "Second Forging V1", "V2 Layered · trim only")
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
    Headers(page, "V1 · bounded fill", "V2 · trim only", "V2 · light surface")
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
    Headers(page, "V1 · bounded fill", "V2 · trim only", "V2 · light surface")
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

local function Masked(view, kind)
    local ok, applied = pcall(V.LayeredMask, view, kind)
    local key, outcome = "v2-" .. kind, ok and applied == true and "attached" or "unavailable"
    if fits[key] ~= "unavailable" then fits[key] = outcome end
    return outcome == "attached"
end

local function LayeredMaskVitals(page)
    Headers(page, "V2 · trim only", "V2 · trim + mask", "V2 · mask, light surface")
    for i, value in ipairs({ 0, 1, 50, 99, 100 }) do
        local y = 22 + 67 * (i - 1)
        Label(page, value .. "% health and mana", margin, y)
        LightGround(page, margin + 2 * stride - 3, y + 12, 350, 56)
        Vitals(page, margin, y + 13, V.layered, "PRIEST", value, value)
        for column = 2, 3 do
            local view = Vitals(page, margin + stride * (column - 1), y + 13, V.layered, "PRIEST", value, value)
            local health, power = Masked(view, "health"), Masked(view, "power")
            if not (health and power) then Label(page, "Mask unavailable", margin + stride * (column - 1), y) end
        end
    end
end

local function LayeredMaskCast(page)
    Headers(page, "V2 · trim only", "V2 · trim + mask", "V2 · mask, light surface")
    for i, value in ipairs({ 0, 1, 50, 38, 99, 100 }) do
        local y = 23 + 55 * (i - 1)
        local caption = i == 4 and "Mind Flay" or "Greater Heal"
        local label = i == 4 and "Channel · 38% remaining" or ("Cast · %d%% elapsed"):format(value)
        for column = 1, 3 do
            local x = margin + stride * (column - 1)
            Label(page, label, x, y)
            if column == 3 then LightGround(page, x + 36, y + 14, 272, 31) end
            local view = Cast(page, x, y + 17, V.layered, caption, value)
            if column > 1 and not Masked(view, "cast") then Label(page, "Mask unavailable", x + 200, y) end
        end
    end
end

-- Synthetic quantities only. Incoming healing starts at the health edge; shields are shown three ways.
local function LayeredWard(page)
    Headers(page, "A · Upper crystal sheath", "B · Crystal extension + total inset", "C · Total inset only")
    local rows = {
        { "35% health · 23% incoming · 40% absorb", 35, 23, 40 },
        { "70% health · 30% incoming · 20% absorb", 70, 30, 20 },
        { "100% health · 38% absorb", 100, 0, 38 },
    }
    for i, fixture in ipairs(rows) do
        local y = 22 + 88 * (i - 1)
        local health, incoming, shield = fixture[2], fixture[3], fixture[4]
        for column = 1, 3 do
            local x = margin + stride * (column - 1)
            Label(page, fixture[1], x, y)
            local view = Vitals(page, x, y + 15, V.layered, "PRIEST", health, 65)
            local heal
            if incoming > 0 then
                local ok, bar = pcall(V.LayeredProjection, view, "healing-prediction-v2")
                if ok then heal = bar; FixtureBar(heal, incoming) else Label(page, "Fill anchor unavailable", x, y + 72) end
            end
            if column == 1 then
                FixtureBar(V.LayeredSheath(view), shield)
            else
                FixtureBar(V.LayeredInset(view), shield)
            end
            if column == 2 then
                local ok, bar = pcall(V.LayeredProjection, view, "wardglass-v2", heal)
                if ok then FixtureBar(bar, shield) end
            end
        end
    end
    local y = 290
    for i, swatch in ipairs({
        { "Wardglass · source", "wardglass-v2" }, { "Wardglass · tinted", "wardglass-v2", true },
        { "Healing · source", "healing-prediction-v2" }, { "Healing · tinted", "healing-prediction-v2", true },
    }) do
        local x = margin + 250 * (i - 1)
        Label(page, swatch[1], x, y)
        local view = V.LayeredSwatch(page, theme, swatch[2], swatch[3])
        view:SetPoint("TOPLEFT", x, -(y + 17))
    end
end

local layouts = { assembly = Assembly, endpoints = Endpoints, overlays = Overlays, type = Numbers, sigils = Sigils, casting = Casting,
    ["v2-assembly"] = LayeredAssembly, ["v2-endpoints"] = LayeredEndpoints,
    ["v2-sigils"] = function(page) Sigils(page, V.layered) end, ["v2-casting"] = LayeredCasting,
    ["v2-mask"] = LayeredMaskVitals, ["v2-maskcast"] = LayeredMaskCast, ["v2-ward"] = LayeredWard }

local function ShowPage(key)
    local layered = IsLayered(key)
    heading:SetText(layered and "Heart Forge · V2 Layered" or "Heart Forge · Material review")
    stageToggle:SetText(layered and "Second Forging" or "V2 Layered")
    for name, page in pairs(pages) do page:SetShown(name == key) end
    for name, button in pairs(buttons) do
        button:SetShown(IsLayered(name) == layered)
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
    local close = C.Button(theme, panel, "Close", 75, "secondary", function() panel:Hide() end, 24)
    close:SetPoint("TOPRIGHT", -margin, -13)
    stageToggle = C.Button(theme, panel, "V2 Layered", 134, "secondary", function()
        Review.Show(buttons["v2-assembly"]:IsShown() and "assembly" or "v2-assembly")
    end, 24)
    stageToggle:SetPoint("RIGHT", close, "LEFT", -8, 0)
end

local function Gameplay(key)
    if gameplay[key] then gameplay[key]:Show(); return end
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
    local label = C.Text(theme, host, "supporting", layered and "V2 Layered · Static fixture" or "Heart Forge · Static fixture", "bodyText")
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
    local isGameplay = key == "gameplay" or key == "v2-gameplay"
    if not isGameplay and not layouts[key] then return R.Print("Heart Forge review: assembly, v2, gameplay, v2-gameplay, capture [v2], hide.") end
    if not panel then Make() end
    if isGameplay then panel:Hide(); Gameplay(key); return end
    ShowPage(key)
    panel:Show()
end

local function StartCapture(layered)
    if TL.Runner.Active() then return false end
    if not panel then Make(); panel:Hide() end
    if not Live.Begin(layered and "HEART FORGE V2" or "HEART FORGE") then return false end
    local target = layered and layeredSuite or suite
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

function Review.Capture(layered)
    if not Live.Request(StartCapture, layered) then R.Print("Heart Forge capture needs an idle Test Lab outside combat.") end
end

local function Capture(t, target, poses)
    if capturing ~= target then t:Skip("Start with /tui dev heartforge review capture [v2].") end
    local width, height = GetPhysicalScreenSize()
    t:Fact("physical.width", width)
    t:Fact("physical.height", height)
    t:Fact("ui.scale", UIParent:GetEffectiveScale())
    t:Fact("capture.expected", #poses)
    t:Fact("capture.fixture", "Native client, static synthetic Heart Forge values")
    if target == layeredSuite then
        local assigned = 0
        for _, result in pairs(V.CheckLayeredAssets()) do
            if result == "assigned" then assigned = assigned + 1 end
        end
        t:Fact("v2.texture.assignments", assigned)
        t:Fact("v2.construction", "trim-only, with static mask and effect comparisons")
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
    local prefix = target == layeredSuite and "v2-" or ""
    for _, kind in ipairs({ "health", "power", "cast" }) do
        t:Fact("mask." .. prefix .. kind, fits[prefix .. kind] or "unattempted")
    end
    Live.Diagnostics(t)
end

TL.Category { id = suite, label = "Heart Forge material review", optin = true }
TL.Case { id = suite .. ".capture", cat = suite, class = "owned", budget = 35,
    run = function(t) Capture(t, suite, order) end }
TL.Category { id = layeredSuite, label = "Heart Forge V2 static review", optin = true }
TL.Case { id = layeredSuite .. ".capture", cat = layeredSuite, class = "owned", budget = 55,
    run = function(t) Capture(t, layeredSuite, layeredOrder) end }
