dofile(TESTS .. "harness.lua")
-- The Performance Observatory's recorder (TwichUI_DeveloperLab/observatory) over the real capture engine: modes, pause,
-- bookmarks and their timeline slices, the bounded context timeline, saved sessions, logout, and the probe.
-- Synthetic clock and client: nothing here says anything about the game.
CLOCK, FRAME, PROF, COUNTS = 100, 1, {}, {}
MEM = { ["!!!TwichUI"] = 1000, TwichUI_Diagnostics = 200 }
local profileStarts = 0

local function DiagFiles()
  local list = {}
  for line in io.lines(ROOT .. "../TwichUI_Diagnostics/TwichUI_Diagnostics.toc") do
    line = line:gsub("\r", ""):gsub("%s+$", "")
    if line ~= "" and not line:find("^#") then list[#list + 1] = "../TwichUI_Diagnostics/" .. line:gsub("\\", "/") end
  end
  return list
end

CLOCK = 100          -- seconds (GetTimePreciseSec)
FRAME = 1            -- the frame's time (GetTime)
PROF = {}            -- the client profiler's LastTime per addon (ms); PROF.all for every addon
COUNTS = {}          -- the profiler's cumulative counters: COUNTS[addon][metric]
MEM = { ["!!!TwichUI"] = 1000, TwichUI_Diagnostics = 200 }
local profileStarts = 0

local function boot(name, opts)
  opts = opts or {}
  local c = MakeClient(name, { "!!!TwichUI", "TwichUI_Settings", "TwichUI_Diagnostics" })
  CLIENTS[name] = c
  c.TwichUIDB = opts.db or {}
  c.TwichUIDiagnosticsDB = opts.diagDB   -- what the game would load with TwichUI_Diagnostics
  c.printed = {}
  c.print = function(s) c.printed[#c.printed + 1] = tostring(s) end
  c.HANDLED = {}
  c.geterrorhandler = function() return function(e) c.HANDLED[#c.HANDLED + 1] = e end end
  c.GetTimePreciseSec = function() return CLOCK end
  c.GetTime = function() return FRAME end
  c.debugprofilestart = function() profileStarts = profileStarts + 1 error("debugprofilestart must never be called") end
  c.UnitName = function() return "Rich" end
  c.GetGuildInfo = function() return "Secret Guild" end
  c.IsInInstance = function() return false, "none" end
  c.Enum = { AddOnProfilerMetric = { SessionAverageTime = 0, RecentAverageTime = 1, EncounterAverageTime = 2, LastTime = 3, PeakTime = 4,
    CountTimeOver1Ms = 5, CountTimeOver5Ms = 6, CountTimeOver10Ms = 7, CountTimeOver50Ms = 8, CountTimeOver100Ms = 9 } }
  local byMetric = {}
  for k, v in pairs(c.Enum.AddOnProfilerMetric) do byMetric[v] = k end
  c.C_AddOnProfiler = {
    IsEnabled = function() return true end,
    GetAddOnMetric = function(addon, m)
      if m == 3 then return PROF[addon] or 0 end
      return (COUNTS[addon] or {})[byMetric[m]] or 0
    end,
    GetOverallMetric = function(m) if m == 3 then return PROF.all or 0 end return (COUNTS.all or {})[byMetric[m]] or 0 end,
    MeasureCall = function(fn, ...) return { allocatedBytes = 128, deallocatedBytes = 0, elapsedMilliseconds = 0 }, fn(...) end,
  }
  c.UpdateAddOnMemoryUsage = function() end
  c.GetAddOnMemoryUsage = function(n) return MEM[n] or 0 end
  c.GetFramerate = function() return 60 end
  c.GetNumGroupMembers = function() return 0 end
  c.C_Timer.NewTimer = function(_, fn) return { Cancel = function() end } end
  c.UISpecialFrames = {}
  for _, f in ipairs({ "diag/Diagnostics.lua", "DiagnosticsLauncher.lua" }) do
    local chunk = assert(loadfile(ROOT .. f)); setfenv(chunk, c); chunk("!!!TwichUI", {})
  end
  c.LOADS = 0
  c.C_AddOns.LoadAddOn = function(addon)
    if addon ~= "TwichUI_Diagnostics" then return false, "MISSING" end
    if not c.LOADED.TwichUI_Diagnostics then
      c.LOADS = c.LOADS + 1
      for _, f in ipairs(DiagFiles()) do local chunk = assert(loadfile(ROOT .. f)); setfenv(chunk, c); chunk("TwichUI_Diagnostics", {}) end
      c.LOADED.TwichUI_Diagnostics = true
      c.FireEvent("ADDON_LOADED", "TwichUI_Diagnostics")
    end
    return true
  end
  c.LOADED["!!!TwichUI"] = true
  c.FireEvent("ADDON_LOADED", "!!!TwichUI")
  c.FireEvent("PLAYER_LOGIN")
  c.FireEvent("PLAYER_ENTERING_WORLD", true, false)
  return c
end

local c = boot("Alpha")
local R = c.TwichUI
R.DevLab = {}
c.TwichUIDeveloperLabDB = nil
c.screens = 0
c.Screenshot = function() c.screens = c.screens + 1 end
c.GetInstanceInfo = function() return "Test Halls", "party", 205, "Follower" end
for _, f in ipairs({ "Stats", "Recorder", "ProbeList", "Probe" }) do
  local chunk = assert(loadfile(ROOT .. "../TwichUI_DeveloperLab/observatory/" .. f .. ".lua")); setfenv(chunk, c); chunk()
end
local O = R.DevLab.Observatory

local function frames(seconds, ms)
  for _ = 1, math.floor(seconds * 1000 / ms + 0.5) do
    CLOCK = CLOCK + ms / 1000
    FRAME = FRAME + 1
    for fr, fn in pairs(UPDATERS) do if UPDATERS[fr] then fn(fr, ms / 1000) end end
  end
end

-- arithmetic: self time by module, percentiles, slices
local mods, sum = O.Stats.Modules({ { id = "actionbars.layout", self = 3, total = 5, calls = 2, max = 4 },
  { id = "actionbars.cooldowns", self = 1, calls = 9, max = 1 }, { id = "glows.map", self = 2, calls = 1, max = 2 } })
assert(mods[1].name == "Action Bars" and mods[1].self == 4 and mods[1].calls == 11 and mods[1].top == "actionbars.layout" and sum == 6)
local tl = { n = 5, t = { 0, 1, 2, 3, 4 }, dtMax = { 10, 11, 12, 13, 14 } }
local cut = O.Stats.Slice(tl, 1.5, 3)
assert(cut.n == 2 and cut.dtMax[1] == 12 and cut.dtMax[2] == 13)

assert(O.State() == "stopped" and c.LOADS == 0, "nothing loads until you record")
assert(not O.Start("loud"), "unknown mode")
assert(O.Start("diagnostic", "Deadmines run"))
assert(O.State() == "recording" and c.LOADS == 1 and R.Perf.on)
assert(not O.Start("passive"), "one session at a time")

frames(40, 20)
local pt = R.Perf.Start("actionbars.layout"); CLOCK = CLOCK + 0.004; R.Perf.Stop(pt)
c.FireEvent("PLAYER_REGEN_DISABLED")
R.Perf.Event("motion", "effect", "3 active")   -- a future module's own category
c.FireEvent("SPELL_UPDATE_COOLDOWN")
c.FireEvent("ADDON_ACTION_BLOCKED", "!!!TwichUI", "Button:Show()")
frames(1, 100)
local ok, mark = O.Mark("button did not light")
assert(ok and mark.id == 1 and c.screens == 1 and mark.before.n >= 29 and mark.before.n <= 31, "about thirty seconds before")
assert(mark.context.instance == "Test Halls")
frames(12, 20); for _, t in ipairs(LONG_TIMERS) do if t.d == O.AFTER + 1 then t.fn() end end
assert(mark.after.n >= 9 and mark.after.n <= 11, "and ten after, got " .. mark.after.n)

local atPause = O.Snapshot().seconds
assert(O.Pause() and O.State() == "paused" and R.Perf.on == false)
CLOCK = CLOCK + 100
assert(O.Resume() and O.State() == "recording" and R.Perf.on)
frames(5, 20)
for i = 1, O.MAX_EVENTS + 20 do O.Event("test", "flood", i) end
local snap = O.Snapshot()
assert(snap.live and snap.frames.p50 > 19 and snap.frames.p50 < 25 and snap.dropped >= 20)
assert(snap.modules[1].name == "Action Bars")

assert(O.Stop())
assert(O.State() == "stopped" and R.Perf.on == false)
FlushTimers()
local db = c.TwichUIDeveloperLabDB.observatory
assert(#db.sessions == 1, "saved once")
local s = db.sessions[1]
assert(s.name == "Deadmines run" and s.mode == "diagnostic" and s.stopReason == "manual" and s.client.flavor == "forever")
assert(math.abs(s.duration - (atPause + 5)) < 1.5, "pause left out: " .. s.duration)
assert(s.capture.frames.count > 0 and s.capture.ops[1].id == "actionbars.layout")
assert(#s.timeline == O.MAX_EVENTS and s.eventCounts.SPELL_UPDATE_COOLDOWN == 1)
assert(s.pauses[1].to > s.pauses[1].from + 99)
assert(s.bookmarks[1].after.n > 0 and not s.bookmarks[1].timeline)
assert(s.capture.errorCount >= 1, "our blocked action is an error")
local saved = O.Snapshot()
assert(not saved.live and saved.frames.p50 > 19)

-- passive times nothing; a logout mid-fight still saves the session
assert(O.Start("passive"))
c.InCombatLockdown = function() return true end
frames(3, 20)
local q = R.Perf.Start("actionbars.layout"); if q then R.Perf.Stop(q) end
c.FireEvent("PLAYER_LOGOUT")
assert(#db.sessions == 2 and db.sessions[2].stopReason == "logout" and #db.sessions[2].capture.ops == 0)
c.InCombatLockdown = function() return false end
for i = 1, O.KEEP + 2 do assert(O.Start("passive", "n" .. i)); frames(1, 20); O.Stop(); FlushTimers() end
assert(#db.sessions == O.KEEP, "bounded")

local probe = O.Probe()
assert(probe.checked > 500 and #c.TwichUIDeveloperLabDB.probes == 1)

-- for tools/diagnostics_export.py's test: the saved table as the game would write it
if OBSERVATORY_SV then
  local function write(v, out, depth)
    if type(v) == "table" then
      out[#out + 1] = "{\n"
      for k, x in pairs(v) do
        if type(x) ~= "function" then
          out[#out + 1] = type(k) == "number" and ("[%d] = "):format(k) or ("[%q] = "):format(k)
          write(x, out, depth + 1)
          out[#out + 1] = ",\n"
        end
      end
      out[#out + 1] = "}"
    elseif type(v) == "string" then out[#out + 1] = ("%q"):format(v)
    else out[#out + 1] = tostring(v) end
  end
  local out = { "\nTwichUIDeveloperLabDB = " }
  write(c.TwichUIDeveloperLabDB, out, 0)
  local f = assert(io.open(OBSERVATORY_SV, "w")); f:write(table.concat(out)); f:close()
end
print("observatory: OK")
