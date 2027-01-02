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
    t:Check(observed.casts + observed.channels > 0, "a live cast or channel was drawn while playing")
    t:Check(observed.untimed == 0, "the client gave a duration for every cast")
    t:Check(observed.unworded == 0, "the client wrote the time left for every cast")
end

local SPELL, ICON = "Greater Heal", 135913
local function Duration(seconds, through)
    local duration = C_DurationUtil.CreateDuration()
    duration:SetTimeFromStart(GetTime() - seconds * through, seconds)
    return duration
end
local function Demo(mode, through, seconds, name)
    Cast().Demo(mode, name or (mode == "channel" and "Mind Flay" or SPELL), ICON, Duration(seconds or 30, through))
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
        local widths, words = {}, {}
        for i = 1, 5 do
            t:Wait(.25)
            widths[i] = ("%.0f"):format(fill:GetWidth() or -1)
            words[i] = tostring(View().seconds:GetText())
        end
        t:Fact("demo." .. mode .. ".fill-widths", table.concat(widths, " "))
        t:Fact("demo." .. mode .. ".time-text", table.concat(words, " "))
        local first, last = tonumber(widths[1]), tonumber(widths[5])
        if mode == "cast" then t:Check(last > first, "a cast fills")
        else t:Check(last < first, "a channel drains") end
    end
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

-- Made-up casts drawn side by side by the same renderer: sizes, endings and the two moving edges.
local sheet
local function Sheet()
    if not sheet then
        local theme = R.DesignTheme.New()
        sheet = R.DesignComponents.Panel(theme, UIParent, true)
        sheet:SetSize(820, 400)
        sheet:SetPoint("CENTER")
        sheet:SetFrameStrata("DIALOG")
        local function Row(words, x, y, extra, state)
            local label = R.DesignComponents.Text(theme, sheet, "supporting", words)
            label:SetPoint("TOPLEFT", x, -y)
            local view = R.PersonalVitals.Renderer.Cast(sheet, theme)
            view:SetPoint("TOPLEFT", x + 30, -y - 20)
            local style = R.PersonalVitals.Style(theme)
            for key, value in pairs(extra) do style[key] = value end
            view:SetStyle(style)
            state.name, state.seconds, state.icon = state.name or SPELL, state.seconds or "1.4", ICON
            view:Update(state)
        end
        for i, percent in ipairs({ 5, 35, 65, 95 }) do
            local y = 10 + (i - 1) * 62
            Row(percent .. "%, clean edge", 20, y, { castTip = "off" }, { progress = percent })
            Row(percent .. "%, restrained accent", 420, y, { castTip = "subtle" }, { progress = percent })
        end
        Row("Minimum width, long name", 20, 262, { castWidth = 212 },
            { progress = 60, name = "Prayer of Healing of the Very Long Name" })
        Row("Maximum width, icon", 420, 262, { castWidth = 322, showCastIcon = true }, { progress = 60 })
        Row("Interrupted", 20, 326, {}, { progress = 100, interrupted = true, name = INTERRUPTED or "Interrupted" })
        Row("Default width", 420, 326, {}, { progress = 60 })
    end
    sheet:Show()
end

local function Screens(t)
    local C, L, S = Config(), Cast(), R.SettingsCenter
    local vitals = R.PersonalVitalsLive
    local keep = {}
    for _, key in ipairs({ "x", "y", "scale", "castX", "castY", "castScale" }) do keep[key] = C.Get(key) end
    -- the player's own design first, as they play with it
    Shot(t, "demo-own-design", function() if S and S.IsShown() then S.Close() end; Demo("cast", .5) end, Shown)
    C.Use(RUN)
    for key, value in pairs(keep) do C.Set(key, value) end
    C.Set("castY", C.DEFAULTS.castY)
    C.Notify()
    for _, mode in ipairs({ "cast", "channel" }) do
        for _, through in ipairs({ .12, .5, .88 }) do
            Shot(t, ("demo-%s-%02d"):format(mode, through * 100), function() Demo(mode, through) end, Shown)
        end
    end
    for _, outcome in ipairs({ "success", "interrupted", "failed", "cancelled" }) do
        -- held on screen for the picture; in play each leaves at once or within half a second
        Shot(t, "demo-" .. outcome, function() Demo("cast", .55); t:Fact("demo.ending", outcome); L.DemoEnd(outcome, 2) end, Shown)
    end
    Shot(t, "demo-recast-after-interrupt", function()
        Demo("cast", .7); L.DemoEnd("interrupted"); Demo("cast", .1, 30, "Flash Heal")
    end, Shown)
    Shot(t, "demo-long-name", function() Demo("cast", .5, 30, "Prayer of Healing of the Very Long Name") end, Shown)
    Shot(t, "demo-icon", function() C.Set("showCastIcon", true); Demo("cast", .5) end, Shown)
    Shot(t, "demo-accent", function() C.Reset(); C.Set("castTip", "subtle"); Demo("cast", .5) end, Shown)
    C.Reset()
    for _, width in ipairs({ 212, 322 }) do
        Shot(t, "demo-width-" .. width, function() C.Set("castWidth", width); Demo("cast", .5) end, Shown)
    end
    C.Reset()
    Shot(t, "demo-without-health-and-power", function()
        if vitals then vitals.Hold(true) end
        Demo("cast", .5)
    end, Shown)
    if vitals then vitals.Hold(false) end
    L.DemoEnd("cancelled")
    Shot(t, "sheet-casts", Sheet, function() return sheet:IsShown() end)
    sheet:Hide()
    Shot(t, "settings-preview", function()
        R:OpenSettings("personalVitals")
        S = R.SettingsCenter
        S.ReviewState("vitalsScene", "healthy")
    end)
    Shot(t, "settings-behavior", function() S.ReviewState("behaviour") end)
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
        if sheet then sheet:Hide() end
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
