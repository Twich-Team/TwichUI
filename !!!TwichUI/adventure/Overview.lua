-- Adventure Center: Overview, the personal dashboard. Who you are, where to go next and why (illustrated, each with its
-- reasons and actions), your current or last adventure, dungeon quests, readiness and wishlist. Every number is a count
-- of real records or a real check; a new character sees level- and faction-based suggestions and designed empty panels.
local R = TwichUI
local A = R.Adventure
local UI, W = A.UI, A.Window
local O = {}

local CARD_W, CARD_H = 236, 252
local COL_W = 319

-- A small static list of clickable lines inside a card body.
local function Lines(parent, count, height)
    local rows = {}
    for i = 1, count do
        local r = CreateFrame("Button", nil, parent); r:SetHeight(height); r:SetPoint("TOPLEFT", 0, -(i - 1) * (height + 2)); r:SetPoint("RIGHT")
        r.hover = A.UI and R.CraftLook.Sheet(r, "selection-hot", { layer = "BACKGROUND", sub = 2, corner = 8 }); r.hover:Hide()
        r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(height - 6, height - 6); r.icon:SetPoint("LEFT", 2, 0)
        r.name = UI.Text(r, 13); r.name:SetPoint("TOPLEFT", height + 2, -3); r.name:SetPoint("RIGHT", -70, 0)
        r.detail = UI.Text(r, 11, false, UI.MUTED); r.detail:SetPoint("BOTTOMLEFT", height + 2, 3); r.detail:SetPoint("RIGHT", -70, 0)
        r.right = UI.Text(r, 12, false, UI.MUTED); r.right:SetPoint("RIGHT", -6, 0); r.right:SetJustifyH("RIGHT"); r.right:SetWidth(84)
        r:SetScript("OnEnter", function(self) self.hover:Show() end)
        r:SetScript("OnLeave", function(self) self.hover:Hide() end)
        r:SetScript("OnClick", function(self) if self.go then self.go() end end)
        r:Hide()
        rows[i] = r
    end
    return rows
end

local function Build(host)
    local who = W.Who()
    -- Identity
    O.hello = UI.Text(host, 25, true); O.hello:SetPoint("TOPLEFT", 4, -2); O.hello:SetWidth(520)
    O.line = UI.Text(host, 13, false, UI.MUTED); O.line:SetPoint("TOPLEFT", 5, -34); O.line:SetWidth(560)
    O.stats = {}
    local labels = { { "wish", "Wishlist", "lootType" }, { "ready", "Readiness", "reminderShow" }, { "runs", "Runs", "diagTimeline" }, { "met", "Players met", "profiles" } }
    for i, s in ipairs(labels) do
        local b = CreateFrame("Button", nil, host); b:SetSize(108, 50); b:SetPoint("TOPRIGHT", -(4 - i) * 114, 0)
        R.CraftLook.PanelFace(b, "card")
        b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(24, 24); b.icon:SetPoint("LEFT", 8, 0); UI.Icon(b.icon, s[3], 24)
        b.value = UI.Text(b, 17, true); b.value:SetPoint("TOPLEFT", 38, -6); b.value:SetWidth(66)
        b.label = UI.Text(b, 11, false, UI.MUTED); b.label:SetPoint("BOTTOMLEFT", 38, 7); b.label:SetWidth(66); b.label:SetText(s[2])
        b:SetScript("OnClick", function() W.Open(({ wish = "loot", ready = "readiness", runs = "history", met = "players" })[s[1]], s[1] == "wish" and { wished = true, reset = true } or nil) end)
        O.stats[s[1]] = b
    end
    UI.Tip(O.stats.wish, "Wishlist", "Items you starred. Click to see them in the Loot Index.")
    UI.Tip(O.stats.ready, "Readiness", "How much of your active readiness profile is ready, from items the client can count. Unknown checks are not counted as ready.")
    UI.Tip(O.stats.runs, "Runs", "Dungeon and raid runs recorded on this account.")
    UI.Tip(O.stats.met, "Players met", "People in your private Player Journal.")
    -- Recommendations
    O.recTitle = UI.Text(host, 17, true); O.recTitle:SetPoint("TOPLEFT", 4, -66); O.recTitle:SetText("Recommended for you")
    O.recHint = UI.Text(host, 12, false, UI.MUTED); O.recHint:SetPoint("LEFT", O.recTitle, "RIGHT", 12, -1); O.recHint:SetWidth(600)
    O.recHint:SetText("From your level and faction, quests, wishlist and reputation. Hover a card to see why.")
    O.cards = {}
    for i = 1, 4 do
        local c = W.Card(host, CARD_W, CARD_H)
        c:SetPoint("TOPLEFT", (i - 1) * (CARD_W + 14), -92)
        O.cards[i] = c
    end
    O.recEmpty = UI.Empty(host, W.CONTENT_W, CARD_H, "explore"); O.recEmpty:SetPoint("TOPLEFT", 0, -92); O.recEmpty:Hide()
    -- Bottom row
    local y = -92 - CARD_H - 14
    local h = W.CONTENT_H + y - 2
    O.run = UI.Card(host, "Your adventure", "journeyChronicle", "Run History", function() W.Open("history") end)
    O.run:SetPoint("TOPLEFT", 0, y); O.run:SetSize(COL_W, h)
    O.runName = UI.Text(O.run.body, 15, true); O.runName:SetPoint("TOPLEFT", 0, -2); O.runName:SetPoint("RIGHT")
    O.runState = UI.Text(O.run.body, 12, false, UI.MUTED); O.runState:SetPoint("TOPLEFT", 0, -22); O.runState:SetPoint("RIGHT")
    O.runBar = UI.Progress(O.run.body, COL_W - 24, 8); O.runBar:SetPoint("TOPLEFT", 0, -42)
    O.runLine = UI.Text(O.run.body, 12, false, UI.IVORY, true); O.runLine:SetPoint("TOPLEFT", 0, -56); O.runLine:SetPoint("RIGHT"); O.runLine:SetHeight(34)
    UI.FillWidth(O.runLine, O.run.body)
    O.runLine:SetJustifyV("TOP")
    O.runSummary = UI.Button(O.run.body, "Summary", 0, 94, 90, 24, function() if O.lastRun and A.Tracker then A.Tracker.ShowSummary(O.lastRun) end end)
    O.runRate = UI.Button(O.run.body, "Review group", 96, 94, 110, 24, function() if O.lastRun then W.Open("players", { run = O.lastRun.id }) end end)
    O.runTracker = UI.Button(O.run.body, "Tracker", 212, 94, 82, 24, function() if A.Tracker then A.Tracker.Toggle() end end)
    O.recentTitle = UI.Text(O.run.body, 13, true, UI.GOLD); O.recentTitle:SetPoint("TOPLEFT", 0, -130); O.recentTitle:SetText("Earlier runs")
    O.recent = Lines(O.run.body, 3, 34)
    for i, r in ipairs(O.recent) do r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -150 - (i - 1) * 36); r:SetPoint("RIGHT") end
    O.runEmpty = UI.Empty(O.run.body, COL_W - 24, h - 50, "journeyChronicle"); O.runEmpty:SetPoint("TOPLEFT"); O.runEmpty:Hide()

    O.quests = UI.Card(host, "Dungeon quests", "guide", "Progression", function() W.Open("progression") end)
    O.quests:SetPoint("TOPLEFT", COL_W + 14, y); O.quests:SetSize(COL_W, h)
    O.questRows = Lines(O.quests.body, 6, 34)
    O.questEmpty = UI.Empty(O.quests.body, COL_W - 24, h - 50, "guide"); O.questEmpty:SetPoint("TOPLEFT"); O.questEmpty:Hide()

    local rx = (COL_W + 14) * 2
    local rw = W.CONTENT_W - rx
    O.ready = UI.Card(host, "Readiness", "reminderShow", "Open", function() W.Open("readiness") end)
    O.ready:SetPoint("TOPLEFT", rx, y); O.ready:SetSize(rw, 132)
    O.readyName = UI.Text(O.ready.body, 13, true); O.readyName:SetPoint("TOPLEFT", 0, -2); O.readyName:SetPoint("RIGHT", -60, 0)
    O.readyPct = UI.Text(O.ready.body, 17, true, UI.GOLD); O.readyPct:SetPoint("TOPRIGHT", 0, 0); O.readyPct:SetJustifyH("RIGHT")
    O.readyBar = UI.Progress(O.ready.body, rw - 24, 8); O.readyBar:SetPoint("TOPLEFT", 0, -26)
    O.readyLine = UI.Text(O.ready.body, 12, false, UI.MUTED, true); O.readyLine:SetPoint("TOPLEFT", 0, -40); O.readyLine:SetPoint("RIGHT"); O.readyLine:SetHeight(40)
    UI.FillWidth(O.readyLine, O.ready.body)
    O.readyLine:SetJustifyV("TOP")

    O.wish = UI.Card(host, "Wishlist", "lootType", "Loot Index", function() W.Open("loot", { wished = true, reset = true }) end)
    O.wish:SetPoint("TOPLEFT", rx, y - 146); O.wish:SetSize(rw, h - 146)
    O.wishRows = Lines(O.wish.body, 3, 34)
    O.wishEmpty = UI.Text(O.wish.body, 12, false, UI.MUTED, true); O.wishEmpty:SetPoint("TOPLEFT", 0, -2); O.wishEmpty:SetPoint("RIGHT"); O.wishEmpty:SetHeight(64)
    UI.FillWidth(O.wishEmpty, O.wish.body)
    O.wishEmpty:SetJustifyV("TOP")
end

local function RunState(run)
    return run.state == "active" and "In progress" or run.state == "complete" and "Complete" or run.state == "partial" and "Partial clear"
        or run.state == "abandoned" and "Left early" or "Ended"
end

local function Render()
    local who = W.Who()
    O.hello:SetText("Welcome, " .. UI.Plain(who.name))
    O.line:SetText(UI.Plain(table.concat({ who.level and ("Level " .. who.level) or "", who.race or "", who.className or "" }, " "):gsub("^%s+", ""))
        .. (who.side and (" · " .. who.side) or ""))
    -- Stats: counts of real records.
    local db = A.Store.DB()
    local wished, met = 0, 0
    for _ in pairs(db.wishlist) do wished = wished + 1 end
    for _ in pairs(db.players) do met = met + 1 end
    O.stats.wish.value:SetText(tostring(wished))
    O.stats.runs.value:SetText(tostring(#db.runs))
    O.stats.met.value:SetText(tostring(met))
    local _, profile, suggested = A.Readiness.Current()
    local e = profile and A.Readiness.Evaluate(profile)
    O.stats.ready.value:SetText(e and e.percent and (e.percent .. "%") or "—")
    -- Recommendations
    local top = A.Recommend.Top(4)
    for i, c in ipairs(O.cards) do c:SetEntry(top[i]) end
    O.recEmpty:SetShown(#top == 0)
    if #top == 0 then
        O.recEmpty:Set("Nothing suits your level right now", "Suggestions need a reason you can check: your level, a quest in your log, a wishlist item or a reputation reward. Browse the Adventure Journal to plan ahead.",
            "Open the Adventure Journal", function() W.Open("journal") end, "explore")
    end
    -- Your adventure
    local run = A.Runs.Current() or A.Runs.History(nil, 1)[1]
    O.lastRun = run
    local hasRun = run ~= nil
    for _, w in ipairs({ O.runName, O.runState, O.runBar, O.runLine, O.runSummary, O.runRate, O.runTracker }) do w:SetShown(hasRun) end
    O.runEmpty:SetShown(not hasRun)
    if run then
        local killed, required, _, extra = A.Runs.Progress(run)
        UI.Set(O.runName, run.name)
        O.runState:SetText(RunState(run) .. (run.state == "active" and "" or (" · " .. UI.Ago(run.ended or run.last))))
        O.runBar:SetValue(required > 0 and killed / required or 0)
        local parts = { required > 0 and (killed .. " of " .. required .. " bosses") or "Boss list unknown" }
        if extra > 0 then parts[1] = parts[1] .. " (+" .. extra .. ")" end
        parts[#parts + 1] = UI.Duration(A.Runs.Elapsed(run))
        parts[#parts + 1] = UI.Money(run.gold) .. " looted"
        parts[#parts + 1] = run.deaths .. (run.deaths == 1 and " death" or " deaths")
        local left = A.Runs.WishRemaining(run)
        if left > 0 then parts[#parts + 1] = left .. " wishlist drops still possible" end
        O.runLine:SetText(table.concat(parts, " · "))
        O.runRate:SetShown(#run.party > 0); O.runTracker:SetShown(run.state == "active")
    else
        O.runEmpty:Set("No runs yet", "Enter a party dungeon or raid and the tracker starts by itself: bosses, time, gold, deaths and loot.", "Find a group",
            function() W.Open("groupFinder") end, "journeyChronicle")
    end
    local recent = hasRun and A.Runs.History(nil, 4) or {}
    local n = 0
    for _, r in ipairs(recent) do
        if r ~= run and n < #O.recent then
            n = n + 1
            local row = O.recent[n]
            row.icon:SetTexture(UI.Art(A.Runs.Content(r), 32)); UI.Set(row.name, r.name)
            local k, req = A.Runs.Progress(r)
            row.detail:SetText(RunState(r) .. (req > 0 and (" · " .. k .. "/" .. req) or ""))
            row.right:SetText(UI.Ago(r.last or r.started))
            row.go = function() W.Open("history", { run = r.id }) end
            row:Show()
        end
    end
    for i = n + 1, #O.recent do O.recent[i]:Hide() end
    O.recentTitle:SetShown(n > 0)
    -- Dungeon quests: quests in your log under a dungeon's header first, then reference quests for your level and side.
    local rows = {}
    local log = A.Recommend.Quests()
    for _, inst in ipairs(A.Content.All()) do
        local q = log[A.Content.Normalize(inst.name)]
        if q then
            for _, title in ipairs(q.titles) do rows[#rows + 1] = { title = title, inst = inst, state = "In your log" } end
        end
    end
    local level, side = who.level, who.side
    for _, e in ipairs(A.Content.Quests()) do
        local q, inst = e.quest, e.instance
        local fits = level and q.level and q.level >= level - 3 and q.level <= level + 5 and (not q.min or q.min <= level)
        local sideOK = not q.side or not side or q.side == side or q.side == "Both"
        if fits and sideOK then
            local dup = false
            for _, r in ipairs(rows) do if A.Content.Normalize(r.title) == A.Content.Normalize(q.name) then dup = true end end
            if not dup then rows[#rows + 1] = { title = q.name, inst = inst, state = "Reference", level = q.level, quest = q } end
        end
    end
    for i, row in ipairs(O.questRows) do
        local d = rows[i]
        row:SetShown(d ~= nil)
        if d then
            row.icon:SetTexture(UI.Art(d.inst, 32)); UI.Set(row.name, d.title)
            row.detail:SetText(UI.Plain(d.inst.name) .. (d.level and (" · level " .. d.level) or ""))
            row.right:SetText(d.state == "In your log" and "In your log" or "Not started")
            row.right:SetTextColor(unpack(d.state == "In your log" and UI.GREEN or UI.MUTED))
            row.go = function() W.Open("journal", { instance = d.inst.id, tab = "quests" }) end
        end
    end
    O.questEmpty:SetShown(#rows == 0)
    if #rows == 0 then
        O.questEmpty:Set("No dungeon quests found", level and "None in your quest log, and none in the reference for your level and side yet." or "Your level is not known yet.",
            "Browse dungeons", function() W.Open("journal") end, "guide")
    end
    -- Readiness
    if profile then
        UI.Set(O.readyName, profile.name)
        O.readyPct:SetText(e.percent and (e.percent .. "%") or "—")
        O.readyBar:SetValue(e.percent and e.percent / 100 or 0, e.percent and e.percent >= 100 and UI.GREEN or UI.GOLD)
        local parts = {}
        if #e.withdraw > 0 then parts[#parts + 1] = #e.withdraw .. " to take from the bank" end
        if #e.shop > 0 then parts[#parts + 1] = #e.shop .. " to buy or make" end
        if (e.unknown or 0) > 0 then parts[#parts + 1] = e.unknown .. " not checked yet" end
        O.readyLine:SetText(#parts > 0 and table.concat(parts, " · ") or "Everything on this profile is ready.")
    else
        O.readyName:SetText("Suggested profile")
        O.readyPct:SetText("—"); O.readyBar:SetValue(0)
        O.readyLine:SetText("Open Readiness to check potions, bandages, food and reagents for your level and class.")
    end
    -- Wishlist
    local by, list = A.Loot.WishedByInstance(), {}
    for id, t in pairs(by) do list[#list + 1] = { inst = A.Content.Instance(id), n = t.count } end
    table.sort(list, function(a, b) if a.n ~= b.n then return a.n > b.n end return (a.inst and a.inst.name or "") < (b.inst and b.inst.name or "") end)
    for i, row in ipairs(O.wishRows) do
        local d = list[i]
        row:SetShown(d ~= nil and d.inst ~= nil)
        if d and d.inst then
            row.icon:SetTexture(UI.Art(d.inst, 32)); UI.Set(row.name, d.inst.name)
            row.detail:SetText(d.n == 1 and "1 wished item drops here" or d.n .. " wished items drop here")
            row.right:SetText("")
            row.go = function() W.Open("loot", { instance = d.inst.id, wished = true, reset = true }) end
        end
    end
    O.wishEmpty:SetShown(#list == 0)
    O.wishEmpty:SetText(wished > 0 and "Your starred items have no known source yet." or "Star items in the Loot Index or an instance's Loot tab. Suggestions and Group Finder badges then point you to where they drop.")
end

W.Register("overview", { label = "Overview", icon = "home",
    tip = "Your dashboard: where to go next and why, your current or last run, dungeon quests, readiness and wishlist.",
    Build = Build, Render = Render })
