-- The Living Forge: one place where anything eases. A tween belongs to an owner and a channel ("light", "press",
-- "travel"): one runs on each at a time, and a new one replaces it unless it ranks lower. One OnUpdate, only while
-- something moves. What the client can run itself (a button's press, a bar's fade) stays an AnimationGroup.
--
--   M.Play(owner, channel, { from, to, duration, apply = fn(owner, value), done = fn(owner, finished), ease,
--                            delay, rank, moves = true (something travels: skipped with reduced motion),
--                            loop = true (there and back until cancelled; a budgeted, decorative thing) })
--   M.Cancel(owner [, channel])     stops where it is;  M.Finish(owner, channel) jumps to the end
--   M.Sequence(owner, channel, { spec, spec, ... })
--   M.Number(owner, channel, from, to, duration, show(wholeNumber))
--
-- Look.Motion (the settings window's linear faders) stays as it is; this adds easing, ranking, delay and budgets.

local R = TwichUI
local X = R.Experience
local M = {}
X.Motion = M

M.RANK = { decorative = 1, environment = 2, interaction = 3, functional = 4, warning = 5 }
M.MAX_STEP = 0.1

local sin, cos, exp, pi = math.sin, math.cos, math.exp, math.pi
M.EASE = {
    linear = function(t) return t end,
    ["in"] = function(t) return t * t end,
    out = function(t) return 1 - (1 - t) * (1 - t) end,
    inout = function(t) return t < 0.5 and 2 * t * t or 1 - 2 * (1 - t) * (1 - t) end,
    smooth = function(t) local u = 1 - t return 1 - u * u * u end,          -- quick start, long settle
    overshoot = function(t) local u = t - 1 return 1 + u * u * (2.2 * u + 1.2) end,   -- a few percent past, no more
    spring = function(t) if t >= 1 then return 1 end return 1 - (1 + 8 * t) * exp(-8 * t) * (1 - t) end,
    there = function(t) return (1 - cos(t * pi * 2)) / 2 end,               -- out and back once
}

-- A point on the curve from a to b that bows towards c.
function M.Curve(a, c, b, t)
    local u = 1 - t
    return u * u * a + 2 * u * t * c + t * t * b
end

local active, count = {}, 0
local owners = setmetatable({}, { __mode = "k" })
local free = {}
local driver
local loops = 0
M.stats = { started = 0, finished = 0, cancelled = 0, replaced = 0, refused = 0, skipped = 0 }

local function Release(t)
    local channels = owners[t.owner]
    if channels and channels[t.channel] == t then channels[t.channel] = nil end
    if t.loop then loops = loops - 1 end
    for i = 1, count do
        if active[i] == t then
            active[i] = active[count]
            active[count] = nil
            count = count - 1
            break
        end
    end
    t.owner, t.apply, t.done, t.paused, t.rate = nil, nil, nil, nil, nil
    free[#free + 1] = t
    if count == 0 and driver then driver:SetScript("OnUpdate", nil) end
end

local function Call(fn, ...)
    if not fn then return true end
    local ok, err = pcall(fn, ...)
    if not ok then R.Fault("motion", err) end
    return ok
end

local function End(t, finished)
    local owner, done = t.owner, t.done
    Release(t)
    if finished then M.stats.finished = M.stats.finished + 1 else M.stats.cancelled = M.stats.cancelled + 1 end
    Call(done, owner, finished)
end

local function Step(_, elapsed)
    if elapsed > M.MAX_STEP then elapsed = M.MAX_STEP end
    local pt = R.Perf.on and R.Perf.Start("experience.motion")
    -- backwards, so that one ending (or starting another) does not make us skip or repeat one
    for i = count, 1, -1 do
        local t = active[i]
        if t then
            local owner = t.owner
            if owner.IsVisible and not owner:IsVisible() then
                -- out of sight there is nothing to watch: a loop stops, anything else is where it was going
                if not t.loop then Call(t.apply, owner, t.to) End(t, true) else End(t, false) end
            elseif t.paused then
                -- held where it is until somebody lets it go
            elseif t.delay > 0 then
                t.delay = t.delay - elapsed
            else
                t.time = t.time + elapsed * (t.rate or 1)
                local p = t.time / t.duration
                if t.loop then p = p % 1 elseif p > 1 then p = 1 end
                local k = t.ease(p)
                if not Call(t.apply, owner, t.from + (t.to - t.from) * k) then
                    End(t, false)
                elseif p >= 1 and not t.loop then
                    End(t, true)
                end
            end
        end
    end
    if pt then R.Perf.Stop(pt) end
end

local function Reduced() return X.Reduced() end

function M.Play(owner, channel, spec)
    local channels = owners[owner]
    local old = channels and channels[channel]
    local rank = spec.rank or M.RANK.interaction
    if old and rank < old.rank then M.stats.refused = M.stats.refused + 1 return false, "rank" end
    local view = X.Resolve()
    if spec.loop then
        if Reduced() then M.stats.skipped = M.stats.skipped + 1 return false, "reduced" end
        if loops - (old and old.loop and 1 or 0) >= view.loops then M.stats.refused = M.stats.refused + 1 return false, "budget" end
    end
    if old then M.stats.replaced = M.stats.replaced + 1 End(old, false) end
    local duration = (spec.duration or 0.15) * view.time
    local from, to = spec.from or 0, spec.to or 1
    -- reduced motion: nothing travels or grows; a change of light stays, but brief
    if Reduced() then
        if spec.moves then duration = 0 else duration = math.min(duration, 0.12) end
    end
    if duration <= 0 then
        M.stats.skipped = M.stats.skipped + 1
        Call(spec.apply, owner, to)
        Call(spec.done, owner, true)
        return true
    end
    local t = table.remove(free) or {}
    t.owner, t.channel, t.rank = owner, channel, rank
    t.from, t.to, t.duration, t.time, t.delay = from, to, duration, 0, spec.delay or 0
    t.ease = M.EASE[spec.ease or "out"] or M.EASE.out
    t.apply, t.done, t.loop = spec.apply, spec.done, spec.loop and true or false
    if t.loop then loops = loops + 1 end
    channels = owners[owner]
    if not channels then channels = {} owners[owner] = channels end
    channels[channel] = t
    count = count + 1
    active[count] = t
    M.stats.started = M.stats.started + 1
    Call(t.apply, owner, from)
    if count == 1 then
        driver = driver or CreateFrame("Frame")
        driver:SetScript("OnUpdate", Step)
    end
    return true
end

function M.Cancel(owner, channel)
    local channels = owners[owner]
    if not channels then return end
    if channel then
        if channels[channel] then End(channels[channel], false) end
        return
    end
    for _, t in pairs(channels) do End(t, false) end
end
function M.Finish(owner, channel)
    local t = owners[owner] and owners[owner][channel]
    if not t then return end
    Call(t.apply, owner, t.to)
    End(t, true)
end
-- For previews: hold a tween where it is, or run it slower or faster.
function M.Pause(owner, channel, on)
    local t = owners[owner] and owners[owner][channel]
    if t then t.paused = on and true or nil end
end
function M.Rate(owner, channel, rate)
    local t = owners[owner] and owners[owner][channel]
    if t then t.rate = rate end
end
function M.Running(owner, channel)
    local channels = owners[owner]
    if not channels then return false end
    if channel then return channels[channel] ~= nil end
    return next(channels) ~= nil
end

-- A number that counts from one value to another: show(value) is called with whole numbers, and only when it changes.
function M.Number(owner, channel, from, to, duration, show)
    local last
    return M.Play(owner, channel, { from = from, to = to, duration = duration, ease = "out", apply = function(_, v)
        v = math.floor(v + 0.5)
        if v ~= last then last = v show(v) end
    end })
end

function M.Sequence(owner, channel, steps, at)
    at = at or 1
    local step = steps[at]
    if not step then return true end
    local spec = {}
    for key, value in pairs(step) do spec[key] = value end
    spec.done = function(who, finished)
        Call(step.done, who, finished)
        if finished then M.Sequence(who, channel, steps, at + 1) end
    end
    return M.Play(owner, channel, spec)
end

function M.StopAll()
    for i = count, 1, -1 do if active[i] then End(active[i], false) end end
end
function M.Count() return count, loops end
-- for tests and previews: the driver by hand
function M.Advance(seconds)
    while seconds > 0 and count > 0 do
        local dt = math.min(seconds, M.MAX_STEP)
        Step(nil, dt)
        seconds = seconds - dt
    end
end
