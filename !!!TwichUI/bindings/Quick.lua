-- TwichUI bindings: quick bind. Over TwichUI's bar buttons: point at one, press a key or a mouse button, and it is that
-- button's. These are the game's own bindings (account or character, whichever the game is using), so TwichUI's bars
-- follow them by themselves. Edits are a draft until Save: nothing is bound while you choose, and Cancel changes nothing.
--
--   Q.Open()  true, or false and why        Q.Close()  drops the draft        Q.open
--   Q.Press(record, input)  Q.Clear(record)  Q.Replace(yes)  Q.Undo()  Q.Save()     (what the pointer and keys call)

local R = TwichUI
local Bind = R.Bindings
local Q = { open = false }
R.QuickBind = Q

local KEEP = 2                          -- the game keeps two keys for a command
local draft, history, pending = {}, {}, nil   -- command -> { key, ... }
local bar, overlays, catcher, hovered, ctx

local function Buttons()
    return R.ActionButtons
end

local function Current(command)
    if draft[command] then return draft[command] end
    return { GetBindingKey(command) }
end
Q.Keys = Current

local function CommandName(command)
    local name = _G["BINDING_NAME_" .. command]
    if name then return name end
    local record
    Buttons().Each(function(one) if one.command == command then record = one end end)
    return record and (R.ActionBars.byId[record.bar].name .. " button " .. record.index) or command
end

-- What would lose this key: the draft's holder of it, else the game's binding (unless the draft already took it away).
local function Holder(key, except)
    for command, keys in pairs(draft) do
        if command ~= except then
            for _, held in ipairs(keys) do if held == key then return command end end
        end
    end
    local action = GetBindingAction(key)
    if action and action ~= "" and action ~= except and not draft[action] then return action end
end

local function Without(keys, key)
    local out = {}
    for _, held in ipairs(keys) do if held ~= key then out[#out + 1] = held end end
    return out
end

local function Change(commands)   -- { command = keys }, as one step that Undo takes back
    local before = {}
    for command in pairs(commands) do before[command] = draft[command] or false end
    history[#history + 1] = before
    for command, keys in pairs(commands) do draft[command] = keys end
end

local Paint

local function Say(text) Q.said = text end

local function Assign(command, key, from)
    local keys = Without(Current(command), key)
    keys[#keys + 1] = key
    while #keys > KEEP do table.remove(keys, 1) end
    local changes = { [command] = keys }
    if from then changes[from] = Without(Current(from), key) end
    Change(changes)
    Say(("%s is now %s."):format(key, CommandName(command)))
end

function Q.Press(record, input)
    if not Q.open or pending then return end
    local key = Bind.Pressed(input)
    if not key then return end
    for _, held in ipairs(Current(record.command)) do
        if held == key then Say(("%s is already bound here."):format(key)) Paint() return end
    end
    local from = Holder(key, record.command)
    local direct = R.BindingEngine and R.BindingEngine.keys[key]
    if from then
        pending = { command = record.command, key = key, from = from }
        Say(("%s is %s. Replace it?"):format(key, CommandName(from)))
    else
        Assign(record.command, key)
        if direct then Say(("%s is bound here, but your TwichUI binding on it is used first."):format(key)) end
    end
    Paint()
end

function Q.Replace(yes)
    if not pending then return end
    local one = pending
    pending = nil
    if yes then Assign(one.command, one.key, one.from) else Say("Kept as it was.") end
    Paint()
end

function Q.Clear(record)
    if not Q.open or pending then return end
    if not Current(record.command)[1] then return end
    Change({ [record.command] = {} })
    Say(("%s has no key now."):format(CommandName(record.command)))
    Paint()
end

function Q.Undo()
    pending = nil
    local before = table.remove(history)
    if not before then return false end
    for command, keys in pairs(before) do draft[command] = keys or nil end
    Say("Undone.")
    Paint()
    return true
end

function Q.Dirty() return next(draft) ~= nil end

-- Writes the draft to the game's bindings, all of it or none. Out of combat only.
function Q.Save()
    if InCombatLockdown() then return false, "combat" end
    local before, keep = {}, {}   -- every key this step touches -> what had it; command -> its keys
    for command, keys in pairs(draft) do
        keep[command] = { GetBindingKey(command) }
        for _, key in ipairs(keep[command]) do before[key] = command end
        for _, key in ipairs(keys) do before[key] = before[key] or GetBindingAction(key) end
    end
    for command in pairs(draft) do
        for _, key in ipairs(keep[command]) do SetBinding(key) end
    end
    for command, keys in pairs(draft) do
        for _, key in ipairs(keys) do
            if not SetBinding(key, command) then
                for touched, action in pairs(before) do SetBinding(touched, action ~= "" and action or nil) end
                Say(("The game wouldn't bind %s, so nothing was changed."):format(key))
                Paint()
                return false, "refused"
            end
        end
    end
    local set = GetCurrentBindingSet()
    if Q.Dirty() then SaveBindings(set) end
    Q.saved = set
    R.Print("key bindings saved for %s.", set == 2 and "this character" or "your account")
    Q.Close()
    return true
end

---------------------------------------------------------------------------
-- On screen
---------------------------------------------------------------------------
local function Short(keys)
    local out = {}
    for _, key in ipairs(keys) do out[#out + 1] = R.ActionBarLibrary.ShortKey(key) end
    return table.concat(out, "\n")
end

function Paint()
    if not (bar and Q.open) then return end
    bar.status:SetText(Q.said or "Point at a button and press a key.")
    bar.hint:SetText("Right-click clears a button. Escape cancels. Nothing changes until you save.")
    bar.replace:SetShown(pending ~= nil)
    bar.keep:SetShown(pending ~= nil)
    bar.undo:SetShown(pending == nil)
    bar.undo:SetEnabled(history[1] ~= nil)
    bar.save:SetEnabled(pending == nil and Q.Dirty())
    for record, o in pairs(overlays) do
        o.label:SetText(Short(Current(record.command)))
        o.hot:SetShown(record == hovered)
    end
end

local function Overlay(record)
    local o = overlays[record]
    if o then return o end
    local C = R.DesignComponents
    o = C.Frame(ctx, "Frame", catcher)
    o:SetFrameStrata("DIALOG")
    C.Fill(ctx, o, "windowBackground", .94)
    o.hot = C.Frame(ctx, "Frame", o)
    o.hot:SetAllPoints()
    C.Fill(ctx, o.hot, "selectionBackground", .85, "BORDER")
    o.label = C.Text(ctx, o, "controlLabel", "", "bodyText")
    o.label:SetPoint("CENTER")
    o.label:SetJustifyH("CENTER")
    o:EnableMouse(true)
    o:EnableMouseWheel(true)
    o:SetScript("OnEnter", function() hovered = record Paint() end)
    o:SetScript("OnLeave", function() if hovered == record then hovered = nil Paint() end end)
    o:SetScript("OnMouseDown", function(_, button)
        if button == "RightButton" and not (IsShiftKeyDown() or IsControlKeyDown() or IsAltKeyDown()) then Q.Clear(record)
        else Q.Press(record, button) end
    end)
    o:SetScript("OnMouseWheel", function(_, delta) Q.Press(record, delta > 0 and "up" or "down") end)
    overlays[record] = o
    return o
end

local function Guide(parent, theme, actions)
    local C = R.DesignComponents
    local bar = C.Panel(theme, parent, true)
    bar:SetFrameStrata("FULLSCREEN_DIALOG")
    bar:SetSize(560, 138)
    bar:SetPoint("TOP", UIParent, "TOP", 0, -90)
    bar:EnableMouse(true)
    local title = C.Text(theme, bar, "sectionTitle", "Quick bind")
    title:SetPoint("TOPLEFT", 18, -14)
    bar.status = C.Text(theme, bar, "body", "")
    bar.status:SetPoint("TOPLEFT", 18, -44)
    bar.status:SetPoint("RIGHT", -18, 0)
    bar.status:SetJustifyH("LEFT")
    bar.hint = C.Text(theme, bar, "supporting", "", "supportText")
    bar.hint:SetPoint("TOPLEFT", 18, -68)
    bar.hint:SetPoint("RIGHT", -18, 0)
    bar.hint:SetJustifyH("LEFT")
    local function Button(label, x, variant, click)
        local b = C.Button(theme, bar, label, 112, variant, click)
        b:SetPoint("BOTTOMLEFT", x, 14)
        return b
    end
    bar.save = Button("Save", 430, "primary", actions.save)
    Button("Cancel", 310, "secondary", actions.cancel)
    bar.undo = Button("Undo", 18, "secondary", actions.undo)
    bar.replace = Button("Replace", 18, "primary", actions.replace)
    bar.keep = Button("Keep", 138, "secondary", actions.keep)
    return bar
end

-- Test Lab uses the same guide panel with inert buttons and no input catcher.
function Q.ReviewGuide(parent, theme, conflict)
    if not (R.TestLab and R.SettingsCenter and R.SettingsCenter.reviewPrivacy) then return end
    local guide = Guide(parent, theme, {})
    guide.status:SetText(conflict and "Review sample · F is already used by another bar slot."
        or "Review sample · Draft cancelled. Your original bindings are still in use.")
    guide.hint:SetText(conflict and "Replace or keep the draft assignment. Saving is a separate step." or
        "Point at a button and press a key. Escape cancels the draft.")
    guide.replace:SetShown(conflict)
    guide.keep:SetShown(conflict)
    guide.undo:SetShown(not conflict)
    guide.undo:SetEnabled(false)
    guide.save:SetEnabled(false)
    return guide
end

local function Build()
    ctx = R.DesignTheme.New()
    local C = R.DesignComponents
    overlays = {}
    catcher = CreateFrame("Frame", nil, UIParent)
    catcher:SetAllPoints()
    catcher:SetFrameStrata("DIALOG")
    catcher:EnableKeyboard(true)
    catcher:SetScript("OnKeyDown", function(self, key)
        local take = key == "ESCAPE" or (hovered ~= nil and Bind.Pressed(key) ~= nil)
        self:SetPropagateKeyboardInput(not take)
        if key == "ESCAPE" then if pending then Q.Replace(false) else Q.Close() end
        elseif take then Q.Press(hovered, key) end
    end)
    bar = Guide(catcher, ctx, { save = Q.Save, cancel = Q.Close, undo = Q.Undo,
        replace = function() Q.Replace(true) end, keep = function() Q.Replace(false) end })
end

-- TwichUI's other buttons that have a key binding of their own (Bindings.xml): offered while they are on screen.
local UTILITY = {}
for _, name in ipairs({ "TwichUICampingEat", "TwichUIRefreshmentsWater", "TwichUIRefreshmentsFood" }) do
    UTILITY[#UTILITY + 1] = { name = name, command = "CLICK " .. name .. ":LeftButton" }
end

-- Overlays sit over the buttons by where they are on screen, not anchored to them (the buttons are protected).
local function Place()
    local scale = UIParent:GetEffectiveScale()
    local function One(record)
        local button = record.button
        local left, bottom, width, height = button:GetRect()
        local o = overlays[record]
        if button:IsVisible() and left then
            local ratio = button:GetEffectiveScale() / scale
            o = Overlay(record)
            o:ClearAllPoints()
            o:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left * ratio, bottom * ratio)
            o:SetSize(width * ratio, height * ratio)
            o:Show()
        elseif o then
            o:Hide()
        end
    end
    Buttons().Each(One)
    for _, record in ipairs(UTILITY) do
        record.button = _G[record.name]
        if record.button then One(record) end
    end
end

local function OnCombat()
    if not Q.open then return end
    Q.paused = true
    catcher:Hide()
    R.Print("quick bind is paused for combat. Your changes are not saved yet.")
end
local function OnRegen()
    if not (Q.open and Q.paused) then return end
    Q.paused = false
    catcher:Show()
    Place()
    Paint()
end

function Q.Open()
    if InCombatLockdown() then return false, "combat" end
    if not (Buttons() and Buttons().live) then return false, "bars" end
    if Q.open then return true end
    if not catcher then Build() end
    draft, history, pending, hovered, Q.said, Q.paused = {}, {}, nil, nil, nil, false
    Q.open = true
    catcher:Show()
    Place()
    Paint()
    R:On("PLAYER_REGEN_DISABLED", OnCombat)
    R:On("PLAYER_REGEN_ENABLED", OnRegen)
    return true
end

function Q.Close()
    if not Q.open then return end
    Q.open, pending, hovered, draft, history = false, nil, nil, {}, {}
    catcher:Hide()
    R:Off("PLAYER_REGEN_DISABLED", OnCombat)
    R:Off("PLAYER_REGEN_ENABLED", OnRegen)
end

-- The bars were turned off while choosing: there is nothing left to point at.
if Buttons() then Buttons().OnChange(function(what) if what == "gone" then Q.Close() end end) end

function Q.Command(arg)
    local ok, why = Q.Open()
    if ok then return end
    R.Print(why == "combat" and "quick bind has to wait until you're out of combat."
        or "quick bind works on TwichUI's action bars. Turn them on first: /tui bars on.")
end
