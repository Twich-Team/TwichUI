-- TwichUI Unlock Mode: the full-screen editor. The gameplay screen is the canvas: a harmless proxy sits over each
-- element at its real place; dragging, nudging and the inspector change the draft (Draft.lua) and nothing else until
-- Save & Lock. It never casts, uses, targets or clicks anything, and never touches a protected frame itself.
--
--   R.Unlock.Open(id)   out of combat; closes the settings window; id (optional) starts selected. Returns true, or false and why.
--   R.Unlock.Close()    discards the draft (the editor's Cancel)
-- Combat hides the editor and keeps the draft in memory; it comes back after combat and still saves nothing by itself.
-- A profile change discards the draft.

local R = TwichUI
local U, D, C = R.Unlock, R.DesignTheme, R.DesignComponents

local root, ctx, draft, toolbar, browser, inspector, gridLayer, guideLayer, linkLayer, status
local links = {}
local proxies, gridLines, guideLines, rows = {}, {}, {}, {}
local selection, hidden = {}, {}
local drag, suspended, confirmCancel, settling
local picking    -- the element waiting for an anchor target to be clicked
local toolbarLow
local options = { grid = true, snap = true, gridSize = 16, preview = true }
local GRID_SIZES = { 8, 16, 32 }
local Refresh, RefreshInspector, Close, Uncover, Tip, Veil   -- (below)

local function InCombat() return InCombatLockdown and InCombatLockdown() end
local function Screen() return UIParent:GetWidth(), UIParent:GetHeight() end

-- what the line under the toolbar says when there is nothing more pressing
local HINT = "Drag or arrow keys to move (Shift for 10)  \194\183  Shift+click selects several  \194\183  Shift+right-click hides"

local function Say(text, role)
    if not status then return end
    if not text or text == "" then text = HINT end
    status:SetText(text)
    status:SetTextColor(ctx:Color(role or "supportText"))
end

local function Selected(id)
    for i, s in ipairs(selection) do if s == id then return i end end
end

local function Elements()
    local out = {}
    for _, spec in ipairs(U.Elements()) do
        if draft and draft.values[spec.id] then out[#out + 1] = spec end
    end
    return out
end

local function CanAnchor(source, target)
    return target ~= source and draft:Target(target) ~= nil and not U.Cycles(draft.anchors, source, target)
end

local function TargetName(id)
    local _, _, name = U.ScreenTarget(id)
    local spec = not name and U.Get(id)
    return name or spec and spec.name
end

local function PickAnchor(source)
    picking = source
    if ctx then ctx:ClosePopovers() end
    Say(source and ("Click an element or a screen edge to anchor " .. U.Get(source).name .. " to. Esc cancels.") or "")
    Refresh()
end

-- The click that follows the Anchor button chooses the target, on the screen or in the element list.
local function Picked(target)
    local source = picking
    if target == source then PickAnchor(nil) return end
    if not CanAnchor(source, target) then
        Say("That would anchor them to each other.", "warning")
        return
    end
    picking = nil
    draft:Mark()
    local ok = draft:Anchor(source, target)
    if ok then Say(U.Get(source).name .. " is anchored to " .. TargetName(target) .. ".", "success")
    else Say("That can't be linked.", "warning") end
    Refresh()
end

local function Select(id, add)
    if picking then
        if id then Picked(id) else PickAnchor(nil) end
        return
    end
    if not add then selection = {} end
    if id then
        local at = Selected(id)
        if at and add then
            table.remove(selection, at)
        elseif not at then
            selection[#selection + 1] = id
            local group = draft:GroupOf(id)
            if group then
                for _, member in ipairs(group) do
                    if draft.values[member] and not Selected(member) then selection[#selection + 1] = member end
                end
            end
        end
    end
    confirmCancel = false
    Say("")
    if id and #selection == 1 and not drag then Uncover(id) end
    Refresh()
end

local DASH, GAP = 8, 5

-- A border of four edges. Paint(role, alpha, thickness[, width, height]): with a size it is drawn dashed.
local function Edge(parent, role, alpha, thickness)
    local lines, dashes = {}, {}
    for i = 1, 4 do lines[i] = parent:CreateTexture(nil, "OVERLAY", nil, 5) end
    local function Paint(r, a, t, w, h)
        local red, green, blue = ctx:Color(r)
        local used = 0
        for i, line in ipairs(lines) do
            line:SetColorTexture(red, green, blue, a)
            line:ClearAllPoints()
            line:SetShown(not w)
            if i <= 2 then
                local side = i == 1 and "TOP" or "BOTTOM"
                line:SetPoint(side .. "LEFT") line:SetPoint(side .. "RIGHT") line:SetHeight(t)
            else
                local side = i == 3 and "LEFT" or "RIGHT"
                line:SetPoint("TOP" .. side) line:SetPoint("BOTTOM" .. side) line:SetWidth(t)
            end
        end
        if w then
            for i = 1, 4 do
                local across = i <= 2
                local length = across and w or h
                local corner = i == 2 and "BOTTOMLEFT" or i == 4 and "TOPRIGHT" or "TOPLEFT"
                for at = 0, length - 1, DASH + GAP do
                    used = used + 1
                    local d = dashes[used] or parent:CreateTexture(nil, "OVERLAY", nil, 5)
                    dashes[used] = d
                    local size = math.min(DASH, length - at)
                    d:SetColorTexture(red, green, blue, a)
                    d:ClearAllPoints()
                    d:SetSize(across and size or t, across and t or size)
                    d:SetPoint(corner, across and at or 0, across and 0 or -at)
                    d:Show()
                end
            end
        end
        for i = used + 1, #dashes do dashes[i]:Hide() end
    end
    Paint(role, alpha, thickness)
    return Paint
end

-- The cursor in the editor's own coordinates: offsets from the screen's centre.
local function Cursor()
    local x, y = GetCursorPosition()
    local s = root:GetEffectiveScale()
    local w, h = Screen()
    return x / s - w / 2, y / s - h / 2
end

-- The client can leave text built or shown under a hidden or unplaced frame without a screen position, so it draws
-- nothing although its anchors are sound (seen on Forever: the toolbar's words were blank). Setting the same anchors
-- again asks it to lay them out; done on the next frame, as TwichUI_Settings' U.Settle does.
local function Reanchor(node)
    if node:IsObjectType("Line") then return end
    local count = node:GetNumPoints()
    if count == 0 or node:GetRect() then return end
    local points = {}
    for i = 1, count do
        local point, to, relative, x, y = node:GetPoint(i)
        points[i] = { point, to or node:GetParent(), relative, x, y }
    end
    node:ClearAllPoints()
    for _, p in ipairs(points) do node:SetPoint(p[1], p[2], p[3], p[4], p[5]) end
end
local function Walk(node)
    Reanchor(node)
    for _, region in ipairs({ node:GetRegions() }) do
        if region:IsShown() then Reanchor(region) end
    end
    for _, child in ipairs({ node:GetChildren() }) do
        if child:IsShown() then Walk(child) end
    end
end
local function Settle()
    if settling then return end
    settling = true
    C_Timer.After(0, function()
        settling = false
        if root:IsVisible() then Walk(root) end
    end)
end

-- The toolbar sits at the top; it can be sent to the bottom so nothing stays out of reach behind it.
local function DockToolbar(low)
    toolbarLow = low
    toolbar:ClearAllPoints()
    if low then toolbar:SetPoint("BOTTOM", root, "BOTTOM", 0, 40) else toolbar:SetPoint("TOP", root, "TOP", 0, -12) end
    status:ClearAllPoints()
    if low then status:SetPoint("BOTTOM", toolbar, "TOP", 0, 6) else status:SetPoint("TOP", toolbar, "BOTTOM", 0, -6) end
    Settle()
end

-- Picking an element the toolbar covers moves the toolbar to the other end.
function Uncover(id)
    local v = draft and draft.values[id]
    if not v then return end
    local _, h = Screen()
    local w, th = toolbar:GetSize()
    local center = toolbarLow and (-h / 2 + 40 + th / 2) or (h / 2 - 12 - th / 2)
    local x = toolbar:GetCenter()
    x = x and (x - root:GetWidth() / 2) or 0
    if math.abs(v.x - x) < (v.w + w) / 2 and math.abs(v.y - center) < (v.h + th) / 2 then DockToolbar(not toolbarLow) end
end

---------------------------------------------------------------------------
-- Guides and grid
---------------------------------------------------------------------------
local function ShowGuides(list)
    for i = 1, math.max(#guideLines, #list) do
        local line, g = guideLines[i], list[i]
        if not line then line = guideLayer:CreateTexture(nil, "OVERLAY") guideLines[i] = line end
        if not g then
            line:Hide()
        else
            local r, gr, b = ctx:Color("focus")
            line:SetColorTexture(r, gr, b, 0.95)
            line:ClearAllPoints()
            if g.axis == "x" then
                line:SetPoint("TOP", root, "TOP", g.at, 0) line:SetPoint("BOTTOM", root, "BOTTOM", g.at, 0) line:SetWidth(1)
            else
                line:SetPoint("LEFT", root, "LEFT", 0, g.at) line:SetPoint("RIGHT", root, "RIGHT", 0, g.at) line:SetHeight(1)
            end
            line:Show()
        end
    end
end

local function DrawGrid()
    local used = 0
    local function Line(vertical, at, alpha)
        used = used + 1
        local line = gridLines[used]
        if not line then line = gridLayer:CreateTexture(nil, "BACKGROUND") gridLines[used] = line end
        local r, g, b = ctx:Color("agedBrass")
        line:SetColorTexture(r, g, b, alpha)
        line:ClearAllPoints()
        if vertical then
            line:SetPoint("TOP", root, "TOP", at, 0) line:SetPoint("BOTTOM", root, "BOTTOM", at, 0) line:SetWidth(1)
        else
            line:SetPoint("LEFT", root, "LEFT", 0, at) line:SetPoint("RIGHT", root, "RIGHT", 0, at) line:SetHeight(1)
        end
        line:Show()
    end
    if options.grid then
        local w, h = Screen()
        -- every other line of a fine grid is drawn, so it stays quiet; snapping uses the chosen size
        local step = options.gridSize < 16 and options.gridSize * 4 or options.gridSize * 2
        for at = step, w / 2, step do Line(true, at, 0.1) Line(true, -at, 0.1) end
        for at = step, h / 2, step do Line(false, at, 0.1) Line(false, -at, 0.1) end
        Line(true, 0, 0.45) Line(false, 0, 0.45)
    end
    for i = used + 1, #gridLines do gridLines[i]:Hide() end
end

---------------------------------------------------------------------------
-- Dragging and resizing
---------------------------------------------------------------------------
local function ResizeField(spec)
    for _, key in ipairs({ "scale", "frameScale", "size", "iconSize", "restWidth", "width" }) do
        for _, f in ipairs(spec.fields) do
            if f.key == key then return f end
        end
    end
end

local function DragUpdate()
    if not drag then return end
    local cx, cy = Cursor()
    local v = draft.values[drag.id]
    if drag.field then
        local from = math.max(8, math.sqrt((drag.px - drag.x) ^ 2 + (drag.py - drag.y) ^ 2))
        local to = math.sqrt((cx - drag.x) ^ 2 + (cy - drag.y) ^ 2)
        if math.abs(to - from) < 2 and not drag.moved then return end
        if not drag.moved then draft:Mark() drag.moved = true end
        draft:SetField(drag.id, drag.field.key, drag.value * to / from)
        Refresh()
        return
    end
    local dx, dy = cx - drag.px, cy - drag.py
    if not drag.moved then
        if math.abs(dx) < 2 and math.abs(dy) < 2 then return end
        draft:Mark()
        drag.moved = true
    end
    local x, y, guides = drag.x + dx, drag.y + dy, {}
    if options.snap and not IsAltKeyDown() then
        local others = {}
        for _, spec in ipairs(Elements()) do
            local o = draft.values[spec.id]
            local a = draft.anchors[spec.id]
            if not Selected(spec.id) and not hidden[spec.id] and not (a and Selected(a.to)) then others[#others + 1] = o end
        end
        x, y, guides = U.Snap(x, y, v.w, v.h, others, { grid = true, gridSize = options.gridSize })
    end
    draft:Nudge(selection, U.Round(x) - v.x, U.Round(y) - v.y)
    ShowGuides(guides)
    Refresh()
end
if R.Perf then DragUpdate = R.Perf.Wrap("unlock.drag", DragUpdate) end

local function DragStart(id, field)
    local v = draft.values[id]
    local px, py = Cursor()
    drag = { id = id, px = px, py = py, x = v.x, y = v.y, field = field, value = field and v[field.key] }
    root:SetScript("OnUpdate", DragUpdate)
end

local function DragStop()
    if not drag then return end
    drag = nil
    root:SetScript("OnUpdate", nil)
    ShowGuides({})
    Refresh()
end

---------------------------------------------------------------------------
-- Proxies
---------------------------------------------------------------------------
local HANDLES = { "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }

-- Out of the way until the eye or "Show hidden" brings it back, or Unlock Mode is opened again. Only this session.
local function Hide(id)
    hidden[id] = true
    local at = Selected(id)
    if at then table.remove(selection, at) end
    if picking == id then picking = nil end
    local p = proxies[id]
    if p then p.hover = false end
    Refresh()
    Say(U.Get(id).name .. " is hidden while you arrange. Its eye in Elements brings it back.")
end

local function NewProxy(spec)
    local p = CreateFrame("Button", nil, root)
    p:SetFrameLevel(root:GetFrameLevel() + 10)
    p:RegisterForClicks("AnyUp")
    p.id = spec.id
    p.fill = p:CreateTexture(nil, "BACKGROUND")
    p.fill:SetAllPoints()
    p.art = CreateFrame("Frame", nil, p)
    p.art:SetPoint("TOPLEFT")
    p.art:SetSize(1, 1)
    p.art:SetFrameLevel(p:GetFrameLevel() + 1)
    if spec.preview then
        local ok, made = pcall(spec.preview, p.art)
        if ok then p.preview = made else R.Fault("unlock preview", made) end
    end
    p.over = CreateFrame("Frame", nil, p)
    p.over:SetAllPoints()
    p.over:SetFrameLevel(p:GetFrameLevel() + 30)   -- above the whole of a sample
    p.edge = Edge(p.over, "agedBrass", 0.7, 1)
    p.label = C.Text(ctx, p.over, "supporting", spec.name, "titleText")
    p.label:SetPoint("BOTTOM", p, "TOP", 0, 3)
    p.label:SetWordWrap(false)
    p.tag = C.Text(ctx, p.over, "supporting", "", "supportText")
    p.tag:SetPoint("CENTER", p, "CENTER")
    p.tag:SetWordWrap(false)
    p.handles = {}
    local field = ResizeField(spec)
    if field then
        for _, point in ipairs(HANDLES) do
            local h = CreateFrame("Button", nil, p.over)
            h:SetSize(10, 10)
            h:SetPoint("CENTER", p, point)
            local t = h:CreateTexture(nil, "OVERLAY")
            t:SetAllPoints()
            t:SetColorTexture(ctx:Color("focus"))
            h:SetScript("OnMouseDown", function(_, button)
                if button == "LeftButton" then DragStart(spec.id, field) end
            end)
            h:SetScript("OnMouseUp", DragStop)
            p.handles[#p.handles + 1] = h
        end
    end
    p:SetScript("OnMouseDown", function(_, button)
        if button == "RightButton" and IsShiftKeyDown() then Hide(spec.id) return end
        if button ~= "LeftButton" then return end
        if picking then Picked(spec.id) return end
        local add = IsShiftKeyDown()
        if add or not Selected(spec.id) then Select(spec.id, add) end
        if Selected(spec.id) and not draft:Locked(spec.id) then DragStart(spec.id) end
    end)
    p:SetScript("OnMouseUp", DragStop)
    p:SetScript("OnEnter", function() p.hover = true Refresh(true) end)
    p:SetScript("OnLeave", function() p.hover = false Refresh(true) end)
    proxies[spec.id] = p
    return p
end

---------------------------------------------------------------------------
-- What follows what: an arrow from the chosen or hovered element to the point it is anchored to
---------------------------------------------------------------------------
local function Link(i)
    local link = links[i]
    if link then return link end
    link = { dot = linkLayer:CreateTexture(nil, "OVERLAY") }
    link.dot:SetSize(8, 8)
    for n = 1, 3 do
        link[n] = linkLayer:CreateLine(nil, "OVERLAY")
        link[n]:SetThickness(2)
    end
    links[i] = link
    return link
end

local function Segment(line, x1, y1, x2, y2)
    line:SetStartPoint("CENTER", root, x1, y1)
    line:SetEndPoint("CENTER", root, x2, y2)
    line:Show()
end

-- Returns the targets an arrow points at, so their outlines can answer.
local function DrawLinks()
    local used, targets = 0, {}
    for _, spec in ipairs(Elements()) do
        local id, a, p = spec.id, draft.anchors[spec.id], proxies[spec.id]
        local t = a and draft:Target(a.to)
        if t and linkLayer.CreateLine and not hidden[id] and (Selected(id) or p and p.hover) then
            used = used + 1
            targets[a.to] = true
            local v, link = draft.values[id], Link(used)
            local x1, y1 = v.x, v.y
            local x2, y2 = U.PointOf(t.x, t.y, t.w, t.h, a.rel)
            local r, g, b = ctx:Color("success")
            link.dot:SetColorTexture(r, g, b, 1)
            link.dot:ClearAllPoints()
            link.dot:SetPoint("CENTER", root, "CENTER", x2, y2)
            link.dot:Show()
            local angle = math.atan2(y2 - y1, x2 - x1)
            for n, turn in ipairs({ 0, 2.6, -2.6 }) do
                link[n]:SetColorTexture(r, g, b, 1)
                if n == 1 then Segment(link[n], x1, y1, x2, y2)
                else Segment(link[n], x2, y2, x2 + math.cos(angle + turn) * 14, y2 + math.sin(angle + turn) * 14) end
            end
        end
    end
    for i = used + 1, #links do
        links[i].dot:Hide()
        for n = 1, 3 do links[i][n]:Hide() end
    end
    return targets
end

-- While an anchor is being picked, the screen's edges and centre are targets too.
local edgeButtons = {}
local function PaintEdges()
    if not picking then
        for _, b in ipairs(edgeButtons) do b:Hide() end
        return
    end
    for i, s in ipairs(U.SCREEN) do
        local b = edgeButtons[i]
        if not b then
            local id, point = s[1], s[2]
            b = C.Button(ctx, root, s[3], 128, "primary", function() if picking then Picked(id) end end, 26)
            b:SetFrameLevel(root:GetFrameLevel() + 60)
            b:SetPoint(point, root, point, 0, 0)
            edgeButtons[i] = b
        end
        b:Show()
    end
end

local function PaintProxies()
    for _, spec in ipairs(Elements()) do
        if not proxies[spec.id] then NewProxy(spec) end
    end
    local targets = DrawLinks()
    PaintEdges()
    for _, spec in ipairs(Elements()) do
        local p = proxies[spec.id] or NewProxy(spec)
        local v = draft.values[spec.id]
        p:SetShown(not hidden[spec.id])
        local wide, tall = math.max(12, v.w), math.max(12, v.h)
        p:SetSize(wide, tall)
        p:ClearAllPoints()
        p:SetPoint("CENTER", root, "CENTER", v.x, v.y)
        local shown = p.preview and options.preview
        p.art:SetShown(shown and true or false)
        if shown then
            local ok, err = pcall(p.preview.Update, p.preview, v)
            if not ok then R.Fault("unlock preview", err) p.preview = nil p.art:Hide() end
        end
        local owner = U.Owner(spec)
        local chosen = Selected(spec.id)
        -- the chosen element comes above the others stacked with it
        local level = root:GetFrameLevel() + (chosen and 24 or 10)
        if p:GetFrameLevel() ~= level then
            p:SetFrameLevel(level)
            p.art:SetFrameLevel(level + 1)
            p.over:SetFrameLevel(level + 30)
        end
        local off = spec.enabled and not spec.enabled()
        local r, g, b = ctx:Color("windowBackground")
        p.fill:SetColorTexture(r, g, b, shown and 0.05 or 0.7)
        local candidate = picking and picking ~= spec.id and CanAnchor(picking, spec.id)
        -- the hovered and the selected element are dashed
        if candidate then p.edge(p.hover and "titleText" or "success", 1, p.hover and 3 or 2, p.hover and wide, p.hover and tall)
        elseif targets[spec.id] then p.edge("success", 1, 2)
        elseif owner.locked and chosen then p.edge("supportText", 1, 2, wide, tall)
        elseif owner.locked and p.hover then p.edge("supportText", 1, 2, wide, tall)
        elseif owner.locked then p.edge("supportText", 0.8, 1)
        elseif chosen then p.edge("focus", 1, 2, wide, tall)
        elseif p.hover then p.edge("titleText", 1, 2, wide, tall)
        else p.edge("agedBrass", 0.75, 1) end
        p.art:SetAlpha((off or owner.locked or picking and picking ~= spec.id and not candidate) and 0.45 or 1)
        local link = draft.anchors[spec.id]
        local to = link and TargetName(link.to)
        local anchored = to and "Anchored to " .. to
        local named = chosen ~= nil or candidate or p.hover == true or owner.locked
        p.label:SetShown(named or anchored ~= nil)
        -- at rest an anchored element only says what it follows
        p.label:SetText(not named and anchored
            or spec.name .. (owner.locked and "  ·  " .. owner.position or anchored and "  ·  " .. anchored or ""))
        p.tag:SetText(off and "Turned off" or (not shown and spec.name) or "")
        for _, h in ipairs(p.handles) do h:SetShown(not picking and chosen ~= nil and #selection == 1) end
    end
    for id, p in pairs(proxies) do
        if not draft.values[id] then p:Hide() end
    end
end

---------------------------------------------------------------------------
-- Toolbar, element list, inspector
---------------------------------------------------------------------------
local function Panel(w, h)
    local f = C.Panel(ctx, root, true)
    f:SetSize(w, h)
    f:SetFrameLevel(root:GetFrameLevel() + 80)
    f:EnableMouse(true)
    return f
end

local function Draggable(f)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
end

function Tip(button, title, text)
    C.Tooltip(ctx, button, { width = 240, title = title, text = text })
end

local function IconButton(parent, glyph, title, text, click)
    local b = C.Button(ctx, parent, "", 32, "neutral", click, 30)
    local art = b:CreateTexture(nil, "OVERLAY")
    art:SetTexture(D.Utility(glyph, "brass"))
    art:SetSize(18, 18)
    art:SetPoint("CENTER")
    b.glyph = art
    b:HookScript("OnEnable", function() art:SetAlpha(1) end)
    b:HookScript("OnDisable", function() art:SetAlpha(0.35) end)
    Tip(b, title, text)
    return b
end

local function Save()
    draft:Rebase()
    local ok, result = draft:Commit()
    if not ok then
        Say(result == "combat" and "You're in combat. Nothing was saved." or result == "profile"
            and "The profile changed. Nothing was saved." or "Something couldn't be saved. /tui diagnostics has the error.", "error")
        return false
    end
    Close()
    R.Print(result > 0 and "Layout saved and locked." or "Nothing changed. Interface locked.")
    return true
end

local function Cancel()
    if draft:Dirty() and not confirmCancel then
        confirmCancel = true
        Say("Unsaved changes. Press Cancel (or Esc) again to discard them.", "warning")
        return
    end
    Close()
end

local function BuildToolbar()
    toolbar = Panel(794, 52)
    Draggable(toolbar)
    local x = 12
    local function Put(b, w, gap)
        b:SetPoint("LEFT", x, 0)
        x = x + w + (gap or 6)
        return b
    end
    toolbar.list = Put(IconButton(toolbar, "layers", "Elements", "Show or hide the element list.", function()
        browser:SetShown(not browser:IsShown())
    end), 32, 12)
    toolbar.grid = Put(C.Button(ctx, toolbar, "Grid", 58, "neutral", function()
        options.grid = not options.grid
        DrawGrid() Refresh()
    end, 30), 58)
    toolbar.size = Put(C.Button(ctx, toolbar, "16", 40, "neutral", function()
        for i, size in ipairs(GRID_SIZES) do
            if size == options.gridSize then options.gridSize = GRID_SIZES[i % #GRID_SIZES + 1] break end
        end
        DrawGrid() Refresh()
    end, 30), 40)
    Tip(toolbar.size, "Grid size", "Screen units between grid lines that elements snap to.")
    toolbar.snap = Put(C.Button(ctx, toolbar, "Snap", 60, "neutral", function()
        options.snap = not options.snap
        Refresh()
    end, 30), 60, 12)
    Tip(toolbar.snap, "Snapping", "Snap to the grid and to other elements' edges. Hold Alt while dragging to place freely.")
    toolbar.preview = Put(C.Button(ctx, toolbar, "Preview", 84, "neutral", function()
        options.preview = not options.preview
        Refresh()
    end, 30), 84, 12)
    Tip(toolbar.preview, "Preview", "Show each element as it looks in play, with sample content, or as a plain placement box.")
    toolbar.undo = Put(IconButton(toolbar, "undo", "Undo", "Ctrl+Z", function() draft:Undo() Refresh() end), 32)
    toolbar.redo = Put(IconButton(toolbar, "redo", "Redo", "Ctrl+Y", function() draft:Redo() Refresh() end), 32)
    toolbar.reset = Put(IconButton(toolbar, "reset", "Reset", "Put the selected elements back to their default place.", function()
        if #selection == 0 then return end
        draft:Mark()
        for _, id in ipairs(selection) do draft:Reset(id) end
        Refresh()
    end), 32, 6)
    toolbar.dock = Put(IconButton(toolbar, "move_down", "Move toolbar", "Send the toolbar to the other end of the screen.", function()
        DockToolbar(not toolbarLow)
    end), 32, 12)
    toolbar.cancel = C.Button(ctx, toolbar, "Cancel", 92, "neutral", Cancel, 30)
    toolbar.save = C.Button(ctx, toolbar, "Save & Lock", 130, "primary", Save, 30)
    toolbar.save:SetPoint("RIGHT", -12, 0)
    toolbar.cancel:SetPoint("RIGHT", toolbar.save, "LEFT", -6, 0)
    status = C.Text(ctx, toolbar, "supporting", "", "supportText")
    status:SetJustifyH("CENTER")
    status:SetWordWrap(false)
    status:SetShadowOffset(1, -1)
    status:SetShadowColor(0, 0, 0, 1)
    DockToolbar(false)
end

local function BuildBrowser()
    browser = Panel(306, 100)
    browser:SetPoint("LEFT", root, "LEFT", 14, 40)
    Draggable(browser)
    local title = C.Text(ctx, browser, "sectionTitle", "Elements", "titleText")
    title:SetPoint("TOPLEFT", 14, -12)
    local y = 40
    local category
    for _, spec in ipairs(Elements()) do
        if spec.category ~= category then
            category = spec.category
        end
        local off = spec.enabled and not spec.enabled()
        local row = C.Button(ctx, browser, spec.name .. (off and "  (off)" or ""), 246, "nav", function()
            hidden[spec.id] = nil
            Select(spec.id, IsShiftKeyDown())
        end, 26)
        row:SetPoint("TOPLEFT", 8, -y)
        local path = R.Icons and R.Icons.Path(spec.icon, 32)
        if path then row:SetIcon(path) end
        local eye = IconButton(browser, "preview", "Show in editor", "Hide this element's outline while you arrange others.", function()
            hidden[spec.id] = not hidden[spec.id] or nil
            local at = hidden[spec.id] and Selected(spec.id)
            if at then table.remove(selection, at) end
            Refresh()
        end)
        eye:SetSize(28, 26)
        eye:SetPoint("TOPLEFT", 268, -y)
        rows[#rows + 1] = { id = spec.id, row = row, eye = eye }
        y = y + 28
    end
    browser.showHidden = C.Button(ctx, browser, "Show hidden", 282, "neutral", function()
        for id, why in pairs(hidden) do if why == true then hidden[id] = nil end end
        Refresh()
        Say("")
    end, 26)
    browser.showHidden:SetPoint("TOPLEFT", 8, -(y + 4))
    browser.low = y
end

-- The inspector's controls are made once and shown as the selection needs them.
local pool = { fields = {} }

local function NumberBox(parent, width, apply)
    local box = C.Input(ctx, parent, width, "", nil)
    local function Commit()
        local n = tonumber(box:GetText())
        if n and box.shown ~= box:GetText() then box.shown = box:GetText() apply(n) end
    end
    box:HookScript("OnEnterPressed", Commit)
    box:HookScript("OnEditFocusLost", Commit)
    function box:Show_(value)
        if self:HasFocus() then return end
        self.shown = tostring(value)
        self:SetText(self.shown)
    end
    return box
end

local function Label(parent, text)
    return C.Text(ctx, parent, "supporting", text, "supportText")
end

local function Change(fn)
    if not draft or #selection == 0 then return end
    draft:Mark(pool.key)
    pool.key = nil
    fn(selection[1])
    Refresh()
end

local POINT_LABEL = { TOPLEFT = "Top left", TOP = "Top", TOPRIGHT = "Top right", LEFT = "Left", CENTER = "Center",
    RIGHT = "Right", BOTTOMLEFT = "Bottom left", BOTTOM = "Bottom", BOTTOMRIGHT = "Bottom right" }
local function PointOptions()
    local out = {}
    for _, p in ipairs(U.POINTS) do out[#out + 1] = { label = POINT_LABEL[p], value = p } end
    return out
end

local function BuildInspector()
    inspector = Panel(286, 200)
    inspector:SetPoint("RIGHT", root, "RIGHT", -14, 40)
    Draggable(inspector)
    pool.title = C.Text(ctx, inspector, "sectionTitle", "", "titleText")
    pool.title:SetPoint("TOPLEFT", 14, -12)
    pool.hide = C.Button(ctx, inspector, "Hide", 60, "neutral", function()
        if #selection == 1 then Hide(selection[1]) end
    end, 24)
    pool.hide:SetPoint("TOPRIGHT", -12, -9)
    Tip(pool.hide, "Hide", "Take it out of the way while you arrange what is under it. Shift+right-click does the same.")
    pool.owner = Label(inspector, "")
    pool.note = Label(inspector, "")
    pool.note:SetWordWrap(true)
    pool.note:SetWidth(258)

    local one = C.Frame(ctx, "Frame", inspector)
    one:SetSize(286, 10)
    pool.one = one
    pool.xLabel = Label(one, "X")
    pool.xLabel:SetPoint("TOPLEFT", 14, -8)
    pool.x = NumberBox(one, 76, function(n) Change(function(id)
        local a = draft.anchors[id]
        if a then draft:SetAnchorOffset(id, n, nil) else draft:MoveTo(id, n, draft.values[id].y) end
    end) end)
    pool.x:SetPoint("TOPLEFT", 56, 0)
    pool.yLabel = Label(one, "Y")
    pool.yLabel:SetPoint("TOPLEFT", 156, -8)
    pool.y = NumberBox(one, 76, function(n) Change(function(id)
        local a = draft.anchors[id]
        if a then draft:SetAnchorOffset(id, nil, n) else draft:MoveTo(id, draft.values[id].x, n) end
    end) end)
    pool.y:SetPoint("TOPLEFT", 196, 0)

    pool.anchorLabel = Label(one, "")
    pool.anchorLabel:SetPoint("TOPLEFT", 14, -44)
    pool.anchor = C.Button(ctx, one, "Anchor", 166, "neutral", function()
        if #selection == 1 then PickAnchor(not picking and selection[1] or nil) end
    end, 30)
    pool.anchor:SetPoint("TOPLEFT", 14, -62)
    Tip(pool.anchor, "Anchor", "Then click the element this one should follow.")
    pool.unlink = C.Button(ctx, one, "Unlink", 86, "neutral", function()
        picking = nil
        Change(function(id) draft:Anchor(id, nil) end)
    end, 30)
    pool.unlink:SetPoint("TOPLEFT", 186, -62)
    local function Point(key)
        return function(value)
            Change(function(id)
                local a = draft.anchors[id]
                if not a then return end
                draft:Anchor(id, a.to, key == "point" and value or a.point, key == "rel" and value or a.rel)
            end)
        end
    end
    pool.pointLabel = Label(one, "This element's")
    pool.pointLabel:SetPoint("TOPLEFT", 14, -102)
    pool.point = C.Dropdown(ctx, one, 125, PointOptions(), "BOTTOM", Point("point"))
    pool.point:SetPoint("TOPLEFT", 14, -120)
    pool.relLabel = Label(one, "To the target's")
    pool.relLabel:SetPoint("TOPLEFT", 147, -102)
    pool.rel = C.Dropdown(ctx, one, 125, PointOptions(), "TOP", Point("rel"))
    pool.rel:SetPoint("TOPLEFT", 147, -120)

    local many = C.Frame(ctx, "Frame", inspector)
    many:SetSize(286, 150)
    pool.many = many
    Label(many, "Align to the first one picked"):SetPoint("TOPLEFT", 14, 0)
    local x = 14
    for _, a in ipairs({ { "align_left", "left", "Align left edges" }, { "align_center", "centerX", "Center on one column" },
        { "align_right", "right", "Align right edges" }, { "move_up", "top", "Align top edges" },
        { "fit", "centerY", "Center on one row" }, { "move_down", "bottom", "Align bottom edges" } }) do
        local b = IconButton(many, a[1], a[3], nil, function()
            draft:Mark() draft:Align(selection, a[2]) Refresh()
        end)
        b:SetPoint("TOPLEFT", x, -20)
        x = x + 38
    end
    local function Action(label, at, row, fn)
        local b = C.Button(ctx, many, label, 126, "neutral", function() draft:Mark() fn() Refresh() end, 28)
        b:SetPoint("TOPLEFT", at, -row)
    end
    Action("Spread across", 14, 62, function() if not draft:Distribute(selection, "x") then Say("Pick three or more to spread.") end end)
    Action("Spread down", 146, 62, function() if not draft:Distribute(selection, "y") then Say("Pick three or more to spread.") end end)
    Action("Group", 14, 96, function() draft:Group(selection) end)
    Action("Ungroup", 146, 96, function() draft:Ungroup(selection) end)

    pool.reset = C.Button(ctx, inspector, "Reset", 92, "neutral", function()
        Change(function(id) draft:Reset(id) end)
    end, 28)
    pool.edit = C.Button(ctx, inspector, "Edit Feature", 126, "neutral", function()
        local spec = U.Get(selection[1])
        if not spec then return end
        -- the settings open over the editor; the draft stays as it is
        picking = nil
        DragStop()
        ctx:ClosePopovers()
        R:OpenSettings(spec.page)
    end, 28)
end

local function Field(spec, f)
    local key = spec.id .. ":" .. f.key
    local w = pool.fields[key]
    if w then return w end
    w = C.Frame(ctx, "Frame", inspector)
    w:SetSize(286, 48)
    Label(w, f.label):SetPoint("TOPLEFT", 14, -2)
    if f.kind == "number" then
        w.slider = C.Slider(ctx, w, 184, f.min, f.max, f.step, f.min, function(value)
            if w.setting then return end
            pool.key = key
            Change(function(id) draft:SetField(id, f.key, value) end)
        end)
        w.slider:SetPoint("TOPLEFT", 14, -20)
        w.box = NumberBox(w, 64, function(n) Change(function(id) draft:SetField(id, f.key, n) end) end)
        w.box:SetPoint("TOPLEFT", 208, -18)
    elseif f.kind == "choice" then
        local list = {}
        for _, o in ipairs(f.options) do list[#list + 1] = { value = o[1], label = o[2] } end
        w.drop = C.Dropdown(ctx, w, 258, list, f.get(), function(value)
            Change(function(id) draft:SetField(id, f.key, value) end)
        end)
        w.drop:SetPoint("TOPLEFT", 14, -20)
    end
    pool.fields[key] = w
    return w
end

function RefreshInspector()
    for _, w in pairs(pool.fields) do w:Hide() end
    local spec = #selection == 1 and U.Get(selection[1]) or nil
    pool.one:Hide() pool.many:Hide() pool.reset:Hide() pool.edit:Hide() pool.note:Hide() pool.owner:Hide()
    if #selection == 0 then inspector:Hide() return end
    inspector:Show()
    pool.hide:SetShown(#selection == 1)
    local y = 40
    if #selection > 1 then
        pool.title:SetText(#selection .. " elements")
        pool.many:ClearAllPoints()
        pool.many:SetPoint("TOPLEFT", 0, -y)
        pool.many:Show()
        inspector:SetHeight(y + 140)
        return
    end
    local v = draft.values[spec.id]
    local owner = U.Owner(spec)
    pool.title:SetText(spec.name)
    local function Line(fs, text)
        fs:SetText(text)
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", 14, -y)
        fs:Show()
        y = y + math.max(16, math.ceil(fs:GetStringHeight() or 16)) + 6
    end
    Line(pool.owner, owner.locked and "Position managed by " .. owner.position or "Positioned by TwichUI")
    pool.owner:SetTextColor(ctx:Color(owner.locked and "warning" or "success"))
    local note = owner.note or (spec.enabled and not spec.enabled() and "This feature is off. You can still place it.")
        or (draft.missing[spec.id] and "Its anchor target is missing, so it stays where it is.") or (spec.note and spec.note())
    if note then Line(pool.note, note) end
    if not owner.locked then
        y = y + 4
        pool.one:ClearAllPoints()
        pool.one:SetPoint("TOPLEFT", 0, -y)
        pool.one:Show()
        local a = draft.anchors[spec.id]
        pool.x:Show_(a and a.x or v.x)
        pool.y:Show_(a and a.y or v.y)
        pool.xLabel:SetText(a and "X off" or "X")
        pool.yLabel:SetText(a and "Y off" or "Y")
        pool.anchorLabel:SetText(a and ("Anchored to " .. (TargetName(a.to) or "a missing element")) or "Not anchored")
        pool.anchor:SetLabel(picking and "Cancel picking" or a and "Change anchor" or "Anchor")
        pool.anchor:SetSelected(picking ~= nil)
        pool.anchor:SetWidth(a and 166 or 258)
        pool.unlink:SetShown(a ~= nil)
        for _, piece in ipairs({ pool.point, pool.pointLabel }) do piece:SetShown(a ~= nil) end
        -- a screen edge is one point, so there is no second point to choose
        local element = a ~= nil and not U.ScreenTarget(a.to)
        pool.rel:SetShown(element) pool.relLabel:SetShown(element)
        if a then pool.point:SetValue(a.point) pool.rel:SetValue(a.rel) end
        y = y + (a and 156 or 98)
    end
    do
        for _, f in ipairs(spec.fields) do
            local w = Field(spec, f)
            w:ClearAllPoints()
            w:SetPoint("TOPLEFT", 0, -y)
            w:Show()
            w.setting = true
            if w.slider then
                w.slider:SetValue(v[f.key])
                w.box:Show_(v[f.key])
            elseif w.drop then w.drop:SetValue(v[f.key]) end
            w.setting = false
            y = y + 50
        end
    end
    if not owner.locked or #spec.fields > 0 then
        pool.reset:ClearAllPoints()
        pool.reset:SetPoint("TOPLEFT", 14, -(y + 6))
        pool.reset:Show()
    end
    pool.edit:ClearAllPoints()
    pool.edit:SetPoint("TOPRIGHT", -14, -(y + 6))
    pool.edit:Show()
    inspector:SetHeight(y + 46)
end

-- light: only the proxies (hover)
function Refresh(light)
    if not (root and root:IsShown() and draft) then return end
    PaintProxies()
    if light == true then return end
    Veil()
    toolbar.grid:SetSelected(options.grid)
    toolbar.snap:SetSelected(options.snap)
    toolbar.preview:SetSelected(options.preview)
    toolbar.size:SetLabel(tostring(options.gridSize))
    toolbar.undo:SetEnabled(#draft.undo > 0)
    toolbar.redo:SetEnabled(#draft.redo > 0)
    toolbar.reset:SetEnabled(#selection > 0)
    for _, r in ipairs(rows) do
        r.row:SetSelected(Selected(r.id) ~= nil)
        r.eye.glyph:SetAlpha(hidden[r.id] and 0.3 or 1)
    end
    local mine = false
    for _, why in pairs(hidden) do mine = mine or why == true end
    browser.showHidden:SetShown(mine)
    browser:SetHeight(browser.low + (mine and 38 or 8))
    RefreshInspector()
    Settle()
end

---------------------------------------------------------------------------
-- Keys, combat, profiles
---------------------------------------------------------------------------
local ARROWS = { LEFT = { -1, 0 }, RIGHT = { 1, 0 }, UP = { 0, 1 }, DOWN = { 0, -1 } }

local function OnKey(self, key)
    local handled = false
    local arrow = ARROWS[key]
    if arrow and #selection > 0 then
        local step = IsShiftKeyDown() and 10 or 1
        draft:Mark("nudge")
        draft:Nudge(selection, arrow[1] * step, arrow[2] * step)
        Refresh()
        handled = true
    elseif key == "ESCAPE" then
        if picking then PickAnchor(nil) elseif #selection > 0 then Select(nil) else Cancel() end
        handled = true
    elseif IsControlKeyDown() and (key == "Z" or key == "Y") then
        if key == "Z" then draft:Undo() else draft:Redo() end
        Refresh()
        handled = true
    end
    if not InCombat() then self:SetPropagateKeyboardInput(not handled) end
end

local function OnCombat()
    if not draft then return end
    suspended = true
    picking = nil
    DragStop()
    ctx:ClosePopovers()
    root:Hide()
    R.Print("Unlock Mode is paused for combat. Nothing has been saved.")
end

local function OnCombatOver()
    if not (draft and suspended) then return end
    suspended = false
    if draft:Blocked() then Close() return end
    root:Show()
    Refresh()
    Say("Back after combat. Your unsaved changes are still here.")
end

---------------------------------------------------------------------------
-- The live element is out of sight while its sample stands in its place. Only its opacity is touched (allowed on
-- protected frames), it is re-applied if the feature repaints, and it comes back whenever the editor is not shown.
---------------------------------------------------------------------------
local veiled = {}   -- frame -> the opacity to give back

local function Unveil(keep)
    for frame, alpha in pairs(veiled) do
        if not (keep and keep[frame]) then
            frame:SetAlpha(alpha)
            veiled[frame] = nil
        end
    end
end

function Veil()
    local keep = {}
    if draft and options.preview then
        for _, spec in ipairs(Elements()) do
            local p = proxies[spec.id]
            if spec.frames and p and p.preview and not hidden[spec.id] then
                local ok, frames = pcall(spec.frames)
                for _, frame in pairs(ok and frames or {}) do
                    local alpha = frame:GetAlpha()
                    if alpha > 0 then veiled[frame] = alpha frame:SetAlpha(0) end
                    keep[frame] = veiled[frame] ~= nil or nil
                end
            end
        end
    end
    Unveil(keep)
end

---------------------------------------------------------------------------
-- The settings window over the editor: lifted above it while both are open, and whatever is changed there is taken
-- into the draft and shown.
---------------------------------------------------------------------------
local lifted, liftedStrata, since = nil, nil, 0

local function SettingsWindow()
    for _, ui in ipairs({ R.SettingsCenter or false, R.SettingsUI or false }) do
        if ui and ui.IsShown and ui.IsShown() and ui.Frame then return ui.Frame() end
    end
end

local function Sync()
    if draft and draft:Rebase() then Refresh() end
end

local function Lower()
    if not lifted then return end
    lifted:SetFrameStrata(liftedStrata)
    lifted, liftedStrata = nil, nil
    root:EnableKeyboard(true)
end

local function Watch(_, elapsed)
    local win = SettingsWindow()
    if win and win ~= lifted then
        Lower()
        lifted, liftedStrata = win, win:GetFrameStrata()
        win:SetFrameStrata("FULLSCREEN_DIALOG")
        win:Raise()
        root:EnableKeyboard(false)   -- Escape and typing belong to the settings
        since = 0
    elseif not win and lifted then
        Lower()
        Sync()
        Settle()
    elseif win then
        since = since + (elapsed or 0)
        if since >= 0.5 then since = 0 Sync() end
    end
end
if R.Perf then Watch = R.Perf.Wrap("unlock.watch", Watch) end

local function Build()
    root = CreateFrame("Frame", "TwichUIUnlockMode", UIParent)
    root:Hide()
    root:SetAllPoints(UIParent)
    root:SetFrameStrata("FULLSCREEN")
    root:EnableMouse(true)     -- clicks stop here: nothing in the game is pressed while arranging
    ctx = R.QuietForged.Context(root)
    local dim = root:CreateTexture(nil, "BACKGROUND", nil, -8)
    dim:SetAllPoints()
    dim:SetColorTexture(0, 0, 0, 0.3)
    gridLayer = CreateFrame("Frame", nil, root)
    gridLayer:SetAllPoints()
    gridLayer:SetFrameLevel(root:GetFrameLevel() + 1)
    linkLayer = CreateFrame("Frame", nil, root)
    linkLayer:SetAllPoints()
    linkLayer:SetFrameLevel(root:GetFrameLevel() + 28)
    guideLayer = CreateFrame("Frame", nil, root)
    guideLayer:SetAllPoints()
    guideLayer:SetFrameLevel(root:GetFrameLevel() + 30)
    root:SetScript("OnMouseDown", function() Select(nil) end)
    root:SetScript("OnMouseUp", DragStop)
    root:EnableKeyboard(true)
    root:SetScript("OnKeyDown", OnKey)
    local veil = CreateFrame("Frame", nil, root)
    veil:SetScript("OnUpdate", Veil)
    veil:SetScript("OnShow", Veil)
    veil:SetScript("OnHide", function() Unveil() end)
    local watch = CreateFrame("Frame", nil, root)
    watch:SetScript("OnUpdate", Watch)
    watch:SetScript("OnHide", Lower)
end

function U.Active() return draft ~= nil end
function U.Draft() return draft end

function Close()
    if not draft then return end
    DragStop()
    draft, selection, suspended, confirmCancel, picking = nil, {}, false, false, nil
    ctx:ClosePopovers()
    root:Hide()
    R:Off("PLAYER_REGEN_DISABLED", OnCombat)
    R:Off("PLAYER_REGEN_ENABLED", OnCombatOver)
end
U.Close = Close

function U.Open(select)
    if InCombat() then
        R.Print("Open Unlock Mode after combat.")
        return false, "combat"
    end
    if draft then return true end
    if type(TwichUIDB) ~= "table" or type(TwichUIDB.ui) ~= "table" then return false, "unavailable" end
    if not root then Build() end
    local first = not toolbar
    draft = U.NewDraft(Screen())
    if R.CloseSettings then R:CloseSettings() end
    selection, hidden = {}, {}
    -- switched-off features start out of the way; the element list brings any of them back
    for _, spec in ipairs(U.Elements()) do
        if spec.enabled and not spec.enabled() then hidden[spec.id] = "off" end
    end
    R:On("PLAYER_REGEN_DISABLED", OnCombat)
    R:On("PLAYER_REGEN_ENABLED", OnCombatOver)
    root:Show()
    if first then
        BuildToolbar() BuildBrowser() BuildInspector()
    end
    DrawGrid()
    Refresh()
    Say(HINT)
    Settle()
    if type(select) == "string" and draft.values[select] then hidden[select] = nil Select(select) end
    return true
end

function U.Toggle()
    if draft then
        if draft:Dirty() then R.Print("Use Save & Lock or Cancel to leave Unlock Mode.") return end
        Close()
    else
        U.Open()
    end
end

if R.Profiles and R.Profiles.OnApply then
    R.Profiles.OnApply("views", "unlockMode", function()
        if draft then
            Close()
            R.Print("Unlock Mode closed: the profile changed. Unsaved moves were dropped.")
        end
        C_Timer.After(1, function() U.Rescue() U.ApplyAnchors() end)
    end)
end
R:On("PLAYER_LOGIN", function() C_Timer.After(2, function()
    if InCombat() then return end
    U.Rescue()
    U.ApplyAnchors()
end) end)
