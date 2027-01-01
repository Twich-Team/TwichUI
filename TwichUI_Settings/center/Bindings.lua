-- Settings Center: Key bindings. The list on the left, the chosen binding's editor on the right. bindings/ owns what is
-- saved and every secure action; this only draws it and changes it through R.Bindings. Nothing here casts anything.

local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U = S.Components
local Native = S.ReadBindingCommand
local Bind, Compile, E = R.Bindings, R.BindingCompiler, R.BindingEngine
if not (Bind and Compile and E) then return end

local HEIGHT, LIST_W, ROW_H = 720, 400, 50
local CHOICES = {}
CHOICES.kinds = { { value = "spell", label = "Spell" }, { value = "item", label = "Item" },
    { value = "macro", label = "My macro" }, { value = "text", label = "Macro text" } }
CHOICES.units = { mouseover = "Mouseover", target = "Current target", focus = "Focus", targettarget = "Target's target",
    player = "Self", cursor = "Ground at pointer" }
CHOICES.react = { { value = "any", label = "Anyone" }, { value = "help", label = "Friendly" }, { value = "harm", label = "Hostile" } }
CHOICES.life = { { value = "any", label = "Either" }, { value = "alive", label = "Alive" }, { value = "dead", label = "Dead" } }
CHOICES.combat = { { value = "any", label = "Always" }, { value = "in", label = "In combat" }, { value = "out", label = "Out of combat" } }
local TARGET_PRESETS = {
    {value="custom", label="Custom targets"},
    {value="standard", label="Standard · game target", targets={}},
    {value="pointer-heal", label="Mouseover healing", targets={"mouseover","target","player"}, react="help"},
    {value="target-heal", label="Target-first healing", targets={"target","mouseover","player"}, react="help"},
    {value="self", label="Self", targets={"player"}},
    {value="pointer-harm", label="Offensive mouseover", targets={"mouseover","target"}, react="harm"},
    {value="focus", label="Focus", targets={"focus"}},
    {value="ground", label="Ground at pointer", targets={"cursor"}},
}
local REVIEW_ROWS = {
    { id=1, kind="spell", value=2061, name="Flash Heal", icon=135907, key="CTRL-SHIFT-F", targets={"mouseover","target","player"}, react="help", group="Healing" },
    { id=2, kind="macro", value="Travel sample", key="BUTTON3", group="Utility" },
    { id=3, kind="spell", value=17, name="Power Word: Shield", icon=135940, key="F", off=true },
    { id=4, kind="spell", value=139, name="Renew", icon=135953, key="SHIFT-R", targets={"mouseover","target","player"}, react="help", group="Healing" },
}
local REVIEW_KEYS = {
    ["CTRL-SHIFT-F"] = { state = "override", action = "Flash Heal", owner = "TwichUI",
        note = "Review fixture · native Reply is underneath this assignment.", binding = 1 },
    ["SHIFT-R"] = { state = "twichui", action = "Renew", owner = "TwichUI", note = "Review fixture", binding = 4 },
    BUTTON3 = { state = "twichui", action = "Travel sample", owner = "TwichUI", note = "Review fixture", binding = 2 },
    F = { state = "disabled", action = "Power Word: Shield", note = "Review fixture · turned off", binding = 3 },
    R = { state = "game", action = "Reply", owner = "Game", note = "Review fixture" },
    T = { state = "conflict", action = "Competing actions", note = "Review fixture · competing conditions." },
}
local STATUS = { off = "TwichUI's bindings are turned off.", waiting = "Saved. It applies when combat ends.",
    idle = "No keys are in use yet." }

local function Plain(v) return (tostring(v == nil and "" or v):gsub("|", "||")) end

local function Icon(one)
    if S.reviewPrivacy and one.icon then return one.icon end
    local id, icon = one.value, nil
    if type(id) == "number" then
        if one.kind == "spell" then icon = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id)
        elseif one.kind == "item" then icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id) end
    elseif one.kind == "macro" and id and GetMacroInfo then
        icon = select(2, GetMacroInfo(id))
    end
    if icon == nil or (issecretvalue and issecretvalue(icon)) then icon = R.Icons.Path("quickKeybind", 36) end
    return icon
end

local function Title(one)
    if S.reviewPrivacy and one.name then return one.name end
    if not one.value then return "New binding" end
    if one.kind == "macro" then return one.value end
    if one.kind == "text" then return one.name or "Macro text" end
    return Compile.Name(one, E.Names) or ("Unnamed " .. one.kind)
end

local function ClassName(token) return (R.Reminders and R.Reminders.ClassName(token)) or token end
local function Trees(class)
    local info = class and R.GearWeights and R.GearWeights.CLASSES[class]
    return info and info.trees or {}
end
-- Who a binding is for, in the drop-downs' values.
local function UsedBy(one)
    local load = one.load
    if not load then return "all" end
    if load.character then return "character" end
    if load.class then return "class:" .. load.class end
    return "group"
end
local function UsedByChoices()
    local out = { { label = "All my characters", value = "all" }, { label = "This character", value = "character" },
        { label = "This talent group", value = "group" } }
    for _, class in ipairs(R.Reminders and R.Reminders.CLASSES or {}) do
        out[#out + 1] = { label = ClassName(class) .. " characters", value = "class:" .. class }
    end
    return out
end
-- "Holy Priest", "Priest", or nil for a binding that isn't kept to a class.
local function ClassWords(load)
    if not (load and load.class) then return nil end
    for _, tree in ipairs(Trees(load.class)) do
        if tree.skillLine == load.tree then return tree.name .. " " .. ClassName(load.class) end
    end
    return ClassName(load.class)
end

local function Macros()
    local out = {}
    if not (GetNumMacros and GetMacroInfo) then return out end
    local account, character = GetNumMacros()
    local first = (MAX_ACCOUNT_MACROS or 120) + 1
    for i = 1, account or 0 do local name = GetMacroInfo(i) if name then out[#out + 1] = { label = Plain(name), value = name } end end
    for i = first, first + (character or 0) - 1 do
        local name = GetMacroInfo(i)
        if name then out[#out + 1] = { label = Plain(name), value = name } end
    end
    return out
end

local function Forms()
    local out = { { label = "Any form or stance", value = -1 }, { label = "No form or stance", value = 0 } }
    for i = 1, GetNumShapeshiftForms and GetNumShapeshiftForms() or 0 do
        local _, _, _, spell = GetShapeshiftFormInfo(i)
        local name = spell and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spell)
        out[#out + 1] = { label = name or ("Form " .. i), value = i }
    end
    return out
end

-- The Design Studio's key capture, reading keys as bindings are written. set(key); done() when nothing was taken.
function U.KeyCapture(parent, x, y, width, set, done)
    local capture = C.KeyCapture(U.Context(parent), parent, width, { read = Bind.Pressed, set = set, done = done,
        blocked = function()
            if InCombatLockdown() then R.Print("keys can't be set during combat.") return true end
        end })
    return U.Place(capture, parent, x, y)
end

S.Register("bindings", function(w)
    w.hasWorkspace = true
    local ctx, width = w.ctx, w.width
    local selected, search, rows, tab = nil, "", {}, "action"
    local view = { map = false, rows = {} }   -- the key map takes the editor's place
    local Refresh, Select, Settle
    local captureStamp
    local function List() return S.reviewPrivacy and REVIEW_ROWS or Bind.List() end

    local function Text(parent, text, role, x, y, wide, lines)
        local t = U.Text(parent, text, role, x, y, wide)
        if lines == 1 then t:SetWordWrap(false) elseif lines then t:SetMaxLines(lines) end
        return t
    end
    local function Current()
        for _, one in ipairs(List()) do if one.id == selected then return one end end
    end
    local function Change(fields)   -- fields: { key = value or false to clear }
        if not S.reviewPrivacy then Bind.Edit(selected, fields) end
    end
    -- A typed field writes to the binding it was filled for, whatever is chosen or whichever profile is in use by
    -- the time the cursor leaves it.
    local function Typed(input, field, applies)
        input:HookScript("OnEditFocusGained", function(self) self.bound, self.stamp = selected, Bind.Stamp() end)
        input:HookScript("OnEditFocusLost", function(self)
            local id, stamp = self.bound, self.stamp
            self.bound, self.stamp = nil, nil
            for _, one in ipairs(not S.reviewPrivacy and id and Bind.List() or {}) do
                if one.id == id and applies(one) and self:GetText() ~= (one[field] or "") then
                    Bind.Edit(id, { [field] = self:GetText() }, stamp)
                end
            end
        end)
    end

    -----------------------------------------------------------------------
    -- Top
    -----------------------------------------------------------------------
    U.Button(w, "New binding", 0, 0, 150, function()
        if S.reviewPrivacy then return end
        local id, why = Bind.Put({ kind = "spell" })
        if not id then R.Print(why == "full" and "you have %d bindings already; delete one first." or "that couldn't be added.", Bind.MAX) return end
        Select(id)
    end, "primary")
    U.Button(w, "Quick bind", 162, 0, 140, function() if not S.reviewPrivacy then R.QuickBind.Command() end end)
    local undo = U.Button(w, "Undo", 314, 0, 90, function() if not S.reviewPrivacy then Bind.Undo() end end)
    local use = C.Check(ctx, w, "Use these bindings", true, function(on) if not S.reviewPrivacy then Bind.SetFlag("off", not on) end end, true, { plain = true })
    U.Place(use, w, 424, 0)
    local status = Text(w, "", "note", 0, 46, width - 350, 1)
    view.toggle = U.Button(w, "Key map", width - 130, 38, 130, function()
        Settle()
        view.map = not view.map
        Refresh()
    end)
    view.beside = C.Check(ctx, w, "Use TwichUI's anyway", false, function(on) if not S.reviewPrivacy then Bind.SetFlag("beside", on) end end, true, { plain = true })
    U.Place(view.beside, w, width - 344, 42, 200)

    -----------------------------------------------------------------------
    -- The list
    -----------------------------------------------------------------------
    local left = U.Panel(w, 0, 72, LIST_W, HEIGHT - 72)
    local find = C.Input(ctx, left, LIST_W - 28, "", function(text, _, user) if user then search = text:lower() Refresh() end end)
    U.Place(find, left, 14, 14)
    U.Hint(find, "Search by name, key or group")
    local scroll, content = C.Scroll(ctx, left)
    U.Place(scroll, left, 14, 58, LIST_W - 44, HEIGHT - 72 - 72)
    local empty = Text(left, "", "note", 14, 70, LIST_W - 40, 4)

    local function Row(i)
        if rows[i] then return rows[i] end
        local row = C.Frame(ctx, "Button", content)
        row.skin = C.RowState(ctx, row, {})
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(32, 32)
        row.icon:SetPoint("LEFT", 8, 0)
        row.name = C.Text(ctx, row, "body", "")
        row.name:SetPoint("TOPLEFT", 50, -7)
        row.name:SetPoint("RIGHT", -148, 0)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.note = C.Text(ctx, row, "supporting", "", "supportText")
        row.note:SetPoint("TOPLEFT", 50, -28)
        row.note:SetPoint("RIGHT", -8, 0)
        row.note:SetJustifyH("LEFT")
        row.note:SetWordWrap(false)
        row.key = C.Keycap(ctx, row, 134, 25)
        row.key:SetPoint("TOPRIGHT", -8, -5)
        row.menu = C.ContextMenu(ctx, row, 180, function()
            local id = row.menuId
            return { { label = "Delete", action = function() if not S.reviewPrivacy then Settle(); Bind.Delete(id) end end } }
        end)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row:SetScript("OnClick", function(self, button)
            Select(self.id)
            if button == "RightButton" then
                self.menuId = self.id
                self.menu:CloseMenu()
                self.menu:OpenMenu()
            end
        end)
        R.Interact.Tip(row, nil, function(self) return self.summary end)
        rows[i] = row
        return row
    end

    -----------------------------------------------------------------------
    -- The editor
    -----------------------------------------------------------------------
    local rx, rw = LIST_W + 14, width - LIST_W - 14
    local right = U.Panel(w, rx, 72, rw, HEIGHT - 72)
    local nothing = Text(right, "Choose a binding on the left, or make a new one.", "note", 24, 28, rw - 48, 2)
    local form = C.Frame(ctx, "Frame", right)
    U.Place(form, right, 0, 0, rw, HEIGHT - 72)
    local X, CW = 124, rw - 144

    local tabs = C.Tabs(ctx, form, rw - 40, { { value = "action", label = "Binding" },
        { value = "when", label = "Conditions" }, { value = "who", label = "Organization & sharing" },
        { value = "tech", label = "Technical details" } }, tab, function(value) Settle(); tab = value; Refresh() end)
    U.Place(tabs, form, 20, 12)
    local act, adv = C.Frame(ctx, "Frame", form), C.Frame(ctx, "Frame", form)
    U.Place(act, form, 0, 60, rw, 300)
    U.Place(adv, form, 0, 60, rw, 300)

    local function Field(parent, text, y) return Text(parent, text, "controlLabel", 20, y + 6, 100, 1) end

    Field(act, "Action", 0)
    local kind = C.Segmented(ctx, act, math.min(CW, 460), CHOICES.kinds, "spell", function(value)
        Change({ kind = value, value = false, name = false, rank = false })
    end)
    U.Place(kind, act, X, 0)

    local pickers = {}
    for _, k in ipairs({ "spell", "item" }) do
        local picker = C.EntitySelector(act, { kinds = { k }, width = math.min(CW, 460), ctx = ctx,
            onSelect = function(entity)
                Change({ value = entity.id, name = not entity.loading and entity.name or false, rank = false })
            end })
        U.Place(picker, act, X, 42)
        pickers[k] = picker
    end
    local macro = C.Dropdown(ctx, act, math.min(CW, 460), Macros, nil, function(value) Change({ value = value }) end,
        { searchable = true, maxRows = 8, placeholder = "Choose one of your macros", emptyLabel = "You have no macros" })
    U.Place(macro, act, X, 48)
    local area = C.TextArea(ctx, act, CW, 80, "", nil, "/cast [@mouseover,help] Renew; Renew")
    local text = area.input
    text:SetMaxLetters(Bind.TEXT_MAX)
    Typed(text, "value", function(one) return one.kind == "text" end)
    U.Place(area, act, X, 42)
    local highest = C.Check(ctx, act, "Always the highest rank", true, function(on)
        local one = Current()
        local rank = one and C_Spell and C_Spell.GetSpellSubtext and C_Spell.GetSpellSubtext(one.value)
        if rank == "" or (issecretvalue and issecretvalue(rank)) then rank = nil end
        Change({ rank = not on and rank or false })
    end, false, { plain = true })
    U.Place(highest, act, X, 96, 260)

    Field(act, "Key", 132)
    local function SetKey(key)
        if S.reviewPrivacy or InCombatLockdown() then return end
        local id, stamp = selected, Bind.Stamp()
        local native, effective = Native(key), Native(key, true)
        local competing = {}
        if native and native ~= "" then competing[#competing + 1] = E.ActionWords(native) .. " (" .. native .. ")" end
        if effective and effective ~= "" and effective ~= native and not effective:find("^CLICK TwichUIBindKey") and not effective:find("^CLICK TwichUIActionBar") then
            competing[#competing + 1] = E.ActionWords(effective) .. " (" .. effective .. ")"
        end
        local original = Current()
        if not original or key == original.key then return end
        local trial = Bind.List()
        for _, row in ipairs(trial) do if row.id == id then row.key = key end end
        local _, problems = Compile.Keys(trial, Bind.Me(), E.Names)
        for _, row in ipairs(trial) do
            if row.key == key then
                for _, reason in ipairs(problems[row.id] or {}) do
                    if reason:find("^Never happens") then competing[#competing + 1] = Title(row) .. " · " .. reason end
                end
            end
        end
        local function Apply()
            if not InCombatLockdown() and Current() and selected == id and Current().key == original.key then
                Bind.Edit(id, { key = key }, stamp)
            end
        end
        if competing[1] then
            U.Confirm(w, Plain(table.concat(competing, "\n")) .. "\nApply " .. Plain(S.BindingKeyText(key)) .. " with TwichUI’s existing priority?",
                Apply, { title = "Review key override", accept = "Apply key" })
        else Apply() end
    end
    local capture = U.KeyCapture(act, X, 132, math.min(200, CW - 218), SetKey, function() Refresh() end)
    local keycap = C.Keycap(ctx, act, 116, 30)
    U.Place(keycap, act, X + math.min(210, CW - 208), 133)
    local clear = U.Button(act, "Clear", X + math.min(334, CW - 84), 132, 78, function() Change({ key = false }) end)
    local frames = C.Check(ctx, act, "Click-cast on party and raid frames", false,
        function(on) Change({ frames = on }) end, false, { plain = true })
    U.Place(frames, act, X, 170, math.min(CW, 380))
    local framesNote = Text(act, "Over party frames, keys and the wheel already work.", "note", X, 176, CW, 1)
    local keyNote = Text(act, "", "supporting", 20, 205, rw - 40, 2)
    local keyWarning = C.StatusIcon(ctx, act, "warning", 16)
    U.Place(keyWarning, act, 20, 205)

    local targeted = {}   -- controls a macro has no use for
    local function Targeted(control) targeted[#targeted + 1] = control return control end

    -- who it is tried on: an ordered list, and what isn't in it yet
    local aim = C.Frame(ctx, "Frame", form)
    U.Place(aim, form, 0, 308, rw, 282)
    local macroAim = Text(aim, "A macro picks its own target.", "note", 20, 6, rw - 40, 1)
    local picks = C.Frame(ctx, "Frame", aim)
    U.Place(picks, aim, 0, 0, rw, 320)
    Text(picks, "Target priority · first matching condition", "controlLabel", 20, 3, rw - 260, 1)
    local preset
    preset = C.Dropdown(ctx, picks, 202, TARGET_PRESETS, "custom", function(value)
        local one = Current()
        if value == "custom" or not one or S.reviewPrivacy then return end
        local id, stamp = one.id, Bind.Stamp()
        for _, template in ipairs(TARGET_PRESETS) do
            if template.value == value then
                U.Confirm(w, "Replace this binding’s target order and Friendly or Hostile filter? Other conditions stay. Undo restores the previous choices.",
                    function()
                        if selected == id then Bind.Edit(id, { targets = template.targets, react = template.react or false }, stamp) end
                    end, { title = template.label, accept = "Use preset" })
                break
            end
        end
        preset:SetValue("custom")
    end)
    U.Place(preset, picks, rw - 222, -5)
    local function SetTargets(list) Change({ targets = list }) end
    local function Targets()
        local one, out = Current(), {}
        for i, unit in ipairs(one and one.targets or {}) do out[i] = unit end
        return out
    end
    local function AddTarget(unit, at)
        local list = Targets()
        for _, held in ipairs(list) do if held == unit then return end end
        table.insert(list, math.min(at or #list + 1, #list + 1), unit)
        SetTargets(list)
    end
    local function RemoveTarget(unit)
        local list = {}
        for _, held in ipairs(Targets()) do if held ~= unit then list[#list + 1] = held end end
        SetTargets(list)
    end
    local order = C.ReorderList(ctx, picks, rw - 40, {}, function(entries)
        local list = {}
        for i, entry in ipairs(entries) do list[i] = entry.id end
        SetTargets(list)
    end, {
        add = function(item, at) AddTarget(item.id, at) end,
        remove = function(item) RemoveTarget(item.id) end,
    })
    U.Place(order, picks, 20, 32)
    local dropHere = C.DropSlot(ctx, picks, rw - 40, 40, "Drag a target here. With none, the game's usual target.")
    U.Place(dropHere, picks, 20, 32)
    local never = Text(picks, "", "note", 20, 0, rw - 40, 1)
    never:SetTextColor(ctx:Color("warning"))
    local add = C.Dropdown(ctx, picks, 210, function()
        local used, choices = {}, {}
        for _, unit in ipairs(Targets()) do used[unit] = true end
        for _, unit in ipairs(Bind.UNITS) do
            if not used[unit] then choices[#choices + 1] = { value = unit, label = CHOICES.units[unit] } end
        end
        return choices
    end, nil, function(unit) AddTarget(unit) end, { emptyLabel = "Add fallback target" })
    local function PaintTargets(one, direct)
        picks:SetShown(direct)
        macroAim:SetShown(not direct)
        local list, used, entries = direct and one.targets or {}, {}, {}
        local reached = Compile.Reached(list)
        for i, unit in ipairs(list) do
            used[unit] = true
            entries[i] = { id = unit, enabled = i > reached and false or nil,
                label = i .. ". " .. CHOICES.units[unit] .. (i > reached and "  ·  never reached" or "") }
        end
        order:SetEntries(entries)
        dropHere:SetShown(#entries == 0)
        local y = 32 + (#entries == 0 and 40 or #entries * 38 - 4) + 4
        never:SetShown(reached < #entries)
        if reached < #entries then
            never:SetText(("%s always applies, so nothing below it is tried."):format(CHOICES.units[list[reached]]))
            U.Place(never, picks, 20, y, rw - 40)
            y = y + 22
        end
        add:SetShown(#entries < #Bind.UNITS)
        add:SetValue(nil)
        U.Place(add, picks, 20, y + 8)
    end

    local function Choice(label, y, entries, field)
        local title = Field(adv, label, y)
        local control = C.Segmented(ctx, adv, math.min(CW, 380), entries, "any", function(value)
            Change({ [field] = value ~= "any" and value or false })
        end)
        U.Place(control, adv, X, y)
        return control, title
    end
    -- who it is for leads the tab: a class or specialization condition is the one players look for
    Field(adv, "Used by", 0)
    local half = math.floor((math.min(CW, 460) - 8) / 2)
    local loads = C.Dropdown(ctx, adv, half, UsedByChoices, "all", function(value)
        local me, class = Bind.Me(), value:match("^class:(%u+)$")
        Change({ load = class and { class = class } or value == "character" and { character = me.character }
            or value == "group" and { spec = me.spec } or false })
    end, { maxRows = 8 })
    U.Place(loads, adv, X, 0)
    local spec = C.Dropdown(ctx, adv, half, function()
        local one = Current()
        local out = { { label = "Any specialization", value = 0 } }
        for _, tree in ipairs(Trees(one and one.load and one.load.class)) do
            out[#out + 1] = { label = tree.name, value = tree.skillLine }
        end
        return out
    end, 0, function(value)
        local one = Current()
        if one and one.load and one.load.class then
            Change({ load = { class = one.load.class, tree = value > 0 and value or nil } })
        end
    end, { maxRows = 8 })
    U.Place(spec, adv, X + half + 8, 0)
    local specNote = Text(adv, "Your specialization is the talent tree with the most points.", "note", X, 34, CW, 1)

    local react, reactLabel = Choice("Only on", 64, CHOICES.react, "react")
    local life, lifeLabel = Choice("Who is", 100, CHOICES.life, "life")
    Targeted(react) Targeted(reactLabel) Targeted(life) Targeted(lifeLabel)
    local combat, combatLabel = Choice("Combat", 136, CHOICES.combat, "combat")
    local formLabel = Field(adv, "Form", 172)
    local stance = C.Dropdown(ctx, adv, 220, Forms, -1, function(value) Change({ form = value >= 0 and value or false }) end)
    U.Place(stance, adv, X, 172)
    local stealth = C.Check(ctx, adv, "Only while stealthed", false, function(on) Change({ stealth = on }) end, false, { plain = true })
    U.Place(stealth, adv, X + 232, 174, 220)

    -- how it is filed and shared
    local who = C.Frame(ctx, "Frame", form)
    local rule = C.Divider(ctx, who)
    U.Place(rule, who, 20, 0, rw - 40, 1)
    Field(who, "Group", 14)
    local group = C.Input(ctx, who, 220, "")
    group:SetMaxLetters(30)
    Typed(group, "group", function() return true end)
    U.Place(group, who, X, 12)
    U.Hint(group, "None")
    local groupOn = C.Check(ctx, who, "Whole group on", true, function(on)
        local one = Current()
        if one and not S.reviewPrivacy then Bind.SetGroup(one.group, on) end
    end, true, { plain = true })
    U.Place(groupOn, who, X + 232, 14, 220)
    local private = C.Check(ctx, who, "Leave out when I share", false, function(on) Change({ private = on }) end, false, { plain = true })
    U.Place(private, who, X, 50, 260)

    local tech = C.Frame(ctx, "Frame", form)
    U.Place(tech, form, 0, 64, rw, 320)
    local says = Text(tech, "", "body", 20, 0, rw - 40, 3)
    Text(tech, "Generated command · select text to copy", "controlLabel", 20, 72, rw - 40, 1)
    local made = C.TextArea(ctx, tech, rw - 40, 116, "", nil, "No active generated command")
    U.Place(made, tech, 20, 104)
    local wrong = Text(tech, "", "body", 20, 242, rw - 40, 5)
    wrong:SetTextColor(ctx:Color("warning"))
    -- The field only displays a copyable snapshot. Ignore edits to the snapshot.
    made.input:HookScript("OnEditFocusLost", function() if Refresh then Refresh() end end)

    local fy = HEIGHT - 72 - 36
    -- leaves the fields and the key capture, writing what was typed where it belongs
    Settle = function()
        text:ClearFocus()
        group:ClearFocus()
        capture.Cancel()
        made.input:ClearFocus()
    end
    Select = function(id)
        Settle()
        selected, view.map = id, false
        Refresh()
    end
    local on = C.Check(ctx, form, "On", true, function(value) Change({ off = not value }) end, true, { plain = true })
    U.Place(on, form, 20, fy, 90)
    U.Button(form, "Duplicate", rw - 472, fy, 110, function()
        Settle()
        local one = Current()
        if not one or S.reviewPrivacy then return end
        one.id, one.key = nil, nil
        Select(Bind.Put(one) or selected)
    end)
    U.Button(form, "Move up", rw - 354, fy, 100, function() if not S.reviewPrivacy then Bind.Move(selected, -1) end end)
    U.Button(form, "Move down", rw - 246, fy, 110, function() if not S.reviewPrivacy then Bind.Move(selected, 1) end end)
    U.Button(form, "Delete", rw - 128, fy, 108, function() if not S.reviewPrivacy then Settle(); Bind.Delete(selected) end end, "destructive")

    -----------------------------------------------------------------------
    -- The key map
    view.host = S.BindingMap(right, ctx, rw, function(id) tab = "action"; Select(id) end)
    function w:BindingMapReviewDetails() return view.host:ReviewDetails() end
    U.Place(view.host, right, 0, 0, rw, HEIGHT - 72)

    local function State(one, inspect)
        return S.reviewPrivacy and (REVIEW_KEYS[one.key] and REVIEW_KEYS[one.key].state or "neutral")
            or S.BindingRowState(one, inspect)
    end
    local function Warn(state) return state == "conflict" or state == "override" end

    local function Summary(one)
        local reached = Compile.Reached(one.targets)
        if reached == 0 then return Compile.Summary(one) end
        local targets = {}
        for i = 1, reached do targets[i] = CHOICES.units[one.targets[i]] end
        local conditions = Compile.Summary(one):match(" · .+$") or ""
        return table.concat(targets, ", then ") .. conditions
    end

    local function Note(one, me)
        if S.reviewPrivacy then return one.off and "Turned off" or one.group or "Review fixture" end
        if E.problems[one.id] then return E.problems[one.id][1] end
        if one.off then return "Turned off" end
        if one.group and not Bind.GroupOn(one.group) then return one.group .. " is turned off" end
        if not Bind.Loads(one, me) then
            return ClassWords(one.load) and ("For " .. ClassWords(one.load)) or "For another character or talent group"
        end
        if E.status == "waiting" then return "Applies when combat ends" end
        local class = ClassWords(one.load)
        return E.Missing(one) or (class and (class .. " · ") or "") .. (one.group and (one.group .. " · ") or "") .. Summary(one)
    end

    local cond = { react = react, life = life, combat = combat, combatLabel = combatLabel, stance = stance, formLabel = formLabel,
        stealth = stealth, private = private, loads = loads, spec = spec, specNote = specNote, group = group, groupOn = groupOn,
        who = who }

    local function PaintDiagnostics(one, inspect)
        local state = State(one, inspect)
        says:SetText(Plain(Compile.Describe(one, E.Names)))
        local entry = not S.reviewPrivacy and one.key and E.keys[one.key]
        local macroText = entry and (entry.macrotext or entry.macro)
        if S.reviewPrivacy then macroText = "/cast [@mouseover,help] Flash Heal" end
        if not made.input:HasFocus() then made.input:SetText(macroText or "") end
        local issues = {}
        local missing = not S.reviewPrivacy and E.Missing(one)
        if missing then issues[#issues + 1] = missing end
        for _, problem in ipairs(not S.reviewPrivacy and E.problems[one.id] or {}) do issues[#issues + 1] = problem end
        local key = S.reviewPrivacy and REVIEW_KEYS[one.key] or not S.reviewPrivacy and one.key and inspect(one.key)
        if Warn(state) and key then
            if key.shared and key.shared[1] then table.insert(issues, 1, table.concat(key.shared, "\n"))
            elseif key.blocked and key.blocked[1] and not key.competing[one.id] then
                issues[#issues + 1] = table.concat(key.blocked, ", ") .. " shares this key and can't happen."
            elseif not key.shared and key.note then table.insert(issues, 1, key.note) end
        end
        local paged = not S.reviewPrivacy and not one.off and E.PagedBar(one.key)
        if paged then
            issues[#issues + 1] = ("Your first bar turns pages while %s is held; this binding wins on this key."):format(paged)
        end
        local summary = #issues > 0 and table.concat(issues, "\n")
            or one.off and "Turned off" or Summary(one)
        local label = Warn(state) and (S.BindingStateLabel[state] .. " · ") or ""
        local short = (state == "override" and "TwichUI takes priority while this binding applies.") or summary
        if state == "override" and S.reviewPrivacy then short = REVIEW_KEYS[one.key].note end
        local warn = Warn(state)
        keyWarning:SetShown(warn)
        U.Place(keyNote, act, warn and 44 or 20, 205, rw - (warn and 64 or 40))
        keyNote:SetTextColor(ctx:Color(warn and "warning" or "supportText"))
        keyNote:SetText(Plain(label .. short))
        wrong:SetText(Plain(label .. summary))
        keycap:SetKeycap(Plain(S.BindingKeyText(one.key)), state, Plain(summary))
    end

    Refresh = function()
        if not w:IsVisible() then return end
        local stamp = Bind.Stamp()
        if captureStamp ~= stamp then captureStamp = stamp; capture.Cancel() end
        local list = List()
        local inspect = S.BindingKeyStates(list)
        local shown, me = 0, Bind.Me()
        if not Current() then selected = list[1] and list[1].id or nil end
        for _, one in ipairs(list) do
            local hay = (Title(one) .. " " .. (one.key or "") .. " " .. S.BindingKeyText(one.key) .. " " .. (one.group or "")):lower()
            if search == "" or hay:find(search, 1, true) then
                shown = shown + 1
                local row = Row(shown)
                row.id = one.id
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -(shown - 1) * ROW_H)
                row:SetSize(LIST_W - 44, ROW_H)
                row.icon:SetTexture(Icon(one))
                row.name:SetText(Plain(Title(one)))
                local capState = State(one, inspect)
                local note = Note(one, me)
                if Warn(capState) then note = S.BindingStateLabel[capState] .. " · " .. note end
                row.key:SetKeycap(Plain(S.BindingKeyText(one.key)), capState)
                row.note:SetText(Plain(note))
                row.summary = Plain(Title(one) .. " · " .. S.BindingKeyText(one.key) .. "\n" .. note)
                row.note:SetTextColor(ctx:Color((Warn(capState) or not S.reviewPrivacy
                    and (E.problems[one.id] or E.Missing(one))) and "warning" or "supportText"))
                row.skin:SetSelected(one.id == selected)
                row:Show()
            end
        end
        for i = shown + 1, #rows do rows[i]:Hide() end
        content:SetSize(LIST_W - 44, math.max(1, shown * ROW_H))
        empty:SetShown(shown == 0)
        empty:SetText(list[1] and "Nothing matches." or "No bindings yet. A binding gives a key a spell, item or macro without using a bar slot.")

        use:SetValue(not Bind.Get("off"))
        undo:SetEnabled(Bind.CanUndo())
        status:SetText(S.reviewPrivacy and "Settings review fixture" or E.status == "other" and (E.other .. " is running, so TwichUI's bindings and radial menu stand aside.")
            or E.other and (E.other .. " is running too and keeps the unit frames. Which answers a shared key isn't promised.")
            or STATUS[E.status] or "Your keys are in use.")
        view.beside:SetShown(E.other ~= nil)
        view.beside:SetValue(Bind.Get("beside"))
        view.toggle:SetSelected(view.map)
        view.host:SetShown(view.map)
        if view.map then view.host:Refresh(list, inspect) end

        local one = Current()
        nothing:SetShown(not one and not view.map)
        form:SetShown(one ~= nil and not view.map)
        if not one then return end
        local direct = one.kind == "spell" or one.kind == "item"
        kind:SetValue(one.kind)
        for k, picker in pairs(pickers) do
            picker:SetShown(one.kind == k)
            if one.kind == k and picker.twichHeld ~= one.value then
                picker.twichHeld = one.value
                picker:SetValue(one.value and { kind = k, id = one.value } or nil)
            end
        end
        macro:SetShown(one.kind == "macro")
        macro:SetValue(one.kind == "macro" and one.value or nil)
        area:SetShown(one.kind == "text")
        if not text:HasFocus() then text:SetText(one.kind == "text" and one.value or "") end
        local rank = one.kind == "spell" and one.value and C_Spell and C_Spell.GetSpellSubtext and C_Spell.GetSpellSubtext(one.value)
        if issecretvalue and issecretvalue(rank) then rank = nil end
        highest:SetShown(one.kind == "spell" and rank ~= nil and rank ~= false and rank ~= "")
        highest:SetValue(one.rank == nil)
        capture:SetKey(one.key and S.BindingKeyText(one.key))
        local click = direct and Bind.IsClick(one.key)
        frames:SetShown(click == true)
        frames:SetValue(one.frames == true)
        framesNote:SetShown(direct and one.key ~= nil and not click)
        clear:SetEnabled(one.key ~= nil)
        for _, control in ipairs(targeted) do control:SetShown(direct) end
        PaintTargets(one, direct)
        cond.react:SetValue(one.react or "any")
        cond.life:SetValue(one.life or "any")
        cond.combat:SetValue(one.combat or "any")
        cond.combat:SetShown(direct) cond.combatLabel:SetShown(direct)
        cond.stance:SetShown(direct) cond.formLabel:SetShown(direct) cond.stealth:SetShown(direct)
        cond.stance:SetValue(one.form or -1)
        cond.stealth:SetValue(one.stealth == true)
        cond.private:SetValue(one.private == true)
        cond.loads:SetValue(UsedBy(one))
        local class = one.load and one.load.class
        cond.spec:SetShown(class ~= nil)
        cond.specNote:SetShown(class ~= nil)
        if class then cond.spec:Refresh() cond.spec:SetValue(one.load.tree or 0) end
        U.Place(cond.who, form, 0, 78, rw, 140)
        if not cond.group:HasFocus() then cond.group:SetText(one.group or "") end
        on:SetValue(not one.off)
        cond.groupOn:SetShown(one.group ~= nil)
        cond.groupOn:SetValue(one.group == nil or Bind.GroupOn(one.group))
        tabs:SetValue(tab)
        act:SetShown(tab == "action")
        adv:SetShown(tab == "when")
        aim:SetShown(tab == "action")
        who:SetShown(tab == "who")
        tech:SetShown(tab == "tech")

        PaintDiagnostics(one, inspect)
    end

    U.OnRefresh(w, function() Refresh() end)
    Bind.OnChange(function() Refresh() end)
    local function NativeChanged() Refresh() end
    w:HookScript("OnShow", function()
        R:On("UPDATE_BINDINGS", NativeChanged)
        Refresh()
    end)
    w:HookScript("OnHide", function()
        R:Off("UPDATE_BINDINGS", NativeChanged)
        Settle()
        if S.reviewPrivacy then selected, view.map, tab = nil, false, "action" end
    end)
    w.review = w.review or {}
    w.review.bindingSettings = function(pose)
        if not S.reviewPrivacy or not R.TestLab then return false end
        selected, tab = pose == "editor" and 4 or 1, pose == "conditions" and "when" or pose == "organization" and "who"
            or pose == "details" and "tech" or "action"
        view.map = pose == "map" or pose == "modifiers" or pose == "mouse"
        view.host:Review(pose == "modifiers" and "CTRL-SHIFT-" or "", REVIEW_KEYS,
            pose == "mouse" and "BUTTON3" or pose == "modifiers" and "CTRL-SHIFT-F" or nil)
        Refresh()
        return true
    end
    Refresh()
end)
