-- Developer Lab, offline: plays every scenario (or the named ones) and reports.
--   lua5.1 tools/devlab/run.lua [--export DIR] [--client] [--list] [scenario id ...]
-- --client also runs Echoes of Faith through the real Tracker.lua on a fake game client. Exit 1 on any failure.
local root = (arg[0]:match("^(.*)tools/devlab/[^/]*$")) or "./"
local Load = dofile(root .. "tools/devlab/load.lua")
local export, client, list, wanted = nil, false, false, {}
local i = 1
while i <= #arg do
    if arg[i] == "--export" then i = i + 1; export = assert(arg[i], "--export needs a folder")
    elseif arg[i] == "--client" then client = true
    elseif arg[i] == "--list" then list = true
    else wanted[#wanted + 1] = arg[i] end
    i = i + 1
end

local DL = Load(root)
if client then dofile(root .. "tools/devlab/client.lua")(DL, root) end
if #DL.rejected > 0 then
    for _, r in ipairs(DL.rejected) do print(("rejected %s %s: %s"):format(r.kind, r.id, r.why)) end
    os.exit(1)
end
if #wanted == 0 then wanted = DL.scenarioOrder end
if list then for _, id in ipairs(wanted) do print(id .. "  " .. DL.scenarios[id].title) end os.exit(0) end

local bad = 0
for _, id in ipairs(wanted) do
    local drivers = { DL.scenarios[id] and DL.scenarios[id].adapter }
    if client and DL.adapters[tostring(drivers[1]) .. ".client"] then drivers[2] = drivers[1] .. ".client" end
    for _, driver in ipairs(drivers) do
        local run, why = DL.NewRun(id, { adapter = driver })
        if not run then print("FAIL " .. id .. ": " .. why); bad = bad + 1
        else
            run:Finish()
            local s = run:Summary()
            local ok = s.failed == 0 and s.waiting == 0 and s.errors == 0
            print(("%s %-28s %-14s %d passed, %d failed, %d errors"):format(ok and "ok  " or "FAIL", id, driver, s.passed, s.failed, s.errors))
            if not ok then
                bad = bad + 1
                for i2, c in ipairs(run.scenario.checks) do
                    local r = run.results[i2]
                    if not (r and r.ok) then print(("       %.1fs %s (got %s)"):format(c.at, c.label, r and r.got or "not reached")) end
                end
                for _, e in ipairs(run.errors) do print("       error " .. e.where .. ": " .. e.err) end
            end
            if export then
                local base = export .. "/" .. id .. (driver:find("%.client$") and ".client" or "")
                local f = assert(io.open(base .. ".json", "w")); f:write(DL.Export.Json(DL.Export.Evidence(run, "offline")), "\n"); f:close()
                f = assert(io.open(base .. ".txt", "w")); f:write(DL.Export.Text(run, "offline"), "\n"); f:close()
            end
            run:Close()
        end
    end
end
os.exit(bad == 0 and 0 or 1)
