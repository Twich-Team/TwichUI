local A = TwichUI.Adventure
local Data, Ref = A.RouteData, A.Reference
local SOURCE = {
    name = "Forever Dungeon Routes 1.5.6 · MIT",
    url = "https://github.com/Checkov23/ForeverDungeonRoutes/tree/8ce7b6b175f4cb69e333b12ef604b7faa284291b",
}
local SEWER_SOURCE = {
    name = "Forever client collision and observed encounter areas",
    url = "https://www.wowhead.com/forever/guide/city-of-dalaran-dungeon-overview-location-rewards",
}
local WIDTH, HEIGHT, MAX_BENDS = 1002, 668, 22
local RouteMaps = {}
local authored = {}

local function Supported(inst)
    if not (inst and A.Content.IsAvailable(inst) and GetBuildInfo) then return end
    local version, build = GetBuildInfo()
    if type(version) == "string" and (type(build) == "string" or type(build) == "number")
        and version .. "." .. build == Ref.mappedRouteBuild then return Ref.mappedDungeonRoutes[inst.id] end
end

local function MapFloor(id)
    local record = Ref.mappedRouteFloors[id]
    if not record then return end
    local mode = record[2]
    local native = { id, record[1], {}, WIDTH, HEIGHT }
    if mode == "chart" then
        native[3] = record[3]
    elseif mode == "overhead" then
        native.pieces, native.overhead = {}, true
        for i, tile in ipairs(record[3]) do
            native[3][i] = tile[1]
            native.pieces[i] = { tile[2], tile[3], tile[4], tile[5],
                uv = { tile[6], tile[7], tile[8], tile[9], tile[10], tile[11], tile[12], tile[13] },
                sublevel = tile[14] }
        end
    else
        native.unavailable = true
    end
    return native
end

local function HasMap(route)
    for _, leg in ipairs(route[3]) do if leg[2] then return true end end
    return false
end

function Data.MapData(inst)
    local routes = Supported(inst)
    if not routes then return end
    if RouteMaps[inst.id] then return RouteMaps[inst.id] end
    local map, known, complete = { floors = {}, mapped = true }, {}, false
    for _, route in ipairs(routes) do
        for _, leg in ipairs(route[3]) do
            local id = leg[1]
            if not known[id] then
                local floor = MapFloor(id)
                if floor.unavailable and A.Cartography then floor = A.Cartography.AdoptFloor(inst.instance, id) or floor end
                known[id] = true
                map.floors[#map.floors + 1] = floor
                map.partial = map.partial or floor.unavailable
                if not floor.unavailable then complete = true end
            end
        end
    end
    if complete then
        for i, floor in ipairs(map.floors) do
            if not floor.unavailable then map.firstReadable = i; break end
        end
        RouteMaps[inst.id] = map
        return map
    end
end

function Data.MappedChoices(inst)
    local choices = {}
    for _, route in ipairs(Supported(inst) or {}) do
        if HasMap(route) then
            choices[#choices + 1] = { id = route[1], title = route[2],
                optional = route[1] == "drownedcity:primeval" or route[1] == "stratholme:living-detours"
                    or route[1] == "dalaran:underbelly-ritual" }
        end
    end
    return choices
end

function Data.MappedModeForFloor(inst, floor, current)
    local first
    for _, route in ipairs(Supported(inst) or {}) do
        local mode = "mapped:" .. route[1]
        for _, leg in ipairs(route[3]) do
            if leg[1] == floor and leg[2] then
                if mode == current then return current end
                first = first or mode
                break
            end
        end
    end
    return first
end

local function Authored(inst)
    local previous = authored[inst.id]
    if previous then return previous end
    local guide = Data.Get(inst)
    local result = { bosses = {}, bossOrder = {}, optional = {}, transitions = {} }
    local lastBoss, approach = nil, {}
    for _, point in ipairs(guide and guide.steps or {}) do
        if point.kind == "start" then result.start = point
        elseif point.boss then
            if not result.bosses[point.boss] then
                result.bossOrder[#result.bossOrder + 1] = point.boss
            end
            result.bosses[point.boss] = point
            if #approach > 0 then
                result.approaches = result.approaches or {}
                result.approaches[point.boss] = { from = lastBoss, stops = approach }
                approach = {}
            end
            lastBoss = point.boss
        elseif point.kind == "transition" then
            result.transitions[point.floor .. ":" .. point.toFloor] = point
        elseif point.kind == "quest" and point.optional then
            local pocket = lastBoss or false
            result.optional[pocket] = result.optional[pocket] or {}
            result.optional[pocket][#result.optional[pocket] + 1] = point
        elseif point.kind == "pull" or point.kind == "turn" or point.kind == "passage"
            or point.kind == "jump" or point.kind == "drop" then
            approach[#approach + 1] = point
        end
    end
    authored[inst.id] = result
    return result
end

local function Encounter(inst, name, ids)
    for _, id in ipairs(ids) do
        local boss = A.Content.BossByEncounter(inst, id)
        if boss then return boss end
    end
    return A.Content.Boss(inst, name)
end

local function JoinQuest(steps, point, quests)
    for _, quest in ipairs(quests or {}) do
        local pin = point.pin
        steps[#steps + 1] = { kind = "quest", floor = point.floor, quest = quest.quest, optional = true,
            name = quest.name, note = quest.note, pin = pin and { pin[1], pin[2] },
            walkFromPrevious = pin ~= nil, hideMarker = true }
    end
end

local function AddEncounter(plan, inst, floor, trail, marker, previous, attached)
    local _, x, y, name, ids, optional = unpack(marker)
    local boss = Encounter(inst, name, ids)
    if not boss then return end
    local facts = previous.bosses[boss.key]
    local approach = previous.approaches and previous.approaches[boss.key]
    local advice
    if trail and approach and attached.lastBoss == approach.from then
        for _, stop in ipairs(approach.stops) do
            if not stop.floor or stop.floor == floor then
                advice = advice or {}
                advice[#advice + 1] = stop.name .. "\n" .. stop.note
            end
        end
    end
    local row = { kind = optional and "optional" or "boss", name = boss.name, boss = boss.key,
        floor = floor, pin = trail and { trail[1], trail[2] }, mapPin = trail and x and { x, y },
        hideMarker = not x,
        optional = optional, note = facts and facts.note or "Approach from the marked path. Clear nearby enemies before pulling.",
        approach = advice and table.concat(advice, "\n\n"),
        quest = facts and facts.quest, walkFromPrevious = trail ~= nil }
    plan.steps[#plan.steps + 1] = row
    attached.lastBoss = boss.key
    if not attached[boss.key] then
        JoinQuest(plan.steps, row, previous.optional[boss.key])
        attached[boss.key] = true
    end
    return row
end

local function AddStop(plan, inst, floor, trail, marker, previous, attached)
    if not marker[7] then return AddEncounter(plan, inst, floor, trail, marker, previous, attached) end
    local row = { kind = marker[7], name = marker[4], note = marker[8], floor = floor,
        pin = { trail[1], trail[2] }, mapPin = { marker[2], marker[3] }, walkFromPrevious = true }
    plan.steps[#plan.steps + 1] = row
    return row
end

local function AddLeg(plan, inst, leg, nextLeg, previous, attached)
    local floor, hasMap, path, markers, gap = unpack(leg)
    local steps, first = plan.steps, #plan.steps == 0
    local name = Ref.mappedRouteFloors[floor][1]
    local ritual = first and plan.id == "dalaran:underbelly-ritual"
    local point = { kind = first and "start" or gap and "passage" or "turn", floor = floor,
        name = ritual and "Atrexis's chamber" or first and not plan.detour and "Dungeon entrance" or gap and "Resume on the mapped passage" or name,
        note = ritual and "After Atrexis, follow the marked tunnel to the purple rune. Bring the Tome of Dalaran to summon Lyn."
            or first and plan.detour and "Enter the underwater temple from the central square, then follow the marked passage to the optional elemental."
            or first and previous.start and previous.start.note
            or hasMap and gap and "Confirm the next passage in the dungeon before continuing. The line resumes where the native art is readable."
            or hasMap and "Regroup here, then follow the next marked passage."
            or "Follow this section of the dungeon with the route instructions. Interior map art is unavailable.",
        breakBefore = true }
    if hasMap then point.pin = { path[1], path[2] } end
    steps[#steps + 1] = point
    if first then JoinQuest(steps, point, previous.optional[false]) end

    local nextMarker, from, distance, bends = 1, 1, 0, {}
    local count = #path / 2
    for i = 1, count do
        local pin = { path[i * 2 - 1], path[i * 2] }
        if i > 1 then
            local dx = (pin[1] - path[i * 2 - 3]) * WIDTH
            local dy = (pin[2] - path[i * 2 - 2]) * HEIGHT
            distance = distance + math.sqrt(dx * dx + dy * dy)
        end
        local arrived = i == count
        local painted
        while markers[nextMarker] and markers[nextMarker][1] == i do
            local row = AddStop(plan, inst, floor, pin, markers[nextMarker], previous, attached)
            if row and not painted then row.via, painted = bends, true end
            nextMarker = nextMarker + 1
        end
        if not painted and (arrived or distance >= 150 or #bends >= MAX_BENDS) and i > from then
            steps[#steps + 1] = { kind = arrived and not nextLeg and "finish" or "pull", floor = floor,
                name = arrived and not nextLeg and "Route end" or "Clear the passage",
                note = arrived and not nextLeg and "Finish any remaining objectives before leaving."
                    or "Follow the marked passage. Bring the next pack back toward ground your party has cleared.",
                pin = pin, via = bends, walkFromPrevious = true }
            painted = true
        end
        if painted then
            from, distance, bends = i, 0, {}
        elseif i > from then
            bends[#bends + 1] = pin
        end
    end

    if not hasMap then
        for _, marker in ipairs(plan.unplotted) do
            if marker[1] == floor then
                AddEncounter(plan, inst, floor, nil, { 0, unpack(marker, 2) }, previous, attached)
            end
        end
    end
    if nextLeg and nextLeg[1] ~= floor then
        local destination = Ref.mappedRouteFloors[nextLeg[1]][1]
        local last = steps[#steps]
        local confirmed = previous.transitions[floor .. ":" .. nextLeg[1]]
        steps[#steps + 1] = { kind = "transition", floor = floor, toFloor = nextLeg[1],
            pin = last.pin and { last.pin[1], last.pin[2] }, walkFromPrevious = last.pin ~= nil,
            verifiedTransition = confirmed and confirmed.verifiedTransition == true,
            transitionPin = confirmed and confirmed.verifiedTransition and confirmed.pin and { unpack(confirmed.pin) },
            name = confirmed and confirmed.name or "Enter " .. destination,
            note = confirmed and confirmed.note
                or "Take the connection into " .. destination .. ". Continue when the whole party reaches the next section." }
    end
end

function Data.Mapped(inst, id)
    local selected
    for _, route in ipairs(Supported(inst) or {}) do
        if (not id or route[1] == id) and HasMap(route) then selected = route; break end
    end
    if not selected then return end
    local floors, found, firstMap, gaps = {}, {}, nil, false
    for _, leg in ipairs(selected[3]) do
        if not found[leg[1]] then
            floors[#floors + 1], found[leg[1]] = leg[1], true
        end
        if leg[2] then firstMap = firstMap or leg[1] end
        if not leg[2] or leg[5] then gaps = true end
    end
    local ritual = selected[1] == "dalaran:underbelly-ritual"
    local plan = { id = selected[1], title = selected[2], coverage = "waypoints", instance = inst.instance,
        source = ritual and SEWER_SOURCE or SOURCE, floors = floors, firstMap = firstMap, hasMapGaps = gaps,
        approximate = not ritual and inst.id >= 2900, detour = ritual or selected[1] == "drownedcity:primeval",
        steps = {}, unplotted = selected[4] }
    local previous, attached = Authored(inst), {}
    for i, leg in ipairs(selected[3]) do
        AddLeg(plan, inst, leg, selected[3][i + 1], previous, attached)
    end
    local omitted = {}
    for _, boss in ipairs(previous.bossOrder) do
        if not attached[boss] then
            omitted[#omitted + 1] = previous.bosses[boss].name
        end
    end
    if #omitted > 0 and not plan.detour then plan.otherEncounters = omitted end
    plan.unplotted = nil
    return plan
end
