-- Screenshots of Support Center > Performance with made-up recordings, for design review. Run by
-- tools/simlab/performance.sh with VIEW, CASE and SCALE set ahead of this file. Lab only: the game never loads it.
-- The recordings are made by the real engine from a scripted client (its clock, memory and profiler), so the page
-- shows what it would for such a session. None of the numbers are measurements.
local R = TwichUI
local say = rawget(_G, "A_Print") or print
A_Admin.SetManualClock(GetTime())
local errors = {}
seterrorhandler(function(e) errors[#errors + 1] = tostring(e) end)
if SCALE ~= 1 then UIParent:SetScale(SCALE) end

-- the scripted client
local CLOCK, MEM = 1000, 9000
GetTimePreciseSec = function() return CLOCK end
UpdateAddOnMemoryUsage = function() end
local BASE = { ["!!!TwichUI"] = 0, TwichUI_Settings = 4200, TwichUI_Diagnostics = 900 }
GetAddOnMemoryUsage = function(name) if name == "!!!TwichUI" then return MEM end return BASE[name] or 300 end
local TICK = 0.08
if C_AddOnProfiler then
    C_AddOnProfiler.IsEnabled = function() return true end
    C_AddOnProfiler.GetAddOnMetric = function(name) return name == "!!!TwichUI" and TICK or 0.01 end
    C_AddOnProfiler.GetOverallMetric = function() return TICK * 6 end
end

C_AddOns.LoadAddOn("TwichUI_Settings")
if not R.SettingsKit.described then R.SettingsKit.Describe() end
R.SettingsCenter.noGrain = true

local function Work(id, ms)
    local token = R.Perf.Start(id)
    CLOCK = CLOCK + ms / 1000
    if token then R.Perf.Stop(token) end
end

-- seconds: length; rise: KB kept per second; heavy: a slow job and hitches
local CASES = {
    short = { preset = "general", seconds = 20 },
    long = { preset = "general", seconds = 300, rise = 0 },
    leak = { preset = "memory", seconds = 600, rise = 9 },
    slow = { preset = "general", seconds = 300, heavy = true },
}

local function Record(DX, spec, stop)
    MEM = 9000
    assert(DX.Start(spec.preset, {}))
    local frame = DX.Collect.OnUpdate()
    local host = DX.Collect.Frame()
    for s = 1, spec.seconds do
        CLOCK = CLOCK + 1
        -- waste that builds and is cleared, over a floor that may rise
        MEM = 9000 + (spec.rise or 0) * s + (s % 45) * 14
        Work("npcs.minimap.tick", 0.05)
        Work("pins.minimap.tick", 0.03)
        if s % 4 == 0 then Work("adventure.tracker", 0.6) end
        if s % 30 == 0 then Work("npcs.map.layout", 3.5) end
        local dt = 0.0145 + (s % 7) * 0.0006
        if spec.heavy and s % 23 == 0 then
            Work("gear.bags", 62); TICK = 62; dt = 0.085
        else TICK = 0.08 end
        if not spec.heavy and s % 97 == 0 then dt = 0.07 end
        frame(host, dt)
    end
    if stop ~= false then DX.Stop("manual"); DX.Finish() end
end

local ok, e = pcall(function()
    R.Support.Open(nil, "performance"); Lab.Settle(.6)
    local DX = assert(R.Diagnostics, "diagnostics not loaded")
    if CASE == "recording" then Record(DX, { preset = "general", seconds = 75 }, false)
    elseif CASE ~= "empty" then Record(DX, CASES[CASE]) end
    Lab.Settle(.6)
    local function Find(f, label)
        if f:IsObjectType("Button") and f:IsVisible() then
            for _, r in ipairs({ f:GetRegions() }) do if r.GetText and r:GetText() == label then return f end end
        end
        for _, c in ipairs({ f:GetChildren() }) do local r = Find(c, label); if r then return r end end
    end
    local want = ({ record = "Record", findings = "Findings", charts = "Charts", help = "How it works" })[VIEW:match("^%a+")]
    local b = want and Find(UIParent, want)
    if b then b:Click() end
    Lab.Settle(.6)
    -- "charts-2": the second chart view
    if VIEW == "charts-2" then
        local x = Find(UIParent, "Breakdown")
        if x then x:Click() end
        Lab.Settle(.4)
    end
    if VIEW == "export" then
        local x = Find(UIParent, "Copy for AI")
        if x then x:Click() end
        Lab.Settle(.6)
    end
    -- the brief an AI would be given, for reading
    if VIEW == "brief" then
        local list = DX.Sessions()
        local out = DX.Export.Build("prompt", list[#list])
        for line in (out.text .. "\n"):gmatch("([^\n]*)\n") do say("BRIEF " .. line) end
        say("PERF brief bytes " .. out.bytes .. ", everything " .. DX.Export.Build("ai", list[#list]).bytes)
    end
end)
if not ok then say("PERF fail " .. tostring(e)) end
for _, err in ipairs(errors) do if not err:find("C_VoiceChat", 1, true) then say("PERF error " .. err:sub(1, 500)) end end
