-- Adventure Center: Progression and Reputation. Progression gathers your goals in one place: level and what opens up
-- next, wishlist targets and whether you have them, dungeon quests, keys and attunements, and the content you have
-- completed. Reputation lists the factions earned through dungeons and raids, your standing as the client reports it,
-- how to raise it and the rewards it unlocks (searchable, with wishlist stars). Unknowns are written as unknown.
local R = TwichUI
local A = R.Adventure
local UI, W = A.UI, A.Window
local Plain = A.Ids.Plain

local function Row(parent, height)
    local r = CreateFrame("Button", nil, parent); r:SetHeight(height)
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(height - 8, height - 8); r.icon:SetPoint("LEFT", 2, 0)
    r.name = UI.Text(r, 13); r.name:SetPoint("TOPLEFT", height + 2, -3); r.name:SetPoint("RIGHT", -100, 0)
    r.detail = UI.Text(r, 11, false, UI.MUTED); r.detail:SetPoint("BOTTOMLEFT", height + 2, 3); r.detail:SetPoint("RIGHT", -100, 0)
    r.right = UI.Text(r, 12, true); r.right:SetPoint("RIGHT", -4, 0); r.right:SetJustifyH("RIGHT"); r.right:SetWidth(96)
    r.hover = R.CraftLook.Sheet(r, "selection-hot", { layer = "BACKGROUND", sub = 2, corner = 8 }); r.hover:Hide()
    r:SetScript("OnEnter", function(self) self.hover:Show() end)
    r:SetScript("OnLeave", function(self) self.hover:Hide() end)
    r:SetScript("OnClick", function(self) if self.go then self.go() end end)
    return r
end
local function CardList(card, width, height, rowH, paint, click)
    return UI.List(card.body, 0, 0, width, height, { rowHeight = rowH,
        build = function(row)
            row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(rowH - 8, rowH - 8); row.icon:SetPoint("LEFT", 4, 0)
            row.name = UI.Text(row, 13); row.name:SetPoint("TOPLEFT", rowH + 4, -4); row.name:SetPoint("RIGHT", -104, 0)
            row.detail = UI.Text(row, 11, false, UI.MUTED); row.detail:SetPoint("BOTTOMLEFT", rowH + 4, 4); row.detail:SetPoint("RIGHT", -104, 0)
            row.right = UI.Text(row, 12, true); row.right:SetPoint("RIGHT", -6, 0); row.right:SetJustifyH("RIGHT"); row.right:SetWidth(100)
        end,
        paint = paint, click = click })
end

---------------------------------------------------------------------------
-- Progression
---------------------------------------------------------------------------
local PG = {}
local function BuildProgression(host)
    local w3 = math.floor((W.CONTENT_W - 28) / 3)
    local topH = 232
    PG.level = UI.Card(host, "Level", "diagOperations"); PG.level:SetPoint("TOPLEFT"); PG.level:SetSize(w3, topH)
    PG.lvl = UI.Text(PG.level.body, 25, true); PG.lvl:SetPoint("TOPLEFT")
    PG.xp = UI.Progress(PG.level.body, w3 - 24, 10); PG.xp:SetPoint("TOPLEFT", 0, -40)
    PG.xpText = UI.Text(PG.level.body, 12, false, UI.MUTED, true); PG.xpText:SetPoint("TOPLEFT", 0, -56); PG.xpText:SetPoint("RIGHT"); PG.xpText:SetHeight(110)
    UI.FillWidth(PG.xpText, PG.level.body)
    PG.xpText:SetJustifyV("TOP")
    PG.next = UI.Card(host, "Coming up", "explore"); PG.next:SetPoint("TOPLEFT", w3 + 14, 0); PG.next:SetSize(w3, topH)
    PG.nextRows = {}
    for i = 1, 5 do local r = Row(PG.next.body, 34); r:SetPoint("TOPLEFT", 0, -(i - 1) * 35); r:SetPoint("RIGHT"); PG.nextRows[i] = r end
    PG.done = UI.Card(host, "Completed", "journeyChronicle", "Run History", function() W.Open("history") end)
    PG.done:SetPoint("TOPLEFT", (w3 + 14) * 2, 0); PG.done:SetSize(W.CONTENT_W - (w3 + 14) * 2, topH)
    PG.doneLine = UI.Text(PG.done.body, 13, false, UI.IVORY, true); PG.doneLine:SetPoint("TOPLEFT"); PG.doneLine:SetPoint("RIGHT"); PG.doneLine:SetHeight(36)
    UI.FillWidth(PG.doneLine, PG.done.body)
    PG.doneBar = UI.Progress(PG.done.body, w3 - 24, 8); PG.doneBar:SetPoint("TOPLEFT", 0, -40)
    PG.doneList = UI.Text(PG.done.body, 12, false, UI.MUTED, true); PG.doneList:SetPoint("TOPLEFT", 0, -56); PG.doneList:SetPoint("RIGHT"); PG.doneList:SetHeight(120)
    UI.FillWidth(PG.doneList, PG.done.body)
    PG.doneList:SetJustifyV("TOP")
    local y, h = -(topH + 14), W.CONTENT_H - topH - 14
    PG.wish = UI.Card(host, "Wishlist goals", "lootType", "Loot Index", function() W.Open("loot", { wished = true, reset = true }) end)
    PG.wish:SetPoint("TOPLEFT", 0, y); PG.wish:SetSize(w3, h)
    PG.wishList = CardList(PG.wish, w3 - 24, h - 50, 36, function(row, d)
        local info = A.Items.Get(d.item)
        row.icon:SetTexture(info and info.icon or [[Interface\Icons\INV_Misc_QuestionMark]]); row.icon:SetTexCoord(.07, .93, .07, .93)
        local name, color = UI.ItemName(d.item, d.expected); row.name:SetText(UI.Plain(name)); row.name:SetTextColor(unpack(color))
        row.detail:SetText(d.where)
        row.right:SetText(d.owned == nil and "Unknown" or d.owned and "Have it" or "Wanted")
        row.right:SetTextColor(unpack(d.owned and UI.GREEN or UI.MUTED))
    end, function(d) if d.instance then W.Open("journal", { instance = d.instance, tab = "loot" }) else W.Open("loot", { text = d.expected, reset = true }) end end)
    PG.quests = UI.Card(host, "Dungeon quests", "guide"); PG.quests:SetPoint("TOPLEFT", w3 + 14, y); PG.quests:SetSize(w3, h)
    PG.questList = CardList(PG.quests, w3 - 24, h - 50, 36, function(row, d)
        row.icon:SetTexture(UI.Art(d.inst, 32)); row.icon:SetTexCoord(0, 1, 0, 1)
        UI.Set(row.name, d.title); row.detail:SetText(UI.Plain(d.inst.name) .. (d.level and (" · level " .. d.level) or ""))
        row.right:SetText(d.state); row.right:SetTextColor(unpack(d.color))
    end, function(d) W.Open("journal", { instance = d.inst.id, tab = "quests" }) end)
    PG.keys = UI.Card(host, "Keys and attunements", "markers"); PG.keys:SetPoint("TOPLEFT", (w3 + 14) * 2, y); PG.keys:SetSize(W.CONTENT_W - (w3 + 14) * 2, h)
    PG.keyList = CardList(PG.keys, W.CONTENT_W - (w3 + 14) * 2 - 24, h - 50, 40, function(row, d)
        row.icon:SetTexture(UI.Art(d.inst, 32)); row.icon:SetTexCoord(0, 1, 0, 1)
        UI.Set(row.name, d.key.name .. (d.key.optional and " (optional)" or "")); UI.Set(row.detail, d.inst.name .. " · " .. (d.key.why or ""))
        row.right:SetText(d.state); row.right:SetTextColor(unpack(d.color))
    end, function(d) W.Open("journal", { instance = d.inst.id, tab = "prep" }) end)
end

local function RenderProgression()
    local level = A.Recommend.Level()
    PG.lvl:SetText(level and ("Level " .. level) or "Level unknown")
    local xp, max = Plain(UnitXP and UnitXP("player")), Plain(UnitXPMax and UnitXPMax("player"))
    if type(xp) == "number" and type(max) == "number" and max > 0 and level and level < 60 then
        PG.xp:SetValue(xp / max); PG.xp:Show()
        PG.xpText:SetText(("%d / %d experience (%d%%) to level %d."):format(xp, max, math.floor(xp / max * 100), level + 1)
            .. "\nDungeon quests and your first clear of an instance give the most experience per hour in a group.")
    else
        PG.xp:SetShown(level == 60); PG.xp:SetValue(1, UI.GREEN)
        PG.xpText:SetText(level == 60 and "Maximum level. Raids, reputation and your wishlist are your goals now." or "Experience is not available on this client.")
    end
    -- Coming up: instances that open up soon, or the next ones above your range.
    local soon = {}
    for _, inst in ipairs(A.Content.All()) do
        if level and inst.levels and inst.levels[1] > level - 1 and inst.levels[1] <= level + 8 then soon[#soon + 1] = inst end
    end
    table.sort(soon, function(a, b) return a.levels[1] < b.levels[1] end)
    for i, r in ipairs(PG.nextRows) do
        local inst = soon[i]
        r:SetShown(inst ~= nil)
        if inst then
            r.icon:SetTexture(UI.Art(inst, 32)); UI.Set(r.name, inst.name); r.detail:SetText(W.LevelText(inst))
            r.right:SetText(inst.levels[1] <= level and "Now" or ("At " .. inst.levels[1])); r.right:SetTextColor(unpack(inst.levels[1] <= level and UI.GREEN or UI.MUTED))
            r.go = function() W.Open("journal", { instance = inst.id }) end
        end
    end
    -- Completed
    local done, names = {}, {}
    for _, run in ipairs(A.Runs.History(nil, nil)) do
        local inst = A.Runs.Content(run)
        if inst and run.state == "complete" and not done[inst.id] then done[inst.id] = true; names[#names + 1] = inst.name end
    end
    local nDone = #names
    PG.doneLine:SetText(nDone .. (nDone == 1 and " instance" or " instances") .. " fully cleared on this account")
    local total = #A.Content.All()
    PG.doneBar:SetValue(total > 0 and nDone / total or 0, UI.GREEN)
    table.sort(names)
    PG.doneList:SetText(nDone > 0 and UI.Plain(table.concat(names, " · ")) or "A run counts as cleared when the tracker saw every required boss defeated. Partial runs are in Run History.")
    -- Wishlist goals
    local wish = {}
    for id in pairs(A.Store.DB().wishlist) do
        local entry = A.Content.Item(id)
        local src = entry and entry.sources[1]
        local inst = src and src.instance and A.Content.Instance(src.instance)
        local n = A.Items.Count(id, true)
        wish[#wish + 1] = { item = id, expected = entry and entry.name, instance = inst and inst.id,
            where = src and A.LootRow.SourceText({ kind = src.kind, instance = src.instance, bossName = src.bossName, factionName = src.factionName,
                standing = src.standing, quest = src.quest }) or "Source not in the reference", owned = n == nil and nil or n > 0 }
    end
    table.sort(wish, function(a, b) return (a.expected or "") < (b.expected or "") end)
    PG.wishList:SetData(wish, "No wishlist goals. Star items in the Loot Index and they appear here, with where they drop and whether you have them.")
    -- Quests
    local rows = {}
    local log = A.Recommend.Quests()
    local side = A.Recommend.Side()
    for _, inst in ipairs(A.Content.All()) do
        local q = log[A.Content.Normalize(inst.name)]
        if q then for _, t in ipairs(q.titles) do rows[#rows + 1] = { title = t, inst = inst, state = "In your log", color = UI.GOLD } end end
    end
    for _, e in ipairs(A.Content.Quests()) do
        local q = e.quest
        if level and q.level and q.level >= level - 4 and q.level <= level + 6 and (not q.side or not side or q.side == side or q.side == "Both") then
            local dup
            for _, r in ipairs(rows) do if A.Content.Normalize(r.title) == A.Content.Normalize(q.name) then dup = true end end
            if not dup then rows[#rows + 1] = { title = q.name, inst = e.instance, level = q.level, state = "Not started", color = UI.MUTED } end
        end
    end
    PG.questList:SetData(rows, "No dungeon quests in your log or in the reference for your level and side.")
    -- Keys
    local keys = {}
    for _, inst in ipairs(A.Content.All()) do
        for _, key in ipairs(inst.keys or {}) do
            local k = A.Readiness.Key(key)
            keys[#keys + 1] = { inst = inst, key = key, state = k.have == true and "Have it" or k.have == false and "Not yet" or "Unknown",
                color = k.have == true and UI.GREEN or k.have == false and UI.MUTED or UI.AMBER }
        end
    end
    PG.keyList:SetData(keys, "No keys or attunements in the reference.")
end

W.Register("progression", { label = "Progression", icon = "diagOperations",
    tip = "Your goals in one place: level and what opens up next, wishlist targets, dungeon quests, keys and attunements, completed content.",
    Build = BuildProgression, Render = RenderProgression })

---------------------------------------------------------------------------
-- Reputation
---------------------------------------------------------------------------
local RP = { text = "" }
local STANDING = { [1] = "Hated", [2] = "Hostile", [3] = "Unfriendly", [4] = "Neutral", [5] = "Friendly", [6] = "Honored", [7] = "Revered", [8] = "Exalted" }
local function FactionData(id)
    local fn = C_Reputation and C_Reputation.GetFactionDataByID
    if type(fn) ~= "function" then return nil end
    local ok, d = pcall(fn, id)
    d = ok and Plain(d) or nil
    if type(d) ~= "table" then return nil end
    local reaction = Plain(d.reaction)
    if type(reaction) ~= "number" then return nil end
    local lo, hi, cur = Plain(d.currentReactionThreshold), Plain(d.nextReactionThreshold), Plain(d.currentStanding)
    return { reaction = reaction, lo = type(lo) == "number" and lo or nil, hi = type(hi) == "number" and hi or nil, cur = type(cur) == "number" and cur or nil }
end
local function Factions()
    local out, text = {}, RP.text:lower()
    for _, rep in ipairs(A.Content.Reputation()) do
        local ok = text == "" or rep.name:lower():find(text, 1, true)
        if not ok then for _, r in ipairs(rep.rewards) do if (r.name or ""):lower():find(text, 1, true) then ok = true end end end
        if ok then out[#out + 1] = rep end
    end
    return out
end

local function BuildReputation(host)
    local LW = 330
    RP.search = UI.Edit(host, 0, 0, LW, "Search factions and rewards", function(t) RP.text = t or ""; RP.Refresh() end)
    RP.list = UI.List(host, 0, 36, LW, W.CONTENT_H - 36, { rowHeight = 56,
        build = function(row)
            row.name = UI.Text(row, 14); row.name:SetPoint("TOPLEFT", 10, -7); row.name:SetPoint("RIGHT", -90, 0)
            row.standing = UI.Text(row, 12, true, UI.GOLD); row.standing:SetPoint("TOPRIGHT", -10, -8); row.standing:SetJustifyH("RIGHT"); row.standing:SetWidth(90)
            row.bar = UI.Progress(row, LW - 34, 6); row.bar:SetPoint("TOPLEFT", 10, -30)
            row.detail = UI.Text(row, 11, false, UI.MUTED); row.detail:SetPoint("TOPLEFT", 10, -40); row.detail:SetPoint("RIGHT", -10, 0)
        end,
        paint = function(row, rep)
            UI.Set(row.name, rep.name)
            local d = FactionData(rep.faction)
            row.standing:SetText(d and STANDING[d.reaction] or "Unknown"); row.standing:SetTextColor(unpack(d and UI.GOLD or UI.MUTED))
            if d and d.lo and d.hi and d.cur and d.hi > d.lo then row.bar:SetValue((d.cur - d.lo) / (d.hi - d.lo)) else row.bar:SetValue(0) end
            row.detail:SetText(#rep.rewards .. (#rep.rewards == 1 and " reward" or " rewards") .. " in the reference")
        end,
        selected = function(rep) return rep == RP.rep end,
        click = function(rep) RP.rep = rep; RP.list:Paint(); RP.Paint() end })
    local x, w = LW + 14, W.CONTENT_W - LW - 14
    RP.card = UI.Card(host, "", "markers"); RP.card:SetPoint("TOPLEFT", x, 0); RP.card:SetSize(w, W.CONTENT_H)
    local b = RP.card.body
    RP.standing = UI.Text(b, 13, true, UI.GOLD); RP.standing:SetPoint("TOPLEFT"); RP.standing:SetPoint("RIGHT")
    RP.bar = UI.Progress(b, w - 24, 8); RP.bar:SetPoint("TOPLEFT", 0, -22)
    RP.summary = UI.Text(b, 13, false, UI.IVORY, true); RP.summary:SetPoint("TOPLEFT", 0, -38); RP.summary:SetPoint("RIGHT"); RP.summary:SetHeight(48); RP.summary:SetJustifyV("TOP")
    UI.FillWidth(RP.summary, b)
    RP.howTitle = UI.Text(b, 13, true, UI.GOLD); RP.howTitle:SetPoint("TOPLEFT", 0, -92); RP.howTitle:SetText("How to earn it")
    RP.how = UI.Text(b, 12, false, UI.IVORY, true); RP.how:SetPoint("TOPLEFT", 0, -110); RP.how:SetPoint("RIGHT"); RP.how:SetHeight(70); RP.how:SetJustifyV("TOP")
    UI.FillWidth(RP.how, b)
    RP.instTitle = UI.Text(b, 13, true, UI.GOLD); RP.instTitle:SetPoint("TOPLEFT", 0, -186); RP.instTitle:SetText("Where")
    RP.inst = {}
    for i = 1, 4 do
        local btn = UI.Button(b, "", 0, 0, 150, 24, function(self) if self.inst then W.Open("journal", { instance = self.inst.id }) end end)
        btn:ClearAllPoints(); btn:SetPoint("TOPLEFT", (i - 1) * 156, -206); RP.inst[i] = btn
    end
    RP.instNone = UI.Text(b, 12, false, UI.MUTED); RP.instNone:SetPoint("TOPLEFT", 0, -210)
    RP.rewTitle = UI.Text(b, 13, true, UI.GOLD); RP.rewTitle:SetPoint("TOPLEFT", 0, -242); RP.rewTitle:SetText("Rewards")
    RP.rewards = UI.List(b, 0, 262, w - 24, W.CONTENT_H - 262 - 56, { rowHeight = 36,
        build = function(row)
            row.icon = UI.ItemIcon(row, 28); row.icon:SetPoint("LEFT", 4, 0)
            row.name = UI.Text(row, 13); row.name:SetPoint("TOPLEFT", 40, -3); row.name:SetPoint("RIGHT", -170, 0)
            row.why = UI.Text(row, 11, false, UI.MUTED); row.why:SetPoint("BOTTOMLEFT", 40, 3); row.why:SetPoint("RIGHT", -170, 0)
            row.need = UI.Text(row, 12, true); row.need:SetPoint("RIGHT", -34, 0); row.need:SetJustifyH("RIGHT"); row.need:SetWidth(130)
            row.star = UI.Star(row, 18); row.star:SetPoint("RIGHT", -8, 0)
        end,
        paint = function(row, r)
            row.icon:SetItem(r.item, nil, r.name)
            local name, color = UI.ItemName(r.item, r.name); row.name:SetText(UI.Plain(name)); row.name:SetTextColor(unpack(color))
            UI.Set(row.why, (r.kind and (r.kind .. " · ") or "") .. (r.why or ""))
            local d = FactionData(RP.rep.faction)
            local reached = d and d.reaction >= r.standing
            row.need:SetText((STANDING[r.standing] or "?") .. (d and (reached and " · reached" or "") or " · unknown"))
            row.need:SetTextColor(unpack(reached and UI.GREEN or UI.MUTED))
            row.star.item = r.item; row.star:Paint(A.Loot.IsWished(r.item))
        end })
end
function RP.Paint()
    local rep = RP.rep
    RP.card:SetShown(rep ~= nil)
    if not rep then return end
    RP.card:SetTitle(rep.name)
    local d = FactionData(rep.faction)
    if d then
        RP.standing:SetText(STANDING[d.reaction] .. (d.cur and d.lo and d.hi and d.hi > d.lo and (" · " .. (d.cur - d.lo) .. " / " .. (d.hi - d.lo)) or ""))
        RP.bar:SetValue(d.lo and d.hi and d.cur and d.hi > d.lo and (d.cur - d.lo) / (d.hi - d.lo) or 0)
    else
        RP.standing:SetText("Standing unknown: you have not met this faction yet, or the client does not report it."); RP.bar:SetValue(0)
    end
    UI.Set(RP.summary, rep.summary or "No description in the reference yet.")
    local how = {}
    for _, h in ipairs(rep.how or {}) do how[#how + 1] = "• " .. h end
    UI.Set(RP.how, #how > 0 and table.concat(how, "\n") or "Not in the reference yet.")
    local n = 0
    for _, id in ipairs(rep.instances or {}) do
        local inst = A.Content.Instance(id)
        if inst and n < #RP.inst then n = n + 1; RP.inst[n].inst = inst; RP.inst[n]:SetText(inst.name); RP.inst[n]:Show() end
    end
    for i = n + 1, #RP.inst do RP.inst[i]:Hide() end
    RP.instNone:SetShown(n == 0); RP.instNone:SetText("Earned outside dungeons and raids, or not in the reference.")
    local rewards = {}
    local text = RP.text:lower()
    for _, r in ipairs(rep.rewards) do
        if text == "" or rep.name:lower():find(text, 1, true) or (r.name or ""):lower():find(text, 1, true) then rewards[#rewards + 1] = r end
    end
    table.sort(rewards, function(a, b) return a.standing < b.standing end)
    RP.rewards:SetData(rewards, "No rewards for this faction in the reference yet. This does not mean it has none: only rewards with confirmed item IDs are listed.")
end
function RP.Refresh()
    if not RP.list then return end
    local list = Factions()
    RP.list:SetData(list, "No faction or reward matches.")
    local keep = false
    for _, r in ipairs(list) do if r == RP.rep then keep = true end end
    if not keep then RP.rep = list[1] end
    RP.Paint()
end

W.Register("reputation", { label = "Reputation", icon = "markers",
    tip = "Factions earned through dungeons and raids: your standing, how to raise it and the rewards it unlocks.",
    Build = BuildReputation, Render = function() RP.Refresh() end })
