-- Historical release upgrade paths and explicit profile reassociation. These
-- inputs were generated from released source and contain only synthetic data.
dofile(TESTS .. "harness.lua")

local FIX = TESTS .. "fixtures/profile_recovery/"
local ROOTS = {"TwichUIDB", "TwichUIBackupDB", "TwichUIShareDB", "TwichUIRestoreDB", "TwichUIChronicleDB",
    "TwichUILedgerDB", "TwichUIAdventureDB"}

local function Copy(value)
    if type(value) ~= "table" then return value end
    local out = {}
    for key, child in pairs(value) do out[Copy(key)] = Copy(child) end
    return out
end

local function Same(a, b)
    if type(a) ~= type(b) then return false end
    if type(a) ~= "table" then return a == b end
    for key, value in pairs(a) do if not Same(value, b[key]) then return false end end
    for key in pairs(b) do if a[key] == nil then return false end end
    return true
end

local function Saved(c)
    local values = {}
    for _, key in ipairs(ROOTS) do values[key] = Copy(c[key]) end
    return values
end

local function Logout(c)
    c.FireEvent("PLAYER_LOGOUT")
    return Saved(c)
end

local function Boot(fixture, name, realm, guid, delayed, beforeInit)
    local c = MakeClient(name, {"!!!TwichUI"})
    local identity = {name = name, realm = realm, guid = guid, combat = false}
    c.UnitName = function() return identity.name end
    c.UnitFullName = function() return identity.name, identity.realm end
    c.GetRealmName = function() return identity.realm end
    c.GetNormalizedRealmName = c.GetRealmName
    c.UnitGUID = function() return identity.guid end
    c.InCombatLockdown = function() return identity.combat end
    local nativeTime = c.time
    c.time = function(t) return t and nativeTime(t) or 1700000000 end
    c.print = function() end
    c.errors = {}
    c.geterrorhandler = function() return function(err) c.errors[#c.errors + 1] = tostring(err) end end
    for key, value in pairs(fixture) do c[key] = Copy(value) end
    if beforeInit then beforeInit(c) end
    c.LOADED["!!!TwichUI"] = true
    c.FireEvent("ADDON_LOADED", "!!!TwichUI")
    if not delayed then
        c.FireEvent("PLAYER_LOGIN")
        c.FireEvent("PLAYER_ENTERING_WORLD", true, false)
    end
    return c, c.TwichUI.Profiles, identity
end

local function ProfilePayload(db, PF, defaults, name)
    local source = name == db.profileState.live and db or db.profiles[name]
    assert(type(source) == "table", "profile is present: " .. name)
    local out = {}
    for _, group in ipairs({"modules", "ui", "gear"}) do
        out[group] = {}
        for key, value in pairs(source[group] or {}) do
            if group == "gear" and PF.GEAR[key] or group ~= "gear" and not PF.ACCOUNT[group][key] then
                out[group][key] = Copy(value)
            end
        end
    end
    for key, value in pairs(defaults) do
        if not PF.ACCOUNT.modules[key] and out.modules[key] == nil then out.modules[key] = value end
    end
    return out
end

local function PreservedProfiles(before, c)
    local db, R = c.TwichUIDB, c.TwichUI
    local names = {[before.profileState.live] = true}
    for name in pairs(before.profiles) do names[name] = true end
    for name in pairs(names) do
        assert(Same(ProfilePayload(before, R.Profiles, R.DEFAULT_MODULES, name),
            ProfilePayload(db, R.Profiles, R.DEFAULT_MODULES, name)), "complete normalized profile survived: " .. name)
    end
end

local function OtherData(before, c)
    local old, live = before.TwichUIDB, c.TwichUIDB
    assert(Same(old.ui.reduceSettingsMotion, live.ui.reduceSettingsMotion), "account motion setting survived")
    assert(Same(old.ui.barGlowsMemory, live.ui.barGlowsMemory), "character memory survived")
    assert(Same(old.gear.weights, live.gear.weights), "account weights survived")
    assert(Same(old.setup, live.setup) and Same(old.pins, live.pins), "unrelated core records survived")
    for _, key in ipairs({"TwichUIBackupDB", "TwichUIShareDB", "TwichUIRestoreDB"}) do
        assert(Same(before[key], c[key]), "unrelated saved root survived: " .. key)
    end
end

local before = dofile(FIX .. "released_v2.2.7_profiles.lua")
local ambiguous = dofile(FIX .. "released_v2.3.0_ambiguous_realm.lua")
local bare = dofile(FIX .. "released_v2.3.0_bare_realm.lua")
local reassigned = dofile(FIX .. "released_v2.3.0_reassigned.lua")
assert(before.TwichUIDB.schema == 2 and before.TwichUIDB.profileState.live == "Traveler B")
assert(ambiguous.TwichUIDB.ui.foodDrink.size == 51, "released blank-realm reproduction loaded the wrong same-name character")
assert(bare.TwichUIDB.profileKeys.Fresh == "Bare-name custom")
assert(reassigned.TwichUIDB.profileKeys["Fresh - Realm A"] == "Default"
    and reassigned.TwichUIDB.profiles["Bare-name custom"].ui.foodDrink.size == 67,
    "released completed-realm reproduction retained the original data under its bare mapping")

-- Complete identity on the real pre-update save resolves the intended shared
-- profile. Compare all logical profile payloads and normalize absent defaults.
do
    local c, PF = Boot(before, "Sample", "Realm A", "Player-1-1001")
    assert(PF.Available() and PF.Character() == "Sample - Realm A" and PF.Current() == "Traveler A")
    assert(c.TwichUIDB.ui.foodDrink.size == 43 and c.TwichUIDB.ui.foodDrink.showCount == false and c.TwichUIDB.ui.foodDrink.borderSize == 0)
    assert(c.TwichUIDB.ui.arrivalHold == "" and c.TwichUIDB.ui.futureFeature.flag == false
        and c.TwichUIDB.ui.futureFeature.number == 0 and next(c.TwichUIDB.ui.futureFeature.empty) == nil)
    assert(c.TwichUIDB.profileKeys["Companion - Realm A"] == "Traveler A")
    assert(c.TwichUIDB.profileKeys["Sample - Realm B"] == "Traveler B")
    PreservedProfiles(before.TwichUIDB, c)
    OtherData(before, c)
    local saved = Logout(c)
    local replacement, MP = Boot(saved, "Sample", "Realm A", "Player-1-9999")
    assert(not MP.Available(), "a new GUID claiming an already bound Name-Realm stays unresolved")
    assert(Same(replacement.TwichUIDB.profileKeys, saved.TwichUIDB.profileKeys), "replacement identity never changes the earlier character's mapping")
    PreservedProfiles(saved.TwichUIDB, replacement)
    local again, AP = Boot(saved, "Companion", "Realm A", "Player-1-1002")
    assert(AP.Current() == "Traveler A", "shared association survived logout and another character")
    PreservedProfiles(saved.TwichUIDB, again)
    local distinct, DP = Boot(Logout(again), "Sample", "Realm B", "Player-2-2001")
    assert(DP.Current() == "Traveler B" and distinct.TwichUIDB.ui.foodDrink.size == 51)
    PreservedProfiles(saved.TwichUIDB, distinct)
    assert(#c.errors == 0 and #again.errors == 0 and #distinct.errors == 0)
end

-- The released failure path remains unresolved when realm data is absent.
-- Runtime profile writes cannot damage another character's live settings.
do
    local c, PF = Boot(ambiguous, "Sample", "", "Player-1-1001")
    assert(not PF.Available() and PF.Character() == nil, "ambiguous same-name identity is unusable until resolved")
    assert(Same(c.TwichUIDB.profileKeys, ambiguous.TwichUIDB.profileKeys), "blank realm never changes mappings")
    assert(c.TwichUIDB.profileKeys.Sample == nil, "blank realm never creates a bare key")
    PreservedProfiles(ambiguous.TwichUIDB, c)
    local db = c.TwichUIDB
    local modules, ui, gear = db.modules, db.ui, db.gear
    db.ui.foodDrink.size = 99
    db.ui.futureFeature = {pending = true}
    db.modules.arrival = not db.modules.arrival
    db.gear.strictness = "eager"
    db.ui.reduceSettingsMotion = false   -- a real account-wide choice remains legitimate
    db.ui.barGlowsMemory = {newRecord = true}
    local saved = Logout(c)
    assert(c.TwichUIDB == db and db.modules == modules and db.ui == ui and db.gear == gear, "pending logout preserves live table identities")
    assert(Same(saved.TwichUIDB.profileKeys, ambiguous.TwichUIDB.profileKeys))
    PreservedProfiles(ambiguous.TwichUIDB, c)
    assert(saved.TwichUIDB.ui.reduceSettingsMotion == false and saved.TwichUIDB.ui.barGlowsMemory.newRecord,
        "pending logout preserves unrelated account and character changes")

    local late, LP, identity = Boot(before, "Sample", "", "Player-1-1001", true)
    assert(not LP.Available())
    local oldLiveUI = late.TwichUIDB.ui
    oldLiveUI.foodDrink.size = 99
    identity.realm = "Realm A"
    late.FireEvent("PLAYER_LOGIN"); late.FireEvent("PLAYER_ENTERING_WORLD", true, false)
    assert(LP.Available() and LP.Current() == "Traveler A", "realm received at login resolves the intended profile")
    assert(late.TwichUIDB.ui == oldLiveUI, "late resolution keeps live table identity")
    PreservedProfiles(before.TwichUIDB, late)

    local world, WP, id = Boot(before, "Sample", "", "Player-1-1001", true)
    world.FireEvent("PLAYER_LOGIN")
    assert(not WP.Available())
    id.realm = "Realm A"
    world.FireEvent("PLAYER_ENTERING_WORLD", true, false)
    assert(WP.Current() == "Traveler A", "realm received entering the world resolves the intended profile")
    PreservedProfiles(before.TwichUIDB, world)

    local stranger, SP = Boot(before, "NoRealm", "", "Player-1-9000")
    assert(SP.Available() and stranger.TwichUIDB.profileKeys.NoRealm==before.TwichUIDB.profileState.newCharacters,
        "a verified new character uses the intended default without any realm")
    local new, NP = Boot(before, "Newcomer", "Realm A", "Player-1-9001")
    assert(NP.Available() and NP.Current() == before.TwichUIDB.profileState.newCharacters)
    assert(new.TwichUIDB.profileKeys["Newcomer - Realm A"] == NP.Current(), "complete new identity uses the intended default")
    PreservedProfiles(before.TwichUIDB, new)
end

-- A missing target remains a recovery concern and retains its mapping.
do
    local missing = Copy(before)
    missing.TwichUIDB.profileKeys["Sample - Realm A"] = "No longer available"
    local c, PF = Boot(missing, "Sample", "Realm A", "Player-1-1001")
    assert(not PF.Available())
    assert(c.TwichUIDB.profileKeys["Sample - Realm A"] == "No longer available")
    PreservedProfiles(missing.TwichUIDB, c)
end

-- The bare-key output is genuine v2.3.0 data. A full identity arriving for
-- the first time must preserve it and allow a deliberate association.
do
    local c, PF = Boot(bare, "Fresh", "Realm A", "Player-1-1003")
    assert(not PF.Available() and c.TwichUIDB.profileKeys["Fresh - Realm A"] == nil)
    assert(c.TwichUIDB.profileKeys.Fresh == "Bare-name custom")
    local unchanged = Saved(c)
    local ok, token, summary = PF.PreviewRecovery("Bare-name custom")
    assert(ok and type(token) == "number" and type(summary) == "table" and summary.profile == "Bare-name custom")
    assert(Same(unchanged, Saved(c)), "the preview changes no saved roots")
    assert(PF.ConfirmRecovery(token))
    assert(PF.Available() and PF.Current() == "Bare-name custom" and PF.Character() == "Fresh - Realm A")
    assert(c.TwichUIDB.profileKeys.Fresh == "Bare-name custom" and c.TwichUIDB.profileKeys["Fresh - Realm A"] == "Bare-name custom")
    assert(c.TwichUIDB.ui.foodDrink.size == 67)
    PreservedProfiles(bare.TwichUIDB, c)
    local reload, RP = Boot(Logout(c), "Fresh", "Realm A", "Player-1-1003")
    assert(RP.Current() == "Bare-name custom" and reload.TwichUIDB.ui.foodDrink.size == 67)
end

-- A deliberate association can use an explicit matching legacy identity key
-- when the player's stable GUID is available and their realm is still unknown.
do
    local c, PF = Boot(ambiguous, "Sample", "", "Player-1-1001")
    local previewBefore=Saved(c)
    assert(PF.PreviewRecovery("Traveler A"), "an explicit profile choice can preview a GUID association without inventing a realm")
    assert(Same(previewBefore,Saved(c)),"GUID recovery preview is read-only")
    assert(not PF.PreviewRecovery("Traveler A", "Companion - Realm A"), "another character key is rejected")
    local anonymous, AnonymousPF = Boot(ambiguous, "Sample", "", nil)
    assert(not AnonymousPF.PreviewRecovery("Traveler A", "Sample - Realm A"), "explicit realm recovery requires a stable GUID")
    assert(Same(anonymous.TwichUIDB.profileKeys, ambiguous.TwichUIDB.profileKeys))
    local ok, token = PF.PreviewRecovery("Traveler A", "Sample - Realm A")
    assert(ok and PF.ConfirmRecovery(token))
    assert(PF.Current() == "Traveler A" and PF.Character() == "Sample - Realm A")
    assert(c.TwichUIDB.profileKeys["Sample - Realm B"] == "Traveler B")
    PreservedProfiles(ambiguous.TwichUIDB, c)
    local saved = Logout(c)
    local reload, RP = Boot(saved, "Sample", "", "Player-1-1001")
    assert(RP.Current() == "Traveler A" and reload.TwichUIDB.ui.foodDrink.size == 43,
        "strong identity association survives reload even before realm becomes available")
    local other, OP = Boot(saved, "Sample", "", "Player-2-2999")
    assert(not OP.Available() and other.TwichUIDB.profileKeys["Sample - Realm B"] == "Traveler B",
        "a different unknown GUID never inherits the prior character's association")
    local conflicting, CP = Boot(saved, "Sample", "Realm B", "Player-1-1001")
    assert(CP.Current()=="Traveler A" and Same(conflicting.TwichUIDB.profileKeys, saved.TwichUIDB.profileKeys),
        "verified GUID retains its profile across changed internal realm labels without rewriting other assignments")
end

-- The post-regression output has the new Default association and its old
-- custom profile. Confirmation must recheck source data, identity and combat.
do
    local c, PF, identity = Boot(reassigned, "Fresh", "Realm A", "Player-1-1003")
    assert(PF.Current() == "Default")
    local original = Saved(c)
    local ok, token = PF.PreviewRecovery("Bare-name custom")
    assert(ok and Same(original, Saved(c)))
    c.TwichUIDB.profiles["Bare-name custom"].ui.foodDrink.size = 68
    local changed = Saved(c)
    assert(not PF.ConfirmRecovery(token) and Same(changed, Saved(c)), "changed source data makes preview stale")
    c.TwichUIDB.profiles["Bare-name custom"].ui.foodDrink.size = 67

    ok, token = PF.PreviewRecovery("Bare-name custom")
    assert(ok)
    identity.guid = "Player-1-9999"
    local wrong = Saved(c)
    assert(not PF.ConfirmRecovery(token) and Same(wrong, Saved(c)), "changed identity makes preview stale")
    identity.guid = "Player-1-1003"

    ok, token = PF.PreviewRecovery("Bare-name custom")
    assert(ok)
    identity.combat = true
    local combat = Saved(c)
    assert(not PF.ConfirmRecovery(token) and Same(combat, Saved(c)), "confirmation refused in combat without changes")
    identity.combat = false

    ok, token = PF.PreviewRecovery("Bare-name custom")
    assert(ok and PF.ConfirmRecovery(token))
    assert(PF.Current() == "Bare-name custom" and c.TwichUIDB.ui.foodDrink.size == 67)
    assert(c.TwichUIDB.profileKeys.Fresh == "Bare-name custom")
    assert(c.TwichUIDB.profileKeys["Fresh - Realm A"] == "Bare-name custom")
    assert(not PF.ConfirmRecovery(token), "an accepted preview token cannot be replayed")
    PreservedProfiles(reassigned.TwichUIDB, c)
    OtherData(reassigned, c)

    -- Recovery leaves a reversible snapshot. Returned data is independent,
    -- and restoration only creates an explicitly named new profile.
    local recovery = assert(c.TwichUI.ProfileRecovery)
    local snapshot
    for _, entry in ipairs(recovery.List()) do
        if entry.name == "Default" then
            local candidate = recovery.Snapshot(entry.id)
            if candidate and candidate.data and candidate.data.modules then snapshot = candidate; break end
        end
    end
    assert(snapshot, "the outgoing profile was backed up before reassociation")
    local id = snapshot.id
    local payload = Copy(snapshot.data)
    snapshot.data.modules.arrival = not snapshot.data.modules.arrival
    assert(Same(payload, recovery.Snapshot(id).data), "snapshot reads do not alias stored backup data")
    local saved = Logout(c)
    local reload, RP, restoredIdentity = Boot(saved, "Fresh", "Realm A", "Player-1-1003")
    local stable = Saved(reload)
    assert(not RP.RestoreSnapshot(id, "Traveler A") and Same(stable, Saved(reload)), "restoration preserves existing named profiles")
    restoredIdentity.combat = true
    assert(not RP.RestoreSnapshot(id, "Recovered Default copy") and Same(stable, Saved(reload)), "snapshot restoration is refused in combat")
    restoredIdentity.combat = false
    assert(RP.RestoreSnapshot(id, "Recovered Default copy"))
    assert(RP.Current() == "Recovered Default copy")
    PreservedProfiles(saved.TwichUIDB, reload)
    local newData = ProfilePayload(reload.TwichUIDB, RP, reload.TwichUI.DEFAULT_MODULES, "Recovered Default copy")
    local expected = {profileState = {live = "snapshot"}, modules = payload.modules, ui = payload.ui, gear = payload.gear}
    assert(Same(newData, ProfilePayload(expected, RP, reload.TwichUI.DEFAULT_MODULES, "snapshot")))
    local again, AP = Boot(Logout(reload), "Fresh", "Realm A", "Player-1-1003")
    assert(AP.Current() == "Recovered Default copy", "restored assignment persists across a fresh mock client")
    PreservedProfiles(saved.TwichUIDB, again)
end

-- A build which does not understand a future schema must preserve its
-- recovery metadata as well as its actual settings through normal logout.
do
    local future = Copy(reassigned)
    future.TwichUIDB.schema = 99
    future.TwichUIDB.profileRecovery = {version = 99, unknown = {explicit = false, snapshot = {}}}
    local c, PF = Boot(future, "Fresh", "Realm A", "Player-1-1003")
    assert(not PF.Available() and not PF.PreviewRecovery("Bare-name custom"))
    assert(not PF.RestoreSnapshot(1, "A recovered profile"))
    assert(Same(Logout(c).TwichUIDB, future.TwichUIDB), "downgrade holds newer recovery metadata and complete profiles")
end

-- An interrupted legitimate migration step may already have changed its
-- private working copy. The original root must be held out of reach of the
-- remainder of that session and returned at the logout boundary.
do
    local legacy = dofile(TESTS .. "fixtures/saved_v3.0.12.lua")
    local c, PF = Boot(legacy, "Rich", "Forever", "Player-1-3012", false, function(client)
        client.TwichUI.Persist.STEPS[2] = function(work, ctx)
            -- A migration bug must be contained even without ctx.own.
            work.ui.foodDrink.size = 999
            work.profiles = {Incomplete = {ui = {draft = true}}}
            error("synthetic interrupted profile migration")
        end
    end)
    local P = c.TwichUI.Persist
    assert(P.IsHeld("TwichUIDB") and P.Report().main.outcome == "failed" and not PF.Available())
    assert(table.concat(PF.DiagnosticLines(false),"\n"):find("Failed migration step: 2",1,true),
        "migration diagnosis identifies the failing step without exposing settings")
    assert(not PF.RestoreSnapshot(1, "A recovered profile"))
    c.TwichUIDB.ui = {foodDrink = {size = 7}, futureFeature = {runtimeOnly = true}}
    local saved = Logout(c)
    assert(Same(saved.TwichUIDB, legacy.TwichUIDB), "failed migration and subsequent runtime mutations leave the source root unchanged")
    local reload, RP = Boot(saved, "Rich", "Forever", "Player-1-3012")
    assert(RP.Available() and RP.Current() == "Default" and reload.TwichUIDB.ui.foodDrink.size == 44,
        "next startup with a complete migration succeeds using the original settings")
end

-- Destructive profile operations preserve the outgoing configuration in a
-- snapshot taken before changing or deleting the named profile.
do
    local c, PF = Boot(before, "Sample", "Realm A", "Player-1-1001")
    local recovery = c.TwichUI.ProfileRecovery
    assert(PF.CopyFrom("Traveler B"))
    local latest = recovery.List()[1]
    assert(latest and latest.name == "Traveler A" and recovery.Snapshot(latest.id).data.ui.foodDrink.size == 43,
        "copy preserves the receiving profile's prior data")
    c.TwichUIDB.ui.foodDrink.size = 59
    assert(PF.Reset())
    latest = recovery.List()[1]
    assert(latest and latest.name == "Traveler A" and recovery.Snapshot(latest.id).data.ui.foodDrink.size == 59,
        "reset preserves the receiving profile's prior data")
    assert(PF.Duplicate("Disposable"))
    c.TwichUIDB.ui.futureFeature = {keep = false}
    assert(PF.Switch("Traveler A"))
    assert(PF.Delete("Disposable"))
    latest = recovery.List()[1]
    assert(latest and latest.name == "Disposable" and recovery.Snapshot(latest.id).data.ui.futureFeature.keep == false,
        "explicit deletion preserves the deleted profile's data")
end

-- Logout finalization follows every TwichUI listener, including listeners
-- registered after persistence initialization. Runtime data must not leak back.
do
    local fixture=Copy(before);fixture.TwichUIDB.schema=99
    local c=Boot(fixture,"Sample","Realm A","Player-1-1001")
    c.TwichUI:On("PLAYER_LOGOUT",function() c.TwichUIDB.ui.lateRuntimeWrite=true end)
    local saved=Logout(c)
    assert(Same(saved.TwichUIDB,fixture.TwichUIDB),"late logout writers cannot overwrite held future settings")
end
do
    local c=Boot(before,"Sample",nil,"Player-1-1001")
    local PF=c.TwichUI.Profiles
    assert(table.concat(PF.DiagnosticLines(false),"\n"):find("realm=pending",1,true))
    assert(table.concat(PF.DiagnosticLines(true),"\n"):find("Client character: Sample; realm: unknown",1,true),
        "opt-in identity diagnostics remain useful before a character key resolves")
    local live=Copy(c.TwichUIDB.ui)
    c.TwichUI:On("PLAYER_LOGOUT",function() c.TwichUIDB.ui.foodDrink.size=1000 end)
    local saved=Logout(c)
    assert(Same(saved.TwichUIDB.ui,live),"unresolved profile settings are protected from late logout writes")
end
do
    local c,PF=Boot(before,"Sample","Realm A","Player-1-1001")
    c.TwichUIDB.ui.futurePrivateValue="never include setting values in diagnostic reports"
    local saved=Saved(c)
    local report=table.concat(PF.DiagnosticLines(false),"\n")
    assert(not report:find("Sample",1,true) and not report:find("Traveler A",1,true)
        and not report:find("never include setting",1,true),"default profile report excludes identities and settings")
    assert(table.concat(PF.DiagnosticLines(true),"\n"):find("Sample - Realm A",1,true),"names are an explicit diagnostic option")
    PF.Command("diagnose")
    assert(Same(saved,Saved(c)),"diagnosis does not initialize, migrate or modify saved data")
end

-- Confirmation never applies a preview made against different bookkeeping,
-- even when no ordinary option or apply-generation changed in the meantime.
do
    local c,PF=Boot(before,"Sample","Realm A","Player-1-1001")
    assert(PF.Reset())
    local id=c.TwichUI.ProfileRecovery.List()[1].id
    local savedBefore=Saved(c)
    local ok,token,summary=PF.PreviewSnapshot(id,"Recovered settings")
    assert(ok and summary.operation=="restore-as-new" and type(summary.changes.modules)=="number"
        and type(summary.changes.ui)=="number" and type(summary.changes.gear)=="number"
        and Same(savedBefore,Saved(c)), "review compares prepared choices without writing saved state")
    c.TwichUIDB.profileKeys["Another - Realm B"]="Traveler A"
    local saved=Saved(c)
    local applied,code=PF.ConfirmRecovery(token)
    assert(not applied and code=="stale-recovery" and Same(saved,Saved(c)),"changed assignments invalidate snapshot previews")
    ok,token=PF.PreviewRecovery("Traveler B");assert(ok)
    c.TwichUIDB.profileState.newCharacters="Traveler B"
    saved=Saved(c)
    applied,code=PF.ConfirmRecovery(token)
    assert(not applied and code=="stale-recovery" and Same(saved,Saved(c)),"changed default assignments invalidate recovery previews")
    ok,token=PF.PreviewRecovery("Traveler B");assert(ok)
    c.TwichUIDB.profiles[PF.Current()]={modules={},ui={forensicChoice=false},gear={}}
    saved=Saved(c)
    applied,code=PF.ConfirmRecovery(token)
    assert(not applied and code=="stale-recovery" and Same(saved,Saved(c)),"a new conflicting stored record invalidates a recovery preview")
    assert(not PF.Switch("Traveler B"),"ordinary operations also refuse a conflicting live record")
end

-- Explicit Forget preserves its prior association and settings before retiring
-- a GUID hint, allowing a deliberately recreated character to be identified.
do
    local c,PF=Boot(before,"Sample","Realm A","Player-1-1001")
    local V=c.TwichUI.ProfileRecovery
    local key="Other - Realm B"
    c.TwichUIDB.profileKeys[key]="Traveler B"
    assert(V.Bind("Player-1-2002",key,"Traveler B"))
    assert(PF.Forget(key))
    assert(c.TwichUIDB.profileKeys[key]==nil and not V.Binding("Player-1-2002"))
    local snapshot=V.Snapshot(V.List()[1].id)
    assert(snapshot.kind=="forget" and snapshot.assignment.key==key and snapshot.assignment.previous=="Traveler B")
    assert(PF.Exists("Traveler B"),"forget does not delete the profile")
    assert(V.CanBind("Player-1-2003",key,"Traveler B"),"explicit Forget retires the former character identity")
end

do
    local c,PF=Boot(before,"Sample","Realm A","Player-1-1001")
    local saved=Logout(c)
    saved.TwichUIDB.profileKeys["Sample - Realm A"]=nil
    local renamed,RP=Boot(saved,"Renamed","Realm C","Player-1-1001")
    assert(not RP.Available() and RP.Current()==nil,"a stale GUID hint does not silently assign defaults after a name or realm change")
    PreservedProfiles(saved.TwichUIDB,renamed)
end
do
    local fixture=Copy(before)
    fixture.TwichUIDB.profiles["Future record"]={modules={},ui={},gear={},futureGroup={explicit=false}}
    local c,PF=Boot(fixture,"Sample","Realm A","Player-1-1001")
    assert(not PF.Switch("Future record") and not PF.Delete("Future record"),"unsupported profile envelopes stay untouched")
    assert(not PF.Create("Future record") and not PF.Duplicate("future RECORD")
        and not PF.Rename(PF.Current(),"Future record"),"unsupported records reserve their names for recovery")
    c.TwichUIDB.profiles["Unreadable record"]=false
    assert(not PF.Create("Unreadable record") and PF.NameTaken("unreadable RECORD"),"unreadable records also reserve their names")
    assert(Same(fixture.TwichUIDB.profiles["Future record"],c.TwichUIDB.profiles["Future record"]))
    c.TwichUIDB.profiles["Raw recovery"]={modules={},ui={futureToggle=false},gear={unknownFutureWeight=0}}
    assert(PF.Delete("Raw recovery"))
    local V=c.TwichUI.ProfileRecovery
    local snapshot=V.Snapshot(V.List()[1].id)
    assert(snapshot.data.gear.unknownFutureWeight==0 and snapshot.data.ui.futureToggle==false,
        "destructive operation captures the stored record without filtering unknown values")
    c.TwichUIDB.profiles["Partial record"]={modules={quietLogin=false}}
    assert(PF.Exists("Partial record") and PF.Delete("Partial record"),"valid partial profile records remain supported")
    snapshot=V.Snapshot(V.List()[1].id)
    assert(snapshot.data.modules.quietLogin==false and next(snapshot.data.ui)==nil and next(snapshot.data.gear)==nil,
        "partial-record snapshots add only missing empty containers")
end

do
    local fixture=Copy(before)
    local live=fixture.TwichUIDB.profileState.live
    fixture.TwichUIDB.profiles[live]={modules={},ui={forensicChoice=false},gear={}}
    local c,PF=Boot(fixture,"Sample","Realm A","Player-1-1001",false,function(client)
        client.TwichUI.Persist.FreeProfileName=function() return nil end
    end)
    assert(not PF.Available() and not PF.PreviewRecovery("Traveler B"),"an unresolved duplicate live name locks selection and recovery writes")
    assert(c.TwichUIDB.profiles[live].ui.forensicChoice==false,"name exhaustion never overwrites the second stored record")
    assert(Logout(c).TwichUIDB.profiles[live].ui.forensicChoice==false,"the conflicting record survives logout")
end

-- Forever surnames must never become invented realm/profile identities.
do
    local c,PF=Boot(before,"Sample",nil,"Player-1-1001",false,function(client)
        client.UnitFullName=function() return "Sample","Surname" end
    end)
    assert(not PF.Available() and PF.Character()==nil,"a surname is not an authoritative realm")
    assert(c.TwichUIDB.profileKeys["Sample - Surname"]==nil,"no surname-based mapping is created")
    local ok,token=PF.PreviewRecovery("Traveler A","Sample - Realm A")
    assert(ok and PF.ConfirmRecovery(token),"explicit legacy association establishes a verified GUID binding without realms")
    local saved=Logout(c)
    local reload,RP=Boot(saved,"Sample",nil,"Player-1-1001",false,function(client)
        client.UnitFullName=function() return "Sample","Surname" end
    end)
    assert(RP.Available() and RP.Current()=="Traveler A" and RP.Character()=="Sample - Realm A",
        "GUID binding resolves the preserved profile after realm-less reload")
    assert(reload.TwichUIDB.profileKeys["Sample - Surname"]==nil)
end
do
    local c,PF=Boot({},"Newcomer",nil,"Player-1-1007")
    assert(PF.Available() and PF.Current()=="Default" and PF.Character()=="Newcomer",
        "a fresh Forever installation uses functional defaults with GUID identity and no realm")
    local old,OP=Boot(before,"Sample",nil,"Player-1-1001")
    local ok,token=OP.PreviewRecovery("Traveler A")
    assert(ok and OP.ConfirmRecovery(token),"realm-less approval can establish a new GUID key without choosing an old alias")
    assert(old.TwichUIDB.profileKeys["Sample - Player-1-1001"]=="Traveler A")
    assert(old.TwichUIDB.profileKeys["Sample - Realm A"]==before.TwichUIDB.profileKeys["Sample - Realm A"],
        "the historical assignment is retained")
end

do
    local fixture=Copy(before)
    fixture.TwichUIDB.profileKeys["Sample - Realm B"]=nil
    local c,PF=Boot(fixture,"Sample",nil,"Player-1-1001")
    assert(PF.Current()=="Traveler A" and PF.Character()=="Sample","unambiguous legacy settings migrate to character-name fallback")
    assert(c.TwichUIDB.profileKeys.Sample=="Traveler A" and c.TwichUIDB.profileKeys["Sample - Realm A"]=="Traveler A")
    local saved=Logout(c)
    local reload,RP=Boot(saved,"Renamed", "Changing Internal Label", "Player-1-1001")
    assert(RP.Current()=="Traveler A" and RP.Character()=="Sample","GUID identity survives character or internal server label changes")
    PreservedProfiles(fixture.TwichUIDB,reload)
    local other,OP=Boot(saved,"Sample",nil,"Player-1-1008")
    assert(not OP.Available() and other.TwichUIDB.profileKeys.Sample=="Traveler A",
        "a reused name cannot inherit aliases owned by another verified GUID")
end

-- The existing Workshop GUID record, unlike the bare name or a surname,
-- proves ownership of an old profile association even when two aliases conflict.
local function WorkshopRecoveryFixture()
    local fixture=Copy(reassigned)
    local db=fixture.TwichUIDB
    db.profileKeys.Fresh="Default"
    db.profileKeys["Fresh - Internal Server"]="Bare-name custom"
    db.workshop={v=1,chars={["Fresh - Internal Server"]={guid="Player-1-1003",queue={}}}}
    return fixture
end

do
    local fixture=WorkshopRecoveryFixture()
    local c,PF=Boot(fixture,"Fresh",nil,"Player-1-1003")
    assert(PF.Available() and not PF.NeedsRecovery() and PF.Current()=="Bare-name custom",
        "unique saved Workshop GUID ownership resolves the profile before conflicting realm-free aliases")
    assert(PF.Character()=="Fresh - Internal Server" and c.TwichUIDB.ui.foodDrink.size==67)
    assert(Same(c.TwichUIDB.profileKeys,fixture.TwichUIDB.profileKeys),"automatic recovery retains every old association")
    assert(Same(c.TwichUIDB.workshop,fixture.TwichUIDB.workshop),"the ownership evidence is read-only")
    PreservedProfiles(fixture.TwichUIDB,c)
    local V=c.TwichUI.ProfileRecovery
    assert(V.Binding("Player-1-1003").key=="Fresh - Internal Server")
    local snapshot=V.Snapshot(V.List()[1].id)
    assert(snapshot.name=="Default" and snapshot.kind=="login-select","outgoing settings are captured before replacing the live configuration")
    local saved=Logout(c)
    -- A verified binding remains sufficient, even if the Workshop record
    -- is unavailable in a subsequent client session.
    saved.TwichUIDB.workshop=nil
    local again,AP=Boot(saved,"Fresh",nil,"Player-1-1003")
    assert(AP.Current()=="Bare-name custom" and again.TwichUIDB.ui.foodDrink.size==67)
    PreservedProfiles(saved.TwichUIDB,again)
end

do
    local fixture=WorkshopRecoveryFixture()
    local c,PF,identity=Boot(fixture,"Fresh",nil,nil)
    assert(PF.NeedsRecovery() and not PF.Available())
    local events=0
    PF.OnChange(function(kind) if kind=="select" then events=events+1 end end)
    identity.guid="Player-1-1003"
    identity.combat=true
    local held=Saved(c)
    local ok,reason=PF.TryAutomaticRecovery()
    assert(not ok and reason=="combat" and Same(held,Saved(c)),"automatic recovery cannot switch a profile during combat")
    identity.combat=false
    assert(PF.TryAutomaticRecovery() and PF.Current()=="Bare-name custom" and events==1,
        "when the GUID becomes available later the guided retry uses the same safe transaction")
    assert(not PF.NeedsRecovery())
    PreservedProfiles(fixture.TwichUIDB,c)
end

do
    local fixture=WorkshopRecoveryFixture()
    fixture.TwichUIDB.workshop.chars["Fresh - Other"]={guid="Player-1-1003"}
    fixture.TwichUIDB.profileKeys["Fresh - Other"]="Bare-name custom"
    local c,PF=Boot(fixture,"Fresh",nil,"Player-1-1003")
    assert(PF.NeedsRecovery() and not PF.Available(),"duplicate GUID proof remains ambiguous even for the same profile")
    assert(not PF.TryAutomaticRecovery())
    assert(Same(c.TwichUIDB.profileKeys,fixture.TwichUIDB.profileKeys))
    assert(Same(c.TwichUIDB.workshop,fixture.TwichUIDB.workshop))
    PreservedProfiles(fixture.TwichUIDB,c)
end

do
    local fixture=WorkshopRecoveryFixture()
    fixture.TwichUIDB.profileKeys["Fresh - Internal Server"]="Missing profile"
    local c,PF=Boot(fixture,"Fresh",nil,"Player-1-1003")
    assert(PF.NeedsRecovery() and not PF.Available(),"missing verified target cannot fall back to defaults")
    assert(not PF.TryAutomaticRecovery())
    assert(Same(c.TwichUIDB.profileKeys,fixture.TwichUIDB.profileKeys))
    PreservedProfiles(fixture.TwichUIDB,c)
end

do
    local fixture=WorkshopRecoveryFixture()
    fixture.TwichUIDB.profileRecovery={version=1,nextID=1,snapshots={},history={},
        identities={["Player-1-BBBB"]={key="Fresh - Internal Server",profile="Bare-name custom"}}}
    local c,PF=Boot(fixture,"Fresh",nil,"Player-1-1003")
    assert(PF.NeedsRecovery() and not PF.Available(),"conflicting verified GUID ownership refuses automatic recovery")
    assert(not PF.TryAutomaticRecovery())
    assert(Same(c.TwichUIDB.profileKeys,fixture.TwichUIDB.profileKeys))
    assert(c.TwichUIDB.profileRecovery.identities["Player-1-BBBB"].key=="Fresh - Internal Server")
    PreservedProfiles(fixture.TwichUIDB,c)
end

do
    local fixture=WorkshopRecoveryFixture()
    fixture.TwichUIDB.ui.largeFutureSetting=string.rep("x",140000)
    local c,PF=Boot(fixture,"Fresh",nil,"Player-1-1003")
    local needed,reason=PF.NeedsRecovery()
    assert(needed and reason=="limit" and not PF.Available(),"oversized outgoing configuration blocks the automatic transaction")
    assert(not PF.TryAutomaticRecovery() and Same(c.TwichUIDB.profileKeys,fixture.TwichUIDB.profileKeys))
    assert(c.TwichUIDB.ui.largeFutureSetting==fixture.TwichUIDB.ui.largeFutureSetting)
    PreservedProfiles(fixture.TwichUIDB,c)
end

do
    local fixture=WorkshopRecoveryFixture()
    fixture.TwichUIDB.workshop.chars["Fresh - Internal Server"].guid="Player-1-9999"
    fixture.TwichUIDB.profileKeys.Fresh="Bare-name custom"
    fixture.TwichUIDB.profileKeys["Fresh - Realm A"]="Bare-name custom"
    local c,PF=Boot(fixture,"Fresh",nil,"Player-1-1003",true)
    local notices=0
    PF.OnChange(function(kind) if kind=="recovery-needed" then notices=notices+1 end end)
    c.FireEvent("PLAYER_LOGIN")
    c.FireEvent("PLAYER_ENTERING_WORLD",true,false)
    assert(notices==1,"guided recovery notification is issued once after automatic proof fails")
    assert(PF.NeedsRecovery() and not PF.Available(),
        "matching profile names cannot override another character's exact Workshop GUID")
    assert(not PF.TryAutomaticRecovery() and Same(c.TwichUIDB.profileKeys,fixture.TwichUIDB.profileKeys))
end

do
    local fixture=WorkshopRecoveryFixture()
    fixture.TwichUIDB.workshop.chars["Fresh - Internal Server"].guid="Player-1-9999"
    local c,PF=Boot(fixture,"Fresh",nil,"Player-1-1003")
    assert(PF.NeedsRecovery() and not PF.TryAutomaticRecovery(),"without matching ownership the owner must choose a profile")
    local events=0
    PF.OnChange(function(kind) if kind=="reassociate" then events=events+1 end end)
    assert(PF.RecoverProfile("Bare-name custom") and events==1 and not PF.NeedsRecovery())
    assert(PF.Current()=="Bare-name custom" and c.TwichUIDB.ui.foodDrink.size==67)
    for key,profile in pairs(fixture.TwichUIDB.profileKeys) do
        assert(c.TwichUIDB.profileKeys[key]==profile,"guided recovery retains historical mapping " .. key)
    end
    assert(Same(c.TwichUIDB.workshop,fixture.TwichUIDB.workshop))
    PreservedProfiles(fixture.TwichUIDB,c)
end

-- A large preserved profile does not need a redundant content backup when
-- the approved operation only adds a verified character association.
do
    local fixture=Copy(before)
    fixture.TwichUIDB.ui.largeFutureSetting=string.rep("x",140000)
    local c,PF=Boot(fixture,"Sample",nil,"Player-1-1001")
    local needed,reason=PF.NeedsRecovery()
    assert(needed and reason=="limit")
    local preserved=fixture.TwichUIDB.profileState.live
    local other=preserved=="Traveler A" and "Traveler B" or "Traveler A"
    local saved=Saved(c)
    local ok,code=PF.RecoverProfile(other)
    assert(not ok and code=="limit" and Same(saved,Saved(c)),"a copy is still required for a replacement")
    local legacyKey
    for key,profile in pairs(fixture.TwichUIDB.profileKeys) do
        if key:sub(1,9)=="Sample - " and profile~=preserved then legacyKey=key;break end
    end
    assert(legacyKey,"fixture has a different historical assignment")
    local preview,token=PF.PreviewRecovery(preserved,legacyKey)
    assert(preview)
    ok,code=PF.ConfirmRecovery(token)
    assert(not ok and code=="limit" and Same(saved,Saved(c)),"same-profile recovery must still protect a replaced assignment")
    assert(PF.RecoverProfile(preserved),"association-only recovery must work even for a large preserved profile")
    assert(PF.Available() and PF.Current()==preserved)
    PreservedProfiles(fixture.TwichUIDB,c)
    for key,name in pairs(fixture.TwichUIDB.profileKeys) do assert(c.TwichUIDB.profileKeys[key]==name) end
    local reloaded,RP=Boot(Logout(c),"Sample",nil,"Player-1-1001")
    assert(RP.Available() and RP.Current()==preserved,"verified association survives reload")
    PreservedProfiles(fixture.TwichUIDB,reloaded)
end

print("PASSED test_profile_recovery")
