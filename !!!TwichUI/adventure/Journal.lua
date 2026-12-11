-- Adventure Center: Adventure Journal. An illustrated, searchable catalogue of dungeons and raids; each instance opens on
-- its Overview (banner, what it is, level, size, encounters, entrance, objectives, notable rewards, keys) with tabs for
-- Bosses, Loot, Quests, Map, Preparation and History. Facts carry their provenance (UI.PROVENANCE); nothing missing
-- from the reference is presented as absent from the game. Shared loot rows (A.LootRow) are used by the Loot Index too.
local R = TwichUI
local A = R.Adventure
local UI, W = A.UI, A.Window

---------------------------------------------------------------------------
-- Shared loot rows: icon, name (quality colour), type, source, upgrade hint, provenance word, wishlist star
---------------------------------------------------------------------------
local LR = {}
A.LootRow = LR
LR.PROVENANCE_TIP = {
    forever = "Confirmed from Forever's own client files.",
    inherited = "From the Classic reference, not yet confirmed on Forever. The client's own item name is checked when shown.",
    observed = "You saw this drop on Forever (recorded by this account).",
}
local STANDING = { [5] = "Friendly", [6] = "Honored", [7] = "Revered", [8] = "Exalted" }
LR.STANDING = STANDING
function LR.SourceText(row)
    if row.kind == "reputation" then return UI.Plain(row.factionName or "Reputation") .. " · " .. (STANDING[row.standing] or "?") end
    local inst = row.instance and A.Content.Instance(row.instance)
    local where = inst and inst.name or (row.instance and ("Instance " .. row.instance)) or "?"
    if row.kind == "key" then return UI.Plain(where) .. " · key" end
    if row.kind == "quest" then return "Quest: " .. UI.Plain(row.quest or "?") .. " · " .. UI.Plain(where) end
    return UI.Plain(row.bossName or "Any enemy") .. " · " .. UI.Plain(where)
end
function LR.TypeText(row)
    local slot = A.Loot.SlotOf(row)
    local armor = A.Loot.ArmorOf(row)
    if slot and slot ~= "Other" then return slot .. (armor and (" · " .. armor) or "") end
    local info = row.info
    if info and info.state ~= "loading" then return UI.Plain(info.subclass or info.class or "Item") end
    return slot or "Item"
end
-- Upgrade hint from TwichUI's gear module (stat weights for your class and talents, against what you wear). Never for
-- items you cannot use; nil when there is no judgement yet. Returns word, colour, tooltip lines.
local VERDICT = { likely = { "Likely upgrade", UI.GREEN }, possible = { "Possible upgrade", UI.GOLD }, empty = { "Fills an empty slot", UI.GREEN } }
function LR.Upgrade(row)
    local info = row.info
    if not (info and info.link and R.GearHints and R.GearHints.Judge) then return nil end
    -- Never call something you cannot use an upgrade, whatever the stat weights say.
    local _, class
    if UnitClass then _, class = UnitClass("player") end
    if class and A.Loot and A.Loot.UsableBy and A.Loot.UsableBy(row, class) == "no" then return nil end
    local ok, judged = pcall(R.GearHints.Judge, info.link)
    if not ok or not judged or not judged.result then return nil end
    local v = VERDICT[judged.result.verdict]
    if not v then return nil end
    local lines = { "From your class's stat weights compared with what you wear (TwichUI gear hints), not item level." }
    for i, c in ipairs(judged.result.changes or {}) do
        if i <= 5 and R.GearEval.Label then lines[#lines + 1] = (c.delta > 0 and "+" or "") .. c.delta .. " " .. R.GearEval.Label(c.family) end
    end
    if judged.level then lines[#lines + 1] = "Usable from level " .. judged.level .. "." end
    return v[1], v[2], table.concat(lines, "\n")
end
function LR.Build(row, width, showSource)
    row.icon = UI.ItemIcon(row, 26); row.icon:SetPoint("LEFT", 6, 0)
    local nameW = showSource and math.floor(width * .28) or math.floor(width * .40)
    row.name = UI.Text(row, 13); row.name:SetPoint("LEFT", 40, 0); row.name:SetWidth(nameW)
    row.kind = UI.Text(row, 12, false, UI.MUTED); row.kind:SetPoint("LEFT", 44 + nameW, 0); row.kind:SetWidth(124)
    local x = 44 + nameW + 128
    if showSource then row.source = UI.Text(row, 12, false, UI.MUTED); row.source:SetPoint("LEFT", x, 0); row.source:SetWidth(math.max(80, width - x - 214)) end
    row.up = CreateFrame("Frame", nil, row); row.up:SetSize(104, 20); row.up:SetPoint("RIGHT", -106, 0); row.up:EnableMouse(true)
    row.upText = UI.Text(row.up, 12, false, UI.GREEN); row.upText:SetAllPoints(); row.upText:SetJustifyH("RIGHT")
    UI.Tip(row.up, function(self) return self.title end, function(self) return self.body end)
    row.prov = CreateFrame("Frame", nil, row); row.prov:SetSize(66, 20); row.prov:SetPoint("RIGHT", -34, 0)
    row.provText = UI.Text(row.prov, 11, false, UI.MUTED); row.provText:SetAllPoints(); row.provText:SetJustifyH("RIGHT")
    row.prov:EnableMouse(true)
    UI.Tip(row.prov, function(self) return self.title end, function(self) return self.body end)
    row.star = UI.Star(row, 18); row.star:SetPoint("RIGHT", -8, 0)
end
function LR.Paint(row, d, showSource)
    d.info = A.Items.Get(d.item, d.expected)
    local info = d.info
    row.icon:SetItem(d.item, nil, d.expected)
    row.icon.extra = LR.PROVENANCE_TIP[d.provenance] .. (d.observed and ("\nYou have seen it drop " .. d.observed .. (d.observed == 1 and " time." or " times.")) or "")
    local name, color = UI.ItemName(d.item, d.expected)
    if (not info or info.state == "loading") and d.refQuality then color = A.Items.QUALITY[d.refQuality] or color; name = d.expected or name end
    row.name:SetText(UI.Plain(name)); row.name:SetTextColor(unpack(color))
    row.kind:SetText(LR.TypeText(d))
    if showSource then row.source:SetText(LR.SourceText(d)) end
    local word, c, tip = LR.Upgrade(d)
    row.up:SetShown(word ~= nil)
    if word then row.upText:SetText(word); row.upText:SetTextColor(unpack(c)); row.up.title, row.up.body = word, tip end
    local p = d.provenance
    if info and info.state == "mismatch" then
        row.provText:SetText("Check"); row.provText:SetTextColor(unpack(UI.AMBER))
        row.prov.title, row.prov.body = "Item differs from the reference", "The client names this item ID differently, so it may not be the same item on Forever. It is left out of recommendations."
    else
        row.provText:SetText(UI.PROVENANCE_SHORT[p] or "Reference"); row.provText:SetTextColor(unpack(p == "observed" and UI.GREEN or UI.MUTED))
        row.prov.title, row.prov.body = UI.PROVENANCE[p] or UI.PROVENANCE.inherited, LR.PROVENANCE_TIP[p] or LR.PROVENANCE_TIP.inherited
    end
    row.star.item = d.item; row.star:Paint(A.Loot.IsWished(d.item))
end

---------------------------------------------------------------------------
-- Adventure Journal
---------------------------------------------------------------------------
local J = { kind = "all", tab = "overview", text = "", fits = false }
local CAT_W = 262
local TABS = { { "overview", "Overview" }, { "bosses", "Bosses" }, { "loot", "Loot" }, { "quests", "Quests" }, { "map", "Map" },
    { "prep", "Preparation" }, { "history", "History" } }

local function Instances()
    local out = {}
    local text = J.text:lower()
    local level = A.Recommend.Level()
    for _, inst in ipairs(A.Content.All()) do
        local ok = (J.kind == "all" or inst.kind == J.kind) and (text == "" or inst.name:lower():find(text, 1, true) ~= nil)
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

local function SetTab(tab)
    J.tab = tab
    for id, b in pairs(J.tabs) do b:Select(id == tab) end
    for id, p in pairs(J.panels) do p:SetShown(id == tab) end
    if J.selected then J.Paint() end
end

local function Facts(inst)
    local required, optional = 0, 0
    for _, b in ipairs(inst.bosses) do if b.optional or b.rare then optional = optional + 1 else required = required + 1 end end
    return required, optional
end

-- Map tab: Forever's own dungeon map art (map/Data.lua) drawn as its 4×3 tiles, scaled to fit, one floor at a time.
local ART_W, ART_H, TILE = 1002, 668, 256
local function MapData(inst)
    local D = R.MapExploreData
    local d = D and D.dungeons and D.dungeons[inst.instance or inst.id]
    return d and d.floors and #d.floors > 0 and d or nil
end
local function PaintMap(inst)
    local m = J.map
    local d = MapData(inst)
    m.view:SetShown(d ~= nil); m.empty:SetShown(d == nil)
    if not d then
        m.empty:Set("No map for this instance", "Forever's client files have no map art for " .. UI.Plain(inst.name) .. ", so none is shown."
            .. (inst.entrance and (" Entrance: " .. UI.Plain(inst.entrance) .. ".") or ""), nil, nil, "mapsNavigation")
        for _, b in ipairs(m.floors) do b:Hide() end
        return
    end
    J.floor = math.min(J.floor or 1, #d.floors)
    local fl = d.floors[J.floor]
    local scale = math.min(m.view:GetWidth() / ART_W, m.view:GetHeight() / ART_H)
    m.page:SetScale(scale)
    m.page:ClearAllPoints(); m.page:SetPoint("CENTER", m.view, "CENTER", 0, 0)
    for i = 1, 12 do
        local row, col = math.floor((i - 1) / 4), (i - 1) % 4
        local px0, py0 = col * TILE, row * TILE
        local pw, ph = math.min(TILE, ART_W - px0), math.min(TILE, ART_H - py0)
        local tex = m.tiles[i]
        tex:SetTexture(fl[3][i]); tex:SetTexCoord(0, pw / TILE, 0, ph / TILE)
        tex:ClearAllPoints(); tex:SetPoint("TOPLEFT", m.page, "TOPLEFT", px0, -py0); tex:SetSize(pw, ph)
    end
    for i, b in ipairs(m.floors) do
        local f = d.floors[i]
        b:SetShown(f ~= nil and #d.floors > 1)
        if f then b:SetText(UI.Plain(f[2] ~= "" and f[2] or ("Floor " .. i))); b:Select(i == J.floor) end
    end
    m.caption:SetText((inst.entrance and ("Entrance: " .. UI.Plain(inst.entrance) .. ". ") or "") .. "Map art from Forever's client files. Encounter positions are not marked: the reference does not hold them yet.")
end

local function Build(host)
    -- Catalogue
    J.cat = UI.Panel(host, "walnut"); J.cat:SetPoint("TOPLEFT"); J.cat:SetSize(CAT_W, W.CONTENT_H)
    J.search = UI.Edit(J.cat, 10, 10, CAT_W - 20, "Search instances", function(text) J.text = text or ""; J.Refresh() end)
    J.seg = {}
    for i, k in ipairs({ { "all", "All" }, { "dungeon", "Dungeons" }, { "raid", "Raids" } }) do
        J.seg[k[1]] = UI.Segment(J.cat, k[2], 10 + (i - 1) * 81, 42, 79, function() J.kind = k[1]; for id, b in pairs(J.seg) do b:Select(id == k[1]) end; J.Refresh() end)
    end
    J.seg.all:Select(true)
    J.fitBtn = UI.Button(J.cat, "Around my level", 10, 72, CAT_W - 20, 24, function() J.fits = not J.fits; J.fitBtn:SetText(J.fits and "Around my level ✓" or "Around my level"); J.Refresh() end, "chip")
    UI.Tip(J.fitBtn, "Around my level", "Show only instances within three levels of your character's level.")
    J.list = UI.List(J.cat, 4, 102, CAT_W - 8, W.CONTENT_H - 108, { rowHeight = 46,
        build = function(row)
            row.art = row:CreateTexture(nil, "ARTWORK"); row.art:SetSize(36, 36); row.art:SetPoint("LEFT", 6, 0)
            row.name = UI.Text(row, 14); row.name:SetPoint("TOPLEFT", 48, -6); row.name:SetPoint("RIGHT", -6, 0)
            row.level = UI.Text(row, 11, false, UI.MUTED); row.level:SetPoint("BOTTOMLEFT", 48, 7); row.level:SetPoint("RIGHT", -24, 0)
            row.star = row:CreateTexture(nil, "OVERLAY"); row.star:SetSize(13, 13); row.star:SetPoint("BOTTOMRIGHT", -8, 8); row.star:SetTexture(UI.STAR); row.star:SetTexCoord(0, .5, 0, .5)
        end,
        paint = function(row, inst)
            row.art:SetTexture(UI.Art(inst, 64)); UI.Set(row.name, inst.name)
            local lv = inst.levels and (inst.levels[1] .. (inst.levels[2] > inst.levels[1] and ("–" .. inst.levels[2]) or "")) or "?"
            row.level:SetText((inst.kind == "raid" and "Raid · " or "") .. "Level " .. lv .. (inst.wings and (" · " .. #inst.wings .. " wings") or ""))
            row.star:SetShown(A.Loot.WishedCount(inst.id) > 0)
        end,
        selected = function(inst) return inst == J.selected end,
        click = function(inst) J.Select(inst) end })
    -- Detail
    local x, w = CAT_W + 14, W.CONTENT_W - CAT_W - 14
    J.w = w
    J.detail = CreateFrame("Frame", nil, host); J.detail:SetPoint("TOPLEFT", x, 0); J.detail:SetSize(w, W.CONTENT_H)
    J.bannerFrame = UI.Panel(J.detail, "espresso"); J.bannerFrame:SetPoint("TOPLEFT"); J.bannerFrame:SetSize(w, 150)
    J.banner = UI.Banner(J.bannerFrame); J.banner:SetPoint("TOPLEFT", 3, -3); J.banner:SetPoint("BOTTOMRIGHT", -3, 3)
    J.name = UI.Text(J.bannerFrame, 25, true); J.name:SetPoint("TOPLEFT", 18, -46); J.name:SetWidth(w - 260)
    J.meta = UI.Text(J.bannerFrame, 13, false, UI.IVORY); J.meta:SetPoint("TOPLEFT", 19, -80); J.meta:SetWidth(w - 40)
    J.prov = UI.Text(J.bannerFrame, 11, false, UI.MUTED); J.prov:SetPoint("TOPLEFT", 19, -100); J.prov:SetWidth(w - 40)
    J.find = UI.Button(J.bannerFrame, "Find group", nil, nil, 108, 26, function() if J.selected then W.FindGroups(J.selected) end end, "confirmation")
    J.find:SetPoint("BOTTOMLEFT", 18, 12)
    J.prepB = UI.Button(J.bannerFrame, "Prepare", nil, nil, 92, 26, function() if J.selected then W.Open("readiness", { instance = J.selected.id }) end end)
    J.prepB:SetPoint("LEFT", J.find, "RIGHT", 8, 0)
    J.lootB = UI.Button(J.bannerFrame, "In Loot Index", nil, nil, 120, 26, function() if J.selected then W.Open("loot", { instance = J.selected.id, reset = true }) end end)
    J.lootB:SetPoint("LEFT", J.prepB, "RIGHT", 8, 0)
    J.tabs, J.panels = {}, {}
    local tw = math.floor((w - 6 * 6) / #TABS)
    for i, t in ipairs(TABS) do
        J.tabs[t[1]] = UI.Segment(J.detail, t[2], (i - 1) * (tw + 6), 160, tw, function() SetTab(t[1]) end)
        local p = CreateFrame("Frame", nil, J.detail); p:SetPoint("TOPLEFT", 0, -194); p:SetSize(w, W.CONTENT_H - 194); p:Hide()
        J.panels[t[1]] = p
    end
    local ph = W.CONTENT_H - 194
    -- Overview tab
    local P = J.panels.overview
    J.about = UI.Card(P, "About", "journeyChronicle"); J.about:SetPoint("TOPLEFT"); J.about:SetSize(w - 290, ph)
    J.summary = UI.Text(J.about.body, 14, false, UI.IVORY, true); J.summary:SetPoint("TOPLEFT"); J.summary:SetPoint("RIGHT"); J.summary:SetHeight(60)
    UI.FillWidth(J.summary, J.about.body)
    J.summary:SetJustifyV("TOP")
    J.objTitle = UI.Text(J.about.body, 13, true, UI.GOLD); J.objTitle:SetPoint("TOPLEFT", 0, -70); J.objTitle:SetText("Objectives")
    J.objectives = UI.Text(J.about.body, 13, false, UI.IVORY, true); J.objectives:SetPoint("TOPLEFT", 0, -90); J.objectives:SetPoint("RIGHT"); J.objectives:SetHeight(80)
    UI.FillWidth(J.objectives, J.about.body)
    J.objectives:SetJustifyV("TOP")
    J.rewTitle = UI.Text(J.about.body, 13, true, UI.GOLD); J.rewTitle:SetPoint("TOPLEFT", 0, -176); J.rewTitle:SetText("Notable rewards")
    J.rewards = {}
    for i = 1, 8 do
        local ic = UI.ItemIcon(J.about.body, 38); ic:SetPoint("TOPLEFT", (i - 1) * 46, -198); J.rewards[i] = ic
    end
    J.rewNone = UI.Text(J.about.body, 12, false, UI.MUTED, true); J.rewNone:SetPoint("TOPLEFT", 0, -198); J.rewNone:SetPoint("RIGHT")
    UI.FillWidth(J.rewNone, J.about.body)
    J.facts = UI.Card(P, "At a glance", "mapsNavigation"); J.facts:SetPoint("TOPRIGHT"); J.facts:SetSize(276, ph)
    J.fact = {}
    for i, k in ipairs({ { "level", "Level" }, { "size", "Group size" }, { "bosses", "Encounters" }, { "zone", "Zone" }, { "entrance", "Entrance" },
        { "side", "Faction" }, { "wings", "Wings" }, { "keys", "Keys" }, { "runs", "Your runs" } }) do
        local f = UI.Fact(J.facts.body, k[2], 252); f:SetPoint("TOPLEFT", 0, -(i - 1) * 26)
        f.value:SetWordWrap(false)
        J.fact[k[1]] = f
    end
    -- Bosses tab: list and the chosen boss's detail
    P = J.panels.bosses
    J.bossList = UI.List(P, 0, 0, 300, ph, { rowHeight = 46,
        build = function(row)
            row.medal = row:CreateTexture(nil, "ARTWORK"); row.medal:SetSize(38, 38); row.medal:SetPoint("LEFT", 4, 0)
            row.num = UI.Text(row, 12, true, UI.IVORY); row.num:SetPoint("BOTTOMRIGHT", row.medal, "BOTTOMRIGHT", 1, -1)
            row.name = UI.Text(row, 14); row.name:SetPoint("TOPLEFT", 50, -6); row.name:SetPoint("RIGHT", -30, 0)
            row.flag = UI.Text(row, 11, false, UI.MUTED); row.flag:SetPoint("BOTTOMLEFT", 50, 7); row.flag:SetPoint("RIGHT", -30, 0)
            row.status = row:CreateTexture(nil, "OVERLAY"); row.status:SetSize(18, 18); row.status:SetPoint("RIGHT", -8, 0)
        end,
        paint = function(row, boss)
            local run = A.Runs.Current()
            local inRun = run and A.Runs.Content(run) == J.selected
            local killed = inRun and run.kills[boss.key]
            row.medal:SetTexture(UI.Art(J.selected, 64)); row.num:SetText(tostring(boss.index))
            UI.Set(row.name, boss.name); row.name:SetTextColor(unpack(killed and UI.MUTED or UI.IVORY))
            row.flag:SetText((killed and "Defeated · " or "") .. (boss.optional and "Optional" or boss.rare and "Rare: may not appear" or "Required"))
            row.status:SetShown(inRun == true); row.status:SetTexture(killed and UI.DONE or UI.TODO)
        end,
        selected = function(boss) return boss == J.boss end,
        click = function(boss) J.boss = boss; J.Paint() end })
    J.bossCard = UI.Card(P, "", nil, "Loot Index", function()
        if J.selected and J.boss then W.Open("loot", { instance = J.selected.id, boss = J.boss.key, reset = true }) end end)
    J.bossCard:SetPoint("TOPLEFT", 314, 0); J.bossCard:SetSize(w - 314, ph)
    J.bossNote = UI.Text(J.bossCard.body, 13, false, UI.IVORY, true); J.bossNote:SetPoint("TOPLEFT"); J.bossNote:SetPoint("RIGHT"); J.bossNote:SetHeight(54)
    UI.FillWidth(J.bossNote, J.bossCard.body)
    J.bossNote:SetJustifyV("TOP")
    J.roleTips = {}
    for i, role in ipairs({ { "tank", "TANK", "Tank" }, { "healer", "HEALER", "Healer" }, { "dps", "DAMAGER", "Damage" } }) do
        local f = CreateFrame("Frame", nil, J.bossCard.body); f:SetSize(w - 340, 44); f:SetPoint("TOPLEFT", 0, -60 - (i - 1) * 48)
        f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetSize(24, 24); f.icon:SetPoint("TOPLEFT"); f.icon:SetTexture(UI.RoleBadge(role[2]))
        f.label = UI.Text(f, 12, true, UI.GOLD); f.label:SetPoint("TOPLEFT", 32, 0); f.label:SetText(role[3])
        f.text = UI.Text(f, 12, false, UI.IVORY, true); f.text:SetPoint("TOPLEFT", 32, -16); f.text:SetPoint("RIGHT"); f.text:SetHeight(28); f.text:SetJustifyV("TOP"); f.text:SetWidth(w - 372)
        f.key = role[1]
        J.roleTips[i] = f
    end
    J.noTips = UI.Text(J.bossCard.body, 12, false, UI.MUTED, true); J.noTips:SetPoint("TOPLEFT", 0, -62); J.noTips:SetWidth(w - 340)
    J.noTips:SetText("No role advice in the reference for this boss: only well-established tactics are included.")
    J.bossLootTitle = UI.Text(J.bossCard.body, 13, true, UI.GOLD); J.bossLootTitle:SetPoint("TOPLEFT", 0, -210); J.bossLootTitle:SetText("Drops")
    J.bossLoot = {}
    for i = 1, 8 do local ic = UI.ItemIcon(J.bossCard.body, 34); ic:SetPoint("TOPLEFT", (i - 1) * 40, -232); J.bossLoot[i] = ic end
    J.bossLootNone = UI.Text(J.bossCard.body, 12, false, UI.MUTED, true); J.bossLootNone:SetPoint("TOPLEFT", 0, -232); J.bossLootNone:SetPoint("RIGHT")
    UI.FillWidth(J.bossLootNone, J.bossCard.body)
    J.bossProv = UI.Text(J.bossCard.body, 11, false, UI.MUTED, true); J.bossProv:SetPoint("BOTTOMLEFT"); J.bossProv:SetPoint("RIGHT")
    UI.FillWidth(J.bossProv, J.bossCard.body)
    -- Loot tab
    P = J.panels.loot
    J.lootBoss = UI.Dropdown(P, 0, 0, 220, function() return J.lootBossKey and J.selected and J.selected.bossIndex and (function()
            for _, b in ipairs(J.selected.bosses) do if b.key == J.lootBossKey then return b.name end end end)() or "All bosses" end,
        function()
            local entries = { { text = "All bosses", checked = J.lootBossKey == nil, action = function() J.lootBossKey = nil; J.Paint() end } }
            for _, b in ipairs(J.selected and J.selected.bosses or {}) do
                entries[#entries + 1] = { text = b.name, checked = J.lootBossKey == b.key, action = function() J.lootBossKey = b.key; J.Paint() end }
            end
            return entries
        end, "Boss")
    J.lootMine = UI.Segment(P, "Usable by me", 230, 0, 130, function() J.lootUsable = not J.lootUsable; J.lootMine:Select(J.lootUsable); J.Paint() end)
    J.lootCount = UI.Text(P, 12, false, UI.MUTED); J.lootCount:SetPoint("TOPRIGHT", -4, -6); J.lootCount:SetJustifyH("RIGHT"); J.lootCount:SetWidth(300)
    J.loot = UI.List(P, 0, 34, w, ph - 34, { rowHeight = 34,
        build = function(row) LR.Build(row, w - 14, true) end,
        paint = function(row, d) LR.Paint(row, d, true) end })
    -- Quests tab
    P = J.panels.quests
    J.quests = UI.List(P, 0, 0, w, ph - 96, { rowHeight = 52,
        build = function(row)
            row.name = UI.Text(row, 14); row.name:SetPoint("TOPLEFT", 10, -5); row.name:SetPoint("RIGHT", -170, 0)
            row.detail = UI.Text(row, 12, false, UI.MUTED); row.detail:SetPoint("TOPLEFT", 10, -22); row.detail:SetPoint("RIGHT", -170, 0)
            row.goal = UI.Text(row, 12, false, UI.IVORY); row.goal:SetPoint("TOPLEFT", 10, -36); row.goal:SetPoint("RIGHT", -170, 0)
            row.state = UI.Text(row, 12, true); row.state:SetPoint("TOPRIGHT", -10, -8); row.state:SetJustifyH("RIGHT"); row.state:SetWidth(150)
            row.prov = UI.Text(row, 11, false, UI.MUTED); row.prov:SetPoint("TOPRIGHT", -10, -26); row.prov:SetJustifyH("RIGHT"); row.prov:SetWidth(150)
        end,
        paint = function(row, q)
            UI.Set(row.name, q.name)
            row.detail:SetText(UI.Plain(table.concat({ q.level and ("Level " .. q.level) or "", q.side and q.side ~= "Both" and q.side or "Both factions",
                q.start and ("From " .. q.start) or "" }, " · "):gsub("^ · ", "")))
            UI.Set(row.goal, (q.prereq and ("Needs: " .. q.prereq .. ". ") or "") .. (q.goal or ""))
            row.state:SetText(q.status); row.state:SetTextColor(unpack(q.statusColor or UI.MUTED))
            row.prov:SetText(q.provenance == "observed" and "Seen in your log" or "Classic reference")
        end })
    J.keys = UI.Card(P, "Keys and attunements", "markers"); J.keys:SetPoint("BOTTOMLEFT"); J.keys:SetSize(w, 88)
    J.keyText = UI.Text(J.keys.body, 12, false, UI.IVORY, true); J.keyText:SetAllPoints(); J.keyText:SetJustifyV("TOP")
    UI.FillWidth(J.keyText, J.keys.body)
    -- Map tab
    P = J.panels.map
    J.map = { floors = {}, tiles = {} }
    J.map.view = CreateFrame("Frame", nil, P); J.map.view:SetPoint("TOPLEFT", 0, -34); J.map.view:SetSize(w, ph - 60); J.map.view:SetClipsChildren(true)
    J.map.bg = R.Look.Solid(J.map.view, "BACKGROUND", { .06, .045, .035 }, 1); J.map.bg:SetAllPoints()
    J.map.page = CreateFrame("Frame", nil, J.map.view); J.map.page:SetSize(ART_W, ART_H)
    for i = 1, 12 do J.map.tiles[i] = J.map.page:CreateTexture(nil, "ARTWORK") end
    for i = 1, 6 do
        J.map.floors[i] = UI.Segment(P, "", (i - 1) * 124, 0, 120, function() J.floor = i; PaintMap(J.selected) end)
    end
    J.map.caption = UI.Text(P, 11, false, UI.MUTED, true); J.map.caption:SetPoint("BOTTOMLEFT", 2, 2); J.map.caption:SetWidth(w - 4); J.map.caption:SetHeight(22)
    J.map.empty = UI.Empty(P, w, ph, "mapsNavigation"); J.map.empty:SetPoint("TOPLEFT")
    -- Preparation tab
    P = J.panels.prep
    J.prepCard = UI.Card(P, "Before you go", "reminderShow", "Open Readiness", function() if J.selected then W.Open("readiness", { instance = J.selected.id }) end end)
    J.prepCard:SetAllPoints()
    J.prepText = UI.Text(J.prepCard.body, 13, false, UI.IVORY, true); J.prepText:SetAllPoints(); J.prepText:SetJustifyV("TOP")
    UI.FillWidth(J.prepText, J.prepCard.body)
    -- History tab
    P = J.panels.history
    J.history = UI.List(P, 0, 0, w, ph, { rowHeight = 34,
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
    J.historyEmpty = UI.Empty(P, w, ph, "diagTimeline"); J.historyEmpty:SetPoint("TOPLEFT"); J.historyEmpty:Hide()
    SetTab("overview")
end

local function QuestRows(inst)
    local rows, seen = {}, {}
    local log = A.Runs.QuestsUnder(inst.name)
    local done = {}
    for _, q in ipairs(inst.quests or {}) do
        local status, color = "Not started", UI.MUTED
        if q.id and C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
            local ok, v = pcall(C_QuestLog.IsQuestFlaggedCompleted, q.id)
            if ok and A.Ids.Plain(v) == true then status, color = "Completed", UI.GREEN end
        end
        for _, l in ipairs(log or {}) do
            if A.Content.Normalize(l.title) == A.Content.Normalize(q.name) then
                status, color = l.complete and "Ready to turn in" or "In your log", l.complete and UI.GREEN or UI.GOLD
                seen[A.Content.Normalize(l.title)] = true
            end
        end
        if log == nil and status == "Not started" then status = "Unknown" end
        local side = A.Recommend.Side()
        if q.side and side and q.side ~= "Both" and q.side ~= side then status, color = q.side .. " only", UI.MUTED end
        rows[#rows + 1] = { name = q.name, level = q.level, side = q.side, start = q.start, prereq = q.prereq, goal = q.goal,
            status = status, statusColor = color, provenance = "inherited" }
        done[q.name] = true
    end
    for _, l in ipairs(log or {}) do
        if not seen[A.Content.Normalize(l.title)] then
            table.insert(rows, 1, { name = l.title, status = l.complete and "Ready to turn in" or "In your log", statusColor = l.complete and UI.GREEN or UI.GOLD,
                provenance = "observed", goal = "In your quest log under this instance's header." })
        end
    end
    return rows, log
end

local function PrepText(inst)
    local lines = {}
    local level = A.Recommend.Level()
    if level and inst.levels then
        if level < inst.levels[1] then lines[#lines + 1] = "|cffdb9a4dYou are level " .. level .. "; groups usually go from level " .. inst.levels[1] .. ".|r"
        elseif level > inst.levels[2] + 5 then lines[#lines + 1] = "You are well above this instance's level; it should be quick."
        else lines[#lines + 1] = "|cffa1cc78Your level (" .. level .. ") suits this instance.|r" end
    end
    local p = A.Readiness.Suggest and A.Readiness.Suggest(inst)
    if p then
        local e = A.Readiness.Evaluate(p)
        lines[#lines + 1] = ""
        lines[#lines + 1] = "|cffdbb266Suggested supplies (" .. UI.Plain(p.name) .. ")|r"
        for i, r in ipairs(e.rows) do
            if i <= 7 then
                lines[#lines + 1] = (r.status == "ready" and "Ready · " or r.status == "unknown" and "Not checked · " or "Missing " .. math.max(0, (r.count or 0) - (r.have or 0)) .. " · ")
                    .. UI.Plain(r.name or ("Item " .. r.item)) .. " (" .. (r.have or "?") .. "/" .. r.count .. ")"
            end
        end
        if e.percent then lines[#lines + 1] = e.percent .. "% of known requirements ready" .. ((e.unknown or 0) > 0 and (" · " .. e.unknown .. " not checked") or "") end
    end
    if inst.keys and #inst.keys > 0 then
        lines[#lines + 1] = ""
        lines[#lines + 1] = "|cffdbb266Keys and attunements|r"
        for _, key in ipairs(inst.keys) do
            local have = key.item and A.Items.Count(key.item, true)
            local state = key.item and (have == nil and "unknown" or have > 0 and "you have it" or "not in your bags or known bank")
                or (key.quest and (A.Readiness.QuestDone(key.quest) and "done" or "not done")) or "unknown"
            lines[#lines + 1] = UI.Plain(key.name) .. " · " .. state .. (key.optional and " (optional)" or "") .. " · " .. UI.Plain(key.why or "")
        end
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = "Repairs and purchases happen at vendors; Readiness lists what is missing but never buys, moves or withdraws anything."
    return table.concat(lines, "\n")
end

function J.Paint()
    local inst = J.selected
    if not inst then return end
    J.banner:SetInstance(inst, .45)
    UI.Set(J.name, inst.name)
    local required, optional = Facts(inst)
    J.meta:SetText(UI.Plain(W.LevelText(inst) .. (inst.kind == "dungeon" and " · 5 players" or "") .. (inst.zone and (" · " .. inst.zone) or "")))
    J.prov:SetText((inst.provenance == "forever" and "Instance confirmed in Forever's client files" or "Instance not yet confirmed on Forever")
        .. " · boss list, loot and quests: Classic reference, unverified")
    local tab = J.tab
    if tab == "overview" then
        J.about:SetTitle("About " .. inst.name)
        UI.Set(J.summary, inst.summary or ("The reference has no description of " .. inst.name .. " yet."))
        local obj = {}
        for _, o in ipairs(inst.objectives or {}) do obj[#obj + 1] = "• " .. o end
        if #obj == 0 then obj[1] = "• Defeat " .. (inst.bosses[#inst.bosses] and inst.bosses[#inst.bosses].name or "its final boss") end
        UI.Set(J.objectives, table.concat(obj, "\n"))
        local loot = {}
        for _, drop in ipairs(inst.loot or {}) do loot[#loot + 1] = drop end
        table.sort(loot, function(a, b) return (a.quality or 0) > (b.quality or 0) end)
        for i, ic in ipairs(J.rewards) do
            local d = loot[i]
            ic:SetShown(d ~= nil)
            if d then ic:SetItem(d[1], nil, d[2]); ic.extra = "Reference drop" .. (d[3] and inst.bosses[d[3]] and (" from " .. inst.bosses[d[3]].name) or "") end
        end
        J.rewNone:SetShown(#loot == 0)
        J.rewNone:SetText("No drops in the reference yet. Items you see drop are added as \"Seen\".")
        J.fact.level:SetValue(inst.levels and (inst.levels[1] .. (inst.levels[2] > inst.levels[1] and ("–" .. inst.levels[2]) or "")) or "Unknown")
        J.fact.size:SetValue((inst.size or (inst.kind == "dungeon" and 5) or "?") .. " players")
        J.fact.bosses:SetValue(required .. (optional > 0 and (" + " .. optional .. " optional") or ""))
        J.fact.zone:SetValue(inst.zone or "Unknown")
        J.fact.entrance:SetValue(inst.entrance or "Unknown")
        J.fact.side:SetValue(inst.side and (inst.side .. " side") or "Both")
        local wings = {}
        for _, wg in ipairs(inst.wings or {}) do wings[#wings + 1] = wg.name end
        J.fact.wings:SetValue(#wings > 0 and table.concat(wings, ", ") or "One")
        local keys = {}
        for _, k in ipairs(inst.keys or {}) do keys[#keys + 1] = k.name end
        J.fact.keys:SetValue(#keys > 0 and table.concat(keys, ", ") or "None listed")
        J.fact.runs:SetValue(tostring(#A.Runs.History({ instance = inst.id }, 200)))
        UI.Tip(J.fact.entrance, "Entrance", function() return inst.entrance or "Unknown" end)
    elseif tab == "bosses" then
        if not J.boss or J.boss.key:match("^(%d+)") ~= tostring(inst.id) then J.boss = inst.bosses[1] end
        J.bossList:SetData(inst.bosses, "The reference has no boss list for this instance. Bosses you defeat are recorded as you play.")
        J.bossCard:SetShown(J.boss ~= nil)
        local b = J.boss
        if b then
            J.bossCard:SetTitle(b.index .. ". " .. b.name)
            UI.Set(J.bossNote, b.note or "No description in the reference yet.")
            local any = false
            for _, f in ipairs(J.roleTips) do
                local tip = b[f.key]
                f:SetShown(tip ~= nil); if tip then UI.Set(f.text, tip); any = true end
            end
            -- No tips: one neutral line (not under a role heading) saying why.
            J.noTips:SetShown(not any)
            local drops = {}
            for _, drop in ipairs(inst.loot or {}) do if drop[3] == b.index then drops[#drops + 1] = drop end end
            for i, ic in ipairs(J.bossLoot) do
                local d = drops[i]
                ic:SetShown(d ~= nil)
                if d then ic:SetItem(d[1], nil, d[2]); ic.extra = "Reference drop from " .. b.name end
            end
            J.bossLootNone:SetShown(#drops == 0); J.bossLootNone:SetText("No drops listed for this boss in the reference.")
            J.bossProv:SetText("Classic reference, unverified on Forever. Kills you record mark it Defeated in the tracker and here.")
        end
    elseif tab == "loot" then
        local _, class; if UnitClass then _, class = UnitClass("player") end
        local rows = A.Loot.Search({ instance = inst.id, boss = J.lootBossKey, usable = J.lootUsable and A.Ids.Plain(class) or nil })
        J.lootBoss:Refresh()
        J.lootCount:SetText(#rows .. (#rows == 1 and " item" or " items"))
        J.loot:SetData(rows, J.lootBossKey and "No drops listed for this boss. Choose All bosses to see the instance's loot." or "No drops in the reference yet. Items you see drop here are added as \"Seen\".")
    elseif tab == "quests" then
        local rows, log = QuestRows(inst)
        J.quests:SetData(rows, log == nil and "Your quest log cannot be read on this client, and the reference has no quests for this instance."
            or "No quests for this instance in the reference or your quest log.")
        local lines = {}
        for _, key in ipairs(inst.keys or {}) do lines[#lines + 1] = UI.Plain(key.name) .. (key.optional and " (optional)" or "") .. " · " .. UI.Plain(key.why or "") end
        J.keyText:SetText(#lines > 0 and table.concat(lines, "\n") or "None listed for this instance in the reference.")
    elseif tab == "map" then
        PaintMap(inst)
    elseif tab == "prep" then
        J.prepText:SetText(PrepText(inst))
    elseif tab == "history" then
        local runs = A.Runs.History({ instance = inst.id }, 200)
        J.history:SetData(runs, "")
        J.historyEmpty:SetShown(#runs == 0)
        if #runs == 0 then J.historyEmpty:Set("No runs here yet", "Runs of " .. UI.Plain(inst.name) .. " on this account appear here once the tracker has recorded one.",
            "Find a group", function() W.FindGroups(inst) end, "diagTimeline") end
    end
end

function J.Select(inst)
    if J.selected ~= inst then J.boss, J.lootBossKey, J.floor = nil, nil, 1 end
    J.selected = inst
    J.list:Paint()
    J.Paint()
end
function J.Refresh()
    local list = Instances()
    J.list:SetData(list, "No instance matches. Clear the search or the level filter.")
    if J.scrollPending then J.scrollPending = nil; for i, d in ipairs(list) do if d == J.selected then J.list:ScrollTo(i) end end end
    if not J.selected then
        local top = A.Recommend.Top(1)[1]
        J.Select(top and top.instance or list[1] or A.Content.All()[1])
    else
        J.Paint()
    end
end

W.Register("journal", { label = "Adventure Journal", icon = "journeyChronicle",
    tip = "Every dungeon and raid: what it is, its bosses, loot, quests, map, what to bring and your runs there.",
    Build = Build,
    Shown = function(arg)
        local id, tab, boss = arg, nil, nil
        if type(arg) == "table" then id, tab, boss = arg.instance, arg.tab, arg.boss end
        local inst = id and A.Content.Instance(id)
        if inst then J.Select(inst) end
        if inst and boss then for _, b in ipairs(inst.bosses) do if b.key == boss then J.boss = b end end end
        SetTab(tab or (inst and "overview") or J.tab)
        J.scrollPending = true
    end,
    Render = function() J.Refresh() end })
