-- TwichUI Developer Lab: the group and encounter itself, with no TwichUI feature behind it. It is the made-up unit
-- frames and boss for recordings, and the base a future unit frame or encounter feature can be tried on.
local R = TwichUI
local DL = R.DevLab

local function New(run)
    local world = run.world
    local self = {}
    local deaths, wipes, wiped = 0, 0, false

    local function Count()
        local alive, dead = 0, 0
        for _, token in ipairs(world.order) do
            local u = world.units[token]
            if not u.pet then if u.dead then dead = dead + 1 else alive = alive + 1 end end
        end
        return alive, dead
    end

    function self.apply(_, e)
        if e.kind == "death" then deaths = deaths + 1 end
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
            killed = p and p.killed or 0, total = p and p.total or 0 }
    end
    function self.describe(_, v)
        return {
            { "Combat", v.combat and "in combat" or "out of combat" },
            { "Alive", v.alive }, { "Dead", v.dead, v.dead > 0 and "error" or nil },
            { "Deaths", v.deaths }, { "Wipes", v.wipes, v.wipes > 0 and "error" or nil },
            { "Encounter", v.encounter },
            { "Phase", v.phase > 0 and v.phase or "none" },
            { "Boss health", v.encounter ~= "none" and (v.bossHealth .. "%") or "none" },
            { "Bosses", v.total > 0 and (v.killed .. " of " .. v.total) or "none" },
        }
    end
    return self
end

DL.Adapter{ id = "world", title = "Group and encounters", new = New }
