-- One authored layout solves against the available UI size. Widths come from
-- the provider's reserved text and configured media, never from a live value.
local D = TwichUI.Databars
local L = {}
D.Layout = L

local sides = { "left", "center", "right" }
local reserve = {
    money = 105, currency = 140, item_quantity = 150, bags = 69, durability = 57,
    local_clock = 85, server_clock = 85, fps = 78, home_latency = 76, world_latency = 76,
    zone = 156, subzone = 156, coordinates = 109, xp = 208, watched_reputation = 235,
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

local function Size(node, style, kind, bar)
    if node.provider == "separator" then return 6, 6 end
    if node.provider == "spacer" then return node.width or 12, 0 end
    local caps = kind == "bare" and 0 or (kind == "centerpiece" and bar.height + 12 or bar.height)
    local fontScale = (style.fontSize or 13) / 13
    local icon = node.display == "text" and 0 or style.iconSize + style.spacing
    local minText = node.display == "icon" and 0 or (essentialText[node.provider] or 22) * fontScale
    local minimum = caps + style.padding * 2 + icon + minText + 1
    local preferred = (reserve[node.provider] or 128) * fontScale + caps + style.padding * 2
    if node.display == "icon" then preferred = minimum end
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

function L.Plan(bar, width, height, defaults, ppu, railWidth, dock)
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
    for _, node in ipairs(bar.instances) do
        local kind = Presentation(bar, node)
        local style = D.Config.Style(widthStyle, bar.style, bar.groups[node.group], node.style)
        if kind ~= "bare" and kind ~= "rail"
            and not (bar.style.font or bar.groups[node.group].font or node.style.font) then
            style.font = "headingSemibold"
            style.fontSize = style.fontSize or 15
        end
        -- Default glyphs have transparent padding. Keep the actual artwork
        -- legible at different UI scales. Authored overrides remain logical.
        if ppu and not (node.style.iconSize or bar.groups[node.group].iconSize or bar.style.iconSize) then
            local pixels = kind == "ribbon" and 24 or kind == "bare" and 18 or 21
            style.iconSize = math.min(bar.height - 2, pixels / ppu)
        end
        local preferred, minimum = Size(node, style, kind, bar)
        local override = node.priority or 50
        local list = groups[node.group]
        list[#list + 1] = { instance = node, style = style, kind = kind, width = preferred,
            minimum = minimum, priority = override }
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
        local span = bar.fullWidth and bar.presentation == "rail" and railWidth or length
        if connected and center > 0 and span - center > raised * 1.5 then
            local y = (cross - raised) / 2
            if flush then y = Band(wingHeight) - (flipped and 0 or raised - wingHeight) end
            local terminals = bar.terminalStyle or "automatic"
            if terminals == "automatic" then terminals = bar.fullWidth and dock and "flush" or "decorative" end
            shells[1] = { x = (length - span) / 2, y = y, w = span, h = raised, kind = "connected",
                centerWidth = center, flipped = flipped, flat = flush, terminals = terminals,
                style = D.Config.Style(defaults, bar.style) }
        else
            connected = false
            local style = D.Config.Style(defaults, bar.style)
            if bar.terminalStyle == "borderless" and L.HasRailTerminals(bar) then style.border = "off" end
            Shell((length - span) / 2, span, bar.presentation, style)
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
