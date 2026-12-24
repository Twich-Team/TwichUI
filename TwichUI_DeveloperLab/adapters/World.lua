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
        return { alive = alive, dead = dead, deaths = deaths, wipes = wipes, combat = world.combat,
            encounter = enc and enc.name or "none", phase = enc and enc.phase or 0, bossHealth = enc and enc.health or 0,
            killed = p and p.killed or 0, total = p and p.total or 0,
            notices = #announced, noticed = table.concat(announced, ", "), casts = casts, items = items, last = last or "none" }
    end
    function self.describe(_, v)
        return {
            { "Combat", v.combat and "in combat" or "out of combat" },
            { "Your casts", v.casts }, { "Item uses", v.items }, { "Last", v.last },
            { "Alive", v.alive }, { "Dead", v.dead, v.dead > 0 and "error" or nil },
            { "Deaths", v.deaths }, { "Death notices", v.notices }, { "Announced", v.noticed ~= "" and v.noticed or "nobody" }, { "Wipes", v.wipes, v.wipes > 0 and "error" or nil },
            { "Encounter", v.encounter },
            { "Phase", v.phase > 0 and v.phase or "none" },
            { "Boss health", v.encounter ~= "none" and (v.bossHealth .. "%") or "none" },
            { "Bosses", v.total > 0 and (v.killed .. " of " .. v.total) or "none" },
        }
    end
    return self
end

DL.Adapter{ id = "world", title = "Group and encounters", new = New }
