-- The in-game Test Lab (TwichUI_TestLab/): its case registry, its cooperative runner (slices, Stop, timeouts, errors, combat, the run cap),
-- its report, its window, and the shared core cases. The core cases (TwichUI_TestLab/cases/Core.lua) are ONE definition run in two
-- interpreters: here, under the offline mock through the real Runner with a virtual clock, and in the game by the Lab itself.
-- Synthetic: it proves our logic, not what the game's Lua or API does (the Lab's client cases and docs/testlab.md cover that), and not how
-- the window looks. The Lab never touches the saved roots; a static scan of its files enforces that.
dofile(TESTS .. "mi_mock.lua")
dofile(TESTS .. "client_format.lua")   -- string.format refuses what the client refuses (%d beyond 32 bits, NaN)

local function Check(cond, msg) if not cond then error(msg or "check failed", 2) end end
local function Same(a, b, msg) if a ~= b then error((msg or "") .. " expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end

local LAB = ROOT .. "../TwichUI_TestLab/"
local WORKSHOP_FILES = { "Data.lua", "Materials.lua", "Queue.lua", "Known.lua", "Observe.lua", "Storage.lua", "Stock.lua", "History.lua", "Dist.lua", "History2.lua", "Prices.lua", "Opportunities.lua", "Vendor.lua", "Shopping.lua", "CraftPlanner.lua", "Strategy.lua", "Scan.lua", "Market.lua", "Valuation.lua", "Fees.lua", "Estimate.lua", "Session.lua" }

-- the Lab's files in the .toc's order, so the test loads exactly what the game does
local function LabFiles(companion)
  local list = {}
  local prefix = companion and companion .. "/" or ""
  for line in io.lines(LAB .. prefix .. (companion or "TwichUI_TestLab") .. ".toc") do
    line = line:gsub("\r", ""):gsub("%s+$", "")
    if line ~= "" and not line:find("^#") then list[#list + 1] = prefix .. (line:gsub("\\", "/")) end
  end
  return list
end

local function DeepCopy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[DeepCopy(k)] = DeepCopy(x) end
  return out
end
local function DeepSame(a, b)
  if type(a) ~= type(b) then return false end
  if type(a) ~= "table" then return a == b end
  for k, v in pairs(a) do if not DeepSame(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

-- A client with the Workshop's pure files and (optionally) the Lab's files. A virtual clock: it moves only when a test says so.
-- opts.lab = list of Lab files to load ("Lab.lua", ...); default all of the .toc's.
local function Setup(opts)
  opts = opts or {}
  local now = 0
  local timers = 0
  local c = MIClient("Zzchar", {
    db = { modules = {} },
    beforeFiles = function(cl)
      cl.CreateFrame = function(kind, name, parent)
        local fr = MIFake(kind, parent)
        for _, m in ipairs({ "SetColorTexture", "SetVertexColor", "SetBackdropColor", "SetBackdropBorderColor", "SetTexCoord", "SetFontObject", "SetMaxLetters",
          "SetAutoFocus", "SetTextInsets", "SetJustifyV", "SetJustifyH", "SetWordWrap", "EnableMouse", "SetToplevel", "SetMovable", "SetClampedToScreen",
          "RegisterForDrag", "SetDontSavePosition", "SetFrameStrata", "SetMotionScriptsWhileDisabled", "UnregisterAllEvents" }) do
          fr[m] = function() end
        end
        fr.UnregisterAllEvents = function(s) s.events = {} end
        fr.SetTexture = function(s, v) s.texture = v end
        fr.IsEventRegistered = function(s, e) return s.events[e] == true end
        fr.CreateTexture = function(s) local t = MIFake("Texture", s); t.SetColorTexture = function() end t.SetVertexColor = function() end t.SetTexCoord = function() end t.SetTexture = function(x, v) x.texture = v end return t end
        fr.CreateFontString = function(s) local t = MIFake("FontString", s); t.SetFont = function() return true end t.SetJustifyV = function() end t.SetWordWrap = function() end t.SetTextColor = function() end t.SetJustifyH = function() end return t end
        if name then cl[name] = fr end
        return fr
      end
      cl.UIParent = MIFake("Frame"); cl.UIParent.w, cl.UIParent.h = 1920, 1080
      cl.GameTooltip = MIFake("GameTooltip")
      cl.UISpecialFrames = {}
      -- the shared vitals renderer, which the game loads before the Lab and the Heart Forge files read at load
      cl.TwichUI = cl.TwichUI or {}
      cl.TwichUI.PersonalVitals = { Config = { Discard = function() end } }
      for _, file in ipairs({ "chronicle/Style.lua", "Look.lua", "FrameLook.lua", "CraftLook.lua", "vitals/Renderer.lua" }) do
        local chunk = assert(loadfile(ROOT .. file)); setfenv(chunk, cl); chunk("!!!TwichUI", {})
      end
    end,
    files = {},
  })
  c.TwichUIDB = opts.TwichUIDB or c.TwichUIDB
  c.TwichUIWorkshopDB = opts.TwichUIWorkshopDB
  c.TwichUIDiagnosticsDB = opts.TwichUIDiagnosticsDB
  c.GetRealmName = function() return "Zzrealm" end
  c.GetNormalizedRealmName = function() return "Zzrealm" end
  c.UnitName = function() return "Zzchar" end
  local reads = 0
  c.GetTimePreciseSec = function() reads = reads + 1 return now + reads * 0.00002 end
  c.C_Timer = { After = function() timers = timers + 1 end, NewTicker = function() timers = timers + 1 return { Cancel = function() end } end }
  if not opts.noWorkshop then
    for _, f in ipairs(WORKSHOP_FILES) do
      local chunk = assert(loadfile(ROOT .. "../TwichUI_Workshop/" .. f)); setfenv(chunk, c); chunk("TwichUI_Workshop", {})
    end
    c.TwichUI.Workshop.ready = true
    c.TwichUI.WorkshopLauncher = opts.launcher or { Loaded = function() return true end, Load = function() return true end, Explain = function(code) return "couldn't open the Workshop: " .. code end }
  end
  local t = { c = c, R = c.TwichUI, timers = function() return timers end }
  function t.Advance(sec) now = now + sec end
  function t.Now() return now end
  function t.Clock() return c.GetTimePreciseSec() end
  function t.Load(files)
    for _, f in ipairs(files) do
      local chunk = assert(loadfile(LAB .. f), f); setfenv(chunk, c); chunk("TwichUI_TestLab", {})
    end
    t.TL = c.TwichUI.TestLab
  end
  return t
end

-- drives the runner's frame the way the game does, one OnUpdate per frame; returns the frames used
local function Drive(RN, limit, dt, t)
  local fr, frames = nil, 0
  limit = limit or 500
  while RN.Active() and frames < limit do
    fr = fr or RN.frameForTests()
    local fn = fr.scripts.OnUpdate
    Check(fn, "an active run has an OnUpdate")
    if t then t.Advance(dt or 0.016) end
    fn(fr, dt or 0.016)
    frames = frames + 1
  end
  Check(not RN.Active(), "the run ended within " .. limit .. " frames")
  return frames
end

-- the runner keeps its frame private; the test finds it as the one frame that carries the OnUpdate / the regen event
local function WireFrames(t)
  local made = {}
  local create = t.c.CreateFrame
  t.c.CreateFrame = function(...) local f = create(...); made[#made + 1] = f; return f end
  return function(RN)
    local cached
    RN.frameForTests = function()
      if cached then return cached end
      for _, f in ipairs(made) do if f.events.PLAYER_REGEN_DISABLED and f.scripts.OnUpdate then cached = f; return f end end
    end
    return made
  end
end

---------------------------------------------------------------------------
-- 1. The registry refuses what it should
---------------------------------------------------------------------------
do
  local t = Setup({ noWorkshop = true })
  t.Load({ "Lab.lua" })
  local TL = t.TL
  Check(TL.Category{ id = "x", label = "X" }, "a category registers")
  Check(not TL.Category{ id = "x" }, "a duplicate category is refused")
  local function Refused(def, why)
    local case, reason = TL.Case(def)
    Check(case == nil, "refused: " .. why)
    Check(reason and reason:find(why, 1, true), "reason mentions " .. why .. ", got " .. tostring(reason))
  end
  local run = function() end
  Refused({ id = "a", cat = "x", run = run }, "safety class")
  Refused({ id = "a", cat = "x", class = "dangerous", run = run }, "safety class")
  Refused({ id = "a", cat = "nope", class = "pure", run = run }, "category")
  Refused({ cat = "x", class = "pure", run = run }, "id")
  Refused({ id = "a", cat = "x", class = "pure" }, "run")
  for _, class in ipairs({ "pure", "readonly", "owned", "guided" }) do
    Check(TL.Case{ id = "ok." .. class, cat = "x", class = class, run = run }, class .. " is a class")
  end
  Refused({ id = "ok.pure", cat = "x", class = "pure", run = run }, "duplicate")
  Same(TL.cases["ok.pure"].budget, 10, "default budget 10 s")
  TL.Case{ id = "big", cat = "x", class = "pure", run = run, budget = 500 }
  Same(TL.cases.big.budget, 60, "budget is capped at 60 s")
  Same(TL.Label(TL.cases["ok.pure"]), "synthetic"); Same(TL.Label(TL.cases["ok.readonly"]), "client"); Same(TL.Label(TL.cases["ok.guided"]), "guided")
  Same(#TL.rejected, 6, "every refusal is listed")
  Same(#TL.Select({ x = true }), 5, "the registered ones")
  Same(#TL.Select({ other = true }), 0)
end

---------------------------------------------------------------------------
-- 2. Every core case passes through the real Runner; the saved roots are untouched; nothing is left running
---------------------------------------------------------------------------
do
  local db = { modules = {}, workshop = { v = 1, queue = { a = 1 } } }
  local wdb = { v = 1, markets = { ["Realm|Alliance"] = { at = 1000, n = 2, items = { [5] = "10,1,1,1,0" } } } }
  local before = { DeepCopy(db), DeepCopy(wdb) }
  local t = Setup({ TwichUIDB = db, TwichUIWorkshopDB = wdb })
  local wire = WireFrames(t)
  t.Load(LabFiles())
  local TL = t.TL
  local RN = TL.Runner
  wire(RN)
  Check(TL.Window == nil, "the Lab has no window of its own: loading it opens nothing")

  local core = TL.Select({ core = true })
  Check(#core >= 17, "the core category holds the shared cases (" .. #core .. ")")
  for _, c in ipairs(core) do
    Same(c.class, "pure", c.id .. " is pure")
    Check(c.needs[1] == "workshop", c.id .. " needs the workshop")
  end
  local done
  -- the virtual clock moves a little on every read of it, as a real clock does
  local step = 0
  local clock = function() step = step + 0.0002 return step end
  Check(RN.Start(core, { cats = { "core" }, clock = clock, onDone = function(s) done = s end }))
  local frames = Drive(RN)
  Check(done, "the run finished")
  Same(done.ended, "complete")
  local bad = {}
  for _, r in ipairs(done.results) do if r.status ~= "pass" then bad[#bad + 1] = r.id .. " " .. r.status .. " " .. tostring(r.detail) end end
  Same(table.concat(bad, "\n"), "", "every core case passes")
  Same(done.counts.pass, #core)
  Check(frames >= 1 and frames < 100, "spread over a few frames: " .. frames)
  for _, r in ipairs(done.results) do Check(r.checks and r.checks >= 1, r.id .. " asserted something") end
  local snap = RN.Snapshot()
  Check(not snap.active and not snap.updating and not snap.listening, "nothing of the runner is left running")
  Same(t.timers(), 0, "no timer was ever created")
  Check(DeepSame(db, before[1]), "TwichUIDB is unchanged")
  Check(DeepSame(wdb, before[2]), "TwichUIWorkshopDB is unchanged")
  Same(t.c.TwichUIDiagnosticsDB, nil, "TwichUIDiagnosticsDB was not created")
end

---------------------------------------------------------------------------
-- 2b. A model/production disagreement is NAMED, not only counted (M5.1): production sabotaged to accept a NaN count must fail the batch case
--     and the per-value case, and the report must name the first differing record and print the number primitives of the field.
---------------------------------------------------------------------------
do
  local t = Setup({ TwichUIDB = { modules = {} }, TwichUIWorkshopDB = { v = 1, markets = {} } })
  local wire = WireFrames(t)
  t.Load(LabFiles())
  local TL = t.TL
  wire(TL.Runner)
  local PR = t.c.TwichUI.Workshop.Prices
  local real = PR.NewBatch
  PR.NewBatch = function(...)
    local b = real(...)
    local add = b.Add
    b.Add = function(self, item, count, buyout, info) if count ~= count then count = 5 end return add(self, item, count, buyout, info) end   -- a NaN count read as 5
    return b
  end
  local list = { TL.cases["market.reference.batch"], TL.cases["market.reference.invalid-values"] }
  Check(list[1] and list[2], "both market cases are registered")
  local done
  local step = 0
  Check(TL.Runner.Start(list, { cats = { "core" }, clock = function() step = step + 0.0002 return step end, onDone = function(s) done = s end }))
  Drive(TL.Runner)
  Check(done, "the run finished")
  for i, r in ipairs(done.results) do
    Same(r.status, "fail", list[i].id .. " fails when production reads a NaN count as valid")
    Check(r.detail:find("first differing record", 1, true) or r.detail:find("count number", 1, true), list[i].id .. " names what differed: " .. tostring(r.detail))
    local notes = table.concat(r.notes or {}, "\n")
    Check(notes:find("finite=F", 1, true) and notes:find("eq_self=", 1, true), list[i].id .. " prints the number primitives: " .. notes:sub(1, 300))
    Check(#notes < 4000, "and stays short (" .. #notes .. " characters)")
  end
  local dnotes = table.concat(done.results[1].notes, "\n")
  Check(dnotes:find("record %d+ %(invalid%)") and dnotes:find("model invalid, production priced", 1, true), "the batch note gives the record, its intent and both answers: " .. dnotes:sub(1, 300))
end

---------------------------------------------------------------------------
-- 3. Slices: cases that yield share frames; a step that never yields is measured as an overrun, never "interrupted"
---------------------------------------------------------------------------
do
  local t = Setup({ noWorkshop = true })
  local wire = WireFrames(t)
  t.Load({ "Lab.lua", "Runner.lua", "Report.lua" })
  local TL = t.TL
  local RN = TL.Runner
  wire(RN)
  TL.Category{ id = "s", label = "S" }
  local steps = 0
  TL.Case{ id = "yielding", cat = "s", class = "pure", run = function(tt)
    for _ = 1, 20 do t.Advance(0.0011); steps = steps + 1; tt:Yield() end   -- 20 steps of 1.1 ms
    tt:Check(true)
  end }
  TL.Case{ id = "heavy", cat = "s", class = "pure", run = function(tt)
    t.Advance(0.050)   -- one 50 ms step that cannot yield
    tt:Check(true)
  end }
  TL.Case{ id = "after", cat = "s", class = "pure", run = function(tt) tt:Check(true) end }
  local done
  Check(RN.Start(TL.Select(), { cats = { "s" }, clock = t.Now, onDone = function(s) done = s end }))
  local frames = Drive(RN)
  Check(done and done.ended == "complete", "finished")
  Check(frames >= 4, "20 steps of 1.1 ms need several 5 ms slices, used " .. frames)
  Same(steps, 20)
  Same(done.counts.pass, 3, "all three pass")
  Same(done.overrunCount, 1, "exactly one step overran the slice")
  Same(done.overruns[1].id, "heavy", "and it names the case")
  Check(done.overruns[1].ms >= 49, "with its measured length")
  Check(done.worstSlice >= 0.050, "the worst slice includes the step that could not be cut short")
  Check(done.worstFrame >= 0.016 - 1e-9, "the worst frame is the frame time the game gave")
  Check(done.worstFrameContext.previousCase == "yielding" and done.worstFrameContext.work < 0.016,
      "whole-client intervals preserve the preceding Lab callback as separate evidence")
  Check(done.slices >= frames - 1)
  -- a yielding case's slice stays near the budget: no frame but the heavy one exceeds it by more than one step
  local report = TL.Report.Build(done)
  Check(report:find("worst frame context: preceding Lab callback", 1, true) and report:find("whole-client interval", 1, true),
      "the report distinguishes measured Lab work and the frame interval")
  Check(report:find("overruns (a resume ran longer than the slice and could not be interrupted): 1 in all, the 1 longest", 1, true), "the report says so")
  Check(report:find("heavy  %d+%.%d ms, one resume"), "and lists it")
  Check(report:find("by case: heavy 1 (worst 50 ms)", 1, true), "and counts it by case")
end

-- M7.1: the report keeps the LONGEST overruns, not the first ones, counts all of them, and counts them by case
do
  local t = Setup({ noWorkshop = true })
  local wire = WireFrames(t)
  t.Load({ "Lab.lua", "Runner.lua", "Report.lua" })
  local TL = t.TL
  local RN = TL.Runner
  wire(RN)
  TL.Category{ id = "o", label = "O" }
  local N = 26
  for k = 1, N do
    -- case k holds one step of 10 + k ms, except the LAST case, which holds the longest of all (400 ms)
    local ms = k == N and 400 or (10 + k)
    TL.Case{ id = ("c%02d"):format(k), cat = "o", class = "pure", run = function(tt) t.Advance(ms / 1000) tt:Check(true) end }
  end
  local done
  Check(RN.Start(TL.Select(), { cats = { "o" }, clock = t.Now, onDone = function(s) done = s end }))
  Drive(RN)
  Check(done, "finished")
  Same(done.overrunCount, N, "every overrun is counted")
  Same(#done.overruns, RN.MAX_OVERRUNS, "the list is bounded")
  Same(done.overruns[1].id, ("c%02d"):format(N), "and the longest comes first although it came last")
  Check(done.overruns[1].ms >= 399, "with its length")
  for i = 2, #done.overruns do Check(done.overruns[i - 1].ms >= done.overruns[i].ms, "longest first") end
  Check(done.overruns[#done.overruns].ms > 10 + (N - RN.MAX_OVERRUNS) + 0.5, "the shortest kept is longer than the ones left out")
  Same(#done.overrunOrder, N, "the per-case figures cover every case"); Same(done.overrunBy["c01"].n, 1)
  local report = TL.Report.Build(done)
  Check(report:find("%d+ in all, the 20 longest"), "the report says how many were left out")
  Check(report:find("c26  400.0 ms"), "the longest is listed")
  Check(not report:find("c01  11.0 ms, one resume", 1, true), "an early short one is not")
end

---------------------------------------------------------------------------
-- 3b. Time spent BEFORE a case's first step (loading the Workshop on demand) is inside the slice, so it must be attributed. Found while
--     reading the first full real-client report (worst slice 35.1 ms, worst frame 50 ms, overruns 0): Step timed only the case's own steps,
--     so a slow setup made a long slice that no overrun named.
---------------------------------------------------------------------------
do
  local loaded, t = false, nil
  local launcher = { Loaded = function() return loaded end, Explain = function(code) return code end,
    Load = function() t.Advance(0.030) loaded = true return true end }   -- loading the addon takes 30 ms and cannot yield
  t = Setup({ launcher = launcher })
  local wire = WireFrames(t)
  t.Load({ "Lab.lua", "Runner.lua", "Report.lua" })
  local TL = t.TL
  local RN = TL.Runner
  wire(RN)
  TL.Category{ id = "s", label = "S" }
  TL.Case{ id = "needs.workshop", cat = "s", class = "pure", needs = { "workshop" }, run = function(tt) tt:Check(true) end }
  TL.Case{ id = "quick", cat = "s", class = "pure", run = function(tt) tt:Check(true) end }
  local done
  Check(RN.Start(TL.Select(), { cats = { "s" }, clock = t.Now, onDone = function(s) done = s end }))
  Drive(RN)
  Check(done and done.ended == "complete" and done.counts.pass == 2, "finished, both pass")
  Check(done.worstSlice >= 0.030, "the slice holds the 30 ms load")
  Same(done.overrunCount, 1, "and the load is an overrun, not unaccounted time")
  Same(done.overruns[1].id, "needs.workshop", "named after the case that needed it")
  Check(done.overruns[1].ms >= 29, "with its measured length")
  -- the one-time load is listed apart as setup, and is not charged to the case's own time (milestone 6)
  Same(#done.setups, 1, "the load is listed as setup")
  Same(done.setups[1].id, "needs.workshop"); Same(done.setups[1].what, "Workshop load"); Check(done.setups[1].ms >= 29)
  Same(done.overruns[1].setup, "Workshop load", "the overrun says it is setup, not the case's own work")
  Check(done.results[1].ms < 5, "the case's own time does not include the load (" .. tostring(done.results[1].ms) .. " ms)")
  Check(done.results[1].status == "pass")
  local text = TL.Report.Build(done)
  Check(text:find("setup (one-time, before the case named;", 1, true) and text:find("Workshop load  3%d%.%d ms, before needs.workshop"), "the report lists it: " .. text)
  Check(text:find("(setup: Workshop load, not the case's own work)", 1, true), "and marks the overrun as setup")
  -- a second case needing the Workshop, already loaded, adds no setup
  local again
  Check(RN.Start(TL.Select(), { cats = { "s" }, clock = t.Now, onDone = function(s) again = s end }))
  Drive(RN)
  Same(#again.setups, 0, "once loaded, no setup is listed")
end

---------------------------------------------------------------------------
-- 4. Stop: the rest is "stopped", nothing is resumed, nothing is left running; Stop inside a step waits for the step
---------------------------------------------------------------------------
do
  local t = Setup({ noWorkshop = true })
  local wire = WireFrames(t)
  t.Load({ "Lab.lua", "Runner.lua", "Report.lua" })
  local TL = t.TL
  local RN = TL.Runner
  wire(RN)
  TL.Category{ id = "s", label = "S" }
  local ran = { a = 0, b = 0, c = 0 }
  TL.Case{ id = "a", cat = "s", class = "pure", run = function(tt) for _ = 1, 50 do ran.a = ran.a + 1; t.Advance(0.003); tt:Yield() end end }
  TL.Case{ id = "b", cat = "s", class = "pure", run = function() ran.b = ran.b + 1 end }
  TL.Case{ id = "c", cat = "s", class = "pure", run = function() ran.c = ran.c + 1 end }
  local done
  Check(RN.Start(TL.Select(), { cats = { "s" }, clock = t.Now, onDone = function(s) done = s end }))
  local fr = RN.frameForTests()
  Check(fr.scripts.OnUpdate and fr.events.PLAYER_REGEN_DISABLED, "while running: the OnUpdate and the combat event exist")
  fr.scripts.OnUpdate(fr, 0.016)
  Check(RN.Active() and ran.a > 0 and ran.a < 50, "one frame ran part of case a (" .. ran.a .. ")")
  local at = ran.a
  Check(RN.Stop("user"), "Stop is accepted")
  Check(not RN.Active() and done, "the run ended at once")
  Same(done.ended, "user")
  Same(done.results[1].status, "stopped"); Check(done.results[1].detail:find("not resumed", 1, true), "a: " .. tostring(done.results[1].detail))
  Same(done.results[2].status, "stopped"); Same(done.results[3].status, "stopped")
  Check(done.results[2].detail:find("before it started", 1, true))
  Same(done.counts.stopped, 3)
  Check(not fr.scripts.OnUpdate, "no OnUpdate is left"); Check(not fr.events.PLAYER_REGEN_DISABLED, "and the combat event is released")
  Same(ran.a, at, "case a was not resumed"); Same(ran.b, 0, "case b never ran"); Same(ran.c, 0, "case c never ran")
  Check(not RN.Stop("user"), "Stop on an idle runner says so")
  local text = TL.Report.Build(done)
  Check(text:find("ended: user", 1, true)); Check(text:find("not run", 1, true), "never-started cases are labelled not run")

  -- Stop called from inside a step takes effect when that step returns, and no later case starts
  ran = { a = 0, b = 0, c = 0 }
  done = nil
  TL.cases.b.run = function() ran.b = ran.b + 1; RN.Stop("user") end
  Check(RN.Start(TL.Select(), { cats = { "s" }, clock = t.Now, onDone = function(s) done = s end }))
  TL.cases.a.run = function() ran.a = ran.a + 1 end
  Drive(RN)
  Same(ran.a, 1); Same(ran.b, 1); Same(ran.c, 0, "case c was not started")
  Same(done.results[1].status, "pass"); Same(done.results[2].status, "pass", "the step that asked to stop finished, so it keeps its result")
  Same(done.results[3].status, "stopped"); Same(done.ended, "user")
end

---------------------------------------------------------------------------
-- 4b. t:Wait: a pause across frames that schedules nothing meanwhile; Stop and the budget still apply to it
---------------------------------------------------------------------------
do
  local t = Setup({ noWorkshop = true })
  local wire = WireFrames(t)
  t.Load({ "Lab.lua", "Runner.lua", "Report.lua" })
  local TL = t.TL
  local RN = TL.Runner
  wire(RN)
  TL.Category{ id = "s", label = "S" }
  local resumes, measured = 0, nil
  TL.Case{ id = "waiter", cat = "s", class = "pure", budget = 10, run = function(tt)
    resumes = resumes + 1
    local a = RN.Now()
    tt:Wait(1)
    resumes = resumes + 1
    measured = RN.Now() - a
    tt:Check(true)
  end }
  TL.Case{ id = "after", cat = "s", class = "pure", run = function(tt) tt:Check(true) end }
  local done
  Check(RN.Start(TL.Select(), { clock = t.Clock, onDone = function(s) done = s end }))
  local frames = Drive(RN, 500, 0.016, t)
  Same(resumes, 2, "the case was resumed twice: before and after the pause, never in between")
  Check(measured >= 1 and measured < 1.05, "the pause lasted about a second of the clock (" .. tostring(measured) .. ")")
  Check(frames >= 62 and frames <= 66, "spread over frames at 16 ms (" .. frames .. ")")
  Same(done.counts.pass, 2); Same(done.overrunCount, 0, "waiting is not work")
  -- Stop during the pause: the case is not resumed
  resumes = 0
  done = nil
  Check(RN.Start(TL.Select(), { clock = t.Clock, onDone = function(s) done = s end }))
  local fr = RN.frameForTests()
  for _ = 1, 5 do t.Advance(0.016); fr.scripts.OnUpdate(fr, 0.016) end
  Same(resumes, 1, "it is waiting")
  RN.Stop("user")
  Same(resumes, 1, "and was not resumed by Stop"); Same(done.results[1].status, "stopped"); Same(done.results[2].status, "stopped")
  -- a pause longer than the budget: abandoned while waiting, the next case runs
  TL.cases.waiter.budget = 0.5
  resumes, done = 0, nil
  Check(RN.Start(TL.Select(), { clock = t.Clock, onDone = function(s) done = s end }))
  Drive(RN, 500, 0.016, t)
  Same(done.results[1].status, "timeout"); Check(done.results[1].detail:find("not resumed", 1, true))
  Same(done.results[2].status, "pass"); Same(resumes, 1, "never resumed after the budget was spent")
end

---------------------------------------------------------------------------
-- 5. Timeouts, late finishes, the run cap, errors, skips, failures, the Workshop being unavailable
---------------------------------------------------------------------------
do
  local t = Setup({ noWorkshop = true })
  local wire = WireFrames(t)
  t.Load({ "Lab.lua", "Runner.lua", "Report.lua" })
  local TL = t.TL
  local RN = TL.Runner
  wire(RN)
  TL.Category{ id = "s", label = "S" }
  local forever = 0
  TL.Case{ id = "forever", cat = "s", class = "pure", budget = 0.5, run = function(tt) while true do forever = forever + 1; t.Advance(0.1); tt:Yield() end end }
  TL.Case{ id = "late", cat = "s", class = "pure", budget = 0.5, run = function(tt) t.Advance(2); tt:Check(true) end }
  TL.Case{ id = "boom", cat = "s", class = "pure", run = function() error("kaput") end }
  TL.Case{ id = "skipper", cat = "s", class = "pure", run = function(tt) tt:Skip("not today"); error("not reached") end }
  TL.Case{ id = "wrong", cat = "s", class = "pure", run = function(tt) tt:Same(3, 2, "the answer"); tt:Check(false, "second") end }
  TL.Case{ id = "needy", cat = "s", class = "pure", needs = { "workshop" }, run = function() error("must not run") end }
  TL.Case{ id = "last", cat = "s", class = "pure", run = function(tt) tt:Fact("a.b c", "v|w"); tt:Check(true) end }
  local done
  Check(RN.Start(TL.Select(), { cats = { "s" }, clock = t.Now, onDone = function(s) done = s end }))
  Drive(RN)
  local by = {}
  for _, r in ipairs(done.results) do by[r.id] = r end
  Same(done.ended, "complete", "an erroring case does not stop the run")
  Same(by.forever.status, "timeout"); Check(by.forever.detail:find("abandoned at a yield point", 1, true) and by.forever.detail:find("not resumed", 1, true), by.forever.detail)
  local n = forever
  Check(n >= 5 and n <= 7, "it was resumed only until its 0.5 s were spent (" .. n .. " steps)")
  Same(by.late.status, "pass", "a step that overran its budget and finished keeps its result")
  Check(by.late.detail:find("late:", 1, true) and by.late.detail:find("could not be interrupted", 1, true), by.late.detail)
  Same(by.boom.status, "error"); Check(by.boom.detail:find("kaput", 1, true))
  Same(by.skipper.status, "skipped"); Same(by.skipper.detail, "not today")
  Same(by.wrong.status, "fail"); Check(by.wrong.detail:find("the answer: expected 2, got 3", 1, true), by.wrong.detail)
  Check(by.wrong.detail:find("second", 1, true), "every failure is listed")
  Same(by.needy.status, "skipped", "no launcher, no Workshop"); Check(by.needy.detail:find("launcher", 1, true), by.needy.detail)
  Same(by.last.status, "pass")
  Same(by.last.facts[1][1], "a.b_c", "fact keys are cleaned"); Same(by.last.facts[1][2], "v w", "and values")
  Same(done.counts.timeout, 1)

  -- the run cap
  TL.cases.forever.budget = 60
  done = nil
  Check(RN.Start({ TL.cases.forever, TL.cases.last }, { cats = { "s" }, clock = t.Now, cap = 1, onDone = function(s) done = s end }))
  Drive(RN)
  Same(done.ended, "cap"); Same(done.results[1].status, "stopped"); Same(done.results[2].status, "stopped")
  Check(done.results[2].detail:find("time cap", 1, true), done.results[2].detail)
  Check(not RN.Snapshot().updating)

  -- a launcher that refuses (combat) gives the case's skip reason; a launcher that loads gives the Workshop
  t.R.WorkshopLauncher = { Loaded = function() return false end, Load = function() return false, "COMBAT" end, Explain = function(code) return "couldn't open the Workshop: " .. code end }
  done = nil
  Check(RN.Start({ TL.cases.needy }, { cats = { "s" }, clock = t.Now, onDone = function(s) done = s end }))
  Drive(RN)
  Same(done.results[1].status, "skipped"); Check(done.results[1].detail:find("COMBAT", 1, true), done.results[1].detail)

  -- a run that is already going, an empty list
  Check(RN.Start({ TL.cases.last }, { clock = t.Now }))
  local ok, why = RN.Start({ TL.cases.last }, { clock = t.Now })
  Check(ok == false and why == "running", "one run at a time")
  RN.Stop("user")
  ok, why = RN.Start({}, {})
  Check(ok == false and why == "empty")
end

---------------------------------------------------------------------------
-- 6. Combat: refused to start, stops a run (by the event and by the check each frame), and the event is only listened to during a run
---------------------------------------------------------------------------
do
  local t = Setup({ noWorkshop = true })
  local wire = WireFrames(t)
  t.Load({ "Lab.lua", "Runner.lua", "Report.lua" })
  local TL = t.TL
  local RN = TL.Runner
  local made = wire(RN)
  TL.Category{ id = "s", label = "S" }
  local steps = 0
  TL.Case{ id = "slow", cat = "s", class = "pure", run = function(tt) while true do steps = steps + 1; t.Advance(0.01); tt:Yield() end end }
  TL.Case{ id = "next", cat = "s", class = "pure", run = function(tt) tt:Check(true) end }
  t.c.COMBAT = true
  local ok, why = RN.Start(TL.Select(), { clock = t.Now })
  Check(ok == false and why == "combat", "refused in combat")
  Check(#made == 0 or not (RN.frameForTests() and RN.frameForTests().events.PLAYER_REGEN_DISABLED), "nothing is listening after a refusal")
  Check(not RN.Active())
  t.c.COMBAT = false

  local done
  Check(RN.Start(TL.Select(), { clock = t.Now, onDone = function(s) done = s end }))
  local fr = RN.frameForTests()
  fr.scripts.OnUpdate(fr, 0.016)
  local at = steps
  t.c.COMBAT = true
  fr.scripts.OnEvent(fr, "PLAYER_REGEN_DISABLED")
  Same(done.ended, "combat", "the event stops the run")
  Same(done.results[1].status, "stopped"); Same(done.results[2].status, "stopped")
  Check(done.results[1].detail:find("combat started", 1, true), done.results[1].detail)
  Same(steps, at, "no further step")
  Check(not fr.scripts.OnUpdate and not fr.events.PLAYER_REGEN_DISABLED)
  t.c.COMBAT = false

  done = nil
  Check(RN.Start(TL.Select(), { clock = t.Now, onDone = function(s) done = s end }))
  fr.scripts.OnUpdate(fr, 0.016)
  t.c.COMBAT = true
  fr.scripts.OnUpdate(fr, 0.016)   -- the check each frame stops it even without the event
  Same(done.ended, "combat"); Check(not RN.Active())
end

---------------------------------------------------------------------------
-- 7. A read-only case that changes saved data fails (the fingerprint); the Lab's own cases leave everything as it was
---------------------------------------------------------------------------
do
  local db = { modules = {}, workshop = { v = 1 } }
  local t = Setup({ TwichUIDB = db, TwichUIWorkshopDB = { v = 1, markets = {} } })
  local wire = WireFrames(t)
  t.Load({ "Lab.lua", "Runner.lua", "Report.lua" })
  local TL = t.TL
  local RN = TL.Runner
  wire(RN)
  TL.Category{ id = "s", label = "S" }
  TL.Case{ id = "vandal", cat = "s", class = "readonly", run = function(tt) t.c.TwichUIDB.extra = true; tt:Check(true) end }
  TL.Case{ id = "market", cat = "s", class = "readonly", run = function(tt) t.c.TwichUIWorkshopDB.markets.k = { at = 1, n = 1 }; tt:Check(true) end }
  TL.Case{ id = "reader", cat = "s", class = "readonly", run = function(tt) tt:Check(t.c.TwichUIDB ~= nil) end }
  local done
  Check(RN.Start(TL.Select(), { clock = t.Now, onDone = function(s) done = s end }))
  Drive(RN)
  Same(done.results[1].status, "fail"); Check(done.results[1].detail:find("saved data changed", 1, true), done.results[1].detail)
  Same(done.results[2].status, "fail", "a new market is noticed too")
  Same(done.results[3].status, "pass")
  Check(TL.Fingerprint():find("TwichUIDiagnosticsDB=none", 1, true), "an absent root is fingerprinted as absent")
end

---------------------------------------------------------------------------
-- 8. The report: fixed header, a line per case with its label, facts, redaction; the whole registered set, client cases included
---------------------------------------------------------------------------
do
  local t = Setup()
  local wire = WireFrames(t)
  t.Load(LabFiles())
  local TL = t.TL
  local RN = TL.Runner
  wire(RN)
  t.c.C_AddOns.GetAddOnMetadata = function(name, field) if field == "Version" then return name == "TwichUI_Workshop" and "1.2.3" or "9.9.9" end end
  local done
  Check(RN.Start(TL.Select({ core = true, client = true }), { cats = { "core", "client" }, clock = t.Clock, onDone = function(s) done = s end }))
  local frames = Drive(RN, 500, 0.016, t)
  Check(frames >= 120, "the 2 s pause probe took its frames (" .. frames .. ")")
  local all = {}
  for _, r in ipairs(done.results) do if r.status ~= "pass" then all[#all + 1] = r.id .. " " .. r.status .. " " .. tostring(r.detail) end end
  Same(table.concat(all, "\n"), "", "every registered case passes offline (core and client)")
  local text = TL.Report.Build(done)
  local lines = {}
  for line in (text .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = line end
  Same(lines[1], "TWICHUI-TESTLAB REPORT schema 1")
  Check(lines[2]:find("^client 1%.60%.1 build 70009 interface 16001 | TwichUI 9.9.9 | Workshop 1%.2%.3 | TestLab 0%.1%.0%-dev$"), lines[2])
  Check(lines[3]:find("^run: core,client | %d+ cases: %d+ pass, 0 fail, 0 skipped, 0 error, 0 timeout, 0 stopped | %d+%.%d%d s | slices %d+, worst %d+%.%d ms, worst frame %d+ ms, overruns 0 | ended: complete$"), lines[3])
  Check(lines[4]:find("^clock: GetTimePreciseSec | slice 5 ms | cooperative"), lines[4])
  Check(lines[5]:find("^labels: client = observed in this game client | synthetic ="), lines[5])
  local n = #done.results
  local noteLines = 0
  for _, r in ipairs(done.results) do noteLines = noteLines + #(r.notes or {}) end
  Same(#lines, 5 + n + noteLines + 2, "five header lines, case evidence, frame context and facts")
  Check(lines[6 + n + noteLines]:find("^worst frame context:"), lines[6 + n + noteLines])
  Check(lines[6]:find("^PASS    price%.unit%.round%-up  synthetic %d+%.%d ms$"), lines[6])
  local client = 0
  for i = 6, 5 + n + noteLines do
    local l = lines[i]
    if not l:find("^        ") then   -- an evidence note is indented under its case
      Check(l:find("^PASS    [%w%.%-]+  %a+ +[%d%.]+ ms"), "line format: " .. l)
      if l:find("^PASS    client%.") then client = client + 1; Check(l:find(" client "), "client cases are labelled client: " .. l) end
    end
  end
  Check(client >= 4, "the client cases are in the report (" .. client .. ")")
  Check(lines[#lines]:find("^facts: client%.api%.C_AddOnProfiler=nil client%.api%.EnumerateFrames=nil"), lines[#lines])
  Check(lines[#lines]:find("client.lua.div_zero_ok=true", 1, true) and lines[#lines]:find("client.clock.source=GetTimePreciseSec", 1, true), "facts are listed")
  Check(lines[#lines]:find("client.lua.yield_across_pcall=", 1, true))
  Check(#text < 30000, "within the size the roadmap sets")
  -- redaction: nothing of the mock's character or realm anywhere
  Check(not text:find("Zzchar", 1, true) and not text:find("Zzrealm", 1, true), "no character or realm name")
  -- text from a case is cleaned: links, colour codes, control characters, bars, length
  local Clean = TL.Report.Clean
  Same(Clean("saw |cff0070dd|Hitem:19019::::::::60|h[Thunderfury]|h|r now"), "saw [link] now")
  Same(Clean("a\nb\tc|d"), "a b c/d")
  Same(#Clean(("x"):rep(1000)), 243, "cut to 240 and marked")
  -- a failing case shows its expected and actual values in the report
  local fake = { results = { { id = "x.y", status = "fail", label = "synthetic", detail = "expected 1, got 2", ms = 0.5, facts = {} } }, counts = { pass = 0, fail = 1, skipped = 0, error = 0, timeout = 0, stopped = 0 },
    cats = { "core" }, seconds = 0.01, slices = 1, worstSlice = 0.001, worstFrame = 0.016, overruns = {}, overrunCount = 0, ended = "complete", clock = "GetTime", slice = 0.005 }
  Check(TL.Report.Build(fake):find("FAIL    x.y  synthetic 0.5 ms  expected 1, got 2", 1, true))
end

---------------------------------------------------------------------------
-- 9. /tuilab opens the Developer Lab; a run makes a report and a failures excerpt; combat refuses one
---------------------------------------------------------------------------
do
  local db = { modules = {}, workshop = { v = 1 } }
  local before = DeepCopy(db)
  local t = Setup({ TwichUIDB = db })
  local wire = WireFrames(t)
  t.c.SlashCmdList = t.c.SlashCmdList or {}
  t.Load(LabFiles())
  local TL = t.TL
  local RN = TL.Runner
  wire(RN)
  Check(t.c.SlashCmdList.TWICHUILAB and t.c.SLASH_TWICHUILAB1 == "/tuilab", "/tuilab is registered")
  local opened = 0
  t.R.OpenDeveloperLab = function(arg) Same(arg, ""); opened = opened + 1; return true end
  t.c.SlashCmdList.TWICHUILAB("")
  Same(opened, 1, "bare /tuilab opens the Developer Lab")
  Check(not RN.Active(), "nothing runs by itself")
  local done
  Check(RN.Start(TL.Select({ core = true, client = true }), { cats = { "core", "client" }, onDone = function(sum) done = sum end }))
  Drive(RN, 500, 0.016, t)
  Check(TL.Report.Build(done):find("^TWICHUI%-TESTLAB REPORT schema 1"), "the report the Lab copies")
  local _, failures = TL.Report.BuildFailures(done)
  Same(failures, 0, "nothing to copy as failures")
  t.c.COMBAT = true
  local ok, why = RN.Start(TL.Select({ core = true }), { cats = { "core" } })
  Check(not ok and why == "combat", "refused in combat")
  t.c.COMBAT = false
  Same(t.timers(), 0, "the Lab created no timer")
  Check(DeepSame(db, before), "TwichUIDB is unchanged by loading and running")
end

---------------------------------------------------------------------------
do
  local t = Setup()
  t.Load({ "Lab.lua", "Report.lua", "Live.lua" })
  local c, live = t.c, t.TL.Live
  c.time = function() return 1760000000 end
  local before = DeepCopy(c.TwichUIDB)
  local text = "TWICHUI-TESTLAB REPORT schema 1\nDéjà vu\n"
  local hex = text:gsub(".", function(char) return ("%02x"):format(char:byte()) end)
  c.TwichUITestLabEvidenceDB = { schema = 1, suite = "adventure", finishedAt = 1759999999, reportHex = hex }
  live.Export({ cats = { "tracker-designer" } }, text)
  local record = c.TwichUITestLabEvidenceDB
  Same(record.schema, 2)
  Same(record.reports[1].finishedAt, 1760000000)
  Same(record.reports[1].suite, "tracker-designer")
  Same((record.reports[1].reportHex:gsub("..", function(pair) return string.char(tonumber(pair, 16)) end)), text)
  Same(record.reports[2].suite, "adventure", "legacy Adventure report survives the designer export")
  Same(record.reports[2].finishedAt, 1759999999)
  live.Export({ cats = { "adventure" } }, text)
  record = c.TwichUITestLabEvidenceDB
  Same(record.reports[1].suite, "adventure", "a newer report replaces only the same suite")
  Same(record.reports[1].finishedAt, 1760000000)
  Same(record.reports[2].suite, "tracker-designer")
  Same(#record.reports, 2)
  for _, suite in ipairs({ "tracker", "core", "workshop" }) do live.Export({ cats = { suite } }, text) end
  record = c.TwichUITestLabEvidenceDB
  Same(#record.reports, 4, "oldest distinct suite ages out of the bounded history")
  Same(record.reports[4].suite, "adventure")
  live.Export({ cats = { "other" } }, ("a"):rep(t.TL.Report.MAX_BYTES + 1))
  Same(c.TwichUITestLabEvidenceDB, record, "oversize evidence keeps the last valid record")
  local future = { schema = 3 }
  c.TwichUITestLabEvidenceDB = future
  live.Export({ cats = { "adventure" } }, text)
  Same(c.TwichUITestLabEvidenceDB, future, "an older Lab preserves newer scratch data")
  Check(DeepSame(c.TwichUIDB, before), "scratch export leaves the player's saved settings alone")
end

---------------------------------------------------------------------------
-- Drive the actual shared screenshot and report paths. Only the client timer,
-- acknowledgement and reload are stand-ins.
do
  local t = Setup({ noWorkshop = true })
  local wire = WireFrames(t)
  local c = t.c
  c.SlashCmdList = {}
  t.Load({ "Lab.lua", "Runner.lua", "Report.lua", "Live.lua" })
  local TL, live, runner = t.TL, t.TL.Live, t.TL.Runner
  local frames = wire(runner)
  local mode, timer, combat, notified, reloads, message, second, dialog
  local interact = assert(loadfile(ROOT .. "modules/Interact.lua"))
  setfenv(interact, c); interact()
  c.StaticPopupDialogs = {}
  c.StaticPopup_Show = function(key)
    if mode == "no-dialog" then return nil end
    dialog = c.StaticPopupDialogs[key]
    return dialog
  end
  c.StaticPopup_Hide = function() dialog = nil end
  local command = c.SlashCmdList.TWICHUILAB
  t.R.Print = function(_, msg) message = msg end
  c.InCombatLockdown = function() return combat end
  c.time = function() return 1760000000 + math.floor(t.Now()) end
  local function Fire(event, ...)
    for _, f in ipairs(frames) do if f.events[event] then f.scripts.OnEvent(f, event, ...) end end
  end
  c.C_Timer.NewTimer = function(_, fn)
    Check(notified and not runner.Active() and c.TwichUITestLabEvidenceDB.reports[1].reportHex, "reload timers follow cleanup, export and listener")
    timer = { fire = fn, Cancel = function(self) self.cancelled = true end }
    return timer
  end
  c.ReloadUI = function()
    Check(not combat and not runner.Active(), "safe reload")
    for _, f in ipairs(frames) do
      Check(not f.events.SCREENSHOT_SUCCEEDED and not f.events.SCREENSHOT_FAILED, "capture listeners removed before reload")
    end
    if mode == "delayed" then Fire("PLAYER_LOGOUT")
    elseif mode == "blocked-reload" then Fire("ADDON_ACTION_BLOCKED", "TwichUI_TestLab") end
    reloads = reloads + 1
  end
  c.Screenshot = function()
    Check(not timer, "cannot reload while waiting for the client")
    if mode == "delayed" and second then second = "waiting"; return end
    if mode ~= "timeout" then Fire(mode == "failed" and "SCREENSHOT_FAILED" or "SCREENSHOT_SUCCEEDED") end
  end
  TL.Category{ id = "native-save", label = "Screenshot completion" }
  TL.Case{ id = "native-save.capture", cat = "native-save", class = "owned", run = function(ctx)
    if mode == "setup-error" then error("font string requires text") end
    ctx:Fact("capture.expected", (mode == "missing" or mode == "delayed") and 2 or 1)
    live.Capture(ctx, 1, "native", nil, function() return true end)
    if mode == "delayed" then
      second = true
      live.Capture(ctx, 2, "final", nil, function() return true end)
    end
    if mode == "clipped" then ctx:Check(false, "reputation panel rows fit their columns") end
    if mode ~= "incomplete" then live.Diagnostics(ctx) end
  end }
  local function Begin()
    Check(live.Begin("DESIGN"))
    live.listener = function()
      notified = true
      if mode == "listener" then error("history did not save") end
    end
    Check(runner.Start(TL.Select({ ["native-save"] = true }), { clock = t.Now, cats = {"native-save"}, onDone = function(sum)
      local run = live.End()
      run.cleanupFailed = mode == "cleanup"
      live.Finish(sum, run)
    end }))
  end
  TL.DesignStudio = { Capture = Begin }
  local function Sweep(reason)
    mode, timer, combat, notified, reloads, message = reason, nil, false, false, 0, nil
    if reason == "internal" then Begin() else command("design capture") end
    if reason == "combat" then Fire("PLAYER_REGEN_DISABLED") end
    if reason == "cancel-active" then command("autoreload cancel") end
    if reason == "delayed" then
      local frame = runner.frameForTests()
      for _ = 1, 100 do
        if second == "waiting" then break end
        t.Advance(.03)
        frame.scripts.OnUpdate(frame, .03)
      end
      Check(second == "waiting" and runner.Active() and not timer and not notified, "last screenshot still awaiting acknowledgement")
      Fire("SCREENSHOT_SUCCEEDED")
    end
    Drive(runner, 500, .03, t)
    Check(not runner.callbackError, runner.callbackError)
  end
  Sweep("delayed")
  Check(timer and message:find("3"), "default countdown armed")
  for i = 1, 3 do Same(reloads, 0); timer.fire() end
  timer.fire()
  Same(reloads, 0, "a timer cannot authorize ReloadUI on Forever")
  Check(dialog and dialog.button1 == "Reload UI", "one-click reload offered by default")
  dialog.OnAccept(); dialog.OnAccept()
  Same(reloads, 1, "stale callbacks cannot repeat a reload")
  local function ReportText()
    return (c.TwichUITestLabEvidenceDB.reports[1].reportHex:gsub("..", function(pair)
      return string.char(tonumber(pair, 16))
    end))
  end
  Check(ReportText():find("capture-finalized: complete", 1, true))
  Check(ReportText():find("reload-receipt: logout-during-confirmed-call", 1, true))
  for _, reason in ipairs({"blocked-reload", "no-reload", "async-logout"}) do
    Sweep(reason)
    for i = 1, 3 do timer.fire() end
    dialog.OnAccept()
    if reason == "no-reload" then
      timer.fire()
      Fire("PLAYER_LOGOUT")
      Check(ReportText():find("reload-receipt: client-stayed-running", 1, true))
    elseif reason == "async-logout" then
      Fire("PLAYER_LOGOUT")
      Check(ReportText():find("reload-receipt: logout-after-confirmed-call", 1, true))
    else
      Fire("PLAYER_LOGOUT")
      Check(ReportText():find("reload-receipt: client-blocked", 1, true))
    end
  end
  for _, reason in ipairs({"cancel", "combat", "changed", "decline", "no-dialog", "lockdown"}) do
    dialog = nil
    Sweep(reason == "no-dialog" and reason or "pass")
    for i = 1, 3 do timer.fire() end
    local prompt = dialog
    if reason == "no-dialog" then Check(not prompt)
    else
      Check(prompt)
      if reason == "combat" then Fire("PLAYER_REGEN_DISABLED"); Check(not dialog)
      elseif reason == "cancel" then command("autoreload cancel"); Check(not dialog)
      elseif reason == "changed" then c.TwichUITestLabEvidenceDB = {}
      elseif reason == "decline" then prompt.OnCancel()
      elseif reason == "lockdown" then combat = true end
      prompt.OnAccept(); combat = false; prompt.OnAccept()
    end
    Check(reloads == 0 and message:find("/reload"), "safe manual fallback at confirmation on " .. reason)
  end
  for _, reason in ipairs({"internal", "failed", "missing", "incomplete", "timeout", "combat", "cleanup", "listener", "cancel-active"}) do
    Sweep(reason)
    Check(not timer and reloads == 0, "no countdown for " .. reason)
  end
  Sweep("setup-error")
  Check(not timer and reloads == 0 and message:find("font string requires text", 1, true),
    "a case error before the first request appears in chat")
  Check(ReportText():find("capture-finalized: pending", 1, true))
  Sweep("clipped")
  Check(not timer and reloads == 0 and message:find("reputation panel rows fit their columns", 1, true),
    "a native check failure names the failed check without a reload prompt")
  Check(ReportText():find("capture-finalized: pending", 1, true))
  command("autoreload off"); Sweep("pass"); Check(not timer and message:find("/reload"))
  command("autoreload on")
  for _, reason in ipairs({"combat", "cancel", "changed", "edited", "lockdown", "leaving", "recording"}) do
    Sweep("pass")
    local stale = timer
    if reason == "combat" then Fire("PLAYER_REGEN_DISABLED")
    elseif reason == "leaving" then Fire("PLAYER_LEAVING_WORLD")
    elseif reason == "cancel" then command("autoreload cancel")
    elseif reason == "changed" then c.TwichUITestLabEvidenceDB = {}
    elseif reason == "edited" then c.TwichUITestLabEvidenceDB.reports[1].reportHex = ""
    elseif reason == "recording" then t.R.DiagnosticsKit = { State = function() return "finishing" end }
    else combat = true end
    stale.fire(); combat = false; stale.fire()
    Check(stale.cancelled and reloads == 0 and message:find("/reload"), "permanent cancellation on " .. reason)
  end
  t.R.DiagnosticsKit = nil
  local build = TL.Report.Build
  TL.Report.Build = function() return "incomplete" end
  Sweep("pass"); Check(not timer and message:find("/reload"), "incomplete report")
  TL.Report.Build = build
  local bytes = TL.Report.MAX_BYTES
  TL.Report.MAX_BYTES = 200
  Sweep("pass"); Check(not timer, "truncated report cannot reload")
  TL.Report.MAX_BYTES = bytes
  c.TwichUITestLabEvidenceDB = { schema = 99 }
  Sweep("pass"); Check(not timer and c.TwichUITestLabEvidenceDB.schema == 99, "refused export cannot reload")
end

-- Native capture settling must span actual runner frames, including a changed
-- layout and a bounded timeout that still preserves diagnostic evidence.
---------------------------------------------------------------------------
do
  local t = Setup({ noWorkshop = true })
  local wire = WireFrames(t)
  t.Load({ "Lab.lua", "Runner.lua", "Live.lua" })
  local TL, RN, live = t.TL, t.TL.Runner, t.TL.Live
  local made = wire(RN)
  local shots, sampled, settled = {}, {}, nil
  t.c.time = function() return 1760000000 + math.floor(t.Now()) end
  t.c.Screenshot = function()
    shots[#shots + 1] = t.Now()
    for _, f in ipairs(made) do
      if f.events.SCREENSHOT_SUCCEEDED then f.scripts.OnEvent(f, "SCREENSHOT_SUCCEEDED") end
    end
  end
  Check(live.Begin("DESIGN"))
  TL.Category{ id = "native-settle", label = "Native settle test" }
  TL.Case{ id = "native-settle.capture", cat = "native-settle", class = "owned", budget = 5, run = function(ctx)
    local started = RN.Now()
    local sampledBeforeReady = false
    local ok, metrics = live.Settle(ctx, {
      seconds = .10, frames = 3, timeout = 1,
      signature = function()
        if RN.Now() - started < .08 then sampledBeforeReady = true end
        return RN.Now() - started < .16 and "old" or "new"
      end,
      ready = function() if RN.Now() - started < .08 then return false, "feature calculating" end; return true end,
    })
    settled = metrics
    Check(ok and metrics.changes >= 2 and metrics.stableFrames >= 3 and metrics.elapsed >= .26,
      "readiness and a changing signature reset the actual-frame settle interval")
    Check(not sampledBeforeReady and metrics.readinessChanges == 1 and metrics.signatureChanges == 1 and metrics.samples > 3,
      "busy feature readiness suppresses redundant visual samples and reports the separate changes")
    local before = RN.Now()
    live.Capture(ctx, 1, "stable", nil, function() return true end, true,
      function() sampled[1] = RN.Now() end, "p01", { seconds = .10, frames = 3, report = true })
    Check(shots[1] >= before + .10 and sampled[1] == shots[1], "diagnostics immediately precede the settled capture")
    live.Capture(ctx, 2, "timeout", nil, function() return true end, true,
      function() sampled[2] = RN.Now() end, "p02", { seconds = .10, timeout = .2, ready = function() return false end, report = true })
    Check(shots[2] - shots[1] >= 1.25 and sampled[2] == shots[2], "timeout evidence remains paired and uniquely timed")
    local closed, closedMetrics = live.Settle(ctx, {visible = function() return false end})
    Check(not closed and closedMetrics.status == "closed" and closedMetrics.frames == 0, "closed windows stop settling immediately")
  end }
  Check(RN.Start(TL.Select({ ["native-settle"] = true }), { clock = t.Now, onDone = function() live.End() end }))
  Drive(RN, 180, .02, t)
  Same(#shots, 2)
  Check(settled and settled.status == "stable")
  Same(RN.last.counts.fail, 1, "unready state is explicitly failed even with a screenshot")
  local facts = {}
  for _, fact in ipairs(RN.last.results[1].facts) do facts[fact[1]] = fact[2] end
  Check(facts["p01.settle"]:find("^stable,") and facts["p02.settle"]:find("^timeout,"))
  Check(facts["p02.settle.changes"]:find("feature busy", 1, true), "timeout reports remaining readiness dependency")
  Check(facts["p02.state.unsettled"] and not facts["p02.state.changed"], "a timeout cannot report a change after an unobserved settled state")
  Same(facts["capture.pose.01"], "stable"); Same(facts["capture.pose.02"], "timeout")
  Check(not RN.Snapshot().updating and not RN.Snapshot().listening and t.timers() == 0,
    "settle creates no persistent timers or updates")
  for _, f in ipairs(made) do Check(not f.events.SCREENSHOT_SUCCEEDED, "capture observer stopped") end
end

do
  local t=Setup({noWorkshop=true})
  t.Load({"Lab.lua"})
  local TL,c=t.TL,t.c
  local frame=c.CreateFrame("Frame",nil,c.UIParent); frame:SetSize(1000,700)
  frame.GetRect=function() return 50,50,1000,700 end
  local context="auctioneer"
  TL.Runner={Active=function() return false end}
  c.TwichUI.Workshop={AuctionUI={Context=function() return context end,IsShown=function() return false end}}
  t.Load({"Modernization.lua"})
  local plan=TL.Modernization.AuctionPlan({{key="weapon",name="Weapons",filters={{classID=2}},children={}}})
  Same(#plan,13)
  Check(plan[1].spec.variant and plan[1].spec.sort=="Price")
  Same(plan[2].spec.sort,"PriceDesc");Check(plan[2].spec.inspect and plan[2].spec.hover)
  Check(plan[3].spec.contextLists and plan[4].spec.chartLoading and plan[5].spec.dropdown)
  Check(plan[6].studio=="category-dropdown","same production adapter in Studio")
  Check(plan[7].lists,"actual list toolbar and context menu")
  Check(plan[8].sell=="empty" and plan[10].modal and plan[10].tooltip)
  Check(plan[11].owned=="real" and plan[12].menu and plan[13].owned=="sold")
  Check(not TL.Modernization.Start("auction","candidate"),"integrated auctioneer is never mutated by offline visual review")
  context="preview";Check(not TL.Modernization.Start("auction","candidate"))
  t.Load({"MigrationReview.lua"})
  local seen={}
  for _,pose in ipairs(TL.MigrationReview.Plan()) do
      local key=pose.category..":"..pose.id
      Check(not seen[key] and type(pose.open)=="function","unique executable categorized review pose")
      seen[key]=true
  end
  Check(seen["windows:magic-inventory"] and seen["settings:rule-builder"] and seen["workshop:advisor"] and seen["adventure:journal-map"] and seen["gameplay:active-dungeon-tracker"])
  Check(seen["windows:group-finder-populated"] and seen["windows:group-finder-dungeons-dropdown"] and seen["windows:group-finder-focused-search"], "consolidated review covers the full scratch Group Finder and its controls")
  local stabilization=TL.MigrationReview.StabilizationPlan()
  Same(#stabilization,12,"focused stabilization captures 12 poses only")
  local expected={"rule-builder-tooltip","journal-overview","group-finder-populated","group-finder-dungeons-dropdown",
    "group-finder-focused-search","journey-chronicle","magic-inventory","overview","opps","craft","shop","advisor"}
  for i,pose in ipairs(stabilization) do Same(pose.id,expected[i],"specific stabilization pose") end
  Check(stabilization[1].guided and not stabilization[2].guided,"only the tooltip requires guided pointer input")
  TL.Live={Begin=function() return true end,End=function() end}
  TL.Window={Frame=function() return nil end}
  local selected,done
  TL.Runner.Start=function(cases,opts) selected=cases;done=opts.onDone;return true end
  Check(TL.MigrationReview.Start("stabilization"))
  Same(#selected,13,"focused command executes the 12 poses and suite diagnostics")
  Same(selected[1].class,"guided")
  Same(selected[13].id,"migration-review.diagnostics")
  local now,mode,shown=0,"advisor",false
  local win={IsShown=function() return shown end,Frame=function() return frame end,
    Mode=function() return mode end,SetMode=function(value) mode=value end,
    Show=function() shown=true end,Hide=function() shown=false end,Lists=function() return {} end,
    ReviewState=function()
      return {mode=mode,ready=mode=="overview" and now>=2,readyWhy="opportunity calculation",
        renders=0,flushes=0,fillPending=false,scheduled=false,opportunitySettled=19,opportunityKnown=211,
        opportunityWaiting=192,opportunityPending=0,opportunityRunning=true,opportunityRefreshing=true,
        opportunityBatches=1,opportunityInvalidations=0,opportunityWorstBatch=1}
    end}
  c.TwichUI.WorkshopLauncher={Enabled=function() return true end,Load=function() return true end}
  c.TwichUI.Workshop.Window=win
  frame:Show()
  TL.Runner.Now=function() return now end
  TL.Live.Layout=function() return 0,1,1,{wall=0,work=0,peak=0} end
  TL.Live.Capture=function(ctx,_,_,_,_,_,verify,_,opts)
    Same(opts.timeout,5,"visual settling retains its existing timeout")
    ctx:Check(not opts.ready or opts.ready(),"production readiness at capture")
    verify()
  end
  local facts={}
  local context={failed=0,Wait=function(_,sec) now=now+sec end,
    Fact=function(_,key,value) facts[key]=value end,
    Check=function(self,pass) if not pass then self.failed=self.failed+1 end end}
  selected[8].run(context)
  Check(now>=2 and now<3,"capture preflight waits only until production readiness")
  Same(context.failed,0)
  Same(facts["p01.workshop.data"],"settled")
  local start=now
  selected[9].run(context)
  Check(now-start>=45 and now-start<45.3,"unresolved opportunity work has a bounded preflight wait")
  Check(context.failed>0 and facts["p02.workshop.data"]=="provisional: opportunity calculation","timed out data remains provisional and fails")
  local offset,inventoryShown=4,false
  local scroll={GetVerticalScroll=function() return offset end,GetVerticalScrollRange=function() return 100 end,
    SetVerticalScroll=function(_,value) offset=value end,GetBottom=function() return 10 end,GetTop=function() return 510 end}
  frame.content={GetParent=function() return scroll end,GetBottom=function() return 10+offset-100 end}
  frame.stop=frame;frame.manage=frame;frame.again=frame
  c.TwichUIMagicInventory=frame
  c.TwichUI.MagicInventory={Window={IsShown=function() return inventoryShown end,Show=function() inventoryShown=true end,
    Hide=function() inventoryShown=false end}}
  local failures=context.failed
  selected[7].run(context)
  Same(facts["p03.inventory.scroll"],"100.0,100.0","capture observes the terminal native scroll offset")
  Same(context.failed,failures,"reachable content and footer geometry pass the capture checks")
  Check(not inventoryShown and offset==4,"read-only inventory scroll is restored after capture")
  done(nil)
  Check(not shown and mode=="advisor","the focused review restores the prior Workshop mode and closes its window")
  Check(TL.MigrationReview.Start("all"))
  Same(#selected,7,"existing full category sweep does not rerun the focused poses")
  done(nil)
  Check(TL.MigrationReview.Start("qualification"))
  Same(#selected,6,"qualification executes five unresolved poses and diagnostics")
  Same(selected[1].id,"migration-review.qualification-settings-rule-builder-tooltip")
  Same(selected[2].id,"migration-review.qualification-windows-journey-chronicle-default")
  Same(selected[3].id,"migration-review.qualification-workshop-opps")
  Same(selected[4].id,"migration-review.qualification-workshop-craft")
  Same(selected[5].id,"migration-review.qualification-workshop-shop-populated")
  local actual=Setup().R.Workshop
  local W=c.TwichUI.Workshop
  W.Materials,W.Shopping=actual.Materials,actual.Shopping
  local picks,ownerPlan,ownerNeeded={ [10]="vendor" },function() end,function() end
  W.Session={picks=picks,ShoppingPlan=ownerPlan,NeededFor=ownerNeeded}
  W.UI={Money=function(copper) return tostring(copper).."c" end}
  c.time=function() return 100 end
  local create=c.CreateFrame
  c.CreateFrame=function(...)
    local object=create(...);object.EnableMouseWheel=function() end;return object
  end
  local shopping={list={box=frame,rows={}},detail={scroll=scroll}}
  local function Font(text)
    return {GetText=function() return text end,IsVisible=function() return true end,IsTruncated=function() return false end,
        GetBottom=function() return 25 end,GetTop=function() return 50 end}
  end
  local ownerState=win.ReviewState
  win.ReviewState=function() local state=ownerState();state.ready=true;return state end
  win.Shop=function() return shopping end
  win.Lists=function() return {shop=shopping.list} end
  win.Render=function()
    local plan,ctx,engine=W.Session.ShoppingPlan()
    Check(engine=="ready" and ctx.summary.state=="short","fixture uses production material aggregation")
    Same(#plan.rows,2)
    Same(plan.totals.cash,13699571,"fixture copper total")
    shopping.list.data=plan.rows
    for i,row in ipairs(plan.rows) do
      shopping.list.rows[i]={data=row,IsVisible=function() return true end,spend={a=Font(W.UI.Money(row.cash))}}
    end
    shopping.detail.data=plan.rows[1]
    shopping.detail.cost=Font(W.UI.Money(plan.rows[1].cash))
    shopping.total=Font("Estimated spending: "..W.UI.Money(plan.totals.cash))
  end
  local failed=context.failed
  selected[5].run(context)
  Same(context.failed,failed,"populated Shopping fixture validates its renderer-facing data")
  Check(W.Session.picks==picks and W.Session.ShoppingPlan==ownerPlan and W.Session.NeededFor==ownerNeeded,"fixture restores read providers and picks")
  Check(not shown and mode=="advisor","fixture closes and restores prior Workshop mode")
  done(nil)
  Check(TL.MigrationReview.Start("tooltip"))
  Same(#selected,2,"missed guided tooltip can be recaptured independently")
  Same(selected[1].class,"guided")
  done(nil)
  Check(not TL.MigrationReview.Start("profile"),"profile capture requires the guide already open")
  c.TwichUI.ProfileRecoveryUI={IsShown=function() return true end,Frame=function() return frame end}
  Check(TL.MigrationReview.Start("profile"))
  Same(#selected,2,"profile capture is isolated from other migration poses")
  Same(selected[1].id,"migration-review.profile")
  Same(selected[2].id,"migration-review.diagnostics")
  done(nil)
  c.TwichUI.SettingsLauncher={Load=function() return true end}
  c.TwichUI.SettingsKit={described=true,NavOrder=function() return {{key="overview",group="home"},{key="healerWatch",group="combat"}} end}
  local begins=0
  TL.Live.Begin=function() begins=begins+1;return true end
  -- A released Settings companion can load successfully but have no review API.
  c.TwichUI.SettingsUI={IsShown=function() return false end}
  for _, group in ipairs({"settingscenter","settingsall","settingsreview","settingspolish"}) do
    Check(not TL.MigrationReview.Start(group),"mixed release/development companion is rejected: "..group)
  end
  Same(begins,0,"a mixed installation does not start the capture observer")
  local surface=c.CreateFrame("Frame",nil,c.UIParent)
  surface:SetSize(936,660);surface:Hide()
  surface.GetRect=function() return 20,20,936,660 end
  surface.GetEffectiveScale=function() return 1 end
  local privacy,route=false,"overview"
  local ui={VisualReviewProtocol=5,IsShown=function() return surface:IsShown() end,
    Selected=function() return route end,Open=function(page) route=page;surface:Show() end,
    Close=function() surface:Hide() end,Frame=function() return surface end,
    IsPageActive=function(page) return surface:IsShown() and route==page end,
    Navigate=function(page) route=page end,Layout=function() end,View=function() return {} end,
    Stats=function() return {described=2,drawn=1,searchIndex=false} end,
    ReviewPrivacy=function() return privacy end}
  c.TwichUI.SettingsUI=ui
  Check(not TL.MigrationReview.Start("settingsreview"),"an incomplete companion with the protocol marker is also rejected")
  Same(begins,0)
  ui.SetReviewPrivacy=function(on) privacy=on;return true end
  c.TwichUI.OpenSettings=function(_,page,_,timing)
    Check(privacy and timing.readOnly,"privacy is set before the first read-only page opens")
    ui.Open(page)
    return true
  end
  local captured=0
  TL.Live.Capture=function(_,_,_,_,visible,_,verify)
    Check(privacy and visible(),"the real capture path sees a visible, aliased settings surface")
    captured=captured+1;verify();return true
  end
  Check(TL.MigrationReview.Start("settingscenter"))
  Same(#selected,#TL.MigrationReview.SettingsCenterPlan()+1,"Settings Center capture is isolated from the other native sweeps")
  Same(selected[#selected].id,"migration-review.diagnostics")
  local failures=context.failed
  selected[1].run(context)
  Same(context.failed,failures,"first Home pose succeeds with matching Settings")
  Same(captured,1,"the pose actually executes capture")
  Check(not privacy and not surface:IsShown(),"capture restores privacy and closes Settings")
  done(nil)
  Check(TL.MigrationReview.Start("settingsall"))
  Same(#selected,3,"catalog uses the actual available destinations with diagnostics last")
  Same(selected[1].id,"migration-review.settingsall-settings-home-overview")
  Same(selected[2].id,"migration-review.settingsall-settings-combat-healerWatch")
  Same(selected[3].id,"migration-review.diagnostics")
  done(nil)
  local pages={{key="overview",group="home"},{key="healerWatch",group="combat"}}
  c.TwichUI.SettingsKit.pages={overview=pages[1],healerWatch=pages[2]}
  c.TwichUI.SettingsKit.GROUPS={{key="home"},{key="combat"}}
  local plan=TL.MigrationReview.SettingsReviewPlan()
  Check(#plan>2,"combined catalog includes interactive states")
  local seen={}
  for _,pose in ipairs(plan) do
    Check(not seen[pose.category.."/"..pose.id],"unique pose IDs")
    seen[pose.category.."/"..pose.id]=true
  end
  Check(seen["settings-home/home"] and seen["settings-combat/healer-selection"] and seen["settings-combat/healer-advanced"])
  Check(TL.MigrationReview.Start("settingsreview"))
  Same(#selected,#plan+1,"combined review includes the complete plan and diagnostics")
  Same(selected[#selected].id,"migration-review.diagnostics")
  selected[1].run(context)
  Same(captured,2,"combined review also executes the Home pose")
  Check(not privacy and not surface:IsShown(),"catalog cleanup restores the prior hidden state")
  done(nil)
  local polish=TL.MigrationReview.SettingsPolishPlan()
  Same(#polish,15,"final review contains only 15 representative poses")
  local polishIDs={}
  for _,pose in ipairs(polish) do polishIDs[pose.id]=true end
  Check(polishIDs["healer-docked-actual"] and polishIDs["font-browser"] and polishIDs["sharing-scope"] and polishIDs["bar-glows"],"focused plan includes native preview, overlays and changed features")
  Check(TL.MigrationReview.Start("settingspolish"))
  Same(#selected,16,"polish review excludes the exhaustive catalog")
  selected[1].run(context)
  Same(captured,3,"polish capture executes a real Home pose")
  Check(not privacy and not surface:IsShown(),"polish capture restores privacy and the hidden state")
  done(nil)
end

---------------------------------------------------------------------------
-- A static scan of the Lab's files: no consequential API, no hooks, no loading of data as code, no writes to the player's saved roots
---------------------------------------------------------------------------
do
  local files = {}
  local p = io.popen('find "' .. LAB .. '" -name "*.lua" | sort')
  for path in p:lines() do files[#files + 1] = path end
  p:close()
  Check(#files > 0, "the scan found the Lab's files")
  -- every file the .toc loads is scanned, and nothing is loaded that is not
  local scanned = {}
  for _, path in ipairs(files) do scanned[path:sub(#LAB + 1)] = true end
  for _, manifest in ipairs({ LabFiles(), LabFiles("TwichUI_TestLabPassive") }) do
    for _, f in ipairs(manifest) do Check(scanned[f], f .. " is in the scan"); scanned[f] = nil end
  end
  for f in pairs(scanned) do error(f .. " is in the folder but not in the .toc") end

  local FORBIDDEN = {
    -- the Workshop's writes and the scan (docs/testlab.md lists why)
    "Commit", "BeginCommit", "Apply", "Queue.", "Known.Store", "Vendor.", "Storage.", "Session.", "Scan.Start", "Observe.OpenRecipe", "ReplicateItems",
    -- anything that buys, bids, posts, cancels, mails, trades, destroys, uses, crafts or sends
    "PlaceBid", "PostItem", "PostCommodity", "CommoditiesPurchase", "CancelAuction", "SendMail", "TakeInbox", "AcceptTrade", "InitiateTrade",
    "DeleteCursorItem", "PickupContainerItem", "UseContainerItem", "UseItemByName", "CastSpell", "Disenchant", "Destroy", "CraftRecipe", "BuyMerchantItem", "SellContainerItem",
    "SendAddonMessage", "SendChatMessage", "SendCommMessage", "SetCVar",
    -- taint, hooks, loading data as code, the game menu's Esc handler
    "hooksecurefunc", "securecall", "setfenv", "getfenv", "loadstring", "RegisterGameMenuEscHandler", "rawset", "load(", "dofile", "require",
    -- input: nothing persistent (a saved binding), no keyboard capture; the one temporary override binding lives in Guided.lua alone (checked below)
    "SaveBindings", "SetBinding", "LoadBindings", "EnableKeyboard", "SetPropagateKeyboardInput", "OnKeyDown", "OnKeyUp", "OnChar",
  }
  for _, path in ipairs(files) do
    local f = assert(io.open(path)); local src = f:read("*a"); f:close()
    local code = src:gsub("%-%-[^\n]*", "")   -- comments are not code (the Lab has no long comments)
    Check(not code:find("%-%-%[=*%["), path .. " has a long comment the scan would misread")
    for _, name in ipairs(FORBIDDEN) do
      -- the ONE exception (A6): the automatic-update probe makes the whole-house request itself, because that is what it asks the client about;
      -- it is checked tightly below. Every other file, and every other name, stays forbidden.
      local allowed = name == "ReplicateItems" and path:sub(#LAB + 1) == "cases/AutoScan.lua"
      -- The identifier require is forbidden; ordinary fields such as requiredLevel are legal.
      local found
      if name == "require" then found=code:find("%f[%w_]require%f[^%w_]") else found=code:find(name,1,true) end
      Check(allowed or not found, path:sub(#LAB + 1) .. " uses forbidden name " .. name)
    end
    for _, root in ipairs({ "TwichUIDB", "TwichUIWorkshopDB", "TwichUIDiagnosticsDB" }) do
      Check(not code:find(root .. "%s*[=%.%[]"), path:sub(#LAB + 1) .. " touches the saved root " .. root)
    end
    Check(not code:find("_G%s*%[[^%]]*%]%s*=[^=]"), path:sub(#LAB + 1) .. " assigns through _G[...]")
    Check(not code:find("[^%w_]_G%.[%w_]+%s*=[^=]"), path:sub(#LAB + 1) .. " assigns a global through _G")
  end
  -- the probe's one request (A6): called in exactly one place, inside RequestOnce, once per case, after the throttle is read as ready and with
  -- no loop around it; no other file calls it
  do
    local f = assert(io.open(LAB .. "cases/AutoScan.lua")); local code = f:read("*a"):gsub("%-%-[^\n]*", ""); f:close()
    local _, calls = code:gsub("pcall%(AH%.ReplicateItems%)", "")
    Same(calls, 1, "the probe calls the whole-house request in exactly one place")
    local fn = code:match("local function RequestOnce%(rec, via%).-\nend\n")
    Check(fn and fn:find("pcall(AH.ReplicateItems)", 1, true), "that place is RequestOnce")
    Check(fn:find("if rec.requested then return false end", 1, true), "RequestOnce makes at most one request per recorder")
    Check(fn:find("ready ~= true", 1, true) and fn:find("Combat()", 1, true) and fn:find("AHOpen()", 1, true), "it asks for readiness, combat and an open window first")
    Check(not fn:find("while", 1, true) and not fn:find("for ", 1, true) and not fn:find("C_Timer", 1, true), "no loop or timer around the request")
    for _, forbidden in ipairs({ "ownerName ..", "SendChatMessage", "print(" }) do
      Check(not code:find(forbidden, 1, true), "the probe does not " .. forbidden)
    end
  end
  -- the temporary key binding: only Guided.lua has it, owned by its own button, and it is only ever cleared for that owner
  for _, path in ipairs(files) do
    local f = assert(io.open(path)); local src = f:read("*a"); f:close()
    local code = src:gsub("%-%-[^\n]*", "")
    local isGuided = path:sub(#LAB + 1) == "Guided.lua"
    -- elsewhere a name may appear only as a quoted string (the API presence report asks whether the function exists; it never calls it)
    local uses = (isGuided and code or code:gsub('"[^"\n]*"', '""')):find("OverrideBinding", 1, true) ~= nil
    Check(uses == isGuided, path:sub(#LAB + 1) .. (uses and " uses an override binding and is not Guided.lua" or " should use the override binding"))
  end
  do
    local f = assert(io.open(LAB .. "Guided.lua")); local code = f:read("*a"):gsub("%-%-[^\n]*", ""); f:close()
    local _, binds = code:gsub("SetOverrideBindingClick%(", "")
    local _, clears = code:gsub("ClearOverrideBindings", "")
    Check(code:find("pcall(SetOverrideBindingClick, p, true, key, G.NAME", 1, true), "the binding is made for the Lab's own button, with the one key")
    Check(code:find("pcall(ClearOverrideBindings, proxy)", 1, true), "and cleared for that owner")
    Check(not code:find("ClearOverrideBindings, UIParent", 1, true) and not code:find("ClearOverrideBindings(UIParent", 1, true), "never cleared for UIParent")
    Check(binds == 0 and clears <= 4, "no other override-binding calls: " .. binds .. " direct binds, " .. clears .. " mentions of the clear")
  end
  -- the scan itself works: a planted violation is found
  local planted = "TwichUIWorkshopDB = {}"
  Check(planted:find("TwichUIWorkshopDB%s*[=%.%[]"), "the root pattern finds an assignment")
  -- the cases never read the saved roots either: Core.lua and Client.lua call no Workshop function that reads them
  local core = assert(io.open(LAB .. "cases/Core.lua")):read("*a")
  Check(not core:find("Market%.Source") and not core:find("Market%.Markets") and not core:find("PR%.Market%(") and not core:find("MK%.Info"),
    "the core cases never ask for a saved market")
end

-- the crafting progress probe's summary (cases/Progress.lua, P2.1): what Workshop's Progress.auto would rely on, read from a recording
do
  local t = Setup()
  t.Load(LabFiles())
  local TL = t.TL
  Check(type(TL.ProgressSummary) == "function", "the probe's summary exists")
  t.c.C_TradeSkillUI = { GetRecipeInfo = function(id) if id == 500 then return { name = "Bar" } end end }
  local function E(event, ...) return { event = event, args = { ... } } end
  local log = { E("UNIT_SPELLCAST_START", "player", "G1", 500), E("UNIT_SPELLCAST_SUCCEEDED", "player", "G1", 500),
    E("UNIT_SPELLCAST_SUCCEEDED", "player", "G2", 500), E("UNIT_SPELLCAST_SUCCEEDED", "player", "G2", 500),
    E("UNIT_SPELLCAST_START", "player", "G3", 500), E("UNIT_SPELLCAST_INTERRUPTED", "player", "G3", 500),
    E("UNIT_SPELLCAST_SUCCEEDED", "party1", "P1", 500), E("UNIT_SPELLCAST_SUCCEEDED", "player", "G4", 6603),
    E("TRADE_SKILL_ITEM_CRAFTED_RESULT", { itemID = 20, quantity = 2, operationID = 7 }), E("BAG_UPDATE_DELAYED") }
  local s = TL.ProgressSummary(log)
  Same(s.succeeded, 3, "the player's casts that succeeded (another unit's is not counted)")
  Same(s.recipeSpells, 2, "two of them a recipe id"); Same(s.otherSpells, 1, "one another spell")
  Same(s.twice, 1, "a GUID that succeeded twice is reported"); Same(s.failed, 1, "the interrupted cast")
  Same(s.results, 1); Same(s.bags, 1)
  Check(s.items[1]:find("20 x2", 1, true), s.items[1])
  local c = TL.cases["crafting.progress.events"]
  Check(c and c.class == "guided" and c.cat == "progress", "the probe is a guided, opt-in case")
end

-- W13: observed shape, redaction, bounded reports, SENT identity and abort cleanup.
do
  local t = Setup()
  t.Load(LabFiles())
  local TL, ids = t.TL, {}
  local secret = setmetatable({}, { __tostring = function() error("secret formatted") end,
    __index = function() error("secret indexed") end })
  t.c.issecretvalue = function(v) return rawequal(v, secret) end
  local sent = TL.ProgressCapture(ids, "UNIT_SPELLCAST_SENT", "player", "Private Target", "RawGUID", 500, nil)
  local ok = TL.ProgressCapture(ids, "UNIT_SPELLCAST_SUCCEEDED", "player", "RawGUID", 500)
  Same(sent.n, 5, "trailing nil counted")
  Same(sent.args[3], ok.args[2], "SENT uses GUID slot 3, not target")
  Check(not sent.text:find("Private", 1, true) and not sent.text:find("RawGUID", 1, true), "private strings redacted")
  local restricted = TL.ProgressCapture(ids, "TRADE_SKILL_ITEM_CRAFTED_RESULT", secret)
  Check(restricted.text:find("secret", 1, true), "secret never inspected")
  local result = TL.ProgressCapture(ids, "TRADE_SKILL_ITEM_CRAFTED_RESULT", { itemID = 20, quantity = 2, operationID = 7, name = "Private" })
  Check(result.text:find("quantity=2", 1, true) and not result.text:find("Private", 1, true), "allowlisted result fields")
  local invalid = TL.ProgressCapture(ids, "TRADE_SKILL_CRAFT_BEGIN", 0/0, math.huge, -math.huge)
  Check(not invalid.text:find(":nan", 1, true) and not invalid.text:find(":inf", 1, true), "nonfinite identifiers omitted")
  local positional = TL.ProgressCapture(ids, "TRADE_SKILL_ITEM_CRAFTED_RESULT", 20, 2, 7)
  Check(positional.text:find("RESULT(3)", 1, true), "unexpected positional shape preserved without reinterpretation")
  local log = { sent, ok, result, restricted, positional }
  local summary = TL.ProgressSummary(log)
  Same(summary.succeeded, 1, "SENT and success share one cast")
  for i = 6, 400 do log[i] = ok end
  local notes = TL.ProgressReport(log, { "OK=yes", "RESULT=raised" }, 12, true)
  Check(#notes <= 16, "fits note contract")
  local text = table.concat(notes, " ")
  Check(text:find("TRUNCATED", 1, true) and text:find("dropped=12", 1, true), "capture/report loss explicit")
  Check(text:find("INCONCLUSIVE", 1, true) and not text:find("EVIDENCE OK:", 1, true), "no unsupported success verdict")
  for _, note in ipairs(notes) do Check(#note <= 400, "no silent note clipping: " .. #note) end
  local fr = TL.Probe.Get("progress.listen", "Frame")
  fr:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
  fr:SetScript("OnEvent", function() end)
  TL.Probe.Release()
  Same(fr:IsEventRegistered("UNIT_SPELLCAST_SUCCEEDED"), false, "abort cleanup unregisters listener")
  Same(fr:GetScript("OnEvent"), nil, "abort cleanup releases recording closure")
  local realRegister = fr.RegisterEvent
  fr.RegisterEvent = function(self, event)
    if event == "TRADE_SKILL_ITEM_CRAFTED_RESULT" then error("private error detail") end
    if event == "TRADE_SKILL_CRAFT_BEGIN" then return false end
    return realRegister(self, event)
  end
  TL.Guided.Begin = function() return true end
  TL.Guided.Choice = function() return "Done" end
  TL.Guided.Say = function() end
  local record = TL.NewT(TL.cases["crafting.progress.events"])
  TL.cases["crafting.progress.events"].run(record)
  local report = table.concat(record.notes, " ")
  Check(report:find("RESULT=raised", 1, true) and report:find("BEGIN=no", 1, true), "registration failures visible")
  Check(not report:find("private error", 1, true), "raw errors omitted")
  Same(fr:GetScript("OnEvent"), nil, "normal completion releases listener")
end

-- Live Dark Iron evidence includes resting iron only and restores the exact production socket.
do
  local h = Setup({ noWorkshop = true })
  local R = h.R
  local function Button(material, lit)
    local art = material .. "_medium_neutral.tga"
    local socket = { designArtKey = art, texture = art, writes = 0 }
    function socket:SetTexture(value) self.texture, self.writes = value, self.writes + 1 end
    function socket:GetTexture() return self.texture end
    function socket:GetBlendMode() return "BLEND" end
    function socket:GetVertexColor() return 1, 1, 1 end
    function socket:GetRect() return 8, 10, 32, 32 end
    local button = { twichSocket = socket, twichSocketVariant = "spellcraft-r3", lit = lit }
    button.IsVisible, button.GetChecked = function() return true end, function() return false end
    button.GetEffectiveAlpha, button.GetWidth, button.GetRect = function() return 1 end, function() return 32 end, socket.GetRect
    return { id = material .. ".1", bar = material, button = button }
  end
  local iron, brass, glow = Button("iron"), Button("brass"), Button("iron", true)
  local records = { brass, glow }
  R.ActionButtons = { live = true, Each = function(f) for _, record in ipairs(records) do f(record) end end }
  R.ActionBars = { Get = function(bar, key) return key == "frame" and bar or "medium" end }
  R.ActionBarLook = { DefaultSocketVariant = "spellcraft-r3" }
  R.ActionBarLight = { IsNeutral = function(button) return not button.lit end }
  R.DesignTheme = { PixelsPerUnit = function() return 1 end }
  R.DesignComponents = { TrimArt = function(kind, weight) return kind .. "_" .. weight .. "_neutral.tga" end }
  h.Load({ "Lab.lua", "SpellcraftProbe.lua" })
  local probe = h.TL.SpellcraftProbe
  local shots, facts = {}, {}
  local reference = "previous_iron_medium_neutral.tga"
  h.TL.SpellcraftReview = { PreviousIron = function() return reference end }
  h.TL.Live = { Capture = function(_, number, label, _, visible, _, before)
    Check(visible() and before(), "each screenshot uses correctly identified resting Dark Iron")
    shots[number] = { label, iron.button.twichSocket.texture }
    return true
  end }
  local t = { Check = function(_, value, message) Check(value, message) end,
    Fact = function(_, key, value) facts[key] = value end }
  Check(not probe.CanCaptureGameplay(), "glowing iron and resting brass cannot certify Dark Iron")
  Check(probe.CurrentButton() == brass and probe.CaptureCurrent(t, 3), "current gameplay available without swapping art")
  Same(shots[3][1], "spellcraft-gameplay-current")
  Same(facts["p03.material"], "brass")
  Same(facts["p03.excluded.material"], 1)
  Same(facts["p03.excluded.lighting"], 1)
  records[#records + 1] = iron
  Check(probe.CanCaptureGameplay() and probe.CaptureGameplay(t, 1), "the resting live Iron pair is captured")
  Same(shots[1][2], reference)
  Same(shots[2][2], iron.button.twichSocket.designArtKey)
  Same(facts["p01.dark.iron.iron"], 1)
  Same(facts["p02.medium.rgb.multiplier"], "1.000,1.000,1.000")
  Same(brass.button.twichSocket.writes, 0, "brass is untouched")
  Same(glow.button.twichSocket.writes, 0, "interaction lighting stays in place")
  Same(iron.button.twichSocket.writes, 2, "only the selected socket gets the reference and its original art")
  h.TL.Live.Capture = function() return false end
  Check(not probe.CaptureGameplay(t, 1), "a failed screenshot ends the comparison")
  Same(iron.button.twichSocket.texture, iron.button.twichSocket.designArtKey, "early exit restores the socket")
end

-- Live observations are scoped to the watched record. A stopped probe leaves
-- no presentation listeners or timer, and never synthesizes a cast.
do
  local h = Setup({ noWorkshop = true })
  local R, c = h.R, h.c
  local panel, report, cancelled, listeners = nil, nil, false, {}
  local function Noop() end
  local function Visible() return true end
  local record = { id = "bar1.1", bar = "bar1", slot = 1, button = { IsVisible = Visible } }
  local extra = { id = "bar1.3", bar = "bar1", slot = 3, button = { IsVisible = Visible } }
  R.ActionButtons = { live = true, Get = function(id) if id == record.id then return record elseif id == extra.id then return extra end end,
    Slot = function(r) return r.slot end, DirectSpell = function(slot) return 122 + slot end,
    Each = function(fn) fn(extra); fn(record) end }
  R.ActionBars = { SETTINGS = {}, Get = function() return "living" end }
  R.ActionBarFrames = { headers = { bar1 = { GetAlpha = function() return .75 end } } }
  R.ActionBarCharges = { Visible = function() return false end }
  R.ActionBarLight = { ConfigureSweep = Noop, Pose = Noop, ClearPose = Noop, IsSweeping = function() return false end }
  R.ActionBarLook = { Fit = Noop, Cell = function()
    local cell = c.CreateFrame("Frame")
    cell.icon, cell.twichSocket = cell:CreateTexture(), cell:CreateTexture()
    cell.cooldown = { Hide = Noop, Clear = Noop, SetDrawBling = Noop }
    return cell
  end }
  R.DesignTheme = { New = function() return {} end }
  R.DesignComponents = { TRIM_CLEAR = .03, TrimArt = function() return "iron" end,
    Panel = function()
      panel = c.CreateFrame("Frame")
      panel.RegisterUnitEvent = Noop
      return panel
    end,
    Text = function() return c.CreateFrame("FontString") end }
  R.Experience = { Events = {
    On = function(event, fn) assert(not listeners[event]); listeners[event] = fn end,
    Off = function(event, fn) assert(listeners[event] == fn); listeners[event] = nil end,
  }, Effects = {
    Each = function(fn) fn({ key = "spellcraft.button.bar1.1", recipe = "spellcraft.holy" }) end,
    Stats = function() return { inUse = 0, free = 6, peak = 6, budget = 0, misses = 0 } end,
  } }
  c.GetActionInfo = function() return "spell", 123 end
  R.Experience.Resolve = function() return { reduced = true, preset = "refined" } end
  R.Experience.Context = { State = function() return { presentation = "battle" } end }
  local assigned, count = false, 2
  R.SpellcraftConfig = { Intensity = function() return .45 end, Get = function(id)
    if assigned and id == 123 then return { recipe = "holy", trigger = "ready" } end
  end }
  c.GetBuildInfo = function() return "1.60", "71619", nil, 16001 end
  c.C_ActionBar = { GetActionCharges = function(slot) if slot == 3 then return { currentCharges = count, maxCharges = 2 } end end,
    GetActionCooldown = function() return { isActive = true, isOnGCD = false, isEnabled = true } end,
    GetActionCooldownDuration = function() error("unexpected duration access") end }
  c.C_Secrets = { ShouldActionCooldownBeSecret = function() return true end }
  c.C_Timer.NewTimer = function(_, fn) return { Cancel = function() cancelled = true end } end
  R.Print = Noop
  h.Load({ "Lab.lua", "SpellcraftProbe.lua" })
  h.TL.Live = { Export = function(_, text) report = text end }
  local probe = h.TL.SpellcraftProbe
  probe.Command("watch assigned r3")
  Check(not probe.Active() and not next(listeners), "no silent fallback to inherited slots")
  assigned = true
  probe.Command("watch assigned r3")
  Check(probe.Active())
  listeners["context.changed"]({ presentation = "battle" })
  count = 1
  panel.scripts.OnEvent(panel, "SPELL_UPDATE_CHARGES")
  count = 2
  panel.scripts.OnEvent(panel, "SPELL_UPDATE_COOLDOWN")
  listeners["ability.ready"]({ component = "bar1.2", charge = true }, "ability.ready")
  listeners["ability.ready"]({ component = "bar1.1", charge = false }, "ability.ready")
  listeners["ability.proc"]({ component = "bar1.1", on = true }, "ability.proc")
  probe.Command("stop")
  Check(not probe.Active() and cancelled and not next(listeners) and not next(panel.events) and not panel.scripts.OnEvent, "probe teardown")
  Check(report:find("charges bar1.3 1/2", 1, true) and report:find("charges bar1.3 2/2", 1, true)
    and report:find("context.changed battle", 1, true) and report:find("fade living · header alpha 0.75", 1, true)
    and report:find("reduced true · intensity 45%", 1, true), "matched charge, context and motion observations")
  Check(report:find("assignment holy · ready", 1, true) and report:find("restricted fallback")
    and report:find("own cooldown · spellcraft.holy", 1, true)
    and report:find("ability.proc began", 1, true) and not report:find("charge ·") and not report:find("SUCCEEDED")
    and report:find("0 active, 6 free, 6 peak"), "only observed cues, active recipe, fallback and pool state")
end

print("PASSED test_testlab")
