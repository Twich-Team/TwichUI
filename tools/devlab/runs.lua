-- Prints the runs the Developer Lab saved in the game: lua5.1 tools/devlab/runs.lua <path to TwichUI_DeveloperLab.lua> [how many]
-- The file is <game folder>/WTF/Account/<account>/SavedVariables/TwichUI_DeveloperLab.lua, written on /reload or logout.
local path, count = arg[1], tonumber(arg[2]) or 5
if not path then io.stderr:write("usage: lua5.1 tools/devlab/runs.lua <SavedVariables file> [how many]\n") os.exit(2) end
local env = {}
local chunk = assert(loadfile(path))
setfenv(chunk, env)   -- saved data only assigns variables
chunk()
local runs = env.TwichUIDeveloperLabDB and env.TwichUIDeveloperLabDB.runs or {}
print(("%d saved runs"):format(#runs))
for i = math.max(1, #runs - count + 1), #runs do
    local r = runs[i]
    if r.kind == "tests" then
        print(("\n%s  tests: %d run, %d passed, %d failed, %d skipped, %d unavailable (%s). TwichUI %s %s, client %s build %s"):format(r.at, r.tests,
            r.pass, r.failed, r.skipped, r.unavailable or 0, tostring(r.ended), tostring(r.addon), tostring(r.revision or ""), tostring(r.client), tostring(r.build)))
        for _, x in ipairs(r.others or {}) do print(("  %s %s: %s"):format(x.status, x.id, tostring(x.detail or ""))) end
    else
    print(("\n%s  %s: %d scenarios, %d with problems. TwichUI %s %s, client %s build %s%s"):format(r.at, r.kind, r.scenarios,
        r.problems, tostring(r.addon), tostring(r.revision or ""), tostring(r.client), tostring(r.build), r.combat and ", in combat" or ""))
    for _, x in ipairs(r.results) do
        local p = x.perf or {}
        print(("  %s: %d/%d passed, %d errors; logic %s ms (worst %s), draw worst %s ms, frame worst %s ms (%s slow), memory %s KB"):format(
            x.id, x.passed, x.passed + x.failed + x.notReached, x.errorCount, tostring(p.logicMs or "-"), tostring(p.maxTickMs or "-"),
            tostring(p.maxRenderMs or "-"), tostring(p.maxFrameMs or "-"), tostring(p.slowFrames or "-"), tostring(p.memoryKB or "-")))
        for _, f in ipairs(x.failures or {}) do print("    failed: " .. f) end
        for _, e in ipairs(x.errors or {}) do print("    error: " .. e) end
    end
    for _, f in ipairs(r.faults or {}) do print("  lua error: " .. f) end
    for _, b in ipairs(r.blocked or {}) do print("  blocked: " .. b) end
    end
end
