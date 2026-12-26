-- TwichUI action bars: whether they run, and handing the bars over and back. Off until the player chooses TwichUI in
-- Layout Studio > Interface ownership, or /tui bars on.
--
-- Only one addon ever provides the bars. While another one that does is loaded TwichUI's stay out of its way; for
-- EllesmereUI (whose action bars are an addon of their own) choosing TwichUI offers to turn just that addon off for this
-- character and reload, and choosing the game's bars turns it back on. Adopt.lua reads
-- that addon's layout for the player to keep; its saved settings are never changed.
-- TwichUI's bars are built and checked before the game's are put away, so a failure leaves the game's in use.
--
-- Saved outside the profile: TwichUIDB.actionBars.ellesmere["Name - Realm"] = true, the characters whose EllesmereUI
-- bars TwichUI turned off, so that only those are turned on again.

local R = TwichUI
local A, B, L, S, T = R.ActionBars, R.ActionButtons, R.ActionBarLibrary, R.ActionBarFrames, R.ActionBarTakeover

local KEY = "actionBars"
local ELLESMERE = "EllesmereUIActionBars"
local OTHERS = { { ELLESMERE, "EllesmereUI" }, { "Bartender4", "Bartender4" }, { "Dominos", "Dominos" }, { "ElvUI", "ElvUI" } }

local function Loaded(addon)
    return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(addon) and true or false
end

-- The other addon that provides action bars in this session: its folder and name, or nil.
function A.OtherProvider()
    for _, one in ipairs(OTHERS) do if Loaded(one[1]) then return one[1], one[2] end end
end

---------------------------------------------------------------------------
-- Running
---------------------------------------------------------------------------
A.status = "off"   -- "off", "running", "waiting" (combat), "other" (another addon has them), "failed"
local ready, listening, waiting = false, false, false
local Refresh

local function OnRegen()
    waiting = false
    R:Off("PLAYER_REGEN_ENABLED", OnRegen)
    Refresh()
    A.Notify("state")
end
local function WaitForCombat()
    if waiting then return end
    waiting = true
    R.Life.Note("deferred-combat")
    R:On("PLAYER_REGEN_ENABLED", OnRegen)
    A.Notify("state")
end
-- Whether something the player chose is held back until this fight ends.
function A.Pending() return waiting end

local M, F = R.ActionBarSmall, R.ActionBarFade
local function OnBindings()
    M.Keys("stance")
    M.Keys("pet")
    if not S.Keys(true) then WaitForCombat() end
end
local function OnCVar(_, name)
    if name == "lockActionBars" and not S.Lock() then WaitForCombat() end
end
local function OnGridShown() S.Grid(true) F.Hold(true) end
local function OnGridHidden() S.Grid(false) F.Hold(false) end
local stances = 0
local function OnForms()   -- a stance learned, or one lost
    if M.Count("stance") ~= stances then Refresh() end
end
local function OnToggles() Refresh() end   -- the game's own choice of bars arrives with, or after, the world

local EVENTS = { UPDATE_BINDINGS = OnBindings, CVAR_UPDATE = OnCVar, ACTIONBAR_SHOWGRID = OnGridShown,
    ACTIONBAR_HIDEGRID = OnGridHidden, PLAYER_ENTERING_WORLD = OnToggles, DISPLAY_SIZE_CHANGED = OnToggles,
    UI_SCALE_CHANGED = OnToggles, UPDATE_SHAPESHIFT_FORMS = OnForms }
local function Listen(on)
    if listening == on then return end
    listening = on
    for event, fn in pairs(EVENTS) do if on then R:On(event, fn) else R:Off(event, fn) end end
end

local function Status(status, why)
    if A.status == status and A.why == why then return end
    A.status, A.why = status, why
    A.Notify("state")
end

local function Stop()
    Listen(false)
    S.Keys(false)
    S.Show(false)
    B.SetLive(false)
    F.Stop()
    if R.ActionBarEffects then R.ActionBarEffects.Stop() end
    R.ActionBarLight.Stop()
    T.Restore()
end

local function Start()
    local ok, why = L.Available()
    if not ok then return false, why end
    ok, why = S.Build()
    if not ok then return false, why end
    ok, why = S.Verify()
    if not ok then return false, why end
    B.SetLive(true)
    stances = M.Count("stance")
    S.Layout()
    S.Show(true)
    S.Keys(true)
    T.Hide()
    Listen(true)
    if R.ActionBarEffects then R.ActionBarEffects.Start() end
    R.ActionBarLight.Start()
    return true
end

function Refresh()
    if not ready then return end
    local wanted = R:Enabled(KEY)
    if not wanted and A.status == "off" then return end
    local _, other = A.OtherProvider()
    if wanted and other then Status("other", other) return end
    if InCombatLockdown() then
        WaitForCombat()
        if A.status ~= "running" then Status("waiting") end
        return
    end
    if not wanted then
        Stop()
        Status("off")
        return
    end
    local ran, ok, why = pcall(Start)
    if ran and ok then Status("running") return end
    -- whatever went wrong, the game's bars and keys are back before anything is said
    if not ran then R.Fault("action bars", ok) why = "an error, which the Support Center has" end
    Stop()
    Status("failed", why)
    R.Print("TwichUI's action bars could not start (%s). The game's own bars are in use.", tostring(why))
end
A.Refresh = Refresh   -- Switches.lua

A.OnChange(function(what, id)
    if A.status ~= "running" or (what ~= "config" and what ~= "position") then return end
    -- a bar just turned on has to be made first, and its keys sent to it
    if InCombatLockdown() then WaitForCombat() return end
    if what == "config" and not S.Ready() then Refresh() return end
    S.Layout(id)
    S.Show(true)
    S.Keys(true)
end)
L.OnUpdate(B.Refreshed)

-- The key text also says which of the player's own bindings (bindings/) casts what a button holds.
local function DrawKeys()
    if A.status ~= "running" then return end
    B.Each(function(record) if not record.reads then L.DrawKey(record.button) end end)
    M.Keys("stance")
    M.Keys("pet")
end
B.OnChange(function(what, record)
    if what ~= "content" or not record or A.status ~= "running" then return end
    if record.reads then M.Keys(record.bar) else L.DrawKey(record.button) end
end)

---------------------------------------------------------------------------
-- Handing over
---------------------------------------------------------------------------
local function Me()
    local name, realm = UnitName("player"), GetRealmName()
    return name and realm and (name .. " - " .. realm) or nil
end
local function Handed()
    local saved = type(TwichUIDB) == "table" and TwichUIDB.actionBars
    return type(saved) == "table" and type(saved.ellesmere) == "table" and saved.ellesmere or nil
end
function A.TookFromEllesmere()
    local handed, me = Handed(), Me()
    return (handed and me and handed[me]) == true
end
local function Remember(on)
    local me = Me()
    if not me then return end
    if on then TwichUIDB.actionBars = { ellesmere = Handed() or {} } end
    local handed = Handed()
    if not handed then return end
    handed[me] = on or nil
    if next(handed) == nil then TwichUIDB.actionBars = nil end
end

local function Dialog(name, text, accept, fn, alt, altFn)
    StaticPopupDialogs[name] = { text = text, button1 = accept, button2 = CANCEL or "Cancel", button3 = alt, OnAccept = fn, OnAlt = altFn,
        timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3 }
    StaticPopup_Show(name)
end

-- Each runs from the player's own click on the dialog.
-- layout() sets the bars out first: should it fail, EllesmereUI's are still on.
local function TakeFromEllesmere(layout)
    if InCombatLockdown() then R.Print("not during combat.") return end
    layout()
    Remember(true)
    C_AddOns.DisableAddOn(ELLESMERE, UnitGUID("player"))
    R:SetEnabled(KEY, true)
    ReloadUI()
end
local function GiveBackToEllesmere()
    Remember(false)
    C_AddOns.EnableAddOn(ELLESMERE, UnitGUID("player"))
    ReloadUI()
end

-- Chooses who provides the action bars: "twichui" or "game" (the game, or whichever addon had them before).
function A.Choose(provider)
    if InCombatLockdown() then return false, "combat" end
    if provider ~= "twichui" then
        local was = A.status
        R:SetEnabled(KEY, false)
        if A.TookFromEllesmere() then
            Dialog("TWICHUI_BARS_BACK", "TwichUI's action bars are off and the game's own are back.\n\nTurn EllesmereUI's Action Bars on again for this character? This reloads your UI.",
                "Turn on and reload", GiveBackToEllesmere)
        elseif was == "running" then
            R.Switches.RequestReload()
        end
        return true
    end
    local addon, name = A.OtherProvider()
    if addon == ELLESMERE then
        local able, why = L.Available()   -- never take the bars someone has for some that can't start here
        if not able then
            R.Print("TwichUI's action bars can't start on this client (%s), so EllesmereUI's stay on.", why)
            return true
        end
        local D = R.ActionBarAdopt
        local plan = D.Read()
        local function Ours() TakeFromEllesmere(function() D.Keep(plan) end) end
        local text = "Use TwichUI's action bars?\n\n" .. (plan
            and "Keep EllesmereUI's layout (places, rows, sizes and when each bar shows), or start with TwichUI's, with the same bars on."
            or "EllesmereUI's layout could not be read, so you start with TwichUI's. Every bar with something on it is turned on.")
            .. " Your spells and keys stay as they are" .. (D.LosesKeys() and ", except the keys of bars 9 and 10: those are EllesmereUI's own and have to be set again." or ".")
            .. "\n\nThis turns off EllesmereUI's Action Bars for this character and reloads your UI. The experience bar, micro menu and bag bar stay hidden while TwichUI's bars are in use. Nothing of EllesmereUI's is changed, and you can go back at any time."
        if plan then
            Dialog("TWICHUI_BARS_TAKE", text, "Keep my layout", function() TakeFromEllesmere(function() D.Apply(plan) end) end, "TwichUI's layout", Ours)
        else
            Dialog("TWICHUI_BARS_TAKE", text, "Switch and reload", Ours)
        end
        return true
    elseif addon then
        R.Print("%s provides your action bars. Turn that addon off first, then choose TwichUI again.", name)
        return true
    end
    R:SetEnabled(KEY, true)
    return true
end

local WORDS = { off = "off", running = "in use", waiting = "waiting for combat to end" }
function A.StatusText()
    if A.status == "other" then return "standing aside: " .. A.why .. " provides them" end
    if A.status == "failed" then return "could not start: " .. tostring(A.why) end
    if waiting and A.status == "running" then return "in use; your changes follow when combat ends" end
    return WORDS[A.status]
end

function A.Command(arg)
    local word = (arg or ""):lower():match("^%s*(%S*)")
    if word == "on" or word == "off" then
        local ok = A.Choose(word == "on" and "twichui" or "game")
        if not ok then R.Print("action bars can't be changed during combat.") return end
    elseif word ~= "" and word ~= "status" then
        R.Print("type /tui bars on, /tui bars off or /tui bars status.")
        return
    end
    R.Print("action bars: %s.", A.StatusText())
end

---------------------------------------------------------------------------
-- Wiring
---------------------------------------------------------------------------
local function OnLogin()
    ready = true
    Refresh()
    -- "state" comes after a changed binding, spellbook or specialization has been applied
    if R.Bindings then R.Bindings.OnChange(function(what) if what == "state" then DrawKeys() end end) end
end
R:On("PLAYER_LOGIN", OnLogin)
-- the game's own Action Bars options say which bars show, and it sends no event when they change
if hooksecurefunc and type(SetActionBarToggles) == "function" then
    hooksecurefunc("SetActionBarToggles", function() if A.status == "running" then Refresh() end end)
end
if R.Profiles and R.Profiles.OnApply then
    R.Profiles.OnApply("views", KEY, function() Refresh() end)
end
