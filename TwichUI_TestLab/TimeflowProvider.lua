-- Timeflow native combat proof (development only): the cooldown provider. docs/timeflow.md
-- It decides WHICH spells are cooling down from the fields the client never hides (isActive, isEnabled, isOnGCD,
-- maxCharges) and hands the client's own duration object to the renderer. It never reads, compares or does
-- arithmetic on a remaining time. Nothing is saved.
local R = TwichUI
local TL = R.TestLab or {}
R.TestLab = TL
local TF = {}
TL.Timeflow = TF

TF.MAX = 12
TF.MIN_BASE_MS = 3000   -- base cooldown is used only to choose what to track, never to time it
TF.SETTLE = 1.6         -- longer than any global cooldown: a ride found without an event is real after this

local COOLDOWN_EVENT = "SPELL_UPDATE_COOLDOWN"

TF.spells = {}          -- ordered { base, id, name, icon, state = "idle"|"riding"|"held", dur, charges, confirmed, since }
TF.added, TF.removed = {}, {}
TF.stats = {}

function TF.ResetStats()
    TF.stats = { events = 0, starts = 0, combatStarts = 0, adopted = 0, completed = 0, silent = 0, held = 0,
        unknown = 0, secretDurations = 0, plainDurations = 0, doneSignals = 0, blocked = 0, errors = 0 }
end
TF.ResetStats()

local function Secret(v) return issecretvalue and issecretvalue(v) or false end
local function Bool(v) if not Secret(v) and type(v) == "boolean" then return v end end

function TF.Error(err)
    TF.stats.errors = TF.stats.errors + 1
    TF.firstError = TF.firstError or (Secret(err) and "(hidden)" or tostring(err):sub(1, 200))
end

local function Call(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a = pcall(fn, ...)
    if ok then return a end
    TF.Error(a)
end

local function Override(id)
    local o = Call(C_Spell and C_Spell.GetOverrideSpell, id)
    if not Secret(o) and type(o) == "number" and o > 0 then return o end
    return id
end

---------------------------------------------------------------------------
-- Catalog
---------------------------------------------------------------------------
local function BaseMs(id)
    local fn = (C_Spell and C_Spell.GetSpellBaseCooldown) or GetSpellBaseCooldown
    local v = Call(fn, id)
    if not Secret(v) and type(v) == "number" then return v end
    return 0
end

-- Active-spec, non-passive spells with a real base cooldown; a later rank of a name replaces an earlier one
local function ScanSpellbook()
    local byName, order = {}, {}
    local book = C_SpellBook
    if not book or not book.GetNumSpellBookSkillLines then return order end
    local bank = Enum.SpellBookSpellBank.Player
    for line = 1, Call(book.GetNumSpellBookSkillLines) or 0 do
        local info = Call(book.GetSpellBookSkillLineInfo, line)
        if info and not info.shouldHide then
            for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
                local item = Call(book.GetSpellBookItemInfo, slot, bank)
                if item and item.itemType == Enum.SpellBookItemType.Spell and item.spellID
                    and not item.isPassive and not item.isOffSpec then
                    local base = BaseMs(item.spellID)
                    if base >= TF.MIN_BASE_MS then
                        if not byName[item.name] then order[#order + 1] = item.name end
                        byName[item.name] = { base = item.spellID, name = item.name, ms = base }
                    end
                end
            end
        end
    end
    local out = {}
    for _, name in ipairs(order) do out[#out + 1] = byName[name] end
    table.sort(out, function(a, b) if a.ms ~= b.ms then return a.ms < b.ms end return a.name < b.name end)
    return out
end

function TF.Rebuild()
    local previous = {}
    for _, s in ipairs(TF.spells) do previous[s.name] = s end
    local list, seen = {}, {}
    local function add(base, name)
        if seen[name] or TF.removed[name] or #list >= TF.MAX then return end
        seen[name] = true
        local s = previous[name]
        if not s or s.base ~= base then s = { base = base, name = name, state = "idle" } end
        list[#list + 1] = s
    end
    for name, id in pairs(TF.added) do add(id, name) end
    for _, s in ipairs(ScanSpellbook()) do add(s.base, s.name) end
    TF.spells = list
end

function TF.Find(text)
    local info = Call(C_Spell and C_Spell.GetSpellInfo, tonumber(text) or text)
    if info and not Secret(info.name) then return info.spellID, info.name end
end

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------
-- active, enabled, onGCD, charges. active == nil means unknown: the caller changes nothing
local function Read(id, fromEvent)
    local charges = Call(C_Spell.GetSpellCharges, id)
    if charges and not Secret(charges.maxCharges) and (charges.maxCharges or 0) > 1 then
        return Bool(charges.isActive), true, false, true
    end
    local info = Call(C_Spell.GetSpellCooldown, id)
    if not info then return nil end
    -- isOnGCD is only meaningful while answering SPELL_UPDATE_COOLDOWN
    local onGCD
    if fromEvent == COOLDOWN_EVENT then onGCD = Bool(info.isOnGCD) == true end
    return Bool(info.isActive), Bool(info.isEnabled), onGCD, false
end

local function Fetch(s)
    local fn = s.charges and C_Spell.GetSpellChargeDuration or C_Spell.GetSpellCooldownDuration
    local dur = Call(fn, s.id, true)
    if dur == nil then return false end
    s.dur = dur
    local hidden = Bool(Call(dur.HasSecretValues, dur))
    if hidden == true then TF.stats.secretDurations = TF.stats.secretDurations + 1
    elseif hidden == false then TF.stats.plainDurations = TF.stats.plainDurations + 1 end
    return true
end

local function Stop(s)
    s.state, s.dur, s.confirmed = "idle", nil, nil
    TF.view.Idle(s)
end

local function Finish(s)
    local real = s.confirmed or (GetTime() - s.since) >= TF.SETTLE
    Stop(s)
    if real then
        TF.stats.completed = TF.stats.completed + 1
        TF.view.Complete(s)
    else
        TF.stats.silent = TF.stats.silent + 1
    end
end

-- source: an event name, "sweep" (enable, reload, list change) or nil (the poll, which can only end a ride)
function TF.Refresh(source)
    for _, s in ipairs(TF.spells) do
        if source or s.state ~= "idle" then
            s.id = Override(s.base)
            local active, enabled, onGCD, charges = Read(s.id, source)
            if active == nil or enabled == nil then
                TF.stats.unknown = TF.stats.unknown + 1
            elseif not enabled then
                if s.state ~= "held" then
                    s.state, s.dur = "held", nil
                    TF.stats.held = TF.stats.held + 1
                    TF.view.Held(s)
                end
            elseif active and not onGCD then
                if source then
                    s.charges = charges
                    if Fetch(s) then
                        if s.state ~= "riding" then
                            s.state, s.since = "riding", GetTime()
                            s.confirmed = source == COOLDOWN_EVENT
                            TF.stats.starts = TF.stats.starts + 1
                            if InCombatLockdown() then TF.stats.combatStarts = TF.stats.combatStarts + 1 end
                            if source == "sweep" then TF.stats.adopted = TF.stats.adopted + 1 end
                        elseif source == COOLDOWN_EVENT then
                            s.confirmed = true
                        end
                        TF.view.Ride(s)
                    elseif s.state == "riding" then
                        TF.stats.unknown = TF.stats.unknown + 1
                        Stop(s)   -- no duration is not a completion
                    end
                end
            elseif s.state == "riding" then
                Finish(s)
            elseif s.state == "held" then
                Stop(s)
            end
        end
    end
end
