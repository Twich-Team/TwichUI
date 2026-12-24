-- C.LineChart: one or more values over time, drawn from the theme's own color and typography roles.
--
--   local chart = C.LineChart(ctx, parent, width, height)
--   chart:SetData({ { points = { { x, y }, ... }, role = "agedBrass", label = "Memory" }, ... }, {
--       formatX = function(x) end, formatY = function(y) end,   -- axis ends and the hover readout
--       zero = true,      -- the scale starts at zero; false: near the lowest value, so a slow rise can be seen
--       empty = "words shown when there is nothing to draw",
--   })
--
-- Points are in x order. More points than the chart has room for are thinned, keeping each stretch's highest, so a
-- single bad moment never disappears. Hovering reads the nearest moment. Nothing runs unless the pointer is on it.
local R = TwichUI
local C = R.DesignComponents

local LEFT, TOP, BOTTOM, RIGHT = 62, 22, 20, 8
local MAX_POINTS = 160

local function Thin(points)
    local n = #points
    if n <= MAX_POINTS then return points end
    local out = { points[1] }
    local step = (n - 2) / (MAX_POINTS - 2)
    for i = 0, MAX_POINTS - 3 do
        local best
        for j = math.floor(2 + i * step), math.floor(1 + (i + 1) * step) do
            local p = points[j]
            if p and (not best or p[2] > best[2]) then best = p end
        end
        if best then out[#out + 1] = best end
    end
    out[#out + 1] = points[n]
    return out
end

function C.LineChart(ctx, parent, width, height)
    local f = C.Frame(ctx, "Frame", parent)
    f:SetSize(width, height)
    local plotW, plotH = width - LEFT - RIGHT, height - TOP - BOTTOM
    local plot = C.Frame(ctx, "Frame", f)
    plot:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", LEFT, BOTTOM)
    plot:SetSize(plotW, plotH)

    local function Words(justify)
        local t = C.Text(ctx, f, "supporting", "", "supportText")
        t:SetJustifyH(justify or "LEFT"); t:SetWordWrap(false)
        return t
    end
    local high, low, first, last, readout, legend, empty = Words("RIGHT"), Words("RIGHT"), Words(), Words("RIGHT"), Words("RIGHT"), Words(), Words()
    high:SetPoint("TOPRIGHT", f, "TOPLEFT", LEFT - 6, -TOP + 6); high:SetWidth(LEFT - 6)
    low:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT", LEFT - 6, BOTTOM - 6); low:SetWidth(LEFT - 6)
    first:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", LEFT, 0)
    last:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -RIGHT, 0)
    legend:SetPoint("TOPLEFT", f, "TOPLEFT", LEFT, 0)
    readout:SetPoint("TOPRIGHT", f, "TOPRIGHT", -RIGHT, 0)
    empty:SetPoint("CENTER", plot, "CENTER")

    local grid = {}
    for i = 0, 2 do
        local g = plot:CreateTexture(nil, "BACKGROUND")
        g:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", 0, math.floor(plotH * i / 2))
        g:SetSize(plotW, 1)
        grid[#grid + 1] = g
    end
    local cursor = plot:CreateTexture(nil, "ARTWORK")
    cursor:SetSize(1, plotH); cursor:Hide()

    local lines, dots, used, dotsUsed = {}, {}, 0, 0
    local series, options, scale = {}, {}, nil

    local function Dot(x, y, role)
        dotsUsed = dotsUsed + 1
        local d = dots[dotsUsed]
        if not d then d = plot:CreateTexture(nil, "ARTWORK"); dots[dotsUsed] = d end
        d:ClearAllPoints(); d:SetPoint("CENTER", plot, "BOTTOMLEFT", x, y); d:SetSize(3, 3)
        local r, g, b = ctx:Color(role); d:SetColorTexture(r, g, b, 1); d:Show()
    end
    local function Stroke(x1, y1, x2, y2, role)
        if not plot.CreateLine then Dot(x2, y2, role) return end
        used = used + 1
        local l = lines[used]
        if not l then l = plot:CreateLine(nil, "ARTWORK"); lines[used] = l end
        local r, g, b = ctx:Color(role); l:SetColorTexture(r, g, b, 1); l:SetThickness(1.5)
        l:SetStartPoint("BOTTOMLEFT", plot, x1, y1)
        l:SetEndPoint("BOTTOMLEFT", plot, x2, y2)
        l:Show()
    end

    local function Draw()
        for _, l in ipairs(lines) do l:Hide() end
        for _, d in ipairs(dots) do d:Hide() end
        used, dotsUsed, scale = 0, 0, nil
        local r, g, b = ctx:Color("supportText")
        for _, t in ipairs(grid) do t:SetColorTexture(r, g, b, .18) end
        cursor:SetColorTexture(r, g, b, .5); cursor:Hide()
        local x0, x1, y0, y1
        for _, s in ipairs(series) do
            for _, p in ipairs(s.points) do
                x0, x1 = math.min(x0 or p[1], p[1]), math.max(x1 or p[1], p[1])
                y0, y1 = math.min(y0 or p[2], p[2]), math.max(y1 or p[2], p[2])
            end
        end
        local none = x0 == nil
        empty:SetShown(none); empty:SetText(options.empty or "")
        for _, w in ipairs({ high, low, first, last, legend }) do w:SetShown(not none) end
        readout:SetText("")
        if none then return end
        local formatX, formatY = options.formatX or tostring, options.formatY or tostring
        if options.zero == false then
            -- never narrower than a tenth of the value, so ordinary jitter doesn't look like a climb
            local span = math.max(y1 - y0, y1 * .1)
            y0 = math.max(0, y0 - span * .1); y1 = y0 + span * 1.2
        else
            y0 = 0
            y1 = y1 > 0 and y1 * 1.1 or 1
        end
        if y1 <= y0 then y1 = y0 + 1 end
        scale = { x0 = x0, x1 = x1, y0 = y0, y1 = y1 }
        local function X(x) return x1 > x0 and (x - x0) / (x1 - x0) * plotW or plotW / 2 end
        local function Y(y) return (y - y0) / (y1 - y0) * plotH end
        high:SetText(formatY(y1)); low:SetText(formatY(y0))
        first:SetText(formatX(x0)); last:SetText(formatX(x1))
        local names = {}
        for _, s in ipairs(series) do
            local role = s.role or "agedBrass"
            local r2, g2, b2 = ctx:Color(role)
            if s.label then names[#names + 1] = ("|cff%02x%02x%02x%s|r"):format(r2 * 255, g2 * 255, b2 * 255, s.label) end
            local points = Thin(s.points)
            if #points == 1 then Dot(X(points[1][1]), Y(points[1][2]), role) end
            for i = 2, #points do
                local a, z = points[i - 1], points[i]
                Stroke(X(a[1]), Y(a[2]), X(z[1]), Y(z[2]), role)
            end
        end
        legend:SetText(table.concat(names, "   "))
    end

    local function Read()
        if not scale or not GetCursorPosition then return end
        local px = GetCursorPosition() / plot:GetEffectiveScale() - (plot:GetLeft() or 0)
        px = math.max(0, math.min(plotW, px))
        local x = scale.x0 + (scale.x1 - scale.x0) * px / plotW
        local at, words = nil, {}
        for _, s in ipairs(series) do
            local best
            for _, p in ipairs(s.points) do
                if not best or math.abs(p[1] - x) < math.abs(best[1] - x) then best = p end
            end
            if best then
                at = at or best[1]
                words[#words + 1] = (s.label and (s.label .. " ") or "") .. (options.formatY or tostring)(best[2])
            end
        end
        if not at then return end
        readout:SetText((options.formatX or tostring)(at) .. ":  " .. table.concat(words, ", "))
        cursor:ClearAllPoints()
        cursor:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", scale.x1 > scale.x0 and (at - scale.x0) / (scale.x1 - scale.x0) * plotW or plotW / 2, 0)
        cursor:Show()
    end
    local function Leave()
        f:SetScript("OnUpdate", nil)
        readout:SetText(""); cursor:Hide()
    end
    f:EnableMouse(true)
    f:SetScript("OnEnter", function() f:SetScript("OnUpdate", Read) end)
    f:SetScript("OnLeave", Leave)
    f:HookScript("OnHide", Leave)

    function f:SetData(list, opts)
        series, options = list or {}, opts or {}
        Draw()
    end
    ctx:Bind(f, Draw)
    return f
end
