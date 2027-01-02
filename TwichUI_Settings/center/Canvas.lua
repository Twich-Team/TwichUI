-- TwichUI Canvas core: a direct-manipulation editing surface that knows nothing about the feature on it.
-- It owns undo history, zoom and pan, selection, hover, drag, resize, insertion cues and the context menu.
-- A feature adapter draws the content with its own renderer, describes it as nodes, and performs every write.
-- Panels around the canvas are in CanvasPanels.lua. The contract is in docs/design-system/shared-api.md.
-- Nothing here runs on a timer. OnUpdate is set only while the player pans, drags or resizes.
local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U = S.Components
local V = {}
S.Canvas = V

local function ButtonHeld() return not IsMouseButtonDown or IsMouseButtonDown("LeftButton") end

---------------------------------------------------------------------------
-- Undo and redo
---------------------------------------------------------------------------
-- spec: snapshot(target) -> state (with .available), same(a, b), canWrite(), restore(target, previous, current)
function V.History(spec)
    local histories, writing = {}, false
    local H = {}
    local function Push(stack, value)
        stack[#stack + 1] = value
        if #stack > 40 then table.remove(stack, 1) end
    end
    function H.Sync(target)
        local h = histories[target]
        if h and writing then return h end
        local actual = spec.snapshot(target)
        -- Anything written elsewhere (the game, another page, a profile) starts a new history.
        if not h or not spec.same(h.current, actual) then
            h = { current = actual, undo = {}, redo = {} }
            histories[target] = h
        end
        return h
    end
    -- Runs one write. Writes sharing a `merge` token (a slider drag, a color being tried) are one undo step,
    -- and a merged change that ends where it began leaves no step.
    function H.Do(target, change, merge)
        if not spec.canWrite() then return false end
        local h = H.Sync(target)
        if not h.current.available then return false end
        writing = true
        local ok, result = pcall(change)
        writing = false
        if not ok then error(result, 0) end
        local actual = spec.snapshot(target)
        if spec.same(h.current, actual) then return false end
        if merge and h.merge == merge then
            if h.undo[#h.undo] and spec.same(h.undo[#h.undo], actual) then
                table.remove(h.undo)
                merge = nil
            end
        else Push(h.undo, h.current) end
        h.current, h.merge, h.redo = actual, merge, {}
        return true
    end
    local function Travel(target, from, to)
        if not spec.canWrite() then return false end
        local h = H.Sync(target)
        local previous = h[from][#h[from]]
        if not previous or not h.current.available then return false end
        writing = true
        local ok, result = pcall(spec.restore, target, previous, h.current)
        writing = false
        if not ok then error(result, 0) end
        if result == false then return false end
        Push(h[to], h.current)
        table.remove(h[from])
        h.current, h.merge = spec.snapshot(target), nil
        return true
    end
    function H.Undo(target) return Travel(target, "undo", "redo") end
    function H.Redo(target) return Travel(target, "redo", "undo") end
    return H
end

-- A control whose value is tried live and then kept or put back, as one undo step.
-- get() -> value; write(value, merge)
function V.Live(name, get, write)
    local serial, active, start = 0, false, nil
    local live = {}
    local function Token() return name .. ":" .. serial end
    function live.Preview(value)
        if not active then active, start = true, get() end
        write(value, Token())
        if value == start then active = false; serial = serial + 1 end
    end
    function live.Commit(value)
        write(value, Token())
        active = false; serial = serial + 1
    end
    -- The control let go without saying whether it kept the value.
    function live.Done() if active then active = false; serial = serial + 1 end end
    function live.Active() return active end
    return live
end

---------------------------------------------------------------------------
-- Virtual drag with a named ghost
---------------------------------------------------------------------------
-- spec: describe(id) -> name, icon; start(id) (optional); stamp(); same(a, b); find(id) -> destination or nil;
--       show(destination, id); drop(id, destination)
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
        if not source then return end
        if not posed and drag and drag.Active() and drag.Source() == source then drag.Cancel() end
        if source then Clear() end
    end
    local function Ghost(id)
        if not ghost then
            ghost = C.Floating(w.ctx, UIParent)
            ghost:SetSize(210, 34); ghost:SetFrameStrata("TOOLTIP")
            ghost:EnableMouse(false)
            ghost.icon = ghost:CreateTexture(nil, "ARTWORK"); ghost.icon:SetSize(22, 22); ghost.icon:SetPoint("LEFT", 8, 0)
            ghost.text = C.Text(w.ctx, ghost, "controlLabel", "")
            ghost.text:SetPoint("LEFT", ghost.icon, "RIGHT", 8, 0); ghost.text:SetPoint("RIGHT", -6, 0)
            ghost.text:SetWordWrap(false)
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
    -- id: a value, or a function returning the value the button carries now (nil: nothing to drag)
    function D.Start(button, id)
        if not drag then return false end
        D.Cancel()
        if type(id) == "function" then id = id() end
        if not id then return false end
        if spec.start then spec.start(id) end
        source, origin, stamp = id, button, spec.stamp()
        local art = Ghost(id)
        art:EnableKeyboard(true)
        drag.Start({ src = id, ghost = art, ghostOffset = { 12, -12 },
            find = function()
                if not Valid() or not w:IsVisible() then return end
                return spec.find(id)
            end,
            hover = function(destination)
                -- The release is normally reported to the button; this covers a button that has gone.
                if source and not ButtonHeld() and drag.Active() then drag.Stop(); return end
                if not source then return end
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
        return true
    end
    function D.Stop(button)
        if origin == button and source and not posed then drag.Stop(); if source then Clear() end end
    end
    function D.Bind(button, id)
        button:RegisterForDrag("LeftButton")
        button:SetScript("OnDragStart", function(self) D.Start(self, id) end)
        button:SetScript("OnDragStop", function(self) D.Stop(self) end)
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
-- Four edges around a rectangle, so the art inside stays fully visible.
function V.Ring(ctx, host, thickness)
    local ring = CreateFrame("Frame", nil, host)
    ring:SetAllPoints()
    for _, edge in ipairs({ { "TOPLEFT", "TOPRIGHT", false }, { "BOTTOMLEFT", "BOTTOMRIGHT", false },
        { "TOPLEFT", "BOTTOMLEFT", true }, { "TOPRIGHT", "BOTTOMRIGHT", true } }) do
        local line = C.Fill(ctx, ring, "focus", 1, "OVERLAY")
        line:ClearAllPoints(); line:SetPoint(edge[1]); line:SetPoint(edge[2])
        if edge[3] then line:SetWidth(thickness or 2) else line:SetHeight(thickness or 2) end
    end
    ring:EnableMouse(false)
    ring:Hide()
    return ring
end

---------------------------------------------------------------------------
-- Surfaces: rounded charcoal panels with a fine rim, and the trays that group tools on them
---------------------------------------------------------------------------
-- The canvas and the panels beside it. No heavy frame art, so the design being edited is the brightest thing.
V.GUTTER = 10
-- Edge weight, strongest first: the window shell, controls, the canvas viewport, then these panel edges.
function V.Panel(ctx, parent, x, y, width, height)
    local p = C.Frame(ctx, "Frame", parent)
    U.Place(p, parent, x, y, width, height)
    -- tools sit on raised panels; the stage (V.Stage) recesses its own
    p.skin = S.Surface(p, "raised")
    return p
end

-- One visual unit for tools that belong together.
function V.Tray(ctx, parent)
    local t = CreateFrame("Frame", nil, parent)
    t:SetHeight(34)
    t.skin = C.Nine(ctx, t, "Controls/button_neutral", 7)
    t.skin:Color(.86, .86, .86, 1)
    return t
end

-- Inside the canvas panel, above the grid: one row for the editor's commands and one for the selection's.
V.CHROME = 86

-- A fine, even grid, one screen pixel thick.
local GRID_STEP = 16
local function Grid(ctx, host, width, height)
    local grid = CreateFrame("Frame", nil, host); grid:SetAllPoints()
    local lines = {}
    local function Add(upright, i)
        local line = C.Fill(ctx, grid, "bodyText", .03, "ARTWORK")
        if line.SetSnapToPixelGrid then line:SetSnapToPixelGrid(false); line:SetTexelSnappingBias(0) end
        line:ClearAllPoints()
        if upright then
            line:SetPoint("TOPLEFT", GRID_STEP * i, 0); line:SetPoint("BOTTOMLEFT", GRID_STEP * i, 0)
        else
            line:SetPoint("TOPLEFT", 0, -GRID_STEP * i); line:SetPoint("TOPRIGHT", 0, -GRID_STEP * i)
        end
        lines[#lines + 1] = { line, upright }
    end
    for i = 1, math.floor((width - 1) / GRID_STEP) do Add(true, i) end
    for i = 1, math.floor((height - 1) / GRID_STEP) do Add(false, i) end
    local function Sharpen()
        local D = R.DesignTheme
        local ppu = D.PixelsPerUnit and D.PixelsPerUnit(grid) or 1
        local one = 1 / (ppu and ppu > 0 and ppu or 1)
        for _, entry in ipairs(lines) do
            if entry[2] then entry[1]:SetWidth(one) else entry[1]:SetHeight(one) end
        end
    end
    grid:SetScript("OnShow", Sharpen)
    Sharpen()
    return grid
end

---------------------------------------------------------------------------
-- The stage
---------------------------------------------------------------------------
-- spec:
--   measure() -> width, height, actual   draws the content into stage.box at natural size; `actual` is the scale
--                                        at which the box matches its size in game
--   placed(scale)                        after the box is scaled and placed (optional)
--   nodes(scale) -> list                 everything selectable, bottom to top. A node, in content units:
--       key, title, x, y, w, h           identity, spoken name and rectangle
--       tab = text                       selected by a label above the rectangle
--       caption = text                   fixed-size second target below a small rectangle
--       handle = text                    selected and dragged by a handle left of the rectangle
--       tools = true                     a menu button right of the rectangle
--       slot = text                      an empty place, drawn as an outlined zone
--       drag = id                        what a drag of it carries (else a drag on it pans)
--       slide = { value, min, max, unit, label }   a drag moves it sideways: spec.slide(node, value, done); unit is
--                                        how many content units one step of value is; done also gets the start
--       resize = { value, min, max, step, label }
--       level                            stacks it above other nodes (elements stay below 10; use 12)
--       outline = { x, y, w, h }         what to outline instead of the node's own rectangle
--   select(node or nil), menu(node or nil) -> entries
--   resize(node, value, done)            each step while dragging the handle, then once with done = true
--   add = { label, click(), enabled() -> bool, why }   the control under the content (optional)
--   zoomed()                             after the zoom changes (optional)
-- A V.Drag is attached with stage:SetDrag.
-- x, y, width, height bound the whole canvas panel. Its top V.CHROME units hold the toolbar and the selection's
-- tools (see stage:Chrome); the grid and the design are below them.
function V.Stage(w, parent, x, y, width, height, spec)
    local ctx = w.ctx
    local top, outer = y, height
    local panel = V.Panel(ctx, parent, x, y, width, height)
    panel:SetFrameLevel(parent:GetFrameLevel())
    panel.skin:SetKind("recessed")
    for _, at in ipairs({ V.CHROME / 2 + 1, V.CHROME }) do
        local rule = C.Fill(ctx, panel, "separator", at == V.CHROME and .45 or .22, "BORDER")
        rule:ClearAllPoints(); rule:SetPoint("TOPLEFT", 4, -at); rule:SetPoint("TOPRIGHT", -4, -at); rule:SetHeight(1)
    end
    y, height = top + V.CHROME, outer - V.CHROME
    local frame = C.Frame(ctx, "Frame", parent)
    U.Place(frame, parent, x + 4, y, width - 8, height - 4)   -- inside the panel's rounded corners
    frame:SetClipsChildren(true)
    -- the design canvas is a step darker than the tools around it
    local shade = frame:CreateTexture(nil, "BACKGROUND"); shade:SetAllPoints(); shade:SetColorTexture(0, 0, 0, .28)
    local grid = Grid(ctx, frame, w.width, height)
    local base = frame:GetFrameLevel()
    local box = CreateFrame("Frame", nil, frame); box:SetFrameLevel(base + 3); box:SetSize(1, 1); box:SetPoint("CENTER")
    local over = CreateFrame("Frame", nil, frame); over:SetAllPoints(); over:SetFrameLevel(base + 60)

    -- factor: nil fits the canvas; otherwise a multiple of the size seen in game
    local stage = { frame = frame, box = box, overlay = over, width = width - 8, height = height - 4, wide = width, editing = true,
        left = 0, top = 0, scale = 1, actual = 1, contentWidth = 1, contentHeight = 1, nodes = {}, byKey = {} }
    local drag, selected, hovered, resizing, posed, sliding
    local panX, panY, roomX, roomY = 0, 0, 0, 0
    local hits = {}

    local function Rect(node)
        return stage.left + node.x * stage.scale, stage.top + node.y * stage.scale, node.w * stage.scale, node.h * stage.scale
    end
    local function Put(f, px, py, pw, ph)
        f:ClearAllPoints(); f:SetPoint("TOPLEFT", over, "TOPLEFT", px, -py)
        if pw then f:SetSize(math.max(1, pw), math.max(1, ph)) end
    end
    local function Raise(f, level) f:SetFrameLevel(base + 60 + level) end

    -- Opt-in percentage guides for axis-based editors. The ruler stays in
    -- viewport coordinates, so ticks and labels move with pan and zoom.
    local ruler
    if spec.ruler then
        ruler = { frame = CreateFrame("Frame", nil, over), marks = {}, edges = {} }
        ruler.frame:SetAllPoints()
        Raise(ruler.frame, 0)
        for i = 1, 4 do ruler.edges[i] = C.Fill(ctx, ruler.frame, "focus", .36, "ARTWORK") end
        for i = 0, 10 do
            ruler.marks[i] = {
                tick = C.Fill(ctx, ruler.frame, "focus", .64, "ARTWORK"),
                line = C.Fill(ctx, ruler.frame, "focus", .17, "ARTWORK"),
                label = C.Text(ctx, ruler.frame, "supporting", "", "supportText"),
            }
        end
    end
    local function PaintRuler()
        if not ruler then return end
        local vertical, from, length, guides = spec.ruler()
        local visible = stage.editing and length ~= nil and length > 0
        ruler.frame:SetShown(visible)
        if not visible then return end
        local x, y, w, h = stage.left, stage.top, stage.contentWidth * stage.scale, stage.contentHeight * stage.scale
        Put(ruler.edges[1], x, y, w, 1); Put(ruler.edges[2], x, y + h, w, 1)
        Put(ruler.edges[3], x, y, 1, h); Put(ruler.edges[4], x + w, y, 1, h)
        local divisions = guides == "tenths" and 10 or guides == "quarters" and 4 or 2
        for index = 0, 10 do
            local mark = ruler.marks[index]
            local show = index <= divisions
            mark.tick:SetShown(show); mark.label:SetShown(show); mark.line:SetShown(show and guides ~= "off")
            if show then
                local percent = index * 100 / divisions
                local step = (from + length * percent / 100) * stage.scale
                mark.label:SetText(("%d%%"):format(percent))
                mark.label:SetJustifyH("CENTER")
                local inset = vertical and -44 or 0
                if vertical then
                    Put(mark.label, x + inset, y + step - 8, 32, 16)
                    Put(mark.tick, x - 11, y + step, 8, 1)
                    Put(mark.line, x, y + step, w, 1)
                else
                    local labelX = math.max(0, math.min(stage.width - 42, x + step - 21))
                    Put(mark.label, labelX, y + h + 13, 42, 16)
                    Put(mark.tick, x + step, y + h + 2, 1, 8)
                    Put(mark.line, x + step, y, 1, h)
                end
            end
        end
    end

    local ring, glow = V.SelectionOverlay(ctx, over, "selection"), V.SelectionOverlay(ctx, over, "hover")
    local inner = V.SelectionOverlay(ctx, over, "selection")
    Raise(ring, 24); Raise(glow, 23)
    -- Where a drag will land is solid gold, so it is never mistaken for what is selected.
    local mark = CreateFrame("Frame", nil, over); Raise(mark, 40); mark:Hide()
    C.Fill(ctx, mark, "accentText", 1, "OVERLAY")
    -- a cap at each end shows where the gold line starts and stops against busy artwork
    local caps = {}
    for i = 1, 2 do
        local cap = mark:CreateTexture(nil, "OVERLAY"); cap:SetSize(9, 9)
        ctx:Bind(cap, function() cap:SetColorTexture(ctx:Color("accentText")) end)
        caps[i] = cap
    end
    local function Caps(upright)
        for i, cap in ipairs(caps) do
            cap:ClearAllPoints()
            cap:SetPoint("CENTER", mark, upright and (i == 1 and "TOP" or "BOTTOM") or (i == 1 and "LEFT" or "RIGHT"))
        end
    end
    local zone = CreateFrame("Frame", nil, over); Raise(zone, 22); zone:Hide()
    C.Fill(ctx, zone, "focus", .16, "ARTWORK")
    local badge = CreateFrame("Frame", nil, over); Raise(badge, 42); badge:SetSize(104, 24); badge:Hide()
    C.Fill(ctx, badge, "inputBackground", .95)
    badge.text = C.Text(ctx, badge, "controlLabel", ""); badge.text:SetPoint("CENTER")
    local hintBar = CreateFrame("Frame", nil, over); Raise(hintBar, 38); hintBar:SetHeight(28)
    hintBar:SetPoint("BOTTOMLEFT", 4, 4); hintBar:SetPoint("BOTTOMRIGHT", -4, 4)
    C.Fill(ctx, hintBar, "inputBackground", .82)
    local hint = C.Text(ctx, hintBar, "supporting", "", "supportText")
    hint:SetPoint("LEFT", 10, 0); hint:SetPoint("RIGHT", -10, 0); hint:SetWordWrap(false)
    stage.mark = mark

    -----------------------------------------------------------------------
    -- Pan and zoom
    -----------------------------------------------------------------------
    local function Local()
        local cx, cy = GetCursorPosition()
        local s, l, t = frame:GetEffectiveScale(), frame:GetLeft(), frame:GetTop()
        if not (cx and l and t) then return end
        return cx / s - l, t - cy / s
    end
    -- The pointer in content units, and whether it is over the canvas.
    function stage:Cursor()
        local fx, fy = Local()
        if not fx then return end
        return (fx - self.left) / self.scale, (fy - self.top) / self.scale,
            fx >= 0 and fy >= 0 and fx <= self.width and fy <= self.height
    end
    local function Busy() return resizing ~= nil or sliding ~= nil or (drag and drag.Source() ~= nil) end
    function stage:Percent() return math.floor(self.scale / math.max(.01, self.actual) * 100 + .5) end
    local function Zoomed() stage:Refresh(); if spec.zoomed then spec.zoomed() end end
    function stage:Fit() self.factor, panX, panY = nil, 0, 0; Zoomed() end
    -- factor: a multiple of the size in game. px, py: a point of the frame that stays where it is.
    function stage:SetZoom(factor, px, py)
        factor = math.max(.25, math.min(6, factor))
        local ratio = factor * self.actual / self.scale
        if px then
            local ox, oy = px - self.width / 2, py - self.height / 2
            panX, panY = ox - (ox - panX) * ratio, oy - (oy - panY) * ratio
        else
            local node = selected and self.byKey[selected]
            if node and ratio > 1 then
                panX = (self.contentWidth / 2 - node.x - node.w / 2) * factor * self.actual
                panY = (self.contentHeight / 2 - node.y - node.h / 2) * factor * self.actual
            else panX, panY = panX * ratio, panY * ratio end
        end
        self.factor = factor
        Zoomed()
    end
    -- Fill the canvas with the selected part, for parts too small to work on at the size of the whole.
    function stage:FocusSelection(maxFactor)
        local node = selected and self.byKey[selected]
        if not node or node.w <= 0 or node.h <= 0 then return false end
        local factor = math.min((self.width - 150) / node.w, (self.height - 170) / node.h) / math.max(.01, self.actual)
        factor = math.max(.25, math.min(maxFactor or 6, factor))
        local scale = factor * self.actual
        panX, panY = (self.contentWidth / 2 - node.x - node.w / 2) * scale, (self.contentHeight / 2 - node.y - node.h / 2) * scale
        self.factor = factor
        Zoomed()
        return true
    end
    function stage:Step(direction)
        local now = self.scale / math.max(.01, self.actual)
        self:SetZoom(direction > 0 and now * 1.25 or now / 1.25)
    end
    local function StopPan() frame:SetScript("OnUpdate", nil) end
    local function StartPan()
        if Busy() or (roomX <= 0 and roomY <= 0) then return end
        local x0, y0 = Local()
        if not x0 then return end
        local px, py = panX, panY
        if not stage.factor then stage.factor = stage.scale / math.max(.01, stage.actual) end
        frame:SetScript("OnUpdate", function()
            if not ButtonHeld() then StopPan(); return end
            local cx, cy = Local()
            if not cx then return end
            panX, panY = px + cx - x0, py + cy - y0
            stage:Refresh()
        end)
    end
    frame:EnableMouse(true); frame:EnableMouseWheel(true); frame:RegisterForDrag("LeftButton")
    local moved = false
    frame:SetScript("OnMouseWheel", function(_, delta)
        if Busy() then return end
        local px, py = Local()
        stage:SetZoom(stage.scale / math.max(.01, stage.actual) * (delta > 0 and 1.15 or 1 / 1.15), px, py)
    end)
    frame:SetScript("OnMouseDown", function() moved = false end)
    frame:SetScript("OnMouseUp", function(_, button)
        if not stage.editing or Busy() or moved then return end
        if button == "LeftButton" then spec.select(nil) elseif button == "RightButton" then stage:OpenMenu(nil) end
    end)
    frame:SetScript("OnDragStart", function() moved = true; StartPan() end)
    frame:SetScript("OnDragStop", StopPan)

    -----------------------------------------------------------------------
    -- Context menu: one shared menu, opened where the pointer is
    -----------------------------------------------------------------------
    local menuAnchor = CreateFrame("Frame", nil, over); menuAnchor:SetSize(1, 1)
    local menu, entries = nil, {}
    function stage:OpenMenu(node, atNode)
        entries = spec.menu(node) or {}
        if #entries == 0 then return false end
        local px, py = Local()
        if atNode or not px then
            local nx, ny, nw, nh = stage.width / 2, stage.height / 2, 0, 0
            if node then nx, ny, nw, nh = Rect(node) end
            px, py = nx + nw / 2, ny + nh / 2
        end
        -- opened low on the canvas the menu moves up, so it stays inside the window instead of hanging below it
        local tall = 12
        for _, entry in ipairs(entries) do tall = tall + (entry.separator and 9 or 32) end
        py = math.max(-60, math.min(py, stage.height - tall))
        Put(menuAnchor, px, py)
        menu = menu or C.ContextMenu(ctx, menuAnchor, 216, function() return entries end, { maxRows = 16 })
        menu:CloseMenu()
        menu:OpenMenu()
        return menu:IsMenuOpen()
    end
    function stage:CloseMenu() if menu then menu:CloseMenu() end end

    -----------------------------------------------------------------------
    -- Hover, selection and hints
    -----------------------------------------------------------------------
    local function Outline(target, node)
        if not node or not stage.editing then target:Hide(); return end
        -- a thin part, such as one side of a border, outlines the whole object it belongs to
        local nx, ny, nw, nh = Rect(node.outline or node)
        target:Cover(nx, ny, nw, nh)
    end
    local function PaintHint(text)
        if text then hint:SetText(text); return end
        local node = hovered and stage.byKey[hovered]
        if node then
            local words = { node.title }
            if not (hovered == selected) then words[#words + 1] = "click to edit" end
            if node.drag then words[#words + 1] = "drag to move" end
            if node.slide then words[#words + 1] = "drag sideways to move" end
            words[#words + 1] = "right-click for actions"
            hint:SetText(table.concat(words, "  ·  "))
        else hint:SetText(spec.idle and spec.idle() or "") end
    end
    function stage:Hint(text) PaintHint(text) end
    local function Hover(key)
        hovered = key
        Outline(glow, key and key ~= selected and stage.byKey[key] or nil)
        if not Busy() then PaintHint() end
    end

    -----------------------------------------------------------------------
    -- Resize
    -----------------------------------------------------------------------
    local grip = CreateFrame("Button", nil, over); Raise(grip, 34); grip:SetSize(18, 18); grip:Hide()
    local dot = C.Fill(ctx, grip, "focus", 1, "OVERLAY"); dot:ClearAllPoints(); dot:SetPoint("CENTER"); dot:SetSize(9, 9)
    local core = C.Fill(ctx, grip, "inputBackground", 1, "OVERLAY"); core:SetDrawLayer("OVERLAY", 2)
    core:ClearAllPoints(); core:SetPoint("CENTER"); core:SetSize(5, 5)
    C.Tooltip(ctx, grip, { title = "Resize", text = "Drag to change the size.", width = 180 })
    local function EndResize(keep)
        local r = resizing
        if not r then return end
        grip:SetScript("OnUpdate", nil)
        resizing = nil
        badge:Hide()
        spec.resize(r.node, keep and r.value or r.start, true)
    end
    grip:SetScript("OnMouseDown", function(_, button)
        local node = selected and stage.byKey[selected]
        if button ~= "LeftButton" or not node or not node.resize or Busy() then return end
        local x0, y0 = Local()
        if not x0 then return end
        local _, _, nw, nh = Rect(node)
        resizing = { node = node, start = node.resize.value, value = node.resize.value, scale = stage.scale }
        badge.text:SetText((node.resize.label or "%d%%"):format(resizing.value))
        badge:Show()
        local step = node.resize.step or 1
        grip:SetScript("OnUpdate", function()
            if not ButtonHeld() then EndResize(true); return end
            local cx, cy = Local()
            if not cx or resizing.value == resizing.start and math.abs(cx - x0) + math.abs(cy - y0) < 3 then return end
            -- movement along the element's own diagonal
            local change = 1 + ((cx - x0) * nw + (cy - y0) * nh) / math.max(1, nw * nw + nh * nh)
            local value = math.floor(resizing.start * change / step + .5) * step
            value = math.max(node.resize.min, math.min(node.resize.max, value))
            if value ~= resizing.value then
                resizing.value = value
                badge.text:SetText((node.resize.label or "%d%%"):format(value))
                spec.resize(node, value, false)
            end
        end)
    end)
    grip:SetScript("OnMouseUp", function() EndResize(true) end)

    -- Sideways drag of a part that has somewhere of its own to sit, such as a readout.
    local mover = CreateFrame("Frame", nil, frame)
    local function EndSlide(keep)
        local s = sliding
        if not s then return end
        mover:SetScript("OnUpdate", nil)
        sliding = nil
        badge:Hide()
        spec.slide(s.node, keep and s.value or s.start, true, s.start)
    end
    local function StartSlide(node)
        local x0 = Local()
        if not x0 then return end
        local slide = node.slide
        sliding = { node = node, start = slide.value, value = slide.value, per = slide.unit * stage.scale }
        badge.text:SetText((slide.label or "%d"):format(slide.value))
        badge:ClearAllPoints()
        badge:SetPoint("TOP", over, "TOP", 0, -6)
        badge:Show()
        mover:SetScript("OnUpdate", function()
            if not ButtonHeld() then EndSlide(true); return end
            local cx = Local()
            if not cx then return end
            local value = math.floor(sliding.start + (cx - x0) / sliding.per + .5)
            value = math.max(math.ceil(slide.min), math.min(math.floor(slide.max), value))
            if value ~= sliding.value then
                sliding.value = value
                badge.text:SetText((slide.label or "%d"):format(value))
                spec.slide(node, value, false, sliding.start)
            end
        end)
    end

    local addButton
    if spec.add then
        addButton = C.InsertionButton(ctx, over, 120, spec.add.label, function() spec.add.click() end)
        Raise(addButton, 20)
        local edge = V.Ring(ctx, addButton, 1); edge:SetAlpha(.4); edge:Show()
        C.Tooltip(ctx, addButton, { title = spec.add.label, text = function() return spec.add.why() end })
    end

    -----------------------------------------------------------------------
    -- Hit areas. Pooled by node key; geometry is clipped here because the pointer ignores drawing clips.
    -----------------------------------------------------------------------
    local function BindHit(hit, key)
        hit:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        hit:RegisterForDrag("LeftButton")
        hit:SetScript("OnClick", function(_, button)
            local current = stage.byKey[key]
            if not current or Busy() then return end
            spec.select(current, button)
            if button == "RightButton" then stage:OpenMenu(stage.byKey[key] or current) end
        end)
        hit:SetScript("OnDragStart", function(self)
            local current = stage.byKey[key]
            if current and current.slide and spec.slide and not Busy() then spec.select(current); StartSlide(stage.byKey[key] or current)
            elseif current and current.drag and drag then drag.Start(self, current.drag) else StartPan() end
        end)
        hit:SetScript("OnDragStop", function(self)
            if sliding then EndSlide(true); return end
            StopPan(); if drag then drag.Stop(self) end
        end)
        hit:HookScript("OnEnter", function() if not Busy() then Hover(key) end end)
        hit:HookScript("OnLeave", function() if hovered == key then Hover(nil) end end)
        hit:HookScript("OnHide", function() if hovered == key then hovered = nil; glow:Hide() end end)
    end
    local function NewHit(node)
        local hit
        if node.handle then
            hit = C.DragHandle(ctx, over, 26)
            hit.label = C.Text(ctx, hit, "supporting", "", "accentText"); hit.label:SetPoint("RIGHT", hit, "LEFT", -3, 0)
            hit.tools = V.ToolButton(ctx, over, "more", function()
                local current = stage.byKey[node.key]
                if current then spec.select(current); stage:OpenMenu(stage.byKey[node.key]) end
            end)
            Raise(hit.tools, 14)
        else
            hit = CreateFrame("Button", nil, over)
            if node.slot then
                C.Fill(ctx, hit, "focus", .08)
                local edge = V.Ring(ctx, hit, 1); edge:SetAlpha(.55); edge:Show()
                hit.label = C.Text(ctx, hit, "supporting", "", "bodyText"); hit.label:SetPoint("CENTER"); hit.label:SetWordWrap(false)
            end
        end
        BindHit(hit, node.key)
        hits[node.key] = hit
        return hit
    end
    local function PlaceCaptions(nodes)
        if not spec.ruler then return end
        local candidates, rows = {}, {}
        for _, node in ipairs(nodes) do
            local hit = hits[node.key]
            if hit.caption then hit.caption:Hide() end
            if node.caption then candidates[#candidates + 1] = node end
        end
        table.sort(candidates, function(a, b) return a.x < b.x end)
        for _, node in ipairs(candidates) do
            local nx, _, nw = Rect(node)
            local center = nx + nw / 2
            if center >= 0 and center <= stage.width then
                local hit = hits[node.key]
                local caption = hit.caption
                if not caption then
                    caption = CreateFrame("Button", nil, over)
                    Raise(caption, 13)
                    C.Fill(ctx, caption, "panelBackground", .95)
                    caption.text = C.Text(ctx, caption, "supporting", "", "accentText")
                    caption.text:SetPoint("CENTER")
                    BindHit(caption, node.key)
                    hit.caption = caption
                end
                caption.text:SetText(node.caption)
                local width = C.TextWidth(caption.text) + 16
                local x = math.max(4, math.min(stage.width - width - 4, center - width / 2))
                for row = 1, 3 do
                    local y = stage.top + stage.contentHeight * stage.scale + 34 + (row - 1) * 23
                    if x >= (rows[row] or 0) and y + 20 < stage.height - 32 then
                        Put(caption, x, y, width, 20)
                        caption:Show()
                        rows[row] = x + width + 4
                        break
                    end
                end
            end
        end
    end
    local function PlaceHit(node, order)
        local hit = hits[node.key] or NewHit(node)
        local nx, ny, nw, nh = Rect(node)
        if node.handle then
            Raise(hit, 14)
            local ph = math.max(20, math.min(nh, 60))
            local px, py = math.max(22, nx - 34), ny + (nh - ph) / 2
            -- zoomed past the left edge, the handle would sit on the content: the row's menu still works there
            local shown = py + ph > 0 and py < stage.height and nx - 30 >= 2
            hit.label:SetText(node.handle)
            Put(hit, px, py, 26, ph); hit:SetShown(shown)
            Put(hit.tools, math.min(stage.width - 34, nx + nw + 10), ny + nh / 2 - 15)
            -- only the row being worked on shows its action button
            hit.tools:SetShown(shown and selected == node.key)
            return
        end
        -- A pooled item can gain or lose its tab as the rail fills.
        if node.tab and not hit.tabText then
            hit.tabFill = C.Fill(ctx, hit, "panelBackground", .9)
            hit.tabText = C.Text(ctx, hit, "supporting", "", "accentText")
            hit.tabText:SetPoint("CENTER")
        end
        if hit.tabText then
            hit.tabText:SetShown(node.tab ~= nil)
            hit.tabFill:SetShown(node.tab ~= nil)
        end
        if node.tab then
            hit.tabText:SetText(node.tab)
            Raise(hit, 13)
            nw, nh, ny = C.TextWidth(hit.tabText) + 18, 20, ny - 29
            nx, ny = math.max(4, nx), math.max(4, ny)
        else
            if node.slot then hit.label:SetText(node.slot) end
            Raise(hit, node.level or math.min(10, order))
            -- tightly packed or tiny parts keep a target that can be hit
            if nw < 16 then nx, nw = nx - (16 - nw) / 2, 16 end
            if nh < 16 then ny, nh = ny - (16 - nh) / 2, 16 end
        end
        local x2, y2 = math.min(stage.width, nx + nw), math.min(stage.height - 34, ny + nh)
        nx, ny = math.max(0, nx), math.max(0, ny)
        hit:SetShown(x2 - nx > 2 and y2 - ny > 2)
        Put(hit, nx, ny, x2 - nx, y2 - ny)
    end

    -----------------------------------------------------------------------
    -- Painting
    -----------------------------------------------------------------------
    function stage:Refresh()
        local fw, fh, actual = spec.measure()
        fw, fh = math.max(1, fw), math.max(1, fh)
        self.contentWidth, self.contentHeight, self.actual = fw, fh, actual
        local marginX, marginY = self.editing and 150 or 60, self.editing and 170 or 80
        if spec.margins then marginX, marginY = spec.margins[1], spec.margins[2] end
        -- the first view is comfortable to work on: small objects are enlarged, up to two and a half times their size in game
        local fit = math.min((self.width - marginX) / fw, (self.height - marginY) / fh, actual * (spec.maxFit or 2))
        local scale = resizing and resizing.scale or self.factor and self.factor * actual or fit
        roomX = math.max(0, (fw * scale - self.width + marginX) / 2)
        roomY = math.max(0, (fh * scale - self.height + marginY) / 2)
        panX = math.max(-roomX, math.min(roomX, panX)); panY = math.max(-roomY, math.min(roomY, panY))
        self.scale = scale
        self.left = (self.width - fw * scale) / 2 + panX
        self.top = (self.height - fh * scale) / 2 + panY
        box:SetScale(scale)
        box:SetSize(fw, fh)
        box:ClearAllPoints()
        box:SetPoint("TOPLEFT", frame, "TOPLEFT", self.left / scale, -self.top / scale)
        if spec.placed then spec.placed(scale) end

        over:SetShown(self.editing)
        grid:SetShown(self.editing)
        PaintRuler()
        self.nodes = self.editing and spec.nodes(scale) or {}
        self.byKey = {}
        local bottom = self.top + fh * scale
        for i, node in ipairs(self.nodes) do
            self.byKey[node.key] = node
            PlaceHit(node, i)
            if node.slot then
                local _, ny, _, nh = Rect(node)
                bottom = math.max(bottom, ny + nh)
            end
        end
        for key, hit in pairs(hits) do
            if not self.byKey[key] then
                hit:Hide()
                if hit.tools then hit.tools:Hide() end
                if hit.caption then hit.caption:Hide() end
            end
        end
        if not self.editing then return end
        PlaceCaptions(self.nodes)

        local node = selected and self.byKey[selected]
        Outline(ring, node)
        -- a border is a band: a second line inside frames it, so it reads differently from the whole surface
        if node and node.object == "border" then
            local nx, ny, nw, nh = Rect(node.outline or node)
            if nw > 24 and nh > 24 then inner:Cover(nx + 7, ny + 7, nw - 14, nh - 14) else inner:Hide() end
        else
            inner:Hide()
        end
        Outline(glow, hovered and hovered ~= selected and self.byKey[hovered] or nil)
        local dragging = drag and drag.Source() ~= nil
        local nx, ny, nw, nh
        if node then nx, ny, nw, nh = Rect(node) end
        grip:SetShown(node ~= nil and node.resize ~= nil and not dragging)
        -- centred on the outline's corner, so it covers as little of the element as it can
        if grip:IsShown() then Put(grip, nx + nw + 3 - 9, ny + nh + 3 - 9) end
        if resizing then Put(badge, math.min(self.width - 110, nx and nx + nw + 14 or self.width / 2), ny and ny + nh + 6 or self.height / 2) end
        if addButton then
            local aw = math.max(120, addButton:PreferredWidth())
            addButton:SetWidth(aw)
            Put(addButton, math.max(6, math.min(self.width - aw - 6, self.width / 2 + panX - aw / 2)),
                math.max(6, math.min(self.height - 68, bottom + 14)))
            addButton:SetEnabled(spec.add.enabled())
            addButton:SetAlpha(addButton:IsEnabled() and 1 or .5)
        end
        if not Busy() then mark:Hide(); zone:Hide(); PaintHint() end
    end

    -- destination: line = "h" or "v" with x, y (and h for "v"), zone = { x, y, w, h }, in content units; text
    function stage:ShowDestination(destination, id)
        mark:Hide(); zone:Hide()
        if destination and destination.line == "h" then
            Put(mark, self.left, self.top + destination.y * self.scale - 1.5, self.contentWidth * self.scale, 3); Caps(false); mark:Show()
        elseif destination and destination.line == "v" then
            Put(mark, self.left + destination.x * self.scale - 1.5, self.top + destination.y * self.scale - 2,
                3, destination.h * self.scale + 4); Caps(true); mark:Show()
        end
        local z = destination and destination.zone
        if z then
            Put(zone, self.left + z[1] * self.scale, self.top + z[2] * self.scale, z[3] * self.scale, z[4] * self.scale)
            zone:Show()
        end
        if id then PaintHint(destination and destination.text or "Move over the canvas. Release elsewhere or press Escape to cancel.")
        else PaintHint() end
    end
    function stage:SetDrag(value) drag = value end
    function stage:Hover(key) Hover(key) end
    function stage:Select(key) selected = key end
    function stage:Selected() return selected end
    function stage:Hit(key) return hits[key] end
    -- Review: the node a click at this screen point would reach (the highest shown hit area containing it), or nil.
    function stage:TargetAt(x, y)
        local best, level
        for key, hit in pairs(hits) do
            if hit:IsVisible() and hit:GetLeft() then
                local scale = hit:GetEffectiveScale()
                if x >= hit:GetLeft() * scale and x <= hit:GetRight() * scale and y >= hit:GetBottom() * scale
                    and y <= hit:GetTop() * scale and (not level or hit:GetFrameLevel() > level) then
                    best, level = key, hit:GetFrameLevel()
                end
            end
        end
        return best
    end
    -- where the selected thing is, in screen pixels (left, right, top, bottom), or nil
    function stage:SelectionRect()
        local node = selected and self.byKey[selected]
        if not (node and self.editing and over:IsVisible() and over:GetLeft()) then return nil end
        local nx, ny, nw, nh = Rect(node.outline or node)
        local s = over:GetEffectiveScale()
        local l, t = over:GetLeft() + nx, over:GetTop() - ny
        return l * s, (l + nw) * s, t * s, (t - nh) * s
    end
    function stage:SetEditing(on)
        if drag then drag.Cancel() end
        EndResize(false)
        self:CloseMenu()
        self.editing = on == true
    end
    function stage:SetArea(px, pw)
        self.wide, self.width, self.left0 = pw, pw - 8, px
        U.Place(panel, parent, px, top, pw, outer)
        U.Place(frame, parent, px + 4, y, pw - 8, height - 4)
    end
    -- Where the toolbar (row 1) and the selection's tools (row 2) sit: x, y, width.
    function stage:Chrome(row) return (self.left0 or x) + 8, top + (row == 2 and 48 or 7), self.wide - 16 end
    -- The panel follows the canvas when a feature hides it (a Behavior view beside the design).
    frame:HookScript("OnShow", function() panel:Show() end)
    frame:HookScript("OnHide", function() panel:Hide() end)
    function stage:Resizing() return resizing ~= nil end
    frame:HookScript("OnHide", function() StopPan(); EndResize(false); hovered = nil end)
    return stage
end
