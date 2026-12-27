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
    while #items > 0 and Length(items, gap, "minimum") > budget do
        local low = #items
        for i = #items - 1, 1, -1 do
            if items[i].priority < items[low].priority then low = i end
        end
        table.remove(items, low)
    end
    local minimum, desired = Length(items, gap, "minimum"), Length(items, gap, "width")
    local fraction = desired > minimum and math.min(1, (budget - minimum) / (desired - minimum)) or 1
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

function L.Plan(bar, width, height, defaults, ppu, railWidth)
    local vertical = bar.orientation == "vertical"
    local length = vertical and height or width
    local cross = vertical and width or height
    local groups = { left = {}, center = {}, right = {} }
    local byID, shells, dividers = {}, {}, {}
    local arrangement = bar.arrangement
    local boundedThickness = vertical and math.min(cross, bar.width or 180) or math.min(cross, bar.height)
    local widthStyle = defaults
    for _, node in ipairs(bar.instances) do
        local kind = node.presentation or (arrangement == "floating" and bar.presentation or "bare")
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
    local connected = joined and arrangement == "continuous" and bar.presentation == "rail"
        and #groups.center == 1 and groups.center[1].kind == "centerpiece"
        and length > raised * 5
    if connected then
        -- The flat part is centered. Neither text nor hit targets from the
        -- wings may occupy the two sloped transitions into it.
        local cell = groups.center[1]
        cell.shoulder = math.ceil(raised * 187/140 * (ppu or 1)) / (ppu or 1)
        cell.minimum = math.max(cell.minimum, cell.shoulder * 2 + 86)
        cell.width = math.max(cell.minimum, cell.width)
    end
    local ends = connected and raised * .22 or bar.presentation == "rail" and 0 or boundedThickness / 2
    local outer = joined and math.min(ends + defaults.padding, length / 4) or 0
    local usable = math.max(0, length - 2 * outer)
    local wingGap = math.max(gap, arrangement == "groups" and 2 * outer + defaults.padding or defaults.padding)
    local hasWings = #groups.left > 0 or #groups.right > 0
    -- Reserve equal room on either side of the centered group. The center therefore
    -- stays at the actual midpoint even when the left and right contents differ.
    local wingMinimum = math.max(Length(groups.left, gap, "minimum"), Length(groups.right, gap, "minimum"))
    local centerBudget = math.max(Length(groups.center, gap, "minimum"), usable - 2 * (wingMinimum + wingGap))
    local centerLimit = hasWings and math.min(usable * .46, CenterSpace(groups, gap), centerBudget) or usable
    local center = Allocate(groups.center, centerLimit, gap)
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
    local function Box(start, span, thickness)
        if vertical then return (cross - thickness) / 2, start, thickness, span end
        return start, (cross - thickness) / 2, span, thickness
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
            shells[1] = { x = (length - span) / 2, y = (cross - raised) / 2, w = span, h = raised,
                kind = "connected", centerWidth = center, style = D.Config.Style(defaults, bar.style) }
            groups.center[1].housed = true
        else
            connected = false
            Shell((length - span) / 2, span, bar.presentation, D.Config.Style(defaults, bar.style))
        end
    end
    for _, side in ipairs(sides) do
        if joined and arrangement == "groups" and sizes[side] > 0 then
            local pad = outer
            Shell(starts[side] - pad, sizes[side] + pad * 2, bar.presentation,
                D.Config.Style(defaults, bar.style, bar.groups[side]))
        end
        for i, entry in ipairs(groups[side]) do
            local thickness = entry.kind == "centerpiece" and math.min(cross, boundedThickness + 12) or boundedThickness
            local start = starts[side] + entry.offset
            entry.x, entry.y, entry.w, entry.h = Box(start, entry.length, thickness)
            if connected and side ~= "center" then
                entry.h = raised * .62
                entry.y = (cross + raised) / 2 - entry.h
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
    for _, node in ipairs(bar.instances) do
        if node.presentation == "centerpiece" then return bar.height + 12 end
    end
    return bar.height
end
