-- Adventure Center: Loot Index. Search and filter every known source: dungeon and raid drops, reputation and quest
-- rewards, keys, and drops you have seen. Every active filter is visible twice: in the refine panel and as a removable
-- chip above the results (a filter set from elsewhere, such as a boss in the Journal, is never hidden). The default view
-- is populated. Upgrade hints come from TwichUI's gear module (class stat weights), never item level alone, and never for
-- an item your class cannot use.
local R = TwichUI
local A = R.Adventure
local UI, W, LR = A.UI, A.Window, A.LootRow
local X = { f = {} }
local SIDE_W = 226

local SOURCES = { { nil, "All sources" }, { "dungeon", "Dungeon drops" }, { "raid", "Raid drops" }, { "quest", "Quest rewards" },
    { "reputation", "Reputation rewards" }, { "key", "Keys" } }
local ARMORS = { "Cloth", "Leather", "Mail", "Plate" }
local function SourceLabel(k) for _, s in ipairs(SOURCES) do if s[1] == k then return s[2] end end return "All sources" end
local function BossName(key)
    if not key then return nil end
    local id, index = key:match("^(%d+):(%d+)$")
    local inst = id and A.Content.Instance(tonumber(id))
    local boss = inst and inst.bosses[tonumber(index)]
    return boss and boss.name or key
end
local function Class() local _, c; if UnitClass then _, c = UnitClass("player") end; return A.Ids.Plain(c) end

local function Chips()
    local f, list = X.f, {}
    if f.text and f.text ~= "" then list[#list + 1] = { "text", "Search: " .. f.text } end
    if f.kind then list[#list + 1] = { "kind", SourceLabel(f.kind) } end
    if f.instance then local i = A.Content.Instance(f.instance); list[#list + 1] = { "instance", i and i.name or "Instance" } end
    if f.boss then list[#list + 1] = { "boss", "Boss: " .. (BossName(f.boss) or "?") } end
    if f.slot then list[#list + 1] = { "slot", f.slot } end
    if f.armor then list[#list + 1] = { "armor", f.armor } end
    if f.quality then list[#list + 1] = { "quality", (A.Items.QUALITY_NAME[f.quality] or "?") .. " quality" } end
    if f.usable then list[#list + 1] = { "usable", "Usable by me" } end
    if f.near then list[#list + 1] = { "near", "Around my level" } end
    if f.wished then list[#list + 1] = { "wished", "Wishlist" } end
    return list
end
local function Clear(key)
    if key == "instance" then X.f.boss = nil end
    if key == "text" then X.f.text = ""; X.search:SetText("") else X.f[key] = nil end
    X.Refresh()
end

local function Results()
    local f = X.f
    local rows = A.Loot.Search({ text = f.text, instance = f.instance, boss = f.boss, kind = f.kind, slot = f.slot, quality = f.quality,
        armor = f.armor, usable = f.usable and Class() or nil, wished = f.wished or nil })
    if f.near then
        local level = A.Recommend.Level()
        local out = {}
        for _, r in ipairs(rows) do
            local inst = r.instance and A.Content.Instance(r.instance)
            if not level or not inst or not inst.levels or (inst.levels[1] <= level + 3 and inst.levels[2] >= level - 5) then out[#out + 1] = r end
        end
        rows = out
    end
    return rows
end

local function Build(host)
    X.side = UI.Panel(host, "walnut"); X.side:SetPoint("TOPLEFT"); X.side:SetSize(SIDE_W, W.CONTENT_H)
    X.sideTitle = UI.Text(X.side, 17, true); X.sideTitle:SetPoint("TOPLEFT", 14, -12); X.sideTitle:SetText("Refine")
    X.clearAll = UI.Button(X.side, "Clear all", nil, nil, 84, 24, function()
        X.f = {}; X.search:SetText(""); X.Refresh() end)
    X.clearAll:SetPoint("TOPRIGHT", -10, -10)
    local y = 46
    local function Label(text)
        local t = UI.Text(X.side, 12, false, UI.MUTED); t:SetPoint("TOPLEFT", 14, -y); t:SetText(text); y = y + 18
    end
    local function Drop(label, get, entries, title)
        Label(label)
        local d = UI.Dropdown(X.side, 12, y, SIDE_W - 24, get, entries, title); y = y + 36
        return d
    end
    X.dSource = Drop("Source", function() return SourceLabel(X.f.kind) end, function()
        local e = {}
        for _, s in ipairs(SOURCES) do e[#e + 1] = { text = s[2], checked = X.f.kind == s[1], action = function() X.f.kind = s[1]; X.Refresh() end } end
        return e
    end, "Source")
    X.dInstance = Drop("Instance", function() local i = X.f.instance and A.Content.Instance(X.f.instance); return i and i.name or "All instances" end, function()
        local e = { { text = "All instances", checked = X.f.instance == nil, action = function() X.f.instance, X.f.boss = nil, nil; X.Refresh() end } }
        for _, inst in ipairs(A.Content.All()) do
            e[#e + 1] = { text = inst.name, checked = X.f.instance == inst.id, action = function() X.f.instance, X.f.boss = inst.id, nil; X.Refresh() end }
        end
        return e
    end, "Instance")
    X.dBoss = Drop("Boss", function() return BossName(X.f.boss) or (X.f.instance and "All bosses" or "Choose an instance first") end, function()
        local inst = X.f.instance and A.Content.Instance(X.f.instance)
        local e = { { text = "All bosses", checked = X.f.boss == nil, action = function() X.f.boss = nil; X.Refresh() end } }
        for _, b in ipairs(inst and inst.bosses or {}) do e[#e + 1] = { text = b.name, checked = X.f.boss == b.key, action = function() X.f.boss = b.key; X.Refresh() end } end
        if not inst then e[1].text = "Choose an instance first"; e[1].disabled = true end
        return e
    end, "Boss")
    X.dSlot = Drop("Slot", function() return X.f.slot or "Any slot" end, function()
        local e = { { text = "Any slot", checked = X.f.slot == nil, action = function() X.f.slot = nil; X.Refresh() end } }
        for _, s in ipairs(A.Items.SLOTS) do e[#e + 1] = { text = s, checked = X.f.slot == s, action = function() X.f.slot = s; X.Refresh() end } end
        return e
    end, "Slot")
    X.dArmor = Drop("Armour type", function() return X.f.armor or "Any armour" end, function()
        local e = { { text = "Any armour", checked = X.f.armor == nil, action = function() X.f.armor = nil; X.Refresh() end } }
        for _, s in ipairs(ARMORS) do e[#e + 1] = { text = s, checked = X.f.armor == s, action = function() X.f.armor = s; X.Refresh() end } end
        return e
    end, "Armour type")
    X.dQuality = Drop("Quality", function() return X.f.quality and A.Items.QUALITY_NAME[X.f.quality] or "Any quality" end, function()
        local e = { { text = "Any quality", checked = X.f.quality == nil, action = function() X.f.quality = nil; X.Refresh() end } }
        for q = 2, 5 do e[#e + 1] = { text = A.Items.QUALITY_NAME[q], checked = X.f.quality == q, action = function() X.f.quality = q; X.Refresh() end } end
        return e
    end, "Quality")
    y = y + 4
    X.tUsable = UI.Segment(X.side, "Usable by me", 12, y, SIDE_W - 24, function() X.f.usable = not X.f.usable or nil; X.Refresh() end); y = y + 32
    UI.Tip(X.tUsable, "Usable by me", "Hides armour your class cannot wear. Weapons depend on trainable skills, so they stay listed.")
    X.tNear = UI.Segment(X.side, "Around my level", 12, y, SIDE_W - 24, function() X.f.near = not X.f.near or nil; X.Refresh() end); y = y + 32
    X.tWish = UI.Segment(X.side, "Wishlist only", 12, y, SIDE_W - 24, function() X.f.wished = not X.f.wished or nil; X.Refresh() end); y = y + 40
    X.note = UI.Text(X.side, 11, false, UI.MUTED, true); X.note:SetPoint("TOPLEFT", 14, -y); X.note:SetWidth(SIDE_W - 28); X.note:SetHeight(80); X.note:SetJustifyV("TOP")
    X.note:SetText("\"Reference\" items come from the Classic reference and are checked against your client. \"Seen\" items dropped in your own runs.")
    -- Results
    local x, w = SIDE_W + 14, W.CONTENT_W - SIDE_W - 14
    X.search = UI.Edit(host, x, 0, 360, "Search items, bosses, instances, quests", function(text) X.f.text = text; X.Refresh() end)
    X.count = UI.Text(host, 13, false, UI.MUTED); X.count:SetPoint("TOPRIGHT", 0, -6); X.count:SetJustifyH("RIGHT"); X.count:SetWidth(300)
    X.chips = UI.ChipRow(host, Clear); X.chips:SetPoint("TOPLEFT", x, -36)
    X.noChips = UI.Text(host, 12, false, UI.MUTED); X.noChips:SetPoint("TOPLEFT", x + 2, -40); X.noChips:SetText("No filters: showing every known item.")
    X.header = CreateFrame("Frame", nil, host); X.header:SetPoint("TOPLEFT", x, -66); X.header:SetSize(w, 20)
    local nameW = math.floor((w - 14) * .28)
    for _, c in ipairs({ { "Item", 40 }, { "Type", 44 + nameW }, { "Source", 44 + nameW + 128 } }) do
        local t = UI.Text(X.header, 11, false, UI.MUTED); t:SetPoint("LEFT", c[2], 0); t:SetText(c[1])
    end
    local t = UI.Text(X.header, 11, false, UI.MUTED); t:SetPoint("RIGHT", -16, 0); t:SetText("Upgrade · Source of fact · Wish"); t:SetJustifyH("RIGHT")
    X.list = UI.List(host, x, 88, w, W.CONTENT_H - 88, { rowHeight = 34,
        build = function(row) LR.Build(row, w - 14, true) end,
        paint = function(row, d) LR.Paint(row, d, true) end,
        click = function(d) if d.instance then W.Open("journal", { instance = d.instance, tab = "loot" }) end end })
    A.Items.OnReady("lootIndex", function() if X.list:IsVisible() then X.list:Paint() end end)
end

function X.Refresh()
    if not X.list then return end
    for _, d in ipairs({ X.dSource, X.dInstance, X.dBoss, X.dSlot, X.dArmor, X.dQuality }) do d:Refresh() end
    X.dBoss:SetEnabled(X.f.instance ~= nil)
    X.tUsable:Select(X.f.usable); X.tNear:Select(X.f.near); X.tWish:Select(X.f.wished)
    local chips = Chips()
    X.chips:Set(chips); X.noChips:SetShown(#chips == 0)
    local rows = Results()
    X.count:SetText(#rows .. (#rows == 1 and " item" or " items"))
    local empty
    if #chips > 0 then empty = "Nothing matches these filters. Remove a filter above, or use Clear all."
    else empty = "The reference holds no items yet." end
    if X.f.boss and #rows == 0 then empty = "No drops listed for " .. (BossName(X.f.boss) or "this boss") .. " in the reference. Remove the boss filter to see the whole instance." end
    X.list:SetData(rows, empty)
end
A.LootIndex = X

W.Register("loot", { label = "Loot Index", icon = "lootType",
    tip = "Search every known drop, quest and reputation reward. Filter by source, instance, boss, slot, armour, quality and use; star what you want.",
    Build = Build,
    -- arg: { instance, boss, wished, text, kind, reset } — reset starts from no filters, so nothing old stays hidden.
    Shown = function(arg)
        if type(arg) == "table" then
            if arg.reset then X.f = {} end
            for _, k in ipairs({ "instance", "boss", "wished", "text", "kind", "slot" }) do if arg[k] ~= nil then X.f[k] = arg[k] end end
            X.search:SetText(X.f.text or "")
        end
        X.Refresh()
    end,
    Render = function() X.Refresh() end })
