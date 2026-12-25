-- Performance Observatory, the arithmetic: frame figures, module totals and timeline slices. No frames, no game calls.
local R = TwichUI
local DL = R.DevLab
local O = DL.Observatory or {}
DL.Observatory = O
local St = {}
O.Stats = St

-- Operation id prefix -> the module a reader knows. "event:" is a bus callback's own time (work without a scope of its own).
St.MODULES = {
    actionbars = "Action Bars", bindings = "Key bindings", radial = "Radial menu", glows = "Action bar glows",
    reminders = "Rules (Reminders)", style = "Style Engine", settings = "Settings", core = "Shared core",
    devlab = "Developer Lab", event = "Event callbacks without a scope", chronicle = "Chronicle", guildloc = "Guild Locations",
    auraweave = "Auraweave", timeflow = "Timeflow", echoes = "Echoes of Faith", unlock = "Unlock Mode",
}

function St.ModuleOf(id)
    local prefix = tostring(id):match("^([%w_]+)[%.:]") or tostring(id)
    return St.MODULES[prefix] or prefix
end

-- ops: { { id, calls, self, total, max } }. Self times never overlap, so they are the ones summed.
function St.Modules(ops)
    local by, list, sum = {}, {}, 0
    for _, op in ipairs(ops or {}) do
        local name = St.ModuleOf(op.id)
        local m = by[name]
        if not m then m = { name = name, self = 0, calls = 0, max = 0, top = nil, topSelf = 0 }; by[name] = m; list[#list + 1] = m end
        local own = op.self or op.total or 0
        m.self, m.calls, sum = m.self + own, m.calls + (op.calls or 0), sum + own
        m.max = math.max(m.max, op.max or 0)
        if own >= m.topSelf then m.top, m.topSelf = op.id, own end
    end
    table.sort(list, function(a, b) if a.self ~= b.self then return a.self > b.self end return a.name < b.name end)
    return list, sum
end

-- hist: a live histogram ({ [bucket] = count, n }) and the Hist that made it; max: the true worst frame (ms).
-- percentiles are bucket upper edges (about 19% wide) capped at max. low1 is an estimate: the mean of the slowest 1%.
function St.Frames(Hist, hist, count, sumMs, maxMs)
    if not (Hist and hist) or (count or 0) == 0 or (sumMs or 0) <= 0 then return nil end
    local function Pct(p) return math.min(Hist.Percentile(hist, p), maxMs or math.huge) end
    local want = math.max(1, math.ceil(hist.n * 0.01))
    local left, total = want, 0
    for i = Hist.N, 1, -1 do
        local n = hist[i]
        if n then
            local take = math.min(n, left)
            total = total + take * math.min(Hist.Upper(i), maxMs or math.huge)
            left = left - take
            if left == 0 then break end
        end
    end
    return { count = count, avgFps = 1000 * count / sumMs, p50 = Pct(0.5), p95 = Pct(0.95), p99 = Pct(0.99), max = maxMs,
        low1 = 1000 / (total / want) }
end

St.SLICE = { "t", "frames", "dtSum", "dtMax", "core", "work", "heap", "fps", "combat", "group" }

-- The timeline's one-second buckets whose start lies in [from, to].
function St.Slice(tl, from, to)
    local out = { n = 0 }
    for _, f in ipairs(St.SLICE) do out[f] = {} end
    if not tl or not tl.t then return out end
    local first = tl.n
    while first > 0 and tl.t[first] >= from do first = first - 1 end
    for i = first + 1, tl.n do
        if tl.t[i] > to then break end
        out.n = out.n + 1
        for _, f in ipairs(St.SLICE) do out[f][out.n] = tl[f] and tl[f][i] or nil end
    end
    return out
end

return St
