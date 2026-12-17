-- Adventure Center: Run History. Every run this account recorded, searchable and filtered by instance, character,
-- content type and how it ended, with the chosen run's detail: bosses, time, gold you looted, deaths, loot, quests and
-- the group (class-coloured, with your private ratings). Opens the run summary, the Player Journal review and the
-- instance's journal page. Figures are what the tracker recorded; gaps are stated, not guessed.
local R = TwichUI
local A = R.Adventure
local UI, W = A.UI, A.Window
local H = { f = {} }
A.History = H
local LIST_W, TOP_Y = 392, 113
local ENCOUNTER_ROW_HEIGHT = 42

local STATE = { active = "In progress", paused = "Paused", complete = "Complete", partial = "Partial clear", abandoned = "Left early" }
local function RunState(run)
    if run.completedAt then return "complete" end
    if run.state == "active" and (not A.Runs.inside or A.Runs.Current() ~= run) then return "paused" end
    return run.state
end
local function StateText(run)
    return run.state == "active" and run.completedAt and "Clear recorded" or STATE[RunState(run)] or "Ended"
end
local function CharName(key) return (key or ""):match("^(.-) %- ") or key or "?" end

local function CancelDelete()
    H.deleteRun = nil
    if H.confirm then H.confirm:Hide() end
end

local function AskDelete(run)
    if not A.Runs.CanDelete(run) or A.Runs.ByID(run.id) ~= run then return end
    UI.CloseMenu()
    H.deleteRun = run
    local started = run.started and date("%d %b %Y, %H:%M", run.started) or "Start time unavailable"
    UI.Set(H.confirmName, (run.name or "Dungeon run") .. "\n" .. started .. " · " .. CharName(run.char) ..
        "\n" .. UI.Duration(A.Runs.Elapsed(run)))
    H.confirm:Show()
end

local function RunActions(anchor, run)
    H.actionMenu = UI.Menu(anchor, "Run actions", {
        { text = "Delete run", disabled = not A.Runs.CanDelete(run), action = function() AskDelete(run) end },
    }, 164)
end

local function Filtered()
    local f, out = H.f, {}
    local text = (f.text or ""):lower()
    for _, run in ipairs(A.Runs.History(nil, nil)) do
        local inst = A.Runs.Content(run)
        local ok = (not f.instance or (inst and inst.id == f.instance)) and (not f.char or run.char == f.char)
            and (not f.kind or (run.kind or (inst and inst.kind)) == f.kind) and (not f.state or RunState(run) == f.state)
        if ok and text ~= "" then
            local hay = (run.name or "") .. " " .. CharName(run.char)
            for _, m in ipairs(run.party) do hay = hay .. " " .. (m.name or m.key) end
            ok = hay:lower():find(text, 1, true) ~= nil
        end
        if ok then out[#out + 1] = run end
    end
    return out
end

local TABS = { { "summary", "Summary" }, { "loot", "Loot" }, { "party", "Party" }, { "quests", "Quests" } }

local function StateColor(state)
    return state == "complete" and UI.GREEN or state == "partial" and UI.AMBER or state == "active" and UI.GOLD or UI.MUTED
end

local function ChooseTab(tab)
    H.tab = tab
    H.Paint()
end

local function ClearFilters()
    H.f = {}; H.search:SetText(""); H.list.offset = 0; H.Refresh()
end

local function BossRecords(run, inst)
    local out = {}
    for _, boss in ipairs(inst and inst.bosses or {}) do
        out[#out + 1] = { name = boss.name, boss = boss, kill = A.Runs.BossKill(run, boss), inst = inst, started = run.started }
    end
    local seen = {}
    for key, kill in pairs(run.kills) do
        if not A.Content.BossByKey(inst, key) then
            seen[#seen + 1] = { name = kill.name or "Encounter", kill = kill, inst = inst, started = run.started }
        end
    end
    table.sort(seen, function(a, b) return (a.kill.t or 0) < (b.kill.t or 0) end)
    for _, encounter in ipairs(seen) do out[#out + 1] = encounter end
    return out
end

local function BuildDetails(host)
    local x, w = LIST_W + 14, W.CONTENT_W - LIST_W - 14
    local d = CreateFrame("Frame", nil, host); d:SetPoint("TOPLEFT", x, -TOP_Y); d:SetSize(w, W.CONTENT_H - TOP_Y); H.detail = d
    local hero = UI.Panel(d, "chestnut"); hero:SetPoint("TOPLEFT"); hero:SetSize(w, 130)
    H.heroArt = UI.Banner(hero); H.heroArt:SetPoint("TOPLEFT", 4, -4); H.heroArt:SetPoint("BOTTOMRIGHT", -4, 4)
    local shade = R.Look.Solid(hero, "ARTWORK", { .085, .047, .03 }, .65)
    shade:SetDrawLayer("ARTWORK", 2); shade:SetAllPoints(H.heroArt)
    H.title = UI.Text(hero, 25, true); H.title:SetDrawLayer("OVERLAY", 3); H.title:SetPoint("TOPLEFT", 16, -15); H.title:SetWidth(w - 32)
    H.outcome = UI.Text(hero, 14); H.outcome:SetDrawLayer("OVERLAY", 3); H.outcome:SetPoint("TOPLEFT", 17, -48)
    H.meta = UI.Text(hero, 13, false, UI.IVORY); H.meta:SetDrawLayer("OVERLAY", 3); H.meta:SetPoint("TOPLEFT", 17, -71)
    H.bossCount = UI.Text(hero, 12); H.bossCount:SetDrawLayer("OVERLAY", 3); H.bossCount:SetPoint("BOTTOMRIGHT", -15, 25)
    H.bar = UI.Progress(hero, w - 32, 8); H.bar:SetPoint("BOTTOMLEFT", 16, 15)
    H.stats = {}
    local statW = (w - 24) / 4
    for i, spec in ipairs({ { "Time", "history" }, { "Gold looted", "money" }, { "Your deaths", "targetArt" }, { "Experience", "progression" } }) do
        local cell = UI.Panel(d, "walnut"); cell:SetPoint("TOPLEFT", (i - 1) * (statW + 8), -140); cell:SetSize(statW, 54)
        local icon = cell:CreateTexture(nil, "ARTWORK"); icon:SetSize(23, 23); icon:SetPoint("LEFT", 8, 0); UI.Icon(icon, spec[2], 23)
        local value = UI.Text(cell, 18, true); value:SetPoint("TOPLEFT", 37, -7); value:SetWidth(statW - 42)
        local text = UI.Text(cell, 12, false, UI.MUTED); text:SetPoint("BOTTOMLEFT", 38, 7); text:SetText(spec[1])
        H.stats[i] = value
        if i == 4 then
            cell:EnableMouse(true)
            UI.Tip(cell, "Experience", function() return H.run and not H.run.xpKnown and "Experience was not recorded for this run." end)
        end
    end

    H.tabs, H.panes = {}, {}
    local tabY = 203
    for i, data in ipairs(TABS) do
        local id = data[1]
        H.tabs[id] = UI.Segment(d, data[2], (i - 1) * 108, tabY, 102, function() ChooseTab(id) end)
        local pane = CreateFrame("Frame", nil, d); pane:SetPoint("TOPLEFT", 0, -239); pane:SetSize(w, 277)
        H.panes[id] = pane
    end
    H.tab = "summary"

    local summary = H.panes.summary
    local encounterW = math.floor((w - 12) * .54)
    local lootW = w - encounterW - 12
    H.encounters = UI.Card(summary, "Encounter progress", "journal"); H.encounters:SetPoint("TOPLEFT"); H.encounters:SetSize(encounterW, 300)
    local encounterTextWidth = encounterW - 24 - 14 - 43 - 12
    H.bosses = UI.List(H.encounters.body, 0, 0, encounterW - 24, 205, { rowHeight = ENCOUNTER_ROW_HEIGHT,
        build = function(row)
            row.portrait = row:CreateTexture(nil, "ARTWORK"); row.portrait:SetSize(26, 26); row.portrait:SetPoint("LEFT", 5, 0)
            row.state = row:CreateTexture(nil, "OVERLAY"); row.state:SetSize(13, 13); row.state:SetPoint("BOTTOMRIGHT", row.portrait, "BOTTOMRIGHT", 4, -2)
            row.name = UI.Text(row, 14, true); row.name:SetPoint("TOPLEFT", 43, -5); row.name:SetWidth(encounterTextWidth)
            row.detail = UI.Text(row, 12, false, UI.MUTED); row.detail:SetPoint("BOTTOMLEFT", 43, 5); row.detail:SetWidth(encounterTextWidth)
            UI.Tip(row, function(self) return self.data and self.data.name end, function(self)
                local entry = self.data
                if entry and entry.kill and entry.kill.t then return "Defeated at " .. UI.Duration(entry.kill.t - entry.started) end
                return self.detail:GetText()
            end)
        end,
        paint = function(row, entry)
            UI.EncounterPortrait(row.portrait, entry.boss, entry.inst)
            row.portrait:SetDesaturated(not entry.kill)
            row.state:SetTexture(entry.kill and UI.DONE or nil)
            UI.Set(row.name, entry.name)
            row.detail:SetText(entry.kill and (entry.kill.t and UI.Duration(entry.kill.t - entry.started) or "Defeated")
                or entry.boss and (entry.boss.optional or entry.boss.rare) and "Optional" or "Unrecorded")
            row.detail:SetTextColor(unpack(entry.kill and UI.GREEN or UI.MUTED))
        end })

    H.lootStrip = UI.Card(summary, "Loot highlights", "loot")
    H.lootStrip:SetPoint("TOPLEFT", encounterW + 12, 0); H.lootStrip:SetSize(lootW, 143)
    H.icons = {}
    for i = 1, math.min(5, math.floor((lootW - 24) / 45)) do
        local icon = UI.ItemIcon(H.lootStrip.body, 39); icon:SetPoint("TOPLEFT", (i - 1) * 45, 0); H.icons[i] = icon
    end
    H.highlight = UI.Text(H.lootStrip.body, 13, false, UI.MUTED); H.highlight:SetPoint("TOPLEFT", 0, -47)
    H.lootAction = UI.Button(H.lootStrip.body, "View recorded loot", 0, 72, lootW - 24, 26, function() ChooseTab("loot") end)
    local review = UI.Card(summary, "Party review", "players", nil, nil, true)
    review:SetPoint("TOPLEFT", encounterW + 12, -155); review:SetSize(lootW, 100)
    H.partyCount = UI.Text(review.body, 13, false, UI.MUTED); H.partyCount:SetPoint("TOPLEFT")
    H.reviewAction = UI.Button(review.body, "Review group", 0, 23, lootW - 24, 29, function()
        if H.run then W.Open("players", { run = H.run.id }) end
    end, "confirmation")

    local lootPane = UI.Card(H.panes.loot, "Recorded drops", "loot"); lootPane:SetPoint("TOPLEFT"); lootPane:SetSize(w, 279)
    H.loot = UI.List(lootPane.body, 0, 0, w - 24, 238, { rowHeight = 39,
        build = function(row)
            row.icon = UI.ItemIcon(row, 29); row.icon:SetPoint("LEFT", 5, 0)
            row.name = UI.Text(row, 14, true); row.name:SetPoint("TOPLEFT", 43, -4); row.name:SetWidth(w - 193)
            row.owner = UI.Text(row, 12, false, UI.MUTED); row.owner:SetPoint("BOTTOMLEFT", 43, 4); row.owner:SetWidth(w - 193)
            row.wish = UI.Star(row, 18); row.wish:SetPoint("RIGHT", -9, 0)
            row.wish:SetScript("OnClick", function()
                if row.data then A.Loot.SetWished(row.data.item, not A.Loot.IsWished(row.data.item)) end
            end)
        end,
        paint = function(row, entry)
            local name, color = UI.ItemName(entry.item)
            row.icon:SetItem(entry.item, entry.count); UI.Set(row.name, name); row.name:SetTextColor(unpack(color))
            UI.Set(row.owner, entry.self and "Received by you" or entry.who and ("Received by " .. entry.who) or "Recipient unavailable")
            row.wish:Paint(A.Loot.IsWished(entry.item))
        end })

    local partyPane = UI.Card(H.panes.party, "Recorded party", "profiles", "Review group", function() W.Open("players", { run = H.run.id }) end)
    partyPane:SetPoint("TOPLEFT"); partyPane:SetSize(w, 279); H.partyPane = partyPane
    H.party = UI.List(partyPane.body, 0, 0, w - 24, 238, { rowHeight = 39,
        build = function(row)
            row.badge = row:CreateTexture(nil, "ARTWORK"); row.badge:SetSize(28, 28); row.badge:SetPoint("LEFT", 5, 0)
            row.name = UI.Text(row, 14, true); row.name:SetPoint("LEFT", 43, 0); row.name:SetWidth(w - 242)
            row.rating = UI.Text(row, 12, false, UI.MUTED); row.rating:SetPoint("RIGHT", -12, 0); row.rating:SetJustifyH("RIGHT"); row.rating:SetWidth(172)
        end,
        paint = function(row, member)
            row.badge:SetTexture(UI.ClassBadge(member.class, true) or UI.Art("players", 32))
            UI.Set(row.name, (member.name or member.key) .. (member.late and " · joined late" or ""))
            row.name:SetTextColor(unpack(UI.ClassColor(member.class)))
            local found = A.Players.Lookup(member.key, member.guid)
            row.rating:SetText(found and found.rating and ("Your rating " .. found.rating .. "/5") or "Unrated")
        end,
        click = function(member) W.Open("players", { run = H.run.id, key = member.key }) end })

    H.questPane = UI.Card(H.panes.quests, "Quest progress", "quests"); H.questPane:SetPoint("TOPLEFT"); H.questPane:SetSize(w, 279)
    H.quests = UI.List(H.questPane.body, 0, 0, w - 24, 238, { rowHeight = 39,
        build = function(row)
            row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(18, 18); row.icon:SetPoint("LEFT", 8, 0)
            row.name = UI.Text(row, 14, true); row.name:SetPoint("LEFT", 36, 0); row.name:SetWidth(w - 207)
            row.state = UI.Text(row, 12, false, UI.MUTED); row.state:SetPoint("RIGHT", -9, 0); row.state:SetJustifyH("RIGHT"); row.state:SetWidth(157)
        end,
        paint = function(row, quest)
            row.icon:SetTexture(quest.complete and UI.DONE or UI.TODO)
            UI.Set(row.name, quest.title)
            row.state:SetText(quest.turnedIn and "Turned in" or quest.was and "Complete before entry" or quest.complete and "Completed this run" or "In progress")
            row.state:SetTextColor(unpack(quest.complete and UI.GREEN or UI.MUTED))
        end,
        click = function()
            local inst = A.Runs.Content(H.run)
            if inst then W.Open("journal", { instance = inst.id, tab = "quests" }) end
        end })

    H.summary = UI.Button(d, "Run summary", 0, W.CONTENT_H - TOP_Y - 32, 124, 27,
        function() if H.run and A.Tracker then A.Tracker.ShowSummary(H.run) end end, "confirmation")
    H.journal = UI.Button(d, "Adventure Journal", 132, W.CONTENT_H - TOP_Y - 32, 145, 27, function()
        local inst = H.run and A.Runs.Content(H.run)
        if inst then W.Open("journal", { instance = inst.id, tab = "history" }) end
    end)
    H.actions = UI.Button(d, "Run actions", nil, nil, 98, 27, function(button)
        RunActions(button, H.run)
    end)
    H.actions:SetPoint("BOTTOMRIGHT", 0, 5)
    UI.Tip(H.actions, "Run actions", function()
        return not A.Runs.CanDelete(H.run) and "Leave the instance before deleting this run." or "Manage the selected run."
    end)

    local parent = W.Frame()
    local confirm = CreateFrame("Frame", nil, parent)
    confirm:SetAllPoints(parent); confirm:SetFrameStrata("FULLSCREEN_DIALOG"); confirm:SetFrameLevel(100)
    confirm:EnableMouse(true)
    local shade = R.Look.Solid(confirm, "BACKGROUND", { 0, 0, 0 }, .62); shade:SetAllPoints()
    H.confirm = confirm
    local panel = UI.Panel(confirm, "chestnut")
    panel:SetSize(350, 149); panel:SetPoint("CENTER")
    local heading = UI.Text(panel, 19, true, UI.GOLD); heading:SetPoint("TOPLEFT", 14, -13)
    heading:SetText("Delete this recorded run?")
    H.confirmName = UI.Text(panel, 14, false, UI.IVORY, true)
    H.confirmName:SetPoint("TOPLEFT", 14, -41); H.confirmName:SetSize(322, 58); H.confirmName:SetJustifyV("TOP")
    H.cancelDelete = UI.Button(panel, "Cancel", 14, 104, 120, 29, CancelDelete)
    H.delete = UI.Button(panel, "Delete run", 214, 104, 122, 29, function()
        local run = H.deleteRun
        CancelDelete()
        if run and run == H.run and A.Runs.ByID(run.id) == run and A.Runs.Delete(run.id) then H.Refresh() end
    end, "danger")
    confirm:Hide()
    confirm:SetScript("OnHide", function() H.deleteRun = nil end)
    d:HookScript("OnHide", CancelDelete)
end

local function Build(host)
    local title = UI.Text(host, 27, true); title:SetPoint("TOPLEFT", 4, -4); title:SetText("Run History")
    local heading = UI.Text(host, 13, false, UI.MUTED); heading:SetPoint("LEFT", title, "RIGHT", 18, 0)
    heading:SetText("Your recorded dungeon and raid runs")

    H.search = UI.Edit(host, 0, 45, 230, "Search run history", function(t) H.f.text = t; H.Refresh() end)
    H.dInst = UI.Dropdown(host, 238, 45, 200, function() local i = H.f.instance and A.Content.Instance(H.f.instance); return i and i.name or "All instances" end, function()
        local e = { { text = "All instances", checked = not H.f.instance, action = function() H.f.instance = nil; H.Refresh() end } }
        local seen = {}
        for _, run in ipairs(A.Runs.History(nil, nil)) do
            local inst = A.Runs.Content(run)
            if inst and not seen[inst.id] then
                seen[inst.id] = true
                e[#e + 1] = { text = inst.name, checked = H.f.instance == inst.id, action = function() H.f.instance = inst.id; H.Refresh() end }
            end
        end
        return e
    end, "Instance")
    H.dChar = UI.Dropdown(host, 446, 45, 170, function() return H.f.char and CharName(H.f.char) or "All characters" end, function()
        local e = { { text = "All characters", checked = not H.f.char, action = function() H.f.char = nil; H.Refresh() end } }
        local seen = {}
        for _, run in ipairs(A.Runs.History(nil, nil)) do
            if run.char and not seen[run.char] then
                seen[run.char] = true
                e[#e + 1] = { text = CharName(run.char), checked = H.f.char == run.char, action = function() H.f.char = run.char; H.Refresh() end }
            end
        end
        return e
    end, "Character")
    H.dKind = UI.Dropdown(host, 624, 45, 130, function() return H.f.kind == "raid" and "Raids" or H.f.kind == "dungeon" and "Dungeons" or "All content" end, function()
        return { { text = "All content", checked = not H.f.kind, action = function() H.f.kind = nil; H.Refresh() end },
            { text = "Dungeons", checked = H.f.kind == "dungeon", action = function() H.f.kind = "dungeon"; H.Refresh() end },
            { text = "Raids", checked = H.f.kind == "raid", action = function() H.f.kind = "raid"; H.Refresh() end } }
    end, "Content")
    H.dState = UI.Dropdown(host, 762, 45, 144, function() return H.f.state and STATE[H.f.state] or "Any outcome" end, function()
        local e = { { text = "Any outcome", checked = not H.f.state, action = function() H.f.state = nil; H.Refresh() end } }
        for _, k in ipairs({ "complete", "partial", "abandoned", "active", "paused" }) do
            e[#e + 1] = { text = STATE[k], checked = H.f.state == k, action = function() H.f.state = k; H.Refresh() end }
        end
        return e
    end, "Outcome")
    H.clear = UI.Button(host, "Clear", 914, 45, 70, 26, ClearFilters)
    H.chips = UI.ChipRow(host, function(key)
        if key == "text" then H.search:SetText("") end
        H.f[key] = nil; H.Refresh()
    end)
    H.chips:SetPoint("TOPLEFT", 0, -80)

    H.records = UI.Card(host, "Recorded runs", "diagTimeline"); H.records:SetPoint("TOPLEFT", 0, -TOP_Y); H.records:SetSize(LIST_W, 300)
    H.list = UI.List(H.records.body, 0, 0, LIST_W - 24, W.CONTENT_H - TOP_Y - 50, { rowHeight = 62,
        build = function(row)
            row.art = UI.Banner(row); row.art:SetSize(62, 46); row.art:SetPoint("LEFT", 4, 0)
            row.name = UI.Text(row, 15, true); row.name:SetPoint("TOPLEFT", 76, -7); row.name:SetWidth(194)
            row.detail = UI.Text(row, 12); row.detail:SetPoint("TOPLEFT", 76, -27); row.detail:SetWidth(194)
            row.when = UI.Text(row, 12, false, UI.MUTED); row.when:SetPoint("BOTTOMLEFT", 76, 5); row.when:SetWidth(260)
            row.elapsed = UI.Text(row, 14, true, UI.GOLD); row.elapsed:SetPoint("TOPRIGHT", -8, -8); row.elapsed:SetJustifyH("RIGHT"); row.elapsed:SetWidth(72)
            row.gold = UI.Text(row, 12, false, UI.MUTED); row.gold:SetPoint("TOPRIGHT", -8, -29); row.gold:SetJustifyH("RIGHT"); row.gold:SetWidth(74)
            UI.Tip(row, function(self) return self.data and self.data.name end, function(self)
                return self.data and ("Recorded by " .. CharName(self.data.char) .. " on " .. UI.Date(self.data.started))
            end)
        end,
        paint = function(row, run)
            row.art:SetInstance(A.Runs.Content(run)); UI.Set(row.name, run.name)
            local k, req = A.Runs.Progress(run)
            row.detail:SetText(StateText(run) .. (req > 0 and (" · " .. k .. "/" .. req .. " bosses") or ""))
            row.detail:SetTextColor(unpack(StateColor(RunState(run))))
            UI.Set(row.when, UI.Date(run.started) .. " · " .. CharName(run.char))
            row.elapsed:SetText(UI.Duration(A.Runs.Elapsed(run))); row.gold:SetText(UI.Money(run.gold))
        end,
        selected = function(run) return run == H.run end,
        click = function(run, button, row)
            if H.confirm:IsShown() then return end
            if H.run ~= run then H.run, H.tab = run, "summary" end
            H.list:Paint(); H.Paint()
            if button == "RightButton" then RunActions(row, run) end
        end })

    BuildDetails(host)
    H.emptyCard = UI.Panel(host, "walnut"); H.emptyCard:SetPoint("TOPLEFT", 0, -TOP_Y); H.emptyCard:SetSize(W.CONTENT_W, 288)
    H.emptyArt = UI.Banner(H.emptyCard); H.emptyArt:SetPoint("TOPLEFT", W.CONTENT_W * .56, -4); H.emptyArt:SetPoint("BOTTOMRIGHT", -4, 4)
    H.empty = UI.Empty(H.emptyCard, W.CONTENT_W * .57, 260, "diagTimeline"); H.empty:SetPoint("TOPLEFT", 4, -9)
end

function H.Paint()
    local run = H.run
    if H.deleteRun and (H.deleteRun ~= run or not A.Runs.CanDelete(run)) then CancelDelete() end
    H.detail:SetShown(run ~= nil)
    if not run then return end
    local inst = A.Runs.Content(run)
    local k, req, _, extra = A.Runs.Progress(run)
    UI.Set(H.title, run.name or "Run")
    H.heroArt:SetInstance(inst)
    H.outcome:SetText(StateText(run)); H.outcome:SetTextColor(unpack(StateColor(RunState(run))))
    UI.Set(H.meta, UI.Date(run.started) .. " · " .. CharName(run.char))
    H.bar:SetValue(req > 0 and k / req or 0, StateColor(RunState(run)))
    H.bossCount:SetText(req > 0 and (k .. " of " .. req .. " required bosses" .. (extra > 0 and (" · +" .. extra .. " other") or ""))
        or extra > 0 and (extra .. " recorded encounters") or "Boss list unavailable")
    H.stats[1]:SetText(UI.Duration(A.Runs.Elapsed(run)))
    H.stats[2]:SetText(UI.Money(run.gold))
    H.stats[3]:SetText(tostring(run.deaths))
    H.stats[4]:SetText(run.xpKnown and tostring(run.xp) or "—")
    H.tabs.loot:SetText("Loot (" .. #run.loot .. ")")
    H.tabs.party:SetText("Party (" .. #run.party .. ")")
    H.tabs.quests:SetText(run.quests and ("Quests (" .. (run.quests.total or 0) .. ")") or "Quests")
    for id, tab in pairs(H.tabs) do
        tab:Select(id == H.tab); H.panes[id]:SetShown(id == H.tab)
    end
    if H.tab == "summary" then
        local bosses = BossRecords(run, inst)
        local count = math.min(#bosses, #H.bosses.rows)
        H.bosses:SetVisibleRows(math.max(1, count))
        local listHeight = H.bosses:GetHeight()
        H.encounters:SetHeight(listHeight + 50)
        H.bosses:SetData(bosses, "No encounters recorded.")
        local loot = {}
        for _, entry in ipairs(run.loot) do if entry.self or A.Loot.IsWished(entry.item) then loot[#loot + 1] = entry end end
        if #loot == 0 then loot = run.loot end
        for i, icon in ipairs(H.icons) do
            local entry = loot[i]
            icon:SetShown(entry ~= nil)
            if entry then icon:SetItem(entry.item, entry.count) end
        end
        H.highlight:SetText(#loot == 0 and "No item drops recorded." or (#run.loot .. (#run.loot == 1 and " recorded drop" or " recorded drops")))
        H.lootAction:SetEnabled(#loot > 0)
        H.partyCount:SetText(#run.party == 0 and "No group members recorded." or (#run.party .. (#run.party == 1 and " recorded member" or " recorded members")))
        H.reviewAction:SetEnabled(#run.party > 0)
    elseif H.tab == "loot" then H.loot:SetData(run.loot, "No item drops recorded.")
    elseif H.tab == "party" then
        H.party:SetData(run.party, "No group members were recorded.")
        H.partyPane.action:SetEnabled(#run.party > 0)
    elseif H.tab == "quests" then
        H.quests:SetData(run.quests and run.quests.list or {}, run.quests and "No instance quests were in the log on entry." or "Quest progress was unavailable.")
    end
    H.journal:SetShown(inst ~= nil)
end

function H.Refresh()
    if not H.list then return end
    for _, d in ipairs({ H.dInst, H.dChar, H.dKind, H.dState }) do d:Refresh() end
    local chips = {}
    if H.f.text and H.f.text ~= "" then chips[#chips + 1] = { "text", "Search: " .. H.f.text } end
    if H.f.instance then local i = A.Content.Instance(H.f.instance); chips[#chips + 1] = { "instance", i and i.name or "Instance" } end
    if H.f.char then chips[#chips + 1] = { "char", CharName(H.f.char) } end
    if H.f.kind then chips[#chips + 1] = { "kind", H.f.kind == "raid" and "Raids" or "Dungeons" } end
    if H.f.state then chips[#chips + 1] = { "state", STATE[H.f.state] } end
    H.chips:Set(chips); H.clear:SetEnabled(#chips > 0)
    local runs = Filtered()
    local total = #A.Store.DB().runs
    H.records:SetShown(#runs > 0); H.emptyCard:SetShown(#runs == 0)
    if #runs == 0 then
        H.run = nil
        H.emptyArt:SetInstance(nil)
        H.emptyArt:SetTexture(UI.Scene("camp"))
        if total == 0 and #chips == 0 then
            H.empty:Set("Make your first record", "The tracker records time, boss progress, loot and your party when you enter a dungeon or raid. Your runs appear here.",
                "Find a group", function() W.Open("groupFinder") end)
        elseif #chips > 0 then
            H.empty:Set("No matching runs", "Try a different search or clear the filters to see your adventure history.", "Clear filters", ClearFilters)
        else
            H.empty:Set("No runs recorded yet", "Browse an adventure to see where to begin.", "Adventure Journal", function() W.Open("journal") end)
        end
        local art = UI.Art("history", 64)
        if art then H.empty.icon:SetTexture(art) end
        H.Paint()
        return
    end
    local selected
    if H.run then for _, run in ipairs(runs) do if run == H.run then selected = run; break end end end
    if not selected then H.tab = "summary" end
    H.run = selected or runs[1]
    H.records:SetTitle(#runs .. (#runs == 1 and " recorded run" or " recorded runs"))
    local visible = math.min(#runs, H.list.visible)
    H.records:SetHeight(52 + visible * 62); H.list:SetHeight(4 + visible * 62)
    H.list:SetData(runs)
    if H.scrollToRun then
        for i, run in ipairs(runs) do if run.id == H.scrollToRun then H.list:ScrollTo(i); break end end
        H.scrollToRun = nil
    end
    H.Paint()
end

W.Register("history", { label = "Run History", icon = "diagTimeline",
    tip = "Search your runs and see the encounters, loot and group recorded along the way.",
    Build = Build,
    Shown = function(arg)
        if type(arg) ~= "table" or not (arg.run or arg.instance) then return end
        H.f = { instance = arg.instance }
        H.search:SetText("")
        H.list.offset = 0
        H.run = arg.run and A.Runs.ByID(arg.run) or nil
        H.scrollToRun = arg.run
        H.tab = "summary"
    end,
    Render = function() H.Refresh() end })
