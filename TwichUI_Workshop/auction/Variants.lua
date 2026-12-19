-- Groups live Browse rows that are variants of one base item (random-suffix
-- gear: same item ID/name/icon, different suffix and stats). Presentation only;
-- selecting a variant still uses the normal read-only item inspection.
local R, W = TwichUI, TwichUI.Workshop
local A = W.AuctionUI
local VG = { MIN = 2 }
A.Variants = VG
local cache = setmetatable({}, { __mode = "k" })
local scan

function VG.Key(item) return "group:" .. tostring(item) end

-- rows: ordered live Browse rows. Returns display rows: one entry per item ID
-- with >= MIN keys (qty summed, lowest price kept), other rows unchanged.
function VG.Group(rows)
    local byItem, order = {}, {}
    for _, row in ipairs(rows) do
        local g = byItem[row.item]
        if not g then g = {}; byItem[row.item] = g; order[#order + 1] = row.item end
        g[#g + 1] = row
    end
    local out = {}
    for _, item in ipairs(order) do
        local g = byItem[item]
        if #g < VG.MIN then out[#out + 1] = g[1]
        else
            local head = {}
            for k, v in pairs(g[1]) do head[k] = v end
            head.variants, head.variantCount, head.qty, head.unit = g, #g, nil, nil
            head.listingKey, head.auctionID = VG.Key(item), nil
            for _, v in ipairs(g) do
                if v.qty then head.qty = (head.qty or 0) + v.qty end
                if v.unit and (not head.unit or v.unit < head.unit) then head.unit = v.unit end
            end
            out[#out + 1] = head
        end
    end
    return out
end

-- Variants of one item, cheapest first.
function VG.Members(rows, item)
    local out = {}
    for _, row in ipairs(rows) do if row.item == item then out[#out + 1] = row end end
    table.sort(out, function(a, b)
        if a.unit ~= b.unit then
            if not a.unit then return false end
            if not b.unit then return true end
            return a.unit < b.unit
        end
        return (a.itemKey and a.itemKey.itemSuffix or 0) < (b.itemKey and b.itemKey.itemSuffix or 0)
    end)
    return out
end

local function Link(row)
    if row.link then return row.link end
    if row.itemKey and C_AuctionHouse and C_AuctionHouse.GetItemKeySampleLink then
        local ok, v = pcall(C_AuctionHouse.GetItemKeySampleLink, row.itemKey)
        if ok and type(v) == "string" then return v end
    end
end

-- Stat lines (e.g. "+3 Holy Damage") from a hidden tooltip; nil until loaded.
local function Stats(link)
    if not link or not CreateFrame then return nil end
    scan = scan or CreateFrame("GameTooltip", "TwichUIAuctionVariantScan", nil, "GameTooltipTemplate")
    scan:SetOwner(UIParent or WorldFrame, "ANCHOR_NONE")
    if not pcall(scan.SetHyperlink, scan, link) then return nil end
    local out = {}
    for i = 2, math.min(scan:NumLines() or 0, 24) do
        local fs = _G["TwichUIAuctionVariantScanTextLeft" .. i]
        local t = fs and fs:GetText()
        if t and (t:find("^%+%d") or t:find("^Equip:")) then out[#out + 1] = (t:gsub("^Equip: ", "")) end
    end
    scan:Hide()
    return #out > 0 and out or nil
end
VG.ParseStats = Stats

-- Short, colour-coded stat text (like EllesmereUI's simplified stats).
local STAT = {
    Strength={"Str","ff7a5c"}, Agility={"Agi","6ee66e"}, Stamina={"Sta","ffb050"}, Intellect={"Int","55c8ff"},
    Spirit={"Spi","e6e6e6"}, Defense={"Def","d9b36c"},
    ["Fire Resistance"]={"Fire Res","ff7040"}, ["Nature Resistance"]={"Nature Res","7ed957"},
    ["Frost Resistance"]={"Frost Res","7fd4ff"}, ["Shadow Resistance"]={"Shadow Res","b98aff"},
    ["Arcane Resistance"]={"Arcane Res","ff90ff"}, ["Holy Resistance"]={"Holy Res","fff0a0"},
    ["Spell Power"]={"Spell Pwr","c78bff"}, Healing={"Heal","4de39a"}, Damage={"Dmg","ff9f6e"},
}
local SEP = "   "
local function Paint(n, name, text)
    local s = STAT[name]
    local label = text or (s and s[1]) or name
    return ("|cff%s+%s %s|r"):format(s and s[2] or "d0d0d0", n, label)
end
function VG.Simplify(line)
    local n, name = line:match("^%+(%d+) (%a[%a ]*)$")
    if n then return Paint(n, name) end
    n = line:match("^Increased Defense %+(%d+)")
    if n then return Paint(n, "Defense") end
    n = line:match("magical spells and effects by up to (%d+)")
    if n and line:find("damage and healing", 1, true) then return Paint(n, "Spell Power") end
    local h, d = line:match("healing done by up to (%d+) and damage done by up to (%d+)")
    if h then return Paint(h, "Healing") .. SEP .. Paint(d, "Damage") end
    n = line:match("healing done by spells and effects by up to (%d+)")
    if n then return Paint(n, "Healing") end
    local school
    school, n = line:match("damage done by (%a+) spells and effects by up to (%d+)")
    if n then return Paint(n, "Damage", school .. " Dmg") end
    n = line:match("^Improves your chance to (%a+) .-by (%d+)%%")
    if n then return line:gsub("^Improves your chance to (%a+) .-by (%d+)%%.*", "|cffe0c060+%2%% %1|r") end
    n = line:match("^Increases your (%a+) rating by (%d+)")
    if n then return line:gsub("^Increases your (%a+) rating by (%d+).*", "|cffe0c060+%2 %1|r") end
    return "|cffd0d0d0" .. (#line > 30 and line:sub(1, 29) .. "…" or line) .. "|r"
end

-- Returns label ("of Magic") and a short colour-coded stat summary for a
-- variant row; cached once non-empty so recycled rows do not rescan.
function VG.Describe(row)
    local c = cache[row]
    if c and c.stats then return c.label, c.stats end
    local link = Link(row)
    local label
    if link and GetItemInfo then
        local full = GetItemInfo(link)
        local base = row.info and row.info.name
        if full and base and full ~= base and full:sub(1, #base) == base then label = full:sub(#base + 2) end
        label = label or full
    end
    local lines = Stats(link)
    local stats
    if lines then
        local short = {}
        for _, l in ipairs(lines) do short[#short + 1] = VG.Simplify(l) end
        stats = table.concat(short, SEP)
    end
    cache[row] = { label = label, stats = stats }
    return label, stats
end

-- Category-specific column values that the browse row itself does not carry.
-- Read from the item tooltip; nil until item data is cached.
local function Lines(link)
    if not link or not CreateFrame then return {} end
    scan = scan or CreateFrame("GameTooltip", "TwichUIAuctionVariantScan", nil, "GameTooltipTemplate")
    scan:SetOwner(UIParent or WorldFrame, "ANCHOR_NONE")
    local out = {}
    if pcall(scan.SetHyperlink, scan, link) then
        for i = 2, math.min(scan:NumLines() or 0, 30) do
            local fs = _G["TwichUIAuctionVariantScanTextLeft" .. i]
            local t = fs and fs:GetText()
            if t then out[#out + 1] = t end
        end
    end
    scan:Hide()
    return out
end
local extraCache = setmetatable({}, { __mode = "k" })
function VG.Extra(row, kind)
    local c = extraCache[row]
    if c and c[kind] then return c[kind] end
    local value
    for _, t in ipairs(Lines(Link(row))) do
        if kind == "slots" then value = t:match("^(%d+) Slot") or value
        elseif kind == "skill" then value = t:match("^Requires .-%((%d+)%)") or value end
    end
    if value then c = c or {}; c[kind] = value; extraCache[row] = c end
    return value
end
