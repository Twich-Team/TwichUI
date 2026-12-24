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
            ends[e.spell] = length and { at = run.time + length, estimate = e.hidden } or nil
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
