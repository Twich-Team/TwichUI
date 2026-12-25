-- Settings Center: Key bindings. The list on the left, the chosen binding's editor on the right. bindings/ owns what is
-- saved and every secure action; this only draws it and changes it through R.Bindings. Nothing here casts anything.
-- The Design Studio has no multi-line text field and no key capture control: macro text is one line, and the key is
-- captured by one of its buttons.

local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U = S.Components
local Bind, Compile, E = R.Bindings, R.BindingCompiler, R.BindingEngine
if not (Bind and Compile and E) then return end

local HEIGHT, LIST_W, ROW_H = 720, 400, 50
local CHOICES = {}
CHOICES.kinds = { { value = "spell", label = "Spell" }, { value = "item", label = "Item" },
    { value = "macro", label = "My macro" }, { value = "text", label = "Macro text" } }
CHOICES.units = { mouseover = "Under pointer", target = "Target", focus = "Focus", targettarget = "Target's target",
    player = "Myself", cursor = "Ground at pointer" }
CHOICES.react = { { value = "any", label = "Anyone" }, { value = "help", label = "Friendly" }, { value = "harm", label = "Hostile" } }
CHOICES.life = { { value = "any", label = "Either" }, { value = "alive", label = "Alive" }, { value = "dead", label = "Dead" } }
CHOICES.combat = { { value = "any", label = "Always" }, { value = "in", label = "In combat" }, { value = "out", label = "Out of combat" } }
local STATUS = { off = "TwichUI's bindings are turned off.", waiting = "Saved. It applies when combat ends.",
    idle = "No keys are in use yet." }

local function Plain(v) return (tostring(v == nil and "" or v):gsub("|", "||")) end

local function Icon(one)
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

-- A button that takes the next key or mouse button pressed on it. set(key); done() when nothing was taken.
function U.KeyCapture(parent, x, y, width, set, done)
    local capture, capturing
    local function Stop()
        capturing = false
        capture:EnableKeyboard(false)
        capture:EnableMouseWheel(false)
    end
    local function Take(input)
        local key = Bind.Pressed(input)
        if not key then return false end
        Stop()
        set(key)
        return true
    end
    capture = U.Button(parent, "Set key", x, y, width, function() end)
    capture:RegisterForClicks("AnyUp")
    capture:SetScript("OnClick", function(_, button)
        if not capturing then
            if button ~= "LeftButton" then return end
            if InCombatLockdown() then R.Print("keys can't be set during combat.") return end
            capturing = true
            capture:SetPropagateKeyboardInput(false)
            capture:EnableKeyboard(true)
            capture:EnableMouseWheel(true)
            capture:SetLabel("Press a key (Escape cancels)")
        elseif not Take(button) then
            Stop()
            done()
        end
    end)
    capture:SetScript("OnKeyDown", function(_, key)
        if not capturing then return end
        if key == "ESCAPE" then Stop() done() else Take(key) end
    end)
    capture:SetScript("OnMouseWheel", function(_, delta) if capturing then Take(delta > 0 and "up" or "down") end end)
    capture:EnableKeyboard(false)
    capture:EnableMouseWheel(false)
    capture:HookScript("OnHide", Stop)
    function capture.Cancel() if capturing then Stop() done() end end
    function capture:Show_(key) if not capturing then self:SetLabel(key or "Set key") end end
    return capture
end

S.Register("bindings", function(w)
    w.hasWorkspace = true
    local ctx, width = w.ctx, w.width
    local selected, search, rows, tab = nil, "", {}, "action"
    local view = { map = false, rows = {} }   -- the key map takes the editor's place
    local Refresh, Select, Settle

    local function Text(parent, text, role, x, y, wide, lines)
        local t = U.Text(parent, text, role, x, y, wide)
        if lines == 1 then t:SetWordWrap(false) elseif lines then t:SetMaxLines(lines) end
        return t
    end
    local function Current()
        for _, one in ipairs(Bind.List()) do if one.id == selected then return one end end
    end
    local function Change(fields)   -- fields: { key = value or false to clear }
        Bind.Edit(selected, fields)
    end
    -- A typed field writes to the binding it was filled for, whatever is chosen or whichever profile is in use by
    -- the time the cursor leaves it.
    local function Typed(input, field, applies)
        input:HookScript("OnEditFocusGained", function(self) self.bound, self.stamp = selected, Bind.Stamp() end)
        input:HookScript("OnEditFocusLost", function(self)
            local id, stamp = self.bound, self.stamp
            self.bound, self.stamp = nil, nil
            for _, one in ipairs(id and Bind.List() or {}) do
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
        local id, why = Bind.Put({ kind = "spell" })
        if not id then R.Print(why == "full" and "you have %d bindings already; delete one first." or "that couldn't be added.", Bind.MAX) return end
        Select(id)
    end, "primary")
    U.Button(w, "Quick bind", 162, 0, 140, function() R.QuickBind.Command() end)
    local undo = U.Button(w, "Undo", 314, 0, 90, function() Bind.Undo() end)
    local use = C.Check(ctx, w, "Use these bindings", true, function(on) Bind.SetFlag("off", not on) end, true, { plain = true })
    U.Place(use, w, 424, 0)
    local status = Text(w, "", "note", 0, 46, width - 350, 1)
    view.toggle = U.Button(w, "Key map", width - 130, 38, 130, function()
        view.map = not view.map
        Refresh()
    end)
    view.beside = C.Check(ctx, w, "Use TwichUI's anyway", false, function(on) Bind.SetFlag("beside", on) end, true, { plain = true })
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
        row.name:SetPoint("RIGHT", -112, 0)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.note = C.Text(ctx, row, "supporting", "", "supportText")
        row.note:SetPoint("TOPLEFT", 50, -28)
        row.note:SetPoint("RIGHT", -8, 0)
        row.note:SetJustifyH("LEFT")
        row.note:SetWordWrap(false)
        row.key = C.Text(ctx, row, "controlLabel", "", "accentText")
        row.key:SetPoint("TOPRIGHT", -8, -7)
        row.menu = C.ContextMenu(ctx, row, 180, function()
            local id = row.menuId
            return { { label = "Delete", action = function() Settle() Bind.Delete(id) end } }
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
    local function Label(text, y) Text(form, text, "controlLabel", 20, y + 6, 100, 1) end

    local tabs = C.Tabs(ctx, form, math.min(rw - 40, 440), { { value = "action", label = "Action and key" },
        { value = "targets", label = "Targets" }, { value = "when", label = "Conditions" } }, tab, function(value) tab = value Refresh() end)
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
    local text = C.Input(ctx, act, CW, "")
    text:SetMaxLetters(Bind.TEXT_MAX)
    Typed(text, "value", function(one) return one.kind == "text" end)
    U.Place(text, act, X, 48)
    U.Hint(text, "/cast [@mouseover,help] Renew; Renew")
    local highest = C.Check(ctx, act, "Always the highest rank", true, function(on)
        local one = Current()
        local rank = one and C_Spell and C_Spell.GetSpellSubtext and C_Spell.GetSpellSubtext(one.value)
        if rank == "" or (issecretvalue and issecretvalue(rank)) then rank = nil end
        Change({ rank = not on and rank or false })
    end, false, { plain = true })
    U.Place(highest, act, X, 96, 260)

    Field(act, "Key", 132)
    local capture = U.KeyCapture(act, X, 132, 260, function(key) Change({ key = key }) end, function() Refresh() end)
    local clear = U.Button(act, "Clear", X + 272, 132, 90, function() Change({ key = false }) end)
    local frames = C.Check(ctx, act, "Click-cast on party and raid frames", false,
        function(on) Change({ frames = on }) end, false, { plain = true })
    U.Place(frames, act, X, 170, math.min(CW, 380))
    local framesNote = Text(act, "Over party frames, keys and the wheel already work.", "note", X, 176, CW, 1)

    local targeted = {}   -- controls a macro has no use for
    local function Targeted(control) targeted[#targeted + 1] = control return control end

    -- who it is tried on: an ordered list, and what isn't in it yet
    local aim = C.Frame(ctx, "Frame", form)
    U.Place(aim, form, 0, 60, rw, 320)
    local macroAim = Text(aim, "A macro picks its own target.", "note", 20, 6, rw - 40, 1)
    local picks = C.Frame(ctx, "Frame", aim)
    U.Place(picks, aim, 0, 0, rw, 320)
    Text(picks, "Tried from the top", "controlLabel", 20, 0, rw - 40, 1)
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
        editorWidth = 34,
        createEditor = function(editor)
            editor.remove = C.Button(ctx, editor, "×", 28, "nav", function() RemoveTarget(editor.itemId) end, 26)
            editor.remove:SetPoint("RIGHT", -2, 0)
            editor.remove.text:ClearAllPoints()
            editor.remove.text:SetPoint("CENTER")
            editor.remove.text:SetJustifyH("CENTER")
            C.Tooltip(ctx, editor.remove, { title = "Take it out", width = 160 })
        end,
        bindEditor = function(editor, item) editor.itemId = item.id end,
    })
    U.Place(order, picks, 20, 24)
    local dropHere = C.DropSlot(ctx, picks, rw - 40, 40, "Drag a target here. With none, the game's usual target.")
    U.Place(dropHere, picks, 20, 24)
    local never = Text(picks, "", "note", 20, 0, rw - 40, 1)
    never:SetTextColor(ctx:Color("warning"))
    local unused = Text(picks, "Not used. Drag one into the list, or click it.", "note", 20, 0, rw - 40, 1)
    local units = {}
    local third = math.floor((rw - 56) / 3)
    for _, unit in ipairs(Bind.UNITS) do
        local button = U.Button(picks, CHOICES.units[unit], 20, 0, third, function() AddTarget(unit) end)
        button:RegisterForDrag("LeftButton")
        button:SetScript("OnDragStart", function() order:BeginAdd({ id = unit, label = CHOICES.units[unit] }, true) end)
        button:SetScript("OnDragStop", function() order:Drop() end)
        units[unit] = button
    end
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
        -- the rows carry no verdict of their own
        for i, row in ipairs(order.rows) do if row.status then row.status:Hide() end end
        dropHere:SetShown(#entries == 0)
        local y = 24 + (#entries == 0 and 40 or #entries * 38 - 4) + 8
        never:SetShown(reached < #entries)
        if reached < #entries then
            never:SetText(("%s always applies, so nothing below it is tried."):format(CHOICES.units[list[reached]]))
            U.Place(never, picks, 20, y, rw - 40)
            y = y + 22
        end
        local n = 0
        unused:SetShown(#entries < #Bind.UNITS)
        U.Place(unused, picks, 20, y + 4, rw - 40)
        for _, unit in ipairs(Bind.UNITS) do
            local button = units[unit]
            button:SetShown(not used[unit])
            if not used[unit] then
                U.Place(button, picks, 20 + (n % 3) * (third + 8), y + 26 + math.floor(n / 3) * 36, third)
                n = n + 1
            end
        end
    end

    local function Choice(label, y, entries, field)
        local title = Field(adv, label, y)
        local control = C.Segmented(ctx, adv, math.min(CW, 380), entries, "any", function(value)
            Change({ [field] = value ~= "any" and value or false })
        end)
        U.Place(control, adv, X, y)
        return control, title
    end
    local react, reactLabel = Choice("Only on", 0, CHOICES.react, "react")
    local life, lifeLabel = Choice("Who is", 36, CHOICES.life, "life")
    Targeted(react) Targeted(reactLabel) Targeted(life) Targeted(lifeLabel)
    local combat, combatLabel = Choice("Combat", 72, CHOICES.combat, "combat")
    local formLabel = Field(adv, "Form", 108)
    local stance = C.Dropdown(ctx, adv, 220, Forms, -1, function(value) Change({ form = value >= 0 and value or false }) end)
    U.Place(stance, adv, X, 108)
    local stealth = C.Check(ctx, adv, "Only while stealthed", false, function(on) Change({ stealth = on }) end, false, { plain = true })
    U.Place(stealth, adv, X + 232, 110, 220)

    -- who it is for: moved up when the rows above it don't apply
    local who = C.Frame(ctx, "Frame", adv)
    local rule = C.Divider(ctx, who)
    U.Place(rule, who, 20, 0, rw - 40, 1)
    Field(who, "Used by", 12)
    local half = math.floor((math.min(CW, 460) - 8) / 2)
    local loads = C.Dropdown(ctx, who, half, UsedByChoices, "all", function(value)
        local me, class = Bind.Me(), value:match("^class:(%u+)$")
        Change({ load = class and { class = class } or value == "character" and { character = me.character }
            or value == "group" and { spec = me.spec } or false })
    end, { maxRows = 8 })
    U.Place(loads, who, X, 12)
    local spec = C.Dropdown(ctx, who, half, function()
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
    U.Place(spec, who, X + half + 8, 12)
    local specNote = Text(who, "Your specialization is the talent tree with the most points.", "note", X, 46, CW, 1)

    Field(who, "Group", 70)
    local group = C.Input(ctx, who, 220, "")
    group:SetMaxLetters(30)
    Typed(group, "group", function() return true end)
    U.Place(group, who, X, 68)
    U.Hint(group, "None")
    local groupOn = C.Check(ctx, who, "Whole group on", true, function(on)
        local one = Current()
        if one then Bind.SetGroup(one.group, on) end
    end, true, { plain = true })
    U.Place(groupOn, who, X + 232, 70, 220)
    local private = C.Check(ctx, who, "Leave out when I share", false, function(on) Change({ private = on }) end, false, { plain = true })
    U.Place(private, who, X, 106, 260)

    local divide = C.Divider(ctx, form)
    U.Place(divide, form, 20, 370, rw - 40, 1)
    local says = Text(form, "", "body", 20, 384, rw - 40, 2)
    local made = Text(form, "", "note", 20, 426, rw - 40, 2)
    local wrong = Text(form, "", "body", 20, 468, rw - 40, 4)
    wrong:SetTextColor(ctx:Color("warning"))

    local fy = HEIGHT - 72 - 48
    -- leaves the fields and the key capture, writing what was typed where it belongs
    Settle = function()
        text:ClearFocus()
        group:ClearFocus()
        capture.Cancel()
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
        if not one then return end
        one.id, one.key = nil, nil
        Select(Bind.Put(one) or selected)
    end)
    U.Button(form, "Move up", rw - 354, fy, 100, function() Bind.Move(selected, -1) end)
    U.Button(form, "Move down", rw - 246, fy, 110, function() Bind.Move(selected, 1) end)
    U.Button(form, "Delete", rw - 128, fy, 108, function() Settle() Bind.Delete(selected) end, "destructive")

    -----------------------------------------------------------------------
    -- The key map
    view.host = C.Frame(ctx, "Frame", right)
    U.Place(view.host, right, 0, 0, rw, HEIGHT - 72)
    Text(view.host, "Keys TwichUI is set to use, and what else wants them", "controlLabel", 20, 16, rw - 40, 1)
    view.scroll, view.content = C.Scroll(ctx, view.host)
    U.Place(view.scroll, view.host, 20, 48, rw - 56, HEIGHT - 72 - 112)
    Text(view.host, "Mouse buttons clicked on EllesmereUI's frames aren't handled by TwichUI. Keys and the wheel work over them.",
        "note", 20, HEIGHT - 72 - 52, rw - 40, 2)
    local function DrawMap()
        local map, y = E.Map(), 0
        for i, entry in ipairs(map) do
            local row = view.rows[i]
            if not row then
                row = { key = C.Text(ctx, view.content, "controlLabel", "", "accentText"),
                    uses = C.Text(ctx, view.content, "body", ""), notes = C.Text(ctx, view.content, "supporting", "", "supportText") }
                for _, part in pairs(row) do part:SetJustifyH("LEFT") end
                row.uses:SetWidth(rw - 220)
                row.notes:SetWidth(rw - 220)
                row.uses:SetWordWrap(false)
                view.rows[i] = row
            end
            row.key:ClearAllPoints()
            row.key:SetPoint("TOPLEFT", 0, -y)
            row.key:SetText(R.ActionBarLibrary.ShortKey(entry.key))
            row.uses:ClearAllPoints()
            row.uses:SetPoint("TOPLEFT", 90, -y)
            row.uses:SetText(Plain(table.concat(entry.uses, ", then ")))
            row.notes:ClearAllPoints()
            row.notes:SetPoint("TOPLEFT", 90, -(y + 20))
            row.notes:SetText(Plain(table.concat(entry.notes, "\n")))
            row.notes:SetTextColor(ctx:Color(entry.notes[1] and "warning" or "supportText"))
            for _, part in pairs(row) do part:Show() end
            y = y + 28 + #entry.notes * 18
        end
        for i = #map + 1, #view.rows do
            for _, part in pairs(view.rows[i]) do part:Hide() end
        end
        view.content:SetSize(rw - 56, math.max(1, y))
    end

    -----------------------------------------------------------------------
    local function Note(one, me)
        if E.problems[one.id] then return E.problems[one.id][1] end
        if one.off then return "Turned off" end
        if one.group and not Bind.GroupOn(one.group) then return one.group .. " is turned off" end
        if not Bind.Loads(one, me) then
            return ClassWords(one.load) and ("For " .. ClassWords(one.load)) or "For another character or talent group"
        end
        if E.status == "waiting" then return "Applies when combat ends" end
        local class = ClassWords(one.load)
        return E.Missing(one) or (class and (class .. " · ") or "") .. (one.group and (one.group .. " · ") or "") .. Compile.Summary(one)
    end

    local cond = { react = react, life = life, combat = combat, combatLabel = combatLabel, stance = stance, formLabel = formLabel,
        stealth = stealth, private = private, loads = loads, spec = spec, specNote = specNote, group = group, groupOn = groupOn,
        who = who }

    Refresh = function()
        if not w:IsVisible() then return end
        local list = Bind.List()
        local shown, me = 0, Bind.Me()
        if not Current() then selected = list[1] and list[1].id or nil end
        for _, one in ipairs(list) do
            local hay = (Title(one) .. " " .. (one.key or "") .. " " .. (one.group or "")):lower()
            if search == "" or hay:find(search, 1, true) then
                shown = shown + 1
                local row = Row(shown)
                row.id = one.id
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -(shown - 1) * ROW_H)
                row:SetSize(LIST_W - 44, ROW_H)
                row.icon:SetTexture(Icon(one))
                row.name:SetText(Plain(Title(one)))
                row.key:SetText(one.key and R.ActionBarLibrary.ShortKey(one.key) or "no key")
                row.note:SetText(Plain(Note(one, me)))
                row.note:SetTextColor(ctx:Color((E.problems[one.id] or E.Missing(one)) and "warning" or "supportText"))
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
        status:SetText(E.status == "other" and (E.other .. " is running, so TwichUI's bindings and radial menu stand aside.")
            or E.other and (E.other .. " is running too and keeps the unit frames. Which answers a shared key isn't promised.")
            or STATUS[E.status] or "Your keys are in use.")
        view.beside:SetShown(E.other ~= nil)
        view.beside:SetValue(Bind.Get("beside"))
        view.toggle:SetSelected(view.map)
        view.host:SetShown(view.map)
        if view.map then DrawMap() end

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
        text:SetShown(one.kind == "text")
        if not text:HasFocus() then text:SetText(one.kind == "text" and one.value or "") end
        local rank = one.kind == "spell" and one.value and C_Spell and C_Spell.GetSpellSubtext and C_Spell.GetSpellSubtext(one.value)
        highest:SetShown(one.kind == "spell" and rank ~= nil and rank ~= false and rank ~= "")
        highest:SetValue(one.rank == nil)
        capture:Show_(one.key)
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
        U.Place(cond.who, adv, 0, direct and 144 or 0, rw, 140)
        if not cond.group:HasFocus() then cond.group:SetText(one.group or "") end
        on:SetValue(not one.off)
        cond.groupOn:SetShown(one.group ~= nil)
        cond.groupOn:SetValue(one.group == nil or Bind.GroupOn(one.group))
        tabs:SetValue(tab)
        act:SetShown(tab == "action")
        adv:SetShown(tab == "when")
        aim:SetShown(tab == "targets")

        says:SetText(Plain(Compile.Describe(one, E.Names)))
        local entry = one.key and E.keys[one.key]
        made:SetText(entry and entry.macrotext and ("On this key: " .. Plain(entry.macrotext)) or "")
        local issues = { E.Missing(one) }
        for _, problem in ipairs(E.problems[one.id] or {}) do issues[#issues + 1] = problem end
        local native = one.key and GetBindingAction and GetBindingAction(one.key)
        if native and native ~= "" and not native:find("^CLICK TwichUIBindKey") and not one.off then
            issues[#issues + 1] = ("Takes this key from %s while it applies."):format(E.ActionWords(native))
        end
        local paged = not one.off and E.PagedBar(one.key)
        if paged then
            issues[#issues + 1] = ("Your first bar turns pages while %s is held; this binding wins on this key."):format(paged)
        end
        wrong:SetText(table.concat(issues, "\n"))
    end

    U.OnRefresh(w, function() Refresh() end)
    Bind.OnChange(function() Refresh() end)
    w:HookScript("OnShow", function() Refresh() end)
    Refresh()
end)
