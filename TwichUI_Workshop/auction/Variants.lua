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

-- Colour-coded stats with full names (like EllesmereUI's simplified stats).
-- VG.Parse turns one tooltip line into {n=, key=, text=} entries; key is the
-- canonical stat name used for filtering.
local COLOR = {
    Strength="ff7a5c", Agility="6ee66e", Stamina="ffb050", Intellect="55c8ff", Spirit="e6e6e6", Defense="d9b36c",
    ["Spell Power"]="c78bff", Healing="4de39a", ["Spell Damage"]="ff9f6e",
}
local RESIST = { Fire="ff7040", Nature="7ed957", Frost="7fd4ff", Shadow="b98aff", Arcane="ff90ff", Holy="fff0a0" }
local SEP = "   "
local function Entry(n, key, color)
    return { n = tonumber(n), key = key, text = ("|cff%s+%s %s|r"):format(color or "d0d0d0", n, key) }
end
local function Color(key)
    if COLOR[key] then return COLOR[key] end
    local school, kind = key:match("^(%a+) (Resistance)$")
    if school and RESIST[school] then return RESIST[school] end
    if key:find("Spell Damage$") then return COLOR["Spell Damage"] end
end
local function Named(n, name)
    -- Tooltip names -> one canonical, unambiguous label.
    local school = name:match("^(%a+) Damage$")
    if school and school ~= "Spell" then name = school .. " Spell Damage"
    elseif name == "Damage" or name == "Spell Damage" then name = "Spell Damage"
    elseif name == "Healing Spells" or name == "Spell Healing" then name = "Healing" end
    return Entry(n, name, Color(name))
end
VG.Color = Color
function VG.Parse(line)
    local out = {}
    local n, name = line:match("^%+(%d+) (%a[%a ]*)$")
    if n then out[1] = Named(n, name); return out end
    n = line:match("^Increased Defense %+(%d+)")
    if n then out[1] = Named(n, "Defense"); return out end
    n = line:match("magical spells and effects by up to (%d+)")
    if n and line:find("damage and healing", 1, true) then out[1] = Entry(n, "Spell Power", COLOR["Spell Power"]); out[1].alias = { "Spell Damage", "Healing" }; return out end
    local h, d = line:match("healing done by up to (%d+) and damage done by up to (%d+)")
    if h then out[1] = Named(h, "Healing"); out[2] = Named(d, "Spell Damage"); return out end
    n = line:match("healing done by spells and effects by up to (%d+)")
    if n then out[1] = Named(n, "Healing"); return out end
    local school
    school, n = line:match("damage done by (%a+) spells and effects by up to (%d+)")
    if n then out[1] = Named(n, school .. " Damage"); return out end
    local what, pct = line:match("^Improves your chance to (%a+) .-by (%d+)%%")
    if what then out[1] = Entry(pct .. "%", what:sub(1, 1):upper() .. what:sub(2) .. " Chance", "e0c060"); return out end
    local rating, v = line:match("^Increases your (%a+) rating by (%d+)")
    if rating then out[1] = Entry(v, rating:sub(1, 1):upper() .. rating:sub(2) .. " Rating", "e0c060"); return out end
    local trimmed = #line > 40 and line:sub(1, 39) .. "…" or line
    out[1] = { key = trimmed, text = "|cffd0d0d0" .. trimmed .. "|r" }
    return out
end
-- Back-compat helper: the display text of one line.
function VG.Simplify(line)
    local out = {}
    for _, e in ipairs(VG.Parse(line)) do out[#out + 1] = e.text end
    return table.concat(out, SEP)
end
-- Does a variant's stat entries contain every toggled stat? (filter is a set)
function VG.Matches(items, filter)
    if not next(filter) then return true end
    if not items then return false end
    local have = {}
    for _, e in ipairs(items) do
        have[e.key] = true
        for _, a in ipairs(e.alias or {}) do have[a] = true end
    end
    for key in pairs(filter) do if not have[key] then return false end end
    return true
end
-- Stat keys across variants, most common first; stable alphabetical ties.
function VG.StatKeys(rows, itemsOf)
    local count = {}
    for _, row in ipairs(rows) do
        local seen = {}
        for _, e in ipairs(itemsOf(row) or {}) do
            seen[e.key] = true
            for _, a in ipairs(e.alias or {}) do seen[a] = true end
        end
        for key in pairs(seen) do count[key] = (count[key] or 0) + 1 end
    end
    local keys = {}
    for key in pairs(count) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b) if count[a] ~= count[b] then return count[a] > count[b] end return a < b end)
    return keys
end

-- Variant row details: label ("of Magic"), stat entries, joined display text.
-- Cached once stats are non-empty so recycled rows do not rescan.
function VG.Items(row)
    local c = cache[row]
    if c and c.items then return c.items end
    VG.Describe(row)
    c = cache[row]
    return c and c.items
end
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
    local stats, items
    if lines then
        items = {}
        for _, l in ipairs(lines) do for _, e in ipairs(VG.Parse(l)) do items[#items + 1] = e end end
        local text = {}
        for _, e in ipairs(items) do text[#text + 1] = e.text end
        stats = table.concat(text, SEP)
    end
    cache[row] = { label = label, stats = stats, items = items }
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
