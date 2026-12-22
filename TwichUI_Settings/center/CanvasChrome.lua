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
-- id -> label (tooltip and accessible name), text (shown while there is no artwork), glyph (an approved
-- editor glyph). Custom utility artwork is added here and nowhere else.
V.ICONS = {
    preview = { label = "Preview", text = "Preview" },
    edit = { label = "Back to editing", text = "Edit" },
    undo = { label = "Undo", text = "Undo" },
    redo = { label = "Redo", text = "Redo" },
    zoomOut = { label = "Zoom out", text = "-" },
    zoomIn = { label = "Zoom in", text = "+" },
    fit = { label = "Fit to canvas", text = "Fit" },
    actual = { label = "Actual size", text = "100%" },
    reset = { label = "Reset", text = "Reset", glyph = "restore" },   -- temporary: the editor restore glyph
    remove = { label = "Remove", text = "Remove" },
    earlier = { label = "Move earlier", text = "‹ Earlier" },
    later = { label = "Move later", text = "Later ›" },
}
V.BUTTON_HEIGHT = 30

-- A button wide enough for what it says. options: text, label, body, variant, minWidth, chevron (opens a panel)
function V.ToolButton(ctx, parent, id, click, options)
    options = options or {}
    local entry = V.ICONS[id] or {}
    local height = V.BUTTON_HEIGHT
    local glyph = not options.text and entry.glyph and C.EditorGlyphSpec and C.EditorGlyphSpec(entry.glyph, 16)
    local b = C.Button(ctx, parent, glyph and "" or options.text or entry.text or id, height, options.variant or "secondary", click, height)
    if glyph then
        local art = C.EditorGlyph(ctx, b, entry.glyph, 16, "bodyText")
        art:SetPoint("CENTER")
        b.minimum = height
    else b.minimum = options.minWidth or height end
    -- Text is measured when the button is shown and when its words change, so it is never cut off.
    local extra = 0
    if options.chevron then
        local chevron = C.Art(ctx, b, "Controls/dropdown_chevron", "OVERLAY")
        chevron:SetSize(12, 9); chevron:SetPoint("RIGHT", -8, 0)
        b.text:ClearAllPoints(); b.text:SetPoint("LEFT", 10, 0); b.text:SetPoint("RIGHT", -22, 0)
        extra = 14
    end
    function b:Fit()
        local width = glyph and height or math.max(self.minimum, C.TextWidth(self.text) + 26 + extra)
        self:SetWidth(width)
        return width
    end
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
--   bar:Add(frame, options)            options: shown(), width() or a fixed width, paint(), group
-- A change of group is drawn as extra space. Controls never move between lines.
function V.ContextBar(w, parent, x, y, width, scopeWidth)
    local ctx = w.ctx
    local frame = U.Panel(parent, x, y, width, 38, "worked_iron")
    local scope = C.Text(ctx, frame, "controlLabel", "", "accentText")
    scope:SetPoint("LEFT", 10, 0); scope:SetWidth(scopeWidth); scope:SetWordWrap(false)
    local items, naming = {}, nil
    local bar = { frame = frame }
    function bar:Scope(fn) naming = fn end
    function bar:Add(control, options)
        control:SetParent(frame)
        items[#items + 1] = { control = control, options = options or {} }
        return control
    end
    function bar:Paint()
        scope:SetText(naming and naming() or "")
        local at, group = scopeWidth + 18, nil
        for _, item in ipairs(items) do
            local options, control = item.options, item.control
            local visible = not options.shown or options.shown() == true
            control:SetShown(visible)
            if visible then
                if options.paint then options.paint(control) end
                if group and options.group ~= group then at = at + 10 end
                group = options.group
                local wide = control.Fit and control:Fit() or options.width or control:GetWidth()
                control:ClearAllPoints(); control:SetPoint("LEFT", frame, "LEFT", at, 0)
                at = at + wide + 4
            end
        end
    end
    return bar
end
