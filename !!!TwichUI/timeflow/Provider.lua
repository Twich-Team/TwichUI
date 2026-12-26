-- The cooldown provider. It decides WHICH tracked abilities are cooling down from the fields the client never
-- hides (isActive, isEnabled, isOnGCD, maxCharges) and hands the client's own duration object to whoever draws.
-- Only the optional warning samples verified plain remaining time. Neither
-- that sample nor a failed read can end a ride.
local R = TwichUI
local P = {}
R.TimeflowProvider = P

P.SETTLE = 1.6      -- longer than any global cooldown: a ride found without an event is real after this
local COOLDOWN_EVENTS = { SPELL_UPDATE_COOLDOWN = true, ACTIONBAR_UPDATE_COOLDOWN = false }

P.entries = {}      -- { key, name, id, live, slot, source, state = "idle"|"riding"|"held", dur, charges, confirmed, since }
P.categories = {}
P.sink = nil        -- sink.Ride(e), Held(e), Idle(e), Complete(e)

function P.ResetStats()
    P.stats = { events = 0, starts = 0, combatStarts = 0, adopted = 0, completed = 0, silent = 0, held = 0,
        unknown = 0, secretDurations = 0, plainDurations = 0, chargeHidden = 0, chargeReadable = 0, itemHidden = 0, errors = 0, notCast = 0 }
    P.firstError = nil
end
P.ResetStats()

local function Secret(v) return issecretvalue and issecretvalue(v) or false end
local function Bool(v) if not Secret(v) and type(v) == "boolean" then return v end end

local function Call(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a = pcall(fn, ...)
    if ok then return a end
    P.stats.errors = P.stats.errors + 1
    P.firstError = P.firstError or (Secret(a) and "(hidden)" or tostring(a):sub(1, 200))
end
local function Sink(name, e)
    if P.sink then Call(P.sink[name], e) end
end

local function Override(id)
    local o = Call(C_Spell and C_Spell.GetOverrideSpell, id)
    if not Secret(o) and type(o) == "number" and o > 0 then return o end
    return id
end

local function Stop(e)
    e.state, e.dur, e.confirmed, e.cast = "idle", nil, nil, nil
    Sink("Idle", e)
end

-- Replaces what is tracked. Entries that stay keep their state, so a settings change never replays a completion.
function P.SetTracked(list)
    local previous = {}
    for _, e in ipairs(P.entries) do previous[e.key] = e end
    local out = {}
    for _, c in ipairs(list) do
        local key = c.source .. ":" .. c.name
        local e = previous[key]
        if not e then e = { key = key, name = c.name, state = "idle" } end
        previous[key] = nil
        if e.base ~= c.id then
            if e.state~="idle" then Stop(e) end
            e.base, e.id, e.learned, e.known = c.id, c.id, nil, nil
        end
        e.source, e.slot, e.texture = c.source, c.slot, c.icon
        e.index = #out + 1
        e.lane, e.ready, e.countdown, e.sound = c.lane, c.ready, c.countdown, c.sound
        e.outline, e.shadow = c.outline, c.shadow
        e.useSpell = c.useSpell
        e.length = c.base     -- base cooldown: only ever used to guess which icons will crowd each other
        out[#out + 1] = e
    end
    P.entries = out
    for _, e in pairs(previous) do if e.state ~= "idle" then Stop(e) end end
end

-- active, enabled, onGCD, charges. active == nil means unknown: the caller changes nothing
-- An item of your own, by its ID. The client's documentation marks these two numbers as readable in combat; if a
-- client hides them after all, the item is left alone rather than guessed at.
local function Wins(other, e)
    local a, b = other.used or 0, e.used or 0
    if a ~= b then return a > b end
    return other.index < e.index
end

-- the fifth result: another of your items shows this same cooldown (potions share one), so this one stays quiet
local function ReadItem(e)
    local api = (C_Item and C_Item.GetItemCooldown) or (C_Container and C_Container.GetItemCooldown)
    if not api then return nil end
    local ok, start, length, enable = pcall(api, e.id)
    if not ok then return nil end
    if Secret(start) or Secret(length) or Secret(enable) then P.stats.itemHidden = P.stats.itemHidden + 1; return nil end
    if type(start) ~= "number" or type(length) ~= "number" then return nil end
    e.itemStart, e.itemLength = start, length
    local active = start > 0 and length > 2 and start + length > GetTime()
    local shared = false
    if active then
        for _, o in ipairs(P.entries) do
            if o ~= e and o.source == "item" and not o.slot and Wins(o, e) then
                local fine, s, l = pcall(api, o.id)
                if fine and not Secret(s) and not Secret(l) and s == start and l == length then shared = true; break end
            end
        end
    end
    return active, not (enable == false or enable == 0), false, false, shared
end

-- your own cast, where the client names it: which of the items sharing a cooldown was the one used
function P.Cast(spell)
    if Secret(spell) then P.castsHidden = true return end
    if type(spell) ~= "number" then return end
    P.sawCast = true
    local name = Call(C_Spell and C_Spell.GetSpellName, spell)    -- a lower rank casts under another id
    if Secret(name) then name = nil end
    local category = P.categories[spell]
    local mine
    for _, e in ipairs(P.entries) do
        if e.useSpell == spell then e.used = GetTime() end
        if e.source ~= "item" and (e.id == spell or e.base == spell or e.name == name
            or (category and P.categories[e.id] == category)) then
            e.cast = true
            if e.state == "idle" then e.fresh, mine = true, true end
        end
    end
    -- the client can report the cooldown before the cast: look at what was just cast again
    if mine then P.Refresh("cast") end
end

-- which spells share a cooldown, as the client's own events name it
function P.Category(spell, category)
    if Secret(spell) or Secret(category) or type(spell) ~= "number" or type(category) ~= "number" or category == 0 then return end
    P.categories[spell] = category
end

-- In a fight the length of a cooldown is hidden, and a wand shot or a lockout marks every spell as cooling down
-- without being the global cooldown. There only your own cast starts a spell. Without readable casts, all start.
local function NotYours(e, hidden)
    return hidden and e.source ~= "item" and not e.charges and P.sawCast and not P.castsHidden and not e.cast
end

-- a readable length too short to be any tracked cooldown: the global cooldown or a shared lockout
local function Short(dur)
    local total = Call(dur.GetTotalDuration, dur)
    return not Secret(total) and type(total) == "number" and total < 2
end

local function Read(e, source)
    if e.source == "item" and not e.slot then return ReadItem(e) end
    if e.source == "item" then
        local info = Call(C_ActionBar and C_ActionBar.GetActionCooldown, e.slot)
        if not info then return nil end
        local onGCD
        if source then onGCD = Bool(info.isOnGCD) == true end
        return Bool(info.isActive), Bool(info.isEnabled), onGCD, false
    end
    local charges = Call(C_Spell.GetSpellCharges, e.id)
    if charges and not Secret(charges.maxCharges) and (charges.maxCharges or 0) > 1 then
        -- for the report: whether this client lets an addon read the charge count in a fight
        if InCombatLockdown() then
            if Secret(charges.currentCharges) then P.stats.chargeHidden = P.stats.chargeHidden + 1
            else P.stats.chargeReadable = P.stats.chargeReadable + 1 end
        end
        return Bool(charges.isActive), true, false, true
    end
    local info = Call(C_Spell.GetSpellCooldown, e.id)
    if not info then return nil end
    -- isOnGCD is only meaningful while answering SPELL_UPDATE_COOLDOWN
    local onGCD
    if source == "SPELL_UPDATE_COOLDOWN" then onGCD = Bool(info.isOnGCD) == true end
    return Bool(info.isActive), Bool(info.isEnabled), onGCD, false
end

local function Fetch(e)
    local dur
    if e.source == "item" and not e.slot then
        dur = e.itemDur or Call(C_DurationUtil and C_DurationUtil.CreateDuration)
        if dur then
            e.itemDur = dur
            if not pcall(dur.SetTimeFromStart, dur, e.itemStart, e.itemLength) then dur = nil end
        end
    elseif e.source == "item" then
        dur = Call(C_ActionBar.GetActionCooldownDuration, e.slot, true)
    elseif e.charges then
        dur = Call(C_Spell.GetSpellChargeDuration, e.id)
    else
        dur = Call(C_Spell.GetSpellCooldownDuration, e.id, true)
    end
    if dur == nil then return false end
    local hidden = Bool(Call(dur.HasSecretValues, dur))
    if hidden == true then
        P.stats.secretDurations = P.stats.secretDurations + 1
    elseif hidden == false then
        P.stats.plainDurations = P.stats.plainDurations + 1
    end
    if e.source ~= "item" and not e.charges and hidden == false and Short(dur) then return false, "short" end
    if e.state ~= "riding" and NotYours(e, hidden) then return false, "notCast" end
    e.dur = dur
    if hidden == false then
        -- the real length, where the client lets us read it: a better crowding guess than the listed one
        local total = Call(dur.GetTotalDuration, dur)
        if not Secret(total) and type(total) == "number" and total > 1.5 then e.learned, e.known = total, true end
    end
    return true
end

-- No threshold guessing for charges, inaccessible duration objects or a
-- first sample already inside the window. Re-use the existing 10 Hz poll.
local function Warning(e, lead)
    local d = e.dur
    if not lead or e.warned or e.charges or e.sound == false or not d
        or Bool(Call(d.HasSecretValues, d)) ~= false then e.previousLeft = nil; return end
    local left = Call(d.GetRemainingDuration, d)
    if Secret(left) or type(left) ~= "number" then e.previousLeft = nil; return end
    if e.previousLeft and e.previousLeft > lead and left <= lead and left > .65 then
        e.warned = true
        Sink("Approach", e)
    end
    e.previousLeft = left
end

local function Finish(e, source)
    local real = e.confirmed or (GetTime() - e.since) >= P.SETTLE
    -- how long it really took, when we saw it start: talents shorten cooldowns. A reset is not a length.
    local took = GetTime() - e.since
    if real and e.fromStart and not e.known and not e.charges and took >= (e.length or 0) * 0.5 and took > 1.5 then e.learned = took end
    e.completing = real and source ~= "sweep" and source ~= "settled" and source ~= "cast"
    Stop(e)
    if e.completing then
        e.completing = nil
        P.stats.completed = P.stats.completed + 1
        Sink("Complete", e)
    else
        P.stats.silent = P.stats.silent + 1
    end
end

-- source: an event name, "sweep" (enable, reload, list change), "settled" (a second look at what a sweep found)
-- or nil (the poll, which can only end a ride). Only SPELL_UPDATE_COOLDOWN says whether a cooldown is just the
-- global one, so a spell another source finds active is not shown until a second look, a global cooldown later.
function P.Refresh(source)
    local confirms = COOLDOWN_EVENTS[source]
    local lead = not source and P.warningLead
    local waiting = false
    for _, e in ipairs(P.entries) do
        local due
        if source == "cast" then due, e.fresh = e.fresh, nil
        else due = (source and source ~= "settled") or e.state ~= "idle" or (source == "settled" and e.wait) end
        if due then
            if source == "settled" or source == "SPELL_UPDATE_COOLDOWN" then e.wait = nil end
            if e.source ~= "item" then
                local id=Override(e.base)
                if e.id~=id and e.state~="idle" then Stop(e) end
                e.id=id
            end
            local active, enabled, onGCD, charges, shared = Read(e, source)
            e.unread = (not shared and (active == nil or enabled == nil)) or nil
            if e.unread or source == "sweep" then e.previousLeft = nil end
            if shared then
                if e.state ~= "idle" then Stop(e) end
            elseif active == nil or enabled == nil then
                P.stats.unknown = P.stats.unknown + 1
            elseif not enabled then
                if e.state ~= "held" then
                    e.state, e.dur = "held", nil
                    P.stats.held = P.stats.held + 1
                    Sink("Held", e)
                end
            elseif active and not onGCD then
                if source and e.state ~= "riding" and e.source ~= "item" and not charges
                    and source ~= "SPELL_UPDATE_COOLDOWN" and source ~= "settled" and source ~= "cast" then
                    e.wait, waiting = true, true
                elseif source then
                    e.charges = charges
                    local got, why = Fetch(e)
                    if got then
                        if e.state ~= "riding" then
                            e.state, e.since = "riding", GetTime()
                            e.generation = (e.generation or 0) + 1
                            e.warned, e.previousLeft = nil, nil
                            e.fromStart = source ~= "sweep" and source ~= "settled"
                            e.confirmed = confirms == true or charges == true or source == "cast"  -- a recharge is never the global cooldown
                            P.stats.starts = P.stats.starts + 1
                            if InCombatLockdown() then P.stats.combatStarts = P.stats.combatStarts + 1 end
                            if source == "sweep" or source == "settled" then P.stats.adopted = P.stats.adopted + 1 end
                        elseif confirms then
                            e.confirmed = true
                        end
                        Sink("Ride", e)
                    elseif why == "notCast" then
                        P.stats.notCast = P.stats.notCast + 1
                    elseif why == "short" then
                        if e.state == "riding" then Finish(e, source) end
                    elseif e.state == "riding" then
                        e.unread = true
                        P.stats.unknown = P.stats.unknown + 1
                        Stop(e)     -- no duration is not a completion
                    end
                elseif lead and e.state == "riding" then
                    Warning(e, lead)
                end
            elseif e.state == "riding" then
                Finish(e, source)
            elseif e.state == "held" then
                Stop(e)
            end
        end
    end
    if waiting then Sink("Wait") end
end

function P.Release()
    for _, e in ipairs(P.entries) do if e.state ~= "idle" then Stop(e) end end
end

function P.Busy()
    for _, e in ipairs(P.entries) do if e.state ~= "idle" then return true end end
    return false
end
