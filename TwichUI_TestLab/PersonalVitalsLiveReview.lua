-- /tui dev heartforge review capture ward is the same run for incoming heals and Wardglass: made-up amounts on sheets
-- and, through Live.Demo, on the real frame, beside the counts of what the client really reported while playing.
-- capture stand is the same again for Vital Echo and Last Stand: the art package's samples, the crowded case with the
-- cast bar, and the client's own easing of the echo measured on made-up amounts.
-- One command for the live Personal Vitals: /tui dev heartforge review capture live. It reads the counts kept while the
-- player played (never a reading), times the live instrument's own work, and takes pictures of it: as it is, at other
-- widths and looks on a throwaway design, hidden, with Settings open, and on review sheets of made-up amounts. The player's design and switch are not
-- written: looks use a throwaway design held in memory, and hiding it is a hold held in memory.
local R = TwichUI
local TL = R.TestLab
local Shots = TL.Live
local Review = {}
TL.PersonalVitalsLiveReview = Review

local SUITE = "personal-vitals-live"
local RUN = "personalVitalsLiveRun"
R.PersonalVitals.Config.Discard(RUN)

local WARD, STAND = "personal-vitals-ward", "personal-vitals-stand"
local SUITES = { live = SUITE, ward = WARD, stand = STAND }
local capturing, observed, owner, mode
local function Config() return R.PersonalVitals.Config end
local function Instrument() return R.PersonalVitalsLive end

local function Print(value)
    if type(value) ~= "table" then return tostring(value) end
    local keys, out = {}, {}
    for key in pairs(value) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, key in ipairs(keys) do out[#out + 1] = tostring(key) .. "=" .. Print(value[key]) end
    return "{" .. table.concat(out, ",") .. "}"
end

local function Memory()
    if not (UpdateAddOnMemoryUsage and GetAddOnMemoryUsage) then return end
    UpdateAddOnMemoryUsage()
    return GetAddOnMemoryUsage("!!!TwichUI")
end

-- What happened during ordinary play before the command was typed.
local function Observed(t)
    local s = observed
    local tokens = {}
    for token, count in pairs(s.tokens) do tokens[#tokens + 1] = token .. ":" .. count end
    table.sort(tokens)
    t:Fact("played.on-screen-since-login", s.startedAtLogin and "yes" or "no: turned on during this session")
    for _, key in ipairs({ "events", "draws", "styles", "health", "power", "combatHealth", "combatPower",
        "restrictedHealth", "restrictedPower", "unavailableHealth", "unavailablePower", "refused", "faults", "regions" }) do
        t:Fact("played." .. key, s[key] or 0)
    end
    t:Fact("played.power-types", #tokens > 0 and table.concat(tokens, " ") or "none")
    t:Check(s.faults == 0, "no fault while playing")
    t:Check(s.refused == 0, "the client accepted every formatted number while playing")
    t:Check(s.health > 0 and s.power > 0, "health and power were drawn while playing")
end

-- The cost of the live instrument's own work: each step many times over, on the real instrument.
local function Measure(t, name, times, mark)
    local L, D = Instrument(), R.PersonalVitals.Renderer
    local applied, created = D.applied, D.created
    local total, worst = 0, 0
    for _ = 1, times do
        local before = debugprofilestop()
        L.Redraw(mark)
        local took = debugprofilestop() - before
        total, worst = total + took, math.max(worst, took)
    end
    t:Fact("cost." .. name .. ".ms", ("mean=%.3f max=%.3f n=%d"):format(total / times, worst, times))
    t:Fact("cost." .. name .. ".layouts", D.applied - applied)
    t:Fact("cost." .. name .. ".new-regions", D.created - created)
    return D.applied - applied
end

local function Quiet(t, name)
    local L, D = Instrument(), R.PersonalVitals.Renderer
    -- collected before and after, so what stays is told apart from what was only passing through
    local function Collect() if collectgarbage then collectgarbage("collect") end end
    Collect()
    local before, applied, memory = L.Stats(), D.applied, Memory()
    t:Wait(3)
    local after, used = L.Stats(), Memory()
    Collect()
    local kept = Memory()
    t:Fact(name .. ".events.in.3s", after.events - before.events)
    t:Fact(name .. ".draws.in.3s", after.draws - before.draws)
    t:Fact(name .. ".layouts.in.3s", D.applied - applied)
    if memory and used then t:Fact(name .. ".addon-memory.kb.in.3s", ("%.1f"):format(used - memory)) end
    if memory and kept then t:Fact(name .. ".addon-memory.kb.retained", ("%.1f"):format(kept - memory)) end
    return after.draws - before.draws
end

local function Cost(t)
    local L, D = Instrument(), R.PersonalVitals.Renderer
    local host = CreateFrame("Frame", nil, UIParent)
    host:Hide()
    local regions, before = D.created, debugprofilestop()
    D.Vitals(host, R.QuietForged.Context(host))
    t:Fact("cost.create.ms", ("%.2f"):format(debugprofilestop() - before))
    t:Fact("cost.create.regions", D.created - regions)
    t:Check(Measure(t, "health", 100, "health") == 0, "a health update lays nothing out")
    t:Check(Measure(t, "power", 100, "power") == 0, "a power update lays nothing out")
    t:Check(Measure(t, "burst", 100, "burst") == 0, "a burst lays nothing out")
    Measure(t, "style", 20, "style")
    Quiet(t, "idle")
    L.Hold(true)
    t:Check(Quiet(t, "hidden") == 0, "nothing is drawn while it is off")
    local regionsBefore, memory = D.created, Memory()
    for _ = 1, 50 do L.Hold(false); L.Draw(); L.Hold(true) end
    L.Hold(false)
    local used = Memory()
    t:Fact("cycles.on-off", 50)
    t:Fact("cycles.new-regions", D.created - regionsBefore)
    if memory and used then t:Fact("cycles.addon-memory.kb", ("%.1f"):format(used - memory)) end
    t:Check(D.created == regionsBefore, "turning it on and off builds nothing")
end

local number = 0
local function Shot(t, name, prepare, check, wait)
    local ran, message = pcall(prepare)
    if not ran then t:Fact("error." .. name, tostring(message)) end
    t:Wait(wait or .4)
    t:Check(ran and (not check or check() == true), "screen shows what it should: " .. name)
    number = number + 1
    Shots.Capture(t, number, name, nil, function() return not InCombatLockdown() end, true, nil, ("pose.%02d"):format(number))
end

---------------------------------------------------------------------------
-- Sheets of made-up amounts, drawn by the same renderer: what can't be arranged by playing
---------------------------------------------------------------------------
local sheets, theme = {}, nil
local function HideSheets() for _, panel in pairs(sheets) do panel:Hide() end end

local function Sheet(name, width, height, build, bright)
    if not sheets[name] then
        theme = theme or R.DesignTheme.New()
        local panel = R.DesignComponents.Panel(theme, UIParent, true)
        panel:SetSize(width, height)
        panel:SetPoint("CENTER")
        panel:SetFrameStrata("DIALOG")
        if bright then
            -- a pale field behind the art, where a seam or a square corner shows
            local field = panel:CreateTexture(nil, "BACKGROUND", nil, 7)
            field:SetPoint("TOPLEFT", 6, -6)
            field:SetPoint("BOTTOMRIGHT", -6, 6)
            field:SetColorTexture(.76, .72, .62)
        end
        build(panel, function(words, x, y)
            local label = R.DesignComponents.Text(theme, panel, "supporting", words)
            label:SetPoint("TOPLEFT", x, -y)
        end)
        sheets[name] = panel
    end
    HideSheets()
    sheets[name]:Show()
end

local function Style(extra)
    local style = R.PersonalVitals.Style(theme)
    style.class = "PRIEST"
    for key, value in pairs(extra or {}) do style[key] = value end
    return style
end

local function Sample(panel, x, y, percent, extra, more)
    local V = R.PersonalVitals
    local view = V.Renderer.Vitals(panel, theme)
    view:SetPoint("TOPLEFT", x, -y)
    local style = Style(extra)
    view:SetStyle(style)
    more = more or {}
    local maximum = more.maximum or 5000
    local health, power = maximum * percent / 100, maximum * (more.power or percent) / 100
    view:Update({ health = health, healthMax = maximum, power = power, powerMax = maximum, incoming = more.incoming,
        absorb = more.absorb, rim = more.rim, echo = more.echo,
        healthText = V.Format(health, maximum, "value"), powerText = V.Format(power, maximum, "value"),
        absorbText = more.absorb and style.showWard and style.showAbsorbTotal and tostring(more.absorb) or "" })
    return view
end

---------------------------------------------------------------------------
-- Incoming heals and Wardglass
---------------------------------------------------------------------------
local STATES = {
    { "Full health, unprotected", 100 }, { "Partial health, unprotected", 55 },
    { "Small incoming heal", 55, { incoming = 300 } }, { "Large incoming heal", 30, { incoming = 2600 } },
    { "Overhealing (stops at the end)", 85, { incoming = 2500 } }, { "Small shield", 55, { absorb = 400 } },
    { "Large shield", 30, { absorb = 2600 } }, { "Shield at full health", 100, { absorb = 1500 } },
    { "Shield larger than maximum health", 70, { absorb = 8000 } },
    { "Heal and shield together", 40, { incoming = 1200, absorb = 1500 } },
    { "Shield removed", 55, { absorb = 1500 }, removed = true }, { "Very low health, healing", 4, { incoming = 3000 } },
}
local function Colors(heal)
    local colors = {}
    for key, value in pairs(Style().colors) do colors[key] = value end
    colors.heal = heal
    return colors
end

local function Combined()
    Sheet("ward-states", 800, 540, function(panel, Label)
        Label("Made-up amounts, drawn by the live renderer at gameplay size", 20, 10)
        for i, state in ipairs(STATES) do
            local column, row = (i - 1) % 2, math.floor((i - 1) / 2)
            Label(state[1], 20 + column * 390, 32 + row * 84)
            local view = Sample(panel, 20 + column * 390, 50 + row * 84, state[2], nil, state[3])
            if state.removed then view:SetPrediction(5000, 0, 0) end
        end
    end)
end

local function Custom()
    local function Both() return { incoming = 1000, absorb = 1500 } end
    local rows = {
        { "Your own heal color, full opacity", { colors = Colors({ .78, .55, .95 }), healOpacity = 100 } },
        { "Faintest heal", { healOpacity = 30 } },
        { "Strongest Wardglass", { wardOpacity = 150, wardFilled = 200 } },
        { "Faintest Wardglass", { wardOpacity = 40, wardFilled = 0 } },
        { "Shield total off", { showAbsorbTotal = false } }, { "Wardglass off", { showWard = false } },
        { "Incoming healing off", { showIncoming = false } }, { "Both on, as shipped", {} },
    }
    Sheet("ward-custom", 800, 372, function(panel, Label)
        Label("Made-up amounts: the same heal and shield under different settings", 20, 10)
        for i, row in ipairs(rows) do
            local column, line = (i - 1) % 2, math.floor((i - 1) / 2)
            Label(row[1], 20 + column * 390, 32 + line * 84)
            Sample(panel, 20 + column * 390, 50 + line * 84, 40, row[2], Both())
        end
    end)
end

-- The art package's own cases, of 5,000: name, health percent, heal and shield.
local FIXTURES = {
    { "Heal meets shield", 50, { incoming = 1100, absorb = 1400 } },
    { "Shield larger than maximum health", 70, { incoming = 750, absorb = 6500 } },
    { "Shield over full health", 100, { absorb = 2450 } },
    { "Shield overlapping the heal", 42, { incoming = 1750, absorb = 2500 } },
}
local function Widths3()
    Sheet("ward-widths", 1160, 380, function(panel, Label)
        Label("Made-up amounts at 300, 344 and 410 wide", 20, 10)
        local x = 20
        for _, width in ipairs({ 300, 344, 410 }) do
            for i, row in ipairs(FIXTURES) do
                Label(row[1], x, 32 + (i - 1) * 84)
                Sample(panel, x, 50 + (i - 1) * 84, row[2], { width = width }, row[3])
            end
            x = x + width + 30
        end
    end)
end

local function Junctions()
    local rows = FIXTURES
    local scale = 2.5
    Sheet("ward-junctions", 900, 720, function(panel, Label)
        Label("Enlarged 2.5 times. Made-up amounts", 20, 10)
        for i, row in ipairs(rows) do
            local y = 30 + (i - 1) * 170
            Label(row[1], 20, y)
            local view = Sample(panel, 0, 0, row[2], nil, row[3])
            view:SetScale(scale)
            view:ClearAllPoints()
            view:SetPoint("TOPLEFT", 20 / scale, -(y + 20) / scale)
        end
    end)
end

-- Where the pending heal starts while health eases, against where the health fill ends.
local function Follow(t)
    local D = R.PersonalVitals.Renderer
    local view
    Sheet("ward-motion", 400, 100, function(panel)
        view = D.Vitals(panel, theme)
        view:SetPoint("TOPLEFT", 20, -20)
        view:SetStyle(Style())
        panel.view = view
    end)
    view = sheets["ward-motion"].view
    local fill, heal = view.health:GetStatusBarTexture(), view.heal:GetStatusBarTexture()
    view:SetHealth(80, 100)
    view:SetPrediction(100, 15, 0)
    t:Wait(.5)
    view:SetHealth(30, 100, true)
    local apart = 0
    for _ = 1, 12 do
        local a, b = fill:GetRight(), heal:GetLeft()
        if a and b then apart = math.max(apart, math.abs(a - b)) end
        t:Wait(.03)
    end
    t:Fact("motion.heal-from-health-end.apart", ("%.2f"):format(apart))
end

local function WardScreens(t)
    local S, L = R.SettingsCenter, Instrument()
    local function Host() return (L.Frames()) end
    local function Shown() return L.Running() and Host():IsShown() end
    local function Open(name) return function() return sheets[name] and sheets[name]:IsShown() end end
    Shot(t, "playing", function() if S and S.IsShown() then S.Close() end end, Shown)
    t:Fact("mask.refused", R.PersonalVitals.Renderer.maskRefused and "yes: square moving ends" or "no")
    -- the real frame, in the player's design, with made-up amounts
    local demos = { { "unprotected", 2750 }, { "small-heal", 2750, 300 }, { "large-heal", 1500, 2600 },
        { "shield", 2750, 0, 1200 }, { "full-health-shield", 5000, 0, 1500 }, { "heal-and-shield", 2000, 1200, 1500 },
        { "shield-gone", 2000 }, { "overflow", 3500, 750, 6500 }, { "contact", 2500, 1100, 1400 },
        { "overlap", 2100, 1750, 2500 } }
    for _, d in ipairs(demos) do
        Shot(t, "made-up-on-your-frame-" .. d[1], function()
            -- clamped as the client clamps them; the total keeps the whole shield
            L.Demo({ health = d[2], max = 5000, incoming = d[3], absorb = d[4] and math.min(d[4], 5000), total = d[4] })
        end, Shown)
    end
    L.Demo(nil)
    Shot(t, "sheet-states", Combined, Open("ward-states"))
    Shot(t, "sheet-junctions", Junctions, Open("ward-junctions"))
    Shot(t, "sheet-widths", Widths3, Open("ward-widths"))
    Shot(t, "sheet-settings-variants", Custom, Open("ward-custom"))
    Follow(t)
    HideSheets()
    local first = true
    for _, scene in ipairs({ "shield", "combined" }) do
        Shot(t, "settings-preview-" .. scene, function()
            if first then R:OpenSettings("personalVitals"); S, first = R.SettingsCenter, false end
            S.ReviewState("vitalsScene", scene)
        end, Shown)
    end
    Shot(t, "settings-closed", function() S.Close() end, Shown)
end

local SWEEP = { 0, 1, 25, 50, 75, 99, 99.5, 100 }
local function Sweep(name, bright)
    Sheet(name, 800, 380, function(panel, Label)
        Label(R.PersonalVitals.Renderer.round and "Rounded moving end" or "Comparison: mask off (square moving end)", 20, 10)
        for i, percent in ipairs(SWEEP) do
            local column, row = (i - 1) % 2, math.floor((i - 1) / 2)
            Label(percent .. "%", 20 + column * 390, 36 + row * 84)
            Sample(panel, 20 + column * 390, 52 + row * 84, percent)
        end
    end, bright)
end

-- The bar finish before Forged Pigment beside it, at full and partial fill, then the other resources and one tint.
local function Finishes()
    Sheet("finishes", 800, 390, function(panel, Label)
        local before = { healthMaterial = "living_vitals", powerMaterial = "refined_satin" }
        Label("Before: Living Vitals and Refined Satin", 20, 10)
        Label("Forged Pigment", 410, 10)
        for i, percent in ipairs({ 100, 44 }) do
            local y = 34 + (i - 1) * 74
            Sample(panel, 20, y, percent, before)
            Sample(panel, 410, y, percent)
        end
        Label("Energy", 20, 190)
        Sample(panel, 20, 210, 70, { class = "ROGUE", powerRole = "energy" })
        Label("Rage", 410, 190)
        Sample(panel, 410, 210, 70, { class = "WARRIOR", powerRole = "rage" })
        local colors = {}
        for key, value in pairs(Style().colors) do colors[key] = value end
        colors.health = { .55, .28, .62 }
        Label("A health color of your own", 20, 272)
        Sample(panel, 20, 292, 70, { colors = colors })
        Label("Power on the old finish only", 410, 272)
        Sample(panel, 410, 292, 70, { powerMaterial = "refined_satin" })
    end)
end

local function Widths()
    Sheet("widths", 460, 300, function(panel, Label)
        for i, width in ipairs({ 300, 344, 410 }) do
            local y = 10 + (i - 1) * 94
            Label(width .. " wide, long values", 20, y)
            Sample(panel, 20, y + 20, 75, { width = width }, { maximum = 98765, power = 50 })
        end
    end)
end

local function Emblems()
    Sheet("emblems", 1140, 380, function(panel, Label)
        local D = R.PersonalVitals.Renderer
        for i, class in ipairs(D.CLASSES) do
            local column, row = (i - 1) % 3, math.floor((i - 1) / 3)
            Label(class, 20 + column * 372, 10 + row * 84)
            Sample(panel, 20 + column * 372, 28 + row * 84, 70, { class = class, powerRole = D.PowerRole(class) })
        end
        Label("Emblem 70%", 20, 262)
        Sample(panel, 20, 280, 70, { emblemSize = 70 })
        Label("Emblem 100%", 392, 262)
        Sample(panel, 392, 280, 70, { emblemSize = 100 })
        Label("Emblem hidden", 764, 262)
        Sample(panel, 764, 280, 70, { showEmblem = false })
    end)
end

local function States()
    Sheet("states", 800, 320, function(panel, Label)
        local rows = {
            { "Shield", 70, nil, { absorb = 1500 } }, { "Incoming heal", 45, nil, { incoming = 1200 } },
            { "Last Stand rim", 18, nil, { rim = true } },
            { "Text moved", 60, { healthX = -24, powerX = 24, healthY = 2, powerY = -2 } },
            { "Other materials", 60, { healthMaterial = "gilded_enamel", powerMaterial = "living_vitals" } },
            { "Text left and right", 60, { healthAlign = "LEFT", powerAlign = "RIGHT" } },
        }
        for i, row in ipairs(rows) do
            local column, line = (i - 1) % 2, math.floor((i - 1) / 2)
            Label(row[1], 20 + column * 390, 10 + line * 100)
            local extra = {}
            for key, value in pairs(row[3] or {}) do extra[key] = value end
            if row[3] then
                local style = Style(row[3])
                extra.text = R.PersonalVitals.TextStyles(style)
            end
            Sample(panel, 20 + column * 390, 38 + line * 100, row[2], extra, row[4])
        end
    end)
end

-- The moving end, frame by frame, on one made-up fill: how wide the client draws it after one jump, and how far the
-- mask's edge is from the fill's.
local function Motion(t)
    local D = R.PersonalVitals.Renderer
    local view
    Sheet("motion", 400, 100, function(panel)
        view = D.Vitals(panel, theme)
        view:SetPoint("TOPLEFT", 20, -20)
        view:SetStyle(Style())
        panel.view = view
    end)
    view = sheets.motion.view
    local fill, mask = view.health:GetStatusBarTexture(), D.MaskOf(view.health)
    for _, case in ipairs({ { "smooth.down", 100, 25, true }, { "smooth.up", 25, 100, true },
        { "instant.down", 100, 25, false }, { "instant.up", 25, 100, false } }) do
        view:SetHealth(case[2], 100)
        t:Wait(.5)
        view:SetHealth(case[3], 100, case[4])
        local widths, apart = {}, 0
        for i = 1, 12 do
            widths[i] = ("%.0f"):format(fill:GetWidth() or -1)
            local a, b = fill:GetRight(), mask and mask:GetRight()
            if a and b then apart = math.max(apart, math.abs(a - b)) end
            t:Wait(.03)
        end
        t:Fact("motion." .. case[1] .. ".widths", table.concat(widths, " "))
        t:Fact("motion." .. case[1] .. ".mask-apart", ("%.2f"):format(apart))
    end
end

local function Screens(t)
    local S, C, L = R.SettingsCenter, Config(), Instrument()
    local function Host() return (L.Frames()) end
    local function View() local _, view = L.Frames(); return view end
    local function Shown() return L.Running() and Host():IsShown() end
    -- the player's own design first, as they play with it
    Shot(t, "playing", function() if S and S.IsShown() then S.Close() end end, Shown)
    t:Fact("mask.refused", R.PersonalVitals.Renderer.maskRefused and "yes: square moving ends" or "no")
    -- from here on, looks go on a throwaway design that starts as a copy of nothing: the shipped look, in the same place
    local x, y, scale = C.Get("x"), C.Get("y"), C.Get("scale")
    C.Use(RUN)
    C.Set("x", x); C.Set("y", y); C.Set("scale", scale)
    Shot(t, "default-design", function() C.Notify() end, Shown)
    Shot(t, "custom-look", function()
        C.Set("width", 410); C.Set("healthMaterial", "gilded_enamel"); C.Set("powerMaterial", "living_vitals")
        C.Set("manaColor", "FF8A5BD6"); C.Set("healthSize", 16); C.Set("healthX", -24)
    end, Shown)
    C.Reset()
    local function Open(name) return function() return sheets[name] and sheets[name]:IsShown() end end
    Shot(t, "sheet-finishes", Finishes, Open("finishes"))
    Shot(t, "sheet-widths", Widths, Open("widths"))
    Shot(t, "sheet-fill-sweep", function() Sweep("sweep", false) end, Open("sweep"))
    Shot(t, "sheet-fill-sweep-bright", function() Sweep("sweep-bright", true) end, Open("sweep-bright"))
    local D = R.PersonalVitals.Renderer
    D.round = false
    Shot(t, "sheet-fill-sweep-mask-off", function() Sweep("sweep-square", false) end, Open("sweep-square"))
    D.round = true
    Shot(t, "sheet-emblems", Emblems, Open("emblems"))
    Shot(t, "sheet-states", States, Open("states"))
    Motion(t)
    HideSheets()
    Shot(t, "switched-off", function() C.Reset(); L.Hold(true) end, function() return not Host():IsShown() end)
    Shot(t, "switched-on", function() L.Hold(false) end, Shown)
    Shot(t, "settings-preview-shield", function()
        R:OpenSettings("personalVitals")
        S = R.SettingsCenter
        S.ReviewState("vitalsScene", "shield")
    end, Shown)
    Shot(t, "settings-preview-warrior", function()
        S.ReviewState("vitalsScene", "critical"); S.ReviewState("vitalsClass", "WARRIOR")
    end, function()
        local _, class = UnitClass("player")
        return Shown() and View().style.class == (class or View().style.class)
    end)
    Shot(t, "settings-behavior", function() S.ReviewState("behaviour") end, Shown)
    Shot(t, "settings-closed", function() S.Close() end, Shown)
end

-- What the client really reported while the player played: counts only, never an amount.
local function WardObserved(t)
    local s = observed
    for _, key in ipairs({ "events", "healEvents", "absorbEvents", "prediction", "combatPrediction",
        "restrictedPrediction", "unavailablePrediction", "faults" }) do
        t:Fact("played." .. key, s[key] or 0)
    end
    t:Check(s.faults == 0, "no fault while playing")
    t:Check((s.prediction or 0) > 0 and (s.unavailablePrediction or 0) == 0,
        "the client's calculator answered every time it was asked")
end

local function WardCost(t)
    t:Check(Measure(t, "prediction", 100, "prediction") == 0, "a prediction update lays nothing out")
    t:Check(Measure(t, "health", 100, "health") == 0, "a health update lays nothing out")
    t:Check(Measure(t, "burst", 100, "burst") == 0, "a burst lays nothing out")
    Quiet(t, "idle")
end

---------------------------------------------------------------------------
-- Vital Echo and Last Stand
---------------------------------------------------------------------------
-- The art package's samples, of 5,000: name, health percent, then the echo's endpoint, heal, shield and warning.
local SEQUENCE = {
    { "Before damage", 50, { echo = 2500, absorb = 1000 } },
    { "Damage taken", 20, { echo = 2500, absorb = 1000, rim = true } },
    { "Incoming heal", 20, { echo = 2500, incoming = 1000, absorb = 1000, rim = true } },
    { "Heal landed and settled", 40, { echo = 2000, absorb = 1000 } },
    { "Shield crossing the echo", 30, { echo = 4500, absorb = 2000 } },
    { "Heal larger than the whole trail", 20, { echo = 2500, incoming = 2500, absorb = 1000, rim = true } },
    { "Reduce motion: warning, no trail", 20, { absorb = 1000, rim = true } },
    { "A second hit before the first has faded", 10, { echo = 2500, absorb = 1000, rim = true } },
}
local function Sequence()
    Sheet("stand-sequence", 800, 372, function(panel, Label)
        Label("Made-up amounts, drawn by the live renderer at gameplay size", 20, 10)
        for i, row in ipairs(SEQUENCE) do
            local column, line = (i - 1) % 2, math.floor((i - 1) / 2)
            Label(row[1], 20 + column * 390, 32 + line * 84)
            Sample(panel, 20 + column * 390, 50 + line * 84, row[2], nil, row[3])
        end
    end)
end

local function Sockets()
    Sheet("stand-sockets", 1160, 380, function(panel, Label)
        local D = R.PersonalVitals.Renderer
        local more = SEQUENCE[3][3]
        for i, class in ipairs(D.CLASSES) do
            local column, row = (i - 1) % 3, math.floor((i - 1) / 3)
            Label(class, 20 + column * 372, 10 + row * 84)
            Sample(panel, 20 + column * 372, 28 + row * 84, 20, { class = class, powerRole = D.PowerRole(class) }, more)
        end
        Label("Emblem 70%", 20, 262)
        Sample(panel, 20, 280, 20, { emblemSize = 70 }, more)
        Label("Emblem hidden", 392, 262)
        Sample(panel, 392, 280, 20, { showEmblem = false }, more)
        Label("Both effects off", 764, 262)
        Sample(panel, 764, 280, 20, { showEcho = false, showLastStand = false }, more)
    end)
end

local function StandWidths()
    Sheet("stand-widths", 460, 300, function(panel, Label)
        for i, width in ipairs({ 300, 344, 410 }) do
            Label(width .. " wide", 20, 10 + (i - 1) * 94)
            Sample(panel, 20, 30 + (i - 1) * 94, 20, { width = width }, SEQUENCE[3][3])
        end
    end)
end

-- What the client itself does with the echo: its drawn width after a loss and after a gain, with the health placed at
-- once and then with smooth health, on one made-up fill whose numbers may be read.
local function EchoMotion(t)
    local D, L, seconds = R.PersonalVitals.Renderer, Instrument(), R.PersonalVitals.Config.ECHO_SECONDS
    local view
    Sheet("stand-motion", 400, 100, function(panel)
        view = D.Vitals(panel, theme)
        view:SetPoint("TOPLEFT", 20, -20)
        view:SetStyle(Style())
        panel.view = view
    end)
    view = sheets["stand-motion"].view
    -- a made-up health the trail reads again when its timer fires, as the live one reads the client's
    local now = 4000
    local trail = L.NewTrail(function() view:SetEcho(now, 5000, true) end)
    local function Place(value)
        now = value
        trail:Cancel()
        view:SetHealth(value, 5000)
        view:SetEcho(value, 5000)
    end
    local function Width(bar) return bar:GetStatusBarTexture():GetWidth() or -1 end
    -- hits: { seconds after the start, new health }. delay nil: the echo eases at once, as with smooth health off.
    local cases = {
        { "sharp.loss", false, nil, { { 0, 1000 } } },
        { "smooth.no-delay", true, nil, { { 0, 1000 } } },
        { "smooth.quick", true, seconds.quick, { { 0, 1000 } } },
        { "smooth.balanced", true, seconds.balanced, { { 0, 1000 } } },
        { "smooth.lingering", true, seconds.lingering, { { 0, 1000 } } },
        { "smooth.four-hits", true, seconds.balanced, { { 0, 3200 }, { .08, 2400 }, { .16, 1700 }, { .24, 1000 } } },
        { "smooth.hit-then-heal", true, seconds.balanced, { { 0, 1500 }, { .05, 3500 }, { .3, 2000 } } },
        { "smooth.gain", true, seconds.balanced, { { 0, 4800 } } },
    }
    for _, case in ipairs(cases) do
        local name, smooth, delay, hits = case[1], case[2], case[3], case[4]
        Place(4000)
        t:Wait(.6)
        local healthFrom, echoFrom = Width(view.health), Width(view.echo)
        local samples, ahead, settled, moved = {}, 0, nil, false
        local started, nextHit = GetTime(), 1
        for _ = 1, 60 do
            local at = GetTime() - started
            while hits[nextHit] and at >= hits[nextHit][1] do
                now = hits[nextHit][2]
                view:SetHealth(now, 5000, smooth)
                if delay then trail:Arm(delay) else view:SetEcho(now, 5000, true) end
                nextHit = nextHit + 1
            end
            local echo, health = Width(view.echo), Width(view.health)
            samples[#samples + 1] = ("%.0f:%.0f/%.0f"):format(at * 1000, health, echo)
            ahead = math.max(ahead, echo - health)
            -- nothing has settled until the change has been drawn and every hit is in
            moved = moved or math.abs(health - healthFrom) >= 1 or math.abs(echo - echoFrom) >= 1
            if moved and not hits[nextHit] and not trail:Waiting() and math.abs(echo - health) < 1 then
                settled = settled or at
            else
                settled = nil
            end
            if settled and at - settled > .1 then break end
            t:Wait(.02)
        end
        trail:Cancel()
        -- ms:health/echo in pixels, four to a line so the report keeps them whole
        for i = 1, #samples, 4 do
            t:Fact(("echo.%s.%02d"):format(name, (i + 3) / 4), table.concat(samples, " ", i, math.min(i + 3, #samples)))
        end
        t:Fact("echo." .. name .. ".most-ahead-of-health", ("%.1f"):format(ahead))
        t:Fact("echo." .. name .. ".seconds-to-meet-health", settled and ("%.2f"):format(settled) or "not within the sample")
    end
end

local function StandObserved(t)
    local s = observed
    for _, key in ipairs({ "events", "health", "combatHealth", "echoEased", "critical", "restrictedCritical",
        "unavailableCritical", "faults" }) do
        t:Fact("played." .. key, s[key] or 0)
    end
    t:Check(s.faults == 0, "no fault while playing")
    t:Check((s.critical or 0) > 0 and (s.unavailableCritical or 0) == 0, "the client gave the warning's light level")
    t:Fact("setting.smooth-health", Config().Get("smoothHealth") and "on" or "off")
    t:Fact("setting.reduced-motion", (R.Experience and R.Experience.Get("reducedMotion") == true) and "on" or "off")
end

local function StandCost(t)
    t:Check(Measure(t, "health", 100, "health") == 0, "a health update lays nothing out")
    t:Check(Measure(t, "burst", 100, "burst") == 0, "a burst lays nothing out")
    Quiet(t, "idle")
end

local function StandScreens(t)
    local S, L, Cast = R.SettingsCenter, Instrument(), R.PersonalCastLive
    local function Host() return (L.Frames()) end
    local function Shown() return L.Running() and Host():IsShown() end
    local function Open(name) return function() return sheets[name] and sheets[name]:IsShown() end end
    local function Demo(health, echo, incoming, critical)
        L.Demo({ health = health, max = 5000, echo = echo, incoming = incoming, absorb = 1000, critical = critical })
    end
    Shot(t, "playing", function() if S and S.IsShown() then S.Close() end end, Shown)
    Shot(t, "made-up-on-your-frame-1-before", function() Demo(2500, 2500) end, Shown)
    Shot(t, "made-up-on-your-frame-2-damage", function() Demo(1000, 2500, nil, true) end, Shown)
    Shot(t, "made-up-on-your-frame-3-incoming-heal", function() Demo(1000, 2500, 1000, true) end, Shown)
    Shot(t, "made-up-on-your-frame-4-landed", function() Demo(2000, 2000) end, Shown)
    -- everything at once: shield, heal, warning, and a long spell with its picture, time and lag mark
    if Cast and Cast.Running() then
        Shot(t, "made-up-crowded", function()
            Demo(1000, 2500, 1000, true)
            local duration = C_DurationUtil.CreateDuration()
            duration:SetTimeFromStart(GetTime() - 1, 30)
            Cast.Demo("cast", "Prayer of Healing Rank Four", 135943, duration)
        end, Shown)
        Cast.DemoEnd("cancelled", 0)
    else
        t:Fact("crowded", "not pictured: the cast bar is off")
    end
    L.Demo(nil)
    Shot(t, "sheet-sequence", Sequence, Open("stand-sequence"))
    Shot(t, "sheet-sockets", Sockets, Open("stand-sockets"))
    Shot(t, "sheet-widths", StandWidths, Open("stand-widths"))
    EchoMotion(t)
    HideSheets()
    local first = true
    for _, scene in ipairs({ "damage", "recovering" }) do
        Shot(t, "settings-preview-" .. scene, function()
            if first then R:OpenSettings("personalVitals"); S, first = R.SettingsCenter, false end
            S.ReviewState("vitalsScene", scene)
        end, Shown)
    end
    Shot(t, "settings-closed", function() S.Close() end, Shown)
end

local function Finish(t)
    local C = Config()
    C.Use()
    local same = Print(C.Peek()) == owner
    t:Fact("owner.design.during-run", same and "unchanged" or "changed")
    t:Check(same, "the player's own design is as it was before the run")
    t:Fact("switch.after", R:Enabled("personalVitals") and "on" or "off")
    Shots.Diagnostics(t)
end

local function Run(t, step)
    if capturing ~= SUITES[mode] then t:Skip("Start with /tui dev heartforge review capture live, ward or stand.") end
    if step == 1 then
        local width, height = GetPhysicalScreenSize()
        t:Fact("physical.width", width)
        t:Fact("physical.height", height)
        t:Fact("ui.scale", UIParent:GetEffectiveScale())
        t:Fact("runtime", table.concat({ GetBuildInfo() }, "/", 1, 2))
        local meta = C_AddOns and C_AddOns.GetAddOnMetadata
        t:Fact("x-build", meta and meta("!!!TwichUI", "X-Build") or "unknown")
        if mode == "ward" then WardObserved(t) elseif mode == "stand" then StandObserved(t) else Observed(t) end
    elseif step == 2 then
        if mode == "ward" then WardCost(t) elseif mode == "stand" then StandCost(t) else Cost(t) end
    elseif step == 3 then
        if mode == "ward" then WardScreens(t) elseif mode == "stand" then StandScreens(t) else Screens(t) end
    else Finish(t) end
end

local function Start(which)
    if TL.Runner.Active() then return false end
    mode = SUITES[which] and which or "live"
    local suite = SUITES[mode]
    if not Shots.Begin("PERSONAL VITALS " .. mode:upper()) then return false end
    -- the counts as play left them, before the capture adds its own
    observed = Instrument().Stats()
    capturing, number = suite, 0
    owner = Print(Config().Peek())
    Config().Discard(RUN)
    -- runs however the capture ends: back to the player's design and an instrument that follows the switch
    local function Done(summary)
        capturing = nil
        R.PersonalVitals.Renderer.round = true
        HideSheets()
        Config().Use()
        Config().Discard(RUN)
        Instrument().Demo(nil)
        Instrument().Hold(false)
        Config().Notify()
        if Print(Config().Peek()) ~= owner then R.Print("Personal Vitals: your design differs from before the capture.") end
        if R.SettingsCenter then R.SettingsCenter.Close() end
        local result = Shots.End()
        if summary then Shots.Finish(summary, result) end
    end
    local ok = TL.Runner.Start(TL.Select({ [suite] = true }), { cats = { suite }, onDone = Done })
    if not ok then Done() end
    return ok
end

function Review.Capture(which)
    if TL.Runner.Active() or InCombatLockdown() then
        R.Print("The live Personal Vitals capture needs an idle Test Lab outside combat.")
        return
    end
    if not Instrument().Running() then
        R.Print("Turn on Settings, Personal Vitals, Behavior, \"Show health and power on screen\" first.")
        return
    end
    if not Shots.Request(function() return Start(which) end) then R.Print("The live Personal Vitals capture needs an idle Test Lab outside combat.") end
end

TL.Category { id = SUITE, label = "Personal Vitals live", optin = true }
TL.Category { id = WARD, label = "Personal Vitals heals and shields", optin = true }
TL.Category { id = STAND, label = "Personal Vitals echo and last stand", optin = true }
for _, suite in ipairs({ SUITE, WARD, STAND }) do
    for step, name in ipairs({ "played", "cost", "screens", "owner" }) do
        TL.Case { id = suite .. "." .. step .. "." .. name, cat = suite, class = "owned", budget = 60,
            run = function(t) Run(t, step) end }
    end
end
Review.Start = Start   -- for the simulator, which runs it without pictures
-- and for drawing one sheet on its own
Review.Sheets = { standSequence = Sequence, standSockets = Sockets, standWidths = StandWidths, wardWidths = Widths3, wardStates = Combined, junctions = Junctions, wardCustom = Custom, widths = Widths, emblems = Emblems, states = States, hide = HideSheets,
    sweep = function() Sweep("sweep", false) end, bright = function() Sweep("sweep-bright", true) end }
