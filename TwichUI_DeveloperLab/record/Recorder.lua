-- TwichUI Developer Lab: the live provider. While (and only while) a recording is running it turns what the client
-- tells addons into the Lab's world events. It only reads. It records no character, player or realm names and no GUIDs:
-- group members become "Warrior 1" and so on. A hidden (secret) value is never stored, compared or converted; it is
-- recorded as the game hiding that kind of information. Pure apart from the api table it is given, so it runs offline.
--
--   local rec = Recorder.New(api)        api: the game functions (Recorder.LiveApi() in game)
--   rec:Start(), rec:Handle(event, ...), rec:Mark(label), rec:Stop() -> recording
local R = TwichUI
local DL = R.DevLab
local Rec = {}
Rec.__index = Rec
DL.Recorder = Rec

Rec.LIMIT = 4000
Rec.MAX_SECONDS = 1800
Rec.SCHEMA = "twichui.devlab.recording/1"
Rec.EVENTS = { "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "GROUP_ROSTER_UPDATE", "UNIT_AURA", "UNIT_HEALTH",
    "SPELL_UPDATE_COOLDOWN", "ADDON_RESTRICTION_STATE_CHANGED", "ENCOUNTER_START", "ENCOUNTER_END",
    "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_CHANNEL_START", "BAG_UPDATE_DELAYED", "UNIT_POWER_UPDATE" }
Rec.PLAYER_ONLY = { UNIT_SPELLCAST_SENT = true, UNIT_SPELLCAST_SUCCEEDED = true, UNIT_SPELLCAST_CHANNEL_START = true }

-- every item carried or worn that casts something when used, so that its cast can be told from a spell
local function ItemSpells()
    local out, bags = {}, C_Container
    local function Add(id)
        local spell = id and C_Item and C_Item.GetItemSpell and select(2, C_Item.GetItemSpell(id))
        if spell then out[#out + 1] = { spell = spell, item = id, name = C_Item.GetItemNameByID and C_Item.GetItemNameByID(id) } end
    end
    for bag = 0, 4 do
        for slot = 1, bags and bags.GetContainerNumSlots(bag) or 0 do Add(bags.GetContainerItemID(bag, slot)) end
    end
    for slot = 1, 19 do Add(GetInventoryItemID and GetInventoryItemID("player", slot)) end
    return out
end

function Rec.LiveApi()
    return {
        time = GetTime, secret = issecretvalue, exists = UnitExists, guid = UnitGUID, name = UnitName,
        class = function(u) return select(2, UnitClass(u)) end, role = UnitGroupRolesAssigned,
        dead = UnitIsDeadOrGhost, inRaid = IsInRaid, combat = InCombatLockdown,
        aurasHidden = C_Secrets and C_Secrets.ShouldAurasBeSecret,
        auras = C_UnitAuras and C_UnitAuras.GetUnitAuras,
        cooldown = C_Spell and C_Spell.GetSpellCooldown,
        isPrayer = function(id, name) local S = R.EchoesSpell; return S ~= nil and S.Matches(id, name) end,
        prayerCast = R.EchoesSpell and R.EchoesSpell.CAST_ID,
        itemSpells = ItemSpells,
        health = UnitHealth, healthMax = UnitHealthMax,
        power = UnitPower and function(u) return UnitPower(u, 0) end,
        powerMax = UnitPowerMax and function(u) return UnitPowerMax(u, 0) end,
        spellName = C_Spell and C_Spell.GetSpellName,
        castTime = C_Spell and C_Spell.GetSpellInfo and function(id) local i = C_Spell.GetSpellInfo(id); return i and i.castTime end,
        baseCooldown = GetSpellBaseCooldown,
        channel = UnitChannelInfo and function()
            local _, _, _, from, to, _, _, spell = UnitChannelInfo("player")
            return { from = from, to = to, spell = spell }
        end,
    }
end

function Rec.New(api)
    return setmetatable({ api = api, events = {}, units = {}, state = {}, recording = false }, Rec)
end

function Rec:Plain(v)
    local s = self.api.secret
    return not (s and s(v))
end

-- the value of an API call, or nil and true when the game hid it
function Rec:Read(fn, ...)
    if type(fn) ~= "function" then return nil, false end
    local ok, v = pcall(fn, ...)
    if not ok then return nil, false end
    if not self:Plain(v) then return nil, true end
    return v, false
end

function Rec:Push(e)
    if not self.recording then return end
    local at = math.floor((self.api.time() - self.started) * 10 + 0.5) / 10
    if #self.events >= Rec.LIMIT or at > Rec.MAX_SECONDS then
        self.truncated = true
        return
    end
    e.at = math.max(at, self.lastAt or 0)
    self.lastAt = e.at
    self.events[#self.events + 1] = e
end

function Rec:Tokens()
    local out = { "player" }
    if self:Read(self.api.inRaid) == true then
        out = {}
        for i = 1, 40 do out[#out + 1] = "raid" .. i end
    else
        for i = 1, 4 do out[#out + 1] = "party" .. i end
    end
    return out
end

local CLASS_WORD = { PRIEST = "Priest", WARRIOR = "Warrior", MAGE = "Mage", ROGUE = "Rogue", HUNTER = "Hunter",
    PALADIN = "Paladin", DRUID = "Druid", SHAMAN = "Shaman", WARLOCK = "Warlock" }

function Rec:Roster()
    local present = {}
    for _, token in ipairs(self:Tokens()) do
        if self:Read(self.api.exists, token) == true then
            present[token] = true
            local class = self:Read(self.api.class, token)
            local role = self:Read(self.api.role, token)
            if role == "NONE" then role = nil end
            local known = self.units[token]
            -- a token can change hands: told apart by class (identity itself is never stored)
            if not known or known.class ~= class or known.role ~= role then
                local word = CLASS_WORD[class] or "Member"
                self.counts[word] = (self.counts[word] or 0) + 1
                local name = token == "player" and "You" or (word .. " " .. self.counts[word])
                self.units[token] = { class = class, role = role, name = name }
                self:Push{ kind = "unit", unit = token, name = name, class = class, role = role }
            end
        end
    end
    local gone = {}
    for token in pairs(self.units) do if not present[token] then gone[#gone + 1] = token end end
    table.sort(gone)
    for _, token in ipairs(gone) do
        self.units[token], self.state[token] = nil, nil
        self:Push{ kind = "leave", unit = token }
    end
end

function Rec:Restrictions()
    local auras, hidden = self:Read(self.api.aurasHidden)
    auras = auras == true or hidden
    local identity = false
    for token in pairs(self.units) do
        if token ~= "player" then
            local _, secret = self:Read(self.api.guid, token)
            identity = identity or secret
        end
    end
    local was = self.restrict
    if auras ~= was.auras or identity ~= was.identity then
        local lifted = was.auras and not auras
        was.auras, was.identity = auras, identity
        self:Push{ kind = "restrict", auras = auras, identity = identity }
        -- what changed while they were hidden is read as soon as they can be, not at the next aura event
        if lifted then
            local tokens = {}
            for token in pairs(self.units) do tokens[#tokens + 1] = token end
            table.sort(tokens)
            for _, token in ipairs(tokens) do self:Auras(token) end
        end
    end
end

local function SpellKey(self, id, name)
    if self.api.isPrayer and self.api.isPrayer(id, name) then return "mending", "Prayer of Mending" end
    return "spell:" .. id, name
end

-- your own helpful effects on one group member, as differences from the last look
function Rec:Auras(token)
    if not self.units[token] or self.restrict.auras then return end
    local list, secret = self:Read(self.api.auras, token, "HELPFUL|PLAYER")
    if not list or secret then return end
    local seen, state = {}, self.state[token] or {}
    self.state[token] = state
    for _, a in ipairs(list) do
        local id, name = a.spellId, a.name
        if self:Plain(id) and self:Plain(name) and type(id) == "number" then
            local apps, dur, exp = a.applications, a.duration, a.expirationTime
            apps = self:Plain(apps) and type(apps) == "number" and apps or nil
            dur = self:Plain(dur) and type(dur) == "number" and dur or nil
            exp = self:Plain(exp) and type(exp) == "number" and exp > 0 and exp or nil
            local key, label = SpellKey(self, id, name)
            seen[key] = true
            local old = state[key]
            if not old or old.charges ~= apps or (exp and old.exp and math.abs(exp - old.exp) > 0.5) then
                state[key] = { charges = apps, exp = exp }
                self:Push{ kind = "aura", unit = token, spell = key, name = label, charges = apps, duration = dur,
                    remaining = exp and math.floor((exp - self.api.time()) * 10 + 0.5) / 10 or nil }
            end
        end
    end
    local gone = {}
    for key in pairs(state) do if not seen[key] then gone[#gone + 1] = key end end
    table.sort(gone)
    for _, key in ipairs(gone) do
        state[key] = nil
        self:Push{ kind = "unaura", unit = token, spell = key }
    end
end

function Rec:Health(token)
    local u = self.units[token]
    if not u then return end
    local dead = self:Read(self.api.dead, token)
    if dead == nil then return end
    if dead ~= (u.dead or false) then
        u.dead = dead
        self:Push{ kind = dead and "death" or "revive", unit = token }
        if dead then self.state[token] = nil end
    end
end

-- the cooldown of one spell, recorded when it changes. Hidden timing is never stored: only whether the game says
-- one is running, which it does not hide
function Rec:Spell(id)
    local ok, info = pcall(self.api.cooldown, id)
    if not ok or type(info) ~= "table" then return false end
    local start, duration, gcd, active = info.startTime, info.duration, info.isOnGCD, info.isActive
    local hidden = not (self:Plain(start) and self:Plain(duration))
    if self:Plain(gcd) and gcd == true then return hidden end
    local was, spell = self.cooldowns[id], SpellKey(self, id)
    if hidden then
        if self:Plain(active) and type(active) == "boolean" then
            local key = active and "running" or nil
            if key ~= was then
                self.cooldowns[id] = key
                self:Push{ kind = "cooldown", spell = spell, hidden = true, active = active }
            end
        end
    elseif type(duration) == "number" and type(start) == "number" then
        local key = duration > 0 and (start .. "/" .. duration) or nil
        if key ~= was then
            self.cooldowns[id] = key
            local left = key and math.floor((start + duration - self.api.time()) * 10 + 0.5) / 10
            self:Push{ kind = "cooldown", spell = spell, duration = duration, remaining = left or nil }
        end
    end
    return hidden
end

-- your own health and mana, as percentages, only when the game lets them be read. A hidden value is noted as
-- hidden and never stored or worked with
function Rec:Vital(kind, current, most)
    if type(current) ~= "function" or type(most) ~= "function" then return end
    local cur, h1 = self:Read(current, "player")
    local max, h2 = self:Read(most, "player")
    local hidden = h1 or h2
    if hidden ~= (self.restrict[kind] or false) then
        self.restrict[kind] = hidden
        self:Push{ kind = "restrict", [kind] = hidden }
        if hidden then self.vitals[kind] = nil end
    end
    if hidden or type(cur) ~= "number" or type(max) ~= "number" or max <= 0 then return end
    local part = math.floor(cur / max * 100 + 0.5)
    local was = self.vitals[kind]
    if was and math.abs(part - was) < 2 and not ((part == 0 or part == 100) and part ~= was) then return end
    self.vitals[kind] = part
    if kind == "health" then self:Push{ kind = "health", unit = "player", health = part }
    else self:Push{ kind = "power", unit = "player", value = part, max = 100, type = "MANA" } end
end

-- another healer's mana, for Healer Watch: only when the game lets it be read
function Rec:HealerPower(token)
    local u = self.units[token]
    if not u or u.role ~= "HEALER" or type(self.api.power) ~= "function" or type(self.api.powerMax) ~= "function" then return end
    local cur, h1 = self:Read(self.api.power, token)
    local max, h2 = self:Read(self.api.powerMax, token)
    if h1 or h2 then
        if not self.restrict.power then
            self.restrict.power = true
            self:Push{ kind = "restrict", power = true }
        end
        return
    end
    if type(cur) ~= "number" or type(max) ~= "number" or max <= 0 then return end
    if self.restrict.power then
        self.restrict.power = false
        self:Push{ kind = "restrict", power = false }
    end
    local part = math.floor(cur / max * 100 + 0.5)
    if u.power and math.abs(part - u.power) < 2 then return end
    u.power = part
    self:Push{ kind = "power", unit = token, value = part, max = 100, type = "MANA" }
end

function Rec:Vitals()
    self:Vital("health", self.api.health, self.api.healthMax)
    self:Vital("power", self.api.power, self.api.powerMax)
end

function Rec:Cooldown()
    if type(self.api.cooldown) ~= "function" then return end
    local hidden, read = false, false
    for _, id in ipairs(self.watch) do
        hidden = self:Spell(id) or hidden
        read = true
    end
    if read and hidden ~= self.restrict.cooldowns then
        self.restrict.cooldowns = hidden
        self:Push{ kind = "restrict", cooldowns = hidden }
    end
end

function Rec:Watch(id)
    for _, known in ipairs(self.watch) do if known == id then return end end
    self.watch[#self.watch + 1] = id
end

-- items seen are remembered for the whole recording: the last potion leaves the bags as it is drunk
function Rec:Items()
    if type(self.api.itemSpells) ~= "function" then return end
    local ok, list = pcall(self.api.itemSpells)
    for _, it in ipairs(ok and list or {}) do
        if self:Plain(it.spell) and self:Plain(it.item) and self:Plain(it.name) then self.items[it.spell] = it end
    end
end

-- what the game says about your own cast: its name, how long it takes and its usual cooldown
function Rec:Cast(id, target)
    self:Watch(id)
    local spell = SpellKey(self, id)
    local e = { kind = "cast", spell = spell, target = target }
    local name = self:Read(self.api.spellName, id)
    if type(name) == "string" then e.name = name end
    local time = self:Read(self.api.castTime, id)
    if type(time) == "number" and time > 0 then e.castTime = time / 1000 end
    local base = self:Read(self.api.baseCooldown, id)
    if type(base) == "number" and base > 0 then e.base = base / 1000 end
    local item = self.items[id]
    if item then e.item, e.itemName = item.item, item.name end
    self:Push(e)
end

function Rec:Channel()
    local info = self:Read(self.api.channel)
    if type(info) ~= "table" then return end
    local from, to, id = info.from, info.to, info.spell
    if not (self:Plain(from) and self:Plain(to) and self:Plain(id)) or type(from) ~= "number" or type(to) ~= "number" or not id then return end
    self:Push{ kind = "channel", spell = SpellKey(self, id), duration = math.floor((to - from) / 100 + 0.5) / 10 }
end

function Rec:Start()
    self.events, self.units, self.state, self.counts, self.sent = {}, {}, {}, {}, {}
    self.restrict = { auras = false, identity = false, cooldowns = false }
    self.recording, self.truncated, self.lastAt = true, false, 0
    self.cooldowns, self.items, self.watch, self.vitals = {}, {}, { self.api.prayerCast }, {}
    self.started = self.api.time()
    self:Items()
    self:Roster()
    self:Restrictions()
    self:Vitals()
    if self:Read(self.api.combat) == true then self:Push{ kind = "combat", on = true } end
    for _, token in ipairs(self:Tokens()) do self:Auras(token) end
end

function Rec:Handle(event, ...)
    if not self.recording then return end
    local a, b, c, d = ...
    self:Restrictions()
    if event == "PLAYER_REGEN_DISABLED" then self:Push{ kind = "combat", on = true }
    elseif event == "PLAYER_REGEN_ENABLED" then self:Push{ kind = "combat", on = false }; self:Cooldown(); self:Vitals()
    elseif event == "GROUP_ROSTER_UPDATE" then self:Roster()
    elseif event == "UNIT_AURA" then if self:Plain(a) then self:Auras(a) end
    elseif event == "UNIT_HEALTH" then
        if self:Plain(a) then
            self:Health(a)
            if a == "player" then self:Vital("health", self.api.health, self.api.healthMax) end
        end
    elseif event == "UNIT_POWER_UPDATE" then
        if self:Plain(a) and a == "player" then self:Vital("power", self.api.power, self.api.powerMax)
        elseif self:Plain(a) then self:HealerPower(a) end
    elseif event == "SPELL_UPDATE_COOLDOWN" then self:Cooldown()
    elseif event == "BAG_UPDATE_DELAYED" then self:Items()
    elseif event == "UNIT_SPELLCAST_CHANNEL_START" then if self:Plain(a) and a == "player" then self:Channel() end
    elseif event == "ENCOUNTER_START" then self:Push{ kind = "encounter", name = self:Plain(b) and b or "Encounter", phase = 1 }
    elseif event == "ENCOUNTER_END" then self:Push{ kind = "encounter", name = false }
    elseif event == "UNIT_SPELLCAST_SENT" then
        -- (unit, target name, cast GUID, spell): the name is only matched to a group token, never kept
        if self:Plain(a) and a == "player" and self:Plain(c) and c and self:Plain(b) and type(b) == "string" then
            for token in pairs(self.units) do
                local name = self:Read(self.api.name, token)
                if name and (name == b or name == (b:gsub("%-.*$", ""))) then self.sent[c] = token end
            end
        end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        if self:Plain(a) and a == "player" and self:Plain(c) then
            local target = self:Plain(b) and self.sent[b] or nil
            if b and self:Plain(b) then self.sent[b] = nil end
            if self:Plain(c) and type(c) == "number" then self:Cast(c, target) end
        end
    end
end

function Rec:Mark(label)
    self:Push{ kind = "marker", label = tostring(label or "incident"):sub(1, 80) }
end

function Rec:Stop()
    if not self.recording then return nil end
    self:Push{ kind = "marker", label = "recording ends" }
    self.recording = false
    local markers = 0
    for _, e in ipairs(self.events) do if e.kind == "marker" then markers = markers + 1 end end
    return { schema = Rec.SCHEMA, events = self.events, duration = self.lastAt, truncated = self.truncated, markers = markers - 1 }
end
