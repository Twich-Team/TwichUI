-- The Living Forge: one place where anything eases. A tween belongs to an owner and a channel ("light", "press",
-- "travel"): one runs on each at a time, and a new one replaces it unless it ranks lower. One OnUpdate, only while
-- something moves. What the client can run itself (a button's press, a bar's fade) stays an AnimationGroup.
--
--   M.Play(owner, channel, { from, to, duration, apply = fn(owner, value), done = fn(owner, finished), ease,
--                            delay, rank, moves = true (something travels: skipped with reduced motion),
--                            loop = true (there and back until cancelled; a budgeted, decorative thing) })
--                            budgeted = true uses the same quota for a decorative one-shot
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

-- An incoming point circles less and less far from its destination.
-- t=0 preserves the entry point and t=1 lands exactly at the centre.
function M.Converge(x,y,t,turns)
    local a = t*t*turns*2*pi
    local c,s = cos(a),sin(a)
    return (x*c-y*s)*(1-t), (x*s+y*c)*(1-t)
end

local active, count = {}, 0
local owners = setmetatable({}, { __mode = "k" })
local free = {}
local driver, Step
local loops, budgeted, paused = 0, 0, 0
M.stats = { started = 0, finished = 0, cancelled = 0, replaced = 0, refused = 0, skipped = 0 }

local function UpdateDriver()
    if count==paused then
        if driver then driver:SetScript("OnUpdate",nil) end
    elseif count-paused==1 then
        driver=driver or CreateFrame("Frame")
        driver:SetScript("OnUpdate",Step)
    end
end

local function Release(t)
    local channels = owners[t.owner]
    if channels and channels[t.channel] == t then channels[t.channel] = nil end
    if t.loop then loops = loops - 1 end
    if t.budgeted then budgeted = budgeted - 1 end
    if t.paused then paused=paused-1 end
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
    if count==paused then UpdateDriver() end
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

Step = function(_, elapsed)
    if elapsed > M.MAX_STEP then elapsed = M.MAX_STEP end
    local pt = R.Perf.on and R.Perf.Start("experience.motion")
    -- backwards, so that one ending (or starting another) does not make us skip or repeat one
    for i = count, 1, -1 do
        local t = active[i]
        if t then
            local owner = t.owner
            if owner.IsVisible and not owner:IsVisible() then
                -- out of sight there is nothing to watch: a loop stops, anything else is where it was going
                if not t.clock and not t.loop then Call(t.apply, owner, t.to) End(t, true) else End(t, false) end
            elseif t.paused then
                -- held where it is until somebody lets it go
            elseif t.clock then
                -- Functional preview clocks share the driver but are independent
                -- of decorative duration, loop quotas and reduced motion.
                local ok,keep = pcall(t.apply,owner,elapsed*(t.rate or 1))
                if not ok then R.Fault("motion clock",keep) end
                if (not ok or keep==false) and t.owner==owner then End(t,ok) end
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
    local reserve = spec.loop or spec.budgeted
    if reserve then
        if Reduced() then M.stats.skipped = M.stats.skipped + 1 return false, "reduced" end
        if budgeted - (old and old.budgeted and 1 or 0) >= view.loops then
            M.stats.refused = M.stats.refused + 1
            return false, "budget"
        end
    end
    if old then M.stats.replaced = M.stats.replaced + 1 End(old, false) end
    local duration = (spec.duration or 0.15) * view.time
    local from, to = spec.from or 0, spec.to or 1
    -- reduced motion: nothing travels or grows; a change of light stays, but brief
    if Reduced() then
        if spec.moves then duration = 0 else duration = math.min(duration, 0.12) end
    end
    if spec.clock then duration=1 end
    if duration <= 0 then
        M.stats.skipped = M.stats.skipped + 1
        Call(spec.apply, owner, to)
        Call(spec.done, owner, true)
        return true
    end
    local t = table.remove(free) or {}
    t.owner, t.channel, t.rank = owner, channel, rank
    t.clock = spec.clock
    t.from, t.to, t.duration, t.time, t.delay = from, to, duration, 0, spec.delay or 0
    t.ease = M.EASE[spec.ease or "out"] or M.EASE.out
    t.apply, t.done, t.loop = spec.apply, spec.done, spec.loop and true or false
    t.budgeted = reserve
    if t.loop then loops = loops + 1 end
    if reserve then budgeted = budgeted + 1 end
    channels = owners[owner]
    if not channels then channels = {} owners[owner] = channels end
    channels[channel] = t
    count = count + 1
    active[count] = t
    M.stats.started = M.stats.started + 1
    if not t.clock then Call(t.apply, owner, from) end
    if count-paused==1 then UpdateDriver() end
    return true
end

-- Return false from tick to retire the clock. Callers own simulated data
-- only. Game cooldowns and adopted aura buttons never use these ticks.
function M.Clock(owner, channel, tick)
    if M.Running(owner,channel) then return end
    return M.Play(owner,channel,{clock=true,rank=M.RANK.functional,apply=tick})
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
    if not t.clock then Call(t.apply, owner, t.to) end
    End(t, true)
end
-- For previews: hold a tween where it is, or run it slower or faster.
function M.Pause(owner, channel, on)
    local t = owners[owner] and owners[owner][channel]
    if not t or (not not t.paused)==(not not on) then return end
    t.paused = on and true or nil
    paused = paused+(on and 1 or -1)
    if paused==count or (not on and paused==count-1) then UpdateDriver() end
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

-- Only unrestricted preview groups are passed here. Play resumes a paused
-- group, while a completed one-shot must never be replayed on resume.
function M.PauseGroups(list, pause)
    if not list then return end
    for _,group in ipairs(list) do
        if pause then
            if group:IsPlaying() then group:Pause() end
        elseif group:IsPaused() then group:Play() end
    end
end

-- Native tracks are built before adoption. The client owns their clock and
-- visibility (including restricted aura buttons). Keep handles on the caller's
-- reusable artwork only, never in the Lua tween driver or the owner registry.
function M.NativeTrack(cache, key, texture, spec)
    local track = cache[key]
    if not track then
        local group = texture:CreateAnimationGroup()
        track = { group=group }
        cache[key] = track
        group:SetLooping(spec.loop or "REPEAT")
        group:SetToFinalAlpha(false)
        if spec.sheet then
            local flip = group:CreateAnimation("FlipBook")
            flip:SetFlipBookRows(spec.sheet.rows)
            flip:SetFlipBookColumns(spec.sheet.columns)
            flip:SetFlipBookFrames(spec.sheet.frames)
            flip:SetFlipBookFrameWidth(0)
            flip:SetFlipBookFrameHeight(0)
            assert(flip:GetFlipBookRows()==spec.sheet.rows and flip:GetFlipBookColumns()==spec.sheet.columns
                and flip:GetFlipBookFrames()==spec.sheet.frames,"Native flipbook layout rejected")
            track.flip = flip
        end
        if spec.dx then track.move = group:CreateAnimation("Translation") end
        if spec.turn then track.turn = group:CreateAnimation("Rotation") end
        if spec.grow then track.scale = group:CreateAnimation("Scale") end
        if spec.from then track.alpha = group:CreateAnimation("Alpha") end
        if spec.peak then
            -- A delayed second Alpha in the same order can write its starting
            -- (peak) value during the first fade, including on every wrap.
            track.alpha:SetOrder(1)
            track.fade = group:CreateAnimation("Alpha")
            track.fade:SetOrder(2)
            if track.move then track.move:SetOrder(2) end
            if track.turn then track.turn:SetOrder(2) end
            if track.scale then
                track.swell = group:CreateAnimation("Scale")
                track.swell:SetOrder(1)
                track.scale:SetOrder(2)
            end
        end
    end
    local seconds, delay = spec.duration, spec.delay or 0
    if spec.sheet then
        assert(track.flip,"FlipBook unavailable")
        track.flip:SetDuration(seconds)
    end
    -- Leave travel in the decay phase. Both orders together still occupy
    -- exactly delay + duration, and the two scales meet at native size.
    local rise = spec.rise or .24
    local travel = track.fade and seconds*(1-rise) or seconds
    local start = track.fade and 0 or delay
    if track.move then
        track.move:SetStartDelay(start)
        track.move:SetOffset(spec.dx,spec.dy)
        track.move:SetSmoothing(spec.smoothing or "IN_OUT")
        track.move:SetDuration(travel)
    end
    if track.turn then
        track.turn:SetStartDelay(start)
        track.turn:SetOrigin("CENTER",spec.orbitX or 0,spec.orbitY or 0)
        track.turn:SetDegrees(spec.turn)
        track.turn:SetSmoothing("IN_OUT")
        track.turn:SetDuration(travel)
    end
    if track.scale then
        local seed=spec.seed or 1
        if track.swell then
            track.swell:SetStartDelay(delay)
            track.swell:SetScaleFrom(seed,seed)
            track.swell:SetScaleTo(1,1)
            track.swell:SetDuration(seconds*rise)
            track.swell:SetSmoothing("IN_OUT")
            seed=1
        end
        if spec.grow and not track.swell and spec.orbitX then
            track.scale:SetOrigin("CENTER",spec.orbitX,spec.orbitY or 0)
        end
        track.scale:SetStartDelay(start)
        track.scale:SetScaleFrom(seed,seed)
        track.scale:SetScaleTo(spec.grow,spec.grow)
        track.scale:SetSmoothing(spec.smoothing or "IN_OUT")
        track.scale:SetDuration(travel)
    end
    if track.alpha then
        track.alpha:SetStartDelay(delay)
        track.alpha:SetFromAlpha(spec.from)
        track.alpha:SetToAlpha(spec.peak or spec.to)
        track.alpha:SetSmoothing("IN_OUT")
        track.alpha:SetDuration(spec.peak and seconds*rise or seconds)
    end
    if track.fade then
        track.fade:SetStartDelay(0)
        track.fade:SetFromAlpha(spec.peak)
        track.fade:SetToAlpha(spec.to)
        track.fade:SetSmoothing("IN_OUT")
        track.fade:SetDuration(seconds*(1-rise))
    end
    return track.group
end
