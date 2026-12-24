-- TwichUI Developer Lab: the virtual clock and event runner. Time moves only when told to, in fixed tenths of a second,
-- so a run is the same every time; rewinding is a fresh run replayed up to the earlier time.
local R = TwichUI
local DL = R.DevLab
local Run = {}
Run.__index = Run

DL.TICK = 10          -- ticks per second
DL.LOG_LIMIT = 500
DL.SPEEDS = { 0.25, 0.5, 1, 2, 4, 8 }

local function Ticks(seconds) return math.floor(seconds * DL.TICK + 0.5) end

function DL.NewRun(scenario, opts)
    if type(scenario) == "string" then scenario = DL.scenarios[scenario] end
    if not scenario then return nil, "unknown scenario" end
    opts = opts or {}
    local adapter = DL.adapters[opts.adapter or scenario.adapter]
    if not adapter then return nil, "no adapter " .. tostring(opts.adapter or scenario.adapter) end
    local run = setmetatable({ scenario = scenario, adapter = adapter, speed = 1, playing = false, pending = 0 }, Run)
    run:Reset()
    return run
end

function Run:Log(kind, text, fields)
    local e = fields or {}
    e.t, e.kind, e.text = self.time, kind, text
    local log = self.log
    log[#log + 1] = e
    if #log > DL.LOG_LIMIT then table.remove(log, 1); self.dropped = self.dropped + 1 end
    return e
end

function Run:Guard(what, fn, ...)
    local ok, a = pcall(fn, ...)
    if ok then return a end
    self.errors[#self.errors + 1] = { t = self.time, where = what, err = tostring(a) }
    self:Log("error", what .. ": " .. tostring(a))
end

local function Describe(e)
    local parts = { e.kind }
    for _, k in ipairs({ "unit", "spell", "target", "label", "name", "text" }) do
        if e[k] ~= nil then parts[#parts + 1] = tostring(e[k]) end
    end
    if e.kind == "restrict" then
        for _, k in ipairs({ "auras", "identity", "cooldowns", "power", "health" }) do
            if e[k] ~= nil then parts[#parts + 1] = k .. (e[k] and " hidden" or " readable") end
        end
    elseif e.kind == "combat" then parts[#parts + 1] = e.on and "starts" or "ends" end
    if e.expired then parts[#parts + 1] = "(ran out)" end
    if e.silent then parts[#parts + 1] = "(no event sent)" end
    return table.concat(parts, " ")
end
DL.Describe = Describe

function Run:Deliver(e)
    local ok, err = pcall(self.world.Apply, self.world, e)
    if not ok then
        self.errors[#self.errors + 1] = { t = self.time, where = "world", err = tostring(err) }
        self:Log("error", "world: " .. tostring(err))
        return
    end
    self:Log("event", Describe(e), { event = e.kind, silent = e.silent, raw = e })
    if e.kind == "marker" then return end
    if not e.silent then self:Guard("apply " .. e.kind, self.instance.apply, self.instance, e) end
end

function Run:Reset()
    if self.instance and self.instance.close then pcall(self.instance.close, self.instance) end
    self.tick, self.time, self.cursor, self.pending = 0, 0, 1, 0
    self.log, self.errors, self.dropped = {}, {}, 0
    self.results, self.perf = {}, {}
    self.world = DL.World.New()
    -- the group is there before the feature starts looking, like logging in already grouped
    for _, u in ipairs(self.scenario.units or {}) do
        local e = DL.Copy(u); e.kind = "unit"
        self.world:Apply(e)
    end
    self.instance = self:Guard("start", self.adapter.new, self) or { apply = function() end, tick = function() end, state = function() return {} end }
    self:Process()
end

local function Field(state, path)
    local v = state
    for part in path:gmatch("[^%.]+") do
        if type(v) ~= "table" then return nil end
        v = v[tonumber(part) or part]
    end
    return v
end
DL.Field = Field

function Run:Check(i, c)
    local state = self.instance:state()
    local ok, got
    if c.test then
        local success, a, b = pcall(c.test, state, self.world, self.instance)
        ok, got = success and a and true or false, success and b or tostring(a)
    else
        got = Field(state, c.field)
        local want = c.equals
        if type(want) == "number" and type(got) == "number" then ok = math.abs(got - want) < 0.051
        else ok = got == want end
    end
    local r = { index = i, at = c.at, label = c.label, ok = ok, got = tostring(got), want = c.field and tostring(c.equals) or nil }
    self.results[i] = r
    self:Log("check", (ok and "PASS " or "FAIL ") .. c.label .. (ok and "" or (" (got " .. r.got .. ")")), { ok = ok })
end

-- everything that is due at the current tick: scripted events, aura expiry, the feature's own timers, then checks
function Run:Process()
    local events = self.scenario.events
    while events[self.cursor] and Ticks(events[self.cursor].at) <= self.tick do
        self:Deliver(events[self.cursor])
        self.cursor = self.cursor + 1
    end
    for _, e in ipairs(self.world:Expire()) do self:Deliver(e) end
    self:Guard("tick", self.instance.tick, self.instance)
    for i, c in ipairs(self.scenario.checks or {}) do
        if not self.results[i] and Ticks(c.at) <= self.tick then self:Check(i, c) end
    end
end

function Run:Total() return Ticks(self.scenario.duration) end

function Run:Tick()
    if self.tick >= self:Total() then return false end
    local clock = debugprofilestop   -- the game's millisecond timer; none offline
    local from = clock and clock()
    self.tick = self.tick + 1
    self.time = self.tick / DL.TICK
    self.world.now = self.world.base + self.time
    self:Process()
    if from then
        local ms, p = clock() - from, self.perf
        p.ticks, p.logicMs, p.maxTickMs = (p.ticks or 0) + 1, (p.logicMs or 0) + ms, math.max(p.maxTickMs or 0, ms)
    end
    return true
end

function Run:Seek(seconds)
    local target = math.max(0, math.min(self:Total(), Ticks(seconds)))
    if target < self.tick then
        local playing = self.playing
        self:Reset()
        self.playing = playing
    end
    while self.tick < target do self:Tick() end
end

-- the moments worth stopping at: every event and check, in order
function Run:Stops()
    local seen, out = {}, {}
    local function add(at) local t = Ticks(at); if not seen[t] then seen[t] = true; out[#out + 1] = t end end
    for _, e in ipairs(self.scenario.events) do add(e.at) end
    for _, c in ipairs(self.scenario.checks or {}) do add(c.at) end
    add(self.scenario.duration)
    table.sort(out)
    return out
end

function Run:Step()
    self.playing = false
    for _, t in ipairs(self:Stops()) do
        if t > self.tick then self:Seek(t / DL.TICK) return end
    end
end

function Run:StepBack()
    self.playing = false
    local back = 0
    for _, t in ipairs(self:Stops()) do if t < self.tick then back = t end end
    self:Seek(back / DL.TICK)
end

function Run:Play()
    if self.tick >= self:Total() then self:Reset() end
    self.playing = true
end
function Run:Pause() self.playing = false end

-- elapsed: real seconds since the last frame. Returns true when the shown time moved.
function Run:Update(elapsed)
    if not self.playing then return false end
    self.pending = self.pending + math.min(elapsed, 0.25) * self.speed * DL.TICK
    local moved = false
    while self.pending >= 1 do
        self.pending = self.pending - 1
        if not self:Tick() then self.playing, self.pending = false, 0 break end
        moved = true
    end
    return moved
end

function Run:Finish() self.playing = false; self:Seek(self.scenario.duration) end

function Run:Summary()
    local passed, failed, waiting = 0, 0, 0
    for i in ipairs(self.scenario.checks or {}) do
        local r = self.results[i]
        if not r then waiting = waiting + 1 elseif r.ok then passed = passed + 1 else failed = failed + 1 end
    end
    return { passed = passed, failed = failed, waiting = waiting, errors = #self.errors }
end

function Run:State() return self.instance:state() end

function Run:Close()
    self.playing = false
    if self.instance and self.instance.close then pcall(self.instance.close, self.instance) end
end
