-- TwichUI Canvas panels: the toolbar, element library, contextual inspector and visual choosers around a stage.
-- They present what a feature adapter supplies and call back; none of them reads or writes a setting.
local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U, V = S.Components, S.Canvas

---------------------------------------------------------------------------
-- Toolbar: preview, undo, redo, zoom, fit and actual size, right-aligned
---------------------------------------------------------------------------
-- spec: undo(), redo(), depth() -> undo steps, redo steps; preview(on)
function V.Toolbar(w, parent, right, y, stage, spec)
    local ctx = w.ctx
    local on, bar, order = false, {}, {}
    local function Add(frame, gap) order[#order + 1] = { frame = frame, gap = gap }; return frame end
    local function Button(id, gap, click, options) return Add(V.ToolButton(ctx, parent, id, click, options), gap) end
    local preview = Button("preview", 8, function() bar:SetPreview(not on) end,
        { minWidth = 80, body = "Hide every editing aid and see the frame as it is drawn in game." })
    local undo = Button("undo", 4, function() spec.undo() end)
    local redo = Button("redo", 12, function() spec.redo() end)
    Button("zoomOut", 2, function() stage:Step(-1) end, { body = "The mouse wheel zooms at the pointer." })
    local label = Add(U.Text(parent, "", "supporting", 0, y + 8, 46), 2); label:SetJustifyH("CENTER")
    Button("zoomIn", 8, function() stage:Step(1) end, { body = "The mouse wheel zooms at the pointer. Drag empty space to pan." })
    local fit = Button("fit", 4, function() stage:Fit() end)
    local actual = Button("actual", 0, function() stage:SetZoom(1) end,
        { body = "The size on your screen, whatever the settings window is scaled to." })
    local function Place()
        local x = right
        for i = #order, 1, -1 do
            local item = order[i]
            local width = item.frame.Fit and item.frame:Fit() or item.frame:GetWidth()
            x = x - item.gap - width
            U.Place(item.frame, parent, x, item.frame == label and y + 8 or y + 1)
        end
    end
    function bar:SetPreview(value)
        on = value == true
        spec.preview(on)
    end
    function bar:Paint()
        local back, forward = spec.depth()
        undo:SetEnabled(not on and back > 0); redo:SetEnabled(not on and forward > 0)
        preview:SetSelected(on); preview:SetLabel(V.ICONS[on and "edit" or "preview"].text)
        label:SetText(stage:Percent() .. "%")
        fit:SetSelected(stage.factor == nil)
        actual:SetSelected(stage.factor ~= nil and stage:Percent() == 100)
        Place()
    end
    Place()
    return bar
end

---------------------------------------------------------------------------
-- Library: draggable illustrated tiles
---------------------------------------------------------------------------
-- items: { { id, label, icon, name, group } }; spec: click(id), bind(button, id)
function V.Library(w, parent, x, y, width, height, items, spec)
    local panel = U.Panel(parent, x, y, width, height)
    U.Section(panel, "Elements", 12, 9, width - 24)
    U.Text(panel, "Drag or click to add. A check marks what is already used.", "supporting", 12, 33, width - 20)
    local top = 66
    local columns, gap = 2, 4
    local tileW = math.floor((width - 16 - gap) / columns)
    local lines = math.ceil(#items / columns)
    local tileH = math.min(70, math.floor((height - top - 8) / lines) - gap)
    local tiles, state = {}, nil
    for i, item in ipairs(items) do
        local id = item[1]
        local tile = U.QuietCard(panel, 8 + ((i - 1) % columns) * (tileW + gap), top + math.floor((i - 1) / columns) * (tileH + gap),
            tileW, tileH, function() spec.click(id) end)
        local icon = tile:CreateTexture(nil, "ARTWORK")
        icon:SetSize(24, 24); icon:SetPoint("TOP", 0, -7); icon:SetTexture(item[3])
        local label = U.Text(tile, item[2], "controlLabel", 3, 34, tileW - 6); label:SetJustifyH("CENTER"); label:SetMaxLines(2)
        -- installed: a check on its own dark corner and a muted blue foot
        local mark = CreateFrame("Frame", nil, tile); mark:SetAllPoints(); mark:EnableMouse(false)
        local back = mark:CreateTexture(nil, "OVERLAY", nil, 1)
        back:SetColorTexture(0, 0, 0, .7); back:SetPoint("TOPRIGHT", -2, -2); back:SetSize(18, 18)
        local tick = C.Art(w.ctx, mark, "Controls/checkmark", "OVERLAY", 2)
        tick:SetPoint("CENTER", back); tick:SetSize(16, 16); tick:SetVertexColor(w.ctx:Color("accentText"))
        local foot = C.Fill(w.ctx, mark, "focus", 1, "OVERLAY")
        foot:ClearAllPoints(); foot:SetPoint("BOTTOMLEFT", 4, 3); foot:SetPoint("BOTTOMRIGHT", -4, 3); foot:SetHeight(2)
        C.Tooltip(w.ctx, tile, { title = item[4], text = function()
            local present, note = false, nil
            if state then present, note = state(id) end
            return note or (present and "On the tracker. Click to select it." or "Click to add, or drag it into place.")
        end })
        spec.bind(tile, id)
        tiles[id] = { tile = tile, icon = icon, label = label, mark = mark }
    end
    local drop = V.Ring(w.ctx, panel, 2)
    drop:SetFrameLevel(panel:GetFrameLevel() + 40)
    local library = { frame = panel, highlight = function(on) drop:SetShown(on == true) end }
    -- stateOf(id) -> present, note, visible
    function library:Paint(stateOf, selected)
        state = stateOf
        for id, t in pairs(tiles) do
            local present, _, visible = stateOf(id)
            t.tile:SetSelected(id == selected)
            t.mark:SetShown(present == true)
            t.mark:SetAlpha(visible and 1 or .4)
            t.icon:SetAlpha(present and not visible and .45 or 1)
        end
    end
    return library
end

---------------------------------------------------------------------------
-- Inspector: controls stacked top to bottom, hidden ones leaving no gap
---------------------------------------------------------------------------
function V.Stack(w, parent, x, y, width, height)
    local scroll, body = C.Scroll(w.ctx, parent)
    U.Place(scroll, parent, x, y, width, height)
    body:SetWidth(width)
    local items = {}
    local stack = { scroll = scroll, body = body, width = width }
    local function Add(frame, h, shown, isText)
        items[#items + 1] = { frame = frame, height = h, shown = shown, text = isText }
        return frame
    end
    function stack:Add(frame, h, shown) return Add(frame, h, shown) end
    function stack:Frame(h, shown) return Add(CreateFrame("Frame", nil, body), h, shown) end
    function stack:Text(text, role, shown)
        return Add(U.Text(body, text, role or "supporting", 0, 0, width - 4), nil, shown, true)
    end
    function stack:Heading(text, shown)
        local f = self:Frame(28, shown)
        local rule = C.Divider(w.ctx, f); U.Place(rule, f, 0, 2, width - 4, 1)
        U.Text(f, text, "controlLabel", 0, 9, width - 4)
        return f
    end
    -- A captioned control: build(frame) returns a control, placed under the caption.
    function stack:Field(caption, shown, build, height)
        local f = self:Frame(22 + (height or 32), shown)
        U.Text(f, caption, "supporting", 0, 0, width)
        f.control = build(f)
        U.Place(f.control, f, 0, 20, width)
        return f
    end
    function stack:Layout()
        local at = 0
        for _, item in ipairs(items) do
            local visible = not item.shown or item.shown() == true
            item.frame:SetShown(visible)
            if visible then
                local h
                if item.text then
                    U.Place(item.frame, body, 0, at, width - 4)
                    h = math.ceil(item.frame:GetStringHeight() or 14)
                else
                    h = item.height
                    U.Place(item.frame, body, 0, at, width, h)
                end
                at = at + h + 7
            end
        end
        body:SetHeight(math.max(1, at))
        return at
    end
    function stack:Top() scroll:SetVerticalScroll(0) end
    function stack:Reveal(frame)
        scroll:RefreshLayout()
        local top, target = body:GetTop(), frame:GetTop()
        if not top or not target then return end
        local last = math.max(0, body:GetHeight() - scroll:GetHeight())
        scroll:SetVerticalScroll(math.max(0, math.min(last, top - target - 20)))
    end
    return stack
end

-- Left, center and right as pictures. pick(value)
local ALIGN = { { "Left", "LEFT" }, { "Center", "CENTER" }, { "Right", "RIGHT" } }
function V.AlignButtons(w, parent, width, pick)
    local f = CreateFrame("Frame", nil, parent); f:SetSize(width, 32)
    local each, buttons = math.floor((width - 8) / 3), {}
    for i, entry in ipairs(ALIGN) do
        local b = U.Button(f, "", (i - 1) * (each + 4), 0, each, function() pick(entry[1]) end, "secondary", 32)
        for line, length in ipairs({ 22, 14, 18 }) do
            local bar = C.Fill(w.ctx, b, "bodyText", .9, "OVERLAY")
            bar:ClearAllPoints(); bar:SetSize(length, 2)
            local dx = entry[1] == "Left" and -11 or entry[1] == "Right" and 11 or 0
            bar:SetPoint(entry[2], b, "CENTER", dx, 12 - line * 6)
        end
        C.Tooltip(w.ctx, b, { title = "Align " .. entry[1]:lower(), width = 160 })
        buttons[entry[1]] = b
    end
    function f:SetValue(value) for name, b in pairs(buttons) do b:SetSelected(name == value) end end
    return f
end

-- Real thumbnails of the first choices, always including the current one. The full browser stays beside it.
-- spec: entries() -> { { value, label, path (nil: none), border = bool } }, pick(value)
function V.Thumbnails(w, parent, width, count, spec)
    local size = math.floor((width - (count - 1) * 4) / count)
    local f = CreateFrame("Frame", nil, parent); f:SetSize(width, size)
    local tiles, list = {}, nil
    for i = 1, count do
        local tile = CreateFrame("Button", nil, f)
        U.Place(tile, f, (i - 1) * (size + 4), 0, size, size)
        C.Fill(w.ctx, tile, "inputBackground", 1)
        tile.art = tile:CreateTexture(nil, "ARTWORK"); tile.art:SetPoint("TOPLEFT", 2, -2); tile.art:SetPoint("BOTTOMRIGHT", -2, 2)
        tile.edge = CreateFrame("Frame", nil, tile, "BackdropTemplate"); tile.edge:SetPoint("TOPLEFT", 2, -2); tile.edge:SetPoint("BOTTOMRIGHT", -2, 2)
        tile.edge:EnableMouse(false)
        if tile.edge.SetClipsChildren then tile.edge:SetClipsChildren(true) end
        tile.none = C.Text(w.ctx, tile, "supporting", "None", "supportText"); tile.none:SetPoint("CENTER")
        tile.ring = V.Ring(w.ctx, tile, 2)
        tile:SetScript("OnEnter", function(self) if not self.chosen then self.ring:SetAlpha(.4); self.ring:Show() end end)
        tile:SetScript("OnLeave", function(self) self.ring:SetAlpha(1); self.ring:SetShown(self.chosen == true) end)
        tile:SetScript("OnClick", function(self) if self.entry then spec.pick(self.entry.value) end end)
        C.Tooltip(w.ctx, tile, { title = function() return tile.entry and tile.entry.label or "" end, width = 200 })
        tiles[i] = tile
    end
    f:HookScript("OnShow", function() list = nil end)   -- media can be registered while the page is closed
    function f:SetValue(value)
        list = list or spec.entries()
        local at
        for i, entry in ipairs(list) do if entry.value == value then at = i end end
        for i, tile in ipairs(tiles) do
            local entry = list[i]
            if i == count and at and at > count then entry = list[at] end
            tile:SetShown(entry ~= nil)
            if entry and tile.entry ~= entry then
                tile.entry = entry
                tile.none:SetShown(entry.path == nil)
                tile.art:SetShown(entry.path ~= nil and not entry.border)
                tile.edge:SetShown(entry.path ~= nil and entry.border == true)
                if entry.border and R.FrameLook then
                    -- draws the forged frame for that choice and hides it when the tile holds another
                    R.FrameLook.Frame(tile.edge, { Get = function() return entry.value end }, 40)
                end
                if entry.forged then
                    tile.edge:SetBackdrop(nil)
                elseif entry.path and entry.border then
                    tile.edge:SetBackdrop({ edgeFile = entry.path, edgeSize = entry.thin and 2 or 10 })
                    tile.edge:SetBackdropBorderColor(.86, .74, .48, 1)
                elseif entry.path then
                    tile.art:SetTexture(entry.path)
                    if entry.flat then tile.art:SetVertexColor(.42, .34, .25) else tile.art:SetVertexColor(1, 1, 1) end
                end
            end
            tile.chosen = entry ~= nil and entry.value == value
            tile.ring:SetAlpha(1); tile.ring:SetShown(tile.chosen)
        end
    end
    return f
end

---------------------------------------------------------------------------
-- Popover: an anchored floating panel outside every clip region
---------------------------------------------------------------------------
function V.Popover(w, anchor, width, height)
    local host = anchor
    while host:GetParent() and host:GetParent() ~= UIParent do host = host:GetParent() end
    local p = C.Floating(w.ctx, host)
    p:SetSize(width, height); p:SetClampedToScreen(true); p:EnableMouse(true); p:Hide()
    -- children use the page's theme context
    p.centerWorkspace, p.ctx, p.refreshers, p.focus = true, w.ctx, w.refreshers, w.focus
    w.ctx.popups[#w.ctx.popups + 1] = p
    C.BindFloatingDismissal(w.ctx, p, anchor)
    anchor:HookScript("OnHide", function() p:Hide() end)
    function p:Open()
        C.PlaceFloating(self, anchor, nil, 6)
        C.OpenFloating(w.ctx, self, anchor, "popup")
        w.ctx:Refresh(self)
    end
    function p:Toggle() if self:IsShown() then self:Hide() else self:Open() end end
    return p
end

---------------------------------------------------------------------------
-- Illustrated presets: a card per name with the feature's own miniature
---------------------------------------------------------------------------
-- paintArt(frame, width, height) -> whatever the adapter paints later; pick(name)
function V.PresetCards(parent, x, y, width, names, columns, cardHeight, paintArt, pick)
    local cardW = math.floor((width - (columns - 1) * 8) / columns)
    local cards = {}
    for i, name in ipairs(names) do
        local card = U.Card(parent, x + ((i - 1) % columns) * (cardW + 8), y + math.floor((i - 1) / columns) * (cardHeight + 8),
            cardW, cardHeight, function() pick(name) end)
        local art = CreateFrame("Frame", nil, card)
        U.Place(art, card, 6, 5, cardW - 12, cardHeight - 30)
        art:SetClipsChildren(true)
        local label = U.Text(card, name, "controlLabel", 6, cardHeight - 23, cardW - 12)
        label:SetJustifyH("CENTER")
        cards[name] = { card = card, label = label, paint = paintArt(art, cardW - 12, cardHeight - 30) }
    end
    return cards
end
