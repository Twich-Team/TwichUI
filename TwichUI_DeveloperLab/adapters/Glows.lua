-- TwichUI Developer Lab: Action Bar Glows. The production decisions (glows/Logic.lua) on an observation built from the
-- made-up world, with the built-in spell list and shipped defaults. What the game hides is unknown, and unknown never
-- glows. The scenario names the player's class (from the player unit), the spells they know and their names.
local R = TwichUI
local DL = R.DevLab

local function New(run)
    local LG, C, BG = assert(R.BarGlowLogic, "Action bar glows are not loaded"), R.BarGlowCatalog, R.BarGlows
    local world, scenario = run.world, run.scenario
    local names, known = scenario.names or {}, {}
    for _, id in ipairs(scenario.known or {}) do known[id] = true end
    local cfg = {
        TypeEnabled = function() return true end,
        On = function(kind, key) return BG.EntryDefaultOn(kind, key) end,
        Get = function(key) return BG.DEFAULTS[key] end,
        Added = function() return {} end, AddedKey = BG.AddedKey,
        Weapon = function() return "auto" end,
        Below = function(kind, key)
            local e = C.Find(kind, key)
            return e and e.below or (kind == "lowStock" and BG.DEFAULTS.stockBelow or BG.DEFAULTS.reagentBelow)
        end,
    }
    local self = {}
    local last = ""

    local function Name(id) return names[id] and names[id]:lower() end

    local function Observe()
        local me = world.units.player or {}
        local auras
        if not world.restrict.auras then
            auras = {}
            for _, a in ipairs(world:Auras("player")) do auras[(a.name or ""):lower()] = true end
        end
        local ctx, members = world.context, nil
        -- the rest of the group, as looked at between fights
        if #world.order > 1 and not world.combat then
            members = {}
            for _, token in ipairs(world.order) do
                local u = world.units[token]
                if token ~= "player" and not u.pet then
                    local has
                    if not world.restrict.auras then
                        has = {}
                        for _, a in ipairs(world:Auras(token)) do has[(a.name or ""):lower()] = true end
                    end
                    members[#members + 1] = { name = world:Who(token).name or u.name, class = u.class,
                        mana = u.class ~= "WARRIOR" and u.class ~= "ROGUE", auras = has, inRange = function() return true end }
                end
            end
        end
        local weapon
        if ctx.mainHand ~= nil then
            weapon = { mainHand = ctx.mainHand, offHand = ctx.offHand, offHandWeapon = ctx.offHandWeapon }
        end
        return {
            class = me.class,
            ctx = { combat = world.combat, resting = world.context.resting == true, dead = me.dead == true,
                enemy = world.context.enemy == true,
                group = #world.order > 5 and "raid" or #world.order > 1 and "party" or "none" },
            auras = auras,
            name = Name, display = function(id) return names[id] end,
            known = function(id) return known[id] == true end,
            onBars = function() return true end,
            itemName = function(id) return Name(id) end, itemDisplay = function(id) return names[id] end,
            itemSpell = function() end,
            count = function(id) return ctx.bags and (ctx.bags[id] or 0) end,
            weapon = weapon, tracking = ctx.tracking,
            ready = function(id)
                if world.restrict.cooldowns then return nil end
                local c = world.cooldowns[id]
                return not c or c.duration == 0 or world.now >= c.start + c.duration
            end,
            usable = function(id) return world.glows[id] == true end,
            window = function() return false end,
            members = members, ranks = {},
            remembered = function(category) return scenario.remembered and scenario.remembered[category] end,
            blessing = function(class) return scenario.blessings and scenario.blessings[class] end,
        }
    end

    local function Look()
        local obs = Observe()
        local due, list = LG.Due(obs, cfg), {}
        for _, d in ipairs(due) do
            local glow = LG.When(d.kind, BG.TYPE_DEFAULTS[d.kind], obs.ctx, cfg.Get("quietInTowns"))
            if glow then list[#list + 1] = { id = d.id, kind = d.kind, label = d.label, spell = d.icon and d.icon.spell, item = d.icon and d.icon.item } end
        end
        local ids = {}
        for i, d in ipairs(list) do ids[i] = d.id end
        table.sort(ids)
        return { due = list, count = #list, ids = table.concat(ids, " ") }
    end

    function self.apply() end
    function self.tick()
        local v = Look()
        if v.ids ~= last then
            last = v.ids
            run:Log("feature", v.count == 0 and "nothing glows" or ("glows: " .. v.ids), { event = "glows" })
        end
    end
    self.state = Look
    function self.describe(_, v)
        local out = { { "Glowing", v.count, v.count > 0 and "accentText" or nil } }
        for i = 1, math.min(8, #v.due) do local info = C.TYPE_INFO[v.due[i].kind]
            out[#out + 1] = { info and info.label or "Glow", v.due[i].label } end
        return out
    end
    return self
end

DL.Adapter{ id = "glows", title = "Action Bar Glows", new = New }
