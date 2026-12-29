-- All live consumers share this event fan-out and the earliest due timer. A source snapshot belongs
-- to its active consumers. Hiding the last view releases both the sample and its wakeups.
local R = TwichUI
local D = R.Databars
local active, events = {}, {}
local timer, deadline
local pumping
local Schedule
local revision = 0
local EVENT_DELAY = 0.05

-- Sources build their own plain data tables. Compare values separately from the sampling time.
local function Same(a, b)
    if a == b then return true end
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for key, value in pairs(a) do if not Same(value, b[key]) then return false end end
    for key in pairs(b) do if a[key] == nil then return false end end
    return true
end

local function Call(listener, snapshot)
    local ok, err = pcall(listener, snapshot)
    if not ok then R.Fault("databar listener", err) end
end

local function Publish(entry, status, data, reason, now)
    local old = entry.snapshot
    if old and old.status == status and old.reason == reason and Same(old.data, data) then return end
    revision = revision + 1
    local snapshot = { key = entry.key, source = entry.source.id, provenance = entry.source.provenance,
        selection = entry.selection, status = status, reason = reason, data = data,
        revision = revision, changedAt = now }
    entry.snapshot = snapshot
    local deliveries = {}
    for consumer in pairs(entry.consumers) do deliveries[#deliveries + 1] = consumer end
    for _, consumer in ipairs(deliveries) do
        if entry.snapshot ~= snapshot then return end
        local listener = entry.consumers[consumer]
        if listener then Call(listener, snapshot) end
    end
end

local function Read(entry, now)
    local source = entry.source
    local status, data, reason, delay
    if source.watch and not entry.stopWatching then
        entry.stopWatching = source.watch(entry.selection, function()
            if active[entry.key] == entry then
                local due = GetTime() + EVENT_DELAY
                entry.due = entry.due and math.min(entry.due, due) or due
                Schedule()
            end
        end)
    end
    if source.world and not R.Life.InWorld() then
        status, reason = "loading", "enter-world"
    elseif source.available and not source.available() then
        status, reason = "unavailable", "missing-api"
    else
        local ok
        ok, status, data, reason, delay = pcall(source.read, entry.selection, entry.state)
        if not ok then
            R.Fault("databar source " .. source.id, status)
            status, data, reason = "unavailable", nil, "read-failed"
        end
        delay = D.Number(delay) or source.interval
    end
    if status ~= "ready" and not D.statusLabels[status] then
        status, data, reason = "unavailable", nil, "invalid-snapshot"
    end
    entry.nextRead = delay and now + math.max(EVENT_DELAY, delay)
    entry.sampledAt = now
    if R.Perf.on then R.Perf.Count("databars.read") end
    Publish(entry, status, data, reason, now)
end

local function Wake()
    timer, deadline, pumping = nil, nil, true
    local now, due = GetTime(), {}
    if R.Perf.on then R.Perf.Count("databars.wake") end
    for _, entry in pairs(active) do
        if (entry.due and entry.due <= now) or (entry.nextRead and entry.nextRead <= now) then
            due[#due + 1] = entry
        end
    end
    for _, entry in ipairs(due) do
        if active[entry.key] == entry then
            entry.due = nil
            Read(entry, now)
        end
    end
    pumping = false
    Schedule()
end

Schedule = function()
    if pumping then return end
    local first
    for _, entry in pairs(active) do
        local at = entry.due
        if entry.nextRead and (not at or entry.nextRead < at) then at = entry.nextRead end
        if at and (not first or at < first) then first = at end
    end
    if first == deadline then return end
    if timer then timer:Cancel() end
    deadline = first
    timer = first and C_Timer.NewTimer(math.max(0, first - GetTime()), Wake)
end

local function Mark(event, ...)
    local group = events[event]
    local now = GetTime()
    local at, invalidated = now + EVENT_DELAY, nil
    for entry, filter in pairs(group.entries) do
        local refresh, status, reason = true
        if filter ~= true then refresh, status, reason = filter(entry.selection, entry.state, ...) end
        if refresh then
            entry.due = entry.due and math.min(entry.due, at) or at
            if status then
                invalidated = invalidated or {}
                invalidated[#invalidated + 1] = { entry, status, reason }
            end
        end
    end
    -- A restriction event may invalidate a sample immediately. Clear it without asking the game
    -- for fresh data inside the event, where the restriction is not necessarily in force yet.
    if invalidated then
        for _, change in ipairs(invalidated) do
            local entry = change[1]
            if active[entry.key] == entry then
                Publish(entry, change[2], nil, change[3], now)
            end
        end
    end
    Schedule()
end

local function Listen(entry, event, filter)
    local group = events[event]
    if not group then
        local function Dispatch(...) Mark(event, ...) end
        group = { handler = Dispatch, entries = {} }
        events[event] = group
        R:On(event, Dispatch)
    end
    group.entries[entry] = filter
    entry.events[event] = true
end

local function Release(entry, consumer)
    entry.consumers[consumer] = nil
    if next(entry.consumers) then return end
    active[entry.key] = nil
    if entry.stopWatching then entry.stopWatching() end
    for event in pairs(entry.events) do
        local group = events[event]
        group.entries[entry] = nil
        if not next(group.entries) then
            R:Off(event, group.handler)
            events[event] = nil
        end
    end
    Schedule()
end

-- The caller may paint the cached result immediately. A first read happens on the shared timer.
-- The returned function is idempotent and must be called on hide, reconfiguration or teardown.
local function Subscribe(key, source, selection, listener)
    assert(type(listener) == "function", "A databar subscription requires a callback")
    local entry = active[key]
    if not entry then
        entry = { key = key, selection = selection, source = source, state = {},
            consumers = {}, events = {}, due = GetTime() }
        active[key] = entry
        for event, filter in pairs(source.events or {}) do Listen(entry, event, filter) end
        if source.world then
            Listen(entry, "PLAYER_ENTERING_WORLD", true)
            Listen(entry, "PLAYER_LEAVING_WORLD", true)
        end
    end
    local consumer = {}
    entry.consumers[consumer] = listener
    Schedule()
    local function Unsubscribe()
        if entry.consumers[consumer] then Release(entry, consumer) end
    end
    return Unsubscribe, entry.snapshot
end

function D.SubscribeSource(id, listener)
    local source = D.sources[id]
    if source then return Subscribe(id, source, nil, listener) end
end

function D.Subscribe(instance, listener)
    local provider = D.providers[instance.provider]
    if not provider then return end
    if provider.observe then return provider.observe(instance, listener) end
    local key, selection = D.SourceKey(provider, instance)
    if key then return Subscribe(key, D.sources[provider.source], selection, listener) end
end

-- A tooltip can inspect freshness without causing a read or a repaint.
function D.Peek(instance)
    local provider = D.providers[instance.provider]
    local entry = provider and active[D.SourceKey(provider, instance)]
    if entry then return entry.snapshot, entry.sampledAt end
end
