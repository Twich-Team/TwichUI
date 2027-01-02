-- Plain layout data for the designer and the runtime. Unlock Mode owns free screen coordinates.
-- Normalize returns a detached copy and never writes a profile.
local D = TwichUI.Databars
local C = { VERSION = 2 }
D.Config = C

local MAX_ID = 999999999
local group = { left = true, center = true, right = true }
local presentation = { rail = true, instrument = true, ribbon = true, bare = true, centerpiece = true }
local display = { icon = true, text = true, both = true }
local tooltip = { normal = true, compact = true, off = true }
local formats = { compact = true, free = true, weighted = true, ["24h"] = true, ["12h"] = true, full = true,
    whole_gold = true, total = true, lowest = true, home = true, world = true, both = true, cap = true,
    name = true, progress = true, time = true }
local arrangements = { continuous = true, groups = true, floating = true }
local placements = { classic = true, flow = true, anchored = true }
local safeAreas = { automatic = true, manual = true, full = true }
local docking = { top = true, bottom = true, floating = true }
local snapGuides = { off = true, nearby = true, quarters = true, tenths = true }
local positionAlignments = { start = true, center = true, finish = true }
local alignments = { LEFT = true, CENTER = true, RIGHT = true }
local materials = { off = true, charcoal_panel = true, charcoal_leather = true, worked_iron = true, warm_charcoal_bronze = true, forged = true }
local borders = { forged = true, quiet = true, off = true }
local gradients = { warm = true, cool = true, off = true }
local iconFinishes = { gold = true, brass = true }
local adaptiveTransitions, adaptiveOff = { fade = true, instant = true, awakening2 = true, awakening3 = true, tempered = true }, { off = true }
local iconTints = { accentText = true, bodyText = true, frameAccent = true }
local presenceModes = { never = true, living = true, combat = true, outcombat = true, mouse = true,
    dungeon = true, group = true, relevant = true, rule = true }
C.presenceStates = { combat = true, dungeon = true, raid = true, mounted = true, resting = true, dead = true, ghost = true }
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

local function Presence(raw, optional)
    if optional and not D.PlainTable(raw) then return end
    local value = List(raw)
    local mode = Choice(value.mode, presenceModes, not optional and "never" or nil)
    if mode then
        local rule = List(value.rule)
        local result = { mode = mode, opacity = D.Whole(value.opacity, 0, 100) or 70,
            restOpacity = D.Whole(value.restOpacity, 0, 100), combatOpacity = D.Whole(value.combatOpacity, 0, 100),
            hoverOpacity = D.Whole(value.hoverOpacity, 0, 100) }
        if mode == "rule" then
            local conditions = {}
            for _, rawCondition in ipairs(List(rule.conditions)) do
                if #conditions == 12 then break end
                local condition = List(rawCondition)
                local state = Choice(condition.state, C.presenceStates)
                if state then conditions[#conditions + 1] = { type = "player", state = state, negate = Flag(condition.negate) } end
            end
            result.rule = { match = Choice(rule.match, { any = true, all = true }, "all"), conditions = conditions }
        end
        return result
    end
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
    local backgroundOpacity = D.Whole(style.backgroundOpacity, 0, 100)
    local out = {
        font = Text(style.font, 64), fontSize = D.Whole(style.fontSize, 8, 28),
        iconSize = D.Whole(style.iconSize, 8, 48), icon = D.Whole(style.icon, 1, 2147483647) or Text(style.icon, 128), iconTint = Choice(style.iconTint, iconTints),
        iconFinish = Choice(style.iconFinish, iconFinishes), iconColor = Tint(style.iconColor),
        padding = D.Whole(style.padding, 0, 32), spacing = D.Whole(style.spacing, 0, 32),
        alignment = Choice(style.alignment, alignments), material = Choice(style.material, materials),
        border = Choice(style.border, borders), gradient = Choice(style.gradient, gradients),
        opacity = opacity and opacity / 100, shadow = Flag(style.shadow),
        fill = Text(style.fill, 80), trimColor = Tint(style.trimColor),
        textColor = Tint(style.textColor), fillColor = Tint(style.fillColor),
        backgroundTint = Tint(style.backgroundTint), backgroundOpacity = backgroundOpacity and backgroundOpacity / 100,
        topRim = Choice(style.topRim, { on = true, off = true }), bottomRim = Choice(style.bottomRim, { on = true, off = true }),
    }
    return out
end

-- The editable and inherited shape stores opacity as a percentage. Keep it
-- stable when a normalized layout goes through Normalize again.
local function NormalizeStyle(raw)
    local style = Style(raw)
    if style.opacity then style.opacity = math.floor(style.opacity * 100 + .5) end
    if style.backgroundOpacity then style.backgroundOpacity = math.floor(style.backgroundOpacity * 100 + .5) end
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

local enabledValue = { on = true, off = true }
local instrumentSwitches = { profession = { "professionName", "professionSkill", "professionMaximum", "professionIcon", "recipeName", "recipeStatus", "professionCooldown", "recipeAvailability", "recipeReady", "progressBar" },
    watched_reputation = { "reputationName", "reputationRank", "reputationPercent", "reputationAmount", "progressBar", "contentWidth" },
    currency = { "currencyAttention", "progressBar" }, xp = { "progressBar", "xpLevel", "xpAmount", "xpPercent", "contentWidth" }, bags = { "freeSlot" } }

local function NormalizeInstance(row, provider, id)
    local instance = {
        id = id, provider = provider, group = Choice(row.group, group, provider == "adaptive_centerpiece" and "center" or "left"),
        presentation = Choice(row.presentation, presentation, provider == "adaptive_centerpiece" and "centerpiece" or nil),
        display = Choice(row.display, display), tooltip = Choice(row.tooltip, tooltip),
        format = Choice(row.format, formats),
        width = D.Whole(row.width, 1, 4096),
        anchor = D.Whole(row.anchor, 0, 100), offset = D.Whole(row.offset, -512, 512),
        positionAlign = Choice(row.positionAlign, positionAlignments),
        besideEdge = Choice(row.besideEdge, { start = true, finish = true }),
        cluster = D.Whole(row.cluster, 1, 8),
        flexible = provider == "spacer" and Flag(row.flexible) or nil,
        priority = D.Whole(row.priority, 1, 100), coordinates = Flag(row.coordinates), dungeon = Flag(row.dungeon),
        style = NormalizeStyle(row.style),
        currencyID = D.Whole(row.currencyID, 1, 2147483647), itemID = D.Whole(row.itemID, 1, 2147483647),
        factionID = D.Whole(row.factionID, 1, 2147483647),
        brokerName = D.BrokerName(row.brokerName),
        text = Text(row.text, 160),
        presence = Presence(row.presence, true),
    }
    if (provider == "bags" or provider == "durability") and D.PlainTable(row.attention) then
        local fallback = provider == "bags" and 4 or 30
        local warning = D.Whole(row.attention.warning, 0, 100) or fallback
        instance.attention = { warning = warning,
            critical = math.min(warning, D.Whole(row.attention.critical, 0, 100) or (provider == "bags" and 1 or 10)) }
    end
    for _, field in ipairs(instrumentSwitches[provider] or {}) do instance[field] = Choice(row[field], enabledValue) end
    if provider == "profession" then
        instance.professionID = D.Whole(row.professionID, 1, 2147483647)
        instance.recipeID = D.Whole(row.recipeID, 1, 2147483647)
        instance.professionIconMode = Choice(row.professionIconMode, { native = true })
    end
    if provider == "watched_reputation" then
        instance.reputationDisplay = Choice(row.reputationDisplay, { text = true, bar = true, combined = true })
        instance.reputationIcon = Choice(row.reputationIcon, enabledValue)
        instance.progressText = Choice(row.progressText, { above = true, below = true, inside = true })
        instance.progressTrack = Choice(row.progressTrack, enabledValue)
    end
    if provider == "profession" or provider == "watched_reputation" then
        instance.progressWidth = D.Whole(row.progressWidth, 24, 1024)
    end
    if provider == "hearthstone" then instance.travelIconMode = Choice(row.travelIconMode, { native = true }) end
    if provider == "money" then instance.moneyDenominations = Choice(row.moneyDenominations, { forged = true }) end
    if provider == "currency" then
        instance.currencyIconMode = Choice(row.currencyIconMode, { native = true })
        instance.currencyNearCap = D.Whole(row.currencyNearCap, 1, 99)
    end
    if provider == "mail" then
        instance.mailPresentIcon = D.Whole(row.mailPresentIcon, 1, 2147483647) or Text(row.mailPresentIcon, 150)
        instance.mailEmptyIcon = D.Whole(row.mailEmptyIcon, 1, 2147483647) or Text(row.mailEmptyIcon, 150)
    end
    if provider == "micro_menu" and D.NormalizeMicroEntries then instance.menuEntries = D.NormalizeMicroEntries(row.menuEntries) end
    if provider == "adaptive_centerpiece" then
        local adaptive = D.Adaptive
        instance.coordinates, instance.dungeon = nil, nil
        instance.adaptiveMode = Choice(row.adaptiveMode, adaptive.modes)
        instance.adaptivePriority = Choice(row.adaptivePriority, adaptive.modes)
        instance.adaptiveFallback = Choice(row.adaptiveFallback, adaptive.fallbacks)
        instance.adaptiveTransition = Choice(row.adaptiveTransition, adaptiveTransitions)
        for _, context in ipairs(adaptive.contexts) do instance[context[3]] = Choice(row[context[3]], adaptiveOff) end
        for _, detail in ipairs(adaptive.display) do instance[detail[1]] = Choice(row[detail[1]], adaptiveOff) end
        instance.adaptiveTransitDistance = Choice(row.adaptiveTransitDistance, { near = true, far = true })
        instance.adaptiveTransitWarning = Choice(row.adaptiveTransitWarning, { off = true, ["15"] = true, ["60"] = true })
        instance.adaptiveTransitSound = Choice(row.adaptiveTransitSound, { on = true })
    end
    if D.Launchers then
        instance.destination = Choice(row.destination, D.Launchers)
        local function Click(value)
            value = Text(value, 40)
            if value and value ~= "default" then return D.CheckedAction(instance, value) end
        end
        instance.leftClick, instance.rightClick = Click(row.leftClick), Click(row.rightClick)
    end
    return instance
end

local orientation = { horizontal = true, vertical = true }
local centerpieceOrientations = { automatic = true, upward = true, downward = true, flush = true }
local terminalStyles = { automatic = true, decorative = true, flush = true, borderless = true }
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
            local bar = {
                id = Assign(row.id, "bar"), name = Text(row.name, 80, "Databar"), instances = {},
                orientation = Choice(row.orientation, orientation, "horizontal"),
                centerpieceOrientation = Choice(row.centerpieceOrientation, centerpieceOrientations, "automatic"),
                railMaterial = Choice(row.railMaterial, { obsidian = true, ["living-ember"] = true, tempered = true }),
                terminalStyle = Choice(row.terminalStyle, terminalStyles, "automatic"),
                presentation = Choice(row.presentation, presentation, "rail"),
                arrangement = Choice(row.arrangement, arrangements, "continuous"),
                placement = Choice(row.placement, placements),
                safeArea = Choice(row.safeArea, safeAreas),
                dock = Choice(row.dock, docking),
                dockOffset = D.Whole(row.dockOffset, 0, 512),
                snapGuides = Choice(row.snapGuides, snapGuides),
                leftInset = D.Whole(row.leftInset, 0, 512),
                centerAnchor = D.Whole(row.centerAnchor, 0, 100),
                centerOffset = D.Whole(row.centerOffset, -512, 512),
                height = D.Whole(row.height, 12, 128) or 26,
                spacing = D.Whole(row.spacing, 0, 128) or 0,
                width = D.Whole(row.width, 40, 4096),
                fullWidth = Flag(row.fullWidth) == true,
                dividers = Flag(row.dividers) == true,
                rightInset = D.Whole(row.rightInset, 0, Choice(row.placement, placements) and 512 or 256) or 0,
                presence = Presence(row.presence),
                style = NormalizeStyle(row.style), groups = {},
            }
            if D.NormalizeMicroEntries then bar.menuEntries = D.NormalizeMicroEntries(row.menuEntries) end
            local clusters = List(row.clusters)
            for id = 1, 8 do
                local rawCluster = clusters[id]
                if D.PlainTable(rawCluster) then
                    bar.clusters = bar.clusters or {}
                    bar.clusters[id] = {
                        name = Text(rawCluster.name, 48),
                        anchor = D.Whole(rawCluster.anchor, 0, 100),
                        offset = D.Whole(rawCluster.offset, -512, 512),
                        width = D.Whole(rawCluster.width, 1, 4096),
                        spacing = D.Whole(rawCluster.spacing, 0, 128),
                        alignment = Choice(rawCluster.alignment, positionAlignments),
                        style = NormalizeStyle(rawCluster.style),
                    }
                end
            end
            local groups = List(row.groups)
            for side in pairs(group) do bar.groups[side] = NormalizeStyle(groups[side]) end
            local behavior = List(row.groupPresence)
            for side in pairs(group) do
                local policy = Presence(behavior[side], true)
                if policy then
                    bar.groupPresence = bar.groupPresence or {}
                    bar.groupPresence[side] = policy
                end
            end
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

function D.GetLayout()
    local ui = TwichUIDB and TwichUIDB.ui
    if not ui then return end
    if ui.databars == nil then return D.CombatLens() end
    return C.Normalize(ui.databars)
end

-- Designer writes replace one normalized layout. Unlock positions and ownership are stored separately.
function D.SetLayout(raw, resetPositionFor)
    local ui = TwichUIDB and TwichUIDB.ui
    local persist = TwichUI.Persist
    if not ui or (persist and persist.IsHeld and persist.IsHeld("TwichUIDB"))
        or (InCombatLockdown and InCombatLockdown()) then return false end
    if raw ~= nil and not D.PlainTable(raw) then return false end
    if ui.databars ~= nil and not C.Normalize(ui.databars) then return false end
    local layout = raw ~= nil and C.Normalize(raw)
    if raw ~= nil and not layout then return false end
    if resetPositionFor then
        local found
        for _, bar in ipairs(layout and layout.bars or {}) do
            if bar.id == resetPositionFor then found = true; break end
        end
        if not found then return false end
        if D.PlainTable(ui.databarPositions) then ui.databarPositions[resetPositionFor] = nil end
    end
    ui.databars = layout or nil
    if D.Refresh then D.Refresh() end
    return true
end

function C.NextID(layout, prefix)
    local used, serial = {}, layout.nextSerial
    Reserve(layout, used)
    local id
    repeat
        if serial > MAX_ID then serial = 1 end
        id, serial = prefix .. "-" .. serial, serial + 1
    until not used[id]
    layout.nextSerial = serial
    return id
end

-- Moves within or between groups. A fresh instrument may also be placed at the same insertion point.
function C.PlaceInstrument(bar, instance, side, before)
    if not group[side] or instance.id == before then return false end
    local from, into
    for index, node in ipairs(bar.instances) do
        if node.id == instance.id then from = index end
        if node.id == before and node.group == side then into = index end
    end
    if before and not into then return false end
    into = into or #bar.instances + 1
    if from then
        if from < into then into = into - 1 end
        if from == into and instance.group == side then return false end
        table.remove(bar.instances, from)
    end
    instance.group = side
    table.insert(bar.instances, into, instance)
    return true
end

function C.DatabarCluster(bar, id)
    bar.clusters = bar.clusters or {}
    bar.clusters[id] = bar.clusters[id] or { style = {} }
    return bar.clusters[id]
end

function C.PlaceCluster(bar, id, destination)
    local cluster = C.DatabarCluster(bar, id)
    local changed = cluster.anchor ~= destination.anchor or (cluster.offset or 0) ~= (destination.offset or 0)
    cluster.anchor, cluster.offset = destination.anchor, destination.offset
    if destination.edge then
        cluster.alignment = destination.edge
        local members, other = {}, {}
        for _, node in ipairs(bar.instances) do
            local list = node.cluster == id and members or other
            list[#list + 1] = node
        end
        local first, second = other, members
        if destination.edge == "start" then first, second = members, other end
        for _, node in ipairs(second) do first[#first + 1] = node end
        bar.instances = first
        changed = true
    end
    return changed
end

function C.PositionInstrument(bar, instance, destination)
    local from, into
    for index, node in ipairs(bar.instances) do
        if node.id == instance.id then from = index end
        if node.id == destination.before then into = index end
    end
    if destination.before and not into then return false end
    if destination.anchor ~= nil then
        local target, key, offsetKey = instance, "anchor", "offset"
        if instance.group == "center" and D.Layout.HasRailTerminals(bar) then
            target, key, offsetKey = bar, "centerAnchor", "centerOffset"
        elseif instance.cluster then
            return C.PlaceCluster(bar, instance.cluster, destination)
        end
        local changed = target[key] ~= destination.anchor or (target[offsetKey] or 0) ~= (destination.offset or 0)
        target[key], target[offsetKey] = destination.anchor, destination.offset
        if target == instance then
            changed = changed or instance.besideEdge ~= destination.besideEdge
            instance.besideEdge = destination.besideEdge
        end
        if destination.edge and target == instance then
            instance.positionAlign = destination.edge
            if from then table.remove(bar.instances, from) end
            table.insert(bar.instances, destination.edge == "start" and 1 or #bar.instances + 1, instance)
            return true
        end
        if not from then bar.instances[#bar.instances + 1] = instance end
        return changed or not from
    end
    into = into or #bar.instances + 1
    if from then
        if from < into then into = into - 1 end
        if from == into then return false end
        table.remove(bar.instances, from)
    end
    table.insert(bar.instances, into, instance)
    return true
end

local function SetBarChoice(id, key, value, eligible)
    local layout = value and D.GetLayout()
    if not layout then return false end
    for _, bar in ipairs(layout.bars) do
        if bar.id == id and eligible(bar) then
            if bar[key] == value then return true end
            bar[key] = value
            TwichUIDB.ui.databars = layout
            if D.ApplyBarAppearance then D.ApplyBarAppearance(id, key, value) end
            return true
        end
    end
    return false
end

function D.SetCenterpieceOrientation(id, value)
    return SetBarChoice(id, "centerpieceOrientation", Choice(value, centerpieceOrientations), D.Layout.HasHorizontalCenterpiece)
end

function D.SetTerminalStyle(id, value)
    return SetBarChoice(id, "terminalStyle", Choice(value, terminalStyles), D.Layout.HasRailTerminals)
end
