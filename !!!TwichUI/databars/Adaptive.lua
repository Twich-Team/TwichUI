-- The adaptive instrument chooses a presentation. Experience owns context,
-- Adventure owns run history, and ordinary Databar sources own the readings.
local R = TwichUI
local D = R.Databars
local A = {}
D.Adaptive = A

A.contexts = {
    { "encounter", "Boss encounter", "adaptiveEncounter" }, { "raid", "Raid", "adaptiveRaid" },
    { "dungeon", "Dungeon", "adaptiveDungeon" }, { "navigation", "Navigation", "adaptiveNavigation" },
    { "transport", "Boats and zeppelins", "adaptiveTransport" }, { "city", "City or rest area", "adaptiveCity" },
    { "world", "Open world", "adaptiveWorld" }, { "activity", "Battleground or other activity", "adaptiveActivity" },
}
A.display = { { "adaptiveSubzone", "Subzone" }, { "adaptiveCoordinates", "Coordinates" },
    { "adaptiveProgress", "Boss progress" }, { "adaptiveElapsed", "Elapsed time" }, { "adaptiveDeaths", "Deaths" }, { "adaptiveTransit", "Transport countdown" },
    { "adaptiveTransitMarker", "Estimate marker (~)" }, { "adaptiveTransitProvider", "Voyager add-on timings" },
    { "adaptiveTransitGuild", "Share timings with guild" }, { "adaptiveReal", "Undermine Real reminder" } }
A.REAL_GRACE = 0.8   -- time for autoloot to take it before anything is said
A.distances = { near = 40, normal = 75, far = 150 }
A.modes, A.fallbacks = { auto = true, fallback = true }, { zone = true, local_clock = true, money = true, text = true }
local contexts = {}
for _, row in ipairs(A.contexts) do A.modes[row[1]], contexts[row[1]] = true, row end

function A.Resolve(instance, state, transport, navigation)
    if contexts[instance.adaptiveMode] or instance.adaptiveMode == "fallback" then return instance.adaptiveMode end
    state = state or {}
    local activity = state.activity
    if activity == "battleground" or activity == "arena" then activity = "activity" end
    local function Eligible(id)
        local row = contexts[id]
        return row and instance[row[3]] ~= "off" and (id == activity or id == "encounter" and state.encounter
            or id == "navigation" and navigation
            or id == "world" and activity == "city"
            or id == "transport" and transport and (activity == "city" or activity == "world" or activity == "unknown"))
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

local TRANSPORT_ICONS = { boat = "forged_context_boat", zeppelin = "forged_context_zeppelin",
    airship = "forged_context_zeppelin", tram = "forged_context_exploration" }
A.SOUND = "TwichUI Notification"
local SOURCES = { fresh = "Seen by you", synced = "From Voyager", estimated = "Estimated from an earlier sighting",
    uncertain = "Too old to count down", unknown = "Ride it once to start timing" }

local function TransportValue(instance, transport)
    if instance.adaptiveTransit == "off" then return end
    if not transport.seconds then return "Timing unknown" end
    local mark = transport.approx and instance.adaptiveTransitMarker ~= "off" and "~" or ""
    local verb = transport.phase == "boarding" and "Departs in " or "Arrives in "
    return verb .. mark .. Duration(transport.seconds)
end

function A.Presentation(instance, mode, state, samples, run, transport, navigation)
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
    if mode == "navigation" then
        model.action, model.glyph = "map", true
        if navigation then
            model.title, model.icon = navigation.text, navigation.icon
            model.navigation = { arrow = navigation.arrow, sample = navigation.sample }
            model.rows[1] = { label = "Destination", value = navigation.destination }
        else
            model.title, model.icon = "No destination", "forged_context_exploration"
        end
    elseif mode == "transport" then
        local city = state.activity == "city"
        model.action, model.inlineSearch = city and "search" or "map", city or nil
        if transport then
            model.title, model.icon = transport.destination, TRANSPORT_ICONS[transport.kind]
            model.glyph = transport.kind ~= "tram"
            model.emphasis = transport.warning or nil
            model.phase = transport.phase
            local value = TransportValue(instance, transport)
            if value then Add("Status", value); compact[#compact + 1] = value end
            for index, other in ipairs(transport.alternates or {}) do
                if index > 3 then break end
                local when = other.seconds and (other.phase == "boarding" and "departs " or "arrives ")
                    .. (other.approx and "~" or "") .. Duration(other.seconds) or "timing unknown"
                model.rows[#model.rows + 1] = { label = other.destination, value = when }
            end
            local heard = transport.source == "guild" and "From your guild"
                or transport.source == "voyager" and "From a Voyager user"
                or transport.source == "unconfirmed" and "Unconfirmed, from Voyager players"
            model.note = transport.confidence ~= "uncertain" and heard or SOURCES[transport.confidence]
        else
            model.title, model.icon, model.glyph = "No transport nearby", "forged_context_boat", true
        end
    elseif mode == "world" then
        model.title, model.icon, model.action = name or "Open world", "forged_context_exploration", "map"
        if instance.adaptiveSubzone ~= "off" and location and location.subzone ~= name then Add("Subzone", location.subzone) end
        if instance.adaptiveCoordinates ~= "off" and Data(samples.coordinates) then
            local coordinates = D.Present({ provider = "coordinates" }, samples.coordinates)
            Add("Coordinates", coordinates)
            compact[#compact + 1] = coordinates
        end
    elseif mode == "city" then
        model.title, model.icon, model.action = name or "Rest area", "forged_context_city", "search"
        model.inlineSearch, model.glyph = true, true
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

-- The reminder that stands in for the dungeon's readings for a while. The run keeps being tracked underneath.
function A.Reminder(model, notice)
    model.title = notice.available and "Undermine Real Available" or "Check for Undermine Real"
    model.text, model.short = model.title, notice.available and "Real Available" or "Check for Real"
    model.compact = model.short
    model.coin, model.icon = true, "coins"
    model.metrics, model.note = nil, nil
    model.rows = { { label = "Currency", value = "Tarnished Undermine Real" } }
    if notice.boss then model.rows[2] = { label = "Boss", value = notice.boss } end
    return model
end

-- Only a dungeon centerpiece following the context on its own may show it.
local function WantsReal(instance)
    return instance.adaptiveReal ~= "off" and instance.adaptiveDungeon ~= "off"
        and not contexts[instance.adaptiveMode] and instance.adaptiveMode ~= "fallback"
end

local function Watch(instance, deliver)
    local context = R.Experience.Context
    local owner, state, mode = {}, {}, nil
    local stops, samples, run, stopRun = {}, {}, nil, nil
    local updating, last, current, subscribing = nil, nil, nil, true
    local transport, phase, contextState, navigation
    local loot = WantsReal(instance) and R.ReminderLoot
    local grace, stopped
    local function Publish()
        if stopped or updating or not mode then return end
        local model = A.Presentation(instance, mode, state, samples, run, transport, navigation)
        local notice = loot and mode == "dungeon" and state.activity == "dungeon" and loot.Notice()
        if notice and not state.combat and not state.encounter then
            local wait = notice.at + A.REAL_GRACE - GetTime()
            if wait <= 0 then A.Reminder(model, notice)
            elseif not grace then grace = C_Timer.NewTimer(wait, function() grace = nil; Publish() end) end
        end
        local identity = table.concat({ model.context, model.text, model.note or "", tostring(model.emphasis),
            model.coin and model.rows[2] and model.rows[2].value or "",
            model.navigation and tostring(model.navigation.arrow) .. model.icon .. model.rows[1].value or "" }, "\n")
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
        state, updating, contextState = newState, true, newState
        mode = A.Resolve(instance, state, transport, navigation)
        local keys = {}
        if mode == "fallback" then
            local provider = A.FallbackProvider(instance)
            if provider ~= "text" then keys[provider] = D.providers[provider].source end
        elseif mode ~= "encounter" and mode ~= "transport" and mode ~= "navigation" then keys.zone = "location" end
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
    -- the transport service runs only while this centerpiece could show it
    local wayfarer = observeContext and instance.adaptiveTransport ~= "off" and R.Wayfarer
    if wayfarer and wayfarer.Listen then
        wayfarer.Listen(owner, function(value)
            local appeared = (value == nil) ~= (transport == nil)
            transport = value
            -- one quiet cue when boarding starts and one when departure is close, never repeated for a sailing
            local cue = value and (value.warning and "warning" or value.phase == "boarding" and "boarding")
            if cue and instance.adaptiveTransitSound == "on" then
                local id = cue .. value.route
                if phase ~= id and R.Experience.Audio then phase = id; R.Experience.Audio.Play("notification", A.SOUND, "databars") end
            end
            if appeared and contextState then Changed(contextState) else Publish() end
        end, { distance = A.distances[instance.adaptiveTransitDistance or "normal"],
            warning = instance.adaptiveTransitWarning == "off" and -1 or tonumber(instance.adaptiveTransitWarning) or 30,
            provider = instance.adaptiveTransitProvider ~= "off", guild = instance.adaptiveTransitGuild ~= "off" })
    end
    -- the next step takes the centerpiece while navigation is open
    local steps = observeContext and instance.adaptiveNavigation ~= "off" and R.NavStep
    if steps then
        steps.Listen(owner, function(value)
            local appeared = (value == nil) ~= (navigation == nil)
            navigation = value
            if appeared and contextState then Changed(contextState) else Publish() end
        end)
    end
    if loot then
        loot.Listen(owner, Publish)
        -- a kill from before this centerpiece was shown (the bar was rebuilt)
        Publish()
    end
    subscribing = nil
    return function()
        stopped = true
        if grace then grace:Cancel(); grace = nil end
        if loot then loot.Forget(owner) end
        if wayfarer and wayfarer.Forget then wayfarer.Forget(owner) end
        if steps then steps.Forget(owner) end
        if observeContext then context.Forget(owner) end
        for _, stop in pairs(stops) do stop() end
        if stopRun then stopRun() end
    end, current
end

function A.Preview(instance, mode)
    -- samples of the reminder: made up here, never read from or written to the character's own record
    if mode == "real" or mode == "real_found" then
        local sample = A.Preview(instance, "dungeon")
        A.Reminder(sample.data, { available = mode == "real_found", boss = "Taragaman the Hungerer" })
        return sample
    end
    local samples = { zone = { status = "ready", data = { zone = "Durotar", subzone = "Valley of Trials" } },
        coordinates = { status = "ready", data = { x = .425, y = .382 } }, elapsed = { status = "ready", data = { now = 144 } },
        money = { status = "ready", data = { copper = 2483612 } },
        local_clock = { status = "ready", data = { hour = 8, minute = 55 } } }
    if mode == "city" then samples.zone.data.zone = "Orgrimmar"
    elseif mode == "activity" then samples.zone.data.zone = "Warsong Gulch" end
    local transport = mode == "transport" and { phase = "near", kind = "zeppelin", destination = "Undercity",
        seconds = 84, confidence = "fresh", alternates = { { destination = "Grom'gol", seconds = 201, phase = "near" } } } or nil
    if mode == "activity" then samples.honor = { status = "ready", data = { honor = 127 } } end
    local state = { activity = mode == "activity" and "battleground" or mode, encounter = mode == "encounter" and { name = "Taragaman the Hungerer", started = 72 } or nil }
    local run = (mode == "dungeon" or mode == "raid") and { name = mode == "raid" and "Molten Core" or "Ragefire Chasm",
        killed = 2, required = mode == "raid" and 10 or 4, deaths = "1", time = "17:32" } or nil
    local navigation = mode == "navigation" and { text = "Walk to the zeppelin tower", destination = "Undercity",
        icon = "forged_context_exploration", arrow = true, sample = true } or nil
    local data = A.Presentation(instance, mode, state, samples, run, transport, navigation)
    if data.bossHealth then data.healthSample = 64 end
    return { status = "ready", data = data }
end

D.RegisterProvider("adaptive_centerpiece", { label = "Adaptive Centerpiece", category = "Information", observe = Watch,
    format = function(_, data) return data.text end, compact = function(data)
        if data then return data.compact, data.short, data.title end
    end })
