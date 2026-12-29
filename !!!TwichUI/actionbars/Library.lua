-- TwichUI action bars: the one file that knows LibActionButton-1.0 (libs/LibActionButton-1.0). It makes a
-- secure button that shows an action slot for each page of its bar; everything else in TwichUI sees the registry.
--
--   L.Available()                         true, or false and why it can't be used on this client
--   L.Create(name, index, header, command) a button, held by a secure header
--   L.SetPage(button, state, slot)        what it shows while its header is in this state
--   L.Configure(button, look)             the library's own settings: { key, count, name (lettering), keyShow, nameShow,
--                                         empties, flyout, tooltip, range, numbers }
--   L.Lock(button, on)                    whether actions can be dragged off without the pick-up key
--   L.OnUpdate(fn)                        fn(button) after a button drew itself again

local R = TwichUI
local L = {}
R.ActionBarLibrary = L

local LIB = "LibActionButton-1.0"
local function Lib()
    if LibStub then return LibStub(LIB, true) end
end
local bundled, procRevision = Lib()
local procOwner = bundled and bundled.SetTwichUIProcOwner
local made, delegated = {}, {}

function L.SetProcOwner(button, on)
    local lib, revision = Lib()
    if made[button] and procOwner and revision == procRevision and lib.SetTwichUIProcOwner == procOwner
        and procOwner(lib, button, on) then
        local before = delegated[button]
        delegated[button] = on and true or nil
        return before ~= delegated[button]
    end
    return false
end

-- nil for buttons not made by this adapter, false when another library revision
-- took over. Older or external libraries keep their own proc presentation.
function L.ProcOwned(button)
    if not made[button] then return nil end
    local _, revision = Lib()
    return revision == procRevision and delegated[button] == true
end

-- The library reads actions through global functions that this client only defines while its "deprecated functions"
-- setting is on. Where one is missing the button gets the same question from C_ActionBar, so that setting doesn't
-- matter. method of a button = { the global, the C_ActionBar function }
local READS = {
    HasAction = "HasAction", GetActionText = "GetActionText", GetTexture = "GetActionTexture", IsAttack = "IsAttackAction",
    IsEquipped = "IsEquippedAction", IsCurrentlyActive = "IsCurrentAction", IsAutoRepeat = "IsAutoRepeatAction",
    IsUsable = "IsUsableAction",
}
local OTHERS = { "IsConsumableAction", "IsStackableAction", "IsActionInRange", "GetActionDisplayCount", "GetActionCooldownDuration" }
-- What it needs whatever that setting says.
local GLOBALS = { "GetActionInfo", "PickupAction", "GetBindingKey", "SetOverrideBindingClick", "ClearOverrideBindings",
    "RegisterStateDriver", "SecureHandlerSetFrameRef" }

function L.Available()
    if not Lib() then return false, "its button library did not load" end
    local C = C_ActionBar
    if not C then return false, "this client has no action bar functions" end
    for _, name in pairs(READS) do
        if type(C[name]) ~= "function" then return false, "this client has no " .. name end
    end
    for _, name in ipairs(OTHERS) do
        if type(C[name]) ~= "function" then return false, "this client has no " .. name end
    end
    for _, name in ipairs(GLOBALS) do
        if type(_G[name]) ~= "function" then return false, "this client has no " .. name end
    end
    return true
end

local direct = {}
for method, name in pairs(READS) do
    direct[method] = function(self) return C_ActionBar[name](self._state_action) end
end
function direct:IsConsumableOrStackable()
    return C_ActionBar.IsConsumableAction(self._state_action) or C_ActionBar.IsStackableAction(self._state_action)
end
function direct:IsUnitInRange(unit) return C_ActionBar.IsActionInRange(self._state_action, unit) end
local GLOBAL_OF = { IsConsumableOrStackable = "IsConsumableAction", IsUnitInRange = "IsActionInRange" }

-- A key as the corner of a button has room for: Shift-1 is S1, the mouse wheel WU and WD, button 4 M4.
local SHORT = { { "SHIFT%-", "S" }, { "CTRL%-", "C" }, { "ALT%-", "A" }, { "META%-", "M" }, { "MOUSEWHEELUP", "WU" },
    { "MOUSEWHEELDOWN", "WD" }, { "BUTTON(%d+)", "M%1" }, { "NUMPAD", "N" }, { "PAGEUP", "PU" }, { "PAGEDOWN", "PD" },
    { "SPACE", "Sp" }, { "INSERT", "In" }, { "DELETE", "De" }, { "HOME", "Hm" }, { "BACKSPACE", "BS" }, { "CAPSLOCK", "Cp" } }
function L.ShortKey(key)
    if type(key) ~= "string" then return nil end
    for _, pair in ipairs(SHORT) do key = key:gsub(pair[1], pair[2]) end
    return key
end
-- The key text of a button: the first key of its own that still reaches it, else the key of a binding (bindings/) that
-- casts or uses what it holds. command: the button's; action: what it holds, as B.Action gives it, or nil.
function L.KeyText(command, action)
    local E = R.BindingEngine
    for _, key in ipairs({ GetBindingKey(command) }) do
        if not (E and E.Takes(key)) then return L.ShortKey(key) end
    end
    return E and action and L.ShortKey(E.KeyFor(action)) or nil
end
local function Hotkey(self)
    local record = R.ActionButtons.Of(self)
    return L.KeyText(self.config.keyBoundTarget, record and R.ActionButtons.Action(record))
end
-- Writes it again, as the library does when a key changes. Lettering only, so also in a fight.
function L.DrawKey(button)
    local key = not button.config.hideElements.hotkey and button:GetHotkey()
    button.HotKey:SetText(key or RANGE_INDICATOR)
    button.HotKey:SetShown(key and true or false)
end

function L.Create(name, index, header, command)
    local button = Lib():CreateButton(index, name, header, { keyBoundTarget = command, keyBoundClickButton = L.CLICK })
    -- the game's own buttons answer the self-cast and focus-cast keys and mouseover casting; the library's leave it to us
    for _, cast in ipairs({ "checkselfcast", "checkfocuscast", "checkmouseovercast" }) do button:SetAttribute(cast, true) end
    button.GetHotkey = Hotkey
    made[button] = true
    button.MasqueSkinned = true   -- the library's word for "someone else draws the art": Look.lua does
    return button
end
L.CLICK = "Keybind"   -- the mouse button name a key press arrives as; the library turns it into a left click

-- Before the first page the button is empty and must keep the library's own answers for that.
function L.SetPage(button, state, slot)
    if not button.twichReads then
        button.twichReads = true
        button:SetAttribute("state", tostring(state))
        for method, fn in pairs(direct) do
            if type(_G[READS[method] or GLOBAL_OF[method]]) ~= "function" then button[method] = fn end
        end
    end
    button:SetState(state, "action", slot)
end

local TOOLTIP = { always = "enabled", peace = "nocombat", never = "disabled" }
function L.Configure(button, look)
    button:UpdateConfig({
        showGrid = look.empties, flyoutDirection = look.flyout, keyBoundTarget = button.config.keyBoundTarget,
        keyBoundClickButton = L.CLICK, text = { hotkey = look.key, count = look.count, macro = look.name },
        hideElements = { hotkey = not look.keyShow, macro = not look.nameShow },
        tooltip = TOOLTIP[look.tooltip], outOfRangeColoring = look.range == "key" and "hotkey" or "button",
        cooldownCount = look.numbers,
    })
end

function L.Lock(button, on)
    on = on and true or nil
    if button:GetAttribute("buttonlock") ~= on then button:SetAttribute("buttonlock", on) end
end

local watcher = {}
function L.OnUpdate(fn)
    Lib().RegisterCallback(watcher, "OnButtonUpdate", function(_, button) fn(button) end)
end
