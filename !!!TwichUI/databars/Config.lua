-- Plain layout data for the designer and the runtime. Positions belong to Unlock Mode.
-- Normalize returns a detached copy and never writes a profile.
local D = TwichUI.Databars
local C = { VERSION = 1 }
D.Config = C

local MAX_ID = 999999999
local group = { left = true, center = true, right = true }
local presentation = { rail = true, instrument = true, ribbon = true, bare = true, centerpiece = true }
local display = { icon = true, text = true, both = true }
local tooltip = { normal = true, compact = true, off = true }
local formats = { compact = true, free = true, weighted = true, ["24h"] = true }
local arrangements = { continuous = true, groups = true, floating = true }
local alignments = { LEFT = true, CENTER = true, RIGHT = true }
local materials = { off = true, charcoal_panel = true, charcoal_leather = true, worked_iron = true, warm_charcoal_bronze = true, forged = true }
local borders = { forged = true, quiet = true, off = true }
local gradients = { warm = true, cool = true, off = true }
local iconFinishes = { gold = true, brass = true }
local iconTints = { accentText = true, bodyText = true, frameAccent = true }
local presenceModes = { never = true, living = true, combat = true }
local function Choice(value, choices, fallback)
    if D.Readable(value) and type(value) == "string" and choices[value] then return value end
    return fallback
end

local function Text(value, limit, fallback)
    if not D.Readable(value) or type(value) ~= "string" then return fallback end
    local text = value:gsub("%c", " "):match("^%s*(.-)%s*$")
    if text ~= "" and #text <= limit then return text end
    return fallback
end

local function Id(value, prefix)
    if not D.Readable(value) or type(value) ~= "string" then return end
    local digits = value:match("^" .. prefix .. "%-([1-9]%d*)$")
    local serial = digits and D.Whole(tonumber(digits), 1, MAX_ID)
    if serial then return value, serial end
end

local function ProviderId(value)
    if D.Readable(value) and type(value) == "string" and #value <= 64
        and value:match("^[a-z][a-z0-9_]*$") then return value end
end

local function List(list)
    if D.PlainTable(list) then return list end
    return {}
end

local function Flag(value)
    if D.Readable(value) and type(value) == "boolean" then return value end
end

-- Use the shared color picker's normalized RGB channels. False restores authored art.
local function Tint(value)
    if not D.Readable(value) then return end
    if value == false then return false end
    if not D.PlainTable(value) then return end
    local rgb = {}
    for i = 1, 3 do
        local channel = D.Number(value[i])
        if not channel or channel < 0 or channel > 1 then return end
        rgb[i] = channel
    end
    return rgb
end

local function Style(raw)
    local style = List(raw)
    local opacity = D.Whole(style.opacity, 0, 100)
    local out = {
        font = Text(style.font, 64), fontSize = D.Whole(style.fontSize, 8, 28),
        iconSize = D.Whole(style.iconSize, 8, 48), icon = D.Whole(style.icon, 1, 2147483647) or Text(style.icon, 128), iconTint = Choice(style.iconTint, iconTints),
        iconFinish = Choice(style.iconFinish, iconFinishes),
        padding = D.Whole(style.padding, 0, 32), spacing = D.Whole(style.spacing, 0, 32),
        alignment = Choice(style.alignment, alignments), material = Choice(style.material, materials),
        border = Choice(style.border, borders), gradient = Choice(style.gradient, gradients),
        opacity = opacity and opacity / 100, shadow = Flag(style.shadow),
        fill = Text(style.fill, 80), trimColor = Tint(style.trimColor),
        textColor = Tint(style.textColor), fillColor = Tint(style.fillColor),
    }
    return out
end

-- The editable and inherited shape stores opacity as a percentage. Keep it
-- stable when a normalized layout goes through Normalize again.
local function NormalizeStyle(raw)
    local style = Style(raw)
    if style.opacity then style.opacity = math.floor(style.opacity * 100 + .5) end
    return style
end

function C.Style(base, bar, groupStyle, instance)
    local result = {}
    for key, value in pairs(base) do result[key] = value end
    for _, changes in ipairs({ bar or {}, groupStyle or {}, instance or {} }) do
        for key, value in pairs(Style(changes)) do result[key] = value end
    end
    return result
end

-- Reserve valid IDs before repairing duplicates or blanks, so a repair never steals a later ID.
local function Reserve(layout, used)
    local highest = 0
    for _, bar in ipairs(List(layout.bars)) do
        if D.PlainTable(bar) then
            local id, number = Id(bar.id, "bar")
            if id then used[id], highest = true, math.max(highest, number) end
            for _, instance in ipairs(List(bar.instances)) do
                if D.PlainTable(instance) and ProviderId(instance.provider) then
                    id, number = Id(instance.id, "instrument")
                    if id then used[id], highest = true, math.max(highest, number) end
                end
            end
        end
    end
    return highest
end

local function NormalizeInstance(row, provider, id)
    return {
        id = id, provider = provider, group = Choice(row.group, group, "left"),
        presentation = Choice(row.presentation, presentation),
        display = Choice(row.display, display), tooltip = Choice(row.tooltip, tooltip),
        format = Choice(row.format, formats),
        width = D.Whole(row.width, 1, 4096),
        priority = D.Whole(row.priority, 1, 100), coordinates = Flag(row.coordinates), dungeon = Flag(row.dungeon),
        style = NormalizeStyle(row.style),
        currencyID = D.Whole(row.currencyID, 1, 2147483647), itemID = D.Whole(row.itemID, 1, 2147483647),
        text = Text(row.text, 160),
    }
end

local orientation = { horizontal = true, vertical = true }
function C.Normalize(raw)
    local layout = List(raw)
    local version = D.Number(layout.version)
    if version and version > C.VERSION then return nil, "newer-version" end
    local reserved, assigned = {}, {}
    local highest = Reserve(layout, reserved)
    local nextSerial = math.max(1, highest + 1, D.Whole(layout.nextSerial, 1, MAX_ID) or 1)
    local function Assign(value, prefix)
        local id = Id(value, prefix)
        if not id or assigned[id] then
            repeat
                if nextSerial > MAX_ID then nextSerial = 1 end
                id = prefix .. "-" .. nextSerial
                nextSerial = nextSerial + 1
            until not reserved[id] and not assigned[id]
        end
        assigned[id] = true
        return id
    end
    local out = { version = C.VERSION, enabled = D.Readable(layout.enabled) and layout.enabled == true, bars = {} }
    for _, row in ipairs(List(layout.bars)) do
        if D.PlainTable(row) then
            local presence = List(row.presence)
            local bar = {
                id = Assign(row.id, "bar"), name = Text(row.name, 80, "Databar"), instances = {},
                orientation = Choice(row.orientation, orientation, "horizontal"),
                presentation = Choice(row.presentation, presentation, "rail"),
                arrangement = Choice(row.arrangement, arrangements, "continuous"),
                height = D.Whole(row.height, 12, 128) or 26,
                spacing = D.Whole(row.spacing, 0, 128) or 0,
                width = D.Whole(row.width, 40, 4096),
                fullWidth = Flag(row.fullWidth) == true,
                dividers = Flag(row.dividers) == true,
                rightInset = D.Whole(row.rightInset, 0, 256) or 0,
                presence = { mode = Choice(presence.mode, presenceModes, "never"),
                    opacity = D.Whole(presence.opacity, 15, 100) or 70 },
                style = NormalizeStyle(row.style), groups = {},
            }
            local groups = List(row.groups)
            for side in pairs(group) do bar.groups[side] = NormalizeStyle(groups[side]) end
            for _, instance in ipairs(List(row.instances)) do
                if D.PlainTable(instance) then
                    local provider = ProviderId(instance.provider)
                    if provider then
                        local id = Assign(instance.id, "instrument")
                        bar.instances[#bar.instances + 1] = NormalizeInstance(instance, provider, id)
                    end
                end
            end
            out.bars[#out.bars + 1] = bar
        end
    end
    out.nextSerial = nextSerial
    return out
end
