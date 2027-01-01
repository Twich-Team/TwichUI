-- A read-only view of the existing binding engine and native key registry.
local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U, Bind, E = S.Components, R.Bindings, R.BindingEngine
if not (Bind and E) then return end

-- Physical widths in key units. A false key is a landmark; a blank label is a gap.
local ROWS = {
    { { false, 1, "Esc" }, { false, .5 }, "F1", "F2", "F3", "F4", { false, .5 },
        "F5", "F6", "F7", "F8", { false, .5 }, "F9", "F10", "F11", "F12" },
    { "`", "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "=", { "BACKSPACE", 2, "Backspace" } },
    { { "TAB", 1.5, "Tab" }, "Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P", "[", "]", { "\\", 1.5 } },
    { { "CAPSLOCK", 1.75, "Caps Lock" }, "A", "S", "D", "F", "G", "H", "J", "K", "L", ";", "'", { "ENTER", 2.25, "Enter" } },
    { { false, 2.25, "Shift" }, "Z", "X", "C", "V", "B", "N", "M", ",", ".", "/", { false, 2.75, "Shift" } },
    { { false, 1.5, "Ctrl" }, { false, 1.25, "Meta" }, { false, 1.25, "Alt" }, { "SPACE", 6, "Space" },
        { false, 1.25, "Alt" }, { false, 1.25, "Meta" }, { false, 1.25, "Menu" }, { false, 1.25, "Ctrl" } },
}
local MOUSE = {
    { "BUTTON1", "M1", "Left mouse button" }, { "BUTTON2", "M2", "Right mouse button" },
    { "BUTTON3", "M3", "Middle mouse button" }, { "BUTTON4", "M4", "Mouse button 4" },
    { "BUTTON5", "M5", "Mouse button 5" }, { "MOUSEWHEELUP", "Wheel up", "Scroll wheel up" },
    { "MOUSEWHEELDOWN", "Wheel down", "Scroll wheel down" },
}
local MODIFIERS = {
    { value = "", label = "No modifiers" }, { value = "CTRL-", label = "Ctrl" }, { value = "ALT-", label = "Alt" },
    { value = "SHIFT-", label = "Shift" }, { value = "ALT-CTRL-", label = "Ctrl + Alt" },
    { value = "ALT-SHIFT-", label = "Alt + Shift" }, { value = "CTRL-SHIFT-", label = "Ctrl + Shift" },
    { value = "ALT-CTRL-SHIFT-", label = "Ctrl + Alt + Shift" },
}
local MOD_LABEL = { CTRL = "Ctrl", ALT = "Alt", SHIFT = "Shift", META = "Meta" }
local KEY_LABEL = {}
for _, row in ipairs(ROWS) do
    for _, item in ipairs(row) do
        if type(item) == "table" and item[1] then KEY_LABEL[item[1]] = item[3] end
    end
end
for _, item in ipairs(MOUSE) do KEY_LABEL[item[1]] = item[2] end

local STATES = {
    { "neutral", "Available", "No assignment in the current binding registry." },
    { "game", "Game binding", "An action from the game or another active binding provider." },
    { "twichui", "TwichUI binding", "An active TwichUI action." },
    { "override", "Intentional override", "TwichUI takes priority over an underlying command." },
    { "conflict", "Conflict", "The compiler found competing conditions, or another command currently takes priority." },
    { "disabled", "Inactive / unavailable", "A disabled or out-of-scope assignment, a reserved key, or unavailable native status." },
}
local STATE_LABEL = {}
for _, state in ipairs(STATES) do STATE_LABEL[state[1]] = state[2] end
S.BindingStateLabel = STATE_LABEL

local function Text(value) return (tostring(value):gsub("|", "||")) end
local function Split(key)
    local mods = {}
    while true do
        local mod, rest = key:match("^(%u+)%-(.+)$")
        if not MOD_LABEL[mod] then return mods, key end
        mods[mod], key = true, rest
    end
end

function S.BindingKeyText(key)
    if not key then return "No key" end
    local mods, base = Split(key)
    local words = {}
    for _, mod in ipairs({ "CTRL", "ALT", "SHIFT", "META" }) do
        if mods[mod] then words[#words + 1] = MOD_LABEL[mod] end
    end
    words[#words + 1] = KEY_LABEL[base] or base
    return table.concat(words, "+")
end

local function Native(key, effective)
    if not GetBindingAction then return nil end
    local ok, value
    if effective then ok, value = pcall(GetBindingAction, key, true)
    else ok, value = pcall(GetBindingAction, key) end
    if ok and not (issecretvalue and issecretvalue(value)) and type(value) == "string" then return value end
end
S.ReadBindingCommand = Native

local function ActionLabel(one)
    if one.kind == "macro" then return one.value or "Macro" end
    if one.kind == "text" then return one.name or "Macro text" end
    return R.BindingCompiler.Name(one, E.Names) or one.name or one.kind or "Binding"
end

local function IsCompeting(reason)
    return reason:find("^Never happens") or reason:find("^Too much")
end

-- Resolve ownership once per key. The editor, list and map use the same live verdict.
function S.BindingKeyStates(list)
    local rows, cache = {}, {}
    for _, one in ipairs(list) do
        if one.key then
            if not rows[one.key] then rows[one.key] = {} end
            table.insert(rows[one.key], one)
        end
    end
    return function(key)
        if not key then return { state = "disabled", note = "Reserved key. Use a modifier layer to inspect combinations." } end
        if cache[key] then return cache[key] end

        local native, effective = Native(key), Native(key, true)
        local entry, theirs = E.keys[key], E.theirs[key]
        local game = native and native ~= "" and not native:find("^CLICK TwichUIBindKey")
        local mirror = effective and effective:find("^CLICK TwichUIActionBar")
        local radial = effective and effective:find("^CLICK TwichUIRadial")
        local other = effective and effective ~= "" and effective ~= native and not mirror and not radial
            and not effective:find("^CLICK TwichUIBindKey")
        local bindings, active, claims, problems, competing = rows[key] or {}, {}, {}, {}, {}
        if entry then
            for order, id in ipairs(entry.ids) do active[id] = order end
        end
        local blocked, blamed = {}, {}   -- the bindings that compete, and the compiler's lines about them
        for _, one in ipairs(bindings) do
            if active[one.id] then
                claims[active[one.id]] = ActionLabel(one)
            end
            for _, reason in ipairs(E.problems[one.id] or {}) do
                local line = ActionLabel(one) .. ": " .. reason
                problems[#problems + 1], blamed[line] = line, true
                if IsCompeting(reason) then
                    if not competing[one.id] then blocked[#blocked + 1] = ActionLabel(one) end
                    competing[one.id] = true
                end
            end
        end

        local state, owner
        if next(competing) or (entry and other) then state, owner = "conflict", other and E.ActionWords(effective) or "TwichUI"
        elseif entry then state, owner = (game or theirs) and "override" or "twichui", "TwichUI"
        elseif bindings[1] then state, owner = "disabled", other and E.ActionWords(effective) or game and "Game"
        elseif radial then state, owner = "twichui", "TwichUI radial menu"
        elseif game or other or mirror then state, owner = "game", other and E.ActionWords(effective) or "Game"
        else state = native == "" and effective == "" and Bind.Key(key) and "neutral" or "disabled" end

        if game then problems[#problems + 1] = "Native command · " .. E.ActionWords(native) end
        if other then problems[#problems + 1] = "Effective command · " .. E.ActionWords(effective) end
        if theirs then problems[#problems + 1] = "Also used by " .. theirs end
        if mirror then problems[#problems + 1] = "The TwichUI action bar follows the native binding." end
        if bindings[1] and not entry and not next(competing) then
            problems[#problems + 1] = "TwichUI assignment inactive in the current scope."
        end
        local binding = entry and entry.ids[1] or bindings[1] and bindings[1].id
        local claimed = #claims > 0 and table.concat(claims, ", then ")
        if other and claimed then
            table.insert(problems, 1, "TwichUI assignment · " .. claimed)
        end
        local action = other and E.ActionWords(effective) or claimed or radial and "Radial menu" or game and E.ActionWords(native)
            or bindings[1] and ActionLabel(bindings[1])
        local note = #problems > 0 and table.concat(problems, "\n")
            or state == "neutral" and "No binding in the current registry."
            or state == "disabled" and (not Bind.Key(key) and "Reserved for the game. Inspect modified mouse clicks on another layer."
                or "Native binding status unavailable.")
        -- what is true of the key itself, for an editor that already lists the binding's own problems
        local shared = {}
        for _, line in ipairs(problems) do if not blamed[line] then shared[#shared + 1] = line end end
        local verdict = { shared = shared, blocked = blocked, state = state, action = action, owner = owner, note = note, binding = binding, active = active, competing = competing }
        cache[key] = verdict
        return verdict
    end
end

function S.BindingRowState(one, inspect)
    if one.off then return "disabled" end
    if not one.key then return "neutral" end
    local key = (inspect or S.BindingKeyStates({ one }))(one.key)
    if key.competing[one.id] or key.active[one.id] then return key.state end
    return "disabled"
end

function S.BindingMap(parent, ctx, width, selectBinding)
    local map = C.Frame(ctx, "Frame", parent)
    local inner, x, y = width - 32, 16, 76
    local modifier, chosen, caps, shownKeys, lookup = "", nil, {}, {}, {}
    local inspectKey, extra, review, stamp
    local Paint
    U.Section(map, "Keyboard and mouse", x, 12, inner - 232)
    local modifiers = C.Dropdown(ctx, map, 186, MODIFIERS, "", function(value)
        modifier, chosen = value, nil
        Paint()
    end)
    U.Place(modifiers, map, x, 39)
    U.Text(map, "Modifier layer", "supporting", x + 196, 46, inner - 196)
    local inspect = C.KeyCapture(ctx, map, 224, {
        read = Bind.Pressed,
        blocked = function() return S.reviewPrivacy or InCombatLockdown() end,
        set = function(key)
            local mods = Split(key)
            local prefix = Bind.Key((mods.ALT and "ALT-" or "") .. (mods.CTRL and "CTRL-" or "")
                .. (mods.SHIFT and "SHIFT-" or "") .. "F")
            modifier = prefix:sub(1, -2)
            modifiers:SetValue(modifier)
            chosen = key
            Paint()
        end,
    })
    inspect:SetKey("Find a key by pressing it")
    U.Place(inspect, map, x + inner - 224, 7)

    local function CurrentKey(base) return Bind.Key(modifier .. base) or base end
    local function Add(base, label, left, top, wide, tall, description)
        local click
        if base then click = function() chosen = CurrentKey(base); Paint() end end
        local cap = C.Keycap(ctx, map, wide, tall, click)
        U.Place(cap, map, left, top)
        if base then
            caps[#caps + 1] = { control = cap, base = base, label = label, description = description }
            shownKeys[base] = true
        else
            cap:SetKeycap(label, "disabled", "Orientation key. Select a layer to inspect key combinations.")
            cap:EnableMouse(true)
            R.Interact.Tip(cap, label, function() return cap.description end)
        end
    end
    local gap, unit = 4, inner / 15
    local tall = math.min(31, math.max(21, math.floor(unit * .76)))
    for index, row in ipairs(ROWS) do
        local left = x
        for _, item in ipairs(row) do
            local base, units, label = item, 1, item
            if type(item) == "table" then base, units, label = item[1], item[2], item[3] or item[1] end
            if label then Add(base, label, left, y, units * unit - gap, tall) end
            left = left + units * unit
        end
        y = y + tall + (index == 1 and 9 or gap)
    end

    local mouse = C.Art(ctx, map, "Settings/input/mouse_silhouette")
    U.Place(mouse, map, x + 5, y + 6, 37, 74)
    U.Text(map, "Mouse and wheel", "controlLabel", x + 55, y + 11, inner - 55)
    local mouseUnit = (inner - 55) / 9
    local left = x + 55
    for i, key in ipairs(MOUSE) do
        local wide = mouseUnit * (i <= 5 and 1 or 2)
        Add(key[1], key[2], left, y + 36, wide - gap, tall, key[3])
        left = left + wide
    end
    y = y + 85

    local legendWidth = inner / 3
    for i, state in ipairs(STATES) do
        local left, top = x + ((i - 1) % 3) * legendWidth, y + math.floor((i - 1) / 3) * 24
        local swatch = C.Keycap(ctx, map, 23, 18)
        U.Place(swatch, map, left, top)
        swatch:SetKeycap("", state[1], state[3])
        local hover = C.Frame(ctx, "Frame", map)
        U.Place(hover, map, left, top, legendWidth - 4, 21)
        U.Text(hover, state[2], "supporting", 30, 0, legendWidth - 34):SetMaxLines(1)
        hover:EnableMouse(true)
        R.Interact.Tip(hover, state[2], state[3])
    end
    y = y + 57

    local selection = U.Panel(map, x, y, inner, 126)
    local title = U.Text(selection, "", "sectionTitle", 12, 8, inner - 145)
    title:SetMaxLines(1)
    local warning = C.StatusIcon(ctx, selection, "warning", 15)
    U.Place(warning, selection, 12, 39)
    local owner = U.Text(selection, "", "controlLabel", 12, 37, inner - 24)
    owner:SetMaxLines(1)
    local action = U.Text(selection, "", "body", 12, 61, inner - 24)
    action:SetMaxLines(1)
    local details = U.Text(selection, "", "supporting", 12, 84, inner - 24)
    details:SetMaxLines(2)
    local picked
    selection:EnableMouse(true)
    R.Interact.Tip(selection, nil, function()
        if picked then
            return Text(table.concat({ title:GetText(), owner:GetText(), picked.action or "", picked.note or "" }, "\n"))
        end
    end)
    local edit = U.Button(selection, "Edit binding", inner - 124, 8, 112, function()
        if picked and picked.binding then selectBinding(picked.binding) end
    end)
    local other = C.Dropdown(ctx, map, inner, function() return lookup end, nil, function(key)
        chosen = key
        Paint()
    end, { searchable = true, emptyLabel = "Inspect other assigned keys", placeholder = "Search keys", maxRows = 8 })
    U.Place(other, map, x, y + 138)
    U.Text(map, "Mouse keys over third-party unit frames may be handled by that frame owner.", "supporting", x, y + 176, inner)

    local function Inspect(key)
        if S.reviewPrivacy then
            return review and review[key] or { state = Bind.Key(key) and "neutral" or "disabled", note = "Review fixture · no assignment." }
        end
        return inspectKey(key)
    end
    Paint = function()
        for _, cap in ipairs(caps) do
            local key = CurrentKey(cap.base)
            local view = Inspect(key)
            local description = { S.BindingKeyText(key), cap.description, view.action, view.note }
            local words = { description[1] }
            for i = 2, 4 do if description[i] then words[#words + 1] = description[i] end end
            cap.control:SetKeycap(cap.label, view.state, Text(table.concat(words, "\n")))
            cap.control:SetSelected(key == chosen)
        end
        picked = chosen and Inspect(chosen)
        local warn = picked and (picked.state == "conflict" or picked.state == "override")
        warning:SetShown(warn == true)
        U.Place(owner, selection, warn and 34 or 12, 37, inner - (warn and 46 or 24))
        owner:SetTextColor(ctx:Color(warn and "warning" or "bodyText"))
        title:SetText(chosen and Text(S.BindingKeyText(chosen)) or "Inspect a key")
        owner:SetText(picked and Text(STATE_LABEL[picked.state] .. (picked.owner and (" · Owner: " .. picked.owner) or "")) or "")
        action:SetText(picked and Text(picked.action and ("Action: " .. picked.action) or "No assigned action") or "")
        local notes = picked and picked.note
        if picked and extra[chosen] and extra[chosen].notes[1] then
            notes = (notes and notes .. "\n" or "") .. table.concat(extra[chosen].notes, "\n")
        end
        details:SetText(Text(notes or (chosen and "" or "Select a keycap or find a key by pressing it.")))
        edit:SetEnabled(picked ~= nil and picked.binding ~= nil)
        R.Interact.RefreshTip(selection)
    end
    function map:Refresh(bindings, states)
        local current = Bind.Stamp()
        if stamp ~= current then stamp = current; inspect.Cancel() end
        inspect:SetEnabled(not S.reviewPrivacy)
        inspectKey, extra = states, {}
        if not S.reviewPrivacy then for _, row in ipairs(E.Map()) do extra[row.key] = row end end
        local found = {}
        local function AddOther(key)
            if (issecretvalue and issecretvalue(key)) or type(key) ~= "string" or #key > 40 then return end
            local mods, base = Split(key)
            if not shownKeys[base] or mods.META then found[key] = true end
        end
        for _, one in ipairs(bindings) do AddOther(one.key) end
        if not S.reviewPrivacy and GetNumBindings and GetBinding then
            for i = 1, GetNumBindings() do
                local _, _, key1, key2 = GetBinding(i)
                AddOther(key1); AddOther(key2)
            end
            for key in pairs(extra) do AddOther(key) end
        end
        lookup = {}
        for key in pairs(found) do lookup[#lookup + 1] = { value = key, label = Text(S.BindingKeyText(key)) } end
        table.sort(lookup, function(a, b) return a.label < b.label end)
        other:Refresh()
        Paint()
    end
    function map:ReviewDetails()
        if not S.reviewPrivacy then return end
        return { layer = modifier, selected = chosen, state = picked and picked.state, action = picked and picked.action,
            edit = edit:IsEnabled(), legend = #STATES }
    end
    function map:Review(mods, fixture, key)
        if not S.reviewPrivacy or not R.TestLab then return false end
        review, modifier, chosen = fixture, mods or "", key
        modifiers:SetValue(modifier)
        return true
    end
    return map
end
