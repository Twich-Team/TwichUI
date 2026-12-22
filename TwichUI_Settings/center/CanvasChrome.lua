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
    earlier = { label = "Move earlier", text = "‹ Earlier" },
    later = { label = "Move later", text = "Later ›" },
    share = { label = "Share configuration", art = "share" },
}
V.BUTTON_HEIGHT = 30
local GLYPH = 20

-- The glyph on a shared button: brass, or tinted when the action destroys something. Availability is
-- shown by fading it; hover, pressed and selected are the button's own.
local function Glyph(ctx, b)
    local art = b:CreateTexture(nil, "OVERLAY")
    art:SetSize(GLYPH, GLYPH)
    local name, danger
    local function Paint()
        if not name then art:Hide(); return end
        local ppu = D.PixelsPerUnit and D.PixelsPerUnit(b) or 1
        art:SetTexture(D.Utility(name, danger and "neutral" or "brass", GLYPH * ppu))
        if danger then art:SetVertexColor(ctx:Color("error")) else art:SetVertexColor(1, 1, 1) end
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
        art, setArt = Glyph(ctx, b)
        setArt(name, entry.danger)
        if words then art:SetPoint("LEFT", 8, 0); left = 32 else art:SetPoint("CENTER") end
    end
    if options.chevron then
        local chevron = C.Art(ctx, b, "Controls/dropdown_chevron", "OVERLAY")
        chevron:SetSize(12, 9); chevron:SetPoint("RIGHT", -8, 0)
        right = 22
    end
    if words then
        b.text:ClearAllPoints(); b.text:SetPoint("LEFT", left, 0); b.text:SetPoint("RIGHT", -right, 0)
    end
    b.minimum = options.minWidth or height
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
--   bar:Add(frame, options)            options: shown(), enabled(), paint(), group, width, side = "end"
-- Controls of one group sit together and a hairline separates groups. A control that applies to this kind of
-- object but not to this one is disabled, not hidden, so its neighbours never move. side = "end" keeps wider
-- scope and destructive actions against the right edge.
function V.ContextBar(w, parent, x, y, width, scopeWidth)
    local ctx = w.ctx
    local frame = C.Frame(ctx, "Frame", parent)
    U.Place(frame, parent, x, y, width, 34)
    frame:SetFrameLevel(parent:GetFrameLevel() + 80)
    C.Fill(ctx, frame, "panelBackground", 1)
    local scope
    if scopeWidth > 0 then
        scope = C.Text(ctx, frame, "controlLabel", "", "accentText")
        scope:SetPoint("TOPLEFT", 6, -8); scope:SetWidth(scopeWidth); scope:SetWordWrap(false)
    end
    local items, naming = {}, nil
    local rules = {}
    local function Rule(i, at, row)
        local line = rules[i]
        if not line then
            line = C.Divider(ctx, frame); line:SetSize(1, 22); rules[i] = line
        end
        line:ClearAllPoints(); line:SetPoint("LEFT", frame, "TOPLEFT", at, -17 - row * 34); line:Show()
    end
    local bar = { frame = frame }
    function bar:Scope(fn) naming = fn end
    function bar:Add(control, options)
        control:SetParent(frame)
        items[#items + 1] = { control = control, options = options or {} }
        return control
    end
    -- One row where it fits. A narrow canvas wraps onto a second row over the top of the grid rather than
    -- clipping or shrinking a control.
    function bar:Paint()
        if scope then scope:SetText(naming and naming() or "") end
        local start, last, used = {}, {}, 0
        for _, item in ipairs(items) do
            local options, control = item.options, item.control
            local visible = not options.shown or options.shown() == true
            control:SetShown(visible)
            if visible then
                if options.enabled and control.SetEnabled then control:SetEnabled(options.enabled() == true) end
                if options.paint then options.paint(control) end
                item.wide = control.Fit and control:Fit() or options.width or control:GetWidth()
                local list = options.side == "end" and last or start
                list[#list + 1] = item
            end
        end
        local origin = scope and scopeWidth + 18 or 0
        local function Total(list)
            local total, group = 0, nil
            for _, item in ipairs(list) do
                if group and item.options.group ~= group then total = total + 13 end
                group = item.options.group
                total = total + item.wide + 4
            end
            return total
        end
        local tail = Total(last)
        local row, at, group = 0, origin, nil
        local function Put(item, px)
            item.control:ClearAllPoints(); item.control:SetPoint("LEFT", frame, "TOPLEFT", px, -17 - row * 34)
        end
        for _, item in ipairs(start) do
            local break_ = group and item.options.group ~= group
            local need = item.wide + (break_ and 13 or 0)
            local limit = row == 0 and width - (tail > 0 and tail + 13 or 0) or width
            if at + need > limit and at > origin then
                row, at, group, break_ = row + 1, origin, nil, false
            end
            if break_ then used = used + 1; Rule(used, at + 4, row); at = at + 13 end
            group = item.options.group
            Put(item, at); at = at + item.wide + 4
        end
        -- wider-scope and destructive actions stay against the right edge of the first row
        local first = row
        row, at, group = 0, width - tail, nil
        for _, item in ipairs(last) do
            if group and item.options.group ~= group then used = used + 1; Rule(used, at + 4, 0); at = at + 13 end
            group = item.options.group
            Put(item, at); at = at + item.wide + 4
        end
        frame:SetHeight(34 * (first + 1))
        for i = used + 1, #rules do rules[i]:Hide() end
    end
    return bar
end
