-- TwichUI Developer Lab: evidence. A deterministic JSON writer and the report of a run.
local R = TwichUI
local DL = R.DevLab
local X = {}
DL.Export = X

X.DISCLAIMER = "Synthetic evidence. It shows what TwichUI's logic and drawing do with made-up or replayed input; it says nothing about what the game client provides in combat."

local ESC = { ['"'] = '\\"', ["\\"] = "\\\\", ["\b"] = "\\b", ["\f"] = "\\f", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
local function Str(s)
    return '"' .. s:gsub('[%z\1-\31"\\]', function(c) return ESC[c] or ("\\u%04x"):format(c:byte()) end) .. '"'
end

local function Array(t)
    local n = 0
    for k in pairs(t) do
        if type(k) ~= "number" or k < 1 or k % 1 ~= 0 then return false end
        n = n + 1
    end
    return n == #t
end

local function Encode(v, depth)
    local kind = type(v)
    if kind == "string" then return Str(v) end
    if kind == "boolean" then return tostring(v) end
    if kind == "number" then
        if v ~= v or v == math.huge or v == -math.huge then return "null" end
        if v % 1 == 0 and math.abs(v) < 2 ^ 53 then return ("%.0f"):format(v) end
        return ("%.3f"):format(v)
    end
    if kind ~= "table" or depth > 12 then return "null" end
    local out = {}
    if Array(v) then
        for i, x in ipairs(v) do out[i] = Encode(x, depth + 1) end
        return "[" .. table.concat(out, ",") .. "]"
    end
    local keys = {}
    for k, x in pairs(v) do if type(x) ~= "function" and type(x) ~= "userdata" then keys[#keys + 1] = tostring(k) end end
    table.sort(keys)
    for i, k in ipairs(keys) do
        local x = v[k]
        if x == nil then x = v[tonumber(k)] end
        out[i] = Str(k) .. ":" .. Encode(x, depth + 1)
    end
    return "{" .. table.concat(out, ",") .. "}"
end

function X.Json(v) return Encode(v, 0) end

function X.Evidence(run, environment)
    local s = run.scenario
    local checks = {}
    for i, c in ipairs(s.checks or {}) do
        local r = run.results[i]
        checks[i] = { at = c.at, label = c.label, result = r and (r.ok and "pass" or "fail") or "not reached",
            got = r and not r.ok and r.got or nil, want = r and not r.ok and r.want or nil }
    end
    local log = {}
    for i, e in ipairs(run.log) do log[i] = { t = e.t, kind = e.kind, text = e.text } end
    return {
        schema = "twichui.devlab.evidence/1", synthetic = true, disclaimer = X.DISCLAIMER,
        lab = DL.VERSION, scenario = s.id, title = s.title, source = s.source, adapter = run.adapter.id,
        environment = environment or "unspecified", time = run.time, duration = s.duration,
        summary = run:Summary(), checks = checks, errors = run.errors, log = log, droppedLogLines = run.dropped,
        finalState = run:State(),
    }
end

function X.Text(run, environment)
    local e = X.Evidence(run, environment)
    local out = { "TwichUI Developer Lab evidence", e.disclaimer, "",
        ("Scenario: %s (%s), %s through adapter %s"):format(e.title, e.scenario, e.source, e.adapter),
        ("Environment: %s. Played %.1f of %.1f s."):format(e.environment, e.time, e.duration),
        ("Checks: %d passed, %d failed, %d not reached. Errors: %d."):format(e.summary.passed, e.summary.failed, e.summary.waiting, e.summary.errors), "" }
    local perf = run.perf
    if perf and perf.ticks then
        table.insert(out, #out, ("Speed: logic %.1f ms in total, worst step %.2f ms.%s%s"):format(perf.logicMs, perf.maxTickMs,
            perf.renders and (" Drawing: worst %.2f ms of %d."):format(perf.maxRenderMs, perf.renders) or "",
            perf.frames and (" Frames while playing: worst %.0f ms, %d slow of %d."):format(perf.maxFrameMs, perf.slowFrames, perf.frames) or ""))
    end
    for _, c in ipairs(e.checks) do
        out[#out + 1] = ("  [%s] %.1fs  %s%s"):format(c.result, c.at, c.label, c.got and (" (got " .. c.got .. ")") or "")
    end
    for _, x in ipairs(e.errors) do out[#out + 1] = ("  ERROR %.1fs %s: %s"):format(x.t, x.where, x.err) end
    out[#out + 1] = ""
    for _, l in ipairs(e.log) do out[#out + 1] = ("  %.1fs  %s: %s"):format(l.t, l.kind, l.text) end
    return table.concat(out, "\n")
end

-- every scenario and fixture run to its end; the one report of the whole set
-- done(run), before(), started(run): optional, for the saved record (record/History.lua)
function X.Suite(environment, done, before, started)
    local out, failed, total = {}, 0, 0
    for _, id in ipairs(DL.scenarioOrder) do
        if before then before() end
        local run = DL.NewRun(id)
        if started then started(run) end
        run:Finish()
        if done then done(run) end
        local s = run:Summary()
        run:Close()
        local ok = s.failed == 0 and s.waiting == 0 and s.errors == 0
        total = total + 1
        if not ok then failed = failed + 1 end
        out[#out + 1] = ("  [%s] %s: %d passed%s%s%s"):format(ok and "pass" or "FAIL", id, s.passed,
            s.failed > 0 and (", " .. s.failed .. " failed") or "", s.waiting > 0 and (", " .. s.waiting .. " not reached") or "",
            s.errors > 0 and (", " .. s.errors .. " errors") or "")
    end
    table.insert(out, 1, ("TwichUI Developer Lab: all %d scenarios, %d with problems. %s"):format(total, failed, environment or ""))
    table.insert(out, 2, X.DISCLAIMER)
    table.insert(out, 3, "")
    return table.concat(out, "\n"), failed, total
end
