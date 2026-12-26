-- A read-only view of the existing binding engine and native key registry.
local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U, Bind, E = S.Components, R.Bindings, R.BindingEngine
if not (Bind and E) then return end

local ROWS = {
    { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "=", "BACKSPACE" },
    { "TAB", "Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P", "[", "]" },
    { "CAPSLOCK", "A", "S", "D", "F", "G", "H", "J", "K", "L", ";", "'", "ENTER" },
    { "Z", "X", "C", "V", "B", "N", "M", ",", ".", "/", "SPACE" },
    { "F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9", "F10", "F11", "F12" },
}
local MOUSE = { "BUTTON1", "BUTTON2", "BUTTON3", "BUTTON4", "BUTTON5", "MOUSEWHEELUP", "MOUSEWHEELDOWN" }
local LABEL = { BACKSPACE = "Back", CAPSLOCK = "Caps", ENTER = "Enter", TAB = "Tab", SPACE = "Space",
    BUTTON1 = "M1", BUTTON2 = "M2", BUTTON3 = "M3", BUTTON4 = "M4", BUTTON5 = "M5",
    MOUSEWHEELUP = "Wheel up", MOUSEWHEELDOWN = "Wheel dn" }
local MODIFIERS = {
    { value = "", label = "Base" }, { value = "CTRL-", label = "Ctrl" }, { value = "ALT-", label = "Alt" },
    { value = "SHIFT-", label = "Shift" }, { value = "ALT-CTRL-", label = "Ctrl + Alt" },
    { value = "ALT-SHIFT-", label = "Alt + Shift" }, { value = "CTRL-SHIFT-", label = "Ctrl + Shift" },
    { value = "ALT-CTRL-SHIFT-", label = "Ctrl + Alt + Shift" },
}
local function Text(v) return (tostring(v):gsub("|", "||")) end

local function Native(key, effective)
    if not GetBindingAction then return nil end
    local ok, value
    if effective then ok, value = pcall(GetBindingAction, key, true)
    else ok, value = pcall(GetBindingAction, key) end
    if ok and type(value) == "string" and not (issecretvalue and issecretvalue(value)) then return value end
end
S.ReadBindingCommand = Native

local function IsCompeting(reason)
    return reason:find("^Never happens") or reason:find("^Too much")
end

function S.BindingRowState(one)
    if one.off then return "disabled" end
    if not one.key then return "neutral" end
    for _, reason in ipairs(E.problems[one.id] or {}) do
        if IsCompeting(reason) then return "conflict" end
    end
    local entry = E.keys[one.key]
    if entry then
        for _, id in ipairs(entry.ids) do
            if id == one.id then
                local native = Native(one.key)
                return (native and native ~= "" or E.theirs[one.key]) and "override" or "twichui"
            end
        end
    end
    return "disabled"
end

-- Separate an existing native override from competing active claims. Only
-- compiler-proven problems are called conflicts among TwichUI's own rows.
local function Snapshot(key, list, info)
    if not key then return "disabled", "This key is reserved or unsupported." end
    if S.reviewPrivacy then
        local fixture = info[key]
        return fixture and fixture.state or "neutral", fixture and fixture.note or "Review fixture · no binding", fixture and fixture.id
    end
    local native, effective = Native(key, false), Native(key, true)
    local entry, first, competing, notes = E.keys[key], nil, false, {}
    local active = {}
    if entry then for _, id in ipairs(entry.ids) do active[id] = true end end
    for _, one in ipairs(list) do
        if one.key == key then
            if not first or not active[first] and active[one.id] then first = one.id end
            if active[one.id] then
                notes[#notes + 1] = (E.Names(one) or one.name or one.kind) .. " · " .. R.BindingCompiler.Summary(one)
            end
            for _, reason in ipairs(E.problems[one.id] or {}) do
                if IsCompeting(reason) then competing = true end
            end
        end
    end
    local game = native and native ~= "" and not native:find("^CLICK TwichUIBindKey")
    local mirror = effective and effective:find("^CLICK TwichUIActionBar")
    local other = not mirror and effective and effective ~= "" and effective ~= native
        and not effective:find("^CLICK TwichUIBindKey") and not effective:find("^CLICK TwichUIRadial")
    if info[key] then
        local row = info[key]
        if row.uses[1] then notes[#notes + 1] = "Configured · " .. table.concat(row.uses, ", then ") end
        for _, note in ipairs(row.notes) do notes[#notes + 1] = note end
    end
    if game then notes[#notes + 1] = "Native · " .. E.ActionWords(native) .. " (" .. native .. ")" end
    if other then notes[#notes + 1] = "Effective · " .. E.ActionWords(effective) .. " (" .. effective .. ")" end
    if entry then notes[#notes + 1] = "Active TwichUI command" end
    if mirror then notes[#notes + 1] = "Active action bar slot · follows the native binding" end
    if first and not entry then notes[#notes + 1] = "TwichUI binding inactive in the current scope" end
    local state = competing or (entry and other)
    if state then state = "conflict"
    elseif entry then state = (game or E.theirs[key]) and "override" or "twichui"
    elseif first then state = "disabled"
    elseif effective and effective:find("^CLICK TwichUIRadial") then state = "twichui"; notes[#notes + 1] = "Radial menu"
    elseif game or other or mirror then state = "game"
    else state = native == "" and effective == "" and "neutral" or "disabled" end
    if #notes == 0 then notes[1] = state == "neutral" and "No binding in the current registry." or "Native binding status unavailable." end
    return state, table.concat(notes, "\n"), first
end

function S.BindingMap(parent, ctx, width, selectBinding)
    local map = C.Frame(ctx, "Frame", parent)
    local inner, x, y = width - 32, 16, 72
    local modifier, chosen, raw, caps, lookup = "", nil, {}, {}, {}
    local list, indexed = {}, {}
    local review
    local Paint
    U.Text(map, "Keyboard and mouse", "sectionTitle", x, 12, inner)
    local modifiers = C.Dropdown(ctx, map, math.min(186, inner / 2), MODIFIERS, "", function(value)
        modifier, chosen = value, nil
        Paint()
    end)
    U.Place(modifiers, map, x, 39)
    local stamp
    local inspect = C.KeyCapture(ctx, map, 226, {
        read = Bind.Pressed,
        blocked = function() return S.reviewPrivacy or InCombatLockdown() end,
        set = function(key)
            for i = #MODIFIERS, 2, -1 do
                local prefix = MODIFIERS[i].value
                if key:sub(1, #prefix) == prefix then modifier = prefix; break end
            end
            if not key:match("^ALT%-") and not key:match("^CTRL%-") and not key:match("^SHIFT%-") then modifier = "" end
            modifiers:SetValue(modifier)
            chosen = { raw = key }
            Paint()
        end,
    })
    inspect:SetKey("Find a key by pressing it")
    U.Place(inspect, map, x + inner - 226, 2)
    U.Text(map, "Keyboard identifiers · select a modifier layer", "supporting", x + math.min(200, inner / 2 + 10), 46, inner - math.min(200, inner / 2 + 10))
    local function Add(base, left, top, wide)
        local cap = C.Keycap(ctx, map, wide, 28, function(self) chosen = self; Paint() end)
        cap.base = base
        caps[#caps + 1], raw[base] = cap, true
        U.Place(cap, map, left, top)
    end
    for _, row in ipairs(ROWS) do
        local units = #row
        local last = row[#row]
        if LABEL[last] then units = units + 1 end
        local unit = math.min(47, math.floor((inner - (#row - 1) * 4) / units))
        local at = x
        for _, key in ipairs(row) do
            local wide = key == last and LABEL[last] and unit * 2 or unit
            Add(key, at, y, wide)
            at = at + wide + 4
        end
        y = y + 32
    end
    local mouse = C.Art(ctx, map, "Settings/input/mouse_silhouette")
    U.Place(mouse, map, x + 6, y + 3, 20, 38)
    local unit = math.floor((inner - 38 - 24) / #MOUSE)
    for i, key in ipairs(MOUSE) do Add(key, x + 38 + (i - 1) * (unit + 4), y + 4, unit) end
    y = y + 48
    local title = U.Text(map, "", "controlLabel", x, y, inner - 116)
    local details = U.Text(map, "", "supporting", x, y + 29, inner)
    details:SetMaxLines(5)
    local edit = U.Button(map, "Edit binding", x + inner - 112, y - 3, 112, function()
        if chosen and chosen.binding then selectBinding(chosen.binding) end
    end)
    local fallbackY = y + 132
    local other = C.Dropdown(ctx, map, inner, function() return lookup end, nil, function(key)
        chosen = { raw = key, full = true }
        Paint()
    end, { searchable = true, placeholder = "Other assigned keys, combinations and numpad", maxRows = 8 })
    U.Place(other, map, x, fallbackY)
    U.Text(map, "Mouse keys over third-party unit frames may be handled by that frame owner.", "supporting", x, fallbackY + 40, inner)
    local stateTitle = { neutral = "Available", game = "Game binding", twichui = "TwichUI binding",
        override = "Intentional override", conflict = "Competing binding", disabled = "Inactive or unavailable" }
    Paint = function()
        for _, cap in ipairs(caps) do
            local key = Bind.Key(modifier .. cap.base)
            local state, note, binding = Snapshot(key, list, indexed)
            cap.binding, cap.summary = binding, note
            cap:SetKeycap(LABEL[cap.base] or cap.base, state, Text(note))
            cap:SetSelected(cap == chosen)
        end
        if chosen then
            local key = chosen.raw or Bind.Key(modifier .. chosen.base)
            local state, note, binding = Snapshot(key, list, indexed)
            chosen.binding = binding
            title:SetText(Text((key or chosen.base) .. " · " .. stateTitle[state]))
            details:SetText(Text(note))
        else
            title:SetText("Choose a key to see its owner")
            details:SetText("Available · Game · TwichUI · Override · Conflict · Inactive")
        end
        edit:SetEnabled(chosen ~= nil and chosen.binding ~= nil)
    end
    function map:Refresh(bindings)
        local current = Bind.Stamp()
        if stamp ~= current then stamp = current; inspect.Cancel() end
        inspect:SetEnabled(not S.reviewPrivacy)
        list, indexed = bindings, {}
        for _, row in ipairs(S.reviewPrivacy and {} or E.Map()) do indexed[row.key] = row end
        if review and S.reviewPrivacy then indexed = review end
        local found = {}
        local function AddOther(key)
            if type(key) ~= "string" or #key > 40 or (issecretvalue and issecretvalue(key)) then return end
            local base = key:gsub("^ALT%-", ""):gsub("^CTRL%-", ""):gsub("^SHIFT%-", "")
            if not raw[base] or key:find("META%-") then found[key] = true end
        end
        for _, one in ipairs(list) do AddOther(one.key) end
        if not S.reviewPrivacy and GetNumBindings and GetBinding then
            for i = 1, GetNumBindings() do
                local _, _, key1, key2 = GetBinding(i)
                AddOther(key1); AddOther(key2)
            end
        end
        lookup = {}
        for key in pairs(found) do lookup[#lookup + 1] = { value = key, label = Text(key) } end
        table.sort(lookup, function(a, b) return a.value < b.value end)
        other:Refresh()
        Paint()
    end
    function map:Review(mods, fixture, key)
        if not S.reviewPrivacy or not R.TestLab then return false end
        review, modifier, chosen = fixture, mods or "", key and { raw = key }
        modifiers:SetValue(modifier)
        return true
    end
    return map
end
