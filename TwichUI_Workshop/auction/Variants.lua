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

-- Returns label ("of Magic") and stat summary for a variant row; cached once
-- non-empty so recycled rows do not rescan.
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
    local stats = lines and table.concat(lines, " · ") or nil
    cache[row] = { label = label, stats = stats }
    return label, stats
end
