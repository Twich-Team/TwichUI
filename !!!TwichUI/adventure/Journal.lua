-- Adventure Center: Journal (content first: instance → bosses, loot, quests, history) and Loot Index (item first: search
-- and filters over every source). One wishlist across both. Reference rows say where their facts come from.
local R = TwichUI
local A = R.Adventure
local UI, W = A.UI, A.Window
local TEX = R.PATH .. [[media\textures\]]

local PROVENANCE = {
    forever = { "Forever", "Instance ID confirmed from Forever's own client files." },
    inherited = { "Reference", "A long-standing Classic fact, not yet confirmed on Forever. It is checked against the client when shown." },
    observed = { "Seen", "Seen by you on Forever (a kill or a drop this account recorded)." },
}
local function ProvenanceText(p) return (PROVENANCE[p] or PROVENANCE.inherited)[1] end
local function ProvenanceTip(p) return (PROVENANCE[p] or PROVENANCE.inherited)[2] end
local KIND = { dungeon = "Dungeon", raid = "Raid", reputation = "Reputation", key = "Key" }
local STANDING = { [5] = "Friendly", [6] = "Honored", [7] = "Revered", [8] = "Exalted" }

local function SourceText(row)
    if row.kind == "reputation" then return UI.Plain(row.factionName or "Reputation") .. " · " .. (STANDING[row.standing] or "?") end
    local inst = row.instance and A.Content.Instance(row.instance)
    local where = inst and inst.name or (row.instance and ("Instance " .. row.instance)) or "?"
    if row.kind == "key" then return UI.Plain(where) .. " · key" end
    return UI.Plain(row.bossName or "Unknown boss") .. " · " .. UI.Plain(where)
end
local function TypeText(info)
    if not info or info.state == "loading" then return "…" end
    local slot = A.Items.Slot(info)
    if slot and slot ~= "Other" then return slot .. (info.subclass and info.classID == 4 and info.subclass ~= "Miscellaneous" and (" · " .. info.subclass) or "") end
    return UI.Plain(info.subclass or info.class or "Item")
end

-- One loot row layout for both pages: icon, name, type, source, provenance, star.
local function BuildLootRow(row, width, showSource)
    row.icon = UI.ItemIcon(row, 24); row.icon:SetPoint("LEFT", 6, 0)
    row.name = UI.Text(row, 13); row.name:SetPoint("LEFT", 38, 0); row.name:SetWidth(showSource and 250 or 300)
    row.kind = UI.Text(row, 12, false, UI.MUTED); row.kind:SetPoint("LEFT", showSource and 294 or 344, 0); row.kind:SetWidth(150)
    if showSource then row.source = UI.Text(row, 12, false, UI.MUTED); row.source:SetPoint("LEFT", 450, 0); row.source:SetWidth(width - 450 - 118) end
    row.prov = CreateFrame("Frame", nil, row); row.prov:SetSize(76, 20); row.prov:SetPoint("RIGHT", -34, 0)
    row.provText = UI.Text(row.prov, 11, false, UI.MUTED); row.provText:SetAllPoints(); row.provText:SetJustifyH("RIGHT")
    row.prov:EnableMouse(true)
    UI.Tip(row.prov, function(self) return self.title end, function(self) return self.body end)
    row.star = UI.Star(row, 18); row.star:SetPoint("RIGHT", -8, 0)
end
local function PaintLootRow(row, d, showSource)
    local info = d.info or A.Items.Get(d.item, d.expected)
    row.icon:SetItem(d.item, nil, d.expected)
    row.icon.extra = ProvenanceTip(d.provenance) .. (d.observed and ("\nYou have seen it drop " .. d.observed .. (d.observed == 1 and " time." or " times.")) or "")
    local name, color = UI.ItemName(d.item, d.expected)
    row.name:SetText(UI.Plain(name)); row.name:SetTextColor(unpack(color))
    row.kind:SetText(TypeText(info))
    if showSource then row.source:SetText(SourceText(d)) end
    local p = d.provenance
    if info and info.state == "mismatch" then
        row.provText:SetText("Check"); row.provText:SetTextColor(unpack(UI.AMBER))
        row.prov.title, row.prov.body = "Item differs from the reference", "The client names this item ID differently, so it may not be the same item on Forever. It is left out of recommendations."
    else
        row.provText:SetText(ProvenanceText(p)); row.provText:SetTextColor(unpack(p == "observed" and UI.GREEN or UI.MUTED))
        row.prov.title, row.prov.body = ProvenanceText(p), ProvenanceTip(p)
    end
    row.star.item = d.item; row.star:Paint(A.Loot.IsWished(d.item))
end

---------------------------------------------------------------------------
-- Journal
---------------------------------------------------------------------------
local J = { kind = "all", tab = "bosses", text = "" }
local function Instances()
    local out = {}
    local text = J.text:lower()
    for _, inst in ipairs(A.Content.All()) do
        if (J.kind == "all" or inst.kind == J.kind) and (text == "" or inst.name:lower():find(text, 1, true)) then out[#out + 1] = inst end
    end
    table.sort(out, function(a, b)
        local al, bl = a.levels and a.levels[1] or 99, b.levels and b.levels[1] or 99
        if a.kind ~= b.kind then return a.kind == "dungeon" end
        if al ~= bl then return al < bl end
        return a.name < b.name
    end)
    return out
end

local function SetTab(tab)
    J.tab = tab
    for id, b in pairs(J.tabs) do b:Select(id == tab) end
    for id, panel in pairs(J.panels) do panel:SetShown(id == tab) end
    W.Render({ tab = true })
end

local function BuildJournal(host)
    -- Instance list
    J.kinds = {}
    local kinds = { { "all", "All" }, { "dungeon", "Dungeons" }, { "raid", "Raids" } }
    for i, k in ipairs(kinds) do
        local id = k[1]
        J.kinds[id] = UI.Segment(host, k[2], (i - 1) * 76, 0, 72, function() J.kind = id; for kid, b in pairs(J.kinds) do b:Select(kid == id) end; W.Render({}) end)
    end
    J.kinds.all:Select(true)
    J.search = UI.Edit(host, 0, 32, 224, "Find an instance", function(v) J.text = v or ""; W.Render({}) end)
    J.list = UI.List(host, 0, 64, 230, W.CONTENT_H - 64, { rowHeight = 40,
        build = function(row)
            row.art = row:CreateTexture(nil, "ARTWORK"); row.art:SetSize(32, 32); row.art:SetPoint("LEFT", 6, 0)
            row.name = UI.Text(row, 13, true); row.name:SetPoint("TOPLEFT", 44, -5); row.name:SetWidth(150)
            row.meta = UI.Text(row, 11, false, UI.MUTED); row.meta:SetPoint("TOPLEFT", 44, -22); row.meta:SetWidth(150)
            row.star = row:CreateTexture(nil, "OVERLAY"); row.star:SetSize(13, 13); row.star:SetPoint("RIGHT", -24, 0); row.star:SetTexture(UI.STAR); row.star:SetTexCoord(0, .5, 0, .5)
            row.wish = UI.Text(row, 12, false, UI.GOLD); row.wish:SetPoint("LEFT", row.star, "RIGHT", 2, 0)
        end,
        paint = function(row, inst)
            row.art:SetTexture(UI.Art(inst, 32))
            UI.Set(row.name, inst.name)
            row.meta:SetText((KIND[inst.kind] or "") .. (inst.levels and (" · " .. inst.levels[1] .. "–" .. inst.levels[2]) or ""))
            local n = A.Loot.WishedCount(inst.id)
            row.star:SetShown(n > 0); row.wish:SetText(n > 0 and tostring(n) or "")
        end,
        selected = function(inst) return J.selected == inst end,
        click = function(inst) J.selected = inst; W.Render({ instance = true }) end })
    -- Detail: an illustrated header, then tabs
    local x, width = 244, W.CONTENT_W - 244
    J.header = CreateFrame("Frame", nil, host); J.header:SetPoint("TOPLEFT", x, 0); J.header:SetSize(width, 132)
    R.CraftLook.PanelFace(J.header, "walnut")
    J.headArt = J.header:CreateTexture(nil, "ARTWORK"); J.headArt:SetPoint("TOPLEFT", 6, -6); J.headArt:SetSize(220, 120)
    J.headArt:SetTexCoord(0, 1, .14, .86)
    J.headShade = J.header:CreateTexture(nil, "ARTWORK", nil, 2); R.Look.Fade(J.headShade, { .07, .05, .035 }, 0, .9, "HORIZONTAL")
    J.headShade:SetPoint("TOPLEFT", 126, -6); J.headShade:SetSize(100, 120)
    J.name = UI.Text(J.header, 24, true); J.name:SetPoint("TOPLEFT", 240, -14); J.name:SetSize(width - 260, 30)
    J.meta = UI.Text(J.header, 13, false, UI.MUTED); J.meta:SetPoint("TOPLEFT", 241, -46); J.meta:SetSize(width - 260, 16)
    J.provFrame = CreateFrame("Frame", nil, J.header); J.provFrame:SetPoint("TOPLEFT", 241, -66); J.provFrame:SetSize(width - 260, 16); J.provFrame:EnableMouse(true)
    J.prov = UI.Text(J.provFrame, 12, false, UI.MUTED); J.prov:SetAllPoints()
    UI.Tip(J.provFrame, "Where this comes from", function() return J.selected and (ProvenanceTip(J.selected.provenance) .. " Boss order, keys and drops are reference data until you see them yourself.") end)
    J.wishStar = J.header:CreateTexture(nil, "OVERLAY"); J.wishStar:SetSize(16, 16); J.wishStar:SetPoint("TOPRIGHT", -88, -16); J.wishStar:SetTexture(UI.STAR); J.wishStar:SetTexCoord(0, .5, 0, .5)
    J.wish = UI.Text(J.header, 13, false, UI.GOLD); J.wish:SetPoint("LEFT", J.wishStar, "RIGHT", 4, 0); J.wish:SetWidth(76)
    J.find = UI.Button(J.header, "Find group", 241, 94, 110, 26, function() if J.selected then W.FindGroups(J.selected) end end, "confirmation")
    J.prep = UI.Button(J.header, "Readiness", 357, 94, 100, 26, function() if J.selected then W.Open("readiness", { instance = J.selected.id }) end end)
    J.lootIndex = UI.Button(J.header, "In Loot Index", 463, 94, 120, 26, function() if J.selected then W.Open("loot", { instance = J.selected.id }) end end)
    J.tabs, J.panels = {}, {}
    local tabs = { { "bosses", "Bosses" }, { "loot", "Loot" }, { "quests", "Quests & keys" }, { "history", "History" } }
    for i, t in ipairs(tabs) do
        local id = t[1]
        J.tabs[id] = UI.Segment(host, t[2], x + (i - 1) * 124, 140, 120, function() SetTab(id) end)
        local panel = CreateFrame("Frame", nil, host); panel:SetPoint("TOPLEFT", x, -172); panel:SetSize(width, W.CONTENT_H - 172)
        J.panels[id] = panel
    end
    local listH = W.CONTENT_H - 172
    -- Bosses
    J.bosses = UI.List(J.panels.bosses, 0, 0, width, listH, { rowHeight = 34,
        build = function(row)
            row.order = UI.Text(row, 12, false, UI.MUTED); row.order:SetPoint("LEFT", 8, 0); row.order:SetWidth(22)
            row.status = row:CreateTexture(nil, "ARTWORK"); row.status:SetSize(18, 18); row.status:SetPoint("LEFT", 32, 0)
            row.name = UI.Text(row, 14, true); row.name:SetPoint("LEFT", 58, 0); row.name:SetWidth(260)
            row.strike = R.Look.Solid(row, "OVERLAY", { .86, .70, .40 }, .9); row.strike:SetHeight(1); row.strike:SetPoint("LEFT", row.name, "LEFT", 0, 0)
            row.flag = UI.Text(row, 12, false, UI.MUTED); row.flag:SetPoint("LEFT", 324, 0); row.flag:SetWidth(170)
            row.state = UI.Text(row, 12, false, UI.MUTED); row.state:SetPoint("LEFT", 498, 0); row.state:SetWidth(120)
            row.star = row:CreateTexture(nil, "OVERLAY"); row.star:SetSize(14, 14); row.star:SetPoint("RIGHT", -40, 0); row.star:SetTexture(UI.STAR); row.star:SetTexCoord(0, .5, 0, .5)
            row.wish = UI.Text(row, 12, false, UI.GOLD); row.wish:SetPoint("LEFT", row.star, "RIGHT", 2, 0); row.wish:SetWidth(30)
        end,
        paint = function(row, boss)
            local run = A.Runs.Current()
            local inRun = run and A.Runs.Content(run) == J.selected
            local killed = inRun and run.kills[boss.key]
            row.order:SetText(boss.index .. ".")
            row.status:SetTexture(killed and UI.DONE or UI.TODO); row.status:SetAlpha(inRun and 1 or .35)
            UI.Set(row.name, boss.name)
            row.name:SetTextColor(unpack(killed and UI.MUTED or UI.IVORY))
            row.strike:SetShown(killed ~= nil); row.strike:SetWidth(math.min(260, row.name:GetStringWidth()))
            row.flag:SetText(boss.optional and "Optional" or boss.rare and "Rare: may not appear" or "")
            row.state:SetText(killed and "Defeated" or inRun and "Not yet" or "")
            local t = A.Loot.WishedByInstance()[J.selected.id]
            local n = 0
            if t and t.bosses[boss.key] then for _ in pairs(t.bosses[boss.key]) do n = n + 1 end end
            row.star:SetShown(n > 0); row.wish:SetText(n > 0 and tostring(n) or "")
        end,
        click = function(boss) W.Open("loot", { instance = J.selected.id, boss = boss.key }) end })
    -- Loot
    J.loot = UI.List(J.panels.loot, 0, 0, width, listH, { rowHeight = 32,
        build = function(row) BuildLootRow(row, width, true) end,
        paint = function(row, d) PaintLootRow(row, d, true) end })
    -- Quests and keys
    J.questText = UI.Text(J.panels.quests, 13, false, UI.IVORY, true); J.questText:SetPoint("TOPLEFT", 8, -6); J.questText:SetSize(width - 16, listH - 12)
    J.questText:SetJustifyV("TOP")
    -- History
    J.history = UI.List(J.panels.history, 0, 0, width, listH, { rowHeight = 30,
        build = function(row)
            row.when = UI.Text(row, 12, false, UI.MUTED); row.when:SetPoint("LEFT", 8, 0); row.when:SetWidth(96)
            row.state = UI.Text(row, 13); row.state:SetPoint("LEFT", 108, 0); row.state:SetWidth(170)
            row.time = UI.Text(row, 12, false, UI.MUTED); row.time:SetPoint("LEFT", 284, 0); row.time:SetWidth(70)
            row.gold = UI.Text(row, 12, false, UI.MUTED); row.gold:SetPoint("LEFT", 358, 0); row.gold:SetWidth(90)
            row.deaths = UI.Text(row, 12, false, UI.MUTED); row.deaths:SetPoint("LEFT", 452, 0); row.deaths:SetWidth(80)
            row.char = UI.Text(row, 12, false, UI.MUTED); row.char:SetPoint("LEFT", 536, 0); row.char:SetPoint("RIGHT", -8, 0)
        end,
        paint = function(row, run)
            row.when:SetText(UI.Date(run.started))
            local killed, required, _, extra = A.Runs.Progress(run)
            row.state:SetText((run.state == "active" and "In progress" or run.state == "complete" and "Complete" or run.state == "partial" and "Partial" or "No bosses")
                .. (required > 0 and (" · " .. killed .. "/" .. required) or "") .. (extra > 0 and (" +" .. extra) or ""))
            row.time:SetText(UI.Duration(A.Runs.Elapsed(run)))
            row.gold:SetText(UI.Money(run.gold))
            row.deaths:SetText(run.deaths .. (run.deaths == 1 and " death" or " deaths"))
            UI.Set(row.char, (run.char or ""):match("^(.-) %- ") or run.char)
        end,
        click = function(run) if A.Tracker then A.Tracker.ShowSummary(run) end end })
    J.empty = UI.Text(host, 15, true, UI.MUTED, true); J.empty:SetPoint("CENTER", 120, 0); J.empty:SetSize(400, 60); J.empty:SetJustifyH("CENTER")
    SetTab("bosses")
end

local function QuestsText(inst)
    local lines = {}
    local quests = A.Runs.QuestsUnder(inst.name)
    lines[#lines + 1] = "|cffdbb266Quests in your log|r"
    if quests == nil then lines[#lines + 1] = "Your quest log cannot be read on this client."
    elseif #quests == 0 then lines[#lines + 1] = "None under a \"" .. UI.Plain(inst.name) .. "\" header in your quest log."
    else
        for _, q in ipairs(quests) do lines[#lines + 1] = (q.complete and "Complete · " or "In progress · ") .. UI.Plain(q.title) end
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = "|cffdbb266Keys and attunements|r"
    if not inst.keys or #inst.keys == 0 then lines[#lines + 1] = "None listed for this instance."
    else
        for _, key in ipairs(inst.keys) do
            local k = A.Readiness.Key(key)
            local state = k.have == true and ("Have it (" .. (k.where == "bank" and "bank" .. (k.stale and ", old reading" or "") or k.where == "quest" and "quest done" or "bags") .. ")")
                or k.have == false and "Missing" or (k.where == "bank-unknown" and "Not in bags; open your bank once to check" or "Unknown on this client")
            lines[#lines + 1] = UI.Plain(key.name) .. (key.optional and " (optional)" or "") .. " · " .. state
            lines[#lines + 1] = "    " .. UI.Plain(key.why) .. " · reference data"
        end
    end
    local rep = {}
    for _, r in ipairs(A.Content.REPUTATION) do
        for _, id in ipairs(r.instances) do
            if id == inst.id or id == inst.instance then
                local standing = A.Recommend.Standing(r.faction)
                rep[#rep + 1] = UI.Plain(r.name) .. " · " .. (standing and (A.Recommend.STANDING[standing] or "?") or "standing unknown")
                for _, reward in ipairs(r.rewards) do
                    rep[#rep + 1] = "    " .. (STANDING[reward.standing] or "?") .. ": " .. UI.Plain(reward.name) .. (standing and standing >= reward.standing and " (reached)" or "")
                end
            end
        end
    end
    if #rep > 0 then
        lines[#lines + 1] = ""
        lines[#lines + 1] = "|cffdbb266Reputation earned here|r"
        for _, l in ipairs(rep) do lines[#lines + 1] = l end
    end
    return table.concat(lines, "\n")
end

local function RenderJournal()
    local list = Instances()
    if not J.selected then J.selected = list[1] end
    J.list:SetData(list, "No instance matches.")
    local inst = J.selected
    J.header:SetShown(inst ~= nil); for _, t in pairs(J.tabs) do t:SetShown(inst ~= nil) end
    J.empty:SetShown(inst == nil); J.empty:SetText("Choose an instance.")
    if not inst then for _, p in pairs(J.panels) do p:Hide() end return end
    J.panels[J.tab]:Show()
    J.headArt:SetTexture(UI.Art(inst))
    UI.Set(J.name, inst.name)
    local bosses = #inst.bosses
    J.meta:SetText((KIND[inst.kind] or "") .. (inst.levels and (" · levels " .. inst.levels[1] .. "–" .. inst.levels[2]) or "") .. " · " .. (bosses > 0 and (bosses .. " bosses") or "boss list not in the reference yet"))
    J.prov:SetText(inst.provenance == "forever" and "Instance confirmed on Forever · bosses and drops: reference data" or "Reference data: not yet confirmed on Forever")
    local n = A.Loot.WishedCount(inst.id)
    J.wishStar:SetShown(n > 0); J.wish:SetText(n > 0 and (n .. " wishlist") or "")
    if J.tab == "bosses" then J.bosses:SetData(inst.bosses, "This instance's bosses are not in the reference yet. Kills you see are still recorded.")
    elseif J.tab == "loot" then J.loot:SetData(A.Loot.Search({ instance = inst.id }), "No drops in the reference yet. Items you see drop here are added as \"Seen\".")
    elseif J.tab == "quests" then J.questText:SetText(QuestsText(inst))
    else J.history:SetData(A.Runs.History({ instance = inst.id }, 100), "No runs here yet.") end
end

W.Register("journal", { label = "Journal", icon = TEX .. "dungeon-journal-broker",
    tip = "Dungeons and raids: bosses, drops, your quests and keys, and your runs there.",
    Build = BuildJournal, Render = RenderJournal,
    Shown = function(arg)
        if type(arg) == "number" then
            local inst = A.Content.Instance(arg)
            if inst then J.selected = inst; J.kind = "all"; for id, b in pairs(J.kinds) do b:Select(id == "all") end end
            local list = Instances()
            for i, e in ipairs(list) do if e == inst then J.list:ScrollTo(i) end end
        end
    end })

---------------------------------------------------------------------------
-- Loot Index
---------------------------------------------------------------------------
local X = { filters = {}, text = "" }
local QUALITIES = { 2, 3, 4, 5 }
local function FilterLabel(key, all)
    local f = X.filters
    if key == "source" then
        if f.instance then local inst = A.Content.Instance(f.instance); return inst and inst.name or "Instance" end
        if f.kind then return KIND[f.kind] end
        return all
    elseif key == "slot" then return f.slot or all
    elseif key == "quality" then return f.quality and A.Items.QUALITY_NAME[f.quality] or all end
end
local function SetFilter(key, value) X.filters[key] = value; X.list.offset = 0; W.Render({ filters = true }) end

local function BuildLoot(host)
    X.search = UI.Edit(host, 0, 0, 260, "Search items, bosses, places", function(v) X.text = v or ""; X.list.offset = 0; W.Render({}) end)
    X.source = UI.Dropdown(host, 268, 0, 190, function() return FilterLabel("source", "All sources") end, function()
        local e = { { text = "All sources", checked = not X.filters.instance and not X.filters.kind, action = function() X.filters.boss = nil; SetFilter("instance", nil); SetFilter("kind", nil) end },
            { text = "Kinds", header = true } }
        for _, k in ipairs({ "dungeon", "raid", "reputation", "key" }) do
            e[#e + 1] = { text = KIND[k], checked = X.filters.kind == k and not X.filters.instance, action = function() X.filters.instance, X.filters.boss = nil, nil; SetFilter("kind", k) end }
        end
        e[#e + 1] = { text = "Instances", header = true }
        for _, inst in ipairs(A.Content.All()) do
            e[#e + 1] = { text = inst.name, checked = X.filters.instance == inst.id, action = function() X.filters.kind, X.filters.boss = nil, nil; SetFilter("instance", inst.id) end }
        end
        return e
    end, "Source")
    X.slot = UI.Dropdown(host, 466, 0, 130, function() return FilterLabel("slot", "Any slot") end, function()
        local e = { { text = "Any slot", checked = not X.filters.slot, action = function() SetFilter("slot", nil) end } }
        for _, s in ipairs(A.Items.SLOTS) do e[#e + 1] = { text = s, checked = X.filters.slot == s, action = function() SetFilter("slot", s) end } end
        return e
    end, "Slot")
    X.quality = UI.Dropdown(host, 604, 0, 120, function() return FilterLabel("quality", "Any quality") end, function()
        local e = { { text = "Any quality", checked = not X.filters.quality, action = function() SetFilter("quality", nil) end } }
        for _, q in ipairs(QUALITIES) do e[#e + 1] = { text = A.Items.QUALITY_NAME[q], checked = X.filters.quality == q, action = function() SetFilter("quality", q) end } end
        return e
    end, "Quality")
    X.wished = UI.Segment(host, "Wishlist", 732, 0, 90, function() SetFilter("wished", not X.filters.wished or nil) end)
    UI.Tip(X.wished, "Wishlist only", "Show only starred items.")
    X.usable = UI.Segment(host, "Usable", 828, 0, 90, function() SetFilter("usable", not X.filters.usable and (select(2, UnitClass("player"))) or nil) end)
    UI.Tip(X.usable, "Usable by this character", "Hides armour your class cannot wear. Weapons and other items stay (shown as unknown when the rule is not certain).")
    -- Column heads
    local heads = { { "Item", 38 }, { "Type", 294 }, { "Source", 450 } }
    for _, h in ipairs(heads) do
        local t = UI.Text(host, 11, false, UI.GOLD); t:SetPoint("TOPLEFT", h[2], -36); t:SetText(h[1]:upper())
    end
    local info = UI.Text(host, 11, false, UI.GOLD); info:SetPoint("TOPRIGHT", -50, -36); info:SetJustifyH("RIGHT"); info:SetText("DATA")
    X.list = UI.List(host, 0, 52, W.CONTENT_W, W.CONTENT_H - 82, { rowHeight = 32,
        build = function(row) BuildLootRow(row, W.CONTENT_W, true) end,
        paint = function(row, d) PaintLootRow(row, d, true) end })
    X.count = UI.Text(host, 12, false, UI.MUTED); X.count:SetPoint("BOTTOMLEFT", 4, 6); X.count:SetSize(W.CONTENT_W - 300, 16)
    X.clear = UI.Button(host, "Clear filters", W.CONTENT_W - 120, W.CONTENT_H - 26, 116, 24, function()
        X.filters, X.text = {}, ""; X.search:SetText(""); X.search:ClearFocus(); W.Render({})
    end)
end

local function RenderLoot()
    local f = X.filters
    local filters = { text = X.text, instance = f.instance, boss = f.boss, kind = f.kind, slot = f.slot, quality = f.quality, usable = f.usable, wished = f.wished }
    local rows = A.Loot.Search(filters)
    local wished, loading = 0, 0
    for _, row in ipairs(rows) do
        if A.Loot.IsWished(row.item) then wished = wished + 1 end
        if row.info and row.info.state == "loading" then loading = loading + 1 end
    end
    local any = X.text ~= "" or next(f) ~= nil
    X.list:SetData(rows, any and "No items match these filters." or "The reference has no items yet.")
    X.source:Refresh(); X.slot:Refresh(); X.quality:Refresh()
    X.wished:Select(f.wished == true); X.usable:Select(f.usable ~= nil)
    local boss = f.boss and A.Content.Instance(f.instance)
    local bossName
    if boss then local i = tonumber(f.boss:match(":(%d+)$")); bossName = i and boss.bosses[i] and boss.bosses[i].name end
    X.count:SetText(#rows .. (#rows == 1 and " item" or " items") .. (bossName and (" from " .. UI.Plain(bossName)) or "") .. " · " .. wished .. " on your wishlist"
        .. (loading > 0 and (" · " .. loading .. " still loading from the server") or "") .. " · Reference drops are Classic facts until you see them on Forever")
    X.clear:SetShown(any)
end

W.Register("loot", { label = "Loot Index", icon = R.PATH .. [[media\loot\chest]],
    tip = "Every item the reference and your own runs know about, searchable, with one wishlist.",
    Build = BuildLoot, Render = RenderLoot,
    Shown = function(arg)
        if type(arg) == "table" then
            X.filters = { instance = arg.instance, boss = arg.boss, wished = arg.wished }
            X.text = ""; X.search:SetText("")
            X.list.offset = 0
        end
    end })
