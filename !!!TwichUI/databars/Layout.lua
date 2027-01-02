-- Resolve the authored layout against the available UI size. Content-sized
-- readouts may supply intrinsic text widths measured with the shared renderer.
local D = TwichUI.Databars
local L = {}
D.Layout = L

local sides = { "left", "center", "right" }
local reserve = {
    money = 105, currency = 140, item_quantity = 150, bags = 69, durability = 57,
    local_clock = 85, server_clock = 85, fps = 78, home_latency = 76, world_latency = 76,
    zone = 156, subzone = 156, coordinates = 109, xp = 208, watched_reputation = 235, adaptive_centerpiece = 310,
    map_pins = 132, notifications = 57,
}
local essentialText = { money = 39, bags = 45, durability = 43, local_clock = 51,
    server_clock = 51, fps = 47, home_latency = 39, world_latency = 39 }

local function Presentation(bar, node)
    return node.presentation or (bar.arrangement == "floating" and bar.presentation or "bare")
end

function L.HasHorizontalCenterpiece(bar)
    if bar.orientation == "vertical" then return false end
    for _, node in ipairs(bar.instances) do
        if Presentation(bar, node) == "centerpiece" then return true end
    end
    return false
end

function L.HasRailTerminals(bar)
    if bar.orientation == "vertical" or bar.arrangement ~= "continuous" or bar.presentation ~= "rail" then return false end
    for _, node in ipairs(bar.instances) do
        if node.group == "center" and Presentation(bar, node) == "centerpiece" then return true end
    end
    return false
end

function L.Dock(top, height, screenHeight, distance)
    if top <= distance then return "top" end
    if screenHeight - top - height <= distance then return "bottom" end
end

local function Size(node, style, kind, bar, measured)
    if node.provider == "separator" then
        local width = node.width or 6
        return width, math.min(6, width)
    end
    if node.provider == "spacer" then return node.width or 12, 0 end
    local caps = kind == "bare" and 0 or (kind == "centerpiece" and bar.height + 12 or bar.height)
    local fontScale = (style.fontSize or 13) / 13
    local icon = D.InstrumentShowsIcon(node) and style.icon ~= "off" and style.iconSize + style.spacing or 0
    local minText = node.display == "icon" and 0 or (essentialText[node.provider] or 22) * fontScale
    if node.display ~= "text" and style.icon ~= "off" and (node.provider == "profession" or node.provider == "mail") then
        minText = 0 -- the state glyph can stand alone on a crowded wing
    end
    local minimum = caps + style.padding * 2 + icon + minText + 1
    local preferred = (reserve[node.provider] or 128) * fontScale + caps + style.padding * 2
    if node.display == "icon" then preferred = minimum end
    if measured and not node.width and node.display ~= "icon" then
        minimum = caps + style.padding * 2 + icon + math.min(minText, measured) + 1
        preferred = caps + style.padding * 2 + icon + measured + 5
    end
    local track = D.InstrumentTrackWidth(node)
    if track then
        local label = node.reputationDisplay == "bar" and 0 or measured
        local actualCaps = kind == "rail" and 0 or caps
        local padding = actualCaps + style.padding * 2 + icon
        minimum = padding + math.min(track, 24)
        if node.reputationDisplay == "bar" then preferred = padding + track
        else preferred = padding + math.max(track, label and label + 5 or preferred - padding) end
    end
    local width = math.max(minimum, node.width or preferred)
    if bar.orientation == "vertical" then
        width = kind == "centerpiece" and bar.height + 12 or bar.height
        minimum = width
    end
    return width, minimum
end

local function Length(items, gap, field)
    local length = 0
    for i, item in ipairs(items) do length = length + item[field] + (i == 1 and 0 or gap) end
    return length
end

local function Allocate(items, budget, gap)
    while #items > 0 and Length(items, gap, "minimum") > budget + .000001 do
        local low = #items
        for i = #items - 1, 1, -1 do
            if items[i].priority < items[low].priority then low = i end
        end
        table.remove(items, low)
    end
    local minimum, desired = Length(items, gap, "minimum"), Length(items, gap, "width")
    local fraction = desired > minimum and math.max(0, math.min(1, (budget - minimum) / (desired - minimum))) or 1
    local total = 0
    for i, item in ipairs(items) do
        if i > 1 then total = total + gap end
        item.offset = total
        item.length = item.minimum + (item.width - item.minimum) * fraction
        total = total + item.length
    end
    return total
end

local function CenterSpace(groups, gap)
    if #groups.center == 0 then return 0 end
    return Length(groups.center, gap, "width")
end

local function ConstrainedInsets(bar, length, placement)
    if bar.safeArea == "full" then return 0, 0 end
    local left, right = bar.leftInset or 0, bar.rightInset or 0
    if placement and bar.orientation ~= "vertical" then
        left, right = math.max(left, placement.safeLeft or 0), math.max(right, placement.safeRight or 0)
    end
    local scale = math.min(1, math.max(0, length - 1) / math.max(1, left + right))
    return left * scale, right * scale
end

-- Resolve the drag in authored units, including the fractional distance
-- represented by the offset. Snap tolerance is supplied by the editor in
-- logical units so it remains constant on screen as the canvas zooms.
function L.PlacementAt(bar, plan, x, y, moving, tolerance)
    local vertical = bar.orientation == "vertical"
    local axis = vertical and y or x
    local start, length = 0, plan.anchorLength or 0
    if length <= 0 then return end
    if bar.placement == "anchored" then
        local at = math.max(start, math.min(start + length, axis))
        local distance, guide = tolerance or 0, nil
        local snap = tolerance and tolerance > 0 and bar.snapGuides ~= "off"
        local function Near(candidate, kind)
            local delta = math.abs(at - candidate)
            if snap and not (guide and guide.kind == "Edge") and delta < distance and candidate >= start and candidate <= start + length then
                distance, guide = delta, { at = candidate, kind = kind }
            end
        end
        Near(start, "Edge"); Near(start + length, "Edge")
        local besideEdge
        local current = plan.nodes[moving]
        if distance > 0 and not vertical and at > start and at < start + length
            and not (guide and guide.kind == "Edge") and not (current and (current.instance.cluster or current.housed))
            and moving ~= "adaptive_centerpiece" and not (type(moving) == "string" and moving:match("^cluster:")) then
            for side, pin in pairs(plan.pins or {}) do
                if pin.id ~= moving and math.abs(at - pin.inside) < distance then
                    distance = math.abs(at - pin.inside)
                    guide, besideEdge = { at = pin.inside, kind = "Pinned instrument" }, side
                end
            end
        end
        Near(start + length / 2, "Center")
        local divisions = bar.snapGuides == "tenths" and 10 or bar.snapGuides == "quarters" and 4
        if divisions then
            for i = 1, divisions - 1 do Near(start + length * i / divisions, "Guide") end
        end
        local cluster = type(moving) == "string" and tonumber(moving:match("^cluster:(%d+)$"))
            or current and current.instance.cluster
        for _, entry in ipairs(plan.ordered or {}) do
            if entry.instance.id ~= moving and (not cluster or entry.instance.cluster ~= cluster) then
                Near(entry.start, "Instrument edge")
                Near(entry.start + entry.length, "Instrument edge")
            end
        end
        at = guide and guide.at or at
        local fraction = math.floor(100 * (at - start) / length + .5)
        local edge = at == start and "start" or at == start + length and "finish" or nil
        return { anchor = fraction, offset = math.floor(at - start - length * fraction / 100 + .5),
            at = at, guide = guide and guide.kind, edge = edge,
            besideEdge = guide and guide.kind == "Pinned instrument" and besideEdge or nil }
    end
    start, length = plan.contentStart or 0, plan.contentLength or 0
    for _, entry in ipairs(plan.ordered or {}) do
        if entry.instance.id ~= moving and axis < entry.start + entry.length / 2 then
            return { before = entry.instance.id, at = entry.start }
        end
    end
    return { at = start + length }
end

-- Adopt the coordinates from the current production plan. The caller works
-- on a draft and can cancel or undo this conversion before writing a profile.
function L.ConvertToFree(bar, plan, length, originDelta)
    if bar.placement == "anchored" or length <= 0 then return false end
    local vertical = bar.orientation == "vertical"
    local seen, shell = {}, plan.shells[1]
    local function Position(at)
        at = at + (originDelta or 0)
        local pct = math.max(0, math.min(100, math.floor(at * 100 / length + .5)))
        return pct, math.max(-512, math.min(512, math.floor(at - length * pct / 100 + .5)))
    end
    for _, node in ipairs(bar.instances) do
        local rect = plan.nodes[node.id]
        if rect then
            local at = vertical and rect.y + rect.h / 2 or rect.x + rect.w / 2
            if node.group == "center" and rect.housed and shell and shell.kind == "connected" then
                bar.centerAnchor, bar.centerOffset = Position(shell.x + shell.w / 2 + (shell.centerShift or 0))
            elseif node.cluster and plan.clusters and plan.clusters[node.cluster] then
                if not seen[node.cluster] then
                    local place = plan.clusters[node.cluster]
                    at = place.start + place.length / 2
                    bar.clusters = bar.clusters or {}
                    local cluster = bar.clusters[node.cluster] or { style = {} }
                    bar.clusters[node.cluster], cluster.alignment = cluster, "center"
                    cluster.anchor, cluster.offset = Position(at)
                    seen[node.cluster] = true
                end
            else
                node.anchor, node.offset = Position(at)
                node.positionAlign = "center"
            end
        end
    end
    bar.placement = "anchored"
    return true
end

local function Positioned(bar, items, width, height, defaults, ppu, railWidth, dock, viewportOffset, flipped, flush, placement)
    local vertical = bar.orientation == "vertical"
    local length, cross = vertical and height or width, vertical and width or height
    local left, right = ConstrainedInsets(bar, length, placement)
    local outerLeft, outerRight = ConstrainedInsets(bar, length)
    local available = length - left - right
    local gap = math.max(bar.spacing, bar.dividers and 8 or 0)
    local thickness = vertical and math.min(cross, bar.width or 180) or math.min(cross, bar.height)
    local raised = math.min(cross, thickness + 12)
    local continuous = not vertical and bar.arrangement == "continuous" and bar.presentation ~= "bare"
    local housed = continuous and L.HasRailTerminals(bar) and available > raised * 5
    local shoulder = housed and math.ceil(raised * 187/140 * (ppu or 1)) / (ppu or 1) or 0
    local wingHeight = raised * .62
    local fullRail = bar.fullWidth and bar.presentation == "rail" and railWidth
    local shellLength = fullRail or length
    local shellStart = (length - shellLength) / 2 - (fullRail and viewportOffset or 0)
    local terminals = bar.terminalStyle or "automatic"
    if terminals == "automatic" then terminals = bar.fullWidth and dock and "flush" or "decorative" end
    local cap = housed and terminals == "decorative" and raised * .75 or 0
    local function Box(start, span, depth)
        if vertical then return (cross - depth) / 2, start, depth, span end
        local y = (cross - depth) / 2
        if housed and depth == wingHeight then
            y = flush and (dock == "top" and 0 or cross - depth)
                or (cross - raised) / 2 + (flipped and 0 or raised - depth)
        end
        return start, y, span, depth
    end

    local units, clusters = {}, {}
    for index, entry in ipairs(items) do
        local node = entry.instance
        local center = housed and node.group == "center"
        local id = center and "centerpiece" or node.cluster
        local unit = id and clusters[id]
        if not unit then
            local setting = type(id) == "number" and bar.clusters and bar.clusters[id]
            local defaultAnchor = node.group == "right" and 100 or node.group == "center" and 50 or 0
            unit = { cells = {}, order = index, center = center, setting = setting, id = id,
                besideEdge = not id and node.besideEdge or nil,
                gap = setting and setting.spacing and math.max(setting.spacing, bar.dividers and 8 or 0) or gap,
                point = center and (bar.centerAnchor or 50) or setting and setting.anchor or node.anchor or defaultAnchor,
                offset = center and (bar.centerOffset or 0) or setting and setting.offset or node.offset or 0,
                align = center and "center" or setting and setting.alignment or node.positionAlign or "center" }
            units[#units + 1] = unit
            if id then clusters[id] = unit end
        end
        local flex = node.provider == "spacer" and node.flexible
        if flex then
            entry.width, entry.minimum = 0, 0
            unit.flex = (unit.flex or 0) + 1
        elseif node.provider == "spacer" then entry.minimum = entry.width end
        if center and entry.kind == "centerpiece" then
            local _, minimum = Size(node, entry.style, "bare", bar)
            entry.minimum = math.max(1, minimum)
            entry.width = math.max(entry.minimum, entry.width - 2 * shoulder)
        end
        unit.cells[#unit.cells + 1] = entry
    end
    for _, unit in ipairs(units) do
        local housing = unit.center and 2 * shoulder or 0
        unit.minimum = Length(unit.cells, unit.gap, "minimum") + housing
        unit.width = Length(unit.cells, unit.gap, "width") + housing
        if unit.flex and unit.setting and unit.setting.width then
            unit.width = math.max(unit.width, unit.setting.width)
        end
        unit.priority = 0
        for _, entry in ipairs(unit.cells) do
            unit.priority = math.max(unit.priority, entry.priority)
        end
        if unit.center then unit.priority = math.huge end
        unit.desired = length * unit.point / 100 + unit.offset
    end
    local anchored = bar.placement == "anchored"
    if anchored then
        table.sort(units, function(a, b)
            if a.desired == b.desired then return a.order < b.order end
            return a.desired < b.desired
        end)
    end
    -- Explicit endpoint units sit outside automatic avoidance, never outside
    -- authored insets. Reserve their width before fitting the other readings.
    local first, last
    local edgeUnits, pins = {}, {}
    if anchored and not vertical and #units > 0 then
        local a, b = units[1], units[#units]
        if a.align == "start" and a.desired == 0 and not a.flex and not a.besideEdge then first = a end
        if b.align == "finish" and b.desired == length and not b.flex and not b.besideEdge then last = b end
        local required = (first and first.width + gap or 0) + (last and last.width + gap or 0)
        local remaining = length - math.max(left, outerLeft + (first and first.width + gap or 0))
            - math.max(right, outerRight + (last and last.width + gap or 0))
        if required > 0 and remaining >= 0 then
            local function Pin(unit, start)
                unit.length, unit.start, unit.wanted = unit.width, start, start
            end
            if last then
                table.remove(units)
                Pin(last, length - outerRight - last.width)
                right = math.max(right, outerRight + last.width + gap)
            end
            if first then
                table.remove(units, 1)
                Pin(first, outerLeft)
                left = math.max(left, outerLeft + first.width + gap)
            end
            -- Only deliberate neighbor drops may share a pin's space outside
            -- automatic avoidance. Keep that space clear of the centerpiece.
            local function ReserveNeighbors(pin, side)
                local firstCell = pin.cells[1].instance
                local startSide = side == "start"
                local inside = startSide and pin.start + pin.length or pin.start
                local limit = startSide and length - right or left
                for _, unit in ipairs(units) do
                    if unit.center then
                        local reach = unit.width / 2 + gap
                        limit = startSide and math.min(limit, unit.desired - reach) or math.max(limit, unit.desired + reach)
                    end
                end
                local i = startSide and 1 or #units
                while i >= 1 and i <= #units do
                    local unit = units[i]
                    local room = (startSide and limit - inside or inside - limit) - gap
                    if not unit.flex and unit.besideEdge == side and room >= unit.minimum then
                        table.remove(units, i)
                        local span = math.min(unit.width, room)
                        Pin(unit, startSide and inside + gap or inside - gap - span)
                        unit.length, unit.resolvedBesideEdge = span, side
                        edgeUnits[#edgeUnits + 1] = unit
                        inside = startSide and unit.start + span or unit.start
                    elseif startSide then i = i + 1 end
                    if not startSide then i = i - 1 end
                end
                pins[side] = { id = firstCell.id, inside = inside }
                if startSide then left = math.max(left, inside + gap)
                else right = math.max(right, length - inside + gap) end
            end
            if first then ReserveNeighbors(first, "start") end
            if last then ReserveNeighbors(last, "finish") end
            available = length - left - right
        else
            -- Very narrow rail. Let normal allocation compress the pins too.
            if first then left = outerLeft end
            if last then right = outerRight end
            first, last, available = nil, nil, length - left - right
        end
    end
    local used = Allocate(units, available, gap)
    if #units == 0 then housed = false end
    if housed then
        local found
        for _, unit in ipairs(units) do if unit.center then found = true; break end end
        housed = found == true
    end
    local flex = 0
    if not anchored then
        for _, unit in ipairs(units) do flex = flex + (unit.flex or 0) end
    end
    local spare = flex > 0 and math.max(0, available - used) / flex or 0
    local position, centerIndex = left, nil
    for i, unit in ipairs(units) do
        unit.length = unit.length + (unit.flex or 0) * spare
        local fraction = unit.align == "start" and 0 or unit.align == "finish" and 1 or .5
        unit.wanted = unit.desired - unit.length * fraction
        if unit.center then
            unit.wanted = math.max(shellStart + cap, math.min(shellStart + shellLength - cap - unit.length, unit.wanted))
            centerIndex = i
        end
        unit.start = anchored and math.max(position, unit.wanted) or position
        position = unit.start + unit.length + gap
    end
    local function Pack(group, start, finish)
        for i = #group, 1, -1 do
            local unit = group[i]
            unit.start = math.min(unit.wanted, finish - unit.length)
            finish = unit.start - gap
        end
        for _, unit in ipairs(group) do
            unit.start = math.max(unit.start, start)
            start = unit.start + unit.length + gap
        end
    end
    if anchored and centerIndex then
        -- The connected housing owns its anchor. Fit crowded readouts into
        -- the remaining space on each side using the ordinary width priorities.
        local center, finish = units[centerIndex], length - right
        center.start = math.max(left, math.min(finish - center.length, center.wanted))
        local function FitSide(first, last, start, stop, combined)
            local group = {}
            for i = first, last do group[#group + 1] = units[i] end
            -- Before dropping a reading on a crowded wing, allow a
            -- recognizable glyph to carry it. Text-only choices stay text.
            if Length(group, gap, "minimum") > stop - start then
                for _, unit in ipairs(group) do
                    for _, entry in ipairs(unit.cells) do
                        local node, style = entry.instance, entry.style
                        if entry.kind == "bare" and node.display ~= "text" and style.icon ~= "off"
                            and (node.provider == "hearthstone" or node.provider == "bags"
                                or node.provider == "durability" or node.provider == "currency"
                                or node.provider == "mail" or node.provider == "profession") then
                            entry.minimum = math.min(entry.minimum, style.iconSize + 2 * style.padding + 2)
                            entry.compactIcon = true
                        end
                    end
                    unit.minimum = Length(unit.cells, unit.gap, "minimum")
                end
            end
            Allocate(group, math.max(0, stop - start), gap)
            for _, unit in ipairs(group) do
                local fraction = unit.align == "start" and 0 or unit.align == "finish" and 1 or .5
                unit.wanted = unit.desired - unit.length * fraction
                combined[#combined + 1] = unit
            end
            Pack(group, start, stop)
        end
        local arranged = {}
        FitSide(1, centerIndex - 1, left, center.start - gap, arranged)
        arranged[#arranged + 1] = center
        FitSide(centerIndex + 1, #units, center.start + center.length + gap, finish, arranged)
        units = arranged
    elseif anchored then Pack(units, left, length - right) end
    if first then table.insert(units, 1, first) end
    if last then units[#units + 1] = last end
    if #edgeUnits > 0 then
        for _, unit in ipairs(edgeUnits) do units[#units + 1] = unit end
        table.sort(units, function(a, b)
            if a.start == b.start then return a.order < b.order end
            return a.start < b.start
        end)
    end
    for i, unit in ipairs(units) do
        if unit.flex and anchored and not (unit.setting and unit.setting.width) and not unit.center then
            local nextUnit = units[i + 1]
            local endOfUnit = nextUnit and nextUnit.start - gap or length - right
            unit.length = math.max(unit.length, endOfUnit - unit.start)
        end
    end

    local nodes, shells, dividers, ordered, clusterBounds, anchors = {}, {}, {}, {}, {}, {}
    local function Shell(start, span, depth, kind, style, centerWidth, centerShift)
        local x, y, w, h = Box(start, span, depth)
        if kind == "connected" and flush then
            y = (dock == "top" and 0 or cross - wingHeight) - (flipped and 0 or raised - wingHeight)
        end
        shells[#shells + 1] = { x = x, y = y, w = w, h = h, kind = kind, style = style, vertical = vertical,
            centerWidth = centerWidth, centerShift = centerShift, flipped = flipped, flat = flush, terminals = terminals }
    end
    if continuous then
        local style = D.Config.Style(defaults, bar.style)
        if housed then
            for _, unit in ipairs(units) do
                if unit.center then
                    if terminals == "decorative" and (unit.start < shellStart + cap
                        or unit.start + unit.length > shellStart + shellLength - cap) then terminals = "flush" end
                    Shell(shellStart, shellLength, raised, "connected", style, unit.length,
                        unit.start + unit.length / 2 - shellStart - shellLength / 2)
                    break
                end
            end
        else
            if bar.terminalStyle == "borderless" then style.border = "off" end
            Shell(shellStart, shellLength, thickness, bar.presentation, style)
        end
    end
    for _, unit in ipairs(units) do
        local embedded = housed and unit.center
        local padding = embedded and shoulder or 0
        if bar.arrangement == "groups" and bar.presentation ~= "bare" then
            Shell(unit.start, unit.length, thickness, bar.presentation,
                D.Config.Style(defaults, bar.style, unit.setting and unit.setting.style))
        end
        if type(unit.id) == "number" then
            local x, y, w, h = Box(unit.start, unit.length, housed and wingHeight or thickness)
            clusterBounds[unit.id] = { x = x, y = y, w = w, h = h, start = unit.start, length = unit.length,
                axis = unit.start + unit.length * (unit.align == "start" and 0 or unit.align == "finish" and 1 or .5) }
        end
        local content = math.max(0, unit.length - padding * 2)
        local consumed = Allocate(unit.cells, content, unit.gap)
        local expansion = unit.flex and math.max(0, content - consumed) / unit.flex or 0
        local extra = 0
        for i, entry in ipairs(unit.cells) do
            local node = entry.instance
            local span = entry.length + (node.flexible and expansion or 0)
            local start = unit.start + padding + entry.offset + extra
            extra = extra + span - entry.length
            local depth = housed and (embedded and not flush and raised or wingHeight) or thickness
            entry.start, entry.length = start, span
            entry.besideEdge = unit.resolvedBesideEdge
            local insetLeft, insetRight = embedded and i == 1 and shoulder or 0, embedded and i == #unit.cells and shoulder or 0
            entry.x, entry.y, entry.w, entry.h = Box(start - insetLeft, math.max(.001, span + insetLeft + insetRight), depth)
            if embedded then entry.housed, entry.insetLeft, entry.insetRight = true, insetLeft, insetRight end
            if bar.arrangement == "floating" and vertical and entry.kind ~= "bare" then
                if entry.w >= entry.h + 2 * entry.style.padding + 2 then
                    Shell(start, span, depth, entry.kind, entry.style)
                    entry.housed = true
                else entry.kind = "bare" end
            end
            nodes[node.id] = entry
            ordered[#ordered + 1] = entry
            if bar.dividers and i > 1 and node.provider ~= "separator" and unit.cells[i - 1].instance.provider ~= "separator" then
                local x, y, w, h = Box(start - unit.gap / 2 - 2, 4, depth)
                dividers[#dividers + 1] = { x = x, y = y, w = w, h = h, vertical = vertical }
            end
        end
        if anchored and #unit.cells > 0 then
            local fraction = unit.align == "start" and 0 or unit.align == "finish" and 1 or .5
            local first, last = unit.cells[1].instance.id, unit.cells[#unit.cells].instance.id
            anchors[#anchors + 1] = { key = unit.center and "centerpiece" or unit.id and ("cluster-" .. unit.id) or first,
                first = first, last = last, fraction = fraction, percent = unit.point, offset = unit.offset,
                requested = unit.desired, resolved = unit.start + fraction * unit.length }
        end
    end
    return { nodes = nodes, shells = shells, dividers = dividers, ordered = ordered, clusters = clusterBounds,
        contentStart = left, contentLength = available, anchorLength = length, anchors = anchors, pins = pins }
end

function L.PlanPlacement(bar, place, defaults, naturalWidths)
    return L.Plan(bar, place.width, place.height, defaults, place.ppu, place.railWidth, place.dock, place.shift, place, naturalWidths)
end

function L.Plan(bar, width, height, defaults, ppu, railWidth, dock, viewportOffset, placement, naturalWidths)
    local vertical = bar.orientation == "vertical"
    local orientation = bar.centerpieceOrientation or "automatic"
    if orientation == "automatic" then orientation = dock == "top" and "downward" or "upward" end
    local flush = not vertical and orientation == "flush"
    local flipped = not vertical and (orientation == "downward" or (flush and dock == "top"))
    local aligned = L.HasHorizontalCenterpiece(bar)
    local length = vertical and height or width
    local cross = vertical and width or height
    local groups = { left = {}, center = {}, right = {} }
    local byID, shells, dividers = {}, {}, {}
    local arrangement = bar.arrangement
    local boundedThickness = vertical and math.min(cross, bar.width or 180) or math.min(cross, bar.height)
    local widthStyle = defaults
    local positioned = bar.placement == "flow" or bar.placement == "anchored"
    local items = positioned and {}
    for _, node in ipairs(bar.instances) do
        local kind = Presentation(bar, node)
        local cluster = positioned and bar.clusters and bar.clusters[node.cluster]
        local group = groups[node.group] and node.group or "left"
        local groupStyle = cluster and cluster.style or bar.groups and bar.groups[group] or {}
        local style = D.Config.Style(widthStyle, bar.style, groupStyle, node.style)
        if kind ~= "bare" and kind ~= "rail"
            and not (bar.style.font or groupStyle.font or node.style.font) then
            style.font = "headingSemibold"
            style.fontSize = style.fontSize or 15
        end
        -- Default glyphs have transparent padding. Keep the actual artwork
        -- legible at different UI scales. Authored overrides remain logical.
        if ppu and not (node.style.iconSize or groupStyle.iconSize or bar.style.iconSize) then
            local pixels = kind == "ribbon" and 24 or kind == "bare" and 18 or 21
            style.iconSize = math.min(bar.height - 2, pixels / ppu)
        end
        style.authoredIcon = (node.style.iconSize or groupStyle.iconSize or bar.style.iconSize) and true or nil
        if bar.placement == "anchored" and not vertical and not node.cluster and not node.style.alignment then
            if node.positionAlign == "finish" and node.anchor == 100 then style.alignment = "RIGHT"
            elseif node.positionAlign == "start" and node.anchor == 0 then style.alignment = "LEFT" end
        end
        local preferred, minimum = Size(node, style, kind, bar, naturalWidths and naturalWidths[node.id])
        local override = node.priority or 50
        local list = items or groups[group]
        list[#list + 1] = { instance = node, style = style, kind = kind, width = preferred,
            minimum = minimum, priority = override }
    end
    if positioned then
        return Positioned(bar, items, width, height, defaults, ppu, railWidth, dock, viewportOffset, flipped, flush, placement)
    end
    -- Vertical bars stack upright, individually capped rows. Never rotate the
    -- artwork or derive cap length from the width of the entire column.
    local framed = arrangement ~= "floating" and bar.presentation ~= "bare"
    if vertical then
        -- A column follows authored group order without requiring symmetric
        -- empty space above and below a center row.
        for _, side in ipairs({ "center", "right" }) do
            for _, entry in ipairs(groups[side]) do groups.left[#groups.left + 1] = entry end
            groups[side] = {}
        end
    end
    local joined = framed and not vertical
    local gap = math.max(bar.spacing, bar.dividers and 8 or 0)
    local raised = math.min(cross, boundedThickness + 12)
    local connected = L.HasRailTerminals(bar) and length > raised * 5
    local shoulder = 0
    if connected then
        -- Reserve one pair of shoulders for the housing. Each readout inside
        -- consumes only its own content width.
        shoulder = math.ceil(raised * 187/140 * (ppu or 1)) / (ppu or 1)
        for _, cell in ipairs(groups.center) do
            if cell.kind == "centerpiece" then
                local _, minimum = Size(cell.instance, cell.style, "bare", bar)
                cell.minimum = math.max(86, minimum)
                cell.width = math.max(cell.minimum, cell.width - shoulder * 2)
                cell.priority = math.huge
            end
        end
    end
    local ends = connected and raised * .22 or bar.presentation == "rail" and 0 or boundedThickness / 2
    local outer = joined and math.min(ends + defaults.padding, length / 4) or 0
    local usable = math.max(0, length - 2 * outer)
    local wingGap = math.max(gap, arrangement == "groups" and 2 * outer + defaults.padding or defaults.padding)
    local hasWings = #groups.left > 0 or #groups.right > 0
    -- Reserve equal room on either side of the centered group. The center therefore
    -- stays at the actual midpoint even when the left and right contents differ.
    local wingMinimum = math.max(Length(groups.left, gap, "minimum"), Length(groups.right, gap, "minimum"))
    local housing = shoulder * 2
    local centerMinimum = Length(groups.center, gap, "minimum") + housing
    local spare = usable - 2 * (wingMinimum + wingGap)
    local centerBudget = math.max(centerMinimum, spare)
    local compactLimit = math.max(usable * .46, math.min(centerMinimum, spare), housing + 86)
    local centerLimit = hasWings and math.min(compactLimit, CenterSpace(groups, gap) + housing, centerBudget, usable) or usable
    local center = Allocate(groups.center, math.max(0, centerLimit - housing), gap)
    if center > 0 then center = center + housing end
    local wingSpace = math.max(0, (usable - center) / 2 - (center > 0 and wingGap or 0))
    if center == 0 and #groups.left > 0 and #groups.right > 0 and arrangement == "groups" then
        wingSpace = math.max(0, wingSpace - outer)
    end
    if connected and center > 0 and wingSpace < wingMinimum then
        -- On a constrained rail allow compact text to take precedence over
        -- glyphs before dropping any entire provider.
        for _, side in ipairs({ "left", "right" }) do
            for _, entry in ipairs(groups[side]) do
                if entry.instance.display ~= "icon" and entry.kind == "bare" then
                    entry.minimum = math.max(1, entry.minimum - entry.style.iconSize)
                end
            end
        end
    end
    local left = Allocate(groups.left, (#groups.right == 0 and center == 0) and usable or wingSpace, gap)
    local rightBudget = (#groups.left == 0 and center == 0) and usable - left or wingSpace
    local rightInset = math.min(bar.rightInset, math.max(0, rightBudget - Length(groups.right, gap, "width")))
    local right = Allocate(groups.right, math.max(0, rightBudget - rightInset), gap)
    local sizes = { left = left, center = center, right = right }
    local starts = { left = outer, center = (length - center) / 2, right = length - outer - rightInset - right }
    local wingHeight = raised * .62
    local function Band(thickness)
        if flush then
            if dock == "top" then return 0 end
            if dock == "bottom" then return cross - thickness end
        elseif aligned then
            return flipped and 0 or cross - thickness
        end
        return (cross - thickness) / 2
    end
    local function Box(start, span, thickness)
        if vertical then return (cross - thickness) / 2, start, thickness, span end
        return start, Band(thickness), span, thickness
    end
    local function Shell(start, span, kind, style)
        if span <= boundedThickness then return end
        local x, y, w, h = Box(start, span, boundedThickness)
        shells[#shells + 1] = { x = x, y = y, w = w, h = h, kind = kind, style = style, vertical = vertical }
    end
    if joined and arrangement == "continuous" then
        -- Only the passive background reaches the screen edges. Hit regions
        -- and readouts stay within the safe span calculated by the HUD.
        local fullRail = bar.fullWidth and bar.presentation == "rail" and railWidth
        local span = fullRail or length
        local shift = fullRail and viewportOffset
        local shellStart = (length - span) / 2 - (shift or 0)
        if connected and center > 0 and span - center > raised * 1.5 then
            local y = (cross - raised) / 2
            if flush then y = Band(wingHeight) - (flipped and 0 or raised - wingHeight) end
            local terminals = bar.terminalStyle or "automatic"
            if terminals == "automatic" then terminals = bar.fullWidth and dock and "flush" or "decorative" end
            shells[1] = { x = shellStart, y = y, w = span, h = raised, kind = "connected",
                centerWidth = center, centerShift = shift, flipped = flipped, flat = flush, terminals = terminals,
                style = D.Config.Style(defaults, bar.style) }
        else
            connected = false
            local style = D.Config.Style(defaults, bar.style)
            if bar.terminalStyle == "borderless" and L.HasRailTerminals(bar) then style.border = "off" end
            Shell(shellStart, span, bar.presentation, style)
        end
    end
    for _, side in ipairs(sides) do
        if joined and arrangement == "groups" and sizes[side] > 0 then
            local pad = outer
            Shell(starts[side] - pad, sizes[side] + pad * 2, bar.presentation,
                D.Config.Style(defaults, bar.style, bar.groups[side]))
        end
        for i, entry in ipairs(groups[side]) do
            local thickness = entry.kind == "centerpiece" and not flush and raised or boundedThickness
            local housed = connected and side == "center"
            local start = starts[side] + entry.offset + (housed and shoulder or 0)
            local insetLeft = housed and i == 1 and shoulder or 0
            local insetRight = housed and i == #groups.center and shoulder or 0
            entry.x, entry.y, entry.w, entry.h = Box(start - insetLeft, entry.length + insetLeft + insetRight,
                housed and not flush and raised or thickness)
            if housed then
                entry.housed, entry.insetLeft, entry.insetRight = true, insetLeft, insetRight
                entry.shoulder = math.min(insetLeft, insetRight)
            end
            if connected and (side ~= "center" or flush) then
                entry.h = wingHeight
                entry.y = flush and Band(wingHeight) or (cross - raised) / 2 + (flipped and 0 or raised - wingHeight)
            end
            if vertical and framed and not entry.instance.presentation and entry.instance.provider ~= "separator"
                and entry.instance.provider ~= "spacer" then
                entry.kind = bar.presentation == "rail" and "instrument" or bar.presentation
            end
            if vertical and entry.kind ~= "bare" then
                if entry.w >= entry.h + 2 * entry.style.padding + 2 then
                    shells[#shells + 1] = { x = entry.x, y = entry.y, w = entry.w, h = entry.h,
                        kind = entry.kind, style = entry.style, vertical = true }
                    entry.housed = true
                else entry.kind = "bare" end
            end
            byID[entry.instance.id] = entry
            if not vertical and bar.dividers and i > 1 and entry.instance.provider ~= "separator"
                and groups[side][i - 1].instance.provider ~= "separator" then
                local x, y, w, h = Box(start - gap / 2 - 2, 4, boundedThickness)
                if connected then y, h = entry.y, entry.h end
                dividers[#dividers + 1] = { x = x, y = y, w = w, h = h, vertical = vertical }
            end
        end
    end
    return { nodes = byID, shells = shells, dividers = dividers }
end

function L.Height(bar)
    if bar.orientation == "vertical" then
        local count = math.max(1, #bar.instances)
        local height = count * bar.height + (count - 1) * math.max(bar.spacing, bar.dividers and 8 or 0)
        for _, node in ipairs(bar.instances) do
            if node.presentation == "centerpiece" then height = height + 12 end
        end
        return height
    end
    return L.HasHorizontalCenterpiece(bar) and bar.height + 12 or bar.height
end

-- Insertion follows the intervals from the layout plan. Within a gap the
-- closest visible edge wins, with ties resolving before the following item.
function L.Insertion(bar, nodes, x, y, moving)
    local vertical = bar.orientation == "vertical"
    local cursor = vertical and y or x
    local target, bounds, edge, distance
    for _, instance in ipairs(bar.instances) do
        local rect = nodes[instance.id]
        if rect then
            local start, span = vertical and rect.y or rect.x, vertical and rect.h or rect.w
            local nearest = math.max(start, math.min(start + span, cursor))
            local delta = math.abs(cursor - nearest)
            if not distance or delta < distance or (delta == distance and start >= cursor and start > edge) then
                target, bounds, edge, distance = instance, rect, nearest, delta
            end
        end
    end
    if not target then return end
    if target.id == moving then return nil, true end
    local middle = vertical and bounds.y + bounds.h / 2 or bounds.x + bounds.w / 2
    local after = cursor >= middle
    local before = not after and target.id or nil
    if after then
        local following
        for _, instance in ipairs(bar.instances) do
            if following and instance.group == target.group and instance.id ~= moving then
                before = instance.id
                break
            end
            if instance == target then following = true end
        end
    end
    return { side = target.group, before = before, target = target, after = after,
        line = vertical and "h" or "v", x = bounds.x + (after and bounds.w or 0),
        y = bounds.y + (vertical and after and bounds.h or 0), h = bounds.h }
end
