-- TwichUI Developer Lab: the made-up world. One event vocabulary for simulation, replay and recording.
--
--   unit      { unit, name, class, role, health, max, pet }     join or update a group member
--   leave     { unit }
--   combat    { on }
--   restrict  { auras, identity, cooldowns, power }             what the game is hiding (only listed keys change)
--   context   { resting, enemy, dead }                          where the player is, what they target
--   chat      { unit, text }                                    a group chat line
--   aura      { unit, spell, name, mine, charges, duration, remaining, polarity, dispel, stacks }
--   unaura    { unit, spell }
--   cast      { spell, target, name, castTime, base, item, itemName }   the player's own successful cast or item use
--   channel   { spell, duration }                                the channel that cast started
--   cooldown  { spell, duration, remaining, charges, maxCharges, gcd, hidden, active }   duration 0 = ready
--   health    { unit, health }            death { unit }        revive { unit }
--   power     { unit, value, max, type }
--   encounter { name, phase, health }     (health in percent; name = false ends it)
--   progress  { dungeon, killed, total, boss }
--   glow      { spell, on }               proc  { spell }
--   reload    {}                          the addon's memory is gone, the world is not
--   marker    { label }                   an incident marker, no effect
--
-- silent = true on any event changes the world WITHOUT telling the feature: a missed event.
local R = TwichUI
local DL = R.DevLab
local W = {}
DL.World = W
W.__index = W

W.KINDS = { unit = true, leave = true, combat = true, restrict = true, aura = true, unaura = true, cast = true,
    cooldown = true, health = true, death = true, revive = true, power = true, encounter = true, progress = true,
    glow = true, proc = true, channel = true, reload = true, marker = true, context = true, chat = true, style = true }

function W.New(base)
    return setmetatable({ base = base or 1000, now = base or 1000, units = {}, order = {}, auras = {},
        restrict = { auras = false, identity = false, cooldowns = false, power = false, health = false }, combat = false, context = {}, cooldowns = {},
        encounter = nil, progress = nil, glows = {} }, W)
end

function W:Unit(token) return token and self.units[token] or nil end

-- what addon code is allowed to know about a unit right now
function W:Who(token)
    local u = self:Unit(token)
    if not u then return nil end
    local hidden = self.restrict.identity and token ~= "player"
    return { unit = token, guid = (not hidden) and u.guid or nil, name = (not hidden) and u.name or nil }
end

function W:Auras(token)
    return self.auras[token] or {}
end

function W:FindAura(token, spell, mine)
    for _, a in ipairs(self:Auras(token)) do
        if a.spell == spell and (mine == nil or a.mine == mine) then return a end
    end
end

local function Put(world, e)
    local list = world.auras[e.unit] or {}
    world.auras[e.unit] = list
    local mine = e.mine ~= false
    local found
    for _, a in ipairs(list) do if a.spell == e.spell and a.mine == mine then found = a end end
    if not found then
        world.auraSerial = (world.auraSerial or 0) + 1
        found = { spell = e.spell, mine = mine, instance = world.auraSerial }
        list[#list + 1] = found
    end
    found.name = e.name or found.name or tostring(e.spell)
    found.polarity = e.polarity or found.polarity or "helpful"
    if e.dispel ~= nil then found.dispel = e.dispel end
    if e.charges ~= nil then found.charges = e.charges end
    if e.stacks ~= nil then found.stacks = e.stacks end
    if e.duration ~= nil then
        found.duration = e.duration
        found.expiresAt = e.duration > 0 and world.now + (e.remaining or e.duration) or nil
    elseif e.remaining ~= nil then
        found.expiresAt = world.now + e.remaining
    end
end

local function Drop(world, token, spell)
    local list = world.auras[token]
    if not list then return end
    for i = #list, 1, -1 do
        if spell == nil or list[i].spell == spell then table.remove(list, i) end
    end
end

function W:Apply(e)
    local k = e.kind
    if not W.KINDS[k] then error("unknown event kind " .. tostring(k)) end
    if k == "unit" then
        local u = self.units[e.unit]
        if not u then
            u = { unit = e.unit, guid = e.guid or ("Lab-" .. e.unit), health = 100, max = 100, dead = false }
            self.units[e.unit] = u
            self.order[#self.order + 1] = e.unit
        end
        for _, key in ipairs({ "guid", "name", "class", "role", "health", "max", "pet" }) do
            if e[key] ~= nil then u[key] = e[key] end
        end
    elseif k == "leave" then
        self.units[e.unit], self.auras[e.unit] = nil, nil
        for i, t in ipairs(self.order) do if t == e.unit then table.remove(self.order, i) break end end
    elseif k == "combat" then self.combat = e.on and true or false
    elseif k == "restrict" then
        for key in pairs(self.restrict) do if e[key] ~= nil then self.restrict[key] = e[key] and true or false end end
    elseif k == "aura" then Put(self, e)
    elseif k == "unaura" then Drop(self, e.unit, e.spell)
    elseif k == "cooldown" and not e.hidden then
        local d = e.duration or 0
        self.cooldowns[e.spell] = { start = d > 0 and self.now - (e.remaining and d - e.remaining or 0) or 0, duration = d, charges = e.charges,
            maxCharges = e.maxCharges, gcd = e.gcd }
    elseif k == "health" then
        local u = self.units[e.unit]
        if u then u.health = math.max(0, math.min(u.max, e.health)) end
    elseif k == "death" then
        local u = self.units[e.unit]
        if u then u.dead, u.health = true, 0; self.auras[e.unit] = nil end
    elseif k == "revive" then
        local u = self.units[e.unit]
        if u then u.dead, u.health = false, e.health or u.max end
    elseif k == "power" then
        local u = self.units[e.unit]
        if u then u.power, u.powerMax, u.powerType = e.value, e.max or u.powerMax, e.type or u.powerType end
    elseif k == "encounter" then
        if e.name == false then self.encounter = nil
        else
            local enc = self.encounter or {}
            enc.name, enc.phase, enc.health = e.name or enc.name, e.phase or enc.phase or 1, e.health or enc.health or 100
            self.encounter = enc
        end
    elseif k == "progress" then
        local p = self.progress or { bosses = {} }
        p.dungeon, p.total = e.dungeon or p.dungeon, e.total or p.total
        p.killed = e.killed or p.killed or 0
        if e.boss then p.bosses[#p.bosses + 1] = e.boss end
        self.progress = p
    elseif k == "context" then
        for _, key in ipairs({ "resting", "enemy", "dead", "mainHand", "offHand", "offHandWeapon", "tracking" }) do
            if e[key] ~= nil then self.context[key] = e[key] and true or false end
        end
        for id, n in pairs(e.bags or {}) do
            self.context.bags = self.context.bags or {}
            self.context.bags[id] = n
        end
    elseif k == "glow" then self.glows[e.spell] = e.on and true or nil
    end
end

-- auras that reached their end leave the world; returns them so the run can tell the feature
function W:Expire()
    local gone = {}
    for _, token in ipairs(self.order) do
        local list = self.auras[token]
        if list then
            for i = #list, 1, -1 do
                local a = list[i]
                if a.expiresAt and self.now >= a.expiresAt then
                    table.remove(list, i)
                    gone[#gone + 1] = { kind = "unaura", unit = token, spell = a.spell, expired = true, silent = a.silentExpiry }
                end
            end
        end
    end
    return gone
end
