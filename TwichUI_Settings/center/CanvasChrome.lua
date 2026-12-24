-- TwichUI Canvas chrome: the shared selection overlay, utility icon registry, toolbar buttons and context bar.
-- Nothing here knows a feature or reads a setting. The contract is in docs/design-system/shared-api.md.
local R = TwichUI
local S, C, D = R.SettingsCenter, R.DesignComponents, R.DesignTheme
local U, V = S.Components, S.Canvas

---------------------------------------------------------------------------
-- Selection overlay: thin outlines a whole number of screen pixels thick, whatever the zoom or UI scale
---------------------------------------------------------------------------
-- selection: dashed muted blue. hover: a fainter solid line. Neither takes the pointer.
V.OUTLINES = {
    selection = { pixels = 2, dash = 7, gap = 4, alpha = 1, outset = 3 },
    hover = { pixels = 1, alpha = .65, outset = 3 },
}

function V.SelectionOverlay(ctx, host, kind)
    local style = V.OUTLINES[kind] or V.OUTLINES.selection
    local f = CreateFrame("Frame", nil, host)
    f:SetAllPoints(); f:EnableMouse(false); f:Hide()
    local pool, used = {}, 0
    local r, g, b = ctx:Color("focus")
    ctx:Bind(f, function()
        r, g, b = ctx:Color("focus")
        for _, line in ipairs(pool) do line:SetColorTexture(r, g, b, style.alpha) end
    end)
    local function Line(x, y, w, h)
        used = used + 1
        local line = pool[used]
        if not line then
            line = f:CreateTexture(nil, "OVERLAY")
            if line.SetSnapToPixelGrid then line:SetSnapToPixelGrid(false) end
            if line.SetTexelSnappingBias then line:SetTexelSnappingBias(0) end
            line:SetColorTexture(r, g, b, style.alpha)
            pool[used] = line
        end
        line:ClearAllPoints(); line:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
        line:SetSize(w, h); line:Show()
    end
    -- The rectangle in the host's units, drawn around (outside) it.
    function f:Cover(x, y, w, h)
        local ppu = D.PixelsPerUnit and D.PixelsPerUnit(host) or 1
        if not ppu or ppu <= 0 then ppu = 1 end
        local left, top = host:GetLeft() or 0, host:GetTop() or 0
        -- every edge lands on a whole screen pixel
        local x1 = math.floor((left + x - style.outset) * ppu + .5)
        local x2 = math.floor((left + x + w + style.outset) * ppu + .5)
        local y1 = math.floor((top - y + style.outset) * ppu + .5)
        local y2 = math.floor((top - y - h - style.outset) * ppu + .5)
        local t = style.pixels
        local wide, tall = x2 - x1, y1 - y2
        local ox, oy = x1 / ppu - left, top - y1 / ppu
        used = 0
        local function Run(length, place)
            local dash = style.dash or length
            local step = style.dash and dash + style.gap or math.max(1, length)
            -- very long edges keep a bounded number of dashes
            if style.dash and length / step > 120 then dash, step = length / 180, length / 120 end
            local at = 0
            while at < length do
                place(at, math.min(dash, length - at))
                at = at + step
            end
        end
        Run(wide, function(at, n)
            Line(ox + at / ppu, oy, n / ppu, t / ppu)
            Line(ox + at / ppu, oy + (tall - t) / ppu, n / ppu, t / ppu)
        end)
        Run(tall, function(at, n)
            Line(ox, oy + at / ppu, t / ppu, n / ppu)
            Line(ox + (wide - t) / ppu, oy + at / ppu, t / ppu, n / ppu)
        end)
        for i = used + 1, #pool do pool[i]:Hide() end
        self:Show()
    end
    return f
end

---------------------------------------------------------------------------
-- Utility icon registry and the toolbar button
---------------------------------------------------------------------------
-- id -> label (tooltip and accessible name), art (a utility glyph, D.Utility), text (when there is no art),
-- danger (drawn in the theme's error colour). Canvas has no artwork list of its own beyond these names.
V.ICONS = {
    preview = { label = "Preview", art = "preview" },
    edit = { label = "Back to editing", art = "preview" },
    undo = { label = "Undo", art = "undo" },
    redo = { label = "Redo", art = "redo" },
    zoomOut = { label = "Zoom out", art = "zoom_out" },
    zoomIn = { label = "Zoom in", art = "zoom_in" },
    fit = { label = "Fit to canvas", art = "fit" },
    actual = { label = "Actual size", art = "actual_size" },
    reset = { label = "Reset", art = "reset" },
    remove = { label = "Remove", art = "remove", danger = true },
    removeRow = { label = "Remove row", art = "remove_row", danger = true },
    rowUp = { label = "Move row up", art = "move_up" },
    rowDown = { label = "Move row down", art = "move_down" },
    alignLeft = { label = "Align left", art = "align_left" },
    alignCenter = { label = "Align center", art = "align_center" },
    alignRight = { label = "Align right", art = "align_right" },
    more = { label = "Row actions", art = "more" },
    earlier = { label = "Move earlier", art = "move_up", turn = "left" },
    later = { label = "Move later", art = "move_up", turn = "right" },
    maximize = { label = "Maximize canvas", art = "resize" },
    overflow = { label = "More tools", art = "more" },
    share = { label = "Share configuration", art = "share" },
}
V.BUTTON_HEIGHT = 30
local GLYPH = 20

-- The glyph on a shared button: brass, or tinted when the action destroys something. Availability is
-- shown by fading it; hover, pressed and selected are the button's own.
-- the up arrow turned a quarter: corner order is top-left, bottom-left, top-right, bottom-right
local TURN = { left = { 1, 0, 0, 0, 1, 1, 0, 1 }, right = { 0, 1, 1, 1, 0, 0, 1, 0 } }
local function Glyph(ctx, b, turn)
    local art = b:CreateTexture(nil, "OVERLAY")
    art:SetSize(GLYPH, GLYPH)
    local name, danger
    local function Paint()
        if not name then art:Hide(); return end
        local ppu = D.PixelsPerUnit and D.PixelsPerUnit(b) or 1
        art:SetTexture(D.Utility(name, danger and "neutral" or "brass", GLYPH * ppu))
        if danger then art:SetVertexColor(ctx:Color("error")) else art:SetVertexColor(1, 1, 1) end
        if turn then art:SetTexCoord(unpack(TURN[turn])) end
        art:SetAlpha(b:IsEnabled() and 1 or .35)
        art:Show()
    end
    ctx:Bind(b, Paint)
    b:HookScript("OnEnable", Paint); b:HookScript("OnDisable", Paint); b:HookScript("OnShow", Paint)
    return art, function(nextName, nextDanger) name, danger = nextName, nextDanger == true; Paint() end
end

-- A button with a glyph, words, or both, always wide enough. options: text, art, label, body, variant,
-- minWidth, chevron (opens a panel)
function V.ToolButton(ctx, parent, id, click, options)
    options = options or {}
    local entry = V.ICONS[id] or {}
    local height = V.BUTTON_HEIGHT
    local name = options.art or entry.art
    local words = options.text or not name and (entry.text or id) or nil
    local b = C.Button(ctx, parent, words or "", height, options.variant or "secondary", click, height)
    local left, right = 10, 10
    local art, setArt
    if name then
        art, setArt = Glyph(ctx, b, entry.turn)
        setArt(name, entry.danger)
        if words then art:SetPoint("LEFT", 8, 0); left = 32
        elseif options.chevron then art:SetPoint("LEFT", 8, 0)
        else art:SetPoint("CENTER") end
    end
    if options.chevron then
        local chevron = C.Art(ctx, b, "Controls/dropdown_chevron", "OVERLAY")
        chevron:SetSize(12, 9); chevron:SetPoint("RIGHT", -8, 0)
        right = 22
    end
    if words then
        b.text:ClearAllPoints(); b.text:SetPoint("LEFT", left, 0); b.text:SetPoint("RIGHT", -right, 0)
    end
    -- an icon that opens a panel is wider, so the arrow has its own room beside the art
    b.minimum = options.minWidth or (name and options.chevron and not words and 8 + GLYPH + 4 + 12 + 8) or height
    b.toolLabel, b.glyphOnly = options.label or entry.label, not words
    -- Inside a tray the tray is the surface: the button's own plate shows only under the pointer or while chosen.
    function b:SetQuiet()
        if self.quiet then return end
        self.quiet = true
        local over, chosen = false, false
        local function Show() self.skin:SetShown(over or chosen) end
        local select = self.SetSelected
        self.SetSelected = function(me, on) chosen = on == true; select(me, on); Show() end
        self:HookScript("OnEnter", function() over = true; Show() end)
        self:HookScript("OnLeave", function() over = false; Show() end)
        self:HookScript("OnHide", function() over = false; Show() end)
        Show()
    end
    -- Words are measured when the button is shown and when they change, so they are never cut off.
    function b:Fit()
        local width = words and math.max(self.minimum, C.TextWidth(self.text) + left + right + 6) or self.minimum
        self:SetWidth(width)
        return width
    end
    function b:SetArtName(nextName) if setArt then setArt(nextName, entry.danger) end end
    b:Fit()
    local label, body = options.label or entry.label, options.body
    if label then C.Tooltip(ctx, b, { title = label, text = body, width = 220 }) end
    return b
end

---------------------------------------------------------------------------
-- Context bar: the selected object's common controls, in a fixed place
---------------------------------------------------------------------------
-- The adapter declares every control once, in the order they appear; each says when it applies.
--   bar:Scope(fn)                      -> words naming what the controls change
--   bar:Add(frame, options)            options: shown(), enabled(), paint(), group, width, side = "end", first
--   bar:SetArea(x, y, width)           follows the canvas when it widens
-- Controls of one group share a tray. A control that applies to this kind of object but not to this one is
-- disabled, not hidden, so its neighbours never move. side = "end" keeps wider-scope and destructive actions
-- against the right edge. The bar is always one row high, so the canvas never moves under a selection: what does
-- not fit goes, last first, into a "More tools" panel.
local PAD, INNER, BETWEEN = 3, 2, 8
function V.ContextBar(w, parent, x, y, width, scopeWidth)
    local ctx = w.ctx
    local frame = C.Frame(ctx, "Frame", parent)
    U.Place(frame, parent, x, y, width, 34)
    frame:SetFrameLevel(parent:GetFrameLevel() + 80)
    local scope
    if scopeWidth > 0 then
        scope = C.Text(ctx, frame, "controlLabel", "", "accentText")
        scope:SetPoint("LEFT", 4, 0); scope:SetWidth(scopeWidth); scope:SetWordWrap(false)
    end
    local items, naming = {}, nil
    local trays, used = {}, 0
    local more, popover, spill = nil, nil, {}
    local bar = { frame = frame }
    function bar:Scope(fn) naming = fn end
    function bar:Add(control, options)
        options = options or {}
        control:SetParent(frame)
        if control.SetQuiet then control:SetQuiet() end
        table.insert(items, options.first and 1 or #items + 1, { control = control, options = options })
        return control
    end
    -- the capture tool narrows the bar to show the overflow panel; closing the window lifts it
    local limit
    frame:HookScript("OnHide", function() limit = nil end)
    function bar:Constrain(px) limit = px; self:Paint() end
    function bar:OpenOverflow()
        if not (popover and more and more:IsShown()) then return false end
        popover:Open()
        return popover:IsShown()
    end
    function bar:SetArea(px, py, pw)
        width = pw
        U.Place(frame, parent, px, py, pw, 34)
    end

    local function Tray(from, to)
        used = used + 1
        local tray = trays[used]
        if not tray then tray = V.Tray(ctx, frame); trays[used] = tray end
        tray:SetFrameLevel(frame:GetFrameLevel() + 1)
        tray:ClearAllPoints(); tray:SetPoint("TOPLEFT", frame, "TOPLEFT", from, 0)
        tray:SetWidth(to - from); tray:Show()
    end
    -- consecutive controls of one group are one tray
    local function Runs(list)
        local runs, total = {}, 0
        for _, item in ipairs(list) do
            local run = runs[#runs]
            if not run or run.group ~= item.options.group then
                run = { group = item.options.group, wide = PAD * 2 }
                runs[#runs + 1] = run
                total = total + PAD * 2 + (#runs > 1 and BETWEEN or 0)
            else
                run.wide, total = run.wide + INNER, total + INNER
            end
            run[#run + 1] = item
            run.wide, total = run.wide + item.wide, total + item.wide
        end
        return runs, total
    end
    local function Put(runs, at)
        for _, run in ipairs(runs) do
            Tray(at, at + run.wide)
            local px = at + PAD
            for _, item in ipairs(run) do
                local control = item.control
                if control:GetParent() ~= frame then control:SetParent(frame) end
                control:SetFrameLevel(frame:GetFrameLevel() + 3)
                control:ClearAllPoints(); control:SetPoint("LEFT", frame, "TOPLEFT", px, -17)
                px = px + item.wide + INNER
            end
            at = at + run.wide + BETWEEN
        end
    end
    local function Spill(list)
        if #list == 0 then
            if popover then popover:Hide() end
            return
        end
        if not popover then
            popover = V.Popover(w, more, 260, 80)
        end
        local top, widest = 10, 180
        for i, item in ipairs(list) do
            local control = item.control
            if control:GetParent() ~= popover then control:SetParent(popover) end
            control:SetFrameLevel(popover:GetFrameLevel() + 3)
            control:ClearAllPoints(); control:SetPoint("TOPLEFT", popover, "TOPLEFT", 10, -top)
            local label = spill[control]
            if control.glyphOnly and control.toolLabel then
                if not label then
                    label = C.Text(ctx, control, "supporting", control.toolLabel, "bodyText")
                    label:SetPoint("LEFT", control, "RIGHT", 8, 0); spill[control] = label
                end
                label:Show()
                widest = math.max(widest, item.wide + 8 + math.ceil(C.TextWidth(label)))
            else
                widest = math.max(widest, item.wide)
            end
            top = top + 34
        end
        popover:SetSize(widest + 20, top + 6)
    end

    function bar:Paint()
        if scope then scope:SetText(naming and naming() or "") end
        local start, last = {}, {}
        for _, item in ipairs(items) do
            local options, control = item.options, item.control
            local visible = not options.shown or options.shown() == true
            control:SetShown(visible)
            if spill[control] then spill[control]:Hide() end
            if visible then
                if options.enabled and control.SetEnabled then control:SetEnabled(options.enabled() == true) end
                if options.paint then options.paint(control) end
                item.wide = control.Fit and control:Fit() or options.width or control:GetWidth()
                local list = options.side == "end" and last or start
                list[#list + 1] = item
            end
        end
        local width = limit and math.min(width, limit) or width
        local origin = scope and scopeWidth + 12 or 0
        local endRuns, tail = Runs(last)
        local room = width - origin - (tail > 0 and tail + BETWEEN or 0)
        local over = {}
        local runs, total = Runs(start)
        if total > room then
            local reserve = V.BUTTON_HEIGHT + PAD * 2 + BETWEEN
            while #start > 0 and total + reserve > room do
                table.insert(over, 1, table.remove(start))
                runs, total = Runs(start)
            end
        end
        used = 0
        Put(runs, origin)
        Put(endRuns, width - tail)
        if #over > 0 then
            if not more then
                more = V.ToolButton(ctx, frame, "overflow", function() popover:Toggle() end)
                more:SetQuiet()
            end
            local at = origin + (total > 0 and total + BETWEEN or 0)
            Tray(at, at + V.BUTTON_HEIGHT + PAD * 2)
            more:SetFrameLevel(frame:GetFrameLevel() + 3)
            more:ClearAllPoints(); more:SetPoint("LEFT", frame, "TOPLEFT", at + PAD, -17); more:Show()
        elseif more then more:Hide() end
        Spill(over)
        for i = used + 1, #trays do trays[i]:Hide() end
    end
    return bar
end
