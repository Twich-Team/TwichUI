-- Settings Center: Radial menu. The ring as it will look on the left (click a place to fill it), the chosen place on the
-- right. radial/Radial.lua owns what is saved and the secure parts. The Design Studio has no ring or slice art: the
-- places are its item sockets.

local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U = S.Components
local M = R.Radial
if not M then return end

local KINDS = { { value = "spell", label = "Spell" }, { value = "item", label = "Item" }, { value = "macro", label = "My macro" } }
local SAYS = { off = "The radial menu is off.", empty = "Add something to a place to use it.",
    ["no key"] = "Give it a key to use it.", ready = "Hold the key in game to open it.",
    waiting = "Saved. It applies when combat ends.", taken = "One of your key bindings has this key, so the menu waits." }

local function Macros()
    local out = {}
    if not (GetNumMacros and GetMacroInfo) then return out end
    local account, character = GetNumMacros()
    local first = (MAX_ACCOUNT_MACROS or 120) + 1
    for i = 1, account or 0 do local name = GetMacroInfo(i) if name then out[#out + 1] = { label = name, value = name } end end
    for i = first, first + (character or 0) - 1 do
        local name = GetMacroInfo(i)
        if name then out[#out + 1] = { label = name, value = name } end
    end
    return out
end

S.Register("radial", function(w)
    w.hasWorkspace = true
    local ctx, width = w.ctx, w.width
    local selected, chosenKind = 1, nil
    local Refresh

    local use = C.Check(ctx, w, "Use the radial menu", false, function(on) M.SetOn(on) end, true, { plain = true })
    U.Place(use, w, 0, 0)
    U.Text(w, "Key", "controlLabel", 280, 8, 40)
    local capture = U.KeyCapture(w, 328, 0, 260, function(key) M.SetKey(key) end, function() Refresh() end)
    local clear = U.Button(w, "Clear", 600, 0, 90, function() M.SetKey(nil) end)
    local status = U.Text(w, "", "note", 0, 46, width)

    local left = U.Panel(w, 0, 72, 440, 440)
    local places = {}
    for i = 1, M.SLOTS do
        local dx, dy = M.Point(i, M.SLOTS, 150)
        local socket = C.Socket(ctx, left, 56, nil)
        socket:SetPoint("CENTER", left, "CENTER", dx, dy)
        socket:HookScript("OnClick", function() selected, chosenKind = i, nil Refresh() end)
        local icon = C.Icon(ctx, socket, 40, nil)
        icon:SetPoint("CENTER")
        icon:SetFrameLevel(socket:GetFrameLevel() + 4)
        socket.shown = icon
        places[i] = socket
    end
    local middle = U.Text(left, "", "body", 130, 200, 180)
    middle:SetJustifyH("CENTER")

    local right = U.Panel(w, 454, 72, width - 454, 440)
    local heading = U.Text(right, "", "sectionTitle", 20, 16, width - 494)
    local function Current() return M.Get().slots[selected] end
    local kind = C.Segmented(ctx, right, 360, KINDS, "spell", function(value)
        chosenKind = value
        if Current() and Current().kind ~= value then M.SetSlot(selected, nil) else Refresh() end
    end)
    U.Place(kind, right, 20, 52)
    local pickers = {}
    for _, k in ipairs({ "spell", "item" }) do
        local picker = C.EntitySelector(right, { kinds = { k }, width = 460, ctx = ctx, onSelect = function(entity)
            M.SetSlot(selected, { kind = k, value = entity.id, name = not entity.loading and entity.name or nil })
        end })
        U.Place(picker, right, 20, 100)
        pickers[k] = picker
    end
    local macro = C.Dropdown(ctx, right, 360, Macros, nil, function(value) M.SetSlot(selected, { kind = "macro", value = value }) end,
        { searchable = true, maxRows = 8, placeholder = "Choose one of your macros", emptyLabel = "You have no macros" })
    U.Place(macro, right, 20, 106)
    local remove = U.Button(right, "Remove from this place", 20, 176, 220, function() M.SetSlot(selected, nil) end)
    U.Text(right, "Places you leave empty are skipped, and the rest spread evenly around the ring. Let go in the middle to use nothing.",
        "note", 20, 226, width - 494)

    Refresh = function()
        if not w:IsVisible() then return end
        local data = M.Get()
        use:SetValue(data.on)
        capture:SetKey(data.key)
        clear:SetEnabled(data.key ~= nil)
        local native = M.status == "ready" and GetBindingAction and GetBindingAction(data.key)
        if native and native:find("^CLICK TwichUI") then native = nil end
        status:SetText((SAYS[M.status] or "") .. (native and native ~= ""
            and (" It takes this key from the game's %s while the menu is on."):format(_G["BINDING_NAME_" .. native] or native) or ""))
        for i, socket in ipairs(places) do
            local entry = data.slots[i]
            socket:SetState(i == selected and "selected" or "empty")
            socket.shown:SetShown(entry ~= nil)
            if entry then socket.shown:SetIcon(M.Icon(entry)) end
        end
        local entry = data.slots[selected]
        heading:SetText("Place " .. selected)
        middle:SetText(entry and (entry.kind == "macro" and entry.value or M.Name(entry) or "") or "Empty")
        local k = entry and entry.kind or chosenKind or "spell"
        kind:SetValue(k)
        for name, picker in pairs(pickers) do
            picker:SetShown(k == name)
            local value = entry and entry.kind == name and entry.value or nil
            if picker.twichHeld ~= value or picker.twichSlot ~= selected then
                picker.twichHeld, picker.twichSlot = value, selected
                picker:SetValue(value and { kind = name, id = value } or nil)
            end
        end
        macro:SetShown(k == "macro")
        macro:SetValue(entry and entry.kind == "macro" and entry.value or nil)
        remove:SetEnabled(entry ~= nil)
    end

    U.OnRefresh(w, function() Refresh() end)
    M.OnChange(function() Refresh() end)
    w:HookScript("OnShow", function() Refresh() end)
    Refresh()
end)
