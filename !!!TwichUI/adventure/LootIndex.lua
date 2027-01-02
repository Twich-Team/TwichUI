-- Adventure Center: character-aware equipment discovery and the full source catalogue.
local R = TwichUI
local A = R.Adventure
local UI, W, LR = A.UI, A.Window, A.LootRow
local X = { f = {} }
local SIDE_W = 215
local SOURCES = { { nil, "All sources" }, { "dungeon", "Dungeon drops" }, { "raid", "Raid drops" }, { "quest", "Quest rewards" },
    { "reputation", "Reputation rewards" }, { "key", "Access items" } }
local MODES = {
    { "dungeon", "Dungeon gear", "loot", "Equipment from dungeon encounters and enemies.", 389 },
    { "raid", "Raid gear", "targetArt", "Equipment from raid encounters and enemies.", 409, "raid-gear" },
    { "upgrades", "Potential upgrades", "lootUpgrade", "Compare eligible equipment against what you wear.", 43, "potential-upgrades" },
    { "quest", "Quest rewards", "quests", "Rewards from quests in the Adventure Journal.", 230 },
    { "reputation", "Reputation rewards", "reputation", "Rewards unlocked by faction standing.", 48 },
    { "wishlist", "My wishlist", "wishlist", "Items you have starred across Adventure Center.", 289 },
}
local ARMORS = { "Cloth", "Leather", "Mail", "Plate" }
local function SourceLabel(k) for _, s in ipairs(SOURCES) do if s[1] == k then return s[2] end end return "All sources" end
local function ModeLabel(k) for _, m in ipairs(MODES) do if m[1] == k then return m[2] end end return "All known sources" end
local function Encounter(key)
    if not key then return nil end
    local id = key:match("^(%d+):%d+$")
    local inst = id and A.Content.Instance(tonumber(id))
    return A.Content.BossByKey(inst, key)
end
local function BossName(key)
    local boss = Encounter(key)
    return boss and boss.name or key
end
local function Class() local _, c; if UnitClass then _, c = UnitClass("player") end; return A.Ids.Plain(c) end

local function Filter(key, value)
    X.f[key] = value
    X.list.offset = 0
    X.Refresh()
end
local function SetMode(mode)
    X.mode, X.f = mode, {}
    X.search:SetText("")
    X.list.offset = 0
end
local function ClearAll()
    SetMode(nil)
    X.Refresh()
end
local function Clear(key)
    if key == "mode" then X.mode = nil end
    if key == "instance" then X.f.boss = nil end
    if key == "text" then X.search:SetText("") end
    Filter(key, nil)
end

local function Chips()
    local f, list = X.f, {}
    if X.mode then list[#list + 1] = { "mode", ModeLabel(X.mode) } end
    if f.text and f.text ~= "" then list[#list + 1] = { "text", "Search" } end
    if f.faction then list[#list + 1] = { "faction", "Selected faction" } end
    if f.item then list[#list + 1] = { "item", "Selected item" } end
    if f.kind then list[#list + 1] = { "kind", SourceLabel(f.kind) } end
    if f.instance then local i = A.Content.Instance(f.instance); list[#list + 1] = { "instance", i and i.name or "Instance" } end
    if f.boss then list[#list + 1] = { "boss", "Boss: " .. (BossName(f.boss) or "?") } end
    if f.slot then list[#list + 1] = { "slot", f.slot } end
    if f.armor then list[#list + 1] = { "armor", f.armor } end
    if f.quality then list[#list + 1] = { "quality", A.Items.QUALITY_NAME[f.quality] or "Quality" } end
    if f.usable then list[#list + 1] = { "usable", "Class armour" } end
    if f.near then list[#list + 1] = { "near", "Around my level" } end
    if f.wished and X.mode ~= "wishlist" then list[#list + 1] = { "wished", "Wishlist" } end
    return list
end
local MODE_SOURCE = { dungeon = "dungeon", raid = "raid", quest = "quest", reputation = "reputation" }
local UP_RANK = { likely = 1, empty = 2, possible = 3 }
local function Results()
    local f, mode = X.f, X.mode
    local class, level, side = Class(), A.Recommend.Level(), A.Recommend.Side()
    local upgrades = mode == "upgrades"
    local rows = A.Loot.Search({ text = f.text, item = f.item, instance = f.instance, boss = f.boss, faction = f.faction,
        kind = f.kind or MODE_SOURCE[mode], slot = f.slot, quality = f.quality, armor = f.armor,
        usable = (f.usable or upgrades) and class or nil, equipment = upgrades or mode == "dungeon" or mode == "raid",
        wished = f.wished or mode == "wishlist", browse = not f.quality and not f.item })
    X.upgrades = {}
    local neighbourhood = {}
    local hydrated = 0
    if f.near or upgrades then
        local out = {}
        for position, row in ipairs(rows) do
            local near, relevance = A.Loot.AroundLevel(row, level, side)
            if not f.near or near then
                if upgrades and row.info.state == "loading" and hydrated < 70 then
                    row.info = A.Items.Get(row.item, row.expected); hydrated = hydrated + 1
                end
                local hint = upgrades and A.Loot.Upgrade(row, level, class)
                if not upgrades or hint then
                    out[#out + 1] = row
                    X.upgrades[row] = hint or nil
                    neighbourhood[row] = (relevance or 0) * (#rows + 1) + position
                end
            end
        end
        rows = out
    end
    if X.sort == "name" then
        table.sort(rows, function(a, b)
            local an, bn = a.info.name or a.expected or "", b.info.name or b.expected or ""
            if an ~= bn then return an < bn end
            if a.item ~= b.item then return a.item < b.item end
            return LR.SourceText(a) < LR.SourceText(b)
        end)
    elseif upgrades then
        table.sort(rows, function(a, b)
            local nearA, nearB = A.Loot.AroundLevel(a, level, side), A.Loot.AroundLevel(b, level, side)
            if nearA ~= nearB then return nearA end
            local ar, br = UP_RANK[X.upgrades[a].result.verdict], UP_RANK[X.upgrades[b].result.verdict]
            if ar ~= br then return ar < br end
            if a.item ~= b.item then return a.item < b.item end
            return LR.SourceText(a) < LR.SourceText(b)
        end)
    elseif f.near then
        table.sort(rows, function(a, b) return neighbourhood[a] < neighbourhood[b] end)
    end
    return rows
end

local function ShowSource(d)
    if d.kind == "reputation" and d.faction then W.Open("reputation", { faction = d.faction }); return end
    if not d.instance then return end
    if d.kind == "quest" then W.Open("journal", { instance = d.instance, tab = "quests", quest = d.quest })
    elseif d.kind == "key" then W.Open("journal", { instance = d.instance, tab = "prep" })
    elseif d.boss then W.Open("journal", { instance = d.instance, tab = "bosses", boss = d.boss })
    else W.Open("journal", { instance = d.instance, tab = "loot" }) end
end

local function Build(host)
    local width = W.CONTENT_W
    local hero = UI.Panel(host, "espresso"); hero:SetPoint("TOPLEFT"); hero:SetSize(width, 86)
    local painting = UI.Banner(hero)
    painting:SetPoint("TOPRIGHT", -3, -3); painting:SetSize(math.floor(width * .57), 80)
    painting:SetInstance(A.Content.Instance(230), .47)
    painting:SetAlpha(.85)
    local art = hero:CreateTexture(nil, "ARTWORK", nil, 2); art:SetSize(62, 62); art:SetPoint("LEFT", 17, 0); UI.Icon(art, "loot", 62)
    local t = UI.Text(hero, 29, true); t:SetPoint("TOPLEFT", 93, -12); t:SetText("Loot Index")
    t = UI.Text(hero, 14, false, UI.MUTED); t:SetPoint("TOPLEFT", 95, -52); t:SetText("Find equipment, quest rewards and items worth tracking. Drop data: ForeverDB.net.")

    X.tiles = {}
    local tileW = math.floor((width - 5 * 8) / #MODES)
    for i, mode in ipairs(MODES) do
        local tile = UI.Segment(host, "", (i - 1) * (tileW + 8), 96, tileW, function()
            SetMode(X.mode ~= mode[1] and mode[1] or nil)
            X.Refresh()
        end)
        tile:SetHeight(91); tile.text:Hide()
        local face = CreateFrame("Frame", nil, tile); face:SetAllPoints(tile); face:SetFrameLevel(tile:GetFrameLevel() + 1)
        local backdrop = UI.Banner(face); backdrop:SetPoint("TOPLEFT", 4, -4); backdrop:SetSize(tileW - 8, 83)
        if mode[6] then
            backdrop:SetPainting(UI.Scene(mode[6]), 2, .42)
        else
            backdrop:SetInstance(A.Content.Instance(mode[5]), .47); backdrop:SetAlpha(.48)
        end
        local shade = face:CreateTexture(nil, "ARTWORK", nil, 2)
        if shade.SetGradient and CreateColor then
            shade:SetPoint("BOTTOMLEFT", 4, 4); shade:SetSize(tileW - 8, 41); shade:SetColorTexture(1, 1, 1, 1)
            shade:SetGradient("VERTICAL", CreateColor(.06, .04, .03, .94), CreateColor(.06, .04, .03, 0))
        end
        if not mode[6] then
            tile.art = face:CreateTexture(nil, "ARTWORK", nil, 2)
            tile.art:SetSize(49, 49); tile.art:SetPoint("TOP", 0, -5)
            UI.Icon(tile.art, mode[3], 49)
        end
        tile.title = UI.Text(face, 14, true, UI.IVORY, true); tile.title:SetPoint("TOP", 0, -56); tile.title:SetWidth(tileW - 10)
        tile.title:SetHeight(29); tile.title:SetJustifyH("CENTER"); UI.Set(tile.title, mode[2])
        UI.Tip(tile, mode[2], mode[4])
        X.tiles[mode[1]] = tile
    end

    local bodyY = 231
    X.side = UI.Panel(host, "walnut"); X.side:SetPoint("TOPLEFT", 0, -bodyY); X.side:SetSize(SIDE_W, 372)
    X.sideTitle = UI.Text(X.side, 17, true); X.sideTitle:SetPoint("TOPLEFT", 14, -12); X.sideTitle:SetText("Refine loot")
    X.clearAll = UI.Button(X.side, "Clear all", nil, nil, 77, 24, ClearAll)
    X.clearAll:SetPoint("TOPRIGHT", -10, -9)
    local y = 43
    local function Drop(label, get, entries)
        local text = UI.Text(X.side, 12, false, UI.GOLD); text:SetPoint("TOPLEFT", 14, -y); text:SetText(label)
        local d = UI.Dropdown(X.side, 12, y + 15, SIDE_W - 24, get, entries, label)
        y = y + 46
        return d
    end
    X.dSource = Drop("Source", function() return SourceLabel(X.f.kind or MODE_SOURCE[X.mode]) end, function()
        local e = {}
        for _, s in ipairs(SOURCES) do
            e[#e + 1] = { text = s[2], checked = (X.f.kind or MODE_SOURCE[X.mode]) == s[1], action = function()
                if MODE_SOURCE[X.mode] ~= s[1] and MODE_SOURCE[X.mode] then X.mode = nil end
                Filter("kind", s[1])
            end }
        end
        return e
    end)
    X.dInstance = Drop("Instance", function()
        local inst = X.f.instance and A.Content.Instance(X.f.instance)
        return inst and inst.name or "All instances"
    end, function()
        local e = { { text = "All instances", checked = X.f.instance == nil, action = function() X.f.boss = nil; Filter("instance", nil) end } }
        for _, inst in ipairs(A.Content.All()) do
            e[#e + 1] = { text = inst.name, checked = X.f.instance == inst.id, action = function() X.f.boss = nil; Filter("instance", inst.id) end }
        end
        return e
    end)
    X.dBoss = Drop("Encounter", function() return BossName(X.f.boss) or (X.f.instance and "All bosses" or "Choose an instance") end, function()
        local inst = X.f.instance and A.Content.Instance(X.f.instance)
        local e = { { text = "All bosses", checked = X.f.boss == nil, action = function() Filter("boss", nil) end } }
        for _, b in ipairs(inst and inst.bosses or {}) do e[#e + 1] = { text = b.name, checked = X.f.boss == b.key, action = function() Filter("boss", b.key) end } end
        return e
    end)
    UI.Tip(X.dBoss, "Filter by encounter", "Select an instance to see its bosses.")
    local function Choices(key, title, any, values, labels)
        return Drop(title, function() return X.f[key] and (labels and labels[X.f[key]] or X.f[key]) or any end, function()
            local e = { { text = any, checked = X.f[key] == nil, action = function() Filter(key, nil) end } }
            for _, value in ipairs(values) do
                e[#e + 1] = { text = labels and labels[value] or value, checked = X.f[key] == value, action = function() Filter(key, value) end }
            end
            return e
        end)
    end
    X.dSlot = Choices("slot", "Equipment slot", "Any slot", A.Items.SLOTS)
    X.dArmor = Choices("armor", "Armour type", "Any armour", ARMORS)
    X.dQuality = Choices("quality", "Quality", "Any quality", { 0, 1, 2, 3, 4, 5 }, A.Items.QUALITY_NAME)
    X.tUsable = UI.Segment(X.side, "Hide incompatible armour", 12, y + 1, SIDE_W - 24, function() Filter("usable", not X.f.usable or nil) end)
    UI.Tip(X.tUsable, "Hide incompatible armour", "Hides armour your class cannot wear. Possible training and other requirements remain on the native item tooltip.")
    X.tNear = UI.Segment(X.side, "Around my level", 12, y + 31, SIDE_W - 24, function() Filter("near", not X.f.near or nil) end)
    UI.Tip(X.tNear, "Around my level", "Prioritises nearby dungeon levels and entrances for your faction. Upcoming items can be shown up to three levels ahead.")
    X.side:SetHeight(y + 70)

    local x, w = SIDE_W + 12, width - SIDE_W - 12
    local toolY = 195
    X.search = UI.Edit(host, 0, toolY, width - 178, "Search items, bosses, quests and places", function(text)
        if X.f.item then X.f.item = nil end
        Filter("text", text ~= "" and text or nil)
    end)
    X.all = UI.Button(host, "Browse all loot", width - 164, toolY, 164, 26, ClearAll)
    UI.Tip(X.all, "Browse all loot", "Clear the current mode and filters to search the whole catalogue.")
    X.results = UI.Panel(host, "espresso"); X.results:SetPoint("TOPLEFT", x, -bodyY); X.results:SetSize(w, W.CONTENT_H - bodyY)
    X.count = UI.Text(X.results, 15, true); X.count:SetPoint("TOPLEFT", 13, -12); X.count:SetWidth(w - 173)
    local function SortLabel() return X.mode == "upgrades" and "By comparison" or X.f.near and "By relevance" or "By source" end
    X.sortBy = UI.Dropdown(X.results, w - 152, 7, 141, function() return X.sort == "name" and "By item name" or SortLabel() end, function()
        return {
            { text = SortLabel(), checked = X.sort ~= "name", action = function() X.sort = nil; X.list.offset = 0; X.Refresh() end },
            { text = "By item name", checked = X.sort == "name", action = function() X.sort = "name"; X.list.offset = 0; X.Refresh() end },
        }
    end, "Sort loot")
    X.chips = UI.ChipRow(X.results, Clear); X.chips:SetPoint("TOPLEFT", 10, -40)
    X.noChips = UI.Text(X.results, 13, false, UI.MUTED); X.noChips:SetPoint("TOPLEFT", 13, -45)
    X.noChips:SetText("All dungeons, raids, quests and factions")
    X.header = UI.Panel(X.results, "walnut"); X.header:SetPoint("TOPLEFT", 3, -96); X.header:SetSize(w - 6, 25)
    local source, state = LR.Columns(w - 22)
    for _, c in ipairs({ { "Item", 57 }, { "Source", source + 6 }, { "Details", state + 6 }, { "Wish", w - 45 } }) do
        local label = UI.Text(X.header, 12, true, UI.GOLD); label:SetPoint("LEFT", c[2], 0); label:SetText(c[1])
    end
    X.list = UI.List(X.results, 4, 123, w - 8, W.CONTENT_H - bodyY - 124, { rowHeight = 51,
        build = function(row) LR.Build(row, w - 22, true) end,
        paint = function(row, d)
            LR.Paint(row, d, true, X.upgrades[d])
            if d.instance or d.faction then row.detail = (row.detail or "") .. "\nClick to open this item's source." end
        end,
        selected = function(d) return d.item == X.f.item end,
        click = ShowSource })
    X.empty = UI.Empty(X.results, w - 18, 172, "loot"); X.empty:SetPoint("TOPLEFT", 9, -96)
end

local function PlaceChips(chips)
    X.chips:Set(chips)
    local x, y, width = 0, 0, X.results:GetWidth() - 20
    for i, data in ipairs(chips) do
        local chip = X.chips.chips[i]
        chip:SetWidth(math.min(chip:GetWidth(), 171))
        chip.text:SetWidth(chip:GetWidth() - 30)
        if x + chip:GetWidth() > width then x, y = 0, y + 26 end
        chip:ClearAllPoints(); chip:SetPoint("TOPLEFT", x, -y)
        chip.title = data[2]
        x = x + chip:GetWidth() + 6
    end
end

function X.Refresh()
    if not X.list then return end
    for _, d in ipairs({ X.dSource, X.dInstance, X.dBoss, X.dSlot, X.dArmor, X.dQuality, X.sortBy }) do d:Refresh() end
    X.dBoss:SetEnabled(X.f.instance ~= nil)
    for id, tile in pairs(X.tiles) do
        tile:Select(id == X.mode)
        tile.title:SetTextColor(unpack(id == X.mode and UI.GOLD or UI.IVORY))
    end
    X.tUsable:Select(X.f.usable); X.tNear:Select(X.f.near)
    local chips = Chips()
    PlaceChips(chips); X.noChips:SetShown(#chips == 0)
    local rows = Results()
    local inst = X.f.instance and A.Content.Instance(X.f.instance)
    local heading = X.f.item and UI.ItemName(X.f.item) or (inst and inst.name or ModeLabel(X.mode))
    UI.Set(X.count, heading .. "  ·  " .. #rows .. (#rows == 1 and " result" or " results"))
    X.noChips:SetText(X.mode == "upgrades" and "Comparable equipment for your character" or "All dungeons, raids, quests and factions")
    X.list:SetData(rows, "")
    local found = #rows > 0
    X.results:SetHeight(found and W.CONTENT_H - 231 or 276)
    X.header:SetShown(found); X.list:SetShown(found); X.empty:SetShown(not found)
    if found then return end
    if X.f.boss then
        X.empty:Set("No matching drops", "No drops are listed for " .. (BossName(X.f.boss) or "this encounter") .. " with these filters.",
            "Show instance loot", function() Clear("boss") end, "loot")
    elseif X.mode == "upgrades" then
        X.empty:Set("No eligible upgrades", "Comparisons need readable equipment and item requirements. Dungeon gear is still available to explore.",
            "Browse dungeon gear", function() SetMode("dungeon"); X.Refresh() end, "gearComparison")
    elseif X.mode == "wishlist" and #A.Loot.Wishlist() == 0 then
        X.empty:Set("Your wishlist is empty", "Star wanted items in the Loot Index or Adventure Journal to track them here.", "Browse all loot", ClearAll, "wishlist")
    elseif #chips > 0 then
        X.empty:Set("No matching loot", "Clear a filter to broaden the search.", "Browse all loot", ClearAll, "loot")
    else
        X.empty:Set("Loot catalogue unavailable", "The catalogue has no item sources to display.", "Adventure Journal", function() W.Open("journal") end, "journal")
    end
end
A.LootIndex = X

W.Register("loot", { label = "Loot Index", icon = "lootType",
    tip = "Explore dungeon gear, quest rewards and faction rewards. Star items to track them across Adventure Center.",
    Build = Build,
    Shown = function(arg)
        if not X.firstOpen then
            X.firstOpen = true
            if type(arg) ~= "table" and A.Recommend.Level() then
                X.mode = "dungeon"
                X.f.near, X.f.usable = true, true
            end
        end
        if type(arg) == "table" then
            if arg.reset then SetMode(arg.mode)
            elseif arg.mode then X.mode = arg.mode end
            for _, k in ipairs({ "instance", "boss", "item", "faction", "wished", "text", "kind", "slot", "near", "usable" }) do
                if arg[k] ~= nil then X.f[k] = arg[k] end
            end
            local encounter = Encounter(X.f.boss)
            if encounter then X.f.boss = encounter.key end
            X.search:SetText(X.f.text or "")
            X.list.offset = 0
        end
    end,
    Render = function() X.Refresh() end })
