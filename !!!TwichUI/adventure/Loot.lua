-- Adventure Center: the wishlist and the Loot Index's rows.
-- One wishlist (account-wide, in TwichUIAdventureDB) feeds the Loot Index stars, Group Finder recommendations and
-- badges, the tracker's remaining-drops count and the run summary. Sources are the bundled reference ("inherited")
-- and drops this account saw after a kill ("observed"); the index shows which.
local R = TwichUI
local A = R.Adventure or {}
R.Adventure = A
local L = {}
A.Loot = L
local Store, Content, Items = A.Store, A.Content, A.Items

L.version = 0         -- bumps on every wishlist or observed change: consumers cache by it
local function Changed() L.version = L.version + 1; if A.Changed then A.Changed("loot") end end

---------------------------------------------------------------------------
-- Wishlist
---------------------------------------------------------------------------
function L.IsWished(id) return Store.DB().wishlist[id] ~= nil end
function L.SetWished(id, on)
    if type(id) ~= "number" or id < 1 or id % 1 ~= 0 then return false end
    local list = Store.DB().wishlist
    if on then
        if list[id] then return true end
        local n = 0
        for _ in pairs(list) do n = n + 1 end
        if n >= Store.LIMITS.wishlist then return false, "The wishlist is full (" .. Store.LIMITS.wishlist .. " items)." end
        list[id] = { t = time() }
    else
        if not list[id] then return true end
        list[id] = nil
    end
    Changed()
    return true
end
function L.Toggle(id) return L.SetWished(id, not L.IsWished(id)) end
function L.Wishlist()
    local out = {}
    for id in pairs(Store.DB().wishlist) do out[#out + 1] = id end
    table.sort(out)
    return out
end

---------------------------------------------------------------------------
-- Observed drops and encounters (this account's own evidence)
---------------------------------------------------------------------------
local function Count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
function L.ObserveDrop(instanceID, itemID, bossKey)
    if type(instanceID) ~= "number" or type(itemID) ~= "number" then return end
    local drops = Store.DB().observed.drops
    local list = drops[instanceID]
    if not list then
        if Count(drops) >= 200 then return end
        list = {}; drops[instanceID] = list
    end
    local row = list[itemID]
    if not row then
        if Count(list) >= 300 then return end
        row = { n = 0 }; list[itemID] = row
    end
    row.n, row.t = math.min(row.n + 1, 100000), time()
    if bossKey and not row.boss then row.boss = bossKey end
    Changed()
end
function L.ObserveEncounter(encounterID, instanceID, name)
    if type(encounterID) ~= "number" or type(name) ~= "string" then return end
    local list = Store.DB().observed.encounters
    if not list[encounterID] and Count(list) >= Store.LIMITS.encounters then return end
    list[encounterID] = { instance = instanceID, name = name:sub(1, 80), t = time() }
end
function L.EncounterName(encounterID)
    local row = Store.DB().observed.encounters[encounterID]
    return row and row.name
end

---------------------------------------------------------------------------
-- Rows for one instance, one boss, or the global index
---------------------------------------------------------------------------
-- Every source of every item, bundled and observed, as rows: { item, instance, boss, bossName, kind, provenance, n? }
local rowsCache, rowsVersion
local wishCache, wishVersion
Items.OnReady("sources", function() rowsCache, wishCache = nil, nil end)
local function SourceKey(id, source)
    return table.concat({ id, source.kind or "", source.instance or "", source.faction or "", source.boss or "",
        source.questID or source.quest or "", source.dropType or "", source.sourceLabel or "" }, "|")
end
-- An index row reads through to its source and item rather than copying them: there are thousands. What is set on a
-- row (the client's answer, an observation) stays on the row.
local FROM_ENTRY = { refSlot = "slot", refQuality = "quality", armor = "armor" }
local ROW = { __index = function(row, key)
    local source, entry = rawget(row, "source"), rawget(row, "entry")
    if not source then return nil end
    if key == "expected" then return source.expected or entry.name end
    local field = FROM_ENTRY[key]
    if field then return entry[field] end
    return source[key]
end }
local function AllRows()
    if rowsCache and rowsVersion == L.version then return rowsCache end
    local rows, seen = {}, {}
    for id, entry in pairs(Content.Items()) do
        for _, src in ipairs(entry.sources) do
            local key = SourceKey(id, src)
            if not seen[key] then
                local row = setmetatable({ item = id, source = src, entry = entry }, ROW)
                seen[key], rows[#rows + 1] = row, row
            end
        end
    end
    for instanceID, list in pairs(Store.DB().observed.drops) do
        local inst = Content.ForInstance(instanceID)
        for id, obs in pairs(list) do
            local encounter = Content.BossByKey(inst, obs.boss)
            local boss = encounter and encounter.key or obs.boss
            local row = { item = id, instance = inst and inst.id or instanceID, boss = boss, bossName = encounter and encounter.name,
                kind = inst and inst.kind or "dungeon", provenance = "observed", observed = obs.n }
            local key = SourceKey(id, row)
            local reference = seen[key]
            if boss then
                row.dropType = "boss"
                reference = seen[SourceKey(id, row)] or reference
            end
            if reference and Items.Get(id, reference.expected).state == "ready" then
                reference.observed, reference.provenance = obs.n, "observed"
            else
                seen[key], rows[#rows + 1] = row, row
            end
        end
    end
    rowsCache, rowsVersion = rows, L.version
    return rows
end
L.AllRows = AllRows

-- The slot and quality of a row: the client's answer once loaded, else the reference's.
function L.SlotOf(row)
    local info = row.info or Items.Get(row.item, row.expected)
    local client = info and info.equipLoc and Items.Slot(info)
    if client and client ~= "Other" then return client end
    return row.refSlot or client
end
function L.QualityOf(row)
    local info = row.info or Items.Get(row.item, row.expected)
    return (info and info.quality) or row.refQuality
end
local ARMOR_NAME = { [1] = "Cloth", [2] = "Leather", [3] = "Mail", [4] = "Plate" }
function L.ArmorOf(row)
    local info = row.info or Items.Get(row.item, row.expected)
    if info and info.classID == 4 and ARMOR_NAME[info.subclassID] then return ARMOR_NAME[info.subclassID] end
    return row.armor
end
-- Can this class wear it, by the reference's armour type when the client has not answered yet.
local WEARS = { Cloth = true, Leather = { WARRIOR=1, PALADIN=1, HUNTER=1, ROGUE=1, SHAMAN=1, DRUID=1 },
    Mail = { WARRIOR=1, PALADIN=1, HUNTER=1, SHAMAN=1 }, Plate = { WARRIOR=1, PALADIN=1 } }
function L.UsableBy(row, class)
    local info = row.info or Items.Get(row.item, row.expected)
    local verdict = Items.Usable(info, class)
    if verdict ~= "unknown" then return verdict end
    local armor = row.armor
    if armor and WEARS[armor] and class then
        if WEARS[armor] == true then return "yes" end
        return WEARS[armor][class] and "approx" or "no"
    end
    return "unknown"
end

function L.IsEquipment(row)
    local info = row.info or Items.Get(row.item, row.expected)
    if info and info.equipLoc and info.equipLoc ~= "" then
        return R.GearEval and R.GearEval.SlotsFor(info.equipLoc) ~= nil
    end
    return info and info.state == "loading" and row.refSlot and row.refSlot ~= "Other" and row.refSlot ~= "Bag"
end

local function ArchivedSource(row, inst)
    return inst and not Content.IsAvailable(inst) and row.provenance ~= "observed"
end

function L.AroundLevel(row, level, side)
    if not level then return false end
    local inst = row.instance and Content.Instance(row.instance)
    if not inst or not inst.levels or ArchivedSource(row, inst) or (side and inst.side and side ~= inst.side) then return false end
    local minLevel = row.info and row.info.state == "ready" and row.info.minLevel
    if inst.levels[1] > level + 3 or inst.levels[2] < level - 5 or minLevel and minLevel > level + 3 then return false end
    local relevance = (inst.levels[1] > level and 2 or inst.levels[2] < level and 4 or 0) + (minLevel and minLevel > level and 1 or 0)
    return true, relevance
end

local hints, hintCount, hintLevel, hintClass = {}, 0
local function ForgetHints()
    hints, hintCount = {}, 0
end
if R.GearHints and R.GearHints.OnChange then
    R.GearHints:OnChange(function()
        ForgetHints()
        if A.active and A.Changed then A.Changed("gear") end
    end)
end

function L.Upgrade(row, level, class)
    if not (R.GearEval and R.GearHints and R.GearHints.Judge) or L.UsableBy(row, class) == "no" then return nil end
    if row.instance and ArchivedSource(row, Content.Instance(row.instance)) then return nil end
    local info = row.info or Items.Get(row.item, row.expected)
    if not (info and info.state == "ready" and info.link and R.GearEval.SlotsFor(info.equipLoc)) then return nil end
    if hintLevel ~= level or hintClass ~= class then ForgetHints(); hintLevel, hintClass = level, class end
    local cached = hints[info.link]
    if cached then return cached end
    local lines = Items.EquipmentLines(info, level)
    if not lines then return nil end
    local ok, hint = pcall(R.GearHints.Judge, info.link, lines)
    if not (ok and hint and hint.result) or hint.level then return nil end
    local verdict = hint.result.verdict
    if verdict == "likely" or verdict == "possible" or verdict == "empty" then
        if hintCount < 400 and R.GearHints.OnChange then
            hints[info.link], hintCount = hint, hintCount + 1
        end
        return hint
    end
end

-- filters: { text, instance, boss, kind ("dungeon"/"raid"/"reputation"/"key"/"quest"), slot, quality, armor, usable (class token),
-- wished = true, owned = true }. Returns rows with .info (Items.Get) attached, sorted by instance order, boss, name.
function L.Search(filters)
    filters = filters or {}
    local text = type(filters.text) == "string" and filters.text:lower() or ""
    local out = {}
    local get = filters.browse and Items.Browse or Items.Get
    local rows = AllRows()
    if filters.wished and Content.Unlisted then
        -- wished items the journal no longer lists stay in the wishlist, where they can be unstarred
        local have
        for _, id in ipairs(L.Wishlist()) do
            local entry = Content.Unlisted(id)
            if entry then
                if not have then
                    have = {}
                    local copy = {}
                    for i, row in ipairs(rows) do copy[i], have[row.item] = row, true end
                    rows = copy
                end
                if not have[id] then rows[#rows + 1] = setmetatable({ item = id, source = entry.source, entry = entry }, ROW) end
            end
        end
    end
    for _, row in ipairs(rows) do
        local ok = true
        local inst = row.instance and Content.Instance(row.instance)
        if not filters.instance and not filters.wished and ArchivedSource(row, inst) then ok = false end
        if filters.item and row.item ~= filters.item then ok = false end
        if filters.instance and row.instance ~= filters.instance then ok = false end
        if ok and filters.boss and row.boss ~= filters.boss then ok = false end
        if ok and filters.kind and row.kind ~= filters.kind then ok = false end
        if ok and filters.faction and row.faction ~= filters.faction then ok = false end
        if ok and filters.wished and not L.IsWished(row.item) then ok = false end
        local info
        if ok then
            info = get(row.item, row.expected)
            row.info = info
            if filters.slot and L.SlotOf(row) ~= filters.slot then ok = false end
            if ok and filters.quality and L.QualityOf(row) ~= filters.quality then ok = false end
            if ok and filters.armor and L.ArmorOf(row) ~= filters.armor then ok = false end
            if ok and filters.usable and L.UsableBy(row, filters.usable) == "no" then ok = false end
            if ok and filters.equipment and not L.IsEquipment(row) then ok = false end
            if ok and filters.owned ~= nil then
                local n = Items.Count(row.item, true)
                if filters.owned == true and not (n and n > 0) then ok = false end
                if filters.owned == false and n and n > 0 then ok = false end
            end
        end
        if ok and text ~= "" then
            local inst = row.instance and Content.Instance(row.instance)
            local hay = (row.expected or "") .. " " .. (info and info.name or "") .. " " .. (row.bossName or row.sourceLabel or "") .. " " .. (inst and inst.name or "")
                .. " " .. (row.factionName or "") .. " " .. (row.quest or "")
            if not hay:lower():find(text, 1, true) then ok = false end
        end
        if ok then out[#out + 1] = row end
    end
    table.sort(out, function(a, b)
        local ai, bi = a.instance or 0, b.instance or 0
        if ai ~= bi then return ai < bi end
        local ab, bb = a.boss or "", b.boss or ""
        if ab ~= bb then
            local an, bn = tonumber(ab:match(":(%d+)$")) or 99, tonumber(bb:match(":(%d+)$")) or 99
            if an ~= bn then return an < bn end
        end
        local ac, bc = a.chance or -1, b.chance or -1   -- the likeliest drops first
        if ac ~= bc then return ac > bc end
        local an, bn = a.info and a.info.name or a.expected or "", b.info and b.info.name or b.expected or ""
        if an ~= bn then return an < bn end
        if a.item ~= b.item then return a.item < b.item end
        return SourceKey(a.item, a) < SourceKey(b.item, b)
    end)
    return out
end

-- Wishlist drops by instance and by boss, built once per wishlist/observation version.
function L.WishedByInstance()
    if wishCache and wishVersion == L.version then return wishCache end
    local by = {}
    local wishlist = Store.DB().wishlist
    if next(wishlist) == nil then
        wishCache, wishVersion = by, L.version
        return by
    end
    for _, row in ipairs(AllRows()) do
        if row.instance and wishlist[row.item] and row.kind ~= "key"
            and row.provenance ~= "historicalobserved" and row.dropType ~= "questobjective" then
            local info = Items.Get(row.item, row.expected)
            if row.provenance == "observed" or (info.state ~= "mismatch" and info.state ~= "unavailable") then
                local t = by[row.instance]
                if not t then t = { count = 0, items = {}, bosses = {} }; by[row.instance] = t end
                if not t.items[row.item] then t.items[row.item] = true; t.count = t.count + 1 end
                if row.boss then
                    t.bosses[row.boss] = t.bosses[row.boss] or {}
                    t.bosses[row.boss][row.item] = true
                end
            end
        end
    end
    wishCache, wishVersion = by, L.version
    return by
end
function L.WishedCount(instanceID)
    local t = L.WishedByInstance()[instanceID]
    return t and t.count or 0, t
end
