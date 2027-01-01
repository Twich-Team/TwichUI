-- TwichUI Canvas panels: the toolbar, element library, contextual inspector and visual choosers around a stage.
-- They present what a feature adapter supplies and call back; none of them reads or writes a setting.
local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local D = R.DesignTheme
local U, V = S.Components, S.Canvas

---------------------------------------------------------------------------
-- Toolbar: preview and history on the left; fit, zoom and maximize on the right
---------------------------------------------------------------------------
-- spec: undo(), redo(), depth() -> undo steps, redo steps; preview(on); maximize(on) (optional)
local ZOOMS = { 50, 75, 100, 125, 150, 200, 300, 400, 600 }
function V.Toolbar(w, parent, right, y, stage, spec)
    local ctx = w.ctx
    local on, wide, bar = false, false, {}
    local fitted = false
    local left, rest = {}, {}
    local function Group(list, buttons)
        local group = { tray = V.Tray(ctx, parent), buttons = buttons }
        for _, b in ipairs(buttons) do if b.SetQuiet then b:SetQuiet() end end
        list[#list + 1] = group
        return group
    end
    local function Button(id, click, options) return V.ToolButton(ctx, parent, id, click, options) end
    local preview = Button("preview", function() bar:SetPreview(not on) end,
        { body = "Hide every editing aid and see the frame as it is drawn in game. Press it again to edit." })
    local undo = Button("undo", function() spec.undo() end)
    local redo = Button("redo", function() spec.redo() end)
    Group(left, { preview })
    Group(left, { undo, redo })
    local fit = Button("fit", function() stage:Fit() end, { text = "Fit", minWidth = 62 })
    local out = Button("zoomOut", function() stage:Step(-1) end, { body = "The mouse wheel zooms at the pointer." })
    local menu, chooser = nil, CreateFrame("Frame", nil, parent); chooser:SetSize(1, 1)
    local percent = Button("zoom", function()
        menu = menu or C.ContextMenu(ctx, chooser, 170, function()
            local list = { { label = "Fit to canvas", action = function() stage:Fit() end },
                { label = "Zoom to selection", action = function() stage:FocusSelection() end } }
            for _, value in ipairs(ZOOMS) do
                list[#list + 1] = { label = value == 100 and "Actual size (100%)" or value .. "%",
                    action = function() stage:SetZoom(value / 100) end }
            end
            return list
        end, {})
        menu:CloseMenu(); menu:OpenMenu()
    end, { text = "100%", chevron = true, label = "Zoom level", body = "100% is the size on your screen.", minWidth = 68 })
    chooser:SetParent(percent); chooser:SetPoint("BOTTOMLEFT", percent, "BOTTOMLEFT", 0, 0)
    local into = Button("zoomIn", function() stage:Step(1) end, { body = "The mouse wheel zooms at the pointer. Drag empty space to pan." })
    Group(rest, { fit })
    Group(rest, { out, percent, into })
    local maximize
    if spec.maximize then
        maximize = Button("maximize", function() bar:SetMaximized(not wide) end,
            { body = "Give the canvas the whole width. Press it again to bring the side panels back." })
        Group(rest, { maximize })
    end

    local function Wide(group)
        local total = 6 + (#group.buttons - 1) * 2
        for _, b in ipairs(group.buttons) do total = total + b:Fit() end
        return total
    end
    local function Put(group, px, rowY)
        local level = stage.frame:GetFrameLevel() + 80
        local total = Wide(group)
        group.tray:SetFrameLevel(level); U.Place(group.tray, parent, px, rowY - 2, total, 34)
        local at = px + 3
        for _, b in ipairs(group.buttons) do
            b:SetFrameLevel(level + 2); U.Place(b, parent, at, rowY)
            at = at + b:GetWidth() + 2
        end
        return total
    end
    local function Place()
        local x, rowY, width = stage:Chrome(1)
        local at = x
        for _, group in ipairs(left) do at = at + Put(group, at, rowY + 2) + 8 end
        at = x + width
        for i = #rest, 1, -1 do
            at = at - Wide(rest[i])
            Put(rest[i], at, rowY + 2)
            at = at - 8
        end
    end
    function bar:SetShown(shown)
        for _, list in ipairs({ left, rest }) do
            for _, group in ipairs(list) do
                group.tray:SetShown(shown)
                for _, b in ipairs(group.buttons) do b:SetShown(shown) end
            end
        end
    end
    function bar:SetPreview(value)
        on = value == true
        spec.preview(on)
    end
    function bar:Maximized() return wide end
    function bar:SetMaximized(value)
        if not spec.maximize then return false end
        wide = value == true
        spec.maximize(wide)
        return true
    end
    -- what the zoom controls say now: the percentage on the button, and whether Fit is marked
    function bar:Zoom() return percent.text:GetText(), fitted end
    function bar:Paint()
        local back, forward = spec.depth()
        undo:SetEnabled(not on and back > 0); redo:SetEnabled(not on and forward > 0)
        preview:SetSelected(on)
        percent:SetLabel(stage:Percent() .. "%")
        fitted = stage.factor == nil
        fit:SetSelected(fitted)
        if maximize then maximize:SetSelected(wide); maximize:SetEnabled(not on) end
        Place()
    end
    Place()
    return bar
end

---------------------------------------------------------------------------
-- Library: draggable illustrated tiles
---------------------------------------------------------------------------
-- The element palette of any visual editor: one row per element, with its art, full name and whether it is in use.
-- items: { { id, label, icon, name, group } }; the adapter's spec:
--   click(id)          add it, or select it when it is already there
--   bind(button, id)   make the row a drag source
--   title, intro, used -> words for the heading, the line under it and an element already in the design
--   groups             optional: an item's fifth value names its category, headed where the category begins
--   search             optional: a search field over the items' names and categories
-- library:Paint(stateOf, selected) with stateOf(id) -> present, note, visible
function V.Library(w, parent, x, y, width, height, items, spec)
    local panel = V.Panel(w.ctx, parent, x, y, width, height)
    U.Section(panel, spec.title or "Element Library", 12, 11, width - 24)
    local head = C.Divider(w.ctx, panel); U.Place(head, panel, 10, 37, width - 20, 1)
    local intro = U.Text(panel, spec.intro or "Drag or click to add.", "supporting", 12, 44, width - 20)
    local top = 44 + math.max(14, math.ceil(intro:GetStringHeight() or 14)) + 8
    local search, query, last = nil, "", nil
    if spec.search then
        search = C.Input(w.ctx, panel, width - 24, "", function(text)
            query = tostring(text or ""):lower():sub(1, 100)
            if search.cue then search.cue:SetShown(query == "") end
            if last then last() end
        end)
        U.Place(search, panel, 12, top, width - 24)
        search.cue = U.Text(search, "Search", "supporting", 10, 8, width - 44)
        C.Tooltip(w.ctx, search, { title = "Search", text = "Filters this list by name. Your design stays unchanged.", width = 200 })
        top = top + 36
    end
    local gap = 1
    local rowH = math.max(35, math.min(40, math.floor((height - top - 4) / math.max(1, #items)) - gap))
    local scroll, body = C.Scroll(w.ctx, panel, "compact")
    local rowW = width - 22
    U.Place(scroll, panel, 6, top, rowW, height - top - 4)
    scroll.ScrollBar:ClearAllPoints()
    scroll.ScrollBar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 2, 0)
    scroll.ScrollBar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 2, 0)
    body:SetWidth(rowW)
    body:SetHeight(#items * (rowH + gap))
    local tiles, state = {}, nil
    local headings, none = {}, nil
    if spec.groups then
        for _, item in ipairs(items) do
            if item[5] and not headings[item[5]] then headings[item[5]] = U.Text(body, item[5], "controlLabel", 2, 0, rowW - 4) end
        end
    end
    for i, item in ipairs(items) do
        local id = item[1]
        local tile = U.QuietCard(body, 0, (i - 1) * (rowH + gap), rowW, rowH, function() spec.click(id) end)
        -- a list, not a stack of buttons: the surface answers the pointer only
        tile.skin:SetShown(false)
        tile:HookScript("OnEnter", function() tile.skin:SetShown(true) end)
        tile:HookScript("OnLeave", function() tile.skin:SetShown(false) end)
        local size = math.min(28, rowH - 4)
        local rule = C.Fill(w.ctx, tile, "separator", .25, "BORDER")
        rule:ClearAllPoints(); rule:SetPoint("BOTTOMLEFT", 6, 0); rule:SetPoint("BOTTOMRIGHT", -6, 0); rule:SetHeight(1)
        local icon = tile:CreateTexture(nil, "ARTWORK")
        icon:SetSize(size, size); icon:SetPoint("LEFT", 6, 0); icon:SetTexture(item[3])
        local label = U.Text(tile, item[2], "supporting", 0, 0, rowW - 66)
        label:ClearAllPoints(); label:SetPoint("LEFT", 40, 0); label:SetPoint("RIGHT", -24, 0)
        label:SetJustifyH("LEFT"); label:SetMaxLines(2); label:SetSpacing(2); label:SetTextColor(w.ctx:Color("titleText"))
        -- one slot at the end of the row: the green check while in use, a plus under the pointer otherwise
        local mark = tile:CreateTexture(nil, "OVERLAY", nil, 2)
        mark:SetTexture(R.PATH .. [[media\guides\status-done-small.tga]])
        mark:SetPoint("RIGHT", -6, 0); mark:SetSize(16, 16)
        local plus = tile:CreateTexture(nil, "OVERLAY", nil, 2)
        plus:SetPoint("RIGHT", -6, 0); plus:SetSize(16, 16); plus:Hide()
        -- included but not drawn right now (a struck eye), or nothing this character can use (a lock)
        local badge = tile:CreateTexture(nil, "OVERLAY", nil, 2)
        badge:SetPoint("RIGHT", -6, 0); badge:SetSize(16, 16); badge:Hide()
        C.Tooltip(w.ctx, tile, { title = item[4], text = function()
            local present, note = false, nil
            if state then present, note = state(id) end
            return note or (present and (spec.used or "In use. Click to select it.") or "Click to add, or drag it into place.")
        end })
        tile:HookScript("OnEnter", function()
            if not mark:IsShown() and not badge:IsShown() then plus:SetTexture(D.Utility("add", "brass", 16)); plus:Show() end
        end)
        tile:HookScript("OnLeave", function() plus:Hide() end)
        spec.bind(tile, id)
        tiles[id] = { tile = tile, icon = icon, label = label, mark = mark, plus = plus, badge = badge }
    end
    local drop = V.Ring(w.ctx, panel, 2)
    drop:SetFrameLevel(panel:GetFrameLevel() + 40)
    local library = { frame = panel, highlight = function(on) drop:SetShown(on == true) end }
    -- leaves room at the bottom for a control of the caller's
    function library:Reserve(px) U.Place(scroll, panel, 6, top, rowW, height - top - 4 - px) end
    function library:Query() return query end
    function library:Search(text) if search then search:SetText(text or "") end end
    function library:Paint(stateOf, selected, listed)
        state = stateOf
        last = function() library:Paint(stateOf, selected, listed) end
        -- a catalogue filter closes the gaps it leaves
        local at, headed = 0, {}
        for _, heading in pairs(headings) do heading:Hide() end
        for _, item in ipairs(items) do
            local t = tiles[item[1]]
            local shown = not listed or listed(item[1]) == true
            if shown and query ~= "" then
                shown = (tostring(item[2]) .. " " .. tostring(item[5] or "")):lower():find(query, 1, true) ~= nil
            end
            t.tile:SetShown(shown)
            if shown then
                local heading = item[5] and headings[item[5]]
                if heading and not headed[item[5]] then
                    headed[item[5]] = true
                    U.Place(heading, body, 2, at + 5, rowW - 4); heading:Show()
                    at = at + 25
                end
                -- a label that wraps gets a taller row, so its two lines never touch the rows beside it
                local h = C.TextWidth(t.label) > rowW - 64 and math.max(rowH, 46) or rowH
                U.Place(t.tile, body, 0, at, rowW, h)
                at = at + h + gap
            end
        end
        if search then
            none = none or U.Text(body, "Nothing matches.", "supporting", 2, 4, rowW - 4)
            -- a caller whose whole list can be filtered away says why, when no search is the reason
            none:SetText(query == "" and spec.empty and spec.empty() or "Nothing matches.")
            none:SetWordWrap(true)
            none:SetShown(at == 0)
        end
        body:SetHeight(math.max(1, at))
        if (spec.search or spec.groups) and scroll.RequestLayout then scroll:RequestLayout() end
        for id, t in pairs(tiles) do
            local present, _, visible, unavailable, hidden = stateOf(id)
            t.tile:SetSelected(id == selected)
            -- shown: green check. Included, not drawn: struck eye. No use to this character: lock. Otherwise empty.
            local art = unavailable and "lock" or (hidden or present and not visible) and "hide" or nil
            t.badge:SetShown(art ~= nil)
            if art then t.badge:SetTexture(D.Utility(art, "brass", 16)) end
            t.mark:SetShown(present == true and art == nil)
            if present or art then t.plus:Hide() end
            t.icon:SetDesaturated(unavailable == true)
            t.icon:SetAlpha(unavailable and .4 or (hidden or present and not visible) and .6 or 1)
            t.label:SetAlpha(unavailable and .55 or 1)
        end
    end
    return library
end

---------------------------------------------------------------------------
-- Breadcrumb: where the selection sits, from the whole design down. Every step but the last selects.
---------------------------------------------------------------------------
-- bar:Set({ { label, click }, ... }) -> height used
function V.Breadcrumb(w, parent, x, y, width)
    local ctx = w.ctx
    local frame = CreateFrame("Frame", nil, parent)
    U.Place(frame, parent, x, y, width, 20)
    local pool, marks = {}, {}
    local bar = { frame = frame }
    local function Crumb(i)
        local b = pool[i]
        if b then return b end
        b = CreateFrame("Button", nil, frame); b:SetHeight(20)
        b.text = C.Text(ctx, b, "supporting", "", "supportText"); b.text:SetPoint("LEFT")
        b:SetScript("OnClick", function(self) if self.click then self.click() end end)
        b:SetScript("OnEnter", function(self) if self.click then self.text:SetTextColor(ctx:Color("titleText")) end end)
        b:SetScript("OnLeave", function(self) self.text:SetTextColor(ctx:Color(self.click and "accentText" or "supportText")) end)
        pool[i] = b
        return b
    end
    function bar:Set(steps)
        local at, line = 0, 0
        for i, step in ipairs(steps) do
            local b, last = Crumb(i), i == #steps
            b.click = not last and step[2] or nil
            b.text:SetText(step[1])
            b.text:SetTextColor(ctx:Color(b.click and "accentText" or "supportText"))
            local wide = math.min(width, math.ceil(C.TextWidth(b.text)) + 2)
            local mark = marks[i]
            if i > 1 then
                if not mark then mark = C.Text(ctx, frame, "supporting", "›", "supportText"); marks[i] = mark end
                if at + 14 + wide > width then line, at = line + 1, 0 end
                mark:ClearAllPoints(); mark:SetPoint("TOPLEFT", frame, "TOPLEFT", at + 3, -line * 20 - 2); mark:Show()
                at = at + 14
            end
            b:SetWidth(wide); b:ClearAllPoints(); b:SetPoint("TOPLEFT", frame, "TOPLEFT", at, -line * 20); b:Show()
            at = at + wide
        end
        for i = #steps + 1, #pool do pool[i]:Hide(); if marks[i] then marks[i]:Hide() end end
        frame:SetShown(#steps > 0)
        local height = #steps > 0 and (line + 1) * 20 or 0
        frame:SetHeight(math.max(1, height))
        return height
    end
    return bar
end

---------------------------------------------------------------------------
-- Inspector: controls stacked top to bottom, hidden ones leaving no gap
---------------------------------------------------------------------------
function V.Stack(w, parent, x, y, width, height)
    local scroll, body = C.Scroll(w.ctx, parent, "compact")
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
    -- A control built the first time it is shown, in the place it was added: build() returns the frame and its height.
    function stack:Lazy(shown, build) items[#items + 1] = { shown = shown, build = build } end
    function stack:Layout()
        local at = 0
        for _, item in ipairs(items) do
            local visible = not item.shown or item.shown() == true
            if visible and item.build then
                item.frame, item.height = item.build()
                item.build = nil
            end
            if item.frame then item.frame:SetShown(visible) end
            if visible and item.frame then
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
    local f = CreateFrame("Frame", nil, parent); f:SetSize(width, 30)
    local each, buttons = math.floor((width - 8) / 3), {}
    for i, entry in ipairs(ALIGN) do
        local b = V.ToolButton(w.ctx, f, "align" .. entry[1], function() pick(entry[1]) end, { minWidth = each })
        U.Place(b, f, (i - 1) * (each + 4), 0)
        buttons[entry[1]] = b
    end
    function f:SetQuiet() for _, b in pairs(buttons) do b:SetQuiet() end end
    local on = true
    function f:SetValue(value) for name, b in pairs(buttons) do b:SetSelected(on and name == value) end end
    function f:SetEnabled(enabled)
        on = enabled == true
        for _, b in pairs(buttons) do b:SetEnabled(on); if not on then b:SetSelected(false) end end
    end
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
                    R.FrameLook.Frame(tile.edge, { Get = function() return entry.value end }, 22)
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
        local side = C.PlaceFloating(self, anchor, nil, 6)
        C.KeepInside(self, anchor, host, side, 6)
        -- the workspace says what is being edited, so a formatting panel doesn't sit on top of it
        if w.keepClear then
            local l, r, t, b = w.keepClear()
            local panel, limit = w.inspectorFrame, nil
            local own = anchor
            while own and own ~= panel do own = own:GetParent() end
            if panel and panel:IsShown() and not own and panel:GetLeft() then limit = panel:GetLeft() * panel:GetEffectiveScale() end
            C.PlaceClear(self, anchor, host, l, r, t, b, limit)
        end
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
