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
    local selected, search, rows, advanced = nil, "", {}, false
    local view = { map = false, rows = {} }   -- the key map takes the editor's place
    local Refresh, Select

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
    local frames = C.Check(ctx, w, "Click-cast on the game's party frames (untried)", false,
        function(on) Bind.SetFlag("unitFrames", on) end, true, { plain = true })
    U.Place(frames, w, 660, 0, 380)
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
        row:SetScript("OnClick", function(self) Select(self.id) end)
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

    Label("Action", 16)
    local kind = C.Segmented(ctx, form, math.min(CW, 460), CHOICES.kinds, "spell", function(value)
        Change({ kind = value, value = false, name = false, rank = false })
    end)
    U.Place(kind, form, X, 16)

    local pickers = {}
    for _, k in ipairs({ "spell", "item" }) do
        local picker = C.EntitySelector(form, { kinds = { k }, width = math.min(CW, 460), ctx = ctx,
            onSelect = function(entity)
                Change({ value = entity.id, name = not entity.loading and entity.name or false, rank = false })
            end })
        U.Place(picker, form, X, 60)
        pickers[k] = picker
    end
    local macro = C.Dropdown(ctx, form, math.min(CW, 460), Macros, nil, function(value) Change({ value = value }) end,
        { searchable = true, maxRows = 8, placeholder = "Choose one of your macros", emptyLabel = "You have no macros" })
    U.Place(macro, form, X, 66)
    local text = C.Input(ctx, form, CW, "")
    text:SetMaxLetters(Bind.TEXT_MAX)
    Typed(text, "value", function(one) return one.kind == "text" end)
    U.Place(text, form, X, 66)
    U.Hint(text, "/cast [@mouseover,help] Renew; Renew")
    local highest = C.Check(ctx, form, "Always the highest rank", true, function(on)
        local one = Current()
        local rank = one and C_Spell and C_Spell.GetSpellSubtext and C_Spell.GetSpellSubtext(one.value)
        if rank == "" or (issecretvalue and issecretvalue(rank)) then rank = nil end
        Change({ rank = not on and rank or false })
    end, false, { plain = true })
    U.Place(highest, form, X + 476, 70, 220)

    Label("Key", 124)
    local capture = U.KeyCapture(form, X, 124, 260, function(key) Change({ key = key }) end, function() Refresh() end)
    local clear = U.Button(form, "Clear", X + 272, 124, 90, function() Change({ key = false }) end)

    local targeted = {}   -- controls a macro has no use for
    local function Targeted(control) targeted[#targeted + 1] = control return control end

    Targeted(Text(form, "Target", "controlLabel", 20, 174, 100, 1))
    local units = {}
    local third = math.floor((CW - 16) / 3)
    for i, unit in ipairs(Bind.UNITS) do
        local button = U.Button(form, CHOICES.units[unit], X + ((i - 1) % 3) * (third + 8), 168 + math.floor((i - 1) / 3) * 40, third, function()
            local one = Current()
            if not one then return end
            local list, found = {}, false
            for _, held in ipairs(one.targets or {}) do
                if held == unit then found = true else list[#list + 1] = held end
            end
            if not found then list[#list + 1] = unit end
            Change({ targets = list })
        end)
        units[unit] = Targeted(button)
    end
    Targeted(Text(form, "Tried in the order you pick them. None picked: the game's usual target.", "note", X, 250, CW, 1))

    local more = C.Disclosure(ctx, form, 260, "Conditions and sharing", false, function(on) advanced = on Refresh() end)
    U.Place(more, form, X, 278)
    local adv = C.Frame(ctx, "Frame", form)
    U.Place(adv, form, 0, 314, rw, 232)

    local function Choice(label, y, entries, field, targetOnly)
        local title = Text(adv, label, "controlLabel", 20, y + 6, 100, 1)
        local control = C.Segmented(ctx, adv, math.min(CW, 380), entries, "any", function(value)
            Change({ [field] = value ~= "any" and value or false })
        end)
        U.Place(control, adv, X, y)
        if targetOnly then Targeted(title) Targeted(control) end
        return control, title
    end
    local react = Choice("Only on", 0, CHOICES.react, "react", true)
    local life = Choice("Who is", 36, CHOICES.life, "life", true)
    local combat, combatLabel = Choice("Combat", 72, CHOICES.combat, "combat")
    local formLabel = Text(adv, "Form", "controlLabel", 20, 114, 100, 1)
    local stance = C.Dropdown(ctx, adv, 260, Forms, -1, function(value) Change({ form = value >= 0 and value or false }) end)
    U.Place(stance, adv, X, 108)
    local stealth = C.Check(ctx, adv, "Only while stealthed", false, function(on) Change({ stealth = on }) end, false, { plain = true })
    U.Place(stealth, adv, X + 276, 110, 220)

    Text(adv, "Used by", "controlLabel", 20, 150, 100, 1)
    local loads = C.Dropdown(ctx, adv, 260, {
        { label = "All my characters", value = "all" }, { label = "This class", value = "class" },
        { label = "This character", value = "character" }, { label = "This talent group", value = "spec" },
    }, "all", function(value)
        local me = Bind.Me()
        Change({ load = value ~= "all" and { [value] = me[value] } or false })
    end)
    U.Place(loads, adv, X, 148)
    local private = C.Check(ctx, adv, "Leave out when I share", false, function(on) Change({ private = on }) end, false, { plain = true })
    U.Place(private, adv, X + 276, 150, 220)

    Text(adv, "Group", "controlLabel", 20, 192, 100, 1)
    local group = C.Input(ctx, adv, 260, "")
    group:SetMaxLetters(30)
    Typed(group, "group", function() return true end)
    U.Place(group, adv, X, 188)
    U.Hint(group, "None")
    local groupOn = C.Check(ctx, adv, "Whole group on", true, function(on)
        local one = Current()
        if one then Bind.SetGroup(one.group, on) end
    end, true, { plain = true })
    U.Place(groupOn, adv, X + 276, 190, 220)

    local says = Text(form, "", "body", 20, 320, rw - 40, 2)
    local made = Text(form, "", "note", 20, 362, rw - 40, 2)
    local wrong = Text(form, "", "body", 20, 402, rw - 40, 4)
    wrong:SetTextColor(ctx:Color("warning"))

    local fy = HEIGHT - 72 - 48
    -- leaves the fields and the key capture, writing what was typed where it belongs
    local function Settle()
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
    local function Note(one)
        if E.problems[one.id] then return E.problems[one.id][1] end
        if one.off then return "Turned off" end
        if one.group and not Bind.GroupOn(one.group) then return one.group .. " is turned off" end
        if not Bind.Loads(one, Bind.Me()) then return "For another character, class or talent group" end
        if E.status == "waiting" then return "Applies when combat ends" end
        return E.Missing(one) or (one.group and (one.group .. " · ") or "") .. Compile.Summary(one)
    end

    local cond = { react = react, life = life, combat = combat, combatLabel = combatLabel, stance = stance, formLabel = formLabel, stealth = stealth, private = private, loads = loads, group = group, groupOn = groupOn, adv = adv, more = more }

    Refresh = function()
        if not w:IsVisible() then return end
        local list = Bind.List()
        local shown = 0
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
                row.note:SetText(Plain(Note(one)))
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
        frames:SetValue(Bind.Get("unitFrames"))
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
        clear:SetEnabled(one.key ~= nil)
        for _, control in ipairs(targeted) do control:SetShown(direct) end
        local order = {}
        for i, unit in ipairs(one.targets or {}) do order[unit] = i end
        for unit, button in pairs(units) do
            button:SetSelected(order[unit] ~= nil)
            button:SetLabel(order[unit] and (order[unit] .. ". " .. CHOICES.units[unit]) or CHOICES.units[unit])
        end
        cond.react:SetValue(one.react or "any")
        cond.life:SetValue(one.life or "any")
        cond.combat:SetValue(one.combat or "any")
        cond.combat:SetShown(direct) cond.combatLabel:SetShown(direct)
        cond.stance:SetShown(direct) cond.formLabel:SetShown(direct) cond.stealth:SetShown(direct)
        cond.stance:SetValue(one.form or -1)
        cond.stealth:SetValue(one.stealth == true)
        cond.private:SetValue(one.private == true)
        cond.loads:SetValue(one.load and (one.load.spec and "spec" or one.load.character and "character" or "class") or "all")
        if not cond.group:HasFocus() then cond.group:SetText(one.group or "") end
        on:SetValue(not one.off)
        cond.groupOn:SetShown(one.group ~= nil)
        cond.groupOn:SetValue(one.group == nil or Bind.GroupOn(one.group))
        -- the conditions, or what they add up to
        cond.more:SetExpanded(advanced)
        cond.adv:SetShown(advanced)
        says:SetShown(not advanced)
        made:SetShown(not advanced)
        wrong:ClearAllPoints()
        wrong:SetPoint("TOPLEFT", 20, -(advanced and 552 or 402))
        wrong:SetMaxLines(advanced and 2 or 4)

        says:SetText(Plain(Compile.Describe(one, E.Names)))
        local entry = one.key and E.keys[one.key]
        made:SetText(entry and entry.macrotext and ("On this key: " .. Plain(entry.macrotext)) or "")
        local issues = { E.Missing(one) }
        for _, problem in ipairs(E.problems[one.id] or {}) do issues[#issues + 1] = problem end
        local native = one.key and GetBindingAction and GetBindingAction(one.key)
        if native and native ~= "" and not native:find("^CLICK TwichUIBindKey") and not one.off then
            issues[#issues + 1] = ("Takes this key from the game's %s while it applies."):format(_G["BINDING_NAME_" .. native] or native)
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
