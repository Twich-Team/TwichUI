-- TwichUI Developer Lab: every finished run is kept in this addon's saved data, with how long it took, so it can be read
-- from disk without screenshots (tools/devlab/runs.lua). Scenario data is made up; the player's name and realm are
-- removed from error text. The game writes saved data only on /reload or logout.
local R = TwichUI
local DL = R.DevLab
local H = {}
DL.History = H

H.KEEP = 30
H.SCHEMA = "twichui.devlab.run/1"
local SLOW_MS = 33   -- a frame below 30 per second

local function Meta(addon, field)
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    return get and get(addon, field) or nil
end

-- the version in a source checkout is a placeholder until a release stamps it; the revision tells builds apart
function H.Addon()
    local version = Meta("!!!TwichUI", "Version") or "?"
    if version == "1.0.0" then version = "unreleased source copy" end
    return version, Meta("TwichUI_TestLab", "X-TwichUI-Revision")
end

function H.Environment()
    local client, build = "?", "?"
    if GetBuildInfo then client, build = GetBuildInfo() end
    local version, revision = H.Addon()
    return ("in game %s build %s, TwichUI %s%s"):format(client, build, version, revision and (", revision " .. revision) or "")
end

local function Plain(v) return not (issecretvalue and issecretvalue(v)) end

local function Scrub(text)
    text = tostring(text)
    for _, fn in ipairs({ function() return UnitName and UnitName("player") end, function() return GetRealmName and GetRealmName() end }) do
        local ok, name = pcall(fn)
        if ok and Plain(name) and type(name) == "string" and name ~= "" then
            text = text:gsub(name:gsub("%p", "%%%0"), "<removed>")
        end
    end
    return text:sub(1, 400)
end

-- errors TwichUI has caught that were not there when `before` was taken
local function Faults(before)
    local out = {}
    for _, e in ipairs(R.RecentFaults or {}) do
        if not (before and before[e]) then out[#out + 1] = Scrub(e) end
    end
    return out
end

local function Snapshot()
    local seen = {}
    for _, e in ipairs(R.RecentFaults or {}) do seen[e] = true end
    return seen
end

local function Round(v) return v and math.floor(v * 1000 + 0.5) / 1000 end

local function Perf(run, memory)
    local p = run.perf or {}
    return { ticks = p.ticks, logicMs = Round(p.logicMs), maxTickMs = Round(p.maxTickMs), memoryKB = memory and memory >= 0 and Round(memory) or nil,
        renders = p.renders, renderMs = Round(p.renderMs), maxRenderMs = Round(p.maxRenderMs),
        frames = p.frames, avgFrameMs = p.frames and Round(p.frameMs / p.frames), maxFrameMs = Round(p.maxFrameMs),
        slowFrames = p.slowFrames }
end

local function Result(run)
    local s = run:Summary()
    local failures, errors = {}, {}
    for i, c in ipairs(run.scenario.checks or {}) do
        local r = run.results[i]
        if r and not r.ok then failures[#failures + 1] = ("%.1fs %s (got %s)"):format(c.at, c.label, Scrub(r.got)) end
    end
    for i, e in ipairs(run.errors) do
        if i > 5 then break end
        errors[#errors + 1] = Scrub(("%.1fs %s: %s"):format(e.t, e.where, e.err))
    end
    return { id = run.scenario.id, reached = Round(run.time), duration = run.scenario.duration, passed = s.passed,
        failed = s.failed, notReached = s.waiting, errorCount = s.errors, failures = failures, errors = errors,
        perf = Perf(run, run.memoryStart and collectgarbage("count") - run.memoryStart) }
end

-- definitions the Lab turned away: they are not in the list, so the report has to name them
local function NotLoaded()
    local out = {}
    for i, v in ipairs(DL.rejected or {}) do out[i] = Scrub(tostring(v.id) .. ": " .. tostring(v.why)) end
    return out
end

local function Add(kind, results, faultsBefore)
    TwichUIDeveloperLabDB = type(TwichUIDeveloperLabDB) == "table" and TwichUIDeveloperLabDB or {}
    local list = type(TwichUIDeveloperLabDB.runs) == "table" and TwichUIDeveloperLabDB.runs or {}
    TwichUIDeveloperLabDB.runs = list
    local client, build = "?", "?"
    if GetBuildInfo then client, build = GetBuildInfo() end
    local version, revision = H.Addon()
    local problems = 0
    for _, r in ipairs(results) do
        if r.failed > 0 or r.errorCount > 0 or r.notReached > 0 then problems = problems + 1 end
    end
    local blocked = {}
    for i, v in ipairs(DL.Blocked or {}) do blocked[i] = Scrub(v) end
    local record = { schema = H.SCHEMA, kind = kind, at = date and date("%Y-%m-%d %H:%M:%S") or "?", client = client,
        build = build, addon = version, revision = revision, lab = DL.VERSION,
        combat = InCombatLockdown and InCombatLockdown() and true or false,
        scenarios = #results, problems = problems,
        notLoaded = kind == "all scenarios" and NotLoaded() or nil, results = results, faults = Faults(faultsBefore), blocked = blocked }
    list[#list + 1] = record
    while #list > H.KEEP do table.remove(list, 1) end
    return record
end

-- the in-game tests: the counts, and only the cases that did not pass
function H.Tests(sum)
    TwichUIDeveloperLabDB = type(TwichUIDeveloperLabDB) == "table" and TwichUIDeveloperLabDB or {}
    local list = type(TwichUIDeveloperLabDB.runs) == "table" and TwichUIDeveloperLabDB.runs or {}
    TwichUIDeveloperLabDB.runs = list
    local client, build = "?", "?"
    if GetBuildInfo then client, build = GetBuildInfo() end
    local version, revision = H.Addon()
    local others, c, unavailable = {}, sum.counts, 0
    for _, r in ipairs(sum.results) do
        if r.unavailable then unavailable = unavailable + 1 end
        if r.status ~= "pass" then
            others[#others + 1] = { id = r.id, status = r.unavailable and "unavailable" or r.status, detail = r.detail and Scrub(r.detail) or nil }
        end
    end
    local record = { schema = H.SCHEMA, kind = "tests", at = date and date("%Y-%m-%d %H:%M:%S") or "?", client = client, build = build,
        addon = version, revision = revision, lab = DL.VERSION, ended = sum.ended, tests = #sum.results, pass = c.pass,
        failed = c.fail + c.error + c.timeout, skipped = c.skipped - unavailable, unavailable = unavailable, others = others }
    list[#list + 1] = record
    while #list > H.KEEP do table.remove(list, 1) end
    return record
end

-- call when a run is about to be watched: remembers where errors stood. Memory is not measured for a
-- watched run: the client only counts the whole UI, and other addons and collection run while it plays
function H.Watch(run)
    run.faultsBefore = Snapshot()
end

-- saves a watched run once it has played to its end; `leaving` also keeps an unfinished one that raised errors
function H.Check(run, leaving)
    if not run or run.reported or not run.faultsBefore then return nil end
    if not (run.tick >= run:Total() or (leaving and #run.errors > 0)) then return nil end
    run.reported = true
    return Add("scenario", { Result(run) }, run.faultsBefore)
end

-- every scenario run to its end, as the Evidence tab's report, and saved as one record
function H.Suite(environment)
    local before, results, memory = Snapshot(), {}, nil
    local text, failed, total = DL.Export.Suite(environment, function(run)
        results[#results + 1] = Result(run)
    end, function()
        -- start each scenario clean, so no collection falls inside it
        collectgarbage("collect")
        memory = collectgarbage("count")
    end, function(run)
        run.memoryStart = memory
    end)
    local record = Add("all scenarios", results, before)
    return text, failed, total, record
end
