-- TwichUI bindings: the secure buttons and the keys that press them. One button of the game's own secure kind per key,
-- holding what Compile.lua made; the key is sent to it with an override binding, which is never saved and wins over the
-- game's binding and TwichUI's bars. Every change waits for combat to end. Nothing here ever presses a button.
--
--   E.Refresh()      rebuild from the saved bindings (safe to call at any time)
--   E.status         "off" | "active" | "idle" (nothing to bind) | "waiting" (combat) | "other" (standing aside for
--                    another binding add-on; E.other names it, also while the player has chosen to use both)
--   E.Map(key?)      every key TwichUI is set to use and what else wants it (the key map)
--   E.problems[id]   what Compile.lua found
--   E.Names(one)     the game's name for a binding's spell or item
--   E.Takes(key)     whether that key presses a binding now, so whatever else it is bound to is not reached
--   E.KeyFor(action) the first key that now casts or uses what an action button holds (a record of
--                    actionbars/Registry.lua's B.Action), or nil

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
-- The other add-on TwichUI is keeping out of the way of: the default, until the player says to use both.
local function StandsAside()
    local other = OtherProvider()
    return other and not Bind.Get("beside") and other or nil
end
E.StandsAside = StandsAside
E.theirs = {}   -- key -> the other add-on, where it already held a key of ours when we took it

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

-- What each key in use does, for E.KeyFor: { key, kind, value, name, rank } in the order of the list.
local reach = {}
local function Reach(list, keys)
    local byId = {}
    for _, one in ipairs(list) do byId[one.id] = one end
    wipe(reach)
    for _, entry in ipairs(keys) do
        for _, id in ipairs(entry.ids) do
            local one = byId[id]
            reach[#reach + 1] = { key = entry.key, kind = one.kind, value = one.value, name = E.Names(one) or one.name, rank = one.rank }
        end
    end
end
function E.Takes(key) return E.keys[key] ~= nil end
function E.KeyFor(action)
    for _, one in ipairs(reach) do
        local same
        if one.kind == "spell" and action.spell and action.kind ~= "macro" then
            -- without a rank of its own a binding casts the highest, which any rank on a bar stands for
            same = one.value == action.spell or action.name ~= nil and action.name == one.name
            if same and one.rank then
                same = one.rank == Readable(C_Spell and C_Spell.GetSpellSubtext and C_Spell.GetSpellSubtext(action.spell))
            end
        elseif one.kind == "item" then same = action.item == one.value
        elseif one.kind == "macro" then same = action.kind == "macro" and action.text == one.value end
        if same then return one.key end
    end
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
    local aside = StandsAside()
    if aside or off then keys = {} end
    local signature = {}
    for i, entry in ipairs(keys) do signature[i] = entry.key .. "\1" .. (entry.macro or "") .. "\1" .. (entry.macrotext or "") end
    local same = table.concat(signature, "\2") == given
    given = table.concat(signature, "\2")
    if owner and not same then ClearOverrideBindings(owner) end
    if not same then
        -- ours are gone for this moment, so what answers now is someone else's
        wipe(E.theirs)
        for _, entry in ipairs(other and GetBindingAction and keys or {}) do
            local action = (GetBindingAction(entry.key, true) or ""):lower()
            for _, addon in ipairs(OTHERS) do
                if action:find("^click " .. addon:lower()) then E.theirs[entry.key] = addon end
            end
        end
    end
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
    Reach(list, keys)
    for i = #keys + 1, #buttons do
        buttons[i]:SetAttribute("type", nil)
        buttons[i]:SetAttribute("macro", nil)
        buttons[i]:SetAttribute("macrotext", nil)
    end
    -- unit frames are the other add-on's for as long as it runs: two sets of clicks can't share a frame
    if R.BindingClicks then R.BindingClicks.Apply((other or off) and {} or list) end
    Status(off and "off" or aside and "other" or keys[1] and "active" or "idle", other)
end
local Apply = Refresh
function Refresh()
    if R.Perf then return R.Perf.Call("bindings.apply", Apply) end
    return Apply()
end
E.Refresh = Refresh

-- The game's own click casting is asked first on its unit buttons (SecureUnitButton_OnClick), so it wins there.
local CLICKED = { BUTTON1 = "LeftButton", BUTTON2 = "RightButton", BUTTON3 = "MiddleButton" }
local function GameClickCast(key)
    local mods, number = key:match("^(.-)BUTTON(%d+)$")
    local api = C_ClickBindings
    if not (number and api and api.GetProfileInfo and GetStringFromModifiers) then return false end
    local button = CLICKED["BUTTON" .. number] or ("Button" .. number)
    local function Held(text)
        text = tostring(text or ""):upper()
        return (text:find("ALT") and "A" or "") .. (text:find("CTRL") and "C" or "") .. (text:find("SHIFT") and "S" or "")
    end
    local kinds = Enum and Enum.ClickBindingType or {}
    for _, info in ipairs(api.GetProfileInfo() or {}) do
        if info.button == button and Held(GetStringFromModifiers(info.modifiers)) == Held(mods)
            and info.type ~= kinds.None and info.type ~= kinds.Interaction then
            return true
        end
    end
    return false
end

-- A game binding command in words a player knows: never an add-on's internal button name.
function E.ActionWords(command)
    local named = _G["BINDING_NAME_" .. command]
    if type(named) == "string" and named ~= "" then return named end
    local button = command:match("^CLICK ([^:]+)")
    if button then
        local count = C_AddOns and C_AddOns.GetNumAddOns and C_AddOns.GetNumAddOns() or 0
        for i = 1, count do
            local addon = C_AddOns.GetAddOnInfo(i)
            -- its buttons carry the add-on's name, whatever follows it
            if type(addon) == "string" and #addon > 3 and button:sub(1, #addon):lower() == addon:lower() then return addon end
        end
        return "another add-on's button"
    end
    local kind, what = command:match("^(%u+) (.+)$")
    if kind == "SPELL" or kind == "ITEM" then return what end
    if kind == "MACRO" then return "your macro " .. what end
    return command
end

local function Label(one)
    if one.kind == "macro" then return one.value end
    if one.kind == "text" then return one.name or "Macro text" end
    return E.Names(one) or one.name or one.kind
end

-- { { key, uses = { what TwichUI does with it, in order }, notes = { what else wants it } }, ... }, by key.
function E.Map()
    local list, byId, out, at = Bind.List(), {}, {}, {}
    for _, one in ipairs(list) do byId[one.id] = one end
    local function Row(key)
        if not at[key] then
            at[key] = { key = key, uses = {}, notes = {} }
            out[#out + 1] = at[key]
        end
        return at[key]
    end
    for _, entry in ipairs((C.Keys(list, Bind.Me(), E.Names))) do
        local row = Row(entry.key)
        for _, id in ipairs(entry.ids) do row.uses[#row.uses + 1] = Label(byId[id]) end
    end
    local radial = R.Radial and R.Radial.Get()
    if radial and radial.on and radial.key then
        local row = Row(radial.key)
        if row.uses[1] then row.notes[#row.notes + 1] = "The radial menu waits: a binding has this key."
        else row.uses[1] = "Radial menu" end
    end
    local framed, me = {}, Bind.Me()
    for _, one in ipairs(list) do
        if one.frames and not one.off and Bind.Loads(one, me) then framed[one.key or ""] = true end
    end
    local other = OtherProvider()
    for _, row in ipairs(out) do
        local note = row.notes
        local game = GetBindingAction and GetBindingAction(row.key)
        if game and game ~= "" and not game:find("^CLICK TwichUI") then
            note[#note + 1] = "Takes it from " .. E.ActionWords(game) .. "."
        end
        local paged = E.PagedBar(row.key)
        if paged then note[#note + 1] = "Your first bar turns pages while " .. paged .. " is held." end
        if E.theirs[row.key] then
            note[#note + 1] = E.theirs[row.key] .. " uses it too" .. (StandsAside() and "." or "; TwichUI's is set on top.")
        end
        if framed[row.key] and not other and GameClickCast(row.key) then
            note[#note + 1] = "On unit frames the game's click casting answers instead."
        end
    end
    table.sort(out, function(a, b) return a.key < b.key end)
    return out
end

Bind.OnChange(function(what) if what == "config" then Refresh() end end)
R:On("PLAYER_LOGIN", function()
    ready = true
    Refresh()
    -- names and ranks arrive with the spellbook; a talent group switch changes which bindings load
    for _, event in ipairs({ "SPELLS_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_TALENT_UPDATE",
        "CHARACTER_POINTS_CHANGED", "TRAIT_CONFIG_UPDATED" }) do
        R:On(event, E.OnSpells)
    end
end)
function E.OnSpells() if Bind.List()[1] then Refresh() end end
if R.Profiles and R.Profiles.OnApply then
    R.Profiles.OnApply("views", "bindings", function() Refresh() end)
end
