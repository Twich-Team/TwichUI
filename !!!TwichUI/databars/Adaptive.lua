-- The adaptive instrument chooses a presentation. Experience owns context,
-- Adventure owns run history, and ordinary Databar sources own the readings.
local R = TwichUI
local D = R.Databars
local A = {}
D.Adaptive = A

A.contexts = {
    { "encounter", "Boss encounter", "adaptiveEncounter" }, { "raid", "Raid", "adaptiveRaid" },
    { "dungeon", "Dungeon", "adaptiveDungeon" }, { "city", "City or rest area", "adaptiveCity" },
    { "world", "Open world", "adaptiveWorld" }, { "activity", "Battleground or other activity", "adaptiveActivity" },
}
A.display = { { "adaptiveSubzone", "Subzone" }, { "adaptiveCoordinates", "Coordinates" },
    { "adaptiveProgress", "Boss progress" }, { "adaptiveElapsed", "Elapsed time" }, { "adaptiveDeaths", "Deaths" } }
A.modes, A.fallbacks = { auto = true, fallback = true }, { zone = true, local_clock = true, money = true, text = true }
local contexts = {}
for _, row in ipairs(A.contexts) do A.modes[row[1]], contexts[row[1]] = true, row end

function A.Resolve(instance, state)
    if contexts[instance.adaptiveMode] or instance.adaptiveMode == "fallback" then return instance.adaptiveMode end
    state = state or {}
    local activity = state.activity
    if activity == "battleground" or activity == "arena" then activity = "activity" end
    local function Eligible(id)
        local row = contexts[id]
        return row and instance[row[3]] ~= "off" and (id == activity or id == "encounter" and state.encounter
            or id == "world" and activity == "city")
    end
    if Eligible(instance.adaptivePriority) then return instance.adaptivePriority end
    for _, row in ipairs(A.contexts) do if Eligible(row[1]) then return row[1] end end
    return "fallback"
end

D.RegisterSource("adaptive_elapsed", { provenance = "GetTime", interval = 1,
    read = function() return "ready", { now = GetTime() } end })

local function Data(snapshot)
    return snapshot and snapshot.status == "ready" and snapshot.data or nil
end

local function Duration(seconds)
    local whole = math.max(0, math.floor(seconds))
    return ("%d:%02d"):format(math.floor(whole / 60), whole % 60)
end

local fallbackActions = { zone = "map", money = "gold", local_clock = "calendar", text = "details" }
function A.FallbackProvider(instance)
    return A.fallbacks[instance.adaptiveFallback] and instance.adaptiveFallback or "zone"
end

function A.Presentation(instance, mode, state, samples, run)
    local location = Data(samples.zone)
    local name = location and location.zone
    local row = contexts[mode]
    local model = { context = mode, contextLabel = row and row[2] or "Static fallback", rows = {} }
    local pieces, compact = {}, {}
    local function Add(label, value)
        if value ~= nil and value ~= "" then
            model.rows[#model.rows + 1] = { label = label, value = value }
            pieces[#pieces + 1] = value
        end
    end
    if mode == "world" then
        model.title, model.icon, model.action = name or "Open world", "forged_context_exploration", "map"
        if instance.adaptiveSubzone ~= "off" and location and location.subzone ~= name then Add("Subzone", location.subzone) end
        if instance.adaptiveCoordinates ~= "off" and Data(samples.coordinates) then
            local coordinates = D.Present({ provider = "coordinates" }, samples.coordinates)
            Add("Coordinates", coordinates)
            compact[#compact + 1] = coordinates
        end
    elseif mode == "city" then
        model.title, model.icon, model.action = name or "Rest area", "forged_context_city", "search"
        model.inlineSearch = true
    elseif mode == "dungeon" or mode == "raid" then
        if run and run.kind and run.kind ~= mode then run = nil end
        model.title, model.icon, model.action = run and run.name or name or row[2], mode == "raid" and "forged_context_raid" or "forged_context_dungeon", "dungeon_map"
        if run then
            model.metrics = {}
            local function Metric(icon, value)
                model.metrics[#model.metrics + 1] = { icon = icon, value = value }
            end
            if instance.adaptiveProgress ~= "off" and D.Number(run.killed) and D.Number(run.required) and run.required > 0 then
                local progress = ("%d/%d"):format(run.killed, run.required)
                Add("Bosses", progress .. " bosses")
                compact[#compact + 1] = progress
                Metric("boss", progress)
            end
            if instance.adaptiveElapsed ~= "off" and run.time then
                Add("Elapsed", run.time)
                compact[#compact + 1] = run.time
                Metric("clock", run.time)
            end
            if instance.adaptiveDeaths ~= "off" and run.deaths then
                local deaths = tostring(run.deaths)
                Add("Your deaths", deaths .. (deaths == "1" and " death" or " deaths"))
                compact[#compact + 1] = deaths .. "d"
                Metric("death", deaths)
            end
            if not run.required or run.required == 0 then model.note = "Boss progress is unavailable for this instance." end
        else model.note = "Adventure Center has no tracked run here." end
    elseif mode == "encounter" then
        local encounter, clock = state.encounter, Data(samples.elapsed)
        model.title, model.icon, model.action = encounter and encounter.name or "Boss encounter", "dungeon", "dungeon_map"
        -- The renderer reads the health itself: the game hides the number from addons, so it never enters the model.
        model.bossHealth = encounter ~= nil or nil
        if instance.adaptiveElapsed ~= "off" and encounter and encounter.started and clock then
            Add("Elapsed", Duration(clock.now - encounter.started))
        end
        if not encounter then model.note = "There is no active encounter." end
    elseif mode == "activity" then
        model.title, model.icon, model.action = name or "Activity", "forged_honor_earned", "map"
        if state.activity == "battleground" then
            local score = Data(samples.honor)
            if score then
                local value = tostring(score.honor)
                Add("Honor this battleground", value .. " honor")
                model.metrics = { { icon = "honor", value = "+" .. value .. " Honor" } }
            else model.note = "Match honor is unavailable from the live scoreboard." end
        end
    else
        local provider = A.FallbackProvider(instance)
        model.action = fallbackActions[provider]
        if provider == "text" then model.title = instance.text or "Adaptive Centerpiece"
        elseif Data(samples[provider]) then
            model.title = D.Present({ provider = provider, format = provider == "money" and "compact" or nil }, samples[provider])
        else model.title = D.providers[provider].label; model.note = "The selected fallback reading is unavailable." end
        model.icon = provider == "money" and "coins" or provider == "local_clock" and "clock" or "location"
    end
    model.text = #pieces > 0 and (model.title .. "  ·  " .. table.concat(pieces, "  ·  ")) or model.title
    model.compact = #compact > 0 and (model.title .. " · " .. table.concat(compact, " · ")) or model.title
    model.short = compact[1] and (model.title .. " · " .. compact[1]) or model.title
    return model
end

local function Watch(instance, deliver)
    local context = R.Experience.Context
    local owner, state, mode = {}, {}, nil
    local stops, samples, run, stopRun = {}, {}, nil, nil
    local updating, last, current, subscribing = nil, nil, nil, true
    local function Publish()
        if updating or not mode then return end
        local model = A.Presentation(instance, mode, state, samples, run)
        local identity = table.concat({ model.context, model.text, model.note or "" }, "\n")
        if last ~= identity then
            last, current = identity, { status = "ready", data = model }
            if not subscribing then deliver(current) end
        end
    end
    local function Use(key, source)
        if stops[key] then return end
        stops[key], samples[key] = D.SubscribeSource(source, function(sample) samples[key] = sample; Publish() end)
    end
    local function Changed(newState)
        state, updating = newState, true
        mode = A.Resolve(instance, state)
        local keys = {}
        if mode == "fallback" then
            local provider = A.FallbackProvider(instance)
            if provider ~= "text" then keys[provider] = D.providers[provider].source end
        elseif mode ~= "encounter" then keys.zone = "location" end
        if mode == "activity" and state.activity == "battleground" and D.sources.battleground_honor then
            keys.honor = "battleground_honor"
        end
        if mode == "world" and instance.adaptiveCoordinates ~= "off" then keys.coordinates = "coordinates" end
        if mode == "encounter" and state.encounter and state.encounter.started and instance.adaptiveElapsed ~= "off" then
            keys.elapsed = "adaptive_elapsed"
        end
        for key, stop in pairs(stops) do
            if not keys[key] then stop(); stops[key], samples[key] = nil, nil end
        end
        for key, source in pairs(keys) do Use(key, source) end
        local broker = R.Adventure and R.Adventure.Broker
        local track = (mode == "dungeon" or mode == "raid") and state.activity == mode and broker and broker.ObserveTracker
        if track and not stopRun then
            stopRun = broker.ObserveTracker(function(data) run = data; Publish() end, true)
        elseif not track and stopRun then stopRun(); run, stopRun = nil, nil end
        updating = nil
        Publish()
    end
    local observeContext = instance.adaptiveMode ~= "fallback"
    if observeContext then context.Listen(owner, Changed) else Changed({}) end
    subscribing = nil
    return function()
        if observeContext then context.Forget(owner) end
        for _, stop in pairs(stops) do stop() end
        if stopRun then stopRun() end
    end, current
end

function A.Preview(instance, mode)
    local samples = { zone = { status = "ready", data = { zone = "Durotar", subzone = "Valley of Trials" } },
        coordinates = { status = "ready", data = { x = .425, y = .382 } }, elapsed = { status = "ready", data = { now = 144 } },
        money = { status = "ready", data = { copper = 2483612 } },
        local_clock = { status = "ready", data = { hour = 8, minute = 55 } } }
    if mode == "city" then samples.zone.data.zone = "Orgrimmar"
    elseif mode == "activity" then samples.zone.data.zone = "Warsong Gulch" end
    if mode == "activity" then samples.honor = { status = "ready", data = { honor = 127 } } end
    local state = { activity = mode == "activity" and "battleground" or mode, encounter = mode == "encounter" and { name = "Taragaman the Hungerer", started = 72 } or nil }
    local run = (mode == "dungeon" or mode == "raid") and { name = mode == "raid" and "Molten Core" or "Ragefire Chasm",
        killed = 2, required = mode == "raid" and 10 or 4, deaths = "1", time = "17:32" } or nil
    local data = A.Presentation(instance, mode, state, samples, run)
    if data.bossHealth then data.healthSample = 64 end
    return { status = "ready", data = data }
end

D.RegisterProvider("adaptive_centerpiece", { label = "Adaptive Centerpiece", category = "Information", observe = Watch,
    format = function(_, data) return data.text end, compact = function(data)
        if data then return data.compact, data.short, data.title end
    end })
