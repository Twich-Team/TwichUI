-- TwichUI: Echoes of Faith, reading the game
-- Watches the player's own Prayer of Mending and tells Model.lua what was seen. It never decides what a reading means:
-- Model.lua does. It reads only what the game says addons may read: the player's own casts (UNIT_SPELLCAST_SENT and
-- _SUCCEEDED for "player"), the helpful auras of group units under the game's own "PLAYER" filter (which is what tells
-- the player's prayer from another Priest's), the spell's cooldown and whether a unit is dead. The combat log is not used
-- (its payload is withheld from addons). Every value is checked with issecretvalue before it is used: a hidden value is
-- never compared, shown or kept, and an aura read that is hidden is reported as "not readable", never as "no prayer".
--
-- Events: PLAYER_ENTERING_WORLD, GROUP_ROSTER_UPDATE, UNIT_AURA (any unit; only group units are looked at, and only when
-- a prayer is out or was not yet seen), UNIT_SPELLCAST_SENT / _SUCCEEDED (player), SPELL_UPDATE_COOLDOWN, SPELLS_CHANGED,
-- ADDON_RESTRICTION_STATE_CHANGED, PLAYER_REGEN_DISABLED / _ENABLED. A half-second timer runs only while a prayer is out.

local R = TwichUI
local E, M, S, C = R.Echoes, R.EchoesModel, R.EchoesSpell, R.EchoesConfig
local T = {}
R.EchoesTracker = T

local Plain, ReadableTable = S.Plain, S.ReadableTable
local function Val(v) if Plain(v) then return v end end   -- the value, or nil when the game hides it
local running, evf, ticker = false, nil, nil
local registered = {}
local sentTarget = {}            -- castGUID -> the target name the game reported when the cast was sent
local scanQueued, lastScan = false, -math.huge
local SCAN_GAP = 0.1
local stats = { scans = 0, scansSkipped = 0, unreadable = 0, casts = 0, restricted = 0, errors = 0, tableRefused = 0 }
T.stats = stats

local function Now() return E.Now() end

---------------------------------------------------------------------------
-- The group
---------------------------------------------------------------------------
local function Roster()
    local units = { "player", "pet" }
    local raid = IsInRaid and Val(IsInRaid()) == true
    if raid then
        for i = 1, math.min((GetNumGroupMembers and Val(GetNumGroupMembers()) or 0), 40) do
            units[#units + 1] = "raid" .. i
            units[#units + 1] = "raidpet" .. i
        end
    elseif IsInGroup and Val(IsInGroup()) == true then
        for i = 1, 4 do
            units[#units + 1] = "party" .. i
            units[#units + 1] = "partypet" .. i
        end
    end
    return units
end

T.Roster = Roster

local function IsGroupUnit(unit)
    if type(unit) ~= "string" then return false end
    return unit == "player" or unit == "pet" or unit:find("^party%d") ~= nil or unit:find("^raid%d") ~= nil
        or unit:find("^partypet%d") ~= nil or unit:find("^raidpet%d") ~= nil
end

local function Who(unit)
    if not (UnitExists and UnitExists(unit)) then return nil end
    local guid = UnitGUID and UnitGUID(unit)
    local name = UnitName and UnitName(unit)
    if not Plain(guid) then guid = nil end
    if not Plain(name) then name = nil end
    return { guid = guid, name = name, unit = unit }
end

-- Who a cast's target name is, among the group (then the current target).
local function ResolveTarget(name)
    if type(name) ~= "string" or name == "" or not Plain(name) then return nil end
    local base = name:gsub("%-.*$", "")
    for _, unit in ipairs(Roster()) do
        local who = Who(unit)
        if who and who.name and (who.name == name or who.name == base) then return who end
    end
    local target = Who("target")
    if target and target.name and (target.name == name or target.name == base) then return target end
    return { name = base }   -- a name only: the recipient's GUID is not known
end

---------------------------------------------------------------------------
-- Aura reads
---------------------------------------------------------------------------
-- The helpful auras of a unit under a filter: a list, or nil with a reason when the game will not say.
local function Auras(unit, filter)
    local api = C_UnitAuras
    if not api then return nil, "no-api" end
    if api.GetUnitAuras then
        local ok, list = pcall(api.GetUnitAuras, unit, filter)
        if not ok then return nil, "error" end
        if Plain(list) and list == nil then return {} end
        if not ReadableTable(list) then
            if type(list) == "table" then stats.tableRefused = stats.tableRefused + 1 end
            return nil, "secret"
        end
        return list
    end
    if api.GetAuraDataByIndex then
        local out = {}
        for i = 1, 80 do
            local ok, aura = pcall(api.GetAuraDataByIndex, unit, i, filter)
            if not ok then return nil, "error" end
            if Plain(aura) and aura == nil then break end
            if not ReadableTable(aura) then
                if type(aura) == "table" then stats.tableRefused = stats.tableRefused + 1 end
                return nil, "secret"
            end
            out[#out + 1] = aura
        end
        return out
    end
    return nil, "no-api"
end

-- One aura: is it the prayer, and what does it say? Returns matches, record, readable.
local function Read(aura)
    if not ReadableTable(aura) then
        if type(aura) == "table" then stats.tableRefused = stats.tableRefused + 1 end
        return false, nil, false
    end
    local id, name = aura.spellId, aura.name
    if not Plain(id) then return false, nil, false end   -- cannot tell which spell it is
    if not S.Matches(id, Plain(name) and name or nil) then return false, nil, true end
    local apps, dur, exp = aura.applications, aura.duration, aura.expirationTime
    if not (Plain(apps) and Plain(dur) and Plain(exp)) then return true, nil, false end
    local rec = {
        charges = (type(apps) == "number" and apps >= 1) and apps or nil,
        duration = (type(dur) == "number" and dur > 0) and dur or nil,
        expiresAt = (type(exp) == "number" and exp > 0) and exp or nil,
        instance = Plain(aura.auraInstanceID) and aura.auraInstanceID or nil,
    }
    return true, rec, true
end

-- What a scan of the group found, in the shape Model.Observe takes.
function T.Scan()
    stats.scans = stats.scans + 1
    local secret = C_Secrets and C_Secrets.ShouldAurasBeSecret
    if secret then
        local ok, hidden = pcall(secret)
        if ok and (not Plain(hidden) or hidden == true) then
            stats.restricted = stats.restricted + 1
            return { readable = false, reason = "restricted" }
        end
    end
    local obs = { readable = true, ownCount = 0, others = 0, roster = {} }
    local ownSeen, unitHidden, othersHidden = {}, false, false
    local ownBest
    for _, unit in ipairs(Roster()) do
        local who = Who(unit)
        if who then
            if who.guid then obs.roster[who.guid] = true end
            local list, why = Auras(unit, "HELPFUL|PLAYER")
            if not list then
                unitHidden = true
                othersHidden = true
                obs.reason = why
            else
                local ownReadable = true
                for _, aura in ipairs(list) do
                    local match, rec, ok = Read(aura)
                    if match and ok then
                        obs.ownCount = obs.ownCount + 1
                        if rec.instance then ownSeen[rec.instance] = true end
                        rec.guid, rec.name, rec.unit = who.guid, who.name, unit
                        if not ownBest or (rec.expiresAt or 0) > (ownBest.expiresAt or 0) then ownBest = rec end
                    elseif match then
                        unitHidden = true
                        ownReadable = false
                    elseif not ok then
                        unitHidden = true
                        ownReadable = false
                    end
                end
                -- other Priests' prayers: the same spell in the unfiltered list, minus the player's own
                -- A refused own-aura payload is already unknown. Do not retry through an unfiltered list.
                local all = ownReadable and Auras(unit, "HELPFUL") or nil
                if all then
                    for _, aura in ipairs(all) do
                        local match, rec, readable = Read(aura)
                        if match and rec and not (rec.instance and ownSeen[rec.instance]) then obs.others = obs.others + 1 end
                        if not readable then othersHidden = true end
                    end
                else
                    othersHidden = true
                end
            end
        end
    end
    if othersHidden then obs.others = nil end
    if othersHidden or unitHidden then obs.othersLowerBound = true end
    obs.own = ownBest
    -- Absence proves nothing when any unit could not be read; a found prayer is verified whatever else was hidden.
    if unitHidden and not ownBest then
        obs.readable = false
        stats.unreadable = stats.unreadable + 1
    end
    return obs
end

---------------------------------------------------------------------------
-- Cooldown
---------------------------------------------------------------------------
local function Known()
    if C_SpellBook and C_SpellBook.IsSpellKnown then
        local ok, known = pcall(C_SpellBook.IsSpellKnown, S.CAST_ID)
        if ok and Plain(known) then return known and true or false end
    end
    if IsPlayerSpell then
        local ok, known = pcall(IsPlayerSpell, S.CAST_ID)
        if ok and Plain(known) then return known and true or false end
    end
    return nil
end

function T.ReadCooldown()
    local cd = { readable = false }
    if C_Spell and C_Spell.GetSpellCooldown then
        local ok, info = pcall(C_Spell.GetSpellCooldown, S.CAST_ID)
        local infoReadable = ok and ReadableTable(info)
        if ok and not infoReadable and type(info) == "table" then stats.tableRefused = stats.tableRefused + 1 end
        if infoReadable and Plain(info.startTime) and Plain(info.duration) and type(info.startTime) == "number" and type(info.duration) == "number" then
            cd.readable, cd.start, cd.duration = true, info.startTime, info.duration
            local onGcd = info.isOnGCD
            cd.gcd = (Plain(onGcd) and onGcd == true) or (onGcd == nil and info.duration > 0 and info.duration <= 1.5)
        end
    end
    cd.known = Known()
    return cd
end

---------------------------------------------------------------------------
-- Feeding the model
---------------------------------------------------------------------------
local function Apply(events)
    E.Publish("live", events)
end

function T.Rescan()
    lastScan = Now()
    local obs = T.Scan()
    Apply(M.Observe(E.live, Now(), obs))
end

local function ScanSoon()
    if scanQueued or not running then return end
    scanQueued = true
    local wait = math.max(0, SCAN_GAP - (Now() - lastScan))
    C_Timer.After(wait, function()
        scanQueued = false
        if running then T.Rescan() end
    end)
end

local cdToken = 0
local function CooldownNow()
    Apply(M.Cooldown(E.live, Now(), T.ReadCooldown()))
    -- nothing tells us when a cooldown ends, so look again then (one wait at a time; a newer reading replaces it)
    cdToken = cdToken + 1
    local cd = E.live.cooldown
    if running and cd and cd.ready == false and cd.endsAt then
        local mine = cdToken
        C_Timer.After(math.max(0.05, cd.endsAt - Now() + 0.05), function()
            if running and mine == cdToken then CooldownNow() end
        end)
    end
end

local function CheckRecipient()
    local m = E.live
    local rec = m.recipient
    if m.status ~= "active" or not (rec and rec.guid) then return end
    local unit
    for _, u in ipairs(Roster()) do
        local who = Who(u)
        if who and who.guid == rec.guid then unit = u break end
    end
    if not unit then
        if (IsInGroup and Val(IsInGroup()) == true) or rec.guid ~= (UnitGUID and Val(UnitGUID("player"))) then
            Apply(M.Gone(m, Now(), rec.guid, "departed"))
        end
        return
    end
    local dead = UnitIsDeadOrGhost and UnitIsDeadOrGhost(unit)
    if Plain(dead) and dead == true then Apply(M.Gone(m, Now(), rec.guid, "died"))
    elseif Plain(dead) and dead == false then M.Alive(m, rec.guid) end
end

local function SyncTicker()
    local want = running and not E.IsPreview() and E.live.status == "active"
    if want and not ticker then
        ticker = C_Timer.NewTicker(0.5, function()
            if not running then return end
            Apply(M.Tick(E.live, Now()))
            CheckRecipient()
            if E.live.status ~= "active" then SyncTicker() end
        end)
    elseif not want and ticker then
        ticker:Cancel()
        ticker = nil
    end
end
T.SyncTicker = SyncTicker

E.Subscribe(function() SyncTicker() end)

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
-- The spell's name from its ID, so a cast still matches by name when the ID is not one of the candidates.
local function NameOf(id)
    if not (Plain(id) and C_Spell and C_Spell.GetSpellInfo) then return nil end
    local ok, info = pcall(C_Spell.GetSpellInfo, id)
    local infoReadable = ok and ReadableTable(info)
    if ok and not infoReadable and type(info) == "table" then stats.tableRefused = stats.tableRefused + 1 end
    local name = infoReadable and info.name or nil
    return (name ~= nil and Plain(name) and type(name) == "string") and name or nil
end

local function IsPrayer(spellID) return S.Matches(spellID, NameOf(spellID)) end

local function OnCastSent(unit, target, castGUID, spellID)
    if unit ~= "player" or not IsPrayer(spellID) then return end
    if castGUID and Plain(castGUID) then sentTarget[castGUID] = target end
end

local function OnCastSucceeded(unit, castGUID, spellID)
    if unit ~= "player" then return end
    T.lastCast = { id = Plain(spellID) and spellID or nil, name = NameOf(spellID), at = Now(), matched = IsPrayer(spellID) }
    if not T.lastCast.matched then return end
    stats.casts = stats.casts + 1
    local name = castGUID and Plain(castGUID) and sentTarget[castGUID] or nil
    if castGUID then sentTarget[castGUID] = nil end
    local target = ResolveTarget(name)
    if not target then   -- no name came with the cast: a self-cast or an unnamed target
        local t = Who("target")
        target = (UnitCanAssist and t and UnitCanAssist("player", "target") == true) and t or Who("player")
    end
    Apply(M.Cast(E.live, Now(), target))
    CooldownNow()
    C_Timer.After(0.25, function() if running then T.Rescan() end end)
    C_Timer.After(1.0, function() if running then T.Rescan() end end)
end

local function OnEvent(event, ...)
    if event == "UNIT_AURA" then
        local unit = ...
        if not IsGroupUnit(unit) then return end
        local m = E.live
        if m.status == "idle" and m.confidence == "verified" then stats.scansSkipped = stats.scansSkipped + 1 return end
        ScanSoon()
    elseif event == "UNIT_SPELLCAST_SENT" then OnCastSent(...)
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then OnCastSucceeded(...)
    elseif event == "SPELL_UPDATE_COOLDOWN" or event == "SPELLS_CHANGED" then CooldownNow()
    elseif event == "GROUP_ROSTER_UPDATE" then
        CheckRecipient()
        if E.live.status ~= "idle" or E.live.confidence ~= "verified" then ScanSoon() end
    else   -- PLAYER_ENTERING_WORLD, regen, restriction changes
        if event == "PLAYER_REGEN_DISABLED" then E.inCombat = true elseif event == "PLAYER_REGEN_ENABLED" then E.inCombat = false end
        T.Rescan()
        CooldownNow()
    end
end

local EVENTS = { "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "UNIT_AURA", "SPELL_UPDATE_COOLDOWN", "SPELLS_CHANGED",
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "ADDON_RESTRICTION_STATE_CHANGED" }

local function Register(on)
    if on and not evf then
        evf = CreateFrame("Frame")
        evf:SetScript("OnEvent", function(_, event, ...)
            local ok, err = pcall(OnEvent, event, ...)
            if not ok then stats.errors = stats.errors + 1; R.Fault("echoes of faith", err) end
        end)
    end
    if not evf then return end
    for _, e in ipairs(EVENTS) do
        if on and not registered[e] then
            local ok = pcall(evf.RegisterEvent, evf, e)   -- a client without an event simply goes without it
            registered[e] = ok or nil
        elseif not on and registered[e] then evf:UnregisterEvent(e); registered[e] = nil end
    end
    for _, e in ipairs({ "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_SUCCEEDED" }) do
        if on and not registered[e] then
            local ok = pcall(evf.RegisterUnitEvent, evf, e, "player")
            registered[e] = ok or nil
        elseif not on and registered[e] then evf:UnregisterEvent(e); registered[e] = nil end
    end
end

function T.Refresh()
    if R.EchoesMessenger then R.EchoesMessenger.Refresh() end
    if R.EchoesNative then R.EchoesNative.Refresh() end
    if R.EchoesSlots then R.EchoesSlots.Refresh() end
    local want = E.Enabled() and E.Available()
    if want == running then
        if want then SyncTicker() end
        return
    end
    running = want
    Register(want)
    if want then
        local now = Now()
        E.inCombat = InCombatLockdown ~= nil and InCombatLockdown() == true
        M.Reset(E.live, now, "start")
        T.Rescan()
        CooldownNow()
    else
        if ticker then ticker:Cancel(); ticker = nil end
        M.Reset(E.live, Now(), "stop")
        Apply({})
    end
    SyncTicker()
end

function T.Running() return running end

---------------------------------------------------------------------------
-- Diagnostics and the probe
---------------------------------------------------------------------------
function T.Snapshot()
    local s = { running = running, preview = E.IsPreview(), ticker = ticker ~= nil }
    for k, v in pairs(stats) do s[k] = v end
    local m = E.live
    s.status, s.confidence, s.source, s.charges, s.readable = m.status, m.confidence, m.source, m.charges, m.readable
    return s
end

-- `/tui eof probe`: what this client says about the spell, so the candidate IDs can be confirmed or corrected.
function T.Probe()
    local P = function(...) R.Print(...) end
    local _, class = UnitClass("player")
    P("Echoes of Faith probe. Class: %s. Feature %s, tracker %s.", tostring(class), E.Enabled() and "on" or "off", running and "running" or "not running")
    for id in pairs(S.IDS) do
        local ok, info
        if C_Spell and C_Spell.GetSpellInfo then ok, info = pcall(C_Spell.GetSpellInfo, id) end
        local infoReadable = ok and ReadableTable(info)
        if ok and not infoReadable and type(info) == "table" then stats.tableRefused = stats.tableRefused + 1 end
        local name = infoReadable and info.name or nil
        P("  spell %d: %s (known to you: %s)", id, Plain(name) and type(name) == "string" and name or "unavailable", tostring(IsPlayerSpell and IsPlayerSpell(id)))
        if C_Secrets and C_Secrets.GetSpellAuraSecrecy then
            local ok, level = pcall(C_Secrets.GetSpellAuraSecrecy, id)
            P("    aura secrecy: %s", ok and tostring(level) or "unavailable")
        end
    end
    if C_Secrets and C_Secrets.ShouldAurasBeSecret then
        local ok, hidden = pcall(C_Secrets.ShouldAurasBeSecret)
        P("  auras hidden from addons right now: %s", ok and (Plain(hidden) and tostring(hidden) or "secret") or "unavailable")
    end
    local cd = T.ReadCooldown()
    P("  cooldown readable: %s, start %s, duration %s, on GCD only: %s, known: %s", tostring(cd.readable), tostring(cd.start), tostring(cd.duration), tostring(cd.gcd), tostring(cd.known))
    local n = 0
    for _, unit in ipairs(Roster()) do
        if UnitExists(unit) then
            local list, why = Auras(unit, "HELPFUL|PLAYER")
            if not list then P("  %s: auras not readable (%s)", unit, tostring(why))
            else
                for _, a in ipairs(list) do
                    local match, rec = Read(a)
                    if match then
                        n = n + 1
                        P("  %s (%s): YOUR prayer [spell %s %s], charges %s, duration %s, ends %s", unit, tostring(UnitName(unit)), tostring(Plain(a.spellId) and a.spellId), tostring(Plain(a.name) and a.name), tostring(rec and rec.charges), tostring(rec and rec.duration), tostring(rec and rec.expiresAt))
                    end
                end
            end
        end
    end
    if n == 0 then P("  none of your own prayers found. Cast one and run this again (out of combat, then in combat).") end
    local lc = T.lastCast
    P("  last spell you cast: %s", lc and ("%s (%s), counted as Prayer of Mending: %s"):format(tostring(lc.id), tostring(lc.name), tostring(lc.matched)) or "none seen since the tracker started")
    local s = E.GetState()
    P("  model: %s / %s / %s, recipient %s, charges %s of %s, others %s", s.status, s.confidence, s.source, tostring(s.recipient and s.recipient.name), tostring(s.charges), tostring(s.maxCharges), tostring(s.others))
end

---------------------------------------------------------------------------
-- Wiring
---------------------------------------------------------------------------
R:OnInit(function() T.Refresh() end)
if R.Profiles and R.Profiles.OnChange then R.Profiles.OnChange(function() T.Refresh() end) end
