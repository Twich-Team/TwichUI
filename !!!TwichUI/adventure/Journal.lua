-- Adventure Center: Adventure Journal. An illustrated, searchable catalogue of dungeons and raids; each instance opens on
-- its Overview (banner, what it is, level, size, encounters, entrance, objectives, notable rewards, keys) with tabs for
-- Bosses, Loot, Quests, Map, Preparation and History. Facts carry their provenance (UI.PROVENANCE); nothing missing
-- from the reference is presented as absent from the game. Shared loot rows (A.LootRow) are used by the Loot Index too.
local R = TwichUI
local A = R.Adventure
local UI, W, Graph = A.UI, A.Window, A.QuestGraph

---------------------------------------------------------------------------
-- Shared loot rows: icon, name (quality colour), type, source, upgrade hint, provenance word, wishlist star
---------------------------------------------------------------------------
local LR = {}
A.LootRow = LR
LR.PROVENANCE_TIP = {
    forever = "Confirmed from Forever's own client files.",
    inherited = "Classic reference. Drop source unverified on Forever.",
    foreverreference = "Curated AllTheThings Forever reference. Availability and rates may change.",
    foreverbeta = "From selected Forever beta data. Availability on the current realm is unverified.",
    observed = "You saw this drop on Forever (recorded by this account).",
    communityobserved = "Reported by Forever players and published by Efficient Games.",
    historicalobserved = "Reported by Forever players on an earlier build. Current drops may differ.",
    foreverdb = "Seen dropping in WoW: Forever by players of ForeverDB.net (https://foreverdb.net).",
    foreverdbclassic = "Classic data from ForeverDB.net (https://foreverdb.net). Not seen in Forever yet.",
}
function LR.ProvenanceTip(row)
    local tip = LR.PROVENANCE_TIP[row.provenance] or LR.PROVENANCE_TIP.inherited
    if row.dropType == "recipepool" then
        tip = "AllTheThings lists this recipe in a pool shared by dungeon bosses. Look for individual boss records when available."
    end
    local details = row.sourceDetails
    if row.chance then
        tip = tip .. (row.kills == 0 and ("\nClassic drop chance: %g%%."):format(row.chance)
            or ("\nDrop chance: %g%%, from %d %s."):format(row.chance, row.kills, row.kills == 1 and "kill" or "kills"))
    end
    if row.provenance == "communityobserved" and details and details.observer then
        tip = "Recorded Forever drops published by " .. details.observer .. "."
    end
    if row.provenance == "historicalobserved" then
        if details and details.polestarThrough then
            tip = tip .. "\nPolestar Recorder · Snapshot through " .. details.polestarThrough
                .. (" · %d independent players"):format(details.polestarVoters)
        elseif row.observationBuild then
            tip = tip .. "\nEfficient Games · Build " .. row.observationBuild
        end
    end
    if row.dropType == "questobjective" then
        local names, seen = {}, {}
        for _, objective in ipairs(details and details.questObjectives or {}) do
            if not seen[objective[2]] then
                names[#names + 1], seen[objective[2]] = objective[2], true
            end
        end
        tip = #names > 0 and ("Quest loot while eligible for " .. table.concat(names, " or ") .. ".")
            or "Drops only while eligible for its quest."
        if row.observationBuild then tip = tip .. "\nForever creature data · Build " .. row.observationBuild end
    elseif details and details.startsQuest then
        local entry = details.startsQuest > 0 and A.Content.QuestByID(details.startsQuest)
        tip = tip .. (entry and ("\nStarts " .. entry.quest.name .. ".") or "\nStarts a quest.")
    elseif details and details.components then
        local parts = {}
        for _, part in ipairs(details.components) do
            local item = A.Content.Item(part[1])
            local name = item and item.name or ("Item " .. part[1])
            parts[#parts + 1] = part[2] == 1 and name or ("%d × %s"):format(part[2], name)
        end
        tip = tip .. "\nCombine in your bags: " .. table.concat(parts, " + ") .. "."
    end
    return tip
end
local STANDING = { [5] = "Friendly", [6] = "Honored", [7] = "Revered", [8] = "Exalted" }
LR.STANDING = STANDING
function LR.SourceText(row)
    if row.kind == "reputation" then return UI.Plain(row.factionName or "Reputation") .. " · " .. (STANDING[row.standing] or "?") end
    local inst = row.instance and A.Content.Instance(row.instance)
    local where = inst and inst.name or (row.instance and ("Instance " .. row.instance)) or "?"
    if row.kind == "key" then return UI.Plain(where) .. " · key" end
    if row.kind == "quest" then return "Quest: " .. UI.Plain(row.quest or "?") .. " · " .. UI.Plain(where) end
    if row.sourceLabel then return UI.Plain(row.sourceLabel) .. " · " .. UI.Plain(where) end
    if row.dropType == "trash" then return "Trash or zone drops · " .. UI.Plain(where) end
    if row.dropType == "shared" then return "Shared boss drops · " .. UI.Plain(where) end
    if row.dropType == "treasure" then return "Instance treasure · " .. UI.Plain(where) end
    return UI.Plain(row.bossName or (row.provenance == "observed" and "Observed drop" or "Instance drop")) .. " · " .. UI.Plain(where)
end
function LR.TypeText(row)
    if row.dropType == "questobjective" then return "Quest objective" end
    if row.sourceDetails and row.sourceDetails.startsQuest then return "Quest starter" end
    local slot = A.Loot.SlotOf(row)
    local armor = A.Loot.ArmorOf(row)
    if slot and slot ~= "Other" then return slot .. (armor and (" · " .. armor) or "") end
    local info = row.info
    if info and info.state ~= "loading" then return UI.Plain(info.subclass or info.class or "Item") end
    return slot or "Item"
end
local VERDICT = { likely = { "Likely upgrade", UI.GREEN }, possible = { "Possible upgrade", UI.GOLD }, empty = { "Open slot", UI.GREEN } }

local function UpgradeText(hint)
    if not hint then return end
    local v = VERDICT[hint.result.verdict]
    if not v then return end
    local basis = hint.who and hint.who.basis
    local names = {}
    for _, worn in ipairs(hint.result.against or {}) do if worn.name then names[#names + 1] = worn.name end end
    local comparison = #names > 0 and ("Compared with " .. table.concat(names, " and ") .. ".")
        or (hint.result.verdict == "empty" and "This fills an empty equipment slot." or "Compared with your equipped gear.")
    local lines = { comparison }
    if basis and basis.label then lines[#lines + 1] = "Stat weights: " .. basis.label end
    for i, change in ipairs(hint.result.changes or {}) do
        if i > 5 then break end
        lines[#lines + 1] = (change.delta > 0 and "+" or "") .. change.delta .. " " .. R.GearEval.Label(change.family)
    end
    if hint.result.freesOffHand then lines[#lines + 1] = "Leaves your off hand empty." end
    if hint.result.effects then lines[#lines + 1] = "Use and chance-on-hit effects are outside this comparison." end
    return v[1], v[2], table.concat(lines, "\n")
end

function LR.Columns(width)
    local state = width - 155
    local source = math.floor((state - 48) * .51) + 48
    return source, state
end

function LR.Build(row, width, showSource)
    row.icon = UI.ItemIcon(row, 39); row.icon:SetPoint("LEFT", 7, 0)
    local source, state = LR.Columns(width)
    row.name = UI.Text(row, 15); row.name:SetPoint("TOPLEFT", 53, -7); row.name:SetWidth(source - 59)
    row.kind = UI.Text(row, 12, false, UI.MUTED); row.kind:SetPoint("TOPLEFT", 53, -28); row.kind:SetWidth(source - 59)
    if showSource then
        row.sourceArt = row:CreateTexture(nil, "ARTWORK"); row.sourceArt:SetSize(32, 32); row.sourceArt:SetPoint("LEFT", source, 0)
        row.source = UI.Text(row, 13); row.source:SetPoint("TOPLEFT", source + 39, -7); row.source:SetWidth(state - source - 45)
        row.where = UI.Text(row, 12, false, UI.MUTED); row.where:SetPoint("TOPLEFT", source + 39, -28); row.where:SetWidth(state - source - 45)
    end
    row.upText = UI.Text(row, 12); row.upText:SetPoint("TOPLEFT", state, -7); row.upText:SetWidth(117)
    row.provText = UI.Text(row, 12, false, UI.MUTED); row.provText:SetPoint("TOPLEFT", state, -26); row.provText:SetWidth(117)
    row.star = UI.Star(row, 24); row.star:SetPoint("RIGHT", -9, 0)
    UI.Tip(row, function(self) return self.fullName end, function(self) return self.detail end)
end

function LR.Paint(row, d, showSource, upgradeHint)
    d.info = A.Items.Get(d.item, d.expected)
    local info = d.info
    row.icon:SetItem(d.item, nil, d.expected)
    row.icon.extra = LR.ProvenanceTip(d)
        .. (d.observed and ("\nYou have seen it drop " .. d.observed .. (d.observed == 1 and " time." or " times.")) or "")
    local name, color = UI.ItemName(d.item, d.expected)
    if info and info.state == "loading" and d.expected then
        color = d.refQuality and A.Items.QUALITY[d.refQuality] or UI.IVORY
        name = d.expected
    elseif info and info.state == "mismatch" then
        name = d.expected or info.name
        row.icon.extra = "Catalog name: " .. name .. "\nClient item: " .. info.name .. "\nItem ID " .. d.item .. " · reference source unverified."
        if d.observationBuild then row.icon.extra = row.icon.extra .. "\n" .. LR.ProvenanceTip(d) end
    end
    row.fullName = name
    UI.Set(row.name, name); row.name:SetTextColor(unpack(color))
    local min = info and info.state == "ready" and info.minLevel
    UI.Set(row.kind, LR.TypeText(d) .. (type(min) == "number" and min > 1 and (" · Level " .. min) or ""))
    if showSource then
        local inst = d.instance and A.Content.Instance(d.instance)
        if d.kind == "reputation" then
            UI.Set(row.source, d.factionName or "Reputation")
            row.where:SetText(STANDING[d.standing] or "Standing unknown")
            UI.FrameInstanceIcon(row.sourceArt, false); UI.Icon(row.sourceArt, "markers", 26)
        elseif d.kind == "quest" then
            UI.Set(row.source, d.quest or "Quest reward")
            UI.Set(row.where, inst and inst.name or "Quest reward")
            UI.FrameInstanceIcon(row.sourceArt, false); UI.Icon(row.sourceArt, "reminders", 26)
        else
            UI.SetInstanceIcon(row.sourceArt, inst)
            UI.Set(row.source, d.kind == "key" and "Access item" or d.bossName or d.sourceLabel
                or (d.dropType == "trash" and "Trash or zone drops") or (d.dropType == "shared" and "Shared boss drops")
                or (d.dropType == "treasure" and "Instance treasure") or (d.provenance == "observed" and "Observed drop" or "Instance drop"))
            UI.Set(row.where, inst and inst.name or "Instance unknown")
        end
    end
    local _, class
    if UnitClass then _, class = UnitClass("player") end
    local word, c, tip = UpgradeText(upgradeHint or A.Loot.Upgrade(d, A.Recommend.Level(), A.Ids.Plain(class)))
    row.upText:SetText(word or "")
    if word then row.upText:SetTextColor(unpack(c)) end
    row.provText:ClearAllPoints()
    local _, state = LR.Columns(row:GetWidth())
    row.provText:SetPoint("TOPLEFT", row, "TOPLEFT", state, word and -26 or -16)
    local provenance = d.provenance
    if info and info.state == "mismatch" then
        row.provText:SetText("ID mismatch")
        row.provText:SetTextColor(unpack(UI.AMBER))
    else
        local text = UI.PROVENANCE_SHORT[provenance] or "Reference"
        -- under ten kills a percentage says little; the tooltip still has it
        if d.chance and (d.kills == 0 or d.kills >= 10) then
            text = (d.chance < 1 and "%.1f%%" or "%.0f%%"):format(d.chance) .. (d.kills == 0 and " Classic" or " drop")
        end
        row.provText:SetText(text)
        row.provText:SetTextColor(unpack(provenance == "observed" and UI.GREEN or UI.MUTED))
    end
    row.detail = LR.SourceText(d) .. "\n" .. row.icon.extra
    if tip then row.detail = row.detail .. "\n\n" .. tip end
    row.star:SetReference(d.item, d.expected)
end

---------------------------------------------------------------------------
-- Adventure Journal
---------------------------------------------------------------------------
local J = { kind = "all", tab = "overview", text = "", fits = false }
A.Journal = J
local QUEST_STATES, questStates
local CAT_W = 260
local CATALOG_FILTERS = { { "all", "Live", 40 }, { "dungeon", "Dungeons", 88 },
    { "raid", "Raids", 51 }, { "reference", "Archive", 62 } }
local ARCHIVE_SUBTITLE = { announced = "Unreleased", unconfirmed = "Unconfirmed", unsupported = "Unsupported" }
local TABS = { { "overview", "Overview" }, { "bosses", "Bosses" }, { "loot", "Loot" }, { "quests", "Quests" }, { "map", "Map" },
    { "prep", "Preparation" }, { "history", "History" } }

local function Instances()
    local out = {}
    local text = J.text:lower()
    local level = A.Recommend.Level()
    local catalog = J.kind == "reference" and A.Content.All() or A.Content.Available()
    for _, inst in ipairs(catalog) do
        local matchesKind = J.kind == "all" or inst.kind == J.kind or J.kind == "reference" and not A.Content.IsAvailable(inst)
        local ok = matchesKind and (text == "" or inst.name:lower():find(text, 1, true) ~= nil)
        if ok and J.fits and level and inst.levels then ok = level >= inst.levels[1] - 3 and level <= inst.levels[2] + 3 end
        if ok then out[#out + 1] = inst end
    end
    table.sort(out, function(a, b)
        if a.kind ~= b.kind then return a.kind == "dungeon" end
        local al, bl = a.levels and a.levels[1] or 99, b.levels and b.levels[1] or 99
        if al ~= bl then return al < bl end
        return a.name < b.name
    end)
    return out
end

local function BuildTab(tab)
    local build = J.tabBuilders[tab]
    if not build then return end
    R.Perf.Call("adventure.journal.tabBuild." .. tab, build)
    J.tabBuilders[tab] = nil
end

local function SetTab(tab, deferPaint)
    UI.CloseTips(A.Window.Frame())
    tab = J.panels[tab] and tab or "overview"
    BuildTab(tab)
    J.resetScroll = J.tab ~= tab or J.resetScroll
    J.tab = tab
    if J.questWorkspace then
        J.cat:SetShown(tab ~= "quests")
        J.detail:SetShown(tab ~= "quests")
    end
    for id, b in pairs(J.tabs) do b:Select(id == tab) end
    for id, p in pairs(J.panels) do p:SetShown(id == tab) end
    if J.selected and not deferPaint then J.Paint() end
end

local function Facts(inst)
    local required, optional = 0, 0
    for _, b in ipairs(inst.bosses) do if b.optional or b.rare then optional = optional + 1 else required = required + 1 end end
    return required, optional
end

local function AccessText(inst)
    if type(inst.access) == "string" then return inst.access end
    if type(inst.access) ~= "table" then return nil end
    local side = A.Recommend.Side()
    if side and inst.access[side] then return inst.access[side] end
    local access = {}
    for _, faction in ipairs({ "Alliance", "Horde" }) do
        if inst.access[faction] then access[#access + 1] = faction .. ": " .. inst.access[faction] end
    end
    return #access > 0 and table.concat(access, "\n") or nil
end

-- Prefer the curated client tile inventory. Where it has a gap, accept only a map identified
-- by the native journal or our exact map match, or the player's dungeon map while inside.
local ART_W, ART_H, TILE = 1002, 668, 256
-- Verified entrance zones. These IDs identify exterior maps.
local APPROACH_MAP = { [34] = 1453, [3065] = 1455, [2999] = 1420, [2998] = 1437, [2959] = 1416,
    [2970] = 1434, [3039] = 2548, [2994] = 1445, [2974] = 1447, [3001] = 1449,
    [3052] = 2482, [2981] = 2482, [43] = 1413, [47] = 1413, [48] = 1440, [109] = 1435,
    [189] = 1420, [230] = 1428, [229] = 1428, [1229] = 1428, [329] = 1423 }
-- Approximate outdoor approaches adapted from OpenMap's pinned Forever table. See LICENSES/OpenMap.txt.
local APPROACH_REFERENCE = {
    [2959] = { 1416, .085, .593 }, [2970] = { 1434, .213, .278 },
    [2974] = { 1447, .386, .332 }, [2994] = { 1445, .753, .141 },
    [2998] = { 1437, .478, .562 }, [3001] = { 1449, .481, .061 },
    [3039] = { 2548, .375, .373 }, [3065] = { 1455, .277, .479 },
}
local function ReadMap(fn, ...)
    if not fn then return nil end
    local ok, result = pcall(fn, ...)
    if ok then return A.Ids.Plain(result) end
end

local function MapFloor(id, title)
    if type(id) ~= "number" or id <= 0 then return nil end
    local layers = ReadMap(C_Map.GetMapArtLayers, id)
    local layer = type(layers) == "table" and A.Ids.Plain(layers[1])
    if type(layer) ~= "table" then return nil end
    local w, h = A.Ids.Plain(layer.layerWidth), A.Ids.Plain(layer.layerHeight)
    local tw, th = A.Ids.Plain(layer.tileWidth), A.Ids.Plain(layer.tileHeight)
    if type(w) ~= "number" or type(h) ~= "number" or type(tw) ~= "number" or type(th) ~= "number"
        or w < 1 or h < 1 or tw < 1 or th < 1 then return nil end
    local count = math.ceil(w / tw) * math.ceil(h / th)
    if count > 64 then return nil end
    local files = ReadMap(C_Map.GetMapArtLayerTextures, id, 1)
    if type(files) ~= "table" or #files < count then return nil end
    local tiles = {}
    for i = 1, count do
        local file = A.Ids.Plain(files[i])
        if type(file) ~= "number" or file <= 0 then return nil end
        tiles[i] = file
    end
    return { id, title, tiles, w, h, tw, th }
end

local function InteriorInfo(id)
    local info = ReadMap(C_Map.GetMapInfo, id)
    local mapType = type(info) == "table" and A.Ids.Plain(info.mapType)
    local types = Enum and Enum.UIMapType
    if mapType == (types and types.Dungeon or 4) or mapType == (types and types.Micro or 5) then return info end
end

local function NativeFloors(root, inst, requireName)
    if type(root) ~= "number" or root <= 0 then return nil end
    local info = InteriorInfo(root)
    if not info or requireName and A.Content.ForName(A.Ids.Plain(info.name)) ~= inst then return nil end
    local floors, seen = {}, {}
    local group = ReadMap(C_Map.GetMapGroupID, root)
    local members = group and ReadMap(C_Map.GetMapGroupMembersInfo, group)
    local function Add(id, name)
        if type(id) ~= "number" or seen[id] or (id ~= root and not InteriorInfo(id)) then return end
        -- The older Wailing floor omits Forever's eastern wing.
        if inst.id == 43 and id == 279 then return end
        seen[id] = true
        local floor = MapFloor(id, name)
        if floor then floors[#floors + 1] = floor end
    end
    if type(members) == "table" then
        local sorted, listed = {}, {}
        for _, raw in ipairs(members) do
            local member = A.Ids.Plain(raw)
            local id = type(member) == "table" and A.Ids.Plain(member.mapID)
            if type(id) == "number" and not listed[id] then
                listed[id] = true
                local order = A.Ids.Plain(member.relativeHeightIndex)
                sorted[#sorted + 1] = { id = id, name = A.Ids.Plain(member.name),
                    order = type(order) == "number" and order or 0 }
            end
        end
        table.sort(sorted, function(a, b) return a.order == b.order and a.id < b.id or a.order < b.order end)
        for _, member in ipairs(sorted) do
            Add(member.id, member.name)
        end
    end
    Add(root, A.Ids.Plain(info.name))
    if #floors > 0 then return { floors = floors, native = true } end
end

local function NativeChildFloors(inst)
    local approach = APPROACH_MAP[inst.id]
    if not approach then return nil end
    local children = ReadMap(C_Map.GetMapChildrenInfo, approach, nil, true)
    if type(children) ~= "table" then return nil end
    for _, raw in ipairs(children) do
        local child = A.Ids.Plain(raw)
        if type(child) == "table" and A.Content.ForName(A.Ids.Plain(child.name)) == inst then
            local floors = NativeFloors(A.Ids.Plain(child.mapID), inst, true)
            if floors then return floors end
        end
    end
end

local function MapData(inst)
    local atlas = A.Cartography.MapData(inst)
    if atlas then return atlas end
    local mapped = A.RouteData and A.RouteData.MapData and A.RouteData.MapData(inst)
    if mapped then return mapped end
    local D = R.MapExploreData
    local d = D and D.dungeons and D.dungeons[inst.instance]
    if d and d.floors and #d.floors > 0 then return d end
    if not C_Map then return nil end
    local journal = inst.instance and C_EncounterJournal and ReadMap(C_EncounterJournal.GetInstanceForGameMap, inst.instance)
    if type(journal) == "number" and journal > 0 and EJ_GetInstanceInfo then
        local ok, _, _, _, _, _, _, map = pcall(EJ_GetInstanceInfo, journal)
        d = ok and NativeFloors(A.Ids.Plain(map), inst)
        if d then return d end
    end
    d = NativeFloors(inst.journalMap, inst, true)
    if d then return d end
    if inst.instance and GetInstanceInfo then
        local ok, _, kind, _, _, _, _, _, id = pcall(GetInstanceInfo)
        kind, id = A.Ids.Plain(kind), A.Ids.Plain(id)
        if ok and (kind == "party" or kind == "raid") and id == inst.instance then
            d = NativeFloors(ReadMap(C_Map.GetBestMapForUnit, "player"), inst)
            if d then return d end
        end
    end
    return NativeChildFloors(inst)
end
J.MapData = MapData

-- ForeverDB's entrance for this instance on that map (or its first one), as map id and 0..1 coordinates.
local function ForeverEntrance(inst, map)
    local data = R.ForeverLootData
    for _, row in ipairs(data and data.entrances or {}) do
        if row[1] == inst.instance and (not map or row[2] == map) then return row[2], row[3] / 100, row[4] / 100 end
    end
end
J.ForeverEntrance = ForeverEntrance

function J.ApproachMap(inst)
    local map = APPROACH_MAP[inst.id] or ForeverEntrance(inst)
    local info = map and C_Map and ReadMap(C_Map.GetMapInfo, map)
    local name = type(info) == "table" and A.Ids.Plain(info.name)
    if type(name) == "string" and name ~= "" then return map, name end
end

local function MapCoordinate(value)
    if A.Routing.Finite(value) and value >= 0 and value <= 1 then return value end
end

function J.ApproachPoint(inst, map)
    if map == nil or map ~= (APPROACH_MAP[inst.id] or ForeverEntrance(inst)) then return end
    local journal = C_EncounterJournal
    local instance = journal and ReadMap(journal.GetInstanceForGameMap, inst.instance)
    local entrances = journal and ReadMap(journal.GetDungeonEntrancesForMap, map)
    local pointX, pointY
    if type(entrances) == "table" then
        local exactID = type(instance) == "number" and instance > 0
        for i = 1, math.min(#entrances, 64) do
            local entrance = A.Ids.Plain(entrances[i])
            if type(entrance) == "table" then
                local instanceID = A.Ids.Plain(entrance.journalInstanceID)
                local exact = exactID and instanceID == instance
                    or not exactID and A.Content.ForName(A.Ids.Plain(entrance.name)) == inst
                local vector = exact and A.Ids.Plain(entrance.position)
                if vector then
                    local ok, x, y = pcall(function() return vector:GetXY() end)
                    x, y = MapCoordinate(x), MapCoordinate(y)
                    if ok and x and y and (x ~= 0 or y ~= 0) then
                        if pointX and (pointX ~= x or pointY ~= y) then return end
                        pointX, pointY = x, y
                    end
                end
            end
        end
    end
    if pointX then return pointX, pointY, "journal" end
    local _, fx, fy = ForeverEntrance(inst, map)
    if fx then return fx, fy, "foreverdb" end
    local reference = APPROACH_REFERENCE[inst.id]
    if reference and reference[1] == map then return reference[2], reference[3], "openmap" end

    local data = R.MapExploreData and R.MapExploreData.dungeons
    local entrance = inst.id == inst.instance and data and data[inst.instance] and data[inst.instance].entrance
    local frame = entrance and R.MapView and R.MapViewMath and R.MapView.MapFrame(map)
    if not frame or frame.cont ~= entrance[1] then return end
    local x, y = R.MapViewMath.ToMap(frame, entrance[2], entrance[3])
    x, y = MapCoordinate(x), MapCoordinate(y)
    if x and y and (x ~= 0 or y ~= 0) then return x, y, "map inventory" end
end

function J.InstanceMinimap(inst)
    local ref = A.Reference
    local minimap = ref and ref.instanceMinimaps and ref.instanceMinimaps[inst.instance]
    return minimap
end

local function OpenWorldMap(map)
    if not (C_Map and C_Map.OpenWorldMap) or InCombatLockdown and InCombatLockdown() then return false end
    return pcall(C_Map.OpenWorldMap, map)
end

function J.MapPresentation(inst)
    local interior = MapData(inst)
    if interior and not interior.mapped then return interior end
    local map, zone = J.ApproachMap(inst)
    return interior, map, zone, map and MapFloor(map, zone), not interior and J.InstanceMinimap(inst)
end

function J.MapPieceTexCoord(texture, piece)
    local _, _, _, _, u0, u1, v0, v1, clockwise = unpack(piece)
    if clockwise then texture:SetTexCoord(u0, v1, u1, v1, u0, v0, u1, v0)
    else texture:SetTexCoord(u0, u1, v0, v1) end
end

function J.PaintMapPiece(texture, file, piece)
    if piece.uv then
        texture:SetTexture(file, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE", "TRILINEAR")
        texture:SetTexCoord(unpack(piece.uv))
        texture:SetDrawLayer("ARTWORK", piece.sublevel)
    else
        texture:SetTexture(file)
        texture:SetDrawLayer("ARTWORK", 0)
        J.MapPieceTexCoord(texture, piece)
    end
end

local PaintMap, RefreshRoute

local function LayoutChart(m)
    local scale = A.Cartography.Layout(m, m.viewport, m.page)
    if not scale then return end
    for _, marker in ipairs(m.atlasMarkers or {}) do marker:SetSize(24 / scale, 24 / scale) end
end

local function ShowPlayerFloor(m, id)
    for index, floor in ipairs(m.data and m.data.floors or {}) do
        if floor[1] == id then
            J.floor = index
            m.showingPlayerFloor = true
            PaintMap(J.selected, true)
            RefreshRoute(J.selected)
            return true
        end
    end
end

local function PaintPlayerMarker(m, sample)
    local position = A.DungeonPosition
    if not position or not m.positionInstance or not m.view:IsVisible() then m.playerPin:Hide(); return end
    local liveFloor, point
    if m.positionBindings then liveFloor, point = position.MatchFloor(sample, m.positionBindings) end
    local reportedFloor = m.positionBindings and position.ReportedFloor(sample, m.positionBindings)
    local playerFloor = liveFloor or reportedFloor
    if playerFloor and playerFloor ~= m.viewFloor and m.data and m.tankRequested and not m.positionFloorHeld
        and A.Store.Get("routeMapFollowFloor") then
        local nextFloor
        m.positionFloorState, nextFloor = position.FollowFloor(sample, m.positionBindings, m.positionFloorState)
        if nextFloor then ShowPlayerFloor(m, nextFloor) end
    else
        m.positionFloorState = nil
    end
    local x, y, facing
    if m.binding and point and liveFloor == m.viewFloor then x, y, facing = point.x, point.y, point.facing end
    m.playerX, m.playerY = x, y
    A.Cartography.PaintPlayer(m.playerPin, m.page, x, y, facing, "journal", m.viewFloor)
    if x then
        if m.tankRequested and A.Store.Get("routeMapFollow") and not m.view:GetScript("OnUpdate") then
            A.Cartography.Center(m, m.page, x, y)
            LayoutChart(m)
        end
    end
    local caption = m.mapCaption
    if caption and sample and sample.instance == m.positionInstance then
        if x then caption = caption .. (point.confidence == "calibrated" and "  •  Mapped position" or "  •  Your position")
        else
            local area = position.AreaLabel(sample, m.positionInstance)
            local status = position.MapStatus(sample, liveFloor, reportedFloor, m.viewFloor)
            caption = (area and area .. "  •  " or "") .. (status and status .. "  •  " or "") .. caption
        end
    end
    if caption ~= m.positionCaption then
        m.positionCaption = caption
        UI.Set(m.caption, caption)
    end
end

local function WatchPlayerMarker(m)
    local position = A.DungeonPosition
    if not position then return end
    if m.positionInstance and m.view:IsVisible() then
        position.Subscribe(m, m.onPosition)
    else
        position.Unsubscribe(m)
        m.playerPin:Hide()
    end
end

PaintMap = function(inst, fromPosition)
    local m = J.map
    local d, map, zone, approach, minimap = J.MapPresentation(inst)
    if m.mapInstance ~= inst then
        m.mapInstance = inst
        m.positionFloorHeld, m.positionFloorState, m.showingPlayerFloor, m.viewFloor = false, nil, false, nil
        if d and d.firstReadable then J.floor = d.firstReadable end
    end
    local canOpen = map and C_Map.OpenWorldMap
    local mapped = d and d.mapped
    local showApproach = approach and ((not d and not minimap) or m.approachRequested)
    local showMinimap = minimap and not showApproach
    if showApproach then d = nil end
    m.data, m.approach, m.minimap = d, showApproach and approach or nil, showMinimap and minimap or nil
    m.atlasArt, m.atlasFloor, m.route.atlasFloor = nil, nil, nil
    m.atlasTexture:Hide()
    m.binding, m.positionBindings, m.mapCaption, m.positionCaption, m.positionInstance = nil, nil, nil, nil, nil
    m.playerPin:Hide()
    m.entrancePin:Hide()
    m.entrancePin.source = nil
    m.mode:SetShown((minimap ~= nil or mapped) and approach ~= nil)
    m.mode:SetText(mapped and (showApproach and "Show interior map" or "Show entrance map")
        or showMinimap and "Show entrance map" or minimap and minimap[1] == 43 and "Show overhead map"
        or minimap and minimap.pieces and "Show dungeon excerpt" or "Show dungeon minimap")
    m.route.approachMap = (showApproach or showMinimap) and canOpen and map or nil
    m.route:SetText(m.route.approachMap and "Open world map" or "Entrance & location")
    local hasArt = d ~= nil or m.approach ~= nil or m.minimap ~= nil
    m.view:SetShown(hasArt); m.empty:SetShown(not hasArt)
    m.caption:SetShown(hasArt)
    m.select:SetShown(d ~= nil and #d.floors > 1)
    if not hasArt then
        WatchPlayerMarker(m)
        m.route:SetShown(canOpen ~= nil)
        m.empty:Set("Interior map unavailable", "The client has not supplied interior map tiles for this adventure."
            .. (inst.entrance and ("\nEntrance · " .. inst.entrance) or "")
            .. (canOpen and ("\nOpen " .. zone .. "'s world map to plan your approach.") or ""),
            canOpen and ("Open " .. zone .. " map") or "Entrance & location",
            canOpen and function() OpenWorldMap(map) end or function() SetTab("overview") end, "mapsNavigation")
        return
    end
    m.route:Show()
    if d then
        J.floor = math.min(J.floor or 1, #d.floors)
        if m.requestedFloor then
            for index, floor in ipairs(d.floors) do
                if floor[1] == m.requestedFloor then
                    J.floor, m.positionFloorHeld = index, true
                    break
                end
            end
        end
    end
    m.requestedFloor = nil
    local fl = d and d.floors[J.floor] or m.minimap or m.approach
    if m.viewFloor ~= fl[1] then m.zoom, m.panX, m.panY, m.fitScale = 1, 0, 0, nil end
    m.viewFloor = fl[1]
    if fl.unavailable then
        for _, tex in ipairs(m.tiles) do tex:Hide() end
        m.page:SetSize(ART_W, ART_H)
        m.select:Refresh()
        m.positionInstance = inst.instance
        m.mapCaption = fl[2] .. " · Interior artwork unavailable"
        UI.Set(m.caption, m.mapCaption)
        WatchPlayerMarker(m)
        return
    end
    local artWidth, artHeight, tw, th = fl[4] or ART_W, fl[5] or ART_H, fl[6] or TILE, fl[7] or TILE
    local left, top, right, bottom = 0, 0, artWidth, artHeight
    if fl[8] then left, top, right, bottom = unpack(fl[8]) end
    local width, height = right - left, bottom - top
    local columns = math.ceil(artWidth / tw)
    m.page:SetSize(width, height)
    m.atlasArt = A.Cartography.Paint(m.atlasTexture, inst.instance, fl)
    m.atlasFloor = m.atlasArt and fl
    LayoutChart(m)
    if m.atlasArt then
        m.route.atlasFloor = fl[1]
        m.route:SetText("Open atlas")
    end
    local tileCount = m.atlasArt and 0 or #fl[3]
    for i = 1, tileCount do
        local file = fl[3][i]
        local tex = m.tiles[i] or m.page:CreateTexture(nil, "ARTWORK")
        m.tiles[i] = tex
        local piece = fl.pieces and fl.pieces[i]
        if piece then
            local x, y, w, h = unpack(piece)
            tex:ClearAllPoints()
            tex:SetPoint("TOPLEFT", m.page, "TOPLEFT", x, -y)
            tex:SetSize(w, h)
            J.PaintMapPiece(tex, file, piece)
            tex:Show()
        else
            local row, col = math.floor((i - 1) / columns), (i - 1) % columns
            local x, y = col * tw, row * th
            local x0, y0 = math.max(x, left), math.max(y, top)
            local x1, y1 = math.min(x + tw, right), math.min(y + th, bottom)
            local visible = file > 0 and x1 > x0 and y1 > y0
            if visible then
                tex:ClearAllPoints()
                tex:SetPoint("TOPLEFT", m.page, "TOPLEFT", x0 - left, top - y0)
                tex:SetSize(x1 - x0, y1 - y0)
                tex:SetTexture(file)
                tex:SetDrawLayer("ARTWORK", 0)
                tex:SetTexCoord((x0 - x) / tw, (x1 - x) / tw, (y0 - y) / th, (y1 - y) / th)
            end
            tex:SetShown(visible)
        end
    end
    for i = tileCount + 1, #m.tiles do m.tiles[i]:Hide() end
    if showApproach then
        local x, y, source = J.ApproachPoint(inst, map)
        if source then
            m.entrancePin.source = source
            m.entrancePin.art:SetTexture(R.MapPlaces.Art(inst.kind == "raid" and "raid" or "dungeon"))
            m.entrancePin:SetAlpha(source == "openmap" and .82 or 1)
            m.entrancePin:ClearAllPoints()
            m.entrancePin:SetPoint("CENTER", m.page, "TOPLEFT", x * width, -y * height)
            m.entrancePin:Show()
        end
    end
    m.select:Refresh()
    local entrance = inst.entrance and (" Entrance: " .. inst.entrance) or ""
    local approximate = m.entrancePin.source == "openmap" and " Approximate approach marked." or ""
    local caption = m.atlasArt and m.atlasArt.detail
        or showMinimap and (fl[1] == 43 and "Native overhead map · Levels overlap."
        or fl.pieces and (fl[2] .. " · Overhead excerpt. Full dungeon map unavailable.")
        or "Dungeon minimap · Overhead view. Interior floor plans unavailable.")
        or showApproach and (zone .. " approach map · Interior unavailable." .. entrance .. approximate)
        or fl.overhead and (fl[2] .. " · Native overhead · Multiple levels may overlap.")
        or ("Map art from Forever's client." .. entrance)
    if d or showMinimap then
        m.binding = A.DungeonPosition.BindMap(inst.instance, fl, d ~= nil and not fl.atlasOnly)
        m.positionBindings = A.DungeonPosition.FloorBindings(inst.instance, d and d.floors or { fl })
    end
    m.positionInstance = inst.instance
    m.mapCaption, m.positionCaption = caption, caption
    UI.Set(m.caption, caption)
    if not fromPosition then WatchPlayerMarker(m) end
end

RefreshRoute = function(inst)
    local m, routing = J.map, A.Routing
    local floor = m.data and m.data.floors[J.floor or 1]
    local floorID = floor and floor[1]
    local available = routing.Available(inst, floorID)
    local tankAvailable = routing.Supports(inst, floorID)
    local shown, tankShown = false, false
    if available and m.previewRequested and not m.tankRequested then
        if not m.preview then
            m.preview = routing.NewPanel(m.toggle:GetParent(), m.page, function(key)
                W.Open("journal", { instance = J.selected.id, tab = "bosses", boss = key })
            end)
            m.preview:SetPoint("TOPRIGHT", 0, -64)
            m.preview:SetPoint("BOTTOMRIGHT", 0, 0)
        end
        shown = m.preview:ShowGuide(inst, floor[1])
    elseif m.preview then
        m.preview:CloseGuide()
        m.previewRequested = false
    end
    if tankAvailable and m.tankRequested then
        if not m.tank then
            m.tank = routing.NewTankPanel(m.toggle:GetParent(), m.page, function(mapID)
                for i, layer in ipairs(m.data and m.data.floors or {}) do
                    if layer[1] == mapID then
                        if J.floor ~= i then J.floor = i; PaintMap(J.selected) end
                        return true
                    end
                end
                return false
            end, function(point)
                if point.quest then
                    local entry = A.Content.QuestByID(point.quest)
                    if entry then W.Open("journal", { instance = entry.instance.id, tab = "quests", questID = point.quest, questTree = true }) end
                elseif point.boss then
                    W.Open("journal", { instance = J.selected.id, tab = "bosses", boss = point.boss })
                end
            end, { bossPreview = function() J.SetRoutePreview(true) end })
            m.tank:SetPoint("TOPRIGHT", 0, -64)
            m.tank:SetPoint("BOTTOMRIGHT", 0, 0)
        end
        m.tank:ShowRoute(inst, floorID or m.minimap and m.minimap[1] == 43 and m.minimap[1] or nil,
            m.showingPlayerFloor or m.positionFloorHeld, m.showingPlayerFloor)
        if m.trackerRoute then
            m.trackerRoute = false
            local mode, step, detours = A.Tracker.RoutePreview(inst)
            if mode then m.tank:ShowTrackerStep(mode, step, detours, m.showingPlayerFloor, m.showingPlayerFloor) end
        end
        tankShown = true
    elseif m.tank then
        m.tank:Hide()
        m.tankRequested = false
    end
    m.toggle:SetShown(available and (shown or not tankAvailable) or false)
    m.toggle:SetText(shown and "Close boss preview" or "Preview boss order")
    m.tankToggle:ClearAllPoints()
    -- Left to right: the floor picker, then whichever of the map-mode and preview buttons is shown, then Dungeon Routes.
    -- They used to share the left edge, so the floor picker and "Show entrance map" printed over each other.
    local x = m.select:IsShown() and 236 or 0
    for _, button in ipairs({ m.mode, m.toggle }) do
        if button:IsShown() then
            button:ClearAllPoints(); button:SetPoint("TOPLEFT", x, 0)
            x = x + 188
        end
    end
    m.tankToggle:SetPoint("TOPLEFT", x, 0)
    m.tankToggle:SetShown(tankAvailable and true or false)
    m.tankToggle:SetText(tankShown and "Close Route" or "Preview Route")
    -- Keep the right-hand button (Open atlas / Open world map) clear of the last left-hand button.
    local rightEdge = m.tankToggle:IsShown() and (x + 138 + 8) or x
    local routeWidth = math.max(96, math.min(156, m.fullWidth - rightEdge))
    m.route:SetWidth(routeWidth)
    m.route:ClearAllPoints()
    m.route:SetPoint("TOPLEFT", m.fullWidth - routeWidth, 0)

    local width = (shown or tankShown) and m.fullWidth - routing.PANEL_WIDTH - 10 or m.fullWidth
    if m.empty:GetWidth() ~= width then
        m.empty:SetWidth(width)
        m.empty.title:SetWidth(width - 40)
        m.empty.body:SetWidth(width - 60)
    end
    if m.view:GetWidth() ~= width then
        m.view:SetWidth(width)
    end
    local hasRoutePins = tankShown and A.Cartography.HasRoutePins(m.tank, m.atlasFloor)
    A.Cartography.PaintLandmarks(m, m.page, inst, m.atlasFloor, m.atlasArt, not (shown or hasRoutePins), m.openAtlasBoss)
    return shown, tankShown
end

function J.SetRoutePreview(show)
    if J.tab ~= "map" or not J.map or not J.selected then return false end
    J.map.previewRequested = show == true
    if show then J.map.tankRequested = false end
    local shown = RefreshRoute(J.selected)
    return shown
end

function J.SetTankAssist(show)
    if J.tab ~= "map" or not J.map or not J.selected then return false end
    J.map.tankRequested = show == true
    if show then
        J.map.previewRequested = false
        J.map.positionFloorHeld, J.map.positionFloorState = false, nil
    end
    local _, shown = RefreshRoute(J.selected)
    return shown
end

function J.RoutePreviewState()
    local panel = J.map and J.map.preview
    if panel and panel:IsVisible() and panel.steps then
        return panel.step, #panel.steps, panel.count, panel.playing
    end
end

local function PlaceText(text, x, y, width, value, minimum)
    text:ClearAllPoints()
    text:SetPoint("TOPLEFT", x, -y)
    text:SetWidth(width)
    text:SetHeight(0)
    UI.Set(text, value)
    local height = math.max(minimum or 17, math.ceil(text:GetStringHeight() or 0))
    text:SetHeight(height + 2)
    return y + height + 2
end

local function TextBlock(parent, size, serif, color)
    local text = UI.Text(parent, size, serif, color, true)
    text:SetJustifyV("TOP")
    return text
end

local function ScrollPane(parent, w, h)
    local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT")
    scroll:SetSize(w - 24, h)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(w - 24, 1)
    scroll:SetScrollChild(child)
    if R.QuietForged then R.QuietForged.Scroll(scroll, { shared = true }) else R.CraftLook.ScrollRail(scroll) end
    return scroll, child
end

local function SizeScroll(scroll, child, height, reset)
    child:SetHeight(height)
    if scroll.materialRail then scroll.materialRail.Fit(height) end
    local limit = math.max(0, height - scroll:GetHeight())
    local previous = scroll:GetVerticalScroll()
    if reset or previous > limit then scroll:SetVerticalScroll(reset and 0 or limit) end
end

local function BossPicture(texture, boss)
    texture.encounterPortrait = UI.EncounterPortrait(texture, boss, J.selected)
end

local function BossRecord(inst)
    local run = A.Runs.Current()
    if run and A.Runs.Content(run) == inst then return run, "Current run" end
    local latest = A.Runs.History({ instance = inst.id }, 1)[1]
    return latest, latest and "Latest run" or "No recorded run"
end

local function Build(host)
    local journalHeight, contentTop = 36, 145
    local ph = W.CONTENT_H - contentTop
    local header = UI.Panel(host, "walnut"); header:SetPoint("TOPLEFT"); header:SetSize(W.CONTENT_W, journalHeight)
    local book = header:CreateTexture(nil, "ARTWORK"); book:SetPoint("LEFT", 12, 0); book:SetSize(26, 26); UI.Icon(book, "journal", 26)
    local title = UI.Text(header, 20, true); title:SetPoint("LEFT", 45, 0); title:SetText("Adventure Journal")
    J.instancePicker = UI.Dropdown(host, 0, 42, 254, function()
        return J.selected and J.selected.name or "Choose an instance"
    end, function()
        local entries = {}
        local available = {}
        for _, inst in ipairs(A.Content.Available()) do available[#available + 1] = inst end
        table.sort(available, function(a, b) return a.name < b.name end)
        for _, inst in ipairs(available) do
            entries[#entries + 1] = { text = inst.name, checked = inst == J.selected, action = function()
                W.Open("journal", { instance = inst.id, tab = J.tab })
            end }
        end
        return entries
    end, "Choose an instance")
    J.instanceTrail = UI.Text(host, 13, false, UI.MUTED); J.instanceTrail:SetPoint("TOPLEFT", 269, -49)
    J.instanceTrail:SetWidth(W.CONTENT_W - 285)
    -- Catalogue
    J.cat = UI.Panel(host, "walnut"); J.cat:SetPoint("TOPLEFT", 0, -contentTop); J.cat:SetSize(CAT_W, ph)
    local title = UI.Text(J.cat, 17, true); title:SetPoint("TOPLEFT", 14, -11); title:SetText("Explore instances")
    J.search = UI.Edit(J.cat, 10, 40, CAT_W - 20, "Search instances", function(text) J.text = text or ""; J.list.offset = 0; J.Refresh() end)
    J.seg = {}
    local filterX = 5
    for _, k in ipairs(CATALOG_FILTERS) do
        J.seg[k[1]] = UI.Segment(J.cat, k[2], filterX, 72, k[3], function() J.kind = k[1]; if J.kind == "reference" then J.fits = false end; J.list.offset = 0; J.Refresh() end)
        local label = J.seg[k[1]].text
        label:ClearAllPoints(); label:SetPoint("CENTER"); label:SetWidth(k[3] - 6)
        filterX = filterX + k[3] + 3
    end
    J.seg.all:Select(true)
    J.fitBtn = UI.Segment(J.cat, "Around my level", 10, 103, CAT_W - 20, function() J.fits = not J.fits; J.list.offset = 0; J.Refresh() end)
    UI.Tip(J.fitBtn, "Around my level", "Show only instances within three levels of your character's level.")
    J.list = UI.List(J.cat, 4, 139, CAT_W - 8, ph - 145, { rowHeight = 61,
        build = function(row)
            row.art = row:CreateTexture(nil, "ARTWORK"); row.art:SetSize(51, 51); row.art:SetPoint("LEFT", 6, 0)
            row.name = UI.Text(row, 15, true, UI.IVORY, true); row.name:SetPoint("TOPLEFT", 64, -5)
            row.name:SetSize(CAT_W - 90, 32)
            if row.name.SetNonSpaceWrap then row.name:SetNonSpaceWrap(false) end
            row.level = UI.Text(row, 12, false, UI.MUTED); row.level:SetPoint("BOTTOMLEFT", 64, 8); row.level:SetPoint("RIGHT", -24, 0)
            row.star = row:CreateTexture(nil, "OVERLAY"); row.star:SetSize(13, 13); row.star:SetPoint("BOTTOMRIGHT", -8, 8); row.star:SetTexture(UI.STAR)
            UI.Tip(row, function(self) return self.data and self.data.name end, function(self)
                local inst = self.data
                if not inst then return end
                return A.Content.IsAvailable(inst) and W.LevelText(inst) or A.Content.AvailabilityLabel(inst)
            end)
        end,
        paint = function(row, inst)
            UI.SetInstanceIcon(row.art, inst); UI.Set(row.name, inst.name)
            local lv = inst.levels and (inst.levels[1] .. (inst.levels[2] > inst.levels[1] and ("–" .. inst.levels[2]) or "")) or "?"
            row.level:SetText(ARCHIVE_SUBTITLE[inst.availability] or (inst.kind == "raid" and "Raid · " or "")
                .. "Level " .. lv .. (inst.wings and (" · " .. #inst.wings .. " wings") or ""))
            row.star:SetShown(A.Loot.WishedCount(inst.id) > 0)
        end,
        selected = function(inst) return inst == J.selected end,
        click = function(inst) J.Select(inst); J.list:Paint(); J.Paint() end })
    -- Detail
    local x, w = CAT_W + 14, W.CONTENT_W - CAT_W - 14
    J.w = w
    J.detail = CreateFrame("Frame", nil, host); J.detail:SetPoint("TOPLEFT", x, -contentTop); J.detail:SetSize(w, ph)
    J.detailEmpty = UI.Empty(host, w, 250, "journeyChronicle"); J.detailEmpty:SetPoint("TOPLEFT", x, -contentTop); J.detailEmpty:Hide()
    J.bannerFrame = UI.Panel(host, "espresso"); J.bannerFrame:SetPoint("TOPLEFT", 0, -74); J.bannerFrame:SetSize(W.CONTENT_W, 63)
    J.banner = UI.Banner(J.bannerFrame); J.banner:SetPoint("TOPLEFT", 3, -3); J.banner:SetPoint("BOTTOMRIGHT", -3, 3)
    local shade = J.bannerFrame:CreateTexture(nil, "ARTWORK", nil, 2)
    if shade.SetGradient and CreateColor then
        shade:SetPoint("TOPLEFT", 3, -3); shade:SetSize(W.CONTENT_W - 6, 57); shade:SetColorTexture(1, 1, 1, 1)
        shade:SetGradient("HORIZONTAL", CreateColor(.07, .045, .028, .88), CreateColor(.07, .045, .028, 0))
    end
    J.heroIcon = J.bannerFrame:CreateTexture(nil, "ARTWORK", nil, 3)
    J.heroIcon:SetSize(47, 47); J.heroIcon:SetPoint("LEFT", 10, 0)
    J.name = UI.Text(J.bannerFrame, 24, true); J.name:SetPoint("TOPLEFT", 66, -8); J.name:SetWidth(W.CONTENT_W - 360)
    J.meta = UI.Text(J.bannerFrame, 14, false, UI.IVORY); J.meta:SetPoint("TOPLEFT", 67, -38); J.meta:SetWidth(W.CONTENT_W - 360)
    J.prov = CreateFrame("Frame", nil, J.bannerFrame)
    J.prov:SetSize(28, 28); J.prov:SetPoint("RIGHT", -9, 0); J.prov:EnableMouse(true)
    local refIcon = J.prov:CreateTexture(nil, "ARTWORK"); refIcon:SetAllPoints(); UI.Icon(refIcon, "diagOverview", 28)
    UI.Tip(J.prov, "About this reference", function() return J.provenance end)
    J.find = UI.Button(J.bannerFrame, "Find a group", nil, nil, 124, 33, function() if J.selected then W.FindGroups(J.selected) end end, "confirmation")
    J.find:SetPoint("RIGHT", -155, 0)
    J.more = UI.Button(J.bannerFrame, "More actions", nil, nil, 108, 28, function(button)
        local inst = J.selected
        if not inst then return end
        local entries = {
            { text = "Open Loot Index", action = function() W.Open("loot", { instance = inst.id, reset = true }) end },
        }
        if A.Content.IsAvailable(inst) then
            entries[#entries + 1] = { text = "Check readiness", action = function() W.Open("readiness", { instance = inst.id }) end }
            if A.RouteData.Get(inst) then
                entries[#entries + 1] = { text = "Dungeon Routes", action = function()
                    W.Open("journal", { instance = inst.id, tab = "map", tankAssist = true })
                end }
            end
        end
        UI.Menu(button, "Adventure actions", entries, 183)
    end)
    J.more:SetPoint("RIGHT", -42, 0)
    J.tabs, J.panels = {}, {}
    local tw = math.floor((W.CONTENT_W - 262) / #TABS)
    local tabX = W.CONTENT_W - (tw + 5) * #TABS - 5
    for i, t in ipairs(TABS) do
        J.tabs[t[1]] = UI.Tab(header, t[2], tabX + (i - 1) * (tw + 5), 5, tw, function() SetTab(t[1]) end)
        local frame = CreateFrame("Frame", nil, J.detail); frame:SetPoint("TOPLEFT"); frame:SetSize(w, ph); frame:Hide()
        J.panels[t[1]] = frame
    end
    -- Overview: the briefing and three compact panels. Their heights follow the actual contents.
    local P = J.panels.overview
    J.overviewScroll, J.overviewBody = ScrollPane(P, w, ph)
    local left = math.floor((w - 36) * .48)
    local right = w - 36 - left
    J.about = UI.Card(J.overviewBody, "Instance briefing", "journeyChronicle"); J.about:SetPoint("TOPLEFT"); J.about:SetSize(left, 220)
    J.summary = TextBlock(J.about.body, 14)
    J.objectives = TextBlock(J.about.body, 13)
    J.objTitle = TextBlock(J.about.body, 16, true, UI.GOLD)
    J.facts, J.fact = {}, {}
    for i, f in ipairs({ { "level", "Level" }, { "size", "Group size" }, { "side", "Entrance side" }, { "wings", "Wings" }, { "keys", "Keys" } }) do
        local entry = UI.Fact(J.about.body, f[2], left - 24)
        J.facts[i], J.fact[f[1]] = entry, entry
        entry.value:SetWordWrap(true)
    end
    J.encounters = UI.Card(J.overviewBody, "Encounters", "targetArt", "All bosses", function() SetTab("bosses") end)
    J.encounters:SetPoint("TOPRIGHT"); J.encounters:SetSize(right, 180)
    J.bossProgress = TextBlock(J.encounters.body, 12, false, UI.MUTED)
    J.previewBosses = {}
    local tileW = math.floor((right - 30) / 2)
    for i = 1, 4 do
        local b = CreateFrame("Button", nil, J.encounters.body)
        b:SetSize(tileW, 52)
        b:SetPoint("TOPLEFT", ((i - 1) % 2) * (tileW + 6), -21 - math.floor((i - 1) / 2) * 58)
        R.CraftLook.PanelFace(b, "card")
        b.art = b:CreateTexture(nil, "ARTWORK"); b.art:SetSize(43, 43); b.art:SetPoint("LEFT", 4, 0)
        b.mark = b:CreateTexture(nil, "OVERLAY"); b.mark:SetSize(18, 18); b.mark:SetPoint("TOPRIGHT", b.art, "TOPRIGHT", 1, 1); b.mark:SetTexture(UI.DONE)
        b.name = TextBlock(b, 12)
        b.name:SetPoint("LEFT", 53, 0); b.name:SetWidth(tileW - 61); b.name:SetHeight(44); b.name:SetJustifyH("LEFT")
        b.name:SetJustifyV("MIDDLE")
        if b.name.SetNonSpaceWrap then b.name:SetNonSpaceWrap(false) end
        b:SetScript("OnClick", function(self)
            J.boss, J.wing, J.revealBoss = self.boss, nil, true
            SetTab("bosses")
        end)
        UI.Tip(b, function(self) return self.boss and self.boss.name end, "Open encounter details.")
        J.previewBosses[i] = b
    end
    J.rewardsPanel = UI.Card(J.overviewBody, "Notable loot", "lootType", "View loot", function() SetTab("loot") end)
    J.rewardsPanel:SetPoint("TOPRIGHT", J.encounters, "BOTTOMRIGHT", 0, -12); J.rewardsPanel:SetSize(right, 106)
    J.rewards = {}
    for i = 1, math.min(7, math.floor((right - 24) / 42)) do
        local ic = UI.ItemIcon(J.rewardsPanel.body, 35); ic:SetPoint("TOPLEFT", (i - 1) * 42, 0)
        local star = UI.Star(J.rewardsPanel.body, 16); star:SetPoint("TOP", ic, "BOTTOM", 0, -2)
        ic.star, J.rewards[i] = star, ic
    end
    J.rewNone = TextBlock(J.rewardsPanel.body, 13, false, UI.MUTED)
    J.entrance = UI.Card(J.overviewBody, "Entrance & location", "mapsNavigation", "Map", function() SetTab("map") end)
    J.entrance:SetPoint("TOPRIGHT", J.rewardsPanel, "BOTTOMRIGHT", 0, -12); J.entrance:SetSize(right, 116)
    J.entranceText = TextBlock(J.entrance.body, 14)
    J.questsPanel = UI.Card(J.overviewBody, "Dungeon quests", "reminders", "View quests", function() SetTab("quests") end)
    J.questsPanel:SetPoint("TOPLEFT", J.about, "BOTTOMLEFT", 0, -12); J.questsPanel:SetSize(left, 102)
    J.questSummary = TextBlock(J.questsPanel.body, 13)

    J.tabBuilders = {}
    -- Encounters: choose a wing and inspect a single encounter at a time.
    J.tabBuilders.bosses = function()
        local P = J.panels.bosses
        local bossW = 250
        J.wings = UI.Dropdown(P, 0, 0, bossW, function() return J.wing and J.wing.name or "All wings" end, function()
            local entries = { { text = "All wings", checked = J.wing == nil, action = function() J.wing = nil; J.Paint() end } }
            for _, wing in ipairs(J.selected and J.selected.wings or {}) do
                entries[#entries + 1] = { text = wing.name, checked = J.wing == wing, action = function() J.wing = wing; J.Paint() end }
            end
            return entries
        end, "Wings")
        J.bossList = UI.List(P, 0, 34, bossW, ph - 34, { rowHeight = 64,
            build = function(row)
                row.medal = row:CreateTexture(nil, "ARTWORK"); row.medal:SetSize(40, 40); row.medal:SetPoint("LEFT", 6, 0)
                row.name = TextBlock(row, 14, true); row.name:SetPoint("TOPLEFT", 53, -6)
                row.name:SetSize(bossW - 81, 35)
                row.flag = UI.Text(row, 13, false, UI.MUTED); row.flag:SetPoint("BOTTOMLEFT", 53, 7); row.flag:SetPoint("RIGHT", -24, 0)
                row.status = row:CreateTexture(nil, "OVERLAY"); row.status:SetSize(18, 18); row.status:SetPoint("RIGHT", -4, 0)
                UI.Tip(row, function(self) return self.data and self.data.name end, function(self)
                    local member = self.medal.encounterMember
                    if member then return "Portrait · " .. member end
                end)
            end,
            paint = function(row, boss)
                local killed = A.Runs.BossKill(J.bossRun, boss)
                BossPicture(row.medal, boss)
                UI.Set(row.name, boss.name); row.name:SetTextColor(unpack(killed and UI.MUTED or UI.IVORY))
                row.flag:SetText(killed and "Defeated" or A.Content.EncounterStatus(boss))
                row.status:SetShown(killed ~= nil and killed ~= false); row.status:SetTexture(UI.DONE)
            end,
            selected = function(boss) return boss == J.boss end,
            click = function(boss) J.boss = boss; J.Paint() end })
        J.bossScroll, J.bossBody = ScrollPane(P, w - bossW - 12, ph)
        J.bossScroll:SetPoint("TOPLEFT", bossW + 12, 0)
        local detailW = w - bossW - 36
        J.bossCard = UI.Card(J.bossBody, "Encounter", nil, "View boss loot", function()
            if J.selected and J.boss then J.lootBossKey = J.boss.key; SetTab("loot") end
        end)
        J.bossCard:SetPoint("TOPLEFT"); J.bossCard:SetSize(detailW, 270)
        J.bossPortrait = J.bossCard.body:CreateTexture(nil, "ARTWORK")
        J.bossPortrait:SetPoint("TOPLEFT"); J.bossPortrait:SetSize(106, 106)
        J.bossNote = TextBlock(J.bossCard.body, 14)
        J.bossState = TextBlock(J.bossCard.body, 12, false, UI.GOLD)
        J.roleTips = {}
        for i, role in ipairs({ { "tank", "TANK", "Tank" }, { "healer", "HEALER", "Healer" }, { "dps", "DAMAGER", "Damage" } }) do
            local f = CreateFrame("Frame", nil, J.bossCard.body)
            f:SetSize(detailW - 24, 26)
            f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetSize(24, 24); f.icon:SetPoint("TOPLEFT"); f.icon:SetTexture(UI.RoleBadge(role[2]))
            f.label = TextBlock(f, 13, true, UI.GOLD)
            f.text = TextBlock(f, 13)
            f.key, f.caption = role[1], role[3]
            J.roleTips[i] = f
        end
        J.bossLootTitle = TextBlock(J.bossCard.body, 15, true, UI.GOLD)
        J.bossLoot = {}
        for i = 1, math.min(8, math.floor((detailW - 24) / 48)) do J.bossLoot[i] = UI.ItemIcon(J.bossCard.body, 42) end
        J.bossLootNone = TextBlock(J.bossCard.body, 13, false, UI.MUTED)
        J.bossProv = TextBlock(J.bossCard.body, 12, false, UI.MUTED)
    end
    -- Loot tab
    J.tabBuilders.loot = function()
        local P = J.panels.loot
        J.lootBoss = UI.Dropdown(P, 0, 0, 220, function()
            for _, b in ipairs(J.selected and J.selected.bosses or {}) do if b.key == J.lootBossKey then return b.name end end
            return "All bosses"
        end, function()
            local entries = { { text = "All bosses", checked = J.lootBossKey == nil, action = function() J.lootBossKey = nil; J.Paint() end } }
            for _, b in ipairs(J.selected and J.selected.bosses or {}) do
                entries[#entries + 1] = { text = b.name, checked = J.lootBossKey == b.key, action = function() J.lootBossKey = b.key; J.Paint() end }
            end
            return entries
        end, "Boss")
        J.lootMine = UI.Segment(P, "Hide incompatible", 230, 0, 144, function() J.lootUsable = not J.lootUsable; J.lootMine:Select(J.lootUsable); J.Paint() end)
        J.lootCount = UI.Text(P, 13, false, UI.MUTED); J.lootCount:SetPoint("TOPRIGHT", -4, -6); J.lootCount:SetJustifyH("RIGHT"); J.lootCount:SetWidth(140)
        local credit = UI.Text(P, 12, false, UI.MUTED); credit:SetPoint("TOPLEFT", 386, -7); credit:SetWidth(math.max(80, w - 536))
        credit:SetText("Drops: ForeverDB.net")
        J.loot = UI.List(P, 0, 34, w, ph - 34, { rowHeight = 51,
            build = function(row) LR.Build(row, w - 14, true) end,
            paint = function(row, d) LR.Paint(row, d, true) end })
    end
    -- Quests tab
    J.tabBuilders.quests = function()
        local workspace = J.panels.quests
        workspace:SetParent(host)
        workspace:ClearAllPoints(); workspace:SetPoint("TOPLEFT", 0, -contentTop); workspace:SetSize(W.CONTENT_W, ph)
        J.questWorkspace = workspace
        local w, ph = W.CONTENT_W, ph - 50
        local qw = math.floor((w - 12) * .63)
        local summary = UI.Panel(workspace, "walnut"); summary:SetPoint("TOPLEFT"); summary:SetSize(w, 42)
        local icon = summary:CreateTexture(nil, "ARTWORK"); icon:SetPoint("LEFT", 11, 0); icon:SetSize(24, 24)
        UI.Icon(icon, "quests", 24)
        J.questTotal = UI.Text(summary, 17, true); J.questTotal:SetPoint("LEFT", 40, 0)
        J.questCountChips = {}
        for i, state in ipairs(QUEST_STATES) do
            local color, art = state[4], state[5]
            local key, heading = state[1], state[2]
            local group = UI.Segment(summary, "", nil, nil, 94, function()
                J.questCollapsed[key] = false
                J.questQuery, J.questReset, J.questFocusState = "", true, key
                J.questSearch:SetText("")
                J.questSearch:ClearFocus()
                if key == "complete" then J.questShowCompleted = true end
                J.ShowQuestTree(false)
            end)
            group:SetHeight(31)
            local mark = group:CreateTexture(nil, "OVERLAY", nil, 6); mark:SetPoint("LEFT", 7, 0); mark:SetSize(19, 19); mark:SetTexture(art)
            local label = UI.Text(group, 14, "strong", color); label:SetPoint("LEFT", 31, 0)
            group.label = label
            UI.Tip(group, heading, "Open this section in the checklist.")
            J.questCountChips[i] = group
        end
        local P = CreateFrame("Frame", nil, workspace); P:SetPoint("TOPLEFT", 0, -50); P:SetSize(w, ph)
        J.questWorkspaceHeading = UI.Text(P, 23, true); J.questWorkspaceHeading:SetPoint("TOPLEFT", 9, -2)
        local tree = { cards = {}, nodes = {}, strokes = {}, arrows = {} }
        J.questTree = tree
        J.questListToggle = UI.Segment(P, "Checklist", qw - 237, 0, 104, function() J.ShowQuestTree(false) end)
        J.questTreeToggle = UI.Segment(P, "Quest Journey", qw - 127, 0, 127, function() J.ShowQuestTree(true) end)
        UI.Tip(J.questTreeToggle, "Quest Journey", function()
            return tree.available and "Follow the selected quest's stated prerequisites and follow-ups."
                or "This quest has no documented links."
        end)
        J.questSearch = UI.Edit(P, 0, 34, qw - 136, "Search quests or people", function(text)
            J.questQuery = text or ""; J.questReset = true; J.Paint()
        end)
        J.questCompleted = UI.Segment(P, "Show completed", qw - 130, 34, 130, function()
            J.questShowCompleted = not J.questShowCompleted; J.questReset = true; J.Paint()
        end)
        UI.Tip(J.questCompleted, "Completed quests", "Change whether completed quests appear in the checklist.")
        J.quests, J.questListBody = ScrollPane(P, qw, ph - 66)
        J.quests:SetPoint("TOPLEFT", 0, -66)
        J.questCards, J.questCollapsed = {}, { unavailable = true }
        J.questListEmpty = TextBlock(J.questListBody, 14, true, UI.MUTED)
        tree.legend = CreateFrame("Frame", nil, P)
        tree.legend:SetPoint("TOPLEFT", 0, -35)
        tree.legend:SetSize(qw, 24)
        local function Legend(x, label, color, lineHeight)
            local line = R.Look.Solid(tree.legend, "ARTWORK", color, 1)
            line:SetPoint("LEFT", x, 0); line:SetSize(20, lineHeight)
            local text = UI.Text(tree.legend, 13, false, UI.IVORY)
            text:SetPoint("LEFT", x + 26, 0)
            text:SetText(label)
        end
        Legend(9, "Required", UI.GOLD, 2)
        Legend(119, "Follow-up", UI.MUTED, 1)
        tree.scroll, tree.body = ScrollPane(P, qw, ph - 60)
        tree.scroll:SetPoint("TOPLEFT", 0, -60)
        tree.scroll:Hide(); tree.legend:Hide()
        tree.back = UI.Button(P, "Earlier", qw - 169, 34, 79, 24, function() J.PageQuestJourney(-1) end)
        tree.forward = UI.Button(P, "Later", qw - 83, 34, 83, 24, function() J.PageQuestJourney(1) end)
        local view = UI.Panel(P, "espresso"); view:SetPoint("TOPLEFT", 0, -61); view:SetSize(qw, ph - 61)
        view:SetFrameLevel(tree.scroll:GetFrameLevel() - 1)
        tree.well = view
        tree.art = UI.Banner(view)
        tree.art:SetPoint("TOPLEFT", 3, -3); tree.art:SetSize(qw - 6, ph - 67); tree.art:SetAlpha(.24)
        J.questScroll, J.questBody = ScrollPane(P, w - qw - 12, ph)
        J.questScroll:SetPoint("TOPLEFT", qw + 12, 0)
        J.quest = UI.Card(J.questBody, "", "quests", nil, nil, true)
        J.quest:SetSize(w - qw - 36, 206); J.quest:SetPoint("TOPLEFT")
        J.quest.icon:SetSize(32, 32)
        J.quest.title:ClearAllPoints(); J.quest.title:SetPoint("TOPLEFT", 50, -8)
        J.quest.title:SetWordWrap(true); J.quest.title:SetJustifyV("TOP"); J.quest.title:SetTextColor(unpack(UI.GOLD))
        J.questStatus = TextBlock(J.quest.body, 15, "strong", UI.GOLD)
        J.questLevels = TextBlock(J.quest.body, 14, false, UI.MUTED)
        J.questProgress = UI.Progress(J.quest.body, 140, 8)
        J.nextCard = UI.Panel(J.quest.body, "card")
        local nextMark = J.nextCard:CreateTexture(nil, "ARTWORK"); nextMark:SetPoint("TOPLEFT", 10, -9); nextMark:SetSize(25, 25)
        UI.Icon(nextMark, "overview", 25)
        J.questDestination = J.nextCard:CreateTexture(nil, "ARTWORK")
        J.questDestination:SetPoint("TOPRIGHT", -10, -10); J.questDestination:SetSize(34, 34)
        J.questNextTitle = TextBlock(J.nextCard, 14, "strong", UI.GOLD)
        J.questNext = TextBlock(J.nextCard, 17, true, UI.IVORY)
        J.questTravelHint = TextBlock(J.nextCard, 14, false, UI.MUTED)
        J.questTravelStatus = TextBlock(J.quest.body, 13, false, UI.GOLD)
        J.questStepButton = UI.Button(J.nextCard, "View prior quest", nil, nil, 146, 28, function(self)
            J.OpenQuestStep(self.entry, J.questTree.active)
        end, "confirmation")
        UI.Tip(J.questStepButton, "Open prerequisite", "View the quest you can work on next.")
        J.questWaypointButton = UI.Button(J.nextCard, "Navigate", nil, nil, 196, 28, function(self)
            if self.step and self.step.entry then return J.OpenQuestStep(self.step.entry, J.questTree.active) end
            if self.sourceItem then
                W.argument = { instance = J.selected.id, tab = "quests", questID = J.questID, questTree = J.questTree.active }
                return W.Open("loot", { item = self.sourceItem, instance = J.selected.id, reset = true })
            end
            J.ActivateQuestGuidance(self.point, self.destination, self.mode == "switch" and "switch")
        end, "confirmation")
        UI.Tip(J.questWaypointButton, function(self) return self:GetText() end, function(self)
            return self.step and self.step.entry and "View the quest needed before this one."
                or self.sourceItem and "View the recorded loot source for this quest starter."
                or self.mode == "switch" and "Replace the current TwichUI route with this quest destination. Personal map waypoints are kept."
                or "Mark this quest destination and start TwichUI navigation where supported. Personal map waypoints are kept."
        end)
        J.questMapButton = UI.Button(J.nextCard, "Map", nil, nil, 48, 28, function(self)
            J.ViewQuestMap(self.point)
        end)
        UI.Tip(J.questMapButton, "View on the world map", "Open the destination's map and keep your existing route and waypoints.")
        J.questCancelButton = UI.Button(J.quest.body, "Cancel guidance", nil, nil, 121, 26, function()
            local ok, why = J.CancelQuestWaypoint()
            J.questTravelFeedback = ok and "Quest guidance cleared." or J.QuestNavigationFeedback(false, why)
            J.Paint()
        end)
        J.questLogButton = UI.Button(J.quest.body, "Open quest log", nil, nil, 124, 24, function(self)
            if self.questID and QuestMapFrame_OpenToQuestDetails and not (InCombatLockdown and InCombatLockdown()) then
                pcall(QuestMapFrame_OpenToQuestDetails, self.questID)
            end
        end)
        J.questChain = {}
        J.questChainTitle = TextBlock(J.quest.body, 16, true, UI.GOLD)
        J.questPrereq = UI.Segment(J.quest.body, "Prerequisites & details", nil, nil, 172, function()
            J.questDetailsOpen = not J.questDetailsOpen; J.Paint()
        end)
        J.questGoalsTitle = TextBlock(J.quest.body, 15, true, UI.GOLD)
        J.questGoal = TextBlock(J.quest.body, 14)
        J.questObjectives = {}
        J.questNeeds = TextBlock(J.quest.body, 14)
        local function LocationCard()
            local card = UI.Panel(J.quest.body, "espresso")
            card.title = TextBlock(card, 14, true, UI.GOLD)
            card.location = TextBlock(card, 14, false, UI.IVORY)
            card.portrait = card:CreateTexture(nil, "ARTWORK")
            card.portrait:SetPoint("TOPLEFT", 8, -9); card.portrait:SetSize(34, 34)
            card.hint = UI.Text(card, 12, "strong", UI.GOLD)
            card.hint:SetPoint("TOPRIGHT", -9, -8)
            local hit = CreateFrame("Button", nil, card)
            hit:SetAllPoints()
            hit:SetFrameLevel(card:GetFrameLevel() + 1)
            hit:SetScript("OnClick", function(self)
                if self.mode == "map" then J.ViewQuestMap(self.point)
                elseif self.mode then J.ActivateQuestGuidance(self.point, self.destination, "mark") end
            end)
            local highlight = R.Look.Solid(hit, "HIGHLIGHT", { .85, .61, .23 }, .15); highlight:SetAllPoints()
            UI.Tip(hit, function(self) return self.headline end, function(self)
                return self.mode and "Show or mark this location. Current guidance and personal waypoints are kept."
                    or self.disabledReason
            end)
            card.hit = hit
            return card
        end
        J.questPickupCard, J.questTurnInCard = LocationCard(), LocationCard()
        J.questRewardHeading = TextBlock(J.quest.body, 17, true, UI.GOLD)
        J.questRewardMeta = TextBlock(J.quest.body, 14)
        J.questRewardCost = TextBlock(J.quest.body, 14, "strong", UI.AMBER)
        J.questRewardPurpose = TextBlock(J.quest.body, 14, "strong", UI.GREEN)
        J.questRewardTitle = TextBlock(J.quest.body, 15, true, UI.GOLD)
        J.questChoiceTitle = TextBlock(J.quest.body, 15, true, UI.GOLD)
        J.questRewards = {}
        J.questSource = TextBlock(J.quest.body, 12, false, UI.MUTED)
    end
    -- Map tab
    J.tabBuilders.map = function()
        local P = J.panels.map
        J.map = { tiles = {}, fullWidth = w, zoom = 1, panX = 0, panY = 0 }
        J.map.view = CreateFrame("Frame", nil, P); J.map.view:SetPoint("TOPLEFT", 0, -64); J.map.view:SetSize(w, ph - 66)
        J.map.bg = R.Look.Solid(J.map.view, "BACKGROUND", { .06, .045, .035 }, 1); J.map.bg:SetAllPoints()
        J.map.viewport = CreateFrame("Frame", nil, J.map.view)
        J.map.viewport:SetPoint("TOPLEFT"); J.map.viewport:SetPoint("BOTTOMRIGHT", -40, 0)
        J.map.viewport:SetClipsChildren(true)
        J.map.page = CreateFrame("Frame", nil, J.map.viewport); J.map.page:SetSize(ART_W, ART_H)
        J.map.atlasTexture = J.map.page:CreateTexture(nil, "ARTWORK")
        J.map.atlasTexture:SetAllPoints(); J.map.atlasTexture:Hide()
        J.map.openAtlasBoss = function(key) W.Open("journal", { instance = J.selected.id, tab = "bosses", boss = key }) end
        for i = 1, 12 do J.map.tiles[i] = J.map.page:CreateTexture(nil, "ARTWORK") end
        J.map.playerPin = A.Cartography.PlayerMarker(J.map.viewport, J.map.page)
        local mapView = J.map
        mapView.onPosition = function(sample) PaintPlayerMarker(mapView, sample) end
        mapView.view:HookScript("OnShow", function() WatchPlayerMarker(mapView) end)
        mapView.view:HookScript("OnHide", function()
            mapView.view:SetScript("OnUpdate", nil)
            WatchPlayerMarker(mapView)
        end)
        mapView.viewport:SetScript("OnSizeChanged", function() LayoutChart(mapView) end)
        mapView.view:EnableMouse(true)
        mapView.view:EnableMouseWheel(true)
        local function Pointer()
            local x, y = GetCursorPosition()
            local scale = mapView.view:GetEffectiveScale()
            return x / scale, y / scale
        end
        mapView.view:SetScript("OnMouseWheel", function(_, delta)
            local x, y = Pointer()
            local cx, cy = mapView.viewport:GetCenter()
            A.Cartography.Zoom(mapView, delta, cx and x - cx, cy and y - cy)
            LayoutChart(mapView)
        end)
        mapView.view:SetScript("OnMouseDown", function(view, button)
            if button ~= "LeftButton" or mapView.tank and mapView.tank.mapClick:IsShown() then return end
            local lastX, lastY = Pointer()
            view:SetScript("OnUpdate", function(self)
                if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then self:SetScript("OnUpdate", nil); return end
                local x, y = Pointer()
                if x == lastX and y == lastY then return end
                mapView.panX, mapView.panY = mapView.panX + x - lastX, mapView.panY + y - lastY
                LayoutChart(mapView)
                lastX, lastY = x, y
            end)
        end)
        mapView.view:SetScript("OnMouseUp", function(view) view:SetScript("OnUpdate", nil) end)
        local controls = CreateFrame("Frame", nil, mapView.view)
        controls:SetPoint("TOPRIGHT", -3, -3); controls:SetSize(34, 126)
        local function Zoom(delta)
            A.Cartography.Zoom(mapView, delta)
            LayoutChart(mapView)
        end
        mapView.zoomIn = UI.Button(controls, "+", 1, 0, 32, 28, function() Zoom(1) end)
        mapView.zoomOut = UI.Button(controls, "−", 1, 31, 32, 28, function() Zoom(-1) end)
        mapView.fit = UI.Button(controls, "Fit", 1, 62, 32, 28, function()
            mapView.zoom, mapView.panX, mapView.panY = 1, 0, 0
            LayoutChart(mapView)
        end)
        mapView.center = UI.IconButton(controls, R.PATH .. [[media\textures\maptool-navigate]], 29, function()
            mapView.positionFloorHeld, mapView.positionFloorState = false, nil
            if not mapView.playerX and mapView.positionBindings then
                local position = A.DungeonPosition
                local sample = position.Snapshot()
                local floor = position.MatchFloor(sample, mapView.positionBindings)
                if floor and ShowPlayerFloor(mapView, floor) then PaintPlayerMarker(mapView, sample) end
            end
            if mapView.playerX then
                A.Cartography.Center(mapView, mapView.page, mapView.playerX, mapView.playerY)
                LayoutChart(mapView)
            else
                mapView.fit:Click()
            end
        end)
        mapView.center:SetPoint("TOPLEFT", 2, -93)
        UI.Tip(mapView.fit, "Fit the floor", "Zoom out farther to see the full illustration.")
        UI.Tip(mapView.center, "Center on player", "Requires an exact live position on this floor.")
        local pin = CreateFrame("Frame", nil, J.map.page)
        pin:SetSize(42, 42); pin:EnableMouse(true); pin:Hide()
        local pinArt = pin:CreateTexture(nil, "OVERLAY")
        pinArt:SetAllPoints(); pinArt:SetTexture(R.MapPlaces.Art("dungeon"))
        pin.art = pinArt
        UI.Tip(pin, function()
            if pin.source == "openmap" then return "Approximate approach" end
            return J.selected and J.selected.kind == "raid" and "Raid entrance" or "Dungeon entrance"
        end, function()
            local text = J.selected and J.selected.entrance or ""
            return pin.source == "openmap" and (text .. "\nOpenMap reference") or text
        end)
        J.map.entrancePin = pin
        local function FloorName(floor, i)
            return floor and floor[2] and floor[2] ~= "" and floor[2] or ("Floor " .. i)
        end
        J.map.select = UI.Dropdown(P, 0, 0, 226, function()
            local floors, i = J.map.data and J.map.data.floors, J.floor or 1
            return FloorName(floors and floors[i], i)
        end, function()
            local entries = {}
            for i, floor in ipairs(J.map.data and J.map.data.floors or {}) do
                entries[#entries + 1] = { text = FloorName(floor, i), checked = J.floor == i, action = function()
                    J.map.positionFloorHeld, J.map.positionFloorState, J.map.showingPlayerFloor = true, nil, false
                    J.floor = i; PaintMap(J.selected); RefreshRoute(J.selected)
                end }
            end
            return entries
        end, "Dungeon map floors")
        J.map.mode = UI.Button(P, "Show entrance map", 0, 0, 179, 27, function()
            J.map.approachRequested = not J.map.approachRequested
            PaintMap(J.selected)
            RefreshRoute(J.selected)
        end)
        J.map.caption = UI.Text(P, 13, false, UI.IVORY, true); J.map.caption:SetPoint("TOPLEFT", 2, -31); J.map.caption:SetWidth(w - 4); J.map.caption:SetHeight(30)
        J.map.toggle = UI.Button(P, "Preview boss order", 0, 0, 170, 27, function() J.SetRoutePreview(not J.map.previewRequested) end)
        J.map.tankToggle = UI.Button(P, "Dungeon Routes", 178, 0, 138, 27, function() J.SetTankAssist(not J.map.tankRequested) end)
        J.map.route = UI.Button(P, "Entrance & location", w - 156, 0, 156, 27, function(self)
            if self.atlasFloor then A.Routing.ShowPopout(J.selected, self.atlasFloor)
            elseif self.approachMap then OpenWorldMap(self.approachMap) else SetTab("overview") end
        end)
        J.map.empty = UI.Empty(P, w, ph, "mapsNavigation"); J.map.empty:SetPoint("TOPLEFT")
    end
    -- Preparation tab
    J.tabBuilders.prep = function()
        local P = J.panels.prep
        J.prepScroll, J.prepBody = ScrollPane(P, w, ph)
        J.prepCard = UI.Card(J.prepBody, "Before you go", "reminderShow", "Open Readiness", function() if J.selected then W.Open("readiness", { instance = J.selected.id }) end end)
        J.prepCard:SetPoint("TOPLEFT"); J.prepCard:SetSize(w - 24, 220)
        J.prepText = TextBlock(J.prepCard.body, 14)
        local supplyW = math.floor((w - 36) * .56)
        local checkW = w - 36 - supplyW
        J.prepSupplies = UI.Card(J.prepBody, "Suggested supplies", "supplies")
        J.prepSupplies:SetPoint("TOPLEFT", J.prepCard, "BOTTOMLEFT", 0, -12); J.prepSupplies:SetSize(supplyW, 230)
        J.prepNoSupplies = TextBlock(J.prepSupplies.body, 13, false, UI.MUTED)
        J.prepSupplyRows = {}
        for i = 1, 7 do
            local row = UI.Panel(J.prepSupplies.body, "espresso")
            row:SetPoint("TOPLEFT", 0, -(i - 1) * 39); row:SetSize(supplyW - 24, 36)
            row.icon = UI.ItemIcon(row, 26); row.icon:SetPoint("LEFT", 5, 0)
            row.name = UI.Text(row, 13); row.name:SetPoint("TOPLEFT", 38, -4); row.name:SetWidth(supplyW - 69)
            row.status = UI.Text(row, 12, false, UI.MUTED); row.status:SetPoint("TOPLEFT", 38, -20); row.status:SetWidth(supplyW - 69)
            J.prepSupplyRows[i] = row
        end
        J.prepChecks = UI.Card(J.prepBody, "Preparation status", "readiness")
        J.prepChecks:SetPoint("TOPRIGHT", J.prepCard, "BOTTOMRIGHT", 0, -12); J.prepChecks:SetSize(checkW, 160)
        J.prepPercent = TextBlock(J.prepChecks.body, 19, true, UI.GOLD)
        J.prepBar = UI.Progress(J.prepChecks.body, checkW - 24, 8); J.prepBar:SetPoint("TOPLEFT", 0, -29)
        J.prepCheckText = TextBlock(J.prepChecks.body, 13)
        J.prepKeys = UI.Card(J.prepBody, "Keys & attunements", "mapsNavigation")
        J.prepKeys:SetPoint("TOPRIGHT", J.prepChecks, "BOTTOMRIGHT", 0, -12); J.prepKeys:SetSize(checkW, 100)
        J.prepKeysText = TextBlock(J.prepKeys.body, 13)
    end
    -- History tab
    J.tabBuilders.history = function()
        local P = J.panels.history
        J.historyHeader = UI.Card(P, "Recorded adventures", "diagTimeline", "Run History", function() W.Open("history", { instance = J.selected and J.selected.id }) end)
        J.historyHeader:SetPoint("TOPLEFT"); J.historyHeader:SetSize(w, 42)
        J.history = UI.List(P, 0, 49, w, ph - 49, { rowHeight = 42,
            build = function(row)
                row.when = UI.Text(row, 12, false, UI.MUTED); row.when:SetPoint("LEFT", 10, 0); row.when:SetWidth(96)
                row.state = UI.Text(row, 13); row.state:SetPoint("LEFT", 110, 0); row.state:SetWidth(180)
                row.time = UI.Text(row, 12, false, UI.MUTED); row.time:SetPoint("LEFT", 296, 0); row.time:SetWidth(70)
                row.gold = UI.Text(row, 12, false, UI.MUTED); row.gold:SetPoint("LEFT", 370, 0); row.gold:SetWidth(100)
                row.deaths = UI.Text(row, 12, false, UI.MUTED); row.deaths:SetPoint("LEFT", 474, 0); row.deaths:SetWidth(80)
                row.char = UI.Text(row, 12, false, UI.MUTED); row.char:SetPoint("LEFT", 558, 0); row.char:SetPoint("RIGHT", -8, 0)
            end,
            paint = function(row, run)
                row.when:SetText(UI.Date(run.started))
                local killed, required, _, extra = A.Runs.Progress(run)
                row.state:SetText((run.state == "active" and "In progress" or run.state == "complete" and "Complete" or run.state == "partial" and "Partial clear" or "Left early")
                    .. (required > 0 and (" · " .. killed .. "/" .. required) or "") .. (extra > 0 and (" +" .. extra) or ""))
                row.time:SetText(UI.Duration(A.Runs.Elapsed(run)))
                row.gold:SetText(UI.Money(run.gold) .. " looted")
                row.deaths:SetText(run.deaths .. (run.deaths == 1 and " death" or " deaths"))
                UI.Set(row.char, (run.char or ""):match("^(.-) %- ") or run.char)
            end,
            click = function(run) W.Open("history", { run = run.id }) end })
        J.historyEmpty = UI.Empty(P, w, 220, "diagTimeline"); J.historyEmpty:SetPoint("TOPLEFT", 0, -49); J.historyEmpty:Hide()
    end
    SetTab("overview")
end

local function LiveObjectives(id)
    if type(id) ~= "number" or not (C_QuestLog and C_QuestLog.GetQuestObjectives) then return nil end
    local ok, entries = pcall(C_QuestLog.GetQuestObjectives, id)
    entries = ok and A.Ids.Plain(entries)
    if type(entries) ~= "table" then return nil end
    local objectives, lines, finished = {}, {}, 0
    for i = 1, math.min(#entries, 30) do
        local data = A.Ids.Plain(entries[i])
        local label = type(data) == "table" and A.Ids.Plain(data.text)
        if type(label) == "string" and label ~= "" then
            local done = A.Ids.Plain(data.finished) == true
            local have = A.Store.Int(A.Ids.Plain(data.numFulfilled), 0, 1000000)
            local need = A.Store.Int(A.Ids.Plain(data.numRequired), 1, 1000000)
            objectives[#objectives + 1] = { label = label, done = done, have = have, need = need }
            lines[#lines + 1] = label
            if done then finished = finished + 1 end
        end
    end
    if #objectives > 0 then return table.concat(lines, "\n"), objectives, finished end
end

function J.QuestProgressText(quest)
    local objectives = quest.objectives
    if not objectives then return nil end
    local first = objectives[1]
    if #objectives == 1 and first.have and first.need and first.need > 1 then
        return ("%d/%d"):format(first.have, first.need)
    end
    return ("%d/%d objectives"):format(quest.objectivesDone, #objectives)
end

function J.QuestProgress(quest)
    local objectives = quest.objectives
    if not objectives or #objectives == 0 then return nil end
    local first = objectives[1]
    if #objectives == 1 and first.have and first.need then
        return first.done and 1 or math.min(1, first.have / first.need)
    end
    return (quest.objectivesDone or 0) / #objectives
end

local function QuestCall(fn, ...)
    if not fn then return nil end
    local ok, a, b, c, d, e, f = pcall(fn, ...)
    if ok then return A.Ids.Plain(a), A.Ids.Plain(b), A.Ids.Plain(c), A.Ids.Plain(d), A.Ids.Plain(e), A.Ids.Plain(f) end
end

local function QuestLogState(id, entry)
    local log = C_QuestLog
    if not id then return entry and (entry.complete and "turnin" or "active") or nil end
    if entry and entry.complete or QuestCall(log and log.ReadyForTurnIn, id) == true then return "turnin" end
    if entry or QuestCall(log and log.IsOnQuest, id) == true then return "active" end
end

local function QuestRewards(id, q)
    local function FromLog(countFn, infoFn)
        if not id then return nil end
        local items = {}
        local count = QuestCall(countFn, id)
        if type(count) ~= "number" or count < 1 then return nil end
        for i = 1, math.min(count, 20) do
            local _, _, amount, _, _, item = QuestCall(infoFn, i, id)
            if type(item) == "number" then items[#items + 1] = { item, amount } end
        end
        if #items == count then return items end
    end
    local fixed = FromLog(GetNumQuestLogRewards, GetQuestLogRewardInfo)
    local choices = FromLog(GetNumQuestLogChoices, GetQuestLogChoiceInfo)
    local fallback = {}
    if not (fixed or choices or q.fixed or q.choices) then
        for _, item in ipairs(q.rewards or {}) do fallback[#fallback + 1] = { item, 1 } end
    end
    return fixed or q.fixed or fallback, choices or q.choices or {}, fixed ~= nil, choices ~= nil
end
J.QuestRewards = QuestRewards

local function ValidPoint(point)
    if type(point) ~= "table" then return false end
    local map, x, y = unpack(point)
    return type(map) == "number" and map >= 1 and map % 1 == 0 and type(x) == "number" and x >= 0 and x <= 1
        and type(y) == "number" and y >= 0 and y <= 1 and (x ~= 0 or y ~= 0)
end

local QUEST_PIN_TAG = "adventurequest:target"
local QUEST_NAV_SOURCE = "adventure-quest"
local questTravel

local function SamePoint(a, b)
    return ValidPoint(a) and ValidPoint(b) and a[1] == b[1]
        and math.abs(a[2] - b[2]) <= .0001 and math.abs(a[3] - b[3]) <= .0001
end

local function NativePoint()
    if not (C_Map and C_Map.GetUserWaypoint) then return nil, false end
    local ok, value = pcall(C_Map.GetUserWaypoint)
    if not ok then return nil, false end
    value = A.Ids.Plain(value)
    if value == nil then
        return nil, not C_Map.HasUserWaypoint or QuestCall(C_Map.HasUserWaypoint) == false
    end
    if type(value) ~= "table" then return nil, false end
    local pos = A.Ids.Plain(value.position)
    if type(pos) ~= "table" then return nil, false end
    local x, y = QuestCall(pos.GetXY, pos)
    local point = { A.Ids.Plain(value.uiMapID), x or A.Ids.Plain(pos.x), y or A.Ids.Plain(pos.y) }
    return ValidPoint(point) and point or nil, ValidPoint(point)
end

local function NativeMatches(requested, actual)
    if SamePoint(requested, actual) then return true end
    if not (ValidPoint(requested) and actual and C_Map and C_Map.GetUserWaypointPositionForMap) then return false end
    local pos = QuestCall(C_Map.GetUserWaypointPositionForMap, requested[1])
    if type(pos) ~= "table" then return false end
    local x, y = QuestCall(pos.GetXY, pos)
    return SamePoint(requested, { requested[1], x or A.Ids.Plain(pos.x), y or A.Ids.Plain(pos.y) })
end

local function CanPlaceNative(point)
    return C_Map and C_Map.GetUserWaypoint and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates
        and QuestCall(C_Map.CanSetUserWaypointOnMap, point[1]) == true
end

local function CanPlacePin(point)
    local pins = R.Pins
    return pins and R:Enabled("partyPins") and pins.ValidMap(point[1])
end

local function PlacePin(point, name)
    if not CanPlacePin(point) then return nil end
    local pins = R.Pins
    local fields = { map = point[1], x = pins.Quantize(point[2]), y = pins.Quantize(point[3]), name = name, guide = QUEST_PIN_TAG }
    pins.guideNames[QUEST_PIN_TAG] = "Adventure Center quest destination"
    local prior = pins.GuidePins(QUEST_PIN_TAG)
    local pin
    for i = #prior, 1, -1 do
        local candidate = prior[i]
        if not pins.IsKept(candidate) and pins.UpdateLocal(candidate.id, fields) then
            pin = pins.FindLocal(candidate.id)
            break
        end
    end
    if not pin then pin = pins.AddLocal(fields) end
    if pin and pin.map == fields.map and pin.x == fields.x and pin.y == fields.y then return pin.id end
end

local function CurrentQuestRoute(point)
    local nav = R.Nav
    local snap = nav and nav.Snapshot and nav.Snapshot()
    local dest = snap and snap.dest
    if dest and dest.source == QUEST_NAV_SOURCE and SamePoint(point, { dest.map, dest.x, dest.y }) then return snap end
end

local function NavigationAt(point)
    local nav = R.Nav
    if not (nav and nav.CanNavigate and nav.StartAt and nav.CanNavigate(unpack(point))) then return end
    local snap = nav.Snapshot and nav.Snapshot()
    local dest = snap and snap.dest
    return nav, dest ~= nil and dest.source ~= QUEST_NAV_SOURCE
end

local function CanReplaceNativePoint(point, markOnly)
    local native, readable = NativePoint()
    if not readable or native and not (questTravel and SamePoint(native, questTravel.native)) then return false end
    local tracked = native and QuestCall(C_SuperTrack and C_SuperTrack.IsSuperTrackingUserWaypoint) == true
    return (not markOnly or not tracked or SamePoint(native, point)) and CanPlaceNative(point)
end

local function CanMarkQuestLocation(point)
    return CanPlacePin(point) or CanReplaceNativePoint(point, true)
end

function J.QuestWaypointMode(point, markOnly)
    if not ValidPoint(point) then return nil end
    if not markOnly then
        local nav, inUse = NavigationAt(point)
        if nav then return inUse and "switch" or "navigate" end
    end
    if CanPlacePin(point) then return "pin" end
    if CanReplaceNativePoint(point, markOnly) then return "native" end
end

function J.CanViewQuestMap(point)
    return ValidPoint(point) and C_Map and type(C_Map.OpenWorldMap) == "function"
        and type(QuestCall(C_Map.GetMapInfo, point[1])) == "table"
end

function J.ViewQuestMap(point)
    return J.CanViewQuestMap(point) and OpenWorldMap(point[1]) or false
end

-- The route belongs to the player. Adventure Center may replace its own native waypoint,
-- while a waypoint from the player or another addon remains at its original location.
function J.QuestWaypoint(point, name, intent)
    if not ValidPoint(point) then return false, "unavailable" end
    if InCombatLockdown and InCombatLockdown() then return false, "combat" end
    local map, x, y = unpack(point)
    local old = questTravel
    local result = { point = { map, x, y }, name = name, pin = PlacePin(point, name) }
    local nav, inUse = NavigationAt(point)
    result.keptRoute = inUse and intent ~= "switch"
    if old and CurrentQuestRoute(old.routePoint) then result.routePoint = old.routePoint end
    local native, readable = NativePoint()
    local ours = old and SamePoint(native, old.native)
    local super = C_SuperTrack
    local trackingOurs = ours and QuestCall(super and super.IsSuperTrackingUserWaypoint) == true
    local keepTracked = (intent == "mark" or result.keptRoute) and trackingOurs and not SamePoint(native, point)
    result.keptNative = readable and native ~= nil and (not ours or keepTracked)
    if keepTracked then result.native = native end
    if readable and (not native or ours) and not keepTracked and CanPlaceNative(point) then
        local tracking = QuestCall(super and super.IsSuperTrackingAnything)
        local location = QuestCall(UiMapPoint.CreateFromCoordinates, map, x, y)
        if location and QuestCall(C_Map.SetUserWaypoint, location) == true then
            local current = NativePoint()
            if NativeMatches(point, current) then
                result.native = current
                if super and super.SetSuperTrackedUserWaypoint and intent ~= "mark" and not result.keptRoute
                    and (tracking == false or trackingOurs) then
                    pcall(super.SetSuperTrackedUserWaypoint, true)
                    result.tracked = QuestCall(super.IsSuperTrackingUserWaypoint) == true
                end
                result.keptTracking = tracking == true and not trackingOurs
            end
        end
    end
    if nav and not result.keptRoute and intent ~= "mark" then
        nav.StartAt(map, x, y, name, QUEST_NAV_SOURCE)
        local snap = CurrentQuestRoute(point)
        result.navigating = snap ~= nil
        if snap then result.routePoint = result.point end
        if snap and (snap.state == "noroute" or snap.state == "unavailable") then
            result.reason = nav.ReasonText and nav.ReasonText(snap.reason)
        end
    end
    if not (result.pin or result.native and not keepTracked or result.navigating) then return false, "unavailable" end
    if ours and not result.native and C_Map.ClearUserWaypoint then
        -- A valid new route can exist on a map that refuses a native waypoint.
        -- Retire our old marker, but only while it is still ours.
        local current = NativePoint()
        if SamePoint(current, old.native) then pcall(C_Map.ClearUserWaypoint) end
    end
    questTravel = result
    return true, result
end

function J.CancelQuestWaypoint()
    local travel = questTravel
    if not travel then return false, "unavailable" end
    if InCombatLockdown and InCombatLockdown() then return false, "combat" end
    if travel.routePoint and CurrentQuestRoute(travel.routePoint) then R.Nav.Stop("quest-cancelled") end
    if SamePoint(NativePoint(), travel.native) and C_Map.ClearUserWaypoint then
        pcall(C_Map.ClearUserWaypoint)
        if SamePoint(NativePoint(), travel.native) then return false, "unavailable" end
    end
    local pin = travel.pin and R.Pins and R.Pins.FindLocal(travel.pin)
    if pin and pin.guide == QUEST_PIN_TAG and not R.Pins.IsKept(pin) then R.Pins.RemoveLocal(pin.id) end
    questTravel = nil
    return true
end

function J.QuestTravel() return questTravel end
function J.OwnsQuestWaypoint()
    return questTravel ~= nil and SamePoint(NativePoint(), questTravel.native)
end

local function ActiveQuestPoint(id)
    if not (id and C_QuestLog) then return nil end
    local point = { QuestCall(C_QuestLog.GetNextWaypoint, id) }
    if ValidPoint(point) then
        local hint = QuestCall(C_QuestLog.GetNextWaypointText, id)
        return point, type(hint) == "string" and hint ~= "" and hint or nil
    end
end
J.ActiveQuestPoint = ActiveQuestPoint

local function SameQuestPoint(a, b)
    if not ValidPoint(a) or not ValidPoint(b) or a[1] ~= b[1] then return false end
    local function Displayed(v) return math.floor(v * 1000 + .5) end
    return Displayed(a[2]) == Displayed(b[2]) and Displayed(a[3]) == Displayed(b[3])
end

function J.QuestWaypointPlan(quest, readWaypoint)
    local active = quest.state == "turnin" or quest.state == "active" or quest.rank == 0 or quest.rank == 1
    local path, hint = (readWaypoint or ActiveQuestPoint)(active and quest.logID)
    local native = path ~= nil
    if not path and quest.state == "active" and ValidPoint(quest.objectivePoint) then path = quest.objectivePoint end
    local pickup = not active and quest.startPoint or nil
    local shared = SameQuestPoint(pickup, quest.endPoint)
    local finish = not (shared or SameQuestPoint(path, quest.endPoint)) and quest.endPoint or nil
    return { pickup = pickup, path = path, hint = hint, finish = finish, shared = shared, native = native }
end

local supplemental, related, following, incoming
local function QuestCatalog()
    if supplemental then return end
    supplemental, related = {}, {}
    local facts = A.Reference.questPlanning or {}
    local function Add(id, quest, inst)
        if not id or supplemental[id] then return end
        local data = facts[id] or {}
        local requires = quest.requires or data.requires
        supplemental[id] = { quest = quest, instance = inst, data = data, requires = requires }
    end
    for _, entry in ipairs(A.Content.Quests()) do Add(entry.quest.id, entry.quest, entry.instance) end
    for id, data in pairs(facts) do
        local inst = data.instance and A.Content.Instance(data.instance)
        if inst and not supplemental[id] then
            Add(id, { id = id, name = data.name, provenance = "communityobserved" }, inst)
            local bucket = related[inst.id] or {}
            related[inst.id] = bucket
            bucket[#bucket + 1] = supplemental[id].quest
        end
    end
    following, incoming = Graph.Index(supplemental)
    for _, bucket in pairs(related) do table.sort(bucket, function(a, b) return a.id < b.id end) end
end

local function QuestEntry(id)
    QuestCatalog()
    return supplemental[id]
end
J.QuestEntry = QuestEntry

local function QuestDisplayName(quest, data)
    local name = quest.name or data.name
    if data.step then
        local base = name:gsub(" %(%d+/%d+%)$", "")
        return base .. " · " .. data.step, base, tonumber(data.step:match("^Part (%d+) of %d+$"))
    end
    return name
end

QUEST_STATES = {
    { "turnin", "Ready to Turn In", "Turn in", { .78, .66, .96 }, UI.DONE },
    { "active", "Already in Your Log", "In log", { .60, .78, .98 }, [[Interface\GossipFrame\IncompleteQuestIcon]] },
    { "available", "Pick Up Before Entering", "Pick up", UI.GREEN, [[Interface\GossipFrame\AvailableQuestIcon]] },
    { "locked", "Preparation Needed", "Prepare", UI.AMBER, [[Interface\GossipFrame\AvailableQuestIcon]] },
    { "complete", "Completed", "Done", UI.GREEN, UI.DONE },
    { "unavailable", "Unavailable", "Unavailable", UI.MUTED, [[Interface\LFGFrame\UI-LFG-ICON-LOCK]] },
    { "unknown", "Availability Unknown", "Unknown", UI.MUTED, [[Interface\GossipFrame\AvailableQuestIcon]] },
}
questStates = {}
for i, state in ipairs(QUEST_STATES) do
    state.order = i
    questStates[state[1]] = state
end

local function QuestOfferIndex()
    local offered, maps, currentMap = {}, {}, false
    local function Add(entries, map)
        if type(entries) ~= "table" then return end
        for i = 1, math.min(#entries, 250) do
            local entry = A.Ids.Plain(entries[i])
            local id = type(entry) == "table" and A.Ids.Plain(entry.questID)
            if type(id) == "number" and id > 0 and (not map or (A.Ids.Plain(entry.isQuestStart) == true
                and A.Ids.Plain(entry.inProgress) ~= true)) then
                local point = map == A.Ids.Plain(entry.startMapID) and map
                    and { map, A.Ids.Plain(entry.x), A.Ids.Plain(entry.y) }
                local record = offered[id] or { source = map and "map" or "npc" }
                offered[id] = record
                if ValidPoint(point) then
                    if record.point == nil then record.point = point
                    elseif not SamePoint(record.point, point) then record.point = false end
                end
            end
        end
    end
    Add(QuestCall(C_GossipInfo and C_GossipInfo.GetAvailableQuests))
    return function(id, point)
        if not id then return nil end
        if point == false then return offered[id] end
        local map = ValidPoint(point) and point[1] or nil
        if not map then
            if currentMap == false then currentMap = QuestCall(C_Map and C_Map.GetBestMapForUnit, "player") end
            map = type(currentMap) == "number" and currentMap > 0 and currentMap % 1 == 0 and currentMap or nil
        end
        -- This is a positive offer test only. An absent map pin cannot prove a lock.
        if map and not maps[map] then
            maps[map] = true
            Add(QuestCall(C_QuestLine and C_QuestLine.GetAvailableQuestLines, map), map)
        end
        return offered[id]
    end
end

local function QuestPerson(label, name, portrait)
    if not (label and name and portrait) then return end
    local person = label:match("^[^,]+")
    if person and person:lower() == name:lower() then return portrait end
end

local function PaintQuestPortrait(texture, portrait)
    local display = portrait and portrait[2]
    if display ~= texture.questDisplay then
        texture.questDisplay, texture.questPortrait = display, nil
        if display and SetPortraitTextureFromCreatureDisplayID then
            local ok, accepted = pcall(SetPortraitTextureFromCreatureDisplayID, texture, display)
            texture.questPortrait = ok and accepted ~= false and display or nil
        end
    end
    texture:SetShown(texture.questPortrait ~= nil)
    UI.FrameInstanceIcon(texture, texture.questPortrait ~= nil)
    return texture.questPortrait ~= nil
end

local function QuestRows(inst, read)
    QuestCatalog()
    local readDone = read and read.done or A.Readiness.QuestDone
    local readLog = read and read.log or QuestLogState
    local rows, seen = {}, {}
    local chapterOrder = {}
    local quests = A.Recommend.Quests()
    local matching = quests[A.Content.Normalize(inst.name)]
    local log = matching and matching.entries or A.Runs.QuestsUnder(inst.name)
    local level, side = A.Recommend.Level(), A.Recommend.Side()
    local isOffered = QuestOfferIndex()
    local function Add(q, order)
        local entry = q.id and supplemental[q.id]
        local data = entry and entry.data or {}
        local min, faction = q.min or data.min, q.side or data.side
        local state, status, logID = "unknown", "Availability unknown", nil
        local repeatable = q.id and QuestCall(C_QuestLog and C_QuestLog.IsRepeatableQuest, q.id) == true
        local active
        for _, l in ipairs(log or {}) do
            if (q.id and l.id == q.id) or ((not q.id or not l.id) and A.Content.Normalize(l.title) == A.Content.Normalize(q.name)) then
                active, logID, seen[l] = l, l.id, true
                break
            end
        end
        local inLog = active and QuestLogState(logID or q.id, active) or readLog(logID or q.id)
        if inLog then
            logID = logID or q.id
            state, status = inLog, inLog == "turnin" and "Ready to turn in" or "In progress"
        elseif q.id and not repeatable and readDone(q.id) == true then
            state, status = "complete", "Completed"
        end
        local missing, unresolved, completion = nil, nil, {}
        local requires = q.requires or data.requires
        local startPoint = q.startPoint or data.startPoint
        if data.startItem then startPoint = data.startPoint end
        local pickupBlocked, hasStarter, offer
        if state == "unknown" then
            local itemCount = data.startItem and A.Items.Count(data.startItem, false)
            hasStarter = itemCount ~= nil and itemCount > 0
            for _, id in ipairs(requires or {}) do
                local done = readDone(id)
                completion[id] = done
                if done == false and not missing then missing = id end
                if done == nil and not unresolved then unresolved = id end
            end
            offer = isOffered(q.id, not data.startItem and startPoint)
            if offer then
                state, status, missing, unresolved = "available", "Available to pick up", nil, nil
                if not data.startItem and not ValidPoint(startPoint) and offer.point then startPoint = offer.point end
            elseif faction and side and faction ~= "Both" and faction ~= side then
                state, status, missing, unresolved = "unavailable", faction .. " only", nil, nil
                pickupBlocked = true
            elseif level and min and min > level then
                state, status, missing, unresolved = "locked", "Requires level " .. min, nil, nil
                pickupBlocked = true
            elseif missing then state, status = "locked", "Prerequisite ahead"
            elseif unresolved then status = "Prerequisite status unknown"
            elseif data.startItem then state, status = "locked", hasStarter and "Quest starter in your bags" or "Quest starter needed"
            elseif repeatable then status = "Repeatable · offer unconfirmed" end
        end
        local liveGoal, objectives, objectivesDone = LiveObjectives(logID)
        local starts, finishes = q.start or data.start, q.turnIn or data.turnIn
        if data.startItem and not data.startPoint and not data.start then
            startPoint = nil
            starts = nil
        end
        local name, chapter, part = QuestDisplayName(q, data)
        local group = part and state .. ":" .. chapter
        if group and not chapterOrder[group] then chapterOrder[group] = order end
        rows[#rows + 1] = { id = q.id or logID, logID = logID, name = name, rawName = q.name,
            level = data.level or q.level, min = min, pickupBlocked = pickupBlocked,
            side = faction, start = starts, prereq = q.prereq, requires = requires, missing = missing,
            unresolved = unresolved, completion = completion, isOffered = isOffered, offer = offer, related = data.instance ~= nil, next = data.next,
            startItem = data.startItem, startItemName = data.startItemName, hasStarter = hasStarter, starterSource = q.starterSource,
            startPoint = startPoint, endPoint = q.endPoint or data.endPoint, objectivePoint = data.objectivePoint,
            startPortrait = QuestPerson(starts, data.start, data.startPortrait),
            turnInPortrait = QuestPerson(finishes, data.turnIn, data.turnInPortrait),
            goal = liveGoal or data.goal or q.goal, goalCurrent = liveGoal ~= nil, objectives = objectives, objectivesDone = objectivesDone,
            briefing = data.goal,
            turnIn = finishes, supplemental = data.name ~= nil,
            state = state, status = status, statusColor = questStates[state][4], provenance = q.provenance or "inherited",
            rewards = q.rewards, fixed = data.fixed, choices = data.choices,
            rewardMoney = data.rewardMoney, rewardXP = data.rewardXP, order = order, group = group, part = part }
    end
    local primary = inst.quests or {}
    for i, q in ipairs(primary) do Add(q, i) end
    local linked = related[inst.id] or {}
    for i, q in ipairs(linked) do Add(q, #primary + i) end
    for i, l in ipairs(log or {}) do
        if not seen[l] then
            local goal, objectives, objectivesDone = LiveObjectives(l.id)
            local state = l.complete and "turnin" or "active"
            rows[#rows + 1] = { id = l.id, logID = l.id, name = l.title, status = l.complete and "Ready to turn in" or "In progress",
                state = state, statusColor = questStates[state][4], goal = goal, objectives = objectives, objectivesDone = objectivesDone,
                provenance = "observed", order = #primary + #linked + i }
        end
    end
    table.sort(rows, function(a, b)
        local sa, sb = questStates[a.state].order, questStates[b.state].order
        if sa ~= sb then return sa < sb end
        local ao, bo = chapterOrder[a.group] or a.order, chapterOrder[b.group] or b.order
        if ao ~= bo then return ao < bo end
        if a.part and b.part and a.part ~= b.part then return a.part < b.part end
        return a.order < b.order
    end)
    return rows, log
end

local QUEST_SEARCH_FIELDS = { "name", "rawName", "start", "turnIn", "startItemName" }
local function QuestMatches(row, query)
    if query == "" then return true end
    for _, key in ipairs(QUEST_SEARCH_FIELDS) do
        local value = row[key]
        if value and value:lower():find(query, 1, true) then return true end
    end
    return false
end

function J.QuestChecklist(rows, query, collapsed, showCompleted)
    local lines, groups, counts = {}, {}, {}
    local hiddenCompleted = 0
    query = (query or ""):lower()
    for _, row in ipairs(rows) do
        counts[row.state] = (counts[row.state] or 0) + 1
        if QuestMatches(row, query) then
            if not showCompleted and row.state == "complete" then
                hiddenCompleted = hiddenCompleted + 1
            else
                local bucket = groups[row.state] or {}
                groups[row.state] = bucket
                bucket[#bucket + 1] = row
            end
        end
    end
    for _, state in ipairs(QUEST_STATES) do
        local id, bucket = state[1], groups[state[1]]
        if bucket then
            lines[#lines + 1] = { heading = state[2], state = id, count = #bucket, collapsed = query == "" and collapsed[id] == true }
            if not lines[#lines].collapsed then for _, row in ipairs(bucket) do lines[#lines + 1] = row end end
        end
    end
    return lines, counts, hiddenCompleted
end

function J.SelectQuest(rows, id, name, query, showCompleted, reveal)
    local first, fallback
    for _, quest in ipairs(rows) do
        if QuestMatches(quest, query) then
            local visible = quest.state ~= "complete" or showCompleted
            if (visible or reveal) and (id and quest.id == id or not id and (quest.name == name or quest.rawName == name)) then
                return quest
            end
            if visible then
                fallback = fallback or quest
                if quest.state ~= "unavailable" then first = first or quest end
            end
        end
    end
    return first or fallback
end

J.QuestRows = QuestRows

local function PaintPrep(inst)
    local notes = {}
    local level = A.Recommend.Level()
    if level and inst.levels then
        if level < inst.levels[1] then notes[#notes + 1] = "Your level is " .. level .. ". Suggested from level " .. inst.levels[1] .. "."
        elseif level > inst.levels[2] then notes[#notes + 1] = "This instance is below your current level."
        else notes[#notes + 1] = "Your level (" .. level .. ") suits this instance." end
    end
    local access = AccessText(inst)
    if access then notes[#notes + 1] = "Access: " .. access end
    if inst.completionUnknown then notes[#notes + 1] = "The tracker records observed kills. Full completion criteria are still being verified." end
    if #notes == 0 then notes[1] = "Review suggested supplies and any known access requirements before you leave." end
    local y = PlaceText(J.prepText, 0, 0, J.prepCard:GetWidth() - 24, table.concat(notes, "\n"))
    J.prepCard:SetHeight(y + 52)

    local profile = A.Readiness.Suggest(inst)
    local prep = A.Readiness.Evaluate(profile)
    for i, row in ipairs(J.prepSupplyRows) do
        local requirement = prep.rows[i]
        row:SetShown(requirement ~= nil)
        if requirement then
            row.icon:SetItem(requirement.item, nil, requirement.name)
            UI.Set(row.name, requirement.name or ("Item " .. requirement.item))
            local state = requirement.status
            local status = state == "ready" and "Ready" or state == "withdraw" and ("Withdraw " .. requirement.withdraw)
                or state == "acquire" and ("Acquire " .. requirement.deficit) or (requirement.bags and "Bank unknown" or "Count unknown")
            if requirement.bankStale and state ~= "ready" then status = status .. " (old bank check)" end
            UI.Set(row.status, (requirement.bags or "?") .. "/" .. requirement.count .. " in bags · " .. status)
            row.status:SetTextColor(unpack(state == "ready" and UI.GREEN or UI.AMBER))
        end
    end
    J.prepNoSupplies:SetShown(#prep.rows == 0)
    local supplyY = math.min(#prep.rows, #J.prepSupplyRows) * 39
    if #prep.rows == 0 then
        supplyY = PlaceText(J.prepNoSupplies, 0, 0, J.prepSupplies:GetWidth() - 24, "A supply suggestion is unavailable for this character.")
    end
    J.prepSupplies:SetHeight(supplyY + 51)

    local checkW = J.prepChecks:GetWidth() - 24
    local state, color, percent = UI.ReadinessState(prep)
    PlaceText(J.prepPercent, 0, 0, checkW, percent and (percent .. "% ready") or state)
    J.prepPercent:SetTextColor(unpack(color))
    J.prepBar:SetValue((percent or 0) / 100, color)
    local checks = {}
    for _, check in ipairs(prep.checks) do
        if check.id ~= "key" then checks[#checks + 1] = check.label .. " · " .. (check.unknown and "Unknown" or check.ok and "Ready" or "Review") end
    end
    local unknown = prep.unknownRequired or 0
    if unknown > 0 then checks[#checks + 1] = unknown .. " required unavailable" end
    local optionalUnknown = (prep.unknown or 0) - unknown
    if optionalUnknown > 0 then checks[#checks + 1] = optionalUnknown .. " optional unavailable" end
    y = PlaceText(J.prepCheckText, 0, 46, checkW, #checks > 0 and table.concat(checks, "\n") or "Open Readiness for your active profile.")
    J.prepChecks:SetHeight(y + 52)

    local keys = {}
    for _, key in ipairs(inst.keys or {}) do
        local check = A.Readiness.Key(key)
        local state = check.have == nil and "unknown" or check.have and (key.quest and "completed" or "owned") or (key.quest and "incomplete" or "missing")
        if check.stale then state = state .. " (old bank check)" end
        keys[#keys + 1] = key.name .. " · " .. state .. (key.optional and " (optional)" or "")
        if key.why then keys[#keys + 1] = key.why end
    end
    J.prepKeys:SetShown(#keys > 0)
    local keysH = 0
    if #keys > 0 then
        keysH = PlaceText(J.prepKeysText, 0, 0, checkW, table.concat(keys, "\n")) + 52
        J.prepKeys:SetHeight(keysH)
    end
    local total = J.prepCard:GetHeight() + 12 + math.max(J.prepSupplies:GetHeight(), J.prepChecks:GetHeight() + (keysH > 0 and keysH + 12 or 0))
    SizeScroll(J.prepScroll, J.prepBody, total, J.resetScroll)
end

local function PaintOverviewRewards(inst, width)
    -- Full item records are needed only for the short preview. Browse uses cache/instant
    -- facts for the rest of the catalogue, including first visits to large archived raids.
    local items = A.Loot.Search({ instance = inst.id, kind = inst.kind, browse = true })
    table.sort(items, function(a, b)
        local aq, bq = A.Loot.QualityOf(a) or 0, A.Loot.QualityOf(b) or 0
        if aq ~= bq then return aq > bq end
        return a.item < b.item
    end)
    local n, seen = 0, {}
    for _, drop in ipairs(items) do
        local ic = J.rewards[n + 1]
        if not ic then break end
        if not seen[drop.item] and drop.info.state ~= "mismatch"
            and A.Items.Get(drop.item, drop.expected).state ~= "mismatch" then
            n = n + 1; seen[drop.item] = true
            ic:SetItem(drop.item, nil, drop.expected); ic:Show()
            ic.extra = LR.SourceText(drop)
            ic.star:SetReference(drop.item, drop.expected); ic.star:Show()
        end
    end
    for i = n + 1, #J.rewards do J.rewards[i]:Hide(); J.rewards[i].star:Hide() end
    J.rewNone:SetShown(n == 0)
    if n == 0 then
        PlaceText(J.rewNone, 0, 0, width, "Drops are unavailable in the reference. Discover them as your runs are recorded.")
    end
    J.rewardsPanel:SetHeight(n > 0 and 103 or 94)
end

local function PaintOverview(inst)
    local w = J.about:GetWidth() - 24
    local y = PlaceText(J.summary, 0, 0, w, inst.summary or "A description is unavailable in the reference.")
    local levels = inst.levels
    local wings, keys = {}, {}
    for _, wing in ipairs(inst.wings or {}) do wings[#wings + 1] = wing.name end
    for _, key in ipairs(inst.keys or {}) do keys[#keys + 1] = key.name end
    J.fact.level:SetValue(levels and (levels[1] .. (levels[2] > levels[1] and ("–" .. levels[2]) or "")) or "Unknown")
    J.fact.size:SetValue((inst.size or (inst.kind == "dungeon" and 5) or "?") .. " players")
    J.fact.side:SetValue(inst.side or "No side listed")
    J.fact.wings:SetValue(table.concat(wings, ", "))
    J.fact.keys:SetValue(table.concat(keys, ", "))
    J.fact.wings:SetShown(#wings > 0)
    J.fact.keys:SetShown(#keys > 0)
    y = y + 12
    for _, entry in ipairs(J.facts) do
        if entry:IsShown() then
            entry:ClearAllPoints(); entry:SetPoint("TOPLEFT", 0, -y)
            entry.value:SetWidth(w - 102)
            entry:SetHeight(math.max(21, (entry.value:GetStringHeight() or 0) + 4))
            y = y + entry:GetHeight() + 3
        end
    end
    local objectives = {}
    for _, objective in ipairs(inst.objectives or {}) do objectives[#objectives + 1] = "• " .. objective end
    J.objTitle:SetShown(#objectives > 0); J.objectives:SetShown(#objectives > 0)
    if #objectives > 0 then
        y = PlaceText(J.objTitle, 0, y + 10, w, "Objectives") + 4
        y = PlaceText(J.objectives, 0, y, w, table.concat(objectives, "\n"))
    end
    J.about:SetHeight(y + 52)

    local run, runLabel = BossRecord(inst)
    local required, optional = Facts(inst)
    local text = required .. (required == 1 and " encounter" or " encounters")
    if optional > 0 then text = text .. " · " .. optional .. " optional or rare" end
    if inst.completionUnknown then
        if run then
            local recorded = 0
            for _ in pairs(run.kills) do recorded = recorded + 1 end
            text = runLabel .. " · " .. recorded .. " recorded kills"
        else text = #inst.bosses .. " listed · full clear criteria unverified" end
    elseif run and required > 0 then
        local killed = A.Runs.Progress(run)
        text = runLabel .. " · " .. killed .. "/" .. required .. " defeated"
    elseif required + optional == 0 then
        text = "Encounters are unavailable in the reference."
    end
    local rightW = J.encounters:GetWidth() - 24
    PlaceText(J.bossProgress, 0, 0, rightW, text)
    for i, tile in ipairs(J.previewBosses) do
        local boss = inst.bosses[i]
        tile:SetShown(boss ~= nil)
        if boss then
            tile.boss = boss; BossPicture(tile.art, boss); UI.Set(tile.name, boss.name)
            tile.mark:SetShown(A.Runs.BossKill(run, boss) ~= nil)
        end
    end
    J.encounters.action:SetShown(#inst.bosses > 0)
    J.encounters:SetHeight(#inst.bosses > 2 and 180 or #inst.bosses > 0 and 122 or 74)

    R.Perf.Call("adventure.journal.overviewRewards", PaintOverviewRewards, inst, rightW)

    local access = AccessText(inst)
    local entrance = inst.entrance or access or "Directions are unavailable in the reference."
    local where = inst.zone and (inst.zone .. "\n" .. entrance) or entrance
    if inst.entrance and access then where = where .. "\n" .. access end
    local map, x, y2 = J.ForeverEntrance(inst)
    local info = map and C_Map and C_Map.GetMapInfo and A.Ids.Plain(C_Map.GetMapInfo(map))
    local zone = type(info) == "table" and A.Ids.Plain(info.name)
    if type(zone) == "string" then where = where .. ("\nEntrance at %.0f, %.0f in %s."):format(x * 100, y2 * 100, zone) end
    y = PlaceText(J.entranceText, 0, 0, rightW, where, 34)
    J.entrance:SetHeight(y + 52)

    local log = A.Recommend.Quests()[A.Content.Normalize(inst.name)]
    local logged = log and log.count or 0
    local available, quest = A.Recommend.ReferenceQuests(inst, A.Recommend.Level(), A.Recommend.Side())
    local questText = logged > 0 and (logged .. (logged == 1 and " quest in your log." or " quests in your log."))
        or available > 0 and (available .. (available == 1 and " quest in your level range." or " quests in your level range."))
        or #(inst.quests or {}) > 0 and "Browse quest givers, objectives and prerequisites."
        or "Quests are unavailable in the reference."
    if quest then questText = questText .. "\n" .. quest.name end
    y = PlaceText(J.questSummary, 0, 0, w, questText)
    J.questsPanel:SetHeight(y + 52)

    local total = math.max(J.about:GetHeight() + 12 + J.questsPanel:GetHeight(),
        J.encounters:GetHeight() + J.rewardsPanel:GetHeight() + J.entrance:GetHeight() + 24)
    SizeScroll(J.overviewScroll, J.overviewBody, total, J.resetScroll)
end

local function PaintBosses(inst)
    local rows = inst.bosses
    if J.wing then
        rows = {}
        for _, name in ipairs(J.wing.bosses or {}) do
            local boss = A.Content.Boss(inst, name)
            if boss then rows[#rows + 1] = boss end
        end
    end
    local selected
    for i, boss in ipairs(rows) do if boss == J.boss then selected = i; break end end
    local focus = J.revealBoss and (selected or 1)
    J.boss, J.revealBoss = rows[selected or 1], nil
    J.bossRun, J.bossRunLabel = BossRecord(inst)
    J.wings:SetEnabled(#(inst.wings or {}) > 0)
    J.wings:Refresh()
    J.bossList:SetData(rows, "Encounters are unavailable in the reference.", focus)
    J.bossScroll:SetShown(J.boss ~= nil)
    if not J.boss then return end
    local b = J.boss
    local w = J.bossCard:GetWidth() - 24
    J.bossCard:SetTitle(b.name)
    BossPicture(J.bossPortrait, b)
    local defeated = A.Runs.BossKill(J.bossRun, b)
    local status = defeated and ("Defeated · " .. J.bossRunLabel) or A.Content.EncounterStatus(b)
    local y = PlaceText(J.bossState, 119, 0, w - 119, status)
    -- Let the note use the entire space next to the portrait. The client sometimes measures
    -- only the first line before its wrapping has settled at the current scale.
    y = PlaceText(J.bossNote, 119, y + 6, w - 119, b.note or "Encounter notes are unavailable in the reference.", 76)
    y = math.max(106, y) + 15
    for _, role in ipairs(J.roleTips) do
        local tip = b[role.key]
        role:SetShown(tip ~= nil)
        if tip then
            role:ClearAllPoints(); role:SetPoint("TOPLEFT", 0, -y)
            local line = PlaceText(role.label, 32, 0, w - 32, role.caption)
            local height = PlaceText(role.text, 32, line, w - 32, tip)
            role:SetHeight(height + 4)
            y = y + height + 8
        end
    end
    local drops = A.Loot.Search({ instance = inst.id, boss = b.key })
    local seen, recorded, earlier, forever, mismatch, preview = 0, 0, 0, 0, 0, {}
    for _, drop in ipairs(drops) do
        if drop.provenance == "observed" then seen = seen + 1 end
        if drop.provenance == "communityobserved" then recorded = recorded + 1 end
        if drop.provenance == "historicalobserved" then earlier = earlier + 1 end
        if drop.provenance == "foreverdb" then forever = forever + 1 end
        if drop.info.state == "mismatch" then mismatch = mismatch + 1
        else preview[#preview + 1] = drop end
    end
    local label = "Loot · " .. seen .. " seen by you"
    if recorded > 0 then label = label .. ", " .. recorded .. (recorded == 1 and " player record" or " player records") end
    if earlier > 0 then label = label .. ", " .. earlier .. (earlier == 1 and " earlier record" or " earlier records") end
    if forever > 0 then label = label .. ", " .. forever .. " on ForeverDB.net" end
    label = label .. ", " .. (#drops - seen - recorded - earlier - forever) .. " reference"
    if mismatch > 0 then label = label .. " (" .. mismatch .. " ID mismatch)" end
    y = PlaceText(J.bossLootTitle, 0, y + 5, w, label) + 4
    for i, ic in ipairs(J.bossLoot) do
        local drop = preview[i]
        ic:SetShown(drop ~= nil)
        if drop then
            ic:ClearAllPoints(); ic:SetPoint("TOPLEFT", (i - 1) * 48, -y)
            ic:SetItem(drop.item, nil, drop.expected)
            ic.extra = LR.ProvenanceTip(drop)
        end
    end
    J.bossLootNone:SetShown(#preview == 0)
    if #preview == 0 then y = PlaceText(J.bossLootNone, 0, y, w, mismatch > 0
        and "View boss loot to inspect conflicting catalog entries." or "No loot entries yet. Drops recorded during your runs can appear here.")
    else y = y + 42 end
    J.bossCard.action:SetShown(#drops > 0)
    local source = b.provenance == "forever" and "Encounter listed in official Forever material."
        or "Classic encounter and tactics reference · verify during play."
    y = PlaceText(J.bossProv, 0, y + 12, w, source)
    J.bossCard:SetHeight(y + 52)
    SizeScroll(J.bossScroll, J.bossBody, J.bossCard:GetHeight(), J.resetScroll or J.paintedBoss ~= b)
    J.paintedBoss = b
end

local function QuestTitle(id)
    local entry = QuestEntry(id)
    local title = entry and QuestDisplayName(entry.quest, entry.data)
        or QuestCall(C_QuestLog and C_QuestLog.GetTitleForQuestID, id)
    return type(title) == "string" and title ~= "" and title or ("Quest #" .. id)
end

local function QuestChainSteps(selected, readDone)
    QuestCatalog()
    readDone = readDone or A.Readiness.QuestDone
    local steps, seen = {}, {}
    local function Add(id, label)
        if not id or id == selected.id or seen[id] then return end
        seen[id] = true
        local done = selected.completion and selected.completion[id]
        if done == nil then done = readDone(id) end
        local entry = QuestEntry(id)
        local progress = done == true and "Completed" or done == false and "Incomplete" or "Progress unknown"
        steps[#steps + 1] = { id = id, entry = entry, title = QuestTitle(id), label = label, progress = progress }
    end
    local function Links(links, label)
        local ids = {}
        for id in pairs(links or {}) do ids[#ids + 1] = id end
        table.sort(ids)
        for _, id in ipairs(ids) do Add(id, label) end
    end
    local function Requirements(ids, depth)
        if depth > 40 then return end
        for _, id in ipairs(ids or {}) do
            if id ~= selected.id and not seen[id] then
                Add(id, depth == 1 and "Required first" or "Earlier requirement")
                local entry = QuestEntry(id)
                Requirements(entry and entry.requires, depth + 1)
            end
        end
    end
    Requirements(selected.requires, 1)
    Links(incoming[selected.id], "Earlier in chain")
    Links(following[selected.id], "Follow-up")
    return steps
end
J.QuestChainSteps = QuestChainSteps

local function OpenQuestStep(entry, tree)
    if entry then
        W.Open("journal", { instance = entry.instance.id, tab = "quests", questID = entry.quest.id, questTree = tree })
    end
end
J.OpenQuestStep = OpenQuestStep

local function QuestStartItemName(quest)
    if not quest.startItem then return nil end
    local item = A.Content.Item(quest.startItem)
    return quest.startItemName or item and item.name or ("Item #" .. quest.startItem)
end

local function FirstPrerequisite(quest, read)
    local readDone = read and read.done or A.Readiness.QuestDone
    local readLog = read and read.log or QuestLogState
    local inspected = {}
    if quest.id then inspected[quest.id] = true end
    local function Visit(id, known, depth)
        if not id or inspected[id] or depth > 40 then return end
        inspected[id] = true
        local done = known and known[id]
        if done == nil then done = readDone(id) end
        if done == true then return end
        local entry = QuestEntry(id)
        local inLog = readLog(id)
        local offered = entry and quest.isOffered and quest.isOffered(id,
            not entry.data.startItem and (entry.quest.startPoint or entry.data.startPoint))
        if entry and not inLog and not offered then
            for _, required in ipairs(entry.requires or {}) do
                local found, progress, state, offer = Visit(required, nil, depth + 1)
                if found then return found, progress, state, offer end
            end
        end
        return id, done, inLog, offered
    end
    return Visit(quest.missing or quest.unresolved, quest.completion, 0)
end

local function QuestPrerequisiteAction(quest, read)
    local id, done, inLog, offered = FirstPrerequisite(quest, read)
    local readWaypoint = read and read.waypoint or ActiveQuestPoint
    if not id then return { title = "Check the prerequisite quest" } end
    local entry = QuestEntry(id)
    local action = {
        title = (done == false and "Complete " or "Check ") .. QuestTitle(id) .. " first",
        entry = entry,
        note = done == nil and "Completion has not been confirmed." or nil,
    }
    local reference, data = entry and entry.quest or {}, entry and entry.data or {}
    if inLog == "turnin" then
        local point, hint = readWaypoint(id)
        local receiver = reference.turnIn or data.turnIn
        local finish = reference.endPoint or data.endPoint
        action.title = "Turn in " .. QuestTitle(id) .. " first"
        action.point, action.name = point or finish, hint or receiver or QuestTitle(id)
        action.kind = point and not SameQuestPoint(point, finish) and "quest waypoint" or "turn-in"
        action.note = hint or receiver and ("Return to " .. receiver .. ".") or "Ready to turn in."
        action.portrait = action.kind == "turn-in" and QuestPerson(receiver, data.turnIn, data.turnInPortrait) or nil
        if point then action.pointSource = "Quest log waypoint" end
    elseif inLog == "active" then
        local point, hint = readWaypoint(id)
        action.point, action.name, action.kind = point, hint or QuestTitle(id), point and "quest waypoint" or nil
        action.note = hint or "Already in your quest log."
        if point then action.pointSource = "Quest log waypoint" end
    elseif data.startItem then
        local name = QuestStartItemName(data)
        action.note = "Starts with " .. name
        action.point, action.name, action.kind = data.startPoint, name, data.startPoint and "prerequisite" or nil
    else
        local name, point = reference.start or data.start, reference.startPoint or data.startPoint
        if type(offered) == "table" and not ValidPoint(point) and offered.point then point = offered.point end
        if name then
            action.note = (done == nil and "Check availability with " or "Starts with ") .. name
            action.point, action.name, action.kind = point, name, point and "prerequisite" or nil
            action.portrait = QuestPerson(name, data.start, data.startPortrait)
        elseif point then
            action.point, action.name, action.kind = point, QuestTitle(id), "prerequisite"
            action.pointSource = "Quest map pickup"
        end
    end
    return action
end

function J.QuestAction(quest, read)
    local travel = J.QuestWaypointPlan(quest, read and read.waypoint)
    local name = quest.turnIn or quest.name
    if quest.state == "turnin" then
        local nextWaypoint = travel.native and not SameQuestPoint(travel.path, quest.endPoint)
        return { title = quest.turnIn and ("Return to " .. quest.turnIn) or "Turn in the quest", point = travel.path or quest.endPoint,
            name = travel.hint or name, note = travel.hint, kind = nextWaypoint and "quest waypoint" or "turn-in",
            pointSource = nextWaypoint and "Quest log waypoint" or nil, portrait = not nextWaypoint and quest.turnInPortrait or nil }
    end
    if quest.state == "active" then
        local context = quest.briefing and quest.briefing:match("^([^\n]+)")
        if context and (#context > 126 or context == quest.goal) then context = nil end
        local objective = quest.objectives and #quest.objectives == 1 and quest.objectives[1]
        return { title = objective and objective.label or "Finish the current objectives",
            point = travel.path, name = travel.hint or quest.name, note = travel.hint or context,
            kind = "objective", progressKnown = quest.objectives ~= nil, shownObjective = objective or nil }
    end
    if quest.state == "complete" then return { title = "Quest completed" } end
    if quest.missing or quest.unresolved then return QuestPrerequisiteAction(quest, read) end
    if quest.pickupBlocked then return { title = quest.status, statusOnly = true } end
    local itemName = QuestStartItemName(quest)
    if itemName then
        local point = not quest.hasStarter and travel.pickup or nil
        return { title = (quest.hasStarter and "Use " or "Obtain ") .. itemName,
            point = point, name = itemName, kind = point and "pickup" or nil,
            note = not quest.hasStarter and quest.starterSource or nil,
            sourceItem = not quest.hasStarter and not point and quest.starterSource
                and A.Content.Item(quest.startItem) and quest.startItem or nil }
    end
    if quest.start or quest.state == "available" then
        local person = quest.start and (quest.start:match("^[^,]+") or quest.start)
        local title = person and ((quest.state == "available" and "Pick up from " or "Check with ") .. person)
            or "Pick up this quest"
        local note = quest.state == "unknown" and "The client has not confirmed that this quest is offered." or nil
        local source = quest.offer and travel.pickup and quest.offer.point == travel.pickup and "Quest map pickup" or nil
        return { title = title, point = travel.pickup, name = quest.start or quest.name, kind = "pickup",
            note = note, pointSource = source and travel.pickup and source or nil, portrait = quest.startPortrait }
    end
    return { title = "Pickup details unavailable" }
end

function J.QuestNavigationFeedback(ok, result)
    if not ok then return result == "combat" and "Quest guidance is unavailable during combat." or "This destination could not be marked." end
    local placed = {}
    if result.pin then placed[#placed + 1] = "TwichUI pin saved" end
    if result.navigating then placed[#placed + 1] = result.reason and "Quest destination set" or "TwichUI navigation started" end
    if result.keptNative then placed[#placed + 1] = "Existing waypoint kept"
    elseif result.native then placed[#placed + 1] = "World map waypoint set" end
    if result.keptTracking then placed[#placed + 1] = "Existing tracking kept" end
    if result.keptRoute then placed[#placed + 1] = "Current TwichUI route kept" end
    return table.concat(placed, " · ") .. (result.reason and ("\n" .. result.reason) or "")
end

function J.ActivateQuestGuidance(point, name, intent)
    local ok, result = J.QuestWaypoint(point, name, intent)
    J.questTravelFeedback = J.QuestNavigationFeedback(ok, result)
    J.questTravelFeedbackQuest = J.questID or J.questName
    J.Paint()
    return ok, result
end

function J.ShowQuestTree(want)
    local tree = J.questTree
    if want and not tree.available then return end
    tree.want = want == true
    if want then
        J.questQuery = ""
        J.questSearch:SetText("")
        J.questSearch:ClearFocus()
    else J.questReveal = true end
    J.Paint()
end

local QUEST_NODE_H = 82
local function QuestNodeStatus(id, known)
    if known then
        local state = questStates[known.state]
        return known.state == "complete" and "Completed" or state[3], known.statusColor, state[5]
    end
    if QuestCall(C_QuestLog and C_QuestLog.IsOnQuest, id) == true then return "In progress", UI.GOLD, questStates.active[5] end
    if A.Readiness.QuestDone(id) == true then return "Completed", UI.GREEN, UI.DONE end
    return "Unknown", UI.MUTED, questStates.unknown[5]
end

local function MakeQuestNode(body)
    local button = UI.Segment(body, "", nil, nil, 140, function(self) OpenQuestStep(self.entry, true) end)
    local emblem = button:CreateTexture(nil, "OVERLAY", nil, 6); emblem:SetPoint("BOTTOMLEFT", 7, 8); emblem:SetSize(29, 29)
    UI.Icon(emblem, "quests", 29)
    button.emblem = emblem
    button.mark = button:CreateTexture(nil, "OVERLAY"); button.mark:SetPoint("BOTTOMLEFT", 39, 8); button.mark:SetSize(16, 16)
    button.label = TextBlock(button, 16, true, UI.IVORY)
    button.label:SetPoint("TOPLEFT", 10, -8)
    if button.label.SetNonSpaceWrap then button.label:SetNonSpaceWrap(false) end
    button.chapter = UI.Text(button, 13, false, UI.MUTED)
    button.chapter:SetPoint("TOPLEFT", 58, -43)
    button.status = UI.Text(button, 12, false, UI.MUTED)
    button.status:SetPoint("BOTTOMLEFT", 58, 8)
    button.accent = R.Look.Solid(button, "OVERLAY", UI.GOLD, 1)
    button.accent:SetPoint("TOPLEFT", 5, -6); button.accent:SetPoint("BOTTOMLEFT", 5, 6); button.accent:SetWidth(2)
    UI.Tip(button, function(self) return self.title end, function(self)
        local inst = self.entry and self.entry.instance
        return (inst and inst.name or "Quest details unavailable") .. " · " .. self.status:GetText()
    end)
    return button
end

local function SetJourneyScroll(tree, offset)
    local x = math.max(0, math.min(tree.maxScroll or 0, offset or 0))
    tree.pan = x
    tree.scroll:SetHorizontalScroll(x)
    tree.back:SetEnabled(x > 1)
    tree.forward:SetEnabled(x < (tree.maxScroll or 0) - 1)
end

function J.PageQuestJourney(direction)
    local tree = J.questTree
    SetJourneyScroll(tree, (tree.pan or 0) + direction * (tree.viewport - tree.cardWidth))
end

local function DrawQuestTree(selected, rows, questRead, nextStep)
    local tree = J.questTree
    local id = selected and selected.id
    tree.available = id ~= nil and (following[id] ~= nil or incoming[id] ~= nil)
    local active = tree.want and tree.available
    J.questListToggle:Select(not active)
    J.questTreeToggle:SetEnabled(tree.available)
    J.questTreeToggle:Select(active)
    J.questSearch:SetShown(not active); J.quests:SetShown(not active); J.questCompleted:SetShown(not active)
    tree.scroll:SetShown(active == true); tree.legend:SetShown(active == true); tree.well:SetShown(active == true)
    tree.back:Hide(); tree.forward:Hide()
    tree.active = active == true
    J.questWorkspaceHeading:SetText(active and "Quest Journey" or "Quest Checklist")
    if not active then return end
    tree.art:SetInstance(J.selected, .52)

    local graph = tree.graph
    local changed = not graph or not graph.nodes[id]
    if changed then graph = Graph.Build(id, following, incoming, 6); tree.graph = graph end
    local gap, laneGap = 30, 18
    local left = 14
    local viewport = tree.scroll:GetWidth()
    local cardW = math.max(146, math.min(175, math.floor((viewport - 2 * left - 2 * gap) / 3)))
    local nextID = nextStep and nextStep.entry and nextStep.entry.quest.id
    local width = math.max(viewport, left * 2 + graph.rows * cardW + (graph.rows - 1) * gap)
    tree.viewport, tree.maxScroll, tree.cardWidth = viewport, width - viewport, cardW
    tree.body:SetWidth(width)
    tree.back:SetShown(tree.maxScroll > 0); tree.forward:SetShown(tree.maxScroll > 0)
    local available, widest = {}, 1
    for _, row in ipairs(rows) do if row.id then available[row.id] = row end end
    local read = { [J.selected] = true }
    for _, node in ipairs(graph.order) do
        widest = math.max(widest, node.columns)
        local entry = QuestEntry(node.id)
        local instance = entry and entry.instance
        if instance and not read[instance] then
            read[instance] = true
            for _, row in ipairs(QuestRows(instance, questRead)) do if row.id then available[row.id] = row end end
        end
    end
    local boardHeight = widest * QUEST_NODE_H + (widest - 1) * laneGap
    local top = math.max(22, math.floor((tree.scroll:GetHeight() - boardHeight) / 2))
    wipe(tree.nodes)
    for index, node in ipairs(graph.order) do
        local button = tree.cards[index] or MakeQuestNode(tree.body)
        tree.cards[index], tree.nodes[node.id] = button, button
        node.x = left + node.row * (cardW + gap)
        node.y = top + (widest - node.columns) * (QUEST_NODE_H + laneGap) / 2 + node.column * (QUEST_NODE_H + laneGap)
        node.middle = node.y + QUEST_NODE_H / 2
        button:ClearAllPoints(); button:SetPoint("TOPLEFT", node.x, -node.y)
        button:SetSize(cardW, QUEST_NODE_H)
        button.entry = QuestEntry(node.id)
        button.title = QuestTitle(node.id)
        local caption = button.title
        local step = button.entry and button.entry.data.step
        if step then caption = caption:gsub(" · " .. step .. "$", ""):gsub(" %(%d+/%d+%)$", "") end
        UI.Set(button.label, caption)
        button.label:SetSize(cardW - 20, 39)
        local status, color, icon = QuestNodeStatus(node.id, available[node.id])
        local next = node.id == nextID
        local context = next and (status == "Unknown" and "Check first" or "Next required") or step
        UI.Set(button.chapter, context); button.chapter:SetWidth(cardW - 64); button.chapter:SetShown(context ~= nil)
        button.mark:SetTexture(icon); button.mark:SetDesaturated(available[node.id] and available[node.id].state == "unknown" or false)
        UI.Set(button.status, status); button.status:SetWidth(cardW - 65)
        button.status:SetTextColor(unpack(next and UI.AMBER or color))
        button.label:SetTextColor(unpack(node.id == id and UI.GOLD or UI.IVORY))
        button.accent:SetShown(node.id == id or next)
        button.accent:SetColorTexture(unpack(node.id == id and UI.GOLD or UI.AMBER))
        button:SetEnabled(button.entry ~= nil)
        button:SetSelected(node.id == id)
        button:Show()
    end
    for i = #graph.order + 1, #tree.cards do tree.cards[i]:Hide() end

    local strokes = 0
    local function Line(x1, y1, x2, y2, edge)
        if x1 == x2 and y1 == y2 then return end
        strokes = strokes + 1
        local line = tree.strokes[strokes] or R.Look.Solid(tree.body, "BACKGROUND", UI.GOLD, 1)
        tree.strokes[strokes] = line
        local selectedEdge = edge.from == id or edge.to == id or edge.required and edge.from == nextID
        local color = edge.required and UI.GOLD or UI.MUTED
        local size = edge.required and 2 or 1
        line:ClearAllPoints(); line:SetPoint("TOPLEFT", math.min(x1, x2), -math.min(y1, y2))
        line:SetSize(math.max(size, math.abs(x1 - x2)), math.max(size, math.abs(y1 - y2)))
        line:SetColorTexture(color[1], color[2], color[3], selectedEdge and 1 or .63)
        line:Show()
    end
    for index, edge in ipairs(graph.edges) do
        local from, to = graph.nodes[edge.from], graph.nodes[edge.to]
        local start, finish = from.x + cardW, to.x
        local junction = start + 16
        Line(start, from.middle, junction, from.middle, edge)
        if to.row > from.row + 1 then
            local port = from.middle < top + widest * (QUEST_NODE_H + laneGap) / 2 and 9 or top + widest * (QUEST_NODE_H + laneGap)
            Line(junction, from.middle, junction, port, edge)
            Line(junction, port, finish - 16, port, edge)
            junction = finish - 16
            Line(junction, port, junction, to.middle, edge)
        else
            Line(junction, from.middle, junction, to.middle, edge)
        end
        Line(junction, to.middle, finish - 8, to.middle, edge)
        local color = edge.required and UI.GOLD or UI.MUTED
        local arrow = tree.arrows[index]
        if not arrow then arrow = {}; tree.arrows[index] = arrow end
        for j = 1, 4 do
            local line = arrow[j] or R.Look.Solid(tree.body, "OVERLAY", color, 1)
            arrow[j] = line
            line:ClearAllPoints(); line:SetPoint("CENTER", tree.body, "TOPLEFT", finish - 9 + j, -to.middle)
            line:SetSize(2, 9 - j * 2); line:SetColorTexture(color[1], color[2], color[3], 1); line:Show()
        end
    end
    for i = #graph.edges + 1, #tree.arrows do for _, line in ipairs(tree.arrows[i]) do line:Hide() end end
    for i = strokes + 1, #tree.strokes do tree.strokes[i]:Hide() end

    local height = top + boardHeight + 16
    if graph.unresolved > 0 then
        tree.notice = tree.notice or TextBlock(tree.body, 13, false, UI.MUTED)
        height = PlaceText(tree.notice, 4, height, viewport - 8, "The reference disagrees about the order of some steps.")
        tree.notice:Show()
    elseif tree.notice then tree.notice:Hide() end
    SizeScroll(tree.scroll, tree.body, height, changed)
    if tree.scroll.UpdateScrollChildRect then tree.scroll:UpdateScrollChildRect() end
    local offset = changed and 0 or tree.pan or 0
    if tree.focus ~= id or changed then
        local node = graph.nodes[id]
        if node.x < offset or node.x + cardW > offset + viewport then offset = node.x - (viewport - cardW) / 2 end
        tree.focus = id
    end
    SetJourneyScroll(tree, offset)
end

local function QuestChain(steps, nextEntry, w, y)
    if not J.questDetailsOpen or J.questTree.active then steps = {} end
    J.questChainTitle:SetShown(#steps > 0)
    if #steps > 0 then y = PlaceText(J.questChainTitle, 0, y + 12, w, "Linked quests") end
    for i, step in ipairs(steps) do
        local button = J.questChain[i]
        if not button then
            button = UI.Button(J.quest.body, "", nil, nil, w, 28, function(self)
                OpenQuestStep(self.entry, J.questTree.active)
            end)
            button.status = TextBlock(J.quest.body, 12, false, UI.MUTED)
            UI.Tip(button, function(self) return self:GetText() end, function(self) return self.status:GetText() end)
            J.questChain[i] = button
        end
        button.entry = step.entry
        button:SetEnabled(step.entry ~= nil)
        button:SetWidth(w)
        button:ClearAllPoints(); button:SetPoint("TOPLEFT", 0, -(y + 3))
        button:SetText(UI.Plain(step.title .. (step.entry and "  ›" or "")))
        button:Show()
        local context = step.entry and step.entry.instance ~= J.selected and (" · " .. step.entry.instance.name) or ""
        local nextStep = nextEntry ~= nil and step.entry == nextEntry
        button.status:SetTextColor(unpack(nextStep and UI.GOLD or UI.MUTED))
        y = PlaceText(button.status, 6, y + 33, w - 12, (nextStep and "Next step · " or "")
            .. step.label .. " · " .. step.progress .. context)
        button.status:Show()
    end
    for i = #steps + 1, #J.questChain do J.questChain[i]:Hide(); J.questChain[i].status:Hide() end
    return y
end

local function QuestLocationText(point, context)
    if not ValidPoint(point) then return "" end
    local map, x, y = unpack(point)
    local info = C_Map and ReadMap(C_Map.GetMapInfo, map)
    local name = type(info) == "table" and A.Ids.Plain(info.name)
    local label = type(name) == "string" and name ~= "Map " .. map
        and (not context or not context:find(name, 1, true)) and name .. " " or ""
    return (" · %s%.1f, %.1f"):format(label, x * 100, y * 100)
end

local function PaintQuestRewards(selected, w, y, read)
    local fixed, choices, liveFixed, liveChoices = read.rewards(selected)
    local index, columns = 0, w >= 286 and 2 or 1
    local columnWidth = math.floor(w / columns)
    local favorite, upgrade, upgradeRank
    local rewards = {}
    local function Evaluate(list, live, choice)
        for _, reward in ipairs(list) do
            local entry = A.Content.Item(reward[1])
            local expected = not live and entry and entry.name or nil
            local info = A.Items.Get(reward[1], expected)
            local name, color = UI.ItemName(reward[1], expected)
            local notes = { live and "From your quest log." or selected.supplemental and "Forever quest reference."
                or LR.PROVENANCE_TIP[selected.provenance] or "Quest reward." }
            if info and info.state == "ready" then
                if A.Loot.IsWished(reward[1]) then
                    favorite = favorite or ((choice and "Wishlist choice · " or "Wishlist reward · ") .. name)
                    notes[#notes + 1] = "On your wishlist."
                end
                local hint = A.Loot.Upgrade({ item = reward[1], info = info, instance = J.selected.id }, read.level, read.class)
                local verdict = hint and hint.result.verdict
                local benefit, _, detail = UpgradeText(hint)
                local rank = verdict == "empty" and 3 or verdict == "likely" and 2 or verdict == "possible" and 1
                if rank and (not upgradeRank or rank > upgradeRank) then
                    local subject = choice and (name .. " (choice)") or name
                    upgrade, upgradeRank = benefit .. " · " .. subject, rank
                end
                if detail then notes[#notes + 1] = benefit .. "\n" .. detail end
            end
            rewards[reward] = { expected = expected, name = name, color = color, note = table.concat(notes, "\n") }
        end
    end
    Evaluate(fixed, liveFixed, false)
    Evaluate(choices, liveChoices, true)
    local purpose = favorite or upgrade
    local purposeColor = UI.GREEN
    if not purpose then
        local firstDependency, dependencies = nil, 0
        for id, edge in pairs(following[selected.id] or {}) do
            if edge.required then
                firstDependency = not firstDependency and id or math.min(firstDependency, id)
                dependencies = dependencies + 1
            end
        end
        if firstDependency then
            purpose = "Required for " .. QuestTitle(firstDependency)
                .. (dependencies > 1 and (" and %d more"):format(dependencies - 1) or "")
            purposeColor = UI.GOLD
        end
    end
    J.questRewardPurpose:SetShown(purpose ~= nil)
    J.questRewardPurpose:SetTextColor(unpack(purposeColor))
    if purpose then y = PlaceText(J.questRewardPurpose, 0, y, w, purpose) + 2 end

    local function Group(title, list, heading)
        title:SetShown(#list > 0 and heading ~= nil)
        if #list == 0 then return end
        if heading then y = PlaceText(title, 0, y + 5, w, heading) + 3 end
        local rowHeight = 0
        for i, reward in ipairs(list) do
            index = index + 1
            local icon = J.questRewards[index]
            if not icon then
                icon = UI.ItemIcon(J.quest.body, 34)
                icon.caption = UI.Text(icon, 13, false, UI.IVORY, true)
                icon.caption:SetPoint("TOPLEFT", icon, "TOPRIGHT", 6, -2)
                icon.caption:SetHeight(33)
                J.questRewards[index] = icon
            end
            local column = (i - 1) % columns
            icon:ClearAllPoints(); icon:SetPoint("TOPLEFT", column * columnWidth, -y)
            local details = rewards[reward]
            icon:SetItem(reward[1], reward[2], details.expected)
            icon.caption:SetWidth(columnWidth - 50)
            UI.Set(icon.caption, details.name)
            icon.caption:SetTextColor(unpack(details.color))
            icon.caption:SetHeight(0)
            local height = math.max(34, math.ceil(icon.caption:GetStringHeight() or 0) + 2)
            icon.caption:SetHeight(height)
            rowHeight = math.max(rowHeight, height)
            if column == columns - 1 or i == #list then
                y, rowHeight = y + rowHeight + 6, 0
            end
            icon.extra = details.note
            icon:Show()
        end
    end
    Group(J.questRewardTitle, fixed, #choices > 0 and "Guaranteed items" or nil)
    Group(J.questChoiceTitle, choices, "Choose a reward")
    for i = index + 1, #J.questRewards do J.questRewards[i]:Hide() end
    return y
end

local function MakeChecklistRow(width)
    local row = UI.Segment(J.questListBody, "", nil, nil, width, function(self)
        local data = self.quest
        if data.heading then J.questCollapsed[data.state] = not J.questCollapsed[data.state]
        else
            J.questName, J.questID = data.name, data.id
            J.questDetailsOpen, J.questTravelFeedback = false, nil
        end
        J.Paint()
    end)
    local face = CreateFrame("Frame", nil, row); face:SetAllPoints(); face:SetFrameLevel(row:GetFrameLevel() + 1)
    row.tint = R.Look.Solid(face, "BACKGROUND", UI.GOLD, .055); row.tint:SetPoint("TOPLEFT", 1, -1); row.tint:SetPoint("BOTTOMRIGHT", -1, 1)
    row.mark = face:CreateTexture(nil, "ARTWORK"); row.mark:SetPoint("LEFT", 9, 0); row.mark:SetSize(21, 21)
    row.heading = UI.Text(face, 17, true); row.heading:SetPoint("LEFT", 37, 0); row.heading:SetWidth(width - 46)
    row.emblem = face:CreateTexture(nil, "ARTWORK"); row.emblem:SetPoint("LEFT", 32, 0); row.emblem:SetSize(32, 32)
    UI.Icon(row.emblem, "quests", 32)
    local actionX, detailX = math.floor(width * .43), width - 164
    row.actionX, row.actionWidth = actionX, detailX - actionX - 9
    row.person = face:CreateTexture(nil, "ARTWORK")
    row.person:SetPoint("LEFT", actionX, 0); row.person:SetSize(27, 27)
    row.label = UI.Text(face, 17, true, UI.IVORY, true); row.label:SetPoint("LEFT", 71, 0); row.label:SetSize(actionX - 79, 36)
    if row.label.SetNonSpaceWrap then row.label:SetNonSpaceWrap(false) end
    row.action = UI.Text(face, 14, false, UI.IVORY, true); row.action:SetPoint("LEFT", actionX, 0); row.action:SetSize(row.actionWidth, 36)
    if row.action.SetNonSpaceWrap then row.action:SetNonSpaceWrap(false) end
    row.detail = UI.Text(face, 14, "strong", UI.MUTED, true); row.detail:SetPoint("LEFT", detailX, 0); row.detail:SetSize(61, 36)
    row.progress = UI.Progress(face, 45, 6); row.progress:SetPoint("BOTTOMLEFT", detailX, 5); row.progress:Hide()
    row.items = {}
    for i = 1, 2 do
        local icon = UI.ItemIcon(face, 25)
        row.items[i] = icon
    end
    row.pin = UI.Button(face, "Pin", nil, nil, 45, 25, function()
        local quest, nextStep = row.quest, row.nextStep
        if not quest or not nextStep or not CanMarkQuestLocation(nextStep.point) then return end
        if J.questID ~= quest.id or J.questName ~= quest.name then
            J.questName, J.questID = quest.name, quest.id
        end
        J.ActivateQuestGuidance(nextStep.point, nextStep.name, "mark")
    end)
    row.pin:SetPoint("RIGHT", -7, 0); row.pin:Hide()
    UI.Tip(row.pin, "Mark quest location", function() return row.fullAction end)
    UI.Tip(row, function(self) return self.quest.heading or self.quest.name end, function(self)
        return self.quest.heading and (self.quest.collapsed and "Expand section" or "Collapse section")
            or self.quest.status .. " · " .. self.fullAction
    end)
    return row
end

local function PaintChecklist(rows, log, selected, nextStep, read)
    if selected and J.questReveal then J.questCollapsed[selected.state] = false end
    local lines, counts, hiddenCompleted = J.QuestChecklist(rows, J.questQuery, J.questCollapsed, J.questShowCompleted)
    local w, y = J.questListBody:GetWidth(), 1
    UI.Set(J.questTotal, #rows .. (#rows == 1 and " quest" or " quests"))
    local x = 130
    for i, state in ipairs(QUEST_STATES) do
        local group, count = J.questCountChips[i], counts[state[1]]
        group:SetShown(count ~= nil)
        if count then
            UI.Set(group.label, count .. " " .. state[3])
            local width = math.max(78, (group.label:GetStringWidth() or 0) + 40)
            group:ClearAllPoints(); group:SetPoint("LEFT", x, 0); group:SetWidth(width)
            x = x + width + 6
        end
    end
    J.questCompleted:Select(J.questShowCompleted)
    J.questCompleted:SetText(J.questShowCompleted and "Hide completed" or "Show completed")
    if J.questTree.active then return end
    J.questListEmpty:SetShown(#lines == 0)
    J.questListRows = lines
    if #lines == 0 then
        local message
        if hiddenCompleted > 0 then
            message = (hiddenCompleted == 1 and "One completed quest is hidden." or
                (hiddenCompleted .. " completed quests are hidden.")) .. " Select Show completed to view."
        elseif #rows > 0 then message = "No quests match this search."
        elseif log == nil then message = "Quest log unavailable. This instance has no listed quests."
        else message = "No quests are listed for this instance." end
        y = PlaceText(J.questListEmpty, 8, 16, w - 16, message)
    end
    local selectedY, selectedHeight, focusY
    local markable = {}
    for i, quest in ipairs(lines) do
        local row = J.questCards[i] or MakeChecklistRow(w)
        J.questCards[i], row.quest = row, quest
        row:ClearAllPoints(); row:SetPoint("TOPLEFT", 0, -y); row:Show()
        local heading = quest.heading ~= nil
        row.heading:SetShown(heading); row.label:SetShown(not heading); row.emblem:SetShown(not heading)
        row.action:SetShown(not heading); row.detail:SetShown(not heading)
        row:SetHeight(heading and 33 or 48)
        row:Select(not heading and quest == selected)
        local style = questStates[quest.state]
        row.mark:SetTexture(style[5]); row.mark:SetDesaturated(quest.state == "unknown")
        row.heading:SetTextColor(unpack(style[4]))
        row.tint:SetShown(heading)
        local r, g, b = unpack(style[4])
        row.tint:SetColorTexture(r, g, b, .14)
        if heading then
            UI.Set(row.heading, (quest.collapsed and "+  " or "−  ") .. quest.heading .. "  (" .. quest.count .. ")")
            if quest.state == J.questFocusState then focusY = y end
        else UI.Set(row.label, quest.name) end
        for _, item in ipairs(row.items) do item:Hide() end
        row.nextStep = nil; row.pin:Hide(); row.progress:Hide()
        if heading then PaintQuestPortrait(row.person, nil); UI.FrameInstanceIcon(row.emblem, false) end
        if not heading then
            local action = quest == selected and nextStep or J.QuestAction(quest, read)
            local progress = J.QuestProgressText(quest)
            row.fullAction = action.title .. (action.note and ("\n" .. action.note) or "")
                .. (progress and ("\nProgress · " .. progress) or "")
            local concise = action.title
            if action.kind == "pickup" then concise = concise:match("^[^,]+") or concise end
            if quest.state == "active" and quest.objectives and #quest.objectives == 1 then
                concise = quest.objectives[1].label:gsub("[: ]+%d+%s*/%s*%d+%s*$", "")
            end
            local portrait = PaintQuestPortrait(row.person, action.portrait)
            local inset = portrait and 33 or 0
            row.action:ClearAllPoints(); row.action:SetPoint("LEFT", row.actionX + inset, 0)
            row.action:SetWidth(row.actionWidth - inset)
            UI.Set(row.action, concise)
            local canPin = false
            if not action.entry and ValidPoint(action.point) and (quest.state == "available" or quest.state == "turnin" or quest.state == "active") then
                local map = action.point[1]
                if markable[map] == nil then markable[map] = CanMarkQuestLocation(action.point) == true end
                canPin = markable[map]
            end
            row.nextStep = canPin and action or nil
            row.pin:SetShown(canPin == true)
            local fixed, choices = read.rewards(quest)
            local hero = quest.startItem or (fixed[1] and fixed[1][1]) or (choices[1] and choices[1][1])
            local reference = hero and A.Content.Item(hero)
            local item = hero and A.Items.Get(hero, reference and reference.name)
            local art = item and item.state == "ready" and item.icon
            if art then
                row.emblem:SetTexture(item.icon); row.emblem:SetTexCoord(.07, .93, .07, .93)
            else UI.Icon(row.emblem, "quests", 32) end
            UI.FrameInstanceIcon(row.emblem, art ~= nil and art ~= false)
            local total = math.min(#row.items, #fixed + #choices)
            for k = 1, total do
                local reward = fixed[k] or choices[k - #fixed]
                local icon = row.items[k]
                icon:ClearAllPoints(); icon:SetPoint("RIGHT", -(canPin and 57 or 8) - (total - k) * 27, 0)
                local ref = A.Content.Item(reward[1])
                icon:SetItem(reward[1], reward[2], ref and ref.name); icon:Show()
            end
            local details = {}
            if quest.min then details[#details + 1] = "Lv " .. quest.min end
            if progress and quest.state == "active" then
                details[#details + 1] = progress:gsub(" objectives$", "")
                row.progress:SetValue(J.QuestProgress(quest), UI.AMBER)
                row.progress:Show()
            end
            if #details == 0 then details[1] = quest.status end
            UI.Set(row.detail, table.concat(details, "\n"))
            -- Take the room the reward icons and Pin leave free, so a long status is not broken mid-word.
            row.detail:SetWidth(math.max(61, 160 - (canPin and 57 or 8) - total * 27))
            local height = 48
            for _, text in ipairs({ row.label, row.action, row.detail }) do
                text:SetHeight(0)
                local needed = math.ceil(text:GetStringHeight() or 0)
                text:SetHeight(math.max(36, needed + 2))
                height = math.max(height, needed + 10)
            end
            row:SetHeight(height)
        end
        if quest == selected then selectedY, selectedHeight = y, row:GetHeight() end
        y = y + row:GetHeight() + (heading and 3 or 5)
    end
    for i = #lines + 1, #J.questCards do J.questCards[i]:Hide() end
    SizeScroll(J.quests, J.questListBody, y, J.resetScroll or J.questReset)
    if focusY then
        J.quests:SetVerticalScroll(math.max(0, math.min(y - J.quests:GetHeight(), focusY)))
    elseif J.questReveal and selectedY then
        local view, start = J.quests:GetHeight(), J.quests:GetVerticalScroll()
        if selectedY < start or selectedY + selectedHeight > start + view then
            J.quests:SetVerticalScroll(math.max(0, math.min(y - view, selectedY - 30)))
        end
    end
    J.questReveal, J.questFocusState = false, nil
    J.questReset = false
end

local function PaintQuestNext(nextStep, w, y)
    local card = J.nextCard
    local go, step, map = J.questWaypointButton, J.questStepButton, J.questMapButton
    card:SetShown(not nextStep.statusOnly)
    if nextStep.statusOnly then
        go.step, go.sourceItem, go.point, go.destination, go.mode = nil, nil, nil, nil, nil
        step.entry, map.point = nil, nil
        go:Hide(); step:Hide(); map:Hide()
        return y
    end
    y = y + 10
    card:ClearAllPoints(); card:SetPoint("TOPLEFT", 0, -y); card:SetWidth(w)
    local inset = w - 24
    local portrait = PaintQuestPortrait(J.questDestination, nextStep.portrait)
    local headerWidth = w - (portrait and 88 or 50)
    local py = PlaceText(J.questNextTitle, 39, 8, headerWidth, "Next step") + 1
    py = PlaceText(J.questNext, 39, py, headerWidth, nextStep.title)
    local mode = J.QuestWaypointMode(nextStep.point)
    local note = nextStep.note
    if note and nextStep.title:find(note, 1, true) then note = nil end
    local location = QuestLocationText(nextStep.point, note):gsub("^ · ", "")
    if nextStep.pointSource then
        local destination = note and note .. " · " .. location or location
        note = nextStep.pointSource .. " · " .. destination
    elseif location ~= "" then
        note = note and (note:gsub("%.$", "") .. " · " .. location) or location
    end
    if not note and nextStep.kind and not mode and not nextStep.progressKnown then
        if J.CanViewQuestMap(nextStep.point) then note = "Preview this destination on the map."
        elseif not ValidPoint(nextStep.point) then note = "No verified map point for this step." end
    end
    if note then py = PlaceText(J.questTravelHint, 12, py + 4, inset, note) end
    J.questTravelHint:SetShown(note ~= nil)
    go.step = not mode and nextStep.entry and nextStep or nil
    go.sourceItem = nextStep.sourceItem
    go.point, go.destination, go.mode = nextStep.point, nextStep.name, mode
    go:SetShown(nextStep.entry ~= nil or mode ~= nil or nextStep.sourceItem ~= nil)
    step.entry = nextStep.entry
    step:SetShown(nextStep.entry ~= nil and mode ~= nil)
    map.point = nextStep.point
    map:SetShown(J.CanViewQuestMap(nextStep.point) == true)
    if go:IsShown() or map:IsShown() then
        local available = inset - (map:IsShown() and map:GetWidth() + 6 or 0)
        local split = step:IsShown()
        local width = split and math.floor((available - 6) * .46) or available
        if go:IsShown() then
            go:SetWidth(width)
            local verb = mode == "navigate" and "Navigate" or "Pin"
            local label = split and verb .. " location" or verb .. (mode == "navigate" and " to " or " ") .. (nextStep.kind or "location")
            go:SetText(go.step and "Open prerequisite" or go.sourceItem and "Find the starter item"
                or mode == "switch" and "Switch route" or label)
            R.CraftLook.Control(go, split and "secondary" or "confirmation")
            go:ClearAllPoints()
            if split then
                step:SetWidth(available - width - 6)
                step:ClearAllPoints(); step:SetPoint("TOPLEFT", 12, -(py + 7))
                go:SetPoint("LEFT", step, "RIGHT", 6, 0)
            else
                go:SetPoint("TOPLEFT", 12, -(py + 7))
            end
        end
        map:ClearAllPoints(); map:SetPoint("TOPRIGHT", -12, -(py + 7))
        py = py + 37
    end
    card:SetHeight(py + 10)
    return y + card:GetHeight(), nextStep.entry
end

local function PaintQuestTravelFeedback(w, y)
    local cancel = J.questCancelButton
    cancel:SetShown(J.QuestTravel() ~= nil)
    if cancel:IsShown() then
        cancel:ClearAllPoints(); cancel:SetPoint("TOPLEFT", 0, -(y + 7))
        y = y + 40
    end
    if J.questTravelFeedback then y = PlaceText(J.questTravelStatus, 0, y + 6, w, J.questTravelFeedback) end
    J.questTravelStatus:SetShown(J.questTravelFeedback ~= nil)
    return y
end

local function PaintQuestLocations(selected, w, y)
    local near, far = J.questPickupCard, J.questTurnInCard
    local half = math.floor((w - 8) / 2)
    local pickup = selected.start or QuestStartItemName(selected)
        or selected.offer and selected.offer.point and "Quest map pickup"
    local function Name(label) return label and (label:match("^[^,]+") or label) end
    local function Nearby(a, b)
        return ValidPoint(a) and ValidPoint(b) and a[1] == b[1]
            and math.abs(a[2] - b[2]) < .008 and math.abs(a[3] - b[3]) < .008
    end
    local same = pickup and Name(selected.turnIn) == Name(pickup) and Nearby(selected.startPoint, selected.endPoint)
    local split = pickup and selected.turnIn and not same
    local width = split and half or w
    local function Place(card, x, headline, label, point, eligible, portrait)
        card:SetShown(label ~= nil)
        card.hit.point, card.hit.destination, card.hit.headline = point, label, headline
        card.hit.mode = eligible and (J.QuestWaypointMode(point, true) or (J.CanViewQuestMap(point) and "map" or nil)) or nil
        card.hit.disabledReason = not eligible and "Follow the current next step above."
            or ValidPoint(point) and "A supported waypoint service is unavailable." or "Coordinates are unavailable."
        if not label then return 0 end
        card:ClearAllPoints(); card:SetPoint("TOPLEFT", x, -y); card:SetWidth(width)
        local image = PaintQuestPortrait(card.portrait, portrait)
        local inset = image and 50 or 9
        local py = PlaceText(card.title, inset, 7, width - inset - (card.hit.mode and 42 or 9), headline) + 1
        local location = QuestLocationText(point, label):gsub("^ · ", "")
        py = PlaceText(card.location, inset, py, width - inset - 8, label .. (location ~= "" and ("\n" .. location) or ""))
        card.hint:SetShown(card.hit.mode ~= nil)
        card.hit:SetEnabled(card.hit.mode ~= nil)
        if card.hit.mode then UI.Set(card.hint, card.hit.mode == "map" and "Map" or "Pin") end
        card:SetHeight(math.max(py + 7, image and 50 or 0))
        return card:GetHeight()
    end
    local returning = selected.state == "active" or selected.state == "turnin"
    local pickupEligible = not selected.pickupBlocked and not selected.missing and not selected.unresolved
        and not returning and selected.state ~= "complete" and not selected.hasStarter
    local pickupPoint = same and returning and selected.endPoint or selected.startPoint
    local pickupHeading = same and (returning and "Turn in" or "Pickup & turn-in") or "Pickup"
    local a = Place(near, 0, pickupHeading, pickup, pickupPoint,
        pickupEligible or same and returning, selected.startPortrait or same and selected.turnInPortrait)
    local b = Place(far, split and half + 8 or 0, "Turn in", not same and selected.turnIn or nil, selected.endPoint,
        returning, selected.turnInPortrait)
    return y + math.max(a, b)
end

local function QuestRewardSummary(id, reference)
    local xp = id and QuestCall(GetQuestLogRewardXP, id)
    local money = id and QuestCall(GetQuestLogRewardMoney, id)
    local reputation = id and QuestCall(C_QuestLog and C_QuestLog.GetQuestLogMajorFactionReputationRewards, id)
    local listedMoney = reference and reference.rewardMoney
    if money == nil then money = listedMoney end
    local values = {}
    if type(xp) == "number" and xp > 0 then values[#values + 1] = xp .. " XP"
    elseif xp == nil and reference and reference.rewardXP then values[#values + 1] = "XP varies by level" end
    if type(money) == "number" and money > 0 then values[#values + 1] = UI.Money(money) end
    if type(reputation) == "table" then
        for i = 1, math.min(6, #reputation) do
            local entry = A.Ids.Plain(reputation[i])
            local amount = type(entry) == "table" and A.Ids.Plain(entry.rewardAmount)
            local id = type(entry) == "table" and A.Ids.Plain(entry.factionID)
            local faction = type(id) == "number" and QuestCall(C_Reputation and C_Reputation.GetFactionDataByID, id)
            local name = type(faction) == "table" and A.Ids.Plain(faction.name)
            if type(amount) == "number" and amount > 0 and type(name) == "string" then values[#values + 1] = amount .. " reputation with " .. name end
        end
    end
    local charge = type(money) == "number" and money < 0 and money
        or type(listedMoney) == "number" and listedMoney < 0 and listedMoney
    return values, charge and UI.Money(-charge) or nil
end
J.QuestRewardSummary = QuestRewardSummary

local function PaintQuestObjectives(selected, w, y, shownObjective)
    local show = selected.goal ~= nil and not shownObjective
    J.questGoalsTitle:SetShown(show)
    J.questGoal:SetShown(show and not selected.objectives)
    if show then
        local caption = selected.objectives and ("Objectives · " .. selected.objectivesDone .. "/" .. #selected.objectives) or "Objectives"
        y = PlaceText(J.questGoalsTitle, 0, y + 12, w, caption) + 4
        if not selected.objectives then y = PlaceText(J.questGoal, 0, y, w, selected.goal) end
    end
    local objectives = not shownObjective and selected.objectives or {}
    for i, objective in ipairs(objectives) do
        local row = J.questObjectives[i]
        if not row then
            row = { mark = J.quest.body:CreateTexture(nil, "ARTWORK"), text = TextBlock(J.quest.body, 14) }
            row.mark:SetSize(15, 15)
            J.questObjectives[i] = row
        end
        row.mark:ClearAllPoints(); row.mark:SetPoint("TOPLEFT", 0, -y)
        row.mark:SetTexture(objective.done and UI.DONE or UI.TODO)
        row.mark:Show(); row.text:Show()
        y = PlaceText(row.text, 21, y, w - 21, objective.label)
    end
    for i = #objectives + 1, #J.questObjectives do
        J.questObjectives[i].mark:Hide(); J.questObjectives[i].text:Hide()
    end
    return y
end

local function CacheQuestReads(read)
    local results = {}
    return function(id)
        if not id then return end
        local result = results[id]
        if not result then
            result = { read(id) }
            results[id] = result
        end
        return result[1], result[2]
    end
end

local function PaintQuests(inst)
    -- A paint can revisit the same prerequisites in several rows, details and other quest trees.
    -- Read each shared fact once during this paint. Refresh on the next paint to keep progress live.
    local cache = {}
    local _, class = QuestCall(UnitClass, "player")
    local read = { done = CacheQuestReads(A.Readiness.QuestDone), log = CacheQuestReads(QuestLogState),
        waypoint = CacheQuestReads(ActiveQuestPoint), level = A.Recommend.Level(), class = class,
        rewards = function(quest)
            if not cache[quest] then cache[quest] = { QuestRewards(quest.logID, quest) } end
            return unpack(cache[quest])
        end }
    local rows, log = QuestRows(inst, read)
    local query = (J.questQuery or ""):lower()
    local selected = J.SelectQuest(rows, J.questID, J.questName, query, J.questShowCompleted, J.questReveal)
    if J.questFocusState and (not selected or selected.state ~= J.questFocusState) then
        for _, quest in ipairs(rows) do
            if quest.state == J.questFocusState then selected = quest; break end
        end
    end
    if selected and J.paintedQuest ~= (selected.id or selected.name) then
        J.questDetailsOpen = false
        if J.questTravelFeedbackQuest ~= (selected.id or selected.name) then J.questTravelFeedback = nil end
    end
    J.questName, J.questID = selected and selected.name, selected and selected.id
    if selected and selected.state == "complete" then J.questShowCompleted = true end
    local nextStep = selected and J.QuestAction(selected, read)
    DrawQuestTree(selected, rows, read, nextStep)
    PaintChecklist(rows, log, selected, nextStep, read)
    J.questScroll:SetShown(selected ~= nil)
    if not selected then return end
    local w = J.quest:GetWidth() - 24
    local heading = J.quest.title
    J.quest:SetTitle(selected.name)
    heading:SetWidth(J.quest:GetWidth() - 65); heading:SetHeight(0)
    local titleHeight = math.max(24, math.ceil(heading:GetStringHeight() or 0) + 2)
    heading:SetHeight(titleHeight)
    local headerHeight = math.max(44, titleHeight + 16)
    J.quest.body:ClearAllPoints()
    J.quest.body:SetPoint("TOPLEFT", 12, -headerHeight); J.quest.body:SetPoint("BOTTOMRIGHT", -12, 10)
    local y = PlaceText(J.questStatus, 0, 0, w, selected.status)
    J.questStatus:SetTextColor(unpack(selected.statusColor or UI.GOLD))
    local details = {}
    if selected.min and selected.status ~= ("Requires level " .. selected.min) then
        details[#details + 1] = "Min level " .. selected.min
    end
    if selected.level and selected.level ~= selected.min then details[#details + 1] = "Quest level " .. selected.level end
    if selected.side and selected.side ~= "Both" and selected.status ~= selected.side .. " only" then details[#details + 1] = selected.side end
    if #details > 0 then y = PlaceText(J.questLevels, 0, y + 1, w, table.concat(details, " · ")) end
    J.questLevels:SetShown(#details > 0)
    local progress = (selected.state == "active" or selected.state == "turnin") and J.QuestProgress(selected) or nil
    local bar = J.questProgress
    bar:SetShown(progress ~= nil)
    if progress then
        bar:ClearAllPoints(); bar:SetPoint("TOPLEFT", 0, -(y + 3)); bar:SetWidth(w)
        bar:SetValue(progress, selected.state == "turnin" and UI.GREEN or UI.AMBER)
        y = y + 10
    end
    local nextEntry
    y, nextEntry = PaintQuestNext(nextStep, w, y)
    y = PaintQuestTravelFeedback(w, y)
    local active = selected.state == "active"
    local preparing = selected.state == "locked" or selected.state == "unavailable" or selected.missing or selected.unresolved
    if active then y = PaintQuestObjectives(selected, w, y, nextStep.shownObjective) end
    if not preparing then y = PaintQuestLocations(selected, w, y + 8) end
    local rewards, cost = QuestRewardSummary(selected.logID, selected)
    local fixed, choices = read.rewards(selected)
    local hasRewards = #rewards + #fixed + #choices > 0
    J.questRewardHeading:SetShown(hasRewards or cost ~= nil)
    if hasRewards or cost then
        local caption = cost and (hasRewards and "Costs and rewards" or "Cost") or "Rewards"
        y = PlaceText(J.questRewardHeading, 0, y + 9, w, caption)
    end
    J.questRewardCost:SetShown(cost ~= nil)
    if cost then y = PlaceText(J.questRewardCost, 0, y, w, "Listed fee · " .. cost) end
    if #rewards > 0 then y = PlaceText(J.questRewardMeta, 0, y, w, table.concat(rewards, " · ")) end
    J.questRewardMeta:SetShown(#rewards > 0)
    y = PaintQuestRewards(selected, w, y + (hasRewards and 3 or 0), read)
    if preparing then y = PaintQuestLocations(selected, w, y + 6) end
    if not active then y = PaintQuestObjectives(selected, w, y) end
    J.questLogButton.questID = selected.logID
    local canOpenQuestLog = selected.logID ~= nil and type(QuestMapFrame_OpenToQuestDetails) == "function"
    J.questLogButton:SetShown(canOpenQuestLog)
    J.questPrereq:ClearAllPoints(); J.questPrereq:SetPoint("TOPLEFT", 0, -(y + 12))
    local steps = QuestChainSteps(selected, read.done)
    J.questPrereq:SetText(#steps > 0 and ("Quest chain (" .. #steps .. ")") or "Quest details")
    J.questPrereq:Select(J.questDetailsOpen)
    if canOpenQuestLog then
        J.questLogButton:ClearAllPoints(); J.questLogButton:SetPoint("LEFT", J.questPrereq, "RIGHT", 7, 0)
    end
    y = y + 38
    local prereq = selected.prereq
    if selected.side and selected.side ~= "Both" then prereq = selected.side .. " quest" .. (prereq and (" · " .. prereq) or "") end
    J.questNeeds:SetShown(J.questDetailsOpen and prereq ~= nil)
    if J.questDetailsOpen and prereq then y = PlaceText(J.questNeeds, 0, y + 7, w, prereq) end
    y = QuestChain(steps, nextEntry, w, y)
    J.questSource:SetShown(J.questDetailsOpen)
    if J.questDetailsOpen then
        y = PlaceText(J.questSource, 0, y + 10, w, selected.provenance == "observed" and "From your quest log."
            or selected.supplemental and "Forever quest reference · AllTheThings and Efficient Games. Current progress comes from your quest log."
            or selected.provenance == "foreverreference" and "Forever quest reference · AllTheThings."
            or "Classic quest reference.")
    end
    J.quest:SetHeight(y + headerHeight + 12)
    SizeScroll(J.questScroll, J.questBody, J.quest:GetHeight(), J.resetScroll or J.paintedQuest ~= (selected.id or selected.name))
    J.paintedQuest = selected.id or selected.name
end

function J.Paint()
    local inst = J.selected
    if not inst then return end
    J.banner:SetInstance(inst, J.tab == "quests" and .53 or .45)
    UI.SetInstanceIcon(J.heroIcon, inst)
    UI.Set(J.name, inst.name)
    local current = A.Content.IsAvailable(inst)
    local level = W.LevelText(inst)
    if J.tab == "quests" then
        level = level:gsub("^(%S+)", "%1 quests", 1)
    elseif inst.kind == "dungeon" then
        level = level .. " · " .. (inst.size or 5) .. " players"
    end
    UI.Set(J.meta, not current and A.Content.AvailabilityLabel(inst) or level .. (inst.zone and (" · " .. inst.zone) or ""))
    J.tabs.prep:SetEnabled(current)
    local canFind = current and inst.kind == "dungeon"
    J.find:SetEnabled(canFind)
    J.find:SetShown(canFind)
    J.instancePicker:Refresh()
    UI.Set(J.instanceTrail, inst.zone and (inst.zone .. "  ›  " .. inst.name) or inst.name)
    if not current and J.tab == "prep" then SetTab("overview", true) end
    if not current then
        J.provenance = A.Content.AvailabilityLabel(inst) .. ". This archive keeps reference and history available."
    elseif inst.factsVerified then
        J.provenance = "Instance details and listed encounters draw on official Forever material. Rewards and quests carry their own source labels."
    else
        J.provenance = (inst.provenance == "forever" and "Instance confirmed in Forever's client files." or "Instance presence remains unverified on Forever.")
            .. " Loot, quests and directions show their individual source."
    end
    local tab = J.tab
    if tab == "overview" then
        PaintOverview(inst)
    elseif tab == "bosses" then
        PaintBosses(inst)
    elseif tab == "loot" then
        local _, class; if UnitClass then _, class = UnitClass("player") end
        local rows = A.Loot.Search({ instance = inst.id, boss = J.lootBossKey, usable = J.lootUsable and A.Ids.Plain(class) or nil })
        J.lootBoss:Refresh()
        J.lootCount:SetText(#rows .. (#rows == 1 and " source" or " sources"))
        J.loot:SetData(rows, J.lootBossKey and "No drops match this encounter. Choose All bosses to browse the rest of the instance." or "No drops listed. Observed drops appear as you record runs.")
    elseif tab == "quests" then
        PaintQuests(inst)
    elseif tab == "map" then
        PaintMap(inst)
        RefreshRoute(inst)
    elseif tab == "prep" then
        PaintPrep(inst)
    elseif tab == "history" then
        local runs = A.Runs.History({ instance = inst.id }, 200)
        J.history:SetData(runs, "")
        J.history.empty:Hide()
        J.historyEmpty:SetShown(#runs == 0)
        if #runs == 0 then
            J.historyEmpty:Set("No recorded adventures", "Runs of " .. inst.name .. " appear here after the tracker records them.",
                "Find a group", function() W.FindGroups(inst) end, "diagTimeline")
        end
    end
    J.resetScroll = false
end

function J.Select(inst)
    if J.selected ~= inst then
        J.boss, J.lootBossKey, J.questName, J.wing, J.floor = nil, nil, nil, nil, 1
        J.revealBoss = nil
        if J.map then J.map.approachRequested, J.map.requestedFloor = false, nil end
        J.questID, J.questQuery = nil, ""
        J.questDetailsOpen, J.questTravelFeedback = false, nil
        if J.questSearch then
            J.questSearch:SetText("")
            J.questTree.want = false
        end
        for _, key in ipairs({ "loot", "bossList", "quests", "history" }) do
            if J[key] then J[key].offset = 0 end
        end
        J.resetScroll = true
    end
    J.selected = inst
end
function J.Refresh()
    local list = Instances()
    local visible, index = {}, {}
    for i, inst in ipairs(list) do visible[inst], index[inst] = true, i end
    if #list > 0 and not visible[J.selected] then
        local top = A.Recommend.Top(1)[1]
        J.Select(top and visible[top.instance] and top.instance or list[1])
        J.scrollPending = true
    end
    J.list:SetData(list, "No matching instances.")
    J.detail:SetShown(#list > 0 and J.tab ~= "quests"); J.detailEmpty:SetShown(#list == 0)
    J.bannerFrame:SetShown(#list > 0); J.instanceTrail:SetShown(#list > 0)
    if J.questWorkspace then
        J.questWorkspace:SetShown(#list > 0 and J.tab == "quests")
        J.cat:SetShown(J.tab ~= "quests" or #list == 0)
    end
    if #list == 0 then
        J.detailEmpty:Set("No matching adventures", "Try another instance name or clear the catalogue filters.", "Clear filters", function()
            J.kind, J.text, J.fits = "all", "", false; J.search:SetText(""); J.Refresh()
        end, "journeyChronicle")
    end
    for id, b in pairs(J.seg) do b:Select(id == J.kind) end
    J.fitBtn:Select(J.fits)
    if J.scrollPending and index[J.selected] then J.list:ScrollTo(index[J.selected]); J.scrollPending = false end
    if #list > 0 then J.Paint() end
end

W.Register("journal", { label = "Adventure Journal", icon = "journeyChronicle",
    tip = "Every dungeon and raid: what it is, its bosses, loot, quests, map, what to bring and your runs there.",
    Build = Build,
    Shown = function(arg)
        local id, tab, boss, quest, questID, questTree = arg, nil, nil, nil, nil, nil
        if type(arg) == "table" then id, tab, boss, quest, questID, questTree = arg.instance, arg.tab, arg.boss, arg.quest, arg.questID, arg.questTree end
        local inst = id and A.Content.Instance(id)
        if inst then
            if not A.Content.IsAvailable(inst) then J.kind, J.fits = "reference", false
            elseif J.kind ~= "all" and J.kind ~= inst.kind then J.kind = "all" end
            if J.text ~= "" and not inst.name:lower():find(J.text:lower(), 1, true) then J.text = ""; J.search:SetText("") end
            local level = A.Recommend.Level()
            if J.fits and level and inst.levels and (level < inst.levels[1] - 3 or level > inst.levels[2] + 3) then J.fits = false end
            J.Select(inst)
            local encounter = A.Content.BossByKey(inst, boss)
            if encounter then J.boss, J.wing, J.revealBoss = encounter, nil, true end
            if encounter and tab == "loot" then J.lootBossKey = encounter.key end
            if quest or questID then
                BuildTab("quests")
                J.questName, J.questID, J.questQuery = quest, questID, ""
                J.questReveal = true
                J.questSearch:SetText("")
                J.questTree.want = questTree == true
            elseif questTree ~= nil then
                BuildTab("quests")
                J.questTree.want = questTree == true
            end
        end
        SetTab(tab or (inst and "overview") or J.tab, true)
        if inst and tab == "map" and type(arg) == "table" and arg.mapFloor then
            J.map.requestedFloor = arg.mapFloor
        end
        if type(arg) == "table" and arg.tankAssist == true and tab == "map" then
            J.map.tankRequested, J.map.previewRequested = true, false
            J.map.trackerRoute = arg.trackerRoute == true
        end
        J.scrollPending = true
    end,
    Render = function() J.Refresh() end })
