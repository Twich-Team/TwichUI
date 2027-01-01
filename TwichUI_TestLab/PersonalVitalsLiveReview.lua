-- One command for the live Personal Vitals: /tui dev heartforge review capture live. It reads the counts kept while the
-- player played (never a reading), times the live instrument's own work, and takes pictures of it: as it is, at other
-- widths and looks on a throwaway design, hidden, and with Settings open. The player's design and switch are not
-- written: looks use a throwaway design held in memory, and hiding it is a hold held in memory.
local R = TwichUI
local TL = R.TestLab
local Shots = TL.Live
local Review = {}
TL.PersonalVitalsLiveReview = Review

local SUITE = "personal-vitals-live"
local RUN = "personalVitalsLiveRun"
R.PersonalVitals.Config.Discard(RUN)

local capturing, observed, owner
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
    local before, applied, memory = L.Stats(), D.applied, Memory()
    t:Wait(3)
    local after, used = L.Stats(), Memory()
    t:Fact(name .. ".events.in.3s", after.events - before.events)
    t:Fact(name .. ".draws.in.3s", after.draws - before.draws)
    t:Fact(name .. ".layouts.in.3s", D.applied - applied)
    if memory and used then t:Fact(name .. ".addon-memory.kb.in.3s", ("%.1f"):format(used - memory)) end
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
local function Shot(t, name, prepare, check)
    local ran, message = pcall(prepare)
    if not ran then t:Fact("error." .. name, tostring(message)) end
    t:Wait(.4)
    t:Check(ran and (not check or check() == true), "screen shows what it should: " .. name)
    number = number + 1
    Shots.Capture(t, number, name, nil, function() return not InCombatLockdown() end, true, nil, ("pose.%02d"):format(number))
end

local function Screens(t)
    local S, C, L = R.SettingsCenter, Config(), Instrument()
    local function Host() return (L.Frames()) end
    local function View() local _, view = L.Frames(); return view end
    local function Shown() return L.Running() and Host():IsShown() end
    -- the player's own design first, as they play with it
    Shot(t, "playing", function() if S and S.IsShown() then S.Close() end end, Shown)
    -- from here on, looks go on a throwaway design that starts as a copy of nothing: the shipped look, in the same place
    local x, y, scale = C.Get("x"), C.Get("y"), C.Get("scale")
    C.Use(RUN)
    C.Set("x", x); C.Set("y", y); C.Set("scale", scale)
    local function Width(width) return function() C.Set("width", width); C.Notify() end end
    local function Is(width) return function() return Shown() and math.abs(View():GetWidth() - width) < .5 end end
    Shot(t, "width-default", Width(344), Is(344))
    Shot(t, "width-narrow", Width(300), Is(300))
    Shot(t, "width-wide", Width(410), Is(410))
    Shot(t, "custom-look", function()
        C.Set("width", 344); C.Set("opacity", 70); C.Set("healthMaterial", "gilded_enamel"); C.Set("powerMaterial", "living_vitals")
        C.Set("manaColor", "FF8A5BD6"); C.Set("textColor", "FFFFD98A"); C.Set("healthSize", 16); C.Set("healthX", -24)
    end, Shown)
    Shot(t, "formats", function() C.Reset(); C.Set("healthText", "percent"); C.Set("powerText", "both"); C.Set("abbreviate", true) end, Shown)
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
    if capturing ~= SUITE then t:Skip("Start with /tui dev heartforge review capture live.") end
    if step == 1 then
        local width, height = GetPhysicalScreenSize()
        t:Fact("physical.width", width)
        t:Fact("physical.height", height)
        t:Fact("ui.scale", UIParent:GetEffectiveScale())
        t:Fact("runtime", table.concat({ GetBuildInfo() }, "/", 1, 2))
        local meta = C_AddOns and C_AddOns.GetAddOnMetadata
        t:Fact("x-build", meta and meta("!!!TwichUI", "X-Build") or "unknown")
        Observed(t)
    elseif step == 2 then Cost(t)
    elseif step == 3 then Screens(t)
    else Finish(t) end
end

local function Start()
    if TL.Runner.Active() then return false end
    if not Shots.Begin("PERSONAL VITALS LIVE") then return false end
    -- the counts as play left them, before the capture adds its own
    observed = Instrument().Stats()
    capturing, number = SUITE, 0
    owner = Print(Config().Peek())
    Config().Discard(RUN)
    -- runs however the capture ends: back to the player's design and an instrument that follows the switch
    local function Done(summary)
        capturing = nil
        Config().Use()
        Config().Discard(RUN)
        Instrument().Hold(false)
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
        R.Print("The live Personal Vitals capture needs an idle Test Lab outside combat.")
        return
    end
    if not Instrument().Running() then
        R.Print("Turn on Settings, Personal Vitals, Behavior, \"Show health and power on screen\" first.")
        return
    end
    if not Shots.Request(Start) then R.Print("The live Personal Vitals capture needs an idle Test Lab outside combat.") end
end

TL.Category { id = SUITE, label = "Personal Vitals live", optin = true }
for step, name in ipairs({ "played", "cost", "screens", "owner" }) do
    TL.Case { id = SUITE .. "." .. step .. "." .. name, cat = SUITE, class = "owned", budget = 60,
        run = function(t) Run(t, step) end }
end
Review.Start = Start   -- for the simulator, which runs it without pictures
