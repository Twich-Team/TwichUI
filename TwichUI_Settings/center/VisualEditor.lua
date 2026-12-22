-- Reusable parts of a single-page visual builder: layout history, virtual drag, zoomable canvas, element
-- palette, inspector stack, preset strip and selection/insertion cues. A feature adapter owns the data model,
-- the renderer and every write; nothing here knows what is being arranged.
local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U = S.Components
local V = {}
S.VisualEditor = V

---------------------------------------------------------------------------
-- Undo and redo
---------------------------------------------------------------------------
-- spec: snapshot(target) -> state (with .available), same(a, b), canWrite(), unchanged(state, value),
--       save(target, value), restore(target, previous, current)
function V.History(spec)
    local histories = {}
    local function Sync(target)
        local actual = spec.snapshot(target)
        local h = histories[target]
        -- Anything written elsewhere (another surface, a profile) starts a new history.
        if not h or not spec.same(h.current, actual) then
            h = { current = actual, undo = {}, redo = {} }
            histories[target] = h
        end
        return h
    end
    local function Push(stack, value)
        stack[#stack + 1] = value
        if #stack > 30 then table.remove(stack, 1) end
    end
    local function Commit(target, value)
        if not value or not spec.canWrite() then return false end
        local h = Sync(target)
        if not h.current.available or spec.unchanged(h.current, value) then return false end
        if not spec.save(target, value) then return false end
        Push(h.undo, h.current)
        h.redo = {}
        h.current = spec.snapshot(target)
        return true
    end
    local function Travel(target, from, to)
        if not spec.canWrite() then return false end
        local h = Sync(target)
        local previous = h[from][#h[from]]
        if not previous or not h.current.available then return false end
        if not spec.restore(target, previous, h.current) then return false end
        Push(h[to], h.current)
        table.remove(h[from])
        h.current = spec.snapshot(target)
        return true
    end
    return { Sync = Sync, Commit = Commit,
        Undo = function(t) return Travel(t, "undo", "redo") end,
        Redo = function(t) return Travel(t, "redo", "undo") end }
end

---------------------------------------------------------------------------
-- Virtual drag with a named ghost
---------------------------------------------------------------------------
-- spec: describe(id) -> name, icon; start(id) (optional); stamp(); same(a, b); find(id); show(destination, id);
--       drop(id, destination)
function V.Drag(w, spec)
    local drag = R.MagicInventoryPage and R.MagicInventoryPage.Drag
    local D = {}
    local ghost, source, origin, stamp, posed
    local function Clear()
        source, origin, stamp, posed = nil, nil, nil, nil
        if ghost then ghost:EnableKeyboard(false); ghost:Hide() end
        spec.show(nil)
    end
    function D.Cancel()
        if source and not posed and drag and drag.Active() and drag.Source() == source then drag.Cancel() end
        Clear()
    end
    local function Ghost(id)
        if not ghost then
            ghost = C.Floating(w.ctx, UIParent)
            ghost:SetSize(230, 34); ghost:SetFrameStrata("TOOLTIP")
            ghost:EnableMouse(false)
            ghost.icon = ghost:CreateTexture(nil, "ARTWORK"); ghost.icon:SetSize(22, 22); ghost.icon:SetPoint("LEFT", 8, 0)
            ghost.text = C.Text(w.ctx, ghost, "controlLabel", "")
            ghost.text:SetPoint("LEFT", ghost.icon, "RIGHT", 8, 0); ghost.text:SetPoint("RIGHT", -6, 0)
            ghost.text:SetWordWrap(false)
            ghost:HookScript("OnUpdate", function()
                if source and not posed and IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then
                    drag.Stop(); Clear()
                end
            end)
            ghost:SetScript("OnKeyDown", function(self, key)
                if not (InCombatLockdown and InCombatLockdown()) then self:SetPropagateKeyboardInput(key ~= "ESCAPE") end
                if key == "ESCAPE" then D.Cancel() end
            end)
        end
        local name, icon = spec.describe(id)
        ghost.text:SetText(name)
        ghost.icon:SetTexture(icon)
        ghost.icon:SetShown(icon ~= nil)
        return ghost
    end
    local function Valid() return stamp and spec.same(stamp, spec.stamp()) end
    function D.Bind(button, id)
        if not drag then return end
        button:RegisterForDrag("LeftButton")
        button:SetScript("OnDragStart", function()
            D.Cancel()
            local current = id
            if type(id) == "function" then current = id() end
            if not current then return end
            if spec.start then spec.start(current) end
            source, origin, stamp = current, button, spec.stamp()
            local art = Ghost(current)
            art:EnableKeyboard(true)
            drag.Start({ src = current, ghost = art, ghostOffset = { 12, -12 },
                find = function()
                    if not Valid() or not w:IsVisible() then return end
                    return spec.find(current)
                end,
                hover = function(destination)
                    if ghost then ghost.text:SetTextColor(w.ctx:Color(destination and "bodyText" or "error")) end
                    spec.show(destination, source)
                end,
                drop = function(dropped, destination)
                    local valid = Valid()
                    Clear()
                    if valid then spec.drop(dropped, destination) end
                end,
                cancel = Clear,
            })
        end)
        button:SetScript("OnDragStop", function()
            if origin == button and source and not posed then drag.Stop(); Clear() end
        end)
    end
    -- A still picture of a drag in progress, for review captures: nothing can be dropped.
    function D.Pose(id, destination, anchor)
        D.Cancel()
        source, stamp, posed = id, spec.stamp(), true
        local art = Ghost(id)
        art:SetScript("OnUpdate", nil)
        art.text:SetTextColor(w.ctx:Color("bodyText"))
        spec.show(destination, id)
        art:ClearAllPoints(); art:SetPoint("BOTTOMLEFT", anchor, "TOPRIGHT", 8, 4)
        art:Show()
    end
    function D.Source() return source end
    function D.Origin() return origin end
    function D.Stale() return source ~= nil and not Valid() end
    function D.GhostShown() return ghost ~= nil and ghost:IsShown() or false end
    w:HookScript("OnHide", D.Cancel)
    return D
end

---------------------------------------------------------------------------
-- Cues
---------------------------------------------------------------------------
-- Selection is drawn as four edges outside the element, so its art stays fully visible.
local function Ring(ctx, host, out)
    local ring = CreateFrame("Frame", nil, host)
    ring:SetPoint("TOPLEFT", -out, out); ring:SetPoint("BOTTOMRIGHT", out, -out)
    for _, edge in ipairs({ { "TOPLEFT", "TOPRIGHT", false }, { "BOTTOMLEFT", "BOTTOMRIGHT", false },
        { "TOPLEFT", "BOTTOMLEFT", true }, { "TOPRIGHT", "BOTTOMRIGHT", true } }) do
        local line = C.Fill(ctx, ring, "focus", 1, "OVERLAY")
        line:ClearAllPoints(); line:SetPoint(edge[1]); line:SetPoint(edge[2])
        if edge[3] then line:SetWidth(2) else line:SetHeight(2) end
    end
    ring:Hide()
    return ring
end

function V.Outline(ctx, hit)
    local ring = Ring(ctx, hit, 3)
    local chosen, over = false, false
    local function Paint()
        ring:SetShown(chosen or over)
        ring:SetAlpha(chosen and 1 or .45)
    end
    hit:SetScript("OnEnter", function() over = true; Paint() end)
    hit:SetScript("OnLeave", function() over = false; Paint() end)
    hit:HookScript("OnHide", function() over = false; Paint() end)
    return function(on) chosen = on == true; Paint() end
end

-- An insertion bar placed inside `relative`, in the canvas's own units.
function V.Marker(ctx, parent)
    local mark = CreateFrame("Frame", nil, parent)
    mark:SetFrameLevel(parent:GetFrameLevel() + 60)
    C.Fill(ctx, mark, "focus", 1, "OVERLAY")
    mark:Hide()
    function mark:Place(relative, x, y, width, height)
        self:ClearAllPoints()
        self:SetPoint("TOPLEFT", relative, "TOPLEFT", x, -y)
        self:SetSize(width, height)
        self:Show()
    end
    return mark
end

---------------------------------------------------------------------------
-- Canvas: fit, actual size, zoom and drag to pan
---------------------------------------------------------------------------
-- spec: repaint(), background() (a click on empty canvas), busy()
function V.Canvas(w, parent, x, y, width, height, spec)
    local frame = U.Panel(parent, x, y, width, height, "worked_iron")
    frame:SetClipsChildren(true)
    for i = 1, 7 do
        local line = C.Fill(w.ctx, frame, "separator", .16, "ARTWORK")
        line:ClearAllPoints(); line:SetPoint("TOPLEFT", width * i / 8, -3); line:SetPoint("BOTTOMLEFT", width * i / 8, 3); line:SetWidth(1)
    end
    for i = 1, math.floor((height - 1) / 50) do
        local line = C.Fill(w.ctx, frame, "separator", .16, "ARTWORK")
        line:ClearAllPoints(); line:SetPoint("TOPLEFT", 3, -50 * i); line:SetPoint("TOPRIGHT", -3, -50 * i); line:SetHeight(1)
    end
    -- zoom: 1 fits the canvas, 0 is the size seen in game, above 1 magnifies the fit.
    local canvas = { frame = frame, width = width, height = height, zoom = 1 }
    local pan, held, roomX, roomY, panX, panY = nil, false, 0, 0, 0, 0
    function canvas:SetZoom(value)
        if value ~= 0 then value = math.max(1, math.min(2.5, value)) end
        self.zoom, pan = value, nil
        spec.repaint()
    end
    function canvas:Recenter() pan = nil end
    -- Sizes and places `box` for content of fw x fh. focus = offset of the selection from the content's centre.
    function canvas:Place(box, fw, fh, actual, focus)
        local zoom = self.zoom
        local fit = math.min((width - 80) / math.max(1, fw), (height - 56) / math.max(1, fh), 3)
        local scale = zoom == 0 and actual or fit * zoom
        box:SetSize(math.max(1, fw * scale), math.max(1, fh * scale))
        local maxX, maxY = math.max(0, (fw * scale - width) / 2), math.max(0, (fh * scale - height) / 2)
        local dx, dy = 0, 0
        if zoom ~= 1 then
            if pan then dx, dy = maxX * pan[1], maxY * pan[2]
            elseif focus then
                dx = math.max(-maxX, math.min(maxX, -focus[1] * scale))
                dy = math.max(-maxY, math.min(maxY, focus[2] * scale))
            end
        end
        panX, panY = maxX > 0 and dx / maxX or 0, maxY > 0 and dy / maxY or 0
        roomX, roomY = maxX, maxY
        box:ClearAllPoints()
        box:SetPoint("CENTER", frame, "CENTER", dx, dy)
        return scale
    end
    local function Stop() frame:SetScript("OnUpdate", nil) end
    frame:EnableMouse(true); frame:EnableMouseWheel(true); frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnMouseWheel", function(_, delta)
        if spec.busy and spec.busy() then return end
        canvas:SetZoom((canvas.zoom == 0 and 1 or canvas.zoom) + delta * .25)
    end)
    frame:SetScript("OnMouseDown", function() held = false end)
    frame:SetScript("OnMouseUp", function(_, button)
        if button == "LeftButton" and not held and spec.background then spec.background() end
    end)
    frame:SetScript("OnDragStart", function()
        held = true
        if canvas.zoom == 1 or (spec.busy and spec.busy()) then return end
        local x0, y0 = GetCursorPosition()
        local px, py, rx, ry = panX, panY, roomX, roomY
        local scale = frame:GetEffectiveScale()
        pan = { px, py }
        frame:SetScript("OnUpdate", function()
            if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then Stop(); return end
            local cx, cy = GetCursorPosition()
            if rx > 0 then pan[1] = math.max(-1, math.min(1, px + (cx - x0) / scale / rx)) end
            if ry > 0 then pan[2] = math.max(-1, math.min(1, py + (cy - y0) / scale / ry)) end
            spec.repaint()
        end)
    end)
    frame:SetScript("OnDragStop", Stop)
    frame:SetScript("OnHide", Stop)
    return canvas
end

---------------------------------------------------------------------------
-- Element palette
---------------------------------------------------------------------------
-- items: { { id, name, group, icon } }; spec: select(id), add(id), bind(button, id)
function V.Palette(w, parent, x, y, width, height, items, spec)
    local panel = U.Panel(parent, x, y, width, height)
    U.Section(panel, "Elements", 12, 10, width - 24)
    local hint = U.Text(panel, "Drag onto the preview. Drag an element back here to remove it.", "supporting", 12, 38, width - 24)
    local top = 46 + math.max(30, math.ceil(hint:GetStringHeight() or 30))
    local scroll, body = C.Scroll(w.ctx, panel)
    U.Place(scroll, panel, 6, top, width - 26, height - top - 8)
    local rowW = width - 26
    local rows, headers = {}, {}
    for _, item in ipairs(items) do
        local id = item[1]
        headers[item[3]] = headers[item[3]] or U.Text(body, item[3], "supporting", 6, 0, rowW - 8)
        local row = CreateFrame("Button", nil, body)
        local skin = C.RowState(w.ctx, row)
        local grip = C.DragHandle(w.ctx, row, 22); grip:SetPoint("LEFT", 2, 0)
        spec.bind(grip, id)
        local icon = row:CreateTexture(nil, "ARTWORK")
        icon:SetSize(20, 20); icon:SetPoint("LEFT", 26, 0); icon:SetTexture(item[4])
        local label = U.Text(row, item[2], "body", 52, 5, rowW - 86)
        local note = U.Text(row, "", "supporting", 52, 22, rowW - 58)
        local add = U.Button(row, "+", rowW - 30, 4, 28, function() spec.add(id) end, "secondary", 26)
        row:SetScript("OnClick", function() spec.select(id) end)
        spec.bind(row, id)
        rows[id] = { frame = row, skin = skin, icon = icon, label = label, note = note, add = add }
    end
    local drop = Ring(w.ctx, panel, 0)
    drop:SetFrameLevel(panel:GetFrameLevel() + 40)
    local palette = { frame = panel, highlight = function(on) drop:SetShown(on == true) end }
    -- state(id) -> present (bool), note text or nil
    function palette:Paint(state, selected)
        local at, shown = 0, {}
        for _, item in ipairs(items) do
            local row, header = rows[item[1]], headers[item[3]]
            if not shown[header] then
                shown[header] = true
                if at > 0 then at = at + 8 end
                U.Place(header, body, 6, at, rowW - 8)
                at = at + math.max(16, math.ceil(header:GetStringHeight() or 16)) + 6
            end
            local present, text = state(item[1])
            row.skin:SetSelected(item[1] == selected)
            row.add:SetShown(not present)
            row.note:SetShown(text ~= nil)
            row.note:SetText(text or "")
            row.label:SetWidth(present and rowW - 58 or rowW - 86)
            row.label:SetAlpha(present and 1 or .72)
            row.icon:SetAlpha(present and 1 or .72)
            local labelH = math.max(16, math.ceil(row.label:GetStringHeight() or 16))
            local h = labelH + 14
            if text then
                U.Place(row.note, row.frame, 52, labelH + 7, rowW - 58)
                h = h + math.max(14, math.ceil(row.note:GetStringHeight() or 14))
            end
            h = math.max(34, h)
            U.Place(row.frame, body, 0, at, rowW, h)
            at = at + h + 2
        end
        body:SetHeight(math.max(1, at))
    end
    return palette
end

---------------------------------------------------------------------------
-- A scrolling inspector page: controls stacked top to bottom, hidden ones leaving no gap
---------------------------------------------------------------------------
function V.Stack(w, parent, x, y, width, height)
    local scroll, body = C.Scroll(w.ctx, parent)
    U.Place(scroll, parent, x, y, width, height)
    local items = {}
    local stack = { scroll = scroll, body = body, width = width }
    local function Add(frame, h, shown, isText)
        items[#items + 1] = { frame = frame, height = h, shown = shown, text = isText }
        return frame
    end
    function stack:Add(frame, h, shown) return Add(frame, h, shown) end
    function stack:Frame(h, shown) return Add(CreateFrame("Frame", nil, body), h, shown) end
    function stack:Text(text, role, shown)
        local fs = U.Text(body, text, role or "supporting", 0, 0, width - 4)
        return Add(fs, nil, shown, true)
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
    end
    function stack:Reveal(frame)
        scroll:RefreshLayout()
        local top, target = body:GetTop(), frame:GetTop()
        if not top or not target then return end
        local last = math.max(0, body:GetHeight() - scroll:GetHeight())
        scroll:SetVerticalScroll(math.max(0, math.min(last, top - target - 20)))
    end
    function stack:SetShown(on) scroll:SetShown(on) end
    return stack
end

---------------------------------------------------------------------------
-- Illustrated presets: a card per name with the feature's own miniature
---------------------------------------------------------------------------
function V.PresetStrip(parent, x, y, width, names, columns, cardHeight, paintArt, pick)
    local cardW = math.floor((width - (columns - 1) * 8) / columns)
    local strip = {}
    for i, name in ipairs(names) do
        local card = U.Card(parent, x + ((i - 1) % columns) * (cardW + 8), y + math.floor((i - 1) / columns) * (cardHeight + 6),
            cardW, cardHeight, function() pick(name) end)
        local art = CreateFrame("Frame", nil, card)
        U.Place(art, card, 6, 5, cardW - 12, cardHeight - 28)
        art:SetClipsChildren(true)
        local label = U.Text(card, name, "controlLabel", 6, cardHeight - 22, cardW - 12)
        label:SetJustifyH("CENTER")
        strip[name] = { card = card, label = label, paint = paintArt(art, cardW - 12, cardHeight - 28) }
    end
    return strip
end
