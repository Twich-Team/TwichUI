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

-- Standalone guide uses the real service. The factory test double records the
-- same frame, controls and click handlers without requiring the game renderer.
local function GuideFactories(c)
    local function Node()
        local f = { shown = true, enabled = true, hooks = {}, scripts = {} }
        function f:SetText(v) self.text = v end
        function f:SetLabel(v) self.text = v end
        function f:SetValue(v) self.value = v end
        function f:SetEnabled(v) self.enabled = v end
        function f:IsShown() return self.shown end
        function f:IsVisible() return self.shown end
        function f:HookScript(event, fn) self.hooks[event] = fn end
        function f:SetScript(event, fn) self.scripts[event] = fn end
        function f:SetShown(v)
            if self.shown == v then return end
            self.shown = v
            local hook = self.hooks[v and "OnShow" or "OnHide"]
            if hook then hook(self) end
        end
        function f:Show() self:SetShown(true) end
        function f:Hide() self:SetShown(false) end
        function f:GetWidth() return 1920 end
        function f:GetHeight() return 1080 end
        for _, name in ipairs({"SetSize", "SetPoint", "ClearAllPoints", "SetHeight", "SetWidth", "SetJustifyH", "SetJustifyV", "SetFrameStrata", "SetToplevel", "SetClampedToScreen", "EnableMouse", "SetMovable", "RegisterForDrag", "SetWordWrap", "SetScale", "Raise", "Refresh"}) do
            f[name] = function() end
        end
        return f
    end
    c.UIParent = Node()
    c.UISpecialFrames = {}
    c.CreateFrame = function(_, name) local f = Node(); if name then c[name] = f end; return f end
    local R = c.TwichUI
    R.QuietForged = {Window = function() end, Context = function() return {} end}
    R.DesignComponents = {
        Text = function(_, _, _, text) local f = Node(); f:SetText(text); return f end,
        Button = function(_, _, label, _, _, fn) local f = Node(); f:SetLabel(label); f.click = fn; return f end,
        CloseButton = function(_, _, fn) local f = Node(); f.click = fn; return f end,
        Dropdown = function(_, _, _, choices, value, fn) local f = Node(); f.choices = choices; f.value = value; f.pick = fn; return f end,
        Table = function(_, _, _, _, choose)
            local f = Node()
            function f:SetItems(items) self.items = items end
            function f:SetCapacity(capacity) self.capacity = capacity end
            function f:SetSelection(id)
                for _, item in ipairs(self.items) do
                    if item.id == id then choose(item); return end
                end
                choose(nil)
            end
            return f
        end,
    }
end

do
    local identity = { guid = GUID, combat = false }
    local c, S = SettingsClient({ name = "Sample", beforeInit = function(c)
        Configure(c, dofile(FIX), identity)
        c.C_AddOns.LoadAddOn = function() return false, "DISABLED" end
    end })
    local R, db = c.TwichUI, c.TwichUIDB
    local PF, K = R.Profiles, S.K
    local choice = K.rowsById.profileCurrent
    local link = K.rowsById["profiles:recover-saved-profile"]
    assert(PF.NeedsRecovery() and not PF.Available() and not choice:Shown())
    assert(link:Shown() and not R.ProfileRecoveryUI.Frame())
    local managed = {"profiles:make-a-profile", "profiles:delete-or-reset", "profiles:new-profile",
        "profiles:duplicate-current", "profileCopyFrom", "profiles:rename", "profileDelete", "profiles:reset-current-profile"}
    for _, id in ipairs(managed) do assert(not K.rowsById[id]:Shown(), id .. " must be hidden during recovery") end
    GuideFactories(c)
    link.click()
    local f = R.ProfileRecoveryUI.Frame()
    assert(f:IsShown() and not c.opened and not f.next.enabled, "guide opens separately with no selection")
    local names = {}
    for _, option in ipairs(f.choice.choices()) do names[option.value] = true end
    assert(names["Traveler A"] and names["Traveler B"])
    local state, keys, saved = Copy(db.profileState), Copy(db.profileKeys), Copy(db.profiles)
    f.choice.pick("Traveler A")
    assert(f.next.enabled and Same(state, db.profileState) and Same(keys, db.profileKeys) and Same(saved, db.profiles))
    f.next.click()
    assert(f.next.text == "Use this profile" and Same(keys, db.profileKeys), "review alone is read-only")
    f.later.click()
    assert(not f:IsShown() and PF.NeedsRecovery() and Same(keys, db.profileKeys))
    link.click(); assert(R.ProfileRecoveryUI.Frame() == f and not f.next.enabled)
    f.retry.click()
    assert(f.error.text ~= "" and Same(keys, db.profileKeys))
    f.choice.pick("Traveler A"); f.next.click()
    identity.combat = true
    c.FireEvent("PLAYER_REGEN_DISABLED")
    assert(not f.next.enabled)
    f.next.click(); assert(Same(keys, db.profileKeys))
    identity.combat = false; c.FireEvent("PLAYER_REGEN_ENABLED")
    identity.guid = nil
    f.next.click(); assert(f.error.text ~= "" and Same(keys, db.profileKeys))
    identity.guid = GUID
    f.back.click(); f.choice.pick("Traveler A"); f.next.click(); f.next.click()
    assert(PF.Available() and PF.Current() == "Traveler A" and not PF.NeedsRecovery())
    assert(db.ui.foodDrink.size == 43 and db.profiles["Traveler B"].ui.foodDrink.size == 51)
    for key, name in pairs(keys) do assert(db.profileKeys[key] == name) end
    assert(not link:Shown() and choice:Shown() and f.next.text == "Done")
    f.next.click(); assert(not f:IsShown())
    for _, id in ipairs(managed) do assert(K.rowsById[id]:Shown(), id .. " returns after recovery") end
end

-- The Settings workspace selects a profile or recovery snapshot without changing assignments.
do
    local identity = { guid = GUID, realm = "Realm A", combat = false }
    local c, S = SettingsClient({ name = "Sample", beforeInit = function(c)
        Configure(c, dofile(FIX), identity)
    end })
    local R, PF, db = c.TwichUI, c.TwichUI.Profiles, c.TwichUIDB
    assert(PF.Available())
    local original = PF.Current()
    assert(PF.Duplicate("Management test"))
    assert(PF.Switch(original))
    GuideFactories(c)
    local popup
    c.StaticPopup_Show = function(which, text, _, data)
        popup = { which = which, text = text, data = data }
    end
    local host = S.K.pages.profiles.def.host()
    local before = Copy(db)
    host.profiles:SetSelection("Management test")
    assert(PF.Current() == original and Same(before, db) and host.useProfile.enabled)
    assert(host.details.text:find("Management test", 1, true) and host.details.text:find("Assigned characters", 1, true))
    assert(host.renameProfile.enabled)
    host.renameProfile.click()
    assert(popup.which == "TWICHUI_PROFILE_NAME" and popup.data.initial == "Management test" and Same(before, db))
    -- Rename through the selected profile's authority, with no switch.
    popup.data.accept("Management renamed")
    assert(PF.Current() == original and db.profiles["Management renamed"] and not db.profiles["Management test"])
    assert(host.details.text:find("Management renamed", 1, true))
    before = Copy(db)

    local snaps = R.ProfileRecovery.List()
    assert(#snaps > 0)
    host.snapshots:SetSelection(snaps[1].id)
    assert(host.restoreSnapshot.enabled and Same(before, db))
    host.restoreSnapshot.click()
    assert(popup.which == "TWICHUI_PROFILE_NAME")
    popup.data.accept("Reviewed copy")
    assert(popup.which == "TWICHUI_PROFILE_CONFIRM" and popup.text:find("Feature switches", 1, true) and Same(before, db))
    popup.data.cancel()
    assert(Same(before, db) and PF.Current() == original)
    host.restoreSnapshot.click(); popup.data.accept("Reviewed copy"); popup.data.accept()
    assert(PF.Current() == "Reviewed copy" and db.profiles[original] and db.profiles["Management renamed"],
        "confirmation restores as an independent profile through the recovery service")

    -- Fixture review renders the real guide without contacting recovery services.
    local guide, fixture = R.ProfileRecoveryUI, {
        preserved = "Sample A", selected = "Sample B", profiles = {"Sample A","Sample B"},
    }
    before = Copy(db)
    assert(not guide.OpenReview(fixture))
    R.TestLab = {}
    assert(guide.OpenReview(fixture) and guide.ReviewActive())
    local frame = guide.Frame()
    assert(frame.body.text:find("Sample B",1,true) and not frame.next.enabled)
    frame.next.click(); frame.retry.click()
    assert(Same(before,db) and PF.Current()=="Reviewed copy")
    frame:Hide()
    assert(not guide.ReviewActive() and Same(before,db))
    R.TestLab = nil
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
            Open = function(page) error("Settings must not open automatically: " .. tostring(page)) end,
            Close = function() shown = false end,
            IsShown = function() return shown end,
        }
        c.TwichUI.ProfileRecoveryUI = { Open = function() opens[#opens + 1] = "guide"; shown = true; return true end }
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
    assert(loads() == 1 and #opens == 1 and opens[1] == "guide", "opening is deferred until combat ends")
    R.SettingsLauncher.DeferProfileRecovery()
    c.FireEvent("PLAYER_LEAVING_WORLD")
    c.FireEvent("PLAYER_ENTERING_WORLD", false, false)
    c.FireEvent("PLAYER_REGEN_ENABLED")
    assert(#opens == 1 and loads() == 1 and R.Profiles.NeedsRecovery(), "closing the guide does not reopen it")
    assert(R:OpenProfileRecovery() and #opens == 2, "Profiles can be opened voluntarily")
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
    assert(c.TwichUI:OpenProfileRecovery() and #opens == 1)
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
