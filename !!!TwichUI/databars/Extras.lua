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

-- Recipe IDs are discovery hints only. The player's own learned recipe
-- and a successful cooldown read are both required before displaying Ready.
local major = {
    [197] = { 18560 }, -- Mooncloth
    [171] = { 11479, 11480, 17187, 17559, 17560, 17561, 17562, 17563, 17564, 17565, 17566 },
}
local observed, observedCharacter = {}, nil
local function Query(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, value = pcall(fn, ...)
    if ok and D.Readable(value) then return value end
end

local function SavedCooldowns()
    local character = UnitGUID and Text(Query(UnitGUID, "player"))
    if character ~= observedCharacter then observed, observedCharacter = {}, character end
    if not character or not D.PlainTable(TwichUIDB) then return end
    if not D.PlainTable(TwichUIDB.professionCooldowns) then TwichUIDB.professionCooldowns = {} end
    local cache = TwichUIDB.professionCooldowns
    if not D.PlainTable(cache[character]) then cache[character] = {} end
    return cache[character]
end

local function RestoreCooldowns(saved, epoch, now)
    if not saved or not epoch then return end
    for skill, recipes in pairs(saved) do
        if not Whole(skill, 1, 2147483647) or not D.PlainTable(recipes) then
            saved[skill] = nil
        else
            local list = observed[skill] or {}
            for id, entry in pairs(recipes) do
                local remaining = D.PlainTable(entry) and Number(entry.availableAt)
                remaining = remaining and remaining - epoch
                local span = remaining and Number(entry.span)
                if not Whole(id, 1, 2147483647) or not remaining or not span or span <= 0
                    or remaining > span + 1 or not Text(entry.name) then
                    recipes[id] = nil
                elseif not list[id] or not list[id].ends then
                    list[id] = { name = entry.name, ends = now + remaining, span = span, availableAt = entry.availableAt }
                end
            end
            if next(list) then observed[skill] = list end
        end
    end
end

local function ForgetCooldown(saved, skill, id)
    if saved and D.PlainTable(saved[skill]) then saved[skill][id] = nil end
end

local function RecipeSource(api)
    return api and not (InCombatLockdown and InCombatLockdown())
        and Query(api.IsTradeSkillLinked) == false and Query(api.IsTradeSkillGuild) == false
        and Query(api.IsNPCCrafting) == false and Query(api.IsDataSourceChanging) ~= true
end

local function ReadCooldown(api, id, row, confirmed)
    if not api or type(api.GetRecipeCooldown) ~= "function" then return "Unavailable" end
    local ok, seconds, _, charges, maximum = pcall(api.GetRecipeCooldown, id)
    if not ok or not D.Readable(seconds) or not D.Readable(charges) or not D.Readable(maximum) then return "Unknown" end
    if Whole(charges, 1, 1000) then
        row.ends, row.span = nil, nil
        return "Ready"
    end
    if Number(seconds) and seconds > 0 then
        local ends = GetTime() + seconds
        if not row.ends or math.abs(row.ends - ends) > 5 then row.span = seconds end
        row.ends = ends
        row.span = math.max(row.span or 0, seconds)
        return "Cooling", math.ceil(seconds)
    end
    if confirmed and (seconds == 0 or seconds == nil) and not (Whole(maximum, 1, 1000) and charges == 0) then
        row.ends, row.span = nil, nil
        return "Ready"
    end
    return "Unknown"
end

local function Discover(api, skills, saved)
    if not RecipeSource(api) then return end
    local base = Query(api.GetBaseProfessionInfo)
    local open = D.PlainTable(base) and Whole(base.professionID, 1, 2147483647)
    for _, skill in ipairs(skills) do
        local id = skill.id
        local confirmed = open == id and Query(api.IsTradeSkillReady) ~= false
        local list = observed[id] or {}
        observed[id] = list
        local function Inspect(recipe, known)
            if not Whole(recipe, 1, 2147483647) then return end
            local info = Query(api.GetRecipeInfo, recipe)
            if not D.PlainTable(info) or not D.Readable(info.learned) then return end
            if info.learned == false then
                if confirmed then
                    list[recipe] = nil
                    ForgetCooldown(saved, id, recipe)
                end
                return
            end
            if not info.learned or not Text(info.name) then return end
            local row = list[recipe] or {}
            if not known and not list[recipe] and not (D.Readable(info.hasCooldown) and info.hasCooldown) then
                local status = ReadCooldown(api, recipe, row, false)
                if status ~= "Cooling" then return end
            end
            row.id, row.name = recipe, info.name
            list[recipe] = row
        end
        for _, recipe in ipairs(major[id] or {}) do Inspect(recipe, true) end
        if confirmed then
            local ids = Query(api.GetFilteredRecipeIDs)
            if D.PlainTable(ids) then
                for i = 1, math.min(#ids, 4096) do Inspect(ids[i]) end
            end
        end
    end
end

local function RefreshRecipes(_, state)
    state.discover = true
    return true
end

local function ProfessionSample(_, state)
    local skills, api, now, delay = D.Professions(), C_TradeSkillUI, GetTime()
    local saved, epoch = SavedCooldowns(), Whole(Query(GetServerTime), 1, 9007199254740991)
    RestoreCooldowns(saved, epoch, now)
    state = state or {}
    if state.discover ~= false then Discover(api, skills, saved); state.discover = false end
    local own = RecipeSource(api)
    local base = own and Query(api.GetBaseProfessionInfo)
    local open = D.PlainTable(base) and Whole(base.professionID, 1, 2147483647)
    for _, skill in ipairs(skills) do
        local rows = {}
        local confirmed = open == skill.id and Query(api.IsTradeSkillReady) ~= false
        skill.cooldowns = rows
        skill.missing = api and api.GetRecipeCooldown and "Unknown" or "Unavailable"
        for id, recipe in pairs(observed[skill.id] or {}) do
            local info = own and Query(api.GetRecipeInfo, id)
            local learned
            if D.PlainTable(info) and D.Readable(info.learned) then learned = info.learned end
            local status, remaining = "Unknown"
            -- A nil duration is meaningful only in a confirmed own list. Outside
            -- it, only a countdown the client reported earlier and that has
            -- since run out counts as Ready.
            if learned == false and confirmed then
                observed[skill.id][id] = nil
                ForgetCooldown(saved, skill.id, id)
            else
                if learned then
                    status, remaining = ReadCooldown(api, id, recipe, confirmed)
                end
                if status == "Cooling" and epoch then
                    local availableAt = epoch + remaining
                    if not recipe.availableAt or math.abs(recipe.availableAt - availableAt) > 1 then recipe.availableAt = availableAt end
                    if saved then
                        saved[skill.id] = saved[skill.id] or {}
                        local cached = saved[skill.id][id]
                        if not cached or cached.availableAt ~= recipe.availableAt or cached.span ~= recipe.span or cached.name ~= recipe.name then
                            saved[skill.id][id] = { name = recipe.name, availableAt = recipe.availableAt, span = recipe.span }
                        end
                    end
                elseif status == "Ready" then
                    recipe.availableAt = nil
                    ForgetCooldown(saved, skill.id, id)
                else
                    local estimate = epoch and recipe.availableAt and recipe.availableAt - epoch or recipe.ends and recipe.ends - now
                    if estimate and estimate > 0 then status, remaining = "Cooling", math.ceil(estimate)
                    elseif estimate then status = "Ready" end
                end
                local value = status
                if remaining then
                    value = D.FormatDuration(remaining)
                    local unit = remaining >= 86400 and 3600 or remaining >= 3600 and 60 or 1
                    delay = math.min(delay or 3600, remaining % unit + 1, remaining)
                end
                rows[#rows + 1] = { id = id, name = recipe.name, status = status, value = value, remaining = remaining,
                    availableAt = remaining and (recipe.availableAt or epoch and epoch + remaining),
                    progress = status == "Ready" and 100 or remaining and recipe.span and
                        math.max(0, 100 * (1 - remaining / recipe.span)) }
            end
        end
        table.sort(rows, function(a, b) return a.name < b.name end)
    end
    return "ready", { learned = skills }, nil, delay
end

D.RegisterSource("professions", {
    world = true, provenance = "GetProfessions / GetProfessionInfo / C_TradeSkillUI.GetRecipeCooldown",
    events = { SKILL_LINES_CHANGED = RefreshRecipes, TRADE_SKILL_LIST_UPDATE = RefreshRecipes,
        TRADE_SKILL_SHOW = RefreshRecipes, TRADE_SKILL_CLOSE = true, PLAYER_REGEN_ENABLED = RefreshRecipes,
        BAG_UPDATE_COOLDOWN = true },
    available = function() return GetProfessions and GetProfessionInfo end,
    read = ProfessionSample,
})

function D.LearnedProfession(instance, data)
    local skills = data and data.learned or {}
    if not instance.professionID and #skills == 1 then return skills[1] end
    for _, skill in ipairs(skills) do if skill.id == instance.professionID then return skill end end
end

function D.SelectedCooldown(instance, skill)
    if not instance.recipeID then return end
    for _, row in ipairs(skill.cooldowns or {}) do if row.id == instance.recipeID then return row end end
    return { name = "Cooldown", value = skill.missing or "Unknown", status = skill.missing or "Unknown" }
end

-- The chosen recipe, or any tracked cooldown when none is chosen.
function D.ProfessionReady(instance, skill)
    if not skill or instance.recipeReady == "off" then return false end
    if instance.recipeID then return D.SelectedCooldown(instance, skill).status == "Ready" end
    for _, row in ipairs(skill.cooldowns or {}) do if row.status == "Ready" then return true end end
    return false
end

function D.CooldownAvailability(cd)
    if cd and cd.availableAt and type(date) == "function" then
        return date("%Y-%m-%d %H:%M:%S", cd.availableAt)
    end
end

D.RegisterProvider("profession", {
    source = "professions", label = "Profession", category = "Resources",
    format = function(instance, data)
        local profession = D.LearnedProfession(instance, data)
        if not profession then return instance.professionID and "Not learned" or "Choose skill", "empty" end
        local parts, skill = {}
        if instance.professionName ~= "off" then parts[1] = profession.name end
        if profession.skill and instance.professionSkill ~= "off" then skill = tostring(profession.skill) end
        if profession.maximum and instance.professionMaximum ~= "off" then
            skill = skill and (skill .. " / " .. profession.maximum) or ("Max " .. profession.maximum)
        end
        if skill then parts[#parts + 1] = skill end
        local cd = D.SelectedCooldown(instance, profession)
        if cd and instance.professionCooldown ~= "off" then
            if instance.recipeName ~= "off" then parts[#parts + 1] = cd.name end
            if instance.recipeStatus ~= "off" then parts[#parts + 1] = cd.value end
            if instance.recipeAvailability == "on" then parts[#parts + 1] = D.CooldownAvailability(cd) end
        end
        return table.concat(parts, " · ")
    end,
    icon = function(instance, data)
        local skill = D.LearnedProfession(instance, data)
        return skill and skill.icon
    end,
})

D.RegisterSource("map_pins", {
    world = true, provenance = "TwichUI Map Pins",
    available = function() return R.PinsBroker and R.PinsBroker.Snapshot end,
    read = function() return "ready", R.PinsBroker.Snapshot() end,
    watch = function(_, changed) if R.PinsBroker then return R.PinsBroker.Watch(changed) end end,
})
D.RegisterProvider("map_pins", { source = "map_pins", label = "Map Pins", category = "Utilities",
    format = function(_, data) return data.text end })

D.RegisterSource("notifications", {
    world = true, provenance = "TwichUI Notification Center",
    available = function() return R.NotificationCenter end,
    read = function() return "ready", { count = R.NotificationCenter.Count() } end,
    watch = function(_, changed)
        local owner, center = {}, R.NotificationCenter
        if not center then return end
        center.Listen(owner, changed)
        return function() center.Listen(owner, nil) end
    end,
})
D.RegisterProvider("notifications", { source = "notifications", label = "Notifications", category = "Utilities",
    icon = function() return R.Icons.Path("notifications", 24) end,
    format = function(_, data) return tostring(data.count) end })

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
