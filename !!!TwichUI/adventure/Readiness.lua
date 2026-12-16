-- Adventure Center: Readiness. Profiles of what to bring for an activity and role, checked against what the client
-- can show: bags now, the bank as last seen (with its age), durability, free bag space, keys and attunements, lockouts.
-- It only reads and lists. It never withdraws, buys or moves an item: the bank list and the shopping list are for the
-- player to act on, and an Auction House search box is only filled on a click (Search at the Auction House).
--
-- Bank: Forever uses the tabbed character bank (docs/adventure-center-api-audit.md §6). It is read only while it is
-- open (a banker interaction, or BANKFRAME_OPENED), tab by tab through C_Bank and C_Container, and kept per character
-- with the time it was read. A tab that could not be read completely keeps nothing and marks the reading partial.
-- Bag changes while the bank is open mark the reading pending until it is read again. Older than STALE: "stale".
local R = TwichUI
local A = R.Adventure or {}
R.Adventure = A
local Y = {}
A.Readiness = Y
local Store, Items, Content, Ids = A.Store, A.Items, A.Content, A.Ids
local Plain = Ids.Plain

Y.STALE = 3 * 86400        -- a bank reading older than this is shown as stale
Y.SETTLE = 0.4
Y.version = 0
local function Changed() Y.version = Y.version + 1; if A.Changed then A.Changed("readiness") end end

---------------------------------------------------------------------------
-- Profiles
---------------------------------------------------------------------------
Y.ROLES = { "Any", "Tank", "Healer", "DPS" }
-- Starting points the player can add and then edit; nothing is created without a click. Common Classic consumables,
-- marked "inherited" (their item IDs are long-standing vanilla IDs; the client's names are shown once loaded).
Y.TEMPLATES = {
    { name = "Dungeon (60)", activity = "dungeon", role = "Any", durability = 50, freeSlots = 4, items = {
        { item = 13446, name = "Major Healing Potion", count = 5, need = true },
        { item = 14530, name = "Heavy Runecloth Bandage", count = 10, need = false },
        { item = 13444, name = "Major Mana Potion", count = 5, need = false } } },
    { name = "Onyxia (healer)", activity = "raid", instance = 249, role = "Healer", durability = 80, freeSlots = 6, items = {
        { item = 13444, name = "Major Mana Potion", count = 10, need = true },
        { item = 13446, name = "Major Healing Potion", count = 5, need = true },
        { item = 13457, name = "Greater Fire Protection Potion", count = 4, need = false },
        { item = 18253, name = "Major Rejuvenation Potion", count = 2, need = false } } },
    { name = "Raid (DPS)", activity = "raid", role = "DPS", durability = 80, freeSlots = 6, items = {
        { item = 13446, name = "Major Healing Potion", count = 5, need = true },
        { item = 13452, name = "Elixir of the Mongoose", count = 4, need = false },
        { item = 13457, name = "Greater Fire Protection Potion", count = 2, need = false } } },
}

local function CleanProfile(p)
    if type(p) ~= "table" then return nil end
    local out = { name = Store.Str(p.name, 40) or "Profile", activity = (p.activity == "raid" or p.activity == "dungeon") and p.activity or "any",
        instance = Store.Int(p.instance, 1), role = "Any", durability = Store.Int(p.durability, 0, 100), freeSlots = Store.Int(p.freeSlots, 0, 200),
        items = {} }
    for _, role in ipairs(Y.ROLES) do if p.role == role then out.role = role end end
    for _, row in ipairs(type(p.items) == "table" and p.items or {}) do
        local id, count = Store.Int(row.item, 1), Store.Int(row.count, 1, 1000)
        if id and count and #out.items < Store.LIMITS.profileItems then
            out.items[#out.items + 1] = { item = id, count = count, need = row.need == true, name = Store.Str(row.name, 80) }
        end
    end
    return out
end
Y.CleanProfile = CleanProfile

function Y.Profiles()
    local db, out = Store.DB(), {}
    for id, p in pairs(db.profiles) do if type(p) == "table" then out[#out + 1] = { id = id, profile = p } end end
    table.sort(out, function(a, b) return (a.profile.name or "") < (b.profile.name or "") end)
    return out
end
function Y.Save(id, profile)
    local db = Store.DB()
    local clean = CleanProfile(profile)
    if not clean then return nil, "That profile could not be read." end
    if not id then
        local n = 0
        for _ in pairs(db.profiles) do n = n + 1 end
        if n >= Store.LIMITS.profiles then return nil, "Remove a profile first (" .. Store.LIMITS.profiles .. " at most)." end
        id = "p" .. time() .. "-" .. math.random(1000, 9999)
    end
    db.profiles[id] = clean
    Changed()
    return id
end
function Y.Delete(id)
    local db = Store.DB()
    if not db.profiles[id] then return false end
    db.profiles[id] = nil
    for _, char in pairs(db.chars) do if char.profile == id then char.profile = nil end end
    Changed()
    return true
end
function Y.Active()
    local char = Store.Char()
    local db = Store.DB()
    if char.profile and db.profiles[char.profile] then return char.profile, db.profiles[char.profile] end
end
function Y.SetActive(id)
    if id ~= nil and not Store.DB().profiles[id] then return false end
    local char = Store.Char()
    if char.profile == id then return true end
    char.profile = id
    Changed()
    return true
end
function Y.AddTemplate(index)
    local t = Y.TEMPLATES[index]
    if not t then return nil end
    local id, why = Y.Save(nil, t)
    if id and not Store.Char().profile then Y.SetActive(id) end
    return id, why
end
---------------------------------------------------------------------------
-- A suggested profile, built for this character with no setup: the best common potions, bandages, food, water and
-- ammunition their level can use (adventure/data/Supplies.lua) plus their class's reagents. Nothing is saved until the
-- player chooses "Keep as my profile".
---------------------------------------------------------------------------
local MANA = { MAGE = true, PRIEST = true, WARLOCK = true, DRUID = true, SHAMAN = true, PALADIN = true, HUNTER = true }
local COUNTS = { health = { 5, true }, mana = { 5, false }, bandage = { 10, false }, food = { 10, false }, drink = { 20, false }, ammo = { 600, true } }

local function FirstAidRank()
    local read = C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID
    local info = read and Plain(read(129)) -- First Aid, as used by the Camping bar.
    local rank = type(info) == "table" and Plain(info.rank)
    return type(rank) == "number" and rank or 0
end

local function NeededAmmo()
    local ammo = R.ReminderAmmo
    if not (ammo and UnitUsesAmmo and Plain(UnitUsesAmmo("player")) == true and GetInventoryItemID) then return nil end
    local id = Plain(GetInventoryItemID("player", ammo.RANGED_SLOT))
    local facts = type(id) == "number" and Items.Instant(id)
    if facts then return ammo.NeedsFor(facts.classID, facts.subclassID) end
end

function Y.Suggest(inst, level, class)
    if not Content.IsAvailable(inst) then inst = nil end
    level = level or (A.Recommend and A.Recommend.Level()) or 1
    if not class then local _, c; if UnitClass then _, c = UnitClass("player") end; class = Plain(c) end
    local raid = inst and inst.kind == "raid"
    local raidSupplies = raid and (not inst.levels or level >= inst.levels[1])
    local supplies = Content.Supplies()
    local ammo, firstAid = NeededAmmo(), FirstAidRank()
    local best = {}
    for _, row in ipairs(supplies.items or {}) do
        local id, name, cat, min = row[1], row[2], row[3], row[4] or 1
        local rank = row.rank
        local matches = (cat ~= "ammo" or ammo and row.ammo == ammo) and (not rank or rank <= firstAid)
        local prior = best[cat]
        if matches and type(id) == "number" and COUNTS[cat] and min <= level and (not prior or (rank or min) > (prior.rank or prior[4])) then
            best[cat] = row
        end
    end
    local items = {}
    for _, cat in ipairs({ "health", "mana", "bandage", "food", "drink", "ammo" }) do
        local row = best[cat]
        local wanted = cat ~= "mana" and cat ~= "drink" or MANA[class]
        if row and wanted then
            local c = COUNTS[cat]
            items[#items + 1] = { item = row[1], name = row[2], count = raidSupplies and c[1] * 2 or c[1], need = c[2] or (cat == "drink" and MANA[class] and class ~= "HUNTER") }
        end
    end
    -- Reagents: one per spell (its highest rank you can use), e.g. one Rebirth seed, not all five.
    local bySpell, order = {}, {}
    for _, r in ipairs(supplies.reagents or {}) do
        if r[1] == class and type(r[2]) == "number" and (r[4] or 1) <= level then
            local spell = (r.use or r[3]):gsub("%s*%b()", "")
            if not bySpell[spell] then order[#order + 1] = spell end
            if not bySpell[spell] or (r[4] or 1) > (bySpell[spell][4] or 1) then bySpell[spell] = r end
        end
    end
    for _, spell in ipairs(order) do
        local r = bySpell[spell]
        items[#items + 1] = { item = r[2], name = r[3], count = r.count or 5, need = false }
    end
    local label = inst and inst.name or (raid and "Raid" or "Dungeon")
    return { name = "Suggested: " .. label .. " (level " .. level .. ")", activity = raid and "raid" or "dungeon", instance = inst and inst.id,
        role = "Any", durability = raidSupplies and 80 or 50, freeSlots = raidSupplies and 6 or 4, items = items, suggested = true }
end
-- An instance opened from the journal is a preview. The character's explicit choice is kept until they select another profile.
-- Alternatives use the same catalog category and current client item identity. A saved profile still checks exact IDs.
function Y.Alternatives(item, level)
    local entries = Content.Supplies().items
    local category
    for _, row in ipairs(entries) do if row[1] == item then category = row[3]; break end end
    if category ~= "health" and category ~= "mana" and category ~= "food" and category ~= "drink" then return {} end
    level = level or A.Recommend.Level()
    if not level then return {} end
    local alternatives = {}
    for _, row in ipairs(entries) do
        if row[1] ~= item and row[3] == category and row[4] <= level then
            local info = Items.Get(row[1], row[2])
            if info.state == "ready" and (not info.minLevel or info.minLevel <= level) then
                alternatives[#alternatives + 1] = { item = row[1], name = info.name, level = row[4], bags = Items.Count(row[1], false) }
            end
        end
    end
    table.sort(alternatives, function(a, b)
        if (a.bags or 0) ~= (b.bags or 0) then return (a.bags or 0) > (b.bags or 0) end
        if a.level ~= b.level then return a.level > b.level end
        return a.item < b.item
    end)
    return alternatives
end

function Y.ReplaceSupply(id, old, replacement)
    if old == replacement then return false end
    local profile = Store.DB().profiles[id]
    if not profile then return false end
    local original
    for _, req in ipairs(profile.items) do
        if req.item == replacement then return false end
        if req.item == old then original = req end
    end
    if not original then return false end
    for _, candidate in ipairs(Y.Alternatives(old)) do
        if candidate.item == replacement then
            original.item, original.name = candidate.item, candidate.name
            Changed()
            return true
        end
    end
    return false
end

function Y.Current(inst)
    if not Content.IsAvailable(inst) then inst = nil end
    local id, profile = Y.Active()
    if inst and (not profile or profile.instance ~= inst.id) then
        for _, entry in ipairs(Y.Profiles()) do
            if entry.profile.instance == inst.id then return entry.id, entry.profile, false end
        end
        return nil, Y.Suggest(inst), true
    end
    if profile then return id, profile, false end
    return nil, Y.Suggest(), true
end
function Y.KeepSuggestion(profile)
    local id, why = Y.Save(nil, profile)
    if id then Y.SetActive(id) end
    return id, why
end

-- Edits one requirement row of a profile. count 0 removes it.
function Y.SetItem(id, itemID, count, need)
    local p = Store.DB().profiles[id]
    if not p or type(itemID) ~= "number" then return false end
    for i, row in ipairs(p.items) do
        if row.item == itemID then
            if count and count <= 0 then table.remove(p.items, i) else
                if count then row.count = math.min(count, 1000) end
                if need ~= nil then row.need = need == true end
            end
            Changed(); return true
        end
    end
    if count and count > 0 and #p.items < Store.LIMITS.profileItems then
        p.items[#p.items + 1] = { item = itemID, count = math.min(count, 1000), need = need == true }
        Changed(); return true
    end
    return false
end

---------------------------------------------------------------------------
-- The bank, as last seen
---------------------------------------------------------------------------
local bankOpen, pending, token = false, false, 0
local function Int(v, high) v = Plain(v); if type(v) == "number" and v == v and v % 1 == 0 and v >= 0 and v <= (high or 2 ^ 31) then return v end end
local function ReadContainer(bag)
    local CT = C_Container
    local slots = Int(CT.GetContainerNumSlots(bag), 400)
    if not slots then return nil end
    local items = {}
    for slot = 1, slots do
        local info = Plain(CT.GetContainerItemInfo(bag, slot))
        if info ~= nil then
            if type(info) ~= "table" then return nil end
            local id, count = Int(info.itemID), Int(info.stackCount, 100000)
            if not id or not count then return nil end
            items[id] = (items[id] or 0) + count
        end
    end
    return items
end
local function TabIDs()
    local CB = C_Bank
    if not (CB and Enum and Enum.BankType) then return nil end
    local list
    if CB.FetchPurchasedBankTabIDs then
        local ok, ids = pcall(CB.FetchPurchasedBankTabIDs, Enum.BankType.Character)
        list = ok and Plain(ids) or nil
    elseif CB.FetchPurchasedBankTabData then
        local ok, data = pcall(CB.FetchPurchasedBankTabData, Enum.BankType.Character)
        data = ok and Plain(data) or nil
        if type(data) == "table" then
            list = {}
            for _, tab in ipairs(data) do if type(tab) == "table" then list[#list + 1] = Plain(tab.ID) end end
        end
    end
    if type(list) ~= "table" then return nil end
    local out = {}
    for _, raw in ipairs(list) do local id = Int(raw, 99); if id and #out < 20 then out[#out + 1] = id end end
    return out
end
-- Returns true when the bank was read and stored.
function Y.ReadBank()
    if not bankOpen or not (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemInfo) then return false end
    local ids = TabIDs()
    if not ids or #ids == 0 then return false end
    local total, partial, distinct = {}, false, 0
    for _, bag in ipairs(ids) do
        local ok, items = pcall(ReadContainer, bag)
        if ok and items then
            for id, n in pairs(items) do
                if not total[id] then distinct = distinct + 1 end
                if total[id] or distinct <= Store.LIMITS.bankItems then total[id] = (total[id] or 0) + n else partial = true end
            end
        else partial = true end
    end
    local char = Store.Char()
    char.bank = { t = time(), items = total, partial = partial or nil }
    pending = false
    Changed()
    return true
end
function Y.BankOpened()
    bankOpen = true
    token = token + 1
    local mine = token
    C_Timer.After(Y.SETTLE, function() if mine == token and bankOpen then R.Perf.Call("adventure.bank", Y.ReadBank) end end)
end
function Y.BankClosed()
    bankOpen = false
    token = token + 1
    if pending then
        local bank = Store.Char().bank
        if bank then bank.partial = true end
        pending = false
        Changed()
    end
end
function Y.BagsChanged()
    if bankOpen then
        pending = true
        token = token + 1
        local mine = token
        C_Timer.After(Y.SETTLE, function() if mine == token and bankOpen then R.Perf.Call("adventure.bank", Y.ReadBank) end end)
    end
    Changed()
end
function Y.IsBankOpen() return bankOpen end

-- { known, count, age, stale, partial }
function Y.Bank(itemID, char)
    local bank = Store.Char(char).bank
    if not bank or type(bank.items) ~= "table" then return { known = false } end
    local age = math.max(0, time() - (Store.Int(bank.t, 0) or 0))
    local partial = bank.partial == true
    local count = Store.Int(bank.items[itemID], 0)
    local known = not itemID or count ~= nil or not (partial or pending)
    return { known = known, count = known and (count or 0) or nil, age = age, stale = age > Y.STALE or partial or pending,
        partial = partial, pending = pending }
end

---------------------------------------------------------------------------
-- Checks
---------------------------------------------------------------------------
function Y.Durability()
    if not GetInventoryItemDurability then return nil end
    local lowest, cur, max = nil, 0, 0
    for slot = 1, 19 do
        local c, m = GetInventoryItemDurability(slot)
        c, m = Plain(c), Plain(m)
        if type(c) == "number" and type(m) == "number" and m > 0 then
            cur, max = cur + c, max + m
            local pct = c / m * 100
            if not lowest or pct < lowest then lowest = pct end
        end
    end
    if max == 0 then return nil end
    return { average = cur / max * 100, lowest = lowest }
end
function Y.FreeSlots()
    local CT = C_Container
    if not (CT and CT.GetContainerNumFreeSlots) then return nil end
    local first = Enum and Enum.BagIndex and Enum.BagIndex.Backpack or 0
    local last = Enum and Enum.BagIndex and Enum.BagIndex.Bag_4 or 4
    local free = 0
    for bag = first, last do
        local ok, n = pcall(CT.GetContainerNumFreeSlots, bag)
        n = ok and Plain(n) or nil
        if type(n) ~= "number" then return nil end
        free = free + n
    end
    return free
end
function Y.QuestDone(questID)
    local fn = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
    if type(fn) ~= "function" then return nil end
    local ok, done = pcall(fn, questID)
    if ok then
        done = Plain(done)
        if type(done) == "boolean" then return done end
    end
end

-- A key or attunement: { have = true/false/nil, where = "bags"/"bank"/"quest", provenance }
function Y.Key(key)
    if key.quest then return { have = Y.QuestDone(key.quest), where = "quest" } end
    local bags = Items.Count(key.item, false)
    if bags and bags > 0 then return { have = true, where = "bags" } end
    local bank = Y.Bank(key.item)
    if bank.known and bank.count > 0 then return { have = true, where = "bank", stale = bank.stale } end
    if bags == nil then return { have = nil } end
    if not bank.known or bank.stale then return { have = nil, where = "bank-unknown" } end
    return { have = false }
end

-- Evaluates one profile. Returns { rows = { ... }, checks = { ... }, required, met, percent, withdraw = {}, shop = {} }.
-- row: { item, name?, need, count, bags, bank (nil unknown), bankStale, withdraw, deficit, status }
--   status "ready" (bags hold enough) | "withdraw" (the bank covers the rest) | "acquire" (a true deficit)
--   | "unknown" (bags unreadable, or a bag shortage with missing/incomplete bank stock).
function Y.Evaluate(profile)
    local out = { rows = {}, checks = {}, required = 0, met = 0, recommended = 0, recommendedMet = 0, withdraw = {}, shop = {} }
    if not profile then return out end
    for _, req in ipairs(profile.items) do
        local bags = Items.Count(req.item, false)
        local bank = Y.Bank(req.item)
        local info = profile.suggested and Items.Get(req.item, req.name)
        local mismatch = info and (info.state == "mismatch" or info.state == "unavailable")
        local row = { item = req.item, name = req.name, need = req.need, count = req.count, bags = bags, have = bags,
            bank = bank.count, bankStale = bank.stale or false, bankAge = bank.age, bankPartial = bank.partial or bank.pending,
            unconfirmed = mismatch }
        if bags == nil or mismatch then row.status = "unknown"
        elseif bags >= req.count then row.status = "ready"
        elseif not bank.known then row.status = "unknown"; row.deficit = req.count - bags
        elseif bags + bank.count >= req.count then row.status = "withdraw"; row.withdraw = req.count - bags
        else
            row.status = row.bankPartial and "unknown" or "acquire"
            row.withdraw = bank.count > 0 and bank.count or nil
            row.deficit = req.count - bags - (bank.pending and 0 or bank.count)
        end
        if row.withdraw then out.withdraw[#out.withdraw + 1] = { item = req.item, name = req.name, count = row.withdraw, stale = row.bankStale } end
        if row.status == "acquire" or row.status == "unknown" and row.deficit then
            out.shop[#out.shop + 1] = { item = req.item, name = req.name, count = row.bankStale and req.count - bags or row.deficit,
                need = req.need == true, upTo = row.status == "unknown" or row.bankStale or nil }
        end
        local ok = row.status == "ready"
        -- Only a count the client could not give is unknown. Short in your bags with the bank unread is not ready (the
        -- row still says the bank may cover it); either way it never counts as ready.
        if bags == nil or mismatch then out.unknown = (out.unknown or 0) + 1; if req.need then out.unknownRequired = (out.unknownRequired or 0) + 1 end end
        if req.need then out.required = out.required + 1; if ok then out.met = out.met + 1 end
        else out.recommended = out.recommended + 1; if ok then out.recommendedMet = out.recommendedMet + 1 end end
        out.rows[#out.rows + 1] = row
    end
    out.shoppingRequired, out.shoppingOptional = 0, 0
    for _, row in ipairs(out.shop) do
        if row.need then out.shoppingRequired = out.shoppingRequired + 1
        else out.shoppingOptional = out.shoppingOptional + 1 end
    end
    table.sort(out.shop, function(a, b)
        if a.need ~= b.need then return a.need == true end
        return a.item < b.item
    end)
    local function Check(id, label, ok, detail, unknown)
        out.checks[#out.checks + 1] = { id = id, label = label, ok = ok, detail = detail, unknown = unknown }
        out.required = out.required + 1
        if unknown then out.unknown = (out.unknown or 0) + 1; out.unknownRequired = (out.unknownRequired or 0) + 1 end
        if ok then out.met = out.met + 1 end
    end
    if profile.durability then
        local d = Y.Durability()
        if d then Check("durability", "Equipment repaired", d.lowest >= profile.durability,
            ("%d%% overall, lowest item %d%% (needs %d%%)"):format(d.average, d.lowest, profile.durability))
        else Check("durability", "Equipment repaired", false, "Durability is unavailable.", true) end
    end
    if profile.freeSlots then
        local free = Y.FreeSlots()
        if free then Check("bags", "Bag space", free >= profile.freeSlots, ("%d free (needs %d)"):format(free, profile.freeSlots))
        else Check("bags", "Bag space", false, "Free bag space is unavailable.", true) end
    end
    local inst = profile.instance and Content.Instance(profile.instance)
    if not Content.IsAvailable(inst) then inst = nil end
    for _, key in ipairs(inst and inst.keys or {}) do
        local k = Y.Key(key)
        local detail = key.why .. (key.provenance == "forever" and " · Forever raid requirement" or " · Classic reference")
        if k.where == "bank" then
            detail = detail .. (k.stale and " · seen in an older bank reading" or " · take from your bank")
            local shown
            for _, entry in ipairs(out.withdraw) do if entry.item == key.item then shown = true; break end end
            if not shown and key.item then out.withdraw[#out.withdraw + 1] = { item = key.item, name = key.name, count = 1, stale = k.stale } end
        end
        local ready = k.have == true and k.where ~= "bank"
        if key.optional then
            out.checks[#out.checks + 1] = { id = "key", label = key.name .. " (optional)", ok = ready, detail = detail, unknown = k.have == nil, optional = true }
        else
            Check("key", key.name, ready, k.have == nil and (detail .. " · open your bank to check") or detail, k.have == nil)
        end
    end
    if inst and inst.kind == "raid" and A.Runs.lockouts then
        local saved = A.Runs.lockouts[inst.name]
        out.checks[#out.checks + 1] = { id = "lockout", label = saved and "Saved to " .. inst.name or "Not saved to " .. inst.name,
            ok = not saved, detail = saved and "Your lockout continues the saved instance." or "A fresh lockout.", info = true }
    end
    -- The share of requirements the client could check that are met. An unknown never counts as passed, and is not
    -- hidden either: out.unknown says how many could not be checked, and pages say so beside the percentage.
    local known = out.required - (out.unknownRequired or 0)
    out.unknown = out.unknown or 0
    out.percent = known > 0 and math.floor(out.met / known * 100 + 0.5) or nil
    return out
end

---------------------------------------------------------------------------
-- Prices: only what the Workshop's Market integration already holds, and only while the Workshop is loaded. Nothing
-- here loads it, asks a server, or stores a price. Values are estimates and are labelled so.
---------------------------------------------------------------------------
function Y.Estimate(itemID)
    local w = R.Workshop
    if not (w and w.Active and w.Market and type(w.Market.Value) == "function") then return nil, "Market prices appear when the Workshop is open." end
    local okA, active = pcall(w.Active)
    if not okA or not active then return nil, "Market prices appear when the Workshop is open." end
    local source = w.Pricing and type(w.Pricing.Source) == "function" and select(2, pcall(w.Pricing.Source))
    local market = type(source) == "table" and source.market or nil
    if not market then return nil, "No Market data yet." end
    local ok, value = pcall(w.Market.Value, itemID, "market", { market = market })
    if ok and type(value) == "table" and type(value.value) == "number" then
        return value.value, type(source.label) == "string" and source.label or "Market estimate"
    end
    return nil, "No price for this item."
end
function Y.ShoppingCost(shop)
    local total, priced, missing = 0, 0, 0
    for _, row in ipairs(shop or {}) do
        local unit = Y.Estimate(row.item)
        if unit then total, priced = total + unit * row.count, priced + 1 else missing = missing + 1 end
    end
    return priced > 0 and total or nil, priced, missing
end

-- Puts an item's name into an open Auction House search box (a deliberate click). Never sends the search.
function Y.SearchAuction(itemID)
    local info = Items.Get(itemID)
    local name = info and info.name
    if not info or info.state ~= "ready" or type(name) ~= "string" then return false, "The client has not identified this item yet." end
    local ah = _G.AuctionHouseFrame
    local box = ah and ah:IsShown() and ah.SearchBar and ah.SearchBar.SearchBox
    if not box or not box.SetText then return false, "Open the Auction House first." end
    box:SetText(name)
    if box.SetFocus then box:SetFocus() end
    return true
end
