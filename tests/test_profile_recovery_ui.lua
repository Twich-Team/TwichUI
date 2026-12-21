-- Guided recovery uses the real profile service and synthetic release data.
dofile(TESTS .. "harness.lua")
dofile(TESTS .. "settings_mock.lua")

local FIX = TESTS .. "fixtures/profile_recovery/released_v2.3.0_ambiguous_realm.lua"
local GUID = "Player-1-1001"

local function Copy(value)
    if type(value) ~= "table" then return value end
    local out = {}
    for k, v in pairs(value) do out[k] = Copy(v) end
    return out
end

local function Same(a, b)
    if type(a) ~= type(b) then return false end
    if type(a) ~= "table" then return a == b end
    for k, v in pairs(a) do if not Same(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

local function Configure(c, fixture, identity)
    for key, value in pairs(fixture) do c[key] = Copy(value) end
    c.UnitName = function() return "Sample" end
    c.GetRealmName = function() return identity.realm end
    c.GetNormalizedRealmName = c.GetRealmName
    c.UnitGUID = function() return identity.guid end
    c.InCombatLockdown = function() return identity.combat end
    c.print = function() end
end

-- The actual page's picker, confirmation button, inline refusal, and return
-- to the ordinary profile controls after a successful recovery.
do
    local identity = { guid = GUID, combat = false }
    local c, S = SettingsClient({ name = "Sample", beforeInit = function(c)
        Configure(c, dofile(FIX), identity)
        c.C_AddOns.LoadAddOn = function() return false, "DISABLED" end
    end })
    local R, db = c.TwichUI, c.TwichUIDB
    local PF, K = R.Profiles, S.K
    local choice = K.rowsById.profileCurrent
    local use = K.rowsById["profiles:restore-selected-profile"]
    local retry = K.rowsById["profiles:find-my-profile-automatically"]
    local later = K.rowsById["profiles:decide-later"]
    local status = K.rowsById["profiles:recovery-status"]
    local setting = S.variables.TWICHUI_profileCurrent
    assert(PF.NeedsRecovery() and not PF.Available())
    assert(choice:GetName() == "Choose saved profile" and setting:GetValue() == "")
    assert(use:Shown() and not use:Enabled(), "no profile is automatically selected")
    assert(retry:Shown() and later:Shown() and not status:Shown())
    local managed = {"profiles:make-a-profile", "profiles:delete-or-reset", "profiles:new-profile",
        "profiles:duplicate-current", "profileCopyFrom", "profiles:rename", "profileDelete", "profiles:reset-current-profile"}
    for _, id in ipairs(managed) do assert(not K.rowsById[id]:Shown(), id .. " must be hidden during recovery") end
    local names = {}
    for _, option in ipairs(choice.choices()) do names[option.value] = true end
    assert(names[""] and names["Traveler A"] and names["Traveler B"], "existing choices are offered")
    local state, keys, saved = Copy(db.profileState), Copy(db.profileKeys), Copy(db.profiles)
    setting:SetValue("Traveler A")
    assert(use:Enabled() and setting:GetValue() == "Traveler A")
    assert(not PF.Available() and Same(state, db.profileState) and Same(keys, db.profileKeys) and Same(saved, db.profiles),
        "choosing a name alone must not change profiles or associations")
    assert(not setting:SetValueToDefault(), "the choice cannot be reset by Settings defaults")
    later.click()
    assert(PF.NeedsRecovery() and Same(keys, db.profileKeys), "deciding later does not change the saved association")
    assert(R:OpenSettings("profiles") and c.opened == "profiles", "the player can reopen Profiles")

    retry.click()
    assert(status:Shown() and not status.detail():find("/tui", 1, true), "automatic retry explains an unresolved match inline")
    assert(not PF.Available() and Same(keys, db.profileKeys))
    identity.combat = true
    assert(not use:Enabled(), "recovery application is disabled in combat")
    use.click()
    assert(status.detail():find("combat", 1, true) and Same(keys, db.profileKeys))
    identity.combat = false
    identity.guid = nil
    use.click()
    assert(status:Shown() and not status.detail():find("/tui", 1, true) and Same(keys, db.profileKeys),
        "a real recovery refusal is explained inline and preserves the original assignment")
    identity.guid = GUID
    use.click()
    assert(PF.Available() and PF.Current() == "Traveler A" and not PF.NeedsRecovery())
    assert(db.ui.foodDrink.size == 43 and db.profiles["Traveler B"].ui.foodDrink.size == 51)
    for key, name in pairs(keys) do assert(db.profileKeys[key] == name) end
    assert(not use:Shown() and not retry:Shown() and not later:Shown() and not status:Shown())
    assert(choice:GetName() == "Current profile" and setting:GetValue() == "Traveler A")
    for _, id in ipairs(managed) do assert(K.rowsById[id]:Shown(), id .. " returns after recovery") end
end

-- A light settings companion records actual opens at the usual loader
-- boundary. Profile recovery and game event dispatch remain real.
local function Client(identity, fixture, unavailable)
    local c = MakeClient("Sample", {"!!!TwichUI", "TwichUI_Settings"})
    Configure(c, fixture, identity)
    local opens, loads, shown = {}, 0, false
    c.C_AddOns.LoadAddOn = function(name)
        assert(name == "TwichUI_Settings")
        loads = loads + 1
        if unavailable then return false, "DISABLED" end
        c.TwichUI.SettingsUI = {
            Open = function(page) opens[#opens + 1] = page; shown = true end,
            Close = function() shown = false end,
            IsShown = function() return shown end,
        }
        return true
    end
    c.LOADED["!!!TwichUI"] = true
    c.FireEvent("ADDON_LOADED", "!!!TwichUI")
    return c, opens, function() return loads end
end

do
    local identity = {guid = GUID, combat = false}
    local c, opens, loads = Client(identity, dofile(FIX))
    local R = c.TwichUI
    assert(R.Profiles.NeedsRecovery() and loads() == 0, "nothing opens while loading saved variables")
    c.FireEvent("PLAYER_LOGIN")
    assert(loads() == 0, "the guide waits for world entry")
    identity.combat = true
    c.FireEvent("PLAYER_ENTERING_WORLD", true, false)
    assert(loads() == 0, "no settings window is opened in combat")
    identity.combat = false
    c.FireEvent("PLAYER_REGEN_ENABLED")
    assert(loads() == 1 and #opens == 1 and opens[1] == "profiles", "opening is deferred until combat ends")
    R:CloseSettings()
    c.FireEvent("PLAYER_LEAVING_WORLD")
    c.FireEvent("PLAYER_ENTERING_WORLD", false, false)
    c.FireEvent("PLAYER_REGEN_ENABLED")
    assert(#opens == 1 and loads() == 1 and R.Profiles.NeedsRecovery(), "closing the guide does not reopen it")
    assert(R:OpenSettings("profiles") and #opens == 2, "Profiles can be opened voluntarily")
end

do
    local identity = {guid = GUID, combat = false}
    local c, opens, loads = Client(identity, dofile(FIX))
    c.FireEvent("PLAYER_LOGIN")
    identity.realm = "Realm A"
    c.FireEvent("PLAYER_ENTERING_WORLD", true, false)
    assert(c.TwichUI.Profiles.Current() == "Traveler A" and loads() == 0 and #opens == 0,
        "the automatic match completing before world entry cancels the prompt")
end

do
    local identity = {guid = GUID, combat = false}
    local c, opens, loads = Client(identity, dofile(FIX))
    c.FireEvent("PLAYER_LOGIN")
    identity.combat = true
    c.FireEvent("PLAYER_ENTERING_WORLD", true, false)
    identity.realm, identity.combat = "Realm A", false
    c.FireEvent("PLAYER_REGEN_ENABLED")
    assert(c.TwichUI.Profiles.Current() == "Traveler A" and loads() == 0 and #opens == 0,
        "an exact identity becoming available during combat is recovered before any prompt")
end

do
    local c, opens, loads = Client({guid = GUID, combat = false}, dofile(FIX))
    c.FireEvent("PLAYER_LOGIN")
    c.TwichUI.SettingsLauncher.DeferProfileRecovery()
    c.FireEvent("PLAYER_ENTERING_WORLD", true, false)
    c.FireEvent("PLAYER_REGEN_ENABLED")
    assert(loads() == 0 and #opens == 0 and c.TwichUI.Profiles.NeedsRecovery(), "deciding later retires the waiting automatic prompt")
    assert(c.TwichUI:OpenSettings("profiles") and #opens == 1)
end

do
    local fixture = dofile(FIX)
    fixture.TwichUIDB.workshop = {v = 1, chars = {["Sample - Realm A"] = {guid = GUID, queue = {}}}}
    local c, opens, loads = Client({guid = GUID, combat = false}, fixture)
    c.FireEvent("PLAYER_LOGIN")
    c.FireEvent("PLAYER_ENTERING_WORLD", true, false)
    assert(c.TwichUI.Profiles.Current() == "Traveler A" and loads() == 0 and #opens == 0,
        "a verified Workshop GUID resolves automatically without opening a picker")
end

do
    local c, opens, loads = Client({guid = GUID, combat = false}, dofile(FIX), true)
    c.FireEvent("PLAYER_LOGIN")
    c.FireEvent("PLAYER_ENTERING_WORLD", true, false)
    c.FireEvent("PLAYER_ENTERING_WORLD", false, false)
    c.FireEvent("PLAYER_REGEN_ENABLED")
    assert(loads() == 1 and #opens == 0 and c.TwichUI.Profiles.NeedsRecovery(),
        "an unavailable settings companion doesn't repeatedly load or choose a profile")
end

print("GUIDED PROFILE RECOVERY UI PASSED")
