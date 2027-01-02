-- One command for the live cast bar: /tui dev heartforge review capture cast. It reads the counts kept while the player
-- cast (never a spell or a time), then shows made-up casts on the real bar: durations built here, so the client's own
-- timer and time text are what gets pictured and measured. Those are demonstrations, and are named "demo". Looks go on
-- a throwaway design held in memory; the player's design and switches are not written.
local R = TwichUI
local TL = R.TestLab
local Shots = TL.Live
local Review = {}
TL.PersonalCastReview = Review

local SUITE = "personal-cast-live"
local RUN = "personalCastLiveRun"
R.PersonalVitals.Config.Discard(RUN)

local capturing, observed, owner
local function Config() return R.PersonalVitals.Config end
local function Cast() return R.PersonalCastLive end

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

local function Observed(t)
    for _, key in ipairs({ "events", "casts", "channels", "updates", "resumed", "success", "interrupted", "failed",
        "cancelled", "done", "ignored", "combat", "untimed", "unworded", "faults", "regions" }) do
        t:Fact("played." .. key, observed[key] or 0)
    end
    t:Check(observed.faults == 0, "no fault while playing")
    t:Check(observed.untimed == 0, "the client gave a duration for every cast")
    t:Check(observed.unworded == 0, "the client wrote the time left for every cast")
end

local SPELL, ICON = "Greater Heal", 135913
local function Duration(seconds, through)
    local duration = C_DurationUtil.CreateDuration()
    duration:SetTimeFromStart(GetTime() - seconds * through, seconds)
    return duration
end
local OTHER, DRAIN = 135907, 136208   -- Flash Heal's and Mind Flay's pictures
local function Demo(mode, through, seconds, name, icon)
    Cast().Demo(mode, name or (mode == "channel" and "Mind Flay" or SPELL), icon or (mode == "channel" and DRAIN or ICON),
        Duration(seconds or 30, through))
end
local function View() local _, view = Cast().Frames(); return view end
local function Host() local host = Cast().Frames(); return host end
local function Shown() return Cast().Running() and Host():IsShown() end

-- The made-up casts measured: only these durations are ever read back.
local function Native(t)
    local bar = View().bar
    local fill = bar:GetStatusBarTexture()
    for _, mode in ipairs({ "cast", "channel" }) do
        Demo(mode, .2, 3)
        local widths, words, apart = {}, {}, 0
        local mask, attached = R.PersonalVitals.Renderer.MaskOf(bar)
        for i = 1, 5 do
            t:Wait(.25)
            local a, b = fill:GetRight(), mask and mask:GetRight()
            if a and b then apart = math.max(apart, math.abs(a - b)) end
            widths[i] = ("%.0f"):format(fill:GetWidth() or -1)
            words[i] = tostring(View().seconds:GetText())
        end
        t:Fact("demo." .. mode .. ".fill-widths", table.concat(widths, " "))
        t:Fact("demo." .. mode .. ".time-text", table.concat(words, " "))
        t:Fact("demo." .. mode .. ".rounded-end", attached == fill and ("attached, apart %.2f"):format(apart) or "refused: straight end")
        t:Check(attached == fill, "the moving end is rounded on the client's own timer: " .. mode)
        local first, last = tonumber(widths[1]), tonumber(widths[5])
        if mode == "cast" then t:Check(last > first, "a cast fills")
        else t:Check(last < first, "a channel drains") end
    end
    -- the picture is always the current spell's: one cast after another, and after an interruption
    local seen = {}
    local function Picture() seen[#seen + 1] = tostring(View().icon:GetTexture()) end
    Demo("cast", .2, 30); Picture()
    Demo("channel", .2, 30); Picture()
    Cast().DemoEnd("interrupted")
    Demo("cast", .2, 30, "Flash Heal", OTHER); Picture()
    t:Fact("demo.icons", table.concat(seen, " "))
    t:Check(seen[1] == tostring(ICON) and seen[2] == tostring(DRAIN) and seen[3] == tostring(OTHER),
        "each cast shows its own picture")
    -- an ending takes the bar off the client's timer and holds it full
    Demo("cast", .2, 3)
    t:Wait(.2)
    Cast().DemoEnd("success", 5)
    t:Wait(.3)
    local a = fill:GetWidth()
    t:Wait(.5)
    local b = fill:GetWidth()
    t:Fact("demo.ended.fill-widths", ("%.0f %.0f of %.0f"):format(a, b, bar:GetWidth()))
    t:Check(math.abs(a - bar:GetWidth()) < 1 and math.abs(b - a) < 1, "a finished cast stays full")
    -- a new cast straight after an ending keeps its own bar
    Cast().DemoEnd("interrupted")
    Demo("cast", .3, 30)
    t:Wait(1)
    t:Check(Shown() and Host():GetAlpha() == 1, "the next cast is not taken away by the last one's fade")
    Cast().DemoEnd("cancelled")
    t:Wait(.6)
    t:Check(not Host():IsShown(), "a cancelled cast leaves")
    local before, memory, applied = Cast().Stats(), Memory(), R.PersonalVitals.Renderer.applied
    Demo("cast", 0, 4)
    t:Wait(3)
    local used = Memory()
    t:Fact("demo.during-cast.events.in.3s", Cast().Stats().events - before.events)
    t:Fact("demo.during-cast.layouts.in.3s", R.PersonalVitals.Renderer.applied - applied)
    if memory and used then t:Fact("demo.during-cast.addon-memory.kb.in.3s", ("%.1f"):format(used - memory)) end
    Cast().DemoEnd("cancelled")
end

local number = 0
local function Shot(t, name, prepare, check)
    local ran, message = pcall(prepare)
    if not ran then t:Fact("error." .. name, tostring(message)) end
    t:Wait(.4)
    t:Check(ran and (not check or check() == true), "screen shows what it should: " .. name)
    number = number + 1
    Shots.Capture(t, number, name, nil, function() return not InCombatLockdown() end, true, nil, ("pose.%02d"):format(number))
end

-- Still pictures drawn by the same renderer at gameplay size: the aperture and moving end at every width, and the
-- cast bar under health and power as they ship, on dark and on light.
local sheets, theme = {}, nil
local function HideSheets() for _, panel in pairs(sheets) do panel:Hide() end end
local function Sheet(name, width, height, build)
    if not sheets[name] then
        theme = theme or R.DesignTheme.New()
        local panel = R.DesignComponents.Panel(theme, UIParent, true)
        panel:SetSize(width, height)
        panel:SetPoint("CENTER")
        panel:SetFrameStrata("DIALOG")
        build(panel, function(words, x, y)
            local label = R.DesignComponents.Text(theme, panel, "supporting", words)
            label:SetPoint("TOPLEFT", x, -y)
        end)
        sheets[name] = panel
    end
    HideSheets()
    sheets[name]:Show()
end
local function Light(panel, y, height)
    local field = panel:CreateTexture(nil, "BACKGROUND", nil, 7)
    field:SetPoint("TOPLEFT", 6, -y)
    field:SetPoint("TOPRIGHT", -6, -y)
    field:SetHeight(height)
    field:SetColorTexture(.76, .72, .62)
end
local function Sample(panel, x, y, extra, state)
    local view = R.PersonalVitals.Renderer.Cast(panel, theme)
    view:SetPoint("TOPLEFT", x, -y)
    local style = R.PersonalVitals.Style(theme)
    for key, value in pairs(extra) do style[key] = value end
    view:SetStyle(style)
    if state.icon == nil then state.icon = ICON elseif state.icon == false then state.icon = nil end
    view:Update(state)
    return view
end

local WIDTHS, COLUMN = { 212, 256, 322 }, { 60, 330, 640 }
local function Apertures()
    Sheet("apertures", 1000, 420, function(panel, Label)
        Light(panel, 316, 92)
        for column, width in ipairs(WIDTHS) do
            local x = COLUMN[column]
            Label(width .. " wide", x, 10)
            for i, percent in ipairs({ 0, 1, 12, 50, 88, 99, 100 }) do
                local y = 30 + (i - 1) * 40
                if column == 1 then Label(percent .. "%", 16, y + 6) end
                Sample(panel, x, y, { castWidth = width }, { progress = percent, name = "", seconds = "" })
            end
            Sample(panel, x, 326, { castWidth = width }, { progress = 65, name = SPELL, seconds = "1.2" })
            Sample(panel, x, 368, { castWidth = width, castTip = "subtle" },
                { progress = 35, name = SPELL, seconds = "1.9" })
        end
    end)
end

-- The socket at every width: the fill beside it from empty to full, a long name, an interruption and no picture.
local function Sockets()
    Sheet("sockets", 1000, 360, function(panel, Label)
        Light(panel, 250, 96)
        for column, width in ipairs(WIDTHS) do
            local x = COLUMN[column]
            local on = { castWidth = width, showCastIcon = true }
            Label(width .. " wide", x, 10)
            for i, percent in ipairs({ 0, 1, 50, 99, 100 }) do
                local y = 30 + (i - 1) * 40
                if column == 1 then Label(percent .. "%", 16, y + 6) end
                Sample(panel, x, y, on, { progress = percent, name = "", seconds = "" })
            end
            Sample(panel, x, 230, on, { progress = 100, interrupted = true, name = INTERRUPTED or "Interrupted" })
            Sample(panel, x, 262, on, { progress = 45, name = "Prayer of Healing", seconds = "1.3" })
            Sample(panel, x, 300, on, { progress = 80, name = SPELL, seconds = "0.6", icon = false })
        end
    end)
end

local function Arrangements()
    Sheet("arrangements", 1180, 300, function(panel, Label)
        local V, C = R.PersonalVitals, Config()
        local below = C.DEFAULTS.y - C.DEFAULTS.castY   -- centre to centre, as shipped
        for column, width in ipairs(WIDTHS) do
            local x = 30 + (column - 1) * 385
            Label(width .. " wide, default arrangement", x, 10)
            local vitals = V.Renderer.Vitals(panel, theme)
            vitals:SetPoint("TOPLEFT", x, -34)
            local style = V.Style(theme)
            style.class = "PRIEST"
            vitals:SetStyle(style)
            vitals:Update({ health = 3696, healthMax = 4928, power = 1568, powerMax = 3136,
                healthText = "3696 / 4928", powerText = "1568 / 3136" })
            local y = 34 + 28 + below - 13
            for i, state in ipairs({ { progress = 54, name = SPELL, seconds = "1.2" },
                { progress = 30, name = "Mind Flay", seconds = "0.8" },
                { progress = 100, name = INTERRUPTED or "Interrupted", interrupted = true } }) do
                local view = Sample(panel, x, y, { castWidth = width }, state)
                view:ClearAllPoints()
                view:SetPoint("TOP", vitals, "TOP", 0, -(y - 34 + (i - 1) * 44))
            end
        end
    end)
end

local function Screens(t)
    local C, L, S = Config(), Cast(), R.SettingsCenter
    local vitals = R.PersonalVitalsLive
    local keep = {}
    for _, key in ipairs({ "x", "y", "scale", "castX", "castY", "castScale" }) do keep[key] = C.Get(key) end
    -- the player's own design and places first, as they play with it
    Shot(t, "demo-own-design", function() if S and S.IsShown() then S.Close() end; Demo("cast", .5) end, Shown)
    -- then the shipped look on a throwaway design, where the player put things: clear of their action bars
    C.Use(RUN)
    local function Fresh()
        C.Reset()
        for key, value in pairs(keep) do C.Set(key, value) end
    end
    Fresh()
    C.Notify()
    -- 04A: the spearpoint housing, icon off
    for _, through in ipairs({ .01, .5, .99 }) do
        Shot(t, ("demo-cast-%02d"):format(through * 100), function() Demo("cast", through, 600) end, Shown)
    end
    for _, through in ipairs({ .12, .88 }) do
        Shot(t, ("demo-channel-%02d"):format(through * 100), function() Demo("channel", through, 600) end, Shown)
    end
    for _, outcome in ipairs({ "success", "interrupted" }) do
        Shot(t, "demo-" .. outcome, function() Demo("cast", .55); L.DemoEnd(outcome, 2) end, Shown)
    end
    for _, width in ipairs({ 212, 256, 322 }) do
        Shot(t, "demo-width-" .. width, function() C.Set("castWidth", width); Demo("cast", .5) end, Shown)
    end
    Fresh()
    Shot(t, "demo-accent", function() C.Set("castTip", "subtle"); Demo("cast", .5) end, Shown)
    -- 04B: the spell socket
    local function Socket() Fresh(); C.Set("showCastIcon", true) end
    for _, width in ipairs({ 212, 256, 322 }) do
        Shot(t, "demo-icon-width-" .. width, function() Socket(); C.Set("castWidth", width); Demo("cast", .5) end, Shown)
    end
    Shot(t, "demo-icon-nearly-empty", function() Socket(); Demo("cast", .01, 600) end, Shown)
    Shot(t, "demo-icon-full", function() Demo("cast", .55); L.DemoEnd("success", 2) end, Shown)
    Shot(t, "demo-icon-long-name", function() Demo("cast", .5, 30, "Prayer of Healing of the Very Long Name") end, Shown)
    Shot(t, "demo-icon-no-timer", function()
        C.Set("showCastTime", false); Demo("cast", .5, 30, "Prayer of Healing of the Very Long Name")
    end, Shown)
    Shot(t, "demo-icon-next-spell", function()
        Socket(); Demo("cast", .5); Demo("cast", .3, 30, "Flash Heal", OTHER)
    end, Shown)
    Shot(t, "demo-icon-turned-on-mid-cast", function()
        Fresh(); Demo("channel", .7, 600); C.Set("showCastIcon", true)
    end, function() return Shown() and View().icon:IsShown() end)
    Shot(t, "demo-icon-recast-after-interrupt", function()
        Demo("cast", .7); L.DemoEnd("interrupted"); Demo("cast", .1, 30, "Flash Heal", OTHER)
    end, Shown)
    for _, scale in ipairs({ 60, 150 }) do
        Shot(t, "demo-icon-scale-" .. scale, function() Socket(); C.Set("castScale", scale); Demo("cast", .65) end, Shown)
    end
    -- where the spell name sits
    for _, case in ipairs({ { "left", "LEFT", "inside" }, { "right", "RIGHT", "inside" }, { "above", "CENTER", "above" },
        { "below-left", "LEFT", "below" } }) do
        Shot(t, "demo-name-" .. case[1], function()
            Socket(); C.Set("spellAlign", case[2]); C.Set("spellPlace", case[3]); Demo("cast", .5)
        end, Shown)
    end
    Fresh()
    L.DemoEnd("cancelled")
    Shot(t, "sheet-apertures", Apertures, function() return sheets.apertures:IsShown() end)
    Shot(t, "sheet-arrangements", function()
        if vitals then vitals.Hold(true) end
        Arrangements()
    end, function() return sheets.arrangements:IsShown() end)
    Shot(t, "sheet-sockets", Sockets, function() return sheets.sockets:IsShown() end)
    HideSheets()
    if vitals then vitals.Hold(false) end
    Shot(t, "settings-preview-casting", function()
        R:OpenSettings("personalVitals")
        S = R.SettingsCenter
        S.ReviewState("vitalsScene", "casting")
    end)
    Shot(t, "settings-preview-icon", function()
        C.Set("showCastIcon", true); S.ReviewState("vitalsScene", "casting")
    end)
    Shot(t, "settings-closed", function() S.Close() end)
end

local function Finish(t)
    local C = Config()
    C.Use()
    local same = Print(C.Peek()) == owner
    t:Fact("owner.design.during-run", same and "unchanged" or "changed")
    t:Check(same, "the player's own design is as it was before the run")
    t:Fact("switch.after", R:Enabled("personalCast") and "on" or "off")
    Shots.Diagnostics(t)
end

local function Run(t, step)
    if capturing ~= SUITE then t:Skip("Start with /tui dev heartforge review capture cast.") end
    if step == 1 then
        local width, height = GetPhysicalScreenSize()
        t:Fact("physical.width", width)
        t:Fact("physical.height", height)
        t:Fact("ui.scale", UIParent:GetEffectiveScale())
        t:Fact("runtime", table.concat({ GetBuildInfo() }, "/", 1, 2))
        local meta = C_AddOns and C_AddOns.GetAddOnMetadata
        t:Fact("x-build", meta and meta("!!!TwichUI", "X-Build") or "unknown")
        Observed(t)
    elseif step == 2 then Native(t)
    elseif step == 3 then Screens(t)
    else Finish(t) end
end

local function Start()
    if TL.Runner.Active() then return false end
    if not Shots.Begin("PERSONAL CAST LIVE") then return false end
    observed = Cast().Stats()
    capturing, number = SUITE, 0
    owner = Print(Config().Peek())
    Config().Discard(RUN)
    -- runs however the capture ends: back to the player's design and bars that follow their switches
    local function Done(summary)
        capturing = nil
        HideSheets()
        Config().Use()
        Config().Discard(RUN)
        if R.PersonalVitalsLive then R.PersonalVitalsLive.Hold(false) end
        Cast().Hold(true); Cast().Hold(false)
        Config().Notify()
        if Print(Config().Peek()) ~= owner then R.Print("Personal Vitals: your design differs from before the capture.") end
        if R.SettingsCenter then R.SettingsCenter.Close() end
        local result = Shots.End()
        if summary then Shots.Finish(summary, result) end
    end
    local ok = TL.Runner.Start(TL.Select({ [SUITE] = true }), { cats = { SUITE }, onDone = Done })
    if not ok then Done() end
    return ok
end

function Review.Capture()
    if TL.Runner.Active() or InCombatLockdown() then
        R.Print("The cast bar capture needs an idle Test Lab outside combat.")
        return
    end
    if not Cast().Running() then
        R.Print("Turn on Settings, Personal Vitals, Behavior, \"Show your cast bar on screen\" first.")
        return
    end
    if not Shots.Request(Start) then R.Print("The cast bar capture needs an idle Test Lab outside combat.") end
end

TL.Category { id = SUITE, label = "Personal cast bar live", optin = true }
for step, name in ipairs({ "played", "native", "screens", "owner" }) do
    TL.Case { id = SUITE .. "." .. step .. "." .. name, cat = SUITE, class = "owned", budget = 90,
        run = function(t) Run(t, step) end }
end
Review.Start = Start   -- for the simulator, which runs it without pictures
