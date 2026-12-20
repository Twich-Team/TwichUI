-- Forever can return public table references whose contents are inaccessible to tainted addon Lua. Exercise the
-- production readers with hostile payload fixtures; these checks do not establish live-client taint acceptance.
local ROOT = ROOT or "../!!!TwichUI/"
local failures, checks = 0, 0
local function Check(ok, why)
    checks = checks + 1
    if not ok then failures = failures + 1; print("FAIL: " .. why) end
end
local SECRET = {}
local inaccessible, secretContents = {}, {}
local touches = { fields = 0, iterators = 0 }
local function Opaque(map)
    local value = setmetatable({}, { __index = function()
        touches.fields = touches.fields + 1
        error("attempted to index a table that cannot be accessed while tainted")
    end })
    map[value] = true
    return value
end
local denied, flagged = Opaque(inaccessible), Opaque(secretContents)
local w = { frames = {}, pending = {}, faults = {}, auraMode = "clear", idsMode = "normal", dataMode = "normal", native = {},
    auraCalls = 0, fallbackCalls = 0, durationCalls = 0 }
local c = setmetatable({}, { __index = _G }); c._G = c
local R = { init = {}, Profiles = {} }
c.TwichUI = R; c.TwichUIDB = { modules = {}, ui = {} }
function R:Enabled() return true end
function R:OnInit(fn) self.init[#self.init + 1] = fn end
function R.Fault(_, err) w.faults[#w.faults + 1] = err end
function R.Print() end
c.issecretvalue = function(value) return value == SECRET end
c.canaccesstable = function(value) return not inaccessible[value] end
c.issecrettable = function(value) return secretContents[value] == true end
local function GuardIterator(fn)
    return function(value)
        if inaccessible[value] or secretContents[value] then
            touches.iterators = touches.iterators + 1
            error("attempted to iterate a table that cannot be accessed while tainted")
        end
        return fn(value)
    end
end
c.ipairs, c.pairs, c.next = GuardIterator(ipairs), GuardIterator(pairs), GuardIterator(next)
c.GetTime = function() return 100 end
c.UnitClass = function() return "Priest", "PRIEST" end
c.UnitExists = function(unit) return unit == "player" or (type(unit) == "string" and unit:match("^raid%d+$") ~= nil) end
c.UnitGUID = function(unit) return "GUID-" .. unit end
c.UnitName = function(unit) return unit end
c.IsInRaid = function() return true end
c.IsInGroup = function() return true end
c.GetNumGroupMembers = function() return 40 end
c.IsPlayerSpell = function() return true end
c.InCombatLockdown = function() return true end
c.C_Secrets = { ShouldAurasBeSecret = function() return false end }
local prayer = { spellId = 1240848, name = "Prayer of Mending", applications = 3, duration = 30, expirationTime = 130, auraInstanceID = 7 }
c.C_Spell = {
    GetSpellInfo = function() return w.spellInfo or { name = "Prayer of Mending", iconID = 1 } end,
    GetSpellCooldown = function() return w.cooldownInfo or { startTime = 0, duration = 0, isOnGCD = false } end,
}
local function GetUnitAuras(unit, filter)
    w.auraCalls = w.auraCalls + 1
    if w.auraMode == "denied-list" then return denied end
    if w.auraMode == "flagged-list" then return flagged end
    if w.auraMode == "denied-row" then return { denied } end
    if w.auraMode == "flagged-row" then return { flagged } end
    if w.auraMode == "mixed-others" and filter == "HELPFUL" then
        if unit == "player" then return denied end
        if unit == "raid1" then return { prayer } end
    end
    return {}
end
c.C_UnitAuras = {
    GetUnitAuras = GetUnitAuras,
    GetAuraDataByIndex = function() w.fallbackCalls = w.fallbackCalls + 1; return denied end,
    GetUnitAuraInstanceIDs = function(unit)
        if w.idsMode == "denied" then return denied end
        if w.idsMode == "flagged" then return flagged end
        return w.native[unit] and { 7 } or {}
    end,
    GetAuraDataByAuraInstanceID = function(unit)
        if w.dataMode == "denied" then return denied end
        if w.dataMode == "flagged" then return flagged end
        return w.native[unit]
    end,
    GetAuraDuration = function() w.durationCalls = w.durationCalls + 1; return {} end,
    GetAuraApplicationDisplayCount = function() return "3" end,
}
c.C_Timer = {
    After = function(_, fn) w.pending[#w.pending + 1] = fn end,
    NewTicker = function() return { Cancel = function() end } end,
}
local function Stub()
    local frame = { events = {}, scripts = {} }
    return setmetatable(frame, { __index = function(_, key)
        if key == "CreateTexture" or key == "CreateFontString" then return Stub end
        if key == "SetScript" then return function(self, name, fn) self.scripts[name] = fn end end
        if key == "RegisterEvent" or key == "RegisterUnitEvent" then return function(self, event) self.events[event] = true end end
        if key == "UnregisterAllEvents" then return function(self) self.events = {} end end
        if type(key) == "string" and key:match("^%u") then return function() end end
    end })
end
c.CreateFrame = function() local frame = Stub(); w.frames[#w.frames + 1] = frame; return frame end
c.UIParent, c.PlayerFrame = Stub(), Stub()
local function Load(file) local fn = assert(loadfile(ROOT .. file)); setfenv(fn, c); fn() end
for _, file in ipairs({ "Config", "Spell", "Model", "Engine", "Tracker", "Native" }) do Load("echoes/" .. file .. ".lua") end
local S, C, T, N = R.EchoesSpell, R.EchoesConfig, R.EchoesTracker, R.EchoesNative

Check(S.Plain(denied) and S.Plain(flagged), "public references remain scalar-plain despite inaccessible contents")
Check(not S.ReadableTable(denied) and not S.ReadableTable(flagged), "table gate rejects denied access and secret-content flags separately")
Check(S.ReadableTable({}) and not S.ReadableTable(SECRET) and not S.ReadableTable("table"), "table gate accepts ordinary tables and rejects secret references and scalars")
local accessGate, contentsGate = c.canaccesstable, c.issecrettable
c.canaccesstable = nil
Check(not S.ReadableTable(flagged), "secret-content gate works when the access predicate is unavailable")
c.canaccesstable, c.issecrettable = accessGate, nil
Check(not S.ReadableTable(denied), "access gate works when the secret-content predicate is unavailable")
c.issecrettable = contentsGate

for _, mode in ipairs({ "denied-list", "flagged-list", "denied-row", "flagged-row" }) do
    w.auraMode, w.auraCalls = mode, 0
    local before = T.stats.tableRefused
    local ok, observation = pcall(T.Scan)
    Check(ok and observation.readable == false and observation.own == nil, "40-member raid " .. mode .. " is unknown rather than a confirmed absence")
    Check(T.stats.tableRefused == before + 41 and w.auraCalls == 41 and w.fallbackCalls == 0,
        mode .. " records only a bounded refusal count and does not retry alternate extraction")
end
w.auraMode = "mixed-others"
local ok, observation = pcall(T.Scan)
Check(ok and observation.others == nil and observation.othersLowerBound, "an unreadable early unit followed by a readable prayer does not count an unknown total or add to nil")
w.auraMode = "clear"
local api = c.C_UnitAuras
api.GetUnitAuras = nil
local before = T.stats.tableRefused
ok, observation = pcall(T.Scan)
Check(ok and observation.readable == false and T.stats.tableRefused == before + 41 and w.fallbackCalls == 41,
    "older indexed aura API rejects inaccessible rows without indexing them")
api.GetUnitAuras = GetUnitAuras

for _, payload in ipairs({ denied, flagged }) do
    w.spellInfo, w.cooldownInfo = payload, payload
    Check(S.Name() == S.FALLBACK_NAME and S.Icon() == S.FALLBACK_ICON, "inaccessible spell info leaves safe fallback artwork and name")
    local previous = T.stats.tableRefused
    local cooldownOK, cooldown = pcall(T.ReadCooldown)
    Check(cooldownOK and cooldown.readable == false and T.stats.tableRefused == previous + 1, "inaccessible cooldown info remains unreadable")
    Check(pcall(T.Probe), "diagnostic probe skips inaccessible spell fields")
end
w.spellInfo, w.cooldownInfo = nil, nil
T.Refresh()
local trackerEvent
for _, frame in ipairs(w.frames) do if frame.events.UNIT_SPELLCAST_SENT then trackerEvent = frame end end
for _, payload in ipairs({ denied, flagged }) do
    w.spellInfo = payload
    local previous = T.stats.tableRefused
    trackerEvent.scripts.OnEvent(trackerEvent, "UNIT_SPELLCAST_SUCCEEDED", "player", "opaque-cast", 12345)
    Check(T.stats.tableRefused == previous + 2 and T.stats.errors == 0 and not T.lastCast.matched,
        "cast-name lookup skips inaccessible spell-info fields without producing a tracking event")
end
w.spellInfo = nil

-- The old native display may retain an instance only while its current list and aura table are readable. Opaque
-- duration-object success must not promote a denied list or aura row back to a confirmed recipient.
w.native.raid1 = prayer
C.Set("nativeDisplay", true)
Check(N.state.status == "active", "native reader first establishes a readable recipient")
local eventFrame
for _, frame in ipairs(w.frames) do if frame.events.UNIT_AURA then eventFrame = frame end end
local function Fire(info)
    eventFrame.scripts.OnEvent(eventFrame, "UNIT_AURA", "raid1", info)
    local pending = w.pending; w.pending = {}
    for _, fn in ipairs(pending) do fn() end
end
for _, info in ipairs({ denied, flagged, { removedAuraInstanceIDs = denied }, { removedAuraInstanceIDs = flagged } }) do
    local previous = N.stats.tableRefused
    Fire(info)
    Check(#w.faults == 0 and N.stats.tableRefused == previous + 1, "native aura event rejects inaccessible info or removal arrays before access")
end
for _, mode in ipairs({ "denied", "flagged" }) do
    w.idsMode, w.dataMode = "normal", "normal"; N.Rescan()
    w.idsMode = mode
    local calls, previous = w.durationCalls, N.stats.tableRefused
    N.Rescan()
    Check(N.state.status == "unverified" and w.durationCalls == calls and N.stats.tableRefused == previous + 41,
        "native " .. mode .. " ID list does not infer a held recipient from duration-object success")
    w.idsMode, w.dataMode = "normal", "normal"; N.Rescan()
    w.dataMode = mode
    calls, previous = w.durationCalls, N.stats.tableRefused
    N.Rescan()
    Check(N.state.status == "unverified" and w.durationCalls == calls and N.stats.tableRefused == previous + 1,
        "native " .. mode .. " aura table is not adopted from an earlier held ID")
end
w.idsMode, w.dataMode = "normal", "normal"; N.Rescan()
w.native.raid1 = nil
Fire({ removedAuraInstanceIDs = { 7 } })
Check(N.state.status == "inactive" and #w.faults == 0, "readable removal still clears the native reader normally")
Check(touches.fields == 0 and touches.iterators == 0, "no forbidden payload field read or iterator was attempted")

if failures > 0 then print(failures .. " FAILED of " .. checks); os.exit(1) end
print("ECHOES TABLE ACCESS TESTS PASSED (" .. checks .. " checks)")
