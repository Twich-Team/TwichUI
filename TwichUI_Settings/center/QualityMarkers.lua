-- Marker workspaces: the cycle as a row of real marker tiles (drag, arrows, include/skip), the keys that
-- press it, and a picture of the marker bar. Every change goes through Markers.lua, Keys.lua and Bar.lua;
-- nothing here places or removes a marker in the game.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U = S.Components
local H = U.Quality
local REMOVE_ICON = [[Interface\Buttons\UI-GroupLoot-Pass-Up]]

local function InCombat() return InCombatLockdown and InCombatLockdown() end

-- The order strip and the next-press line follow changes made anywhere, while one of these routes is open.
local watching
local function Watch()
    if watching then return end
    watching = true
    local function Redraw()
        local key = S.Selected()
        if S.IsShown() and key and key:find("^markers") then S.Refresh() end
    end
    R.Markers.OnChange(Redraw)
    if R.MarkerKeys then R.MarkerKeys.OnState(Redraw) end
    if R.MarkerBar then R.MarkerBar.OnState(Redraw) end
end

-- Combat decides what can be rebound or moved; repaint when it starts or ends, only while shown.
local function CombatRepaint(w)
    local events = CreateFrame("Frame", nil, w)
    events:SetScript("OnEvent", function() w:Refresh() end)
    events:SetScript("OnShow", function(self)
        self:RegisterEvent("PLAYER_REGEN_DISABLED"); self:RegisterEvent("PLAYER_REGEN_ENABLED")
    end)
    events:SetScript("OnHide", function(self) self:UnregisterAllEvents() end)
    if events:IsVisible() then events:GetScript("OnShow")(events) end
end

local function OrderStrip(w, parent, kind, x, y, width)
    local M = R.Markers
    local count = M.COUNT
    local gap = 6
    local tw = math.floor((width - gap * (count - 1)) / count)
    local th = 134
    local holder = CreateFrame("Frame", nil, parent)
    U.Place(holder, parent, x, y, width, th)
    local tiles = {}
    local marker = C.Fill(w.ctx, holder, "accentText", 1, "OVERLAY")
    marker:ClearAllPoints(); marker:SetSize(3, th); marker:Hide()
    local ghost = C.Floating(w.ctx, holder)
    ghost:SetSize(48, 48); ghost:EnableMouse(false); ghost:Hide()
    local ghostIcon = ghost:CreateTexture(nil, "ARTWORK")
    U.Place(ghostIcon, ghost, 8, 8, 32, 32)
    local drag

    local function Target(from)
        local scale = holder:GetEffectiveScale()
        local cx, cy = GetCursorPosition()
        cx, cy = cx / scale, cy / scale
        local left, right, top, bottom = holder:GetLeft(), holder:GetRight(), holder:GetTop(), holder:GetBottom()
        if not (left and top) then return end
        ghost:ClearAllPoints()
        ghost:SetPoint("CENTER", holder, "BOTTOMLEFT", cx - left, cy - bottom)
        if cy > top + 48 or cy < bottom - 48 or cx < left - 48 or cx > right + 48 then return end
        return math.max(0, math.min(count, math.floor((cx - left) / (tw + gap) + .5)))
    end
    local function EndDrag(apply)
        local d = drag
        if not d then return end
        drag = nil
        holder:SetScript("OnUpdate", nil)
        ghost:Hide(); marker:Hide()
        tiles[d.from].card:SetAlpha(1)
        if apply and d.gap and not S.reviewPrivacy then
            local to = M.DropTarget(d.from, d.gap)
            if to ~= d.from then M.Move(kind, d.from, to) end
        end
        w:Refresh()
    end
    local function ShowGap(g)
        marker:SetShown(g ~= nil)
        if g then
            marker:ClearAllPoints()
            marker:SetPoint("TOPLEFT", holder, "TOPLEFT", g * (tw + gap) - gap / 2 - 1, 0)
        end
    end
    local function StartDrag(i)
        EndDrag(false)
        local tile = tiles[i]
        if not tile.id then return end
        drag = { from = i }
        tile.card:SetAlpha(.4)
        ghostIcon:SetTexture(M.Texture(kind, tile.id))
        ghost:SetFrameLevel(holder:GetFrameLevel() + 30)
        ghost:Show()
        holder:SetScript("OnUpdate", function()
            drag.gap = Target(drag.from); ShowGap(drag.gap)
        end)
    end

    for i = 1, count do
        local tile = {}
        tile.card = U.Card(holder, (i - 1) * (tw + gap), 0, tw, th, function()
            if tile.id and not S.reviewPrivacy then M.SetOn(kind, tile.id, not M.IsOn(kind, tile.id)) end
        end)
        tile.number = U.Text(tile.card, "", "caption", 8, 7, tw - 16)
        tile.icon = tile.card:CreateTexture(nil, "ARTWORK")
        U.Place(tile.icon, tile.card, (tw - 40) / 2, 24, 40, 40)
        tile.name = U.Text(tile.card, "", "controlLabel", 3, 70, tw - 6)
        tile.name:SetJustifyH("CENTER"); tile.name:SetWordWrap(false)
        tile.state = U.Text(tile.card, "", "caption", 3, 88, tw - 6)
        tile.state:SetJustifyH("CENTER"); tile.state:SetWordWrap(false)
        tile.left = U.Button(tile.card, "‹", 6, th - 30, 28, function() if i > 1 then M.Move(kind, i, i - 1) end end, nil, 24)
        tile.right = U.Button(tile.card, "›", tw - 34, th - 30, 28, function() if i < count then M.Move(kind, i, i + 1) end end, nil, 24)
        C.Tooltip(w.ctx, tile.card, { title = function() return tile.id and M.Name(kind, tile.id) end, text = function()
            if not tile.id then return end
            if M.IsOn(kind, tile.id) then return "Click to skip it. Drag or use the arrows to change when it comes." end
            return "Skipped by the cycle. Click to use it again; it keeps its place."
        end })
        tile.card:RegisterForDrag("LeftButton")
        tile.card:SetScript("OnDragStart", function() if not S.reviewPrivacy then StartDrag(i) end end)
        tile.card:SetScript("OnDragStop", function() EndDrag(true) end)
        tiles[i] = tile
    end
    holder:SetScript("OnHide", function() EndDrag(false) end)
    U.OnRefresh(parent, function()
        local order, number = M.Order(kind), 0
        local nextId
        if R.MarkerKeys and R:Enabled(M.SWITCH[kind]) then
            local active = R.MarkerKeys.Active(kind)
            nextId = M.NextAfter(active and active.list or M.Sequence(kind), active and R.MarkerKeys.Step(kind) or 0)
        end
        for i, id in ipairs(order) do
            local tile, on = tiles[i], M.IsOn(kind, id)
            tile.id = id
            if on then number = number + 1 end
            tile.number:SetText(on and tostring(number) or "–")
            tile.icon:SetTexture(M.Texture(kind, id))
            tile.icon:SetDesaturated(not on); tile.icon:SetAlpha(on and 1 or .45)
            tile.name:SetText(M.Name(kind, id))
            tile.state:SetText(not on and "Skipped" or (nextId == id and "Next" or ""))
            tile.card:SetSelected(nextId == id)
            tile.left:SetEnabled(i > 1); tile.right:SetEnabled(i < count)
        end
    end)
    w.review.drag = function()
        S.Reveal(holder)
        tiles[1].card:SetAlpha(.4)
        ghostIcon:SetTexture(M.Texture(kind, tiles[1].id))
        ghost:ClearAllPoints(); ghost:SetPoint("CENTER", holder, "TOPLEFT", 3 * (tw + gap), -th / 2)
        ghost:Show(); ShowGap(3)
        return true
    end
    w.review.dragClear = function() EndDrag(false); ghost:Hide(); marker:Hide(); tiles[1].card:SetAlpha(1); return true end
    return th
end

local function NextPress(kind)
    local M, MK = R.Markers, R.MarkerKeys
    if not R:Enabled(M.SWITCH[kind]) then return "Off · the keys do nothing" end
    local sequence = M.Sequence(kind)
    if #sequence == 0 then return "Every marker is skipped · a press does nothing" end
    if MK.Pending(kind) then return "In combat · changes reach your keys when it ends" end
    local active = MK.Active(kind)
    local nextId = M.NextAfter(active and active.list or sequence, active and MK.Step(kind) or 0)
    local text = nextId and ("Next press: " .. M.Tag(kind, nextId)) or ""
    if kind == "world" and MK.WorldMarkersAvailable() == false then text = "World markers aren't available here" end
    return text
end

local function KeysCard(w, kind, width, used)
    local MK = R.MarkerKeys
    local card = H.Card(w, w, "Keys", width, used)
    local first = true
    for _, action in ipairs(MK.ACTIONS) do
        if action.kind == kind then
            local id, isFirst = action.id, first
            first = false
            local row = CreateFrame("Frame", nil, card.frame)
            row:SetSize(card.inner, 34)
            local label = U.Text(row, action.which == "next" and (kind == "world" and "Place the next marker" or "Mark with the next marker")
                or action.which == "restart" and "Restart the cycle"
                or (kind == "world" and "Remove all world markers" or "Remove your target's marker"), "body", 0, 7, card.inner - 186)
            label:SetMaxLines(1)
            local key = U.Button(row, "Set a key", card.inner - 180, 1, 180, function()
                if not S.reviewPrivacy then R.MarkersPage.Capture(id) end
            end, nil, 30)
            H.Tip(w, key, action.label, "Click to choose a key; you are asked before one that already does something is taken. Also in the game's Key Bindings under TwichUI.")
            local note = U.Text(row, "", "caption", 0, 36, card.inner)
            local function Warning()
                local taken = MK.TakenOver(id)
                if taken[1] then
                    return ("Another addon holds %s right now (%s)."):format(MK.KeyLabel(taken[1].key), MK.ActionName(taken[1].action))
                end
                if isFirst and MK.OtherCycler() then return "World Marker Cycler is also loaded: give each its own key." end
            end
            U.OnRefresh(card.frame, function()
                key:SetLabel(MK.KeyText(id) or "Set a key")
                key:SetEnabled(not InCombat())
                local text = Warning()
                note:SetShown(text ~= nil); note:SetText(text or "")
                if text then note:SetTextColor(w.ctx:Color("error")) end
                row:SetHeight(text and 36 + (note:GetStringHeight() or 14) or 34)
            end)
            card.Block(row, function() return row:GetHeight() end)
            -- the page's key row, so search reveals this one
            local found = K.rowsById[(kind == "world" and "markersWorld" or "markersTarget") .. ":" .. action.label:lower():gsub("[^%w]+", "-"):gsub("^-+", ""):gsub("-+$", "")]
            if found then used[found.id] = true; w.focus[found.id] = row end
        end
    end
    local combat = U.Text(card.frame, "Keys can't be changed in combat.", "caption", 0, 0, card.inner)
    card.Block(combat, 18, InCombat)
    return card
end

local function CyclePage(kind)
    local pageKey = kind == "target" and "markersTarget" or "markersWorld"
    return function(w)
        w.hasWorkspace = true
        Watch(); CombatRepaint(w)
        local M, MK = R.Markers, R.MarkerKeys
        local used = {}
        local width = w.width
        -- the cycle
        local cycle = U.Panel(w, 0, 0, width, 220)
        U.Section(cycle, "Cycle order", 14, 10, width - 370)
        local restart = U.Button(cycle, "Restart cycle", width - 278, 6, 126, function()
            local ok, why = MK.Restart(kind)
            if not ok and why == "combat" then R.Print("in combat, use your restart key instead.") end
            w:Refresh()
        end, nil, 28)
        H.Tip(w, restart, "Restart cycle", "The next press uses the first enabled marker again. Nothing in the game is removed.")
        local default = U.Button(cycle, "Default order", width - 144, 6, 130, function()
            H.Confirm("MARKER_ORDER_" .. kind, "Restore the default marker order, with every marker on?", function() M.ResetOrder(kind); S.Refresh() end, "Reset")
        end, nil, 28)
        OrderStrip(w, cycle, kind, 14, 46, width - 28)
        local preview = U.Text(cycle, "", "body", 14, 190, width - 28)
        U.OnRefresh(cycle, function()
            preview:SetText(NextPress(kind))
            restart:SetEnabled(R:Enabled(M.SWITCH[kind]) and MK.Active(kind) ~= nil and #M.Sequence(kind) > 0 and not InCombat())
            default:SetEnabled(not M.IsDefault(kind))
        end)
        local half = H.ColumnWidth(w, 2)
        local options = H.Card(w, w, "Cycling", half, used)
        options.column = 1
        options.Add(pageKey, { label = kind == "target" and "Cycle target markers with a key" or "Cycle world markers with a key" })
        for _, id in ipairs(H.Rest(pageKey, used, function(row) return row.kind == "button" end)) do options.Add(id) end
        local keys = KeysCard(w, kind, half, used)
        keys.column = 2
        local cards = { options, keys }
        U.OnRefresh(w, function() w:SetHeight(H.Columns(w, cards, 234, 2) + 4) end)
        w:HookScript("OnHide", function()
            local page = R.MarkersPage
            if page and page.capture then page.capture:Hide() end
        end)
    end
end
S.Register("markersTarget", CyclePage("target"))
S.Register("markersWorld", CyclePage("world"))

-- An ordinary picture of the bar, drawn from its own settings. Nothing here can mark anything.
local function BarPreview(w, parent, x, y, width, height)
    local M, B = R.Markers, R.MarkerBar
    local stage = U.Panel(parent, x, y, width, height, "worked_iron")
    local bar = U.Panel(stage, 0, 0, 10, 10, "charcoal_panel")
    local icons = {}
    for i = 0, M.COUNT do
        icons[i] = bar:CreateTexture(nil, "ARTWORK")
    end
    local empty = U.Text(stage, "No markers on the bar", "supporting", 0, height / 2 - 8, width)
    empty:SetJustifyH("CENTER")
    U.OnRefresh(parent, function()
        local items = B.Items()
        local size, gap, scale = B.Get("iconSize"), B.Get("spacing"), B.Get("scale") / 100
        local pad = 8
        local bw = pad * 2 + #items * size + math.max(0, #items - 1) * gap
        local bh = pad * 2 + size
        local fit = math.min(1, (width - 20) / (bw * scale), (height - 16) / (bh * scale))
        bar:SetScale(scale * fit)
        bar:SetShown(#items > 0); empty:SetShown(#items == 0)
        bar:ClearAllPoints(); bar:SetPoint("CENTER", stage, "CENTER", 0, 0); bar:SetSize(bw, bh)
        for i = 0, M.COUNT do icons[i]:Hide() end
        for index, id in ipairs(items) do
            local icon = icons[id]
            icon:SetTexture(id == 0 and REMOVE_ICON or M.Texture("target", id))
            U.Place(icon, bar, pad + (index - 1) * (size + gap), pad, size, size)
            icon:Show()
        end
    end)
    return stage
end

S.Register("markersBar", function(w)
    w.hasWorkspace = true
    Watch(); CombatRepaint(w)
    local M, B = R.Markers, R.MarkerBar
    local used = {}
    local width = w.width
    local head = U.Panel(w, 0, 0, width, 262)
    U.Section(head, "Marker bar", 14, 10, width - 28)
    BarPreview(w, head, 14, 42, width - 28, 100)
    local gap = 6
    local tw = math.floor((width - 28 - gap * 7) / 8)
    for index = 1, M.COUNT do
        local tile = U.Card(head, 14 + (index - 1) * (tw + gap), 154, tw, 96, function()
            local id = M.Order("target")[index]
            if not S.reviewPrivacy then B.Set("show" .. id, not B.Get("show" .. id)); S.Refresh() end
        end)
        local icon = tile:CreateTexture(nil, "ARTWORK")
        U.Place(icon, tile, (tw - 36) / 2, 10, 36, 36)
        local name = U.Text(tile, "", "controlLabel", 3, 50, tw - 6); name:SetJustifyH("CENTER")
        local state = U.Text(tile, "", "caption", 3, 70, tw - 6); state:SetJustifyH("CENTER")
        C.Tooltip(w.ctx, tile, { title = "On the bar", text = "Click to add or remove it. The bar follows your target-marker cycle order." })
        U.OnRefresh(head, function()
            local id = M.Order("target")[index]
            local on = B.Get("show" .. id)
            icon:SetTexture(M.Texture("target", id)); icon:SetDesaturated(not on); icon:SetAlpha(on and 1 or .45)
            name:SetText(M.Name("target", id))
            state:SetText(on and (M.IsOn("target", id) and "On the bar" or "Skipped in cycle") or "Hidden")
            tile:SetSelected(on)
        end)
    end
    for id = 1, M.COUNT do used["markerBarshow" .. id] = true end
    local half = H.ColumnWidth(w, 2)
    local behaviour = H.Card(w, w, "Holding and placement", half, used)
    behaviour.column = 1
    behaviour.Add("markersBar", { label = "Show while the key is held" })
    for _, id in ipairs({ "markerBarModifier", "markerBarRemove", "markerBarWhere", "markerBarCombat", "markerBarSide",
        "markerBarOffsetY", "markerBarOffsetX" }) do behaviour.Add(id) end
    for _, row in ipairs(K.pages.markersBar.rows) do
        if not used[row.id] and (row.kind == "status" or row.kind == "button")
            and row.id ~= "markersBar:reset-the-bar" and row.id ~= "markersBar:reset-the-bar-s-look" then
            behaviour.Add(row.id)
        end
    end
    local look = H.Card(w, w, "Size and look", half, used)
    look.column = 2
    for _, id in ipairs(H.Rest("markersBar", used)) do look.Add(id) end
    local cards = { behaviour, look }
    U.OnRefresh(w, function() w:SetHeight(H.Columns(w, cards, 276, 2) + 4) end)
    -- the movable stand-in closes with the page, as the bar's own page always did
    w:HookScript("OnHide", function() if B.ShowPreview then B.ShowPreview(false) end end)
end)

S.Register("markers", function(w)
    w.hasWorkspace = true
    Watch()
    local M, B = R.Markers, R.MarkerBar
    local columns = B and 3 or 2
    local width = H.ColumnWidth(w, columns)
    local entries = {
        { "markersTarget", "Target markers", "target", "Cycle your target's marker with a key" },
        { "markersWorld", "World markers", "world", "Place ground markers at your pointer" },
    }
    if B then entries[3] = { "markersBar", "Marker bar", "target", "Hold a key, then click a marker" } end
    for index, entry in ipairs(entries) do
        local route, title, kind = entry[1], entry[2], entry[3]
        local card = U.Panel(w, (index - 1) * (width + 14), 0, width, 250)
        U.Section(card, title, 14, 10, width - 28)
        U.Text(card, entry[4], "supporting", 14, 40, width - 28)
        local icons = {}
        local step = math.floor((width - 28) / 4)
        local size = math.min(36, step - 8)
        for i = 1, M.COUNT do
            icons[i] = card:CreateTexture(nil, "ARTWORK")
            U.Place(icons[i], card, 14 + ((i - 1) % 4) * step + (step - size) / 2, 68 + math.floor((i - 1) / 4) * (size + 8), size, size)
        end
        U.Field(card, route, 14, 160, width - 28, { label = "Enabled" })
        U.Button(card, "Configure", 14, 206, width - 28, function() U.Go(route) end, "primary")
        for _, row in ipairs(K.pages.markers.rows) do
            if row:GetName() == title then w.focus[row.id] = card end
        end
        U.OnRefresh(card, function()
            for i, id in ipairs(M.Order(kind)) do
                icons[i]:SetTexture(M.Texture(kind, id))
                local on
                if route == "markersBar" then on = B.Get("show" .. id) else on = M.IsOn(kind, id) end
                icons[i]:SetDesaturated(not on); icons[i]:SetAlpha(on and 1 or .4)
            end
        end)
    end
    w:SetHeight(258)
end)
