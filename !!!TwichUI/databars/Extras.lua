-- Read-only snapshots and explicit click services used by the instrument UI.
local R = TwichUI
local D = R.Databars
local Whole, Number = D.Whole, D.Number

local function Text(value)
    if D.Readable(value) and type(value) == "string" and value ~= "" then return value end
end

function D.Professions()
    local rows = {}
    if not (GetProfessions and GetProfessionInfo) then return rows end
    local slots, seen = { GetProfessions() }, {}
    for i = 1, 6 do
        local slot = Whole(slots[i], 1, 1000)
        if slot then
            local name, icon, skill, maximum, _, _, line = GetProfessionInfo(slot)
            local id = Whole(line, 1, 2147483647)
            if id and Text(name) and not seen[id] then
                seen[id] = true
                rows[#rows + 1] = { id = id, name = name, icon = Whole(icon, 1, 2147483647),
                    skill = Whole(skill, 0, 10000), maximum = Whole(maximum, 1, 10000) }
            end
        end
    end
    return rows
end

D.RegisterSource("professions", {
    world = true, provenance = "GetProfessions / GetProfessionInfo",
    events = { SKILL_LINES_CHANGED = true, TRADE_SKILL_LIST_UPDATE = true },
    available = function() return GetProfessions and GetProfessionInfo end,
    read = function() return "ready", { learned = D.Professions() } end,
})

D.RegisterProvider("profession", {
    source = "professions", label = "Profession", category = "Resources",
    format = function(instance, data)
        for _, profession in ipairs(data.learned or {}) do
            if profession.id == instance.professionID then
                local value = instance.professionName ~= "off" and profession.name or nil
                local skill
                if profession.skill and instance.professionSkill ~= "off" then skill = tostring(profession.skill) end
                if profession.maximum and instance.professionMaximum ~= "off" then
                    skill = skill and (skill .. " / " .. profession.maximum) or ("Max " .. profession.maximum)
                end
                return value and skill and (value .. " · " .. skill) or value or skill or ""
            end
        end
        return instance.professionID and "Profession not learned" or "Choose profession", "empty"
    end,
    icon = function(instance, data)
        for _, profession in ipairs(data.learned or {}) do if profession.id == instance.professionID then return profession.icon end end
    end,
})

D.RegisterSource("battleground_honor", {
    world = true, provenance = "C_PvP.GetScoreInfoByPlayerGuid",
    events = { UPDATE_BATTLEFIELD_SCORE = true, PLAYER_PVP_KILLS_CHANGED = true },
    available = function() return UnitGUID and C_PvP and C_PvP.GetScoreInfoByPlayerGuid end,
    read = function()
        local guid = UnitGUID("player")
        if not Text(guid) then return "restricted", nil, "match-score" end
        local score = C_PvP.GetScoreInfoByPlayerGuid(guid)
        if not D.PlainTable(score) then return "restricted", nil, "match-score" end
        local honor = Whole(score.honorGained, 0, 2147483647)
        if honor == nil then return "restricted", nil, "match-honor" end
        return "ready", { honor = honor }
    end,
})

function D.MemoryText(kib)
    if not Number(kib) or kib < 0 then return "Unavailable" end
    if kib >= 1024 * 1024 then return ("%.2f GiB"):format(kib / (1024 * 1024)) end
    if kib >= 1024 then return ("%.2f MiB"):format(kib / 1024) end
    return ("%.1f KiB"):format(kib)
end

local memory, sampled
function D.MemoryUsage(fresh)
    if not (UpdateAddOnMemoryUsage and GetAddOnMemoryUsage and C_AddOns and C_AddOns.GetNumAddOns
        and C_AddOns.GetAddOnInfo and C_AddOns.IsAddOnLoaded) then return end
    local now = GetTime()
    if not fresh and sampled and now - sampled < 15 then return memory end
    memory, sampled = nil, now
    if not pcall(UpdateAddOnMemoryUsage) then return end
    local rows, total, twich = {}, 0, 0
    local count = Whole(C_AddOns.GetNumAddOns(), 0, 10000)
    if not count then return end
    for index = 1, count do
        local name, title = C_AddOns.GetAddOnInfo(index)
        if Text(name) and C_AddOns.IsAddOnLoaded(name) == true then
            local kb = Number(GetAddOnMemoryUsage(name))
            if kb and kb >= 0 then
                total = total + kb
                if name == R.ADDON or name:match("^TwichUI_") then twich = twich + kb end
                local display = Text(title)
                if display then display = display:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
                rows[#rows + 1] = { name = name, title = Text(display) or name, kb = kb }
            end
        end
    end
    table.sort(rows, function(a, b) return a.kb > b.kb or a.kb == b.kb and a.name < b.name end)
    if #rows == 0 then return end
    memory, sampled = { rows = rows, total = total, twich = twich }, now
    return memory
end

local function JunkStack(stack)
    local facts = stack and stack.facts
    if not facts or stack.pending or stack.quest ~= false or stack.questStarter or stack.equipment or stack.inSet ~= false
        or stack.locked ~= false or stack.bound ~= false or stack.conjured ~= false or facts.equipment
        or facts.quality ~= 0 or facts.classID ~= 15 or facts.subclassID ~= 0 or facts.bindType ~= 0
        or not Whole(stack.count, 1, 100000) or not Whole(facts.sellPrice, 0, 2147483647)
        or not Text(stack.link) then return end
    return facts.sellPrice * stack.count
end

function D.BagCandidate()
    local inventory = R.MagicInventory
    if not (inventory and inventory.ReadBags and C_Container and C_Container.PickupContainerItem
        and C_Container.GetContainerItemQuestInfo and GetCursorInfo) then return end
    if InCombatLockdown and InCombatLockdown() then return end
    local candidate, value
    for _, stack in ipairs(inventory.ReadBags().stacks) do
        local price = JunkStack(stack)
        if price and (not value or price < value) then candidate, value = stack, price end
    end
    return candidate, value
end

function D.PickupBagCandidate(candidate)
    if not candidate or (InCombatLockdown and InCombatLockdown()) or not GetCursorInfo or not C_Container then return false end
    local cursor = GetCursorInfo()
    if not D.Readable(cursor) or cursor ~= nil then return false end
    local current = R.MagicInventory.ReadSlot(candidate.bag, candidate.slot)
    if not JunkStack(current) or current.id ~= candidate.id or current.count ~= candidate.count
        or current.link ~= candidate.link or current.facts.sellPrice ~= candidate.facts.sellPrice then return false end
    local ok = pcall(C_Container.PickupContainerItem, current.bag, current.slot)
    if not ok then return false end
    local kind = GetCursorInfo()
    return D.Readable(kind) and kind == "item"
end
