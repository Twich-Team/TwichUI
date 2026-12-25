-- TwichUI bindings: the secure buttons and the keys that press them. One button of the game's own secure kind per key,
-- holding what Compile.lua made; the key is sent to it with an override binding, which is never saved and wins over the
-- game's binding and TwichUI's bars. Every change waits for combat to end. Nothing here ever presses a button.
--
--   E.Refresh()      rebuild from the saved bindings (safe to call at any time)
--   E.status         "off" | "active" | "idle" (nothing to bind) | "waiting" (combat) | "other" (another binding addon)
--   E.problems[id]   what Compile.lua found
--   E.Names(one)     the game's name for a binding's spell or item

local R = TwichUI
local Bind, C = R.Bindings, R.BindingCompiler
local E = { status = "idle", problems = {}, keys = {} }
R.BindingEngine = E

local OTHERS = { "Clicked", "Clique" }
local function OtherProvider()
    for _, addon in ipairs(OTHERS) do
        if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(addon) then return addon end
    end
end
E.OtherProvider = OtherProvider

local function Readable(v)
    if v == nil or (issecretvalue and issecretvalue(v)) or v == "" then return nil end
    return v
end
function E.Names(one)
    if type(one.value) ~= "number" then return nil end
    if one.kind == "spell" then return C_Spell and C_Spell.GetSpellName and Readable(C_Spell.GetSpellName(one.value)) end
    if one.kind == "item" then
        return C_Item and C_Item.GetItemNameByID and Readable(C_Item.GetItemNameByID(one.value))
    end
end

-- What to tell the player when this character can't do it now: nil when it can, or the game can't say.
function E.Missing(one)
    if type(one.value) ~= "number" then return nil end
    if one.kind == "spell" then
        local book = C_SpellBook
        if not (book and book.IsSpellKnown) then return nil end
        if book.IsSpellKnown(one.value) or (book.IsSpellInSpellBook and book.IsSpellInSpellBook(one.value)) then return nil end
        local name = E.Names(one) or one.name
        local info = name and C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(name)   -- another rank of it
        return not info and "You haven't learned this spell." or nil
    end
    local count = one.kind == "item" and C_Item and C_Item.GetItemCount and C_Item.GetItemCount(one.value)
    return count == 0 and "None in your bags." or nil
end

-- The first bar can turn pages while a modifier is held, so modifier + one of its keys uses the other page's button.
-- A binding on that combination wins over it. Returns the modifier's name when this key is such a combination.
local TURNS = { SHIFT = { "turnShift", "Shift" }, CTRL = { "turnCtrl", "Ctrl" }, ALT = { "turnAlt", "Alt" } }
function E.PagedBar(key)
    local mod, base = tostring(key or ""):match("^(%u+)%-([^%-]+)$")
    local turn = TURNS[mod]
    if not (turn and R.ActionButtons and R.ActionButtons.live and R.ActionBars and GetBindingAction) then return nil end
    local page = R.ActionBars.Get("bar1", turn[1])
    if not page or page == "none" then return nil end
    local action = GetBindingAction(base)
    return action and action:find("^ACTIONBUTTON%d+$") and turn[2] or nil
end

local buttons, owner, ready, waiting, given = {}, nil, false, false, ""

local function Button(i)
    local button = buttons[i]
    if button then return button end
    button = CreateFrame("Button", "TwichUIBindKey" .. i, UIParent, "SecureActionButtonTemplate")
    button:RegisterForClicks("AnyDown", "AnyUp")   -- the game acts on the edge "cast on key down" chooses
    buttons[i] = button
    return button
end

local Refresh
local function OnRegen()
    waiting = false
    R:Off("PLAYER_REGEN_ENABLED", OnRegen)
    Refresh()
end

local function Status(status, other)
    E.status, E.other = status, other
    Bind.Notify("state")
end

function Refresh()
    if not ready then return end
    if InCombatLockdown() then
        if not waiting then
            waiting = true
            R:On("PLAYER_REGEN_ENABLED", OnRegen)
        end
        Status("waiting")
        return
    end
    local list = Bind.List()
    local keys, problems = C.Keys(list, Bind.Me(), E.Names)
    E.problems = problems
    local other, off = OtherProvider(), Bind.Get("off")
    if other or off then keys = {} end
    local signature = {}
    for i, entry in ipairs(keys) do signature[i] = entry.key .. "\1" .. (entry.macro or "") .. "\1" .. (entry.macrotext or "") end
    local same = table.concat(signature, "\2") == given
    given = table.concat(signature, "\2")
    if owner and not same then ClearOverrideBindings(owner) end
    E.keys = {}
    for i, entry in ipairs(keys) do
        local button = Button(i)
        button:SetAttribute("type", "macro")
        button:SetAttribute("macro", entry.macro)
        button:SetAttribute("macrotext", entry.macrotext)
        owner = owner or CreateFrame("Frame", nil, UIParent)
        if not same then SetOverrideBindingClick(owner, true, entry.key, button:GetName()) end
        E.keys[entry.key] = entry
    end
    for i = #keys + 1, #buttons do
        buttons[i]:SetAttribute("type", nil)
        buttons[i]:SetAttribute("macro", nil)
        buttons[i]:SetAttribute("macrotext", nil)
    end
    if R.BindingClicks then R.BindingClicks.Apply((other or off) and {} or list) end
    Status(off and "off" or other and "other" or keys[1] and "active" or "idle", other)
end
E.Refresh = Refresh

Bind.OnChange(function(what) if what == "config" then Refresh() end end)
R:On("PLAYER_LOGIN", function()
    ready = true
    Refresh()
    -- names and ranks arrive with the spellbook; a talent group switch changes which bindings load
    for _, event in ipairs({ "SPELLS_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED" }) do
        R:On(event, E.OnSpells)
    end
end)
function E.OnSpells() if Bind.List()[1] then Refresh() end end
if R.Profiles and R.Profiles.OnApply then
    R.Profiles.OnApply("views", "bindings", function() Refresh() end)
end
