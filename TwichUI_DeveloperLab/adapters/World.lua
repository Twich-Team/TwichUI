-- TwichUI Developer Lab: the group and encounter itself. It is the made-up unit frames and boss for recordings, and the
-- base a future unit frame or encounter feature can be tried on. The one feature behind it is the party death notice,
-- whose own rule (modules/PartyDeath.lua Judge) says which of these deaths would be announced.
local R = TwichUI
local DL = R.DevLab

local function New(run)
    local world = run.world
    local self = {}
    local deaths, wipes, wiped = 0, 0, false
    local casts, items, last = 0, 0, nil
    -- cooldowns as a recording tells them. Where the game hid the time, the estimate is a time it did give for the
    -- same spell anywhere in the recording, and only failing that the spell's usual cooldown, which can be wrong
    local ends, names, real, base = {}, {}, {}, {}
    for _, e in ipairs(run.scenario.events) do
        if e.kind == "cast" and e.spell then names[e.spell], base[e.spell] = e.itemName or e.name, e.base
        elseif e.kind == "cooldown" and not e.hidden and (e.duration or 0) > (real[e.spell] or 0) then real[e.spell] = e.duration end
    end
    local PD = assert(R.PartyDeath, "Party death notice is not loaded")
    local seen, announced = {}, {}

    -- the party as the notice would look at it: never yourself or a pet
    local function Watch()
        for _, token in ipairs(world.order) do
            local u = world.units[token]
            if token ~= "player" and not u.pet then
                local state = u.offline and "unknown" or u.dead and "dead" or "alive"
                if PD.Judge(seen, u.guid, state) then
                    local who = world:Who(token)
                    announced[#announced + 1] = who.name or u.name or "A party member"
                    run:Log("feature", announced[#announced] .. " has died", { event = "death notice" })
                end
            end
        end
    end

    local function Count()
        local alive, dead = 0, 0
        for _, token in ipairs(world.order) do
            local u = world.units[token]
            if not u.pet then if u.dead then dead = dead + 1 else alive = alive + 1 end end
        end
        return alive, dead
    end

    function self.apply(_, e)
        Watch()
        if e.kind == "cooldown" then
            local length
            if e.hidden then length = e.active and (real[e.spell] or base[e.spell])
            elseif (e.duration or 0) > 0 then length = e.remaining or e.duration end
            ends[e.spell] = length and { at = run.time + length, estimate = e.hidden,
                length = math.max(length, real[e.spell] or e.duration or 0) } or nil
        end
        if e.kind == "death" then deaths = deaths + 1 end
        if e.kind == "cast" then
            casts = casts + 1
            if e.item then items = items + 1 end
            last = e.itemName or e.name or e.spell
        end
        local alive, dead = Count()
        if alive == 0 and dead > 0 and not wiped then
            wiped, wipes = true, wipes + 1
            run:Log("feature", "the whole group is dead", { event = "wipe" })
        elseif alive > 0 then wiped = false end
    end
    self.ends, self.names = ends, names
    function self.tick() end
    function self.state()
        local alive, dead = Count()
        local enc, p = world.encounter, world.progress
        local left, cooling = {}, {}
        for spell, c in pairs(ends) do
            if c.at > run.time then
                left[spell] = c.at - run.time
                cooling[#cooling + 1] = ("%s %s%.0f s"):format(names[spell] or spell, c.estimate and "about " or "", left[spell])
            end
        end
        table.sort(cooling)
        return { alive = alive, dead = dead, deaths = deaths, wipes = wipes, combat = world.combat,
            encounter = enc and enc.name or "none", phase = enc and enc.phase or 0, bossHealth = enc and enc.health or 0,
            killed = p and p.killed or 0, total = p and p.total or 0,
            notices = #announced, noticed = table.concat(announced, ", "), casts = casts, items = items, last = last or "none", left = left, cooling = cooling }
    end
    function self.describe(_, v)
        local rows = {
            { "Combat", v.combat and "in combat" or "out of combat" },
            { "Your casts", v.casts }, { "Item uses", v.items }, { "Last", v.last },
            { "Alive", v.alive }, { "Dead", v.dead, v.dead > 0 and "error" or nil },
            { "Deaths", v.deaths }, { "Death notices", v.notices }, { "Announced", v.noticed ~= "" and v.noticed or "nobody" }, { "Wipes", v.wipes, v.wipes > 0 and "error" or nil },
            { "Encounter", v.encounter },
            { "Phase", v.phase > 0 and v.phase or "none" },
            { "Boss health", v.encounter ~= "none" and (v.bossHealth .. "%") or "none" },
            { "Bosses", v.total > 0 and (v.killed .. " of " .. v.total) or "none" },
        }
        -- after "Last": the panel only holds the first rows
        for i, line in ipairs(v.cooling) do table.insert(rows, 4 + i, { "Cooldown", line }) end
        return rows
    end
    return self
end

DL.Adapter{ id = "world", title = "Group and encounters", new = New }

-- A recording, replayed: the same group state, plus what the fight looked like from the player's seat. Everything
-- here comes from the recorded events; the stage draws it with TwichUI's own renderers
local function Replay(run)
    local self = New(run)
    local events = run.scenario.events
    local casts, pulls, channels, auraNames = {}, {}, {}, {}
    for _, e in ipairs(events) do
        if e.kind == "channel" then channels[#channels + 1] = e
        elseif e.kind == "combat" and e.on then pulls[#pulls + 1] = e.at
        elseif e.kind == "aura" and e.name then auraNames[e.spell] = e.name end
    end
    for _, e in ipairs(events) do
        if e.kind == "cast" then
            local c = { at = e.at, spell = e.spell, item = e.item, name = e.itemName or e.name or e.spell, from = e.at, to = e.at }
            if e.castTime then c.from, c.cast = e.at - e.castTime, e.castTime end
            for _, ch in ipairs(channels) do
                if ch.spell == e.spell and math.abs(ch.at - e.at) < 0.5 then c.to, c.channel = e.at + ch.duration, ch.duration end
            end
            casts[#casts + 1] = c
        end
    end
    self.auraNames = auraNames
    -- your health and mana, only as recorded: nothing is filled in where the game hid them
    local vitals, hidden, apply = {}, {}, self.apply
    local recorded = false
    for _, e in ipairs(events) do
        if (e.kind == "health" or e.kind == "power") and e.unit == "player" or e.health ~= nil and e.kind == "restrict" then recorded = true end
    end
    function self.apply(a, e)
        if e.kind == "health" and e.unit == "player" then vitals.health = e.health
        elseif e.kind == "power" and e.unit == "player" then vitals.power = (e.max or 0) > 0 and e.value / e.max * 100 or nil
        elseif e.kind == "restrict" then
            for _, k in ipairs({ "health", "power" }) do
                if e[k] ~= nil then hidden[k] = e[k]; if e[k] then vitals[k] = nil end end
            end
        end
        return apply(a, e)
    end
    -- the features the recording has something for, each the same adapter its own scenarios use
    local echo, watch
    local healers = {}
    for _, e in ipairs(events) do
        if e.spell == "mending" and not echo then echo = DL.adapters.echoes.new(run)
        elseif e.kind == "unit" and e.role == "HEALER" and e.unit ~= "player" then healers[e.unit] = true
        elseif e.kind == "power" and healers[e.unit] and not watch then watch = DL.adapters.healer.new(run) end
    end
    if echo or watch then
        local inner, tick = self.apply, self.tick
        function self.apply(a, e)
            inner(a, e)
            if echo then echo.apply(a, e) end
            if watch then watch.apply(a, e) end
        end
        function self.tick()
            tick()
            if echo then echo.tick() end
            if watch then watch.tick() end
        end
    end
    local group = self.state
    function self.state()
        local v, t = group(), run.time
        local recent, current = {}, nil
        for _, c in ipairs(casts) do
            if c.at <= t + 0.001 then recent[#recent + 1] = c end
            if (c.cast or c.channel) and t >= c.from and t < c.to + 0.001 then current = c end
        end
        current = current or recent[#recent]
        local pull, since = 0, nil
        for _, at in ipairs(pulls) do if at <= t + 0.001 then pull, since = pull + 1, at end end
        v.now, v.recent, v.pull, v.pullTime = current, recent, pull, since and (t - since) or 0
        v.cooldowns, v.buffs, v.hidden = self.ends, run.world:Auras("player"), run.world.restrict.auras
        v.vitals, v.vitalsHidden, v.vitalsRecorded = vitals, hidden, recorded
        if echo then
            v.echoes = echo.state()
            v.status, v.confidence, v.charges, v.recipient = v.echoes.status, v.echoes.confidence, v.echoes.charges, v.echoes.recipient
        end
        if watch then v.healer = watch.state() end
        return v
    end
    function self.describe(_, v)
        local rows = {
            { "Fight", v.combat and ("pull " .. v.pull) or "out of combat" },
            { "Casts", v.casts }, { "Items used", v.items }, { "Last", v.last },
        }
        for _, line in ipairs(v.cooling) do rows[#rows + 1] = { "Cooldown", line } end
        return rows
    end
    return self
end

DL.Adapter{ id = "replay", title = "Recorded fight", new = Replay }
