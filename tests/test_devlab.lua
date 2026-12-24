-- Developer Lab: every scenario passes in both drivers, runs are deterministic, rewinding equals a fresh run, the
-- registry refuses bad definitions, and nothing reaches the live feature.
local Load = dofile(REPO .. "tools/devlab/load.lua")
local DL, R, env = Load(REPO)
dofile(REPO .. "tools/devlab/client.lua")(DL, REPO)
local passed, failed = 0, 0
local function Check(ok, what) if ok then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. what) end end

Check(#DL.rejected == 0, "no scenario was rejected")
for _, id in ipairs(DL.scenarioOrder) do
    local s = DL.scenarios[id]
    local drivers = { s.adapter }
    if DL.adapters[s.adapter .. ".client"] then drivers[2] = s.adapter .. ".client" end
    for _, driver in ipairs(drivers) do
        local run = DL.NewRun(id, { adapter = driver })
        run:Finish()
        local sum = run:Summary()
        Check(sum.failed == 0 and sum.waiting == 0 and sum.errors == 0, id .. " passes through " .. driver)
        local first = DL.Export.Json(DL.Export.Evidence(run, "test"))
        local again = DL.NewRun(id, { adapter = driver })
        again:Finish()
        Check(first == DL.Export.Json(DL.Export.Evidence(again, "test")), id .. " is deterministic through " .. driver)
        -- rewind to the middle and play on: the same evidence as a straight run
        again:Seek(s.duration / 2)
        local half = DL.NewRun(id, { adapter = driver })
        half:Seek(s.duration / 2)
        Check(DL.Export.Json(DL.Export.Evidence(again, "test")) == DL.Export.Json(DL.Export.Evidence(half, "test")), id .. " rewinds to the same state through " .. driver)
        again:Finish()
        Check(DL.Export.Json(DL.Export.Evidence(again, "test")) == first, id .. " replays after a rewind through " .. driver)
    end
end

-- playback
local run = DL.NewRun("echoes.lifecycle")
Check(run.time == 0 and not run.playing, "a run starts paused at zero")
run:Step()
Check(run.time == 1, "step goes to the first event")
run:Step()
Check(run.time == 2, "step goes to the next")
run:StepBack()
Check(run.time == 1, "step back returns")
run.speed = 2; run:Play(); run:Update(0.2)
Check(math.abs(run.time - 1.4) < 0.001, "play advances at the chosen speed")
run:Pause(); run:Update(1)
Check(math.abs(run.time - 1.4) < 0.001, "paused time stands still")
run:Finish(); run:Play()
Check(run.time == 0 and run.playing, "play at the end starts over")

-- isolation: the simulation never creates the live engine or its settings
Check(R.Echoes == nil and R.EchoesSim == nil, "the model driver loads no live Echoes engine")
Check(env.TwichUIDB == nil, "no saved data is written")

-- registry
local before = #DL.rejected
DL.Scenario{ id = "echoes.lifecycle", adapter = "echoes", events = {} }
DL.Scenario{ id = "x", adapter = "echoes", events = { { at = 2, kind = "marker" }, { at = 1, kind = "marker" } } }
DL.Scenario{ id = "y", adapter = "echoes", events = {}, checks = { { at = 1, label = "no field" } } }
Check(#DL.rejected == before + 3, "duplicates, unordered events and empty checks are refused")
DL.Scenario{ id = "z", adapter = "echoes", events = { { at = 1, kind = "nonsense" } } }
local bad = DL.NewRun("z"); bad:Finish()
Check(#bad.errors == 1, "an unknown event is reported, not thrown")
DL.Remove("z")

-- a failing check says what it saw
DL.Scenario{ id = "w", adapter = "echoes", events = {}, checks = { { at = 0, label = "wrong", field = "status", equals = "active" } } }
local w = DL.NewRun("w"); w:Finish()
Check(w:Summary().failed == 1 and w.results[1].got == "idle", "a failed check records the value")
DL.Remove("w")

-- the JSON writer
Check(DL.Export.Json({ b = { 1, 2.5 }, a = 'q"\n' }) == '{"a":"q\\"\\n","b":[1,2.500]}', "JSON is sorted and escaped")

-- saved runs: one record per finished run and per full set, bounded
do
    local run = DL.NewRun("echoes.lifecycle")
    DL.History.Watch(run)
    Check(DL.History.Check(run) == nil, "an unfinished run is not saved")
    run:Finish()
    local rec = DL.History.Check(run)
    Check(rec and rec.problems == 0 and rec.results[1].id == "echoes.lifecycle" and DL.History.Check(run) == nil, "a finished run is saved once")
    local _, problems, total = DL.History.Suite("test")
    local runs = env.TwichUIDeveloperLabDB.runs
    Check(problems == 0 and runs[#runs].scenarios == total, "the full set is saved as one record")
    for _ = 1, DL.History.KEEP + 3 do DL.History.Suite("test") end
    Check(#runs == DL.History.KEEP, "the list is bounded")
end

-- production never names the Lab except to open it, and releases leave it out
local function Read(path) local f = assert(io.open(REPO .. path)); local s = f:read("*a"); f:close(); return s end
Check(Read(".pkgmeta"):find("\n  - TwichUI_DeveloperLab\n", 1, true) ~= nil, ".pkgmeta excludes the Lab")
Check(Read("tools/release.py"):find('"TwichUI_DeveloperLab"', 1, true) ~= nil, "the release check forbids the Lab")

if failed > 0 then print(("%d of %d FAILED"):format(failed, passed + failed)); os.exit(1) end
print(("%d checks PASSED"):format(passed))
