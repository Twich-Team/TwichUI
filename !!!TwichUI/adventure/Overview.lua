-- Adventure Center landing page. The itinerary, preparation and recent activity use live character and account state.
local R = TwichUI
local A = R.Adventure
local UI, W, Rc = A.UI, A.Window, A.Recommend
local O = {}
local GAP, SIDE = 14, 240
local MAIN = W.CONTENT_W - SIDE - GAP
local HALF = math.floor((MAIN - GAP) / 2)

local function Pin(frame, x, y, w, h)
    frame:SetPoint("TOPLEFT", x, -y)
    frame:SetSize(w, h)
    return frame
end

local function Label(parent, x, y, w, h, size, serif, color, wordWrap)
    return Pin(UI.Text(parent, size, serif, color, wordWrap), x, y, w, h)
end

local function Rows(parent, count, width, height)
    local rows = {}
    for i = 1, count do
        local row = Pin(CreateFrame("Button", nil, parent), 0, (i - 1) * (height + 2), width, height)
        row.hover = R.CraftLook.Sheet(row, "selection-hot", { layer = "BACKGROUND", sub = 2, corner = 8 })
        row.hover:Hide()
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(height - 4, height - 4); row.icon:SetPoint("LEFT", 2, 0)
        row.name = Label(row, height + 5, 1, width - height - 13, 20, 14)
        row.detail = Label(row, height + 5, 20, width - height - 112, 14, 12, false, UI.MUTED)
        row.status = Label(row, width - 103, 20, 98, 14, 12, false, UI.MUTED)
        row.status:SetJustifyH("RIGHT")
        row:SetScript("OnEnter", function(self) self.hover:Show() end)
        row:SetScript("OnLeave", function(self) self.hover:Hide() end)
        row:SetScript("OnClick", function(self) if self.go then self.go() end end)
        UI.Tip(row, function(self) return self.fullName end, function(self) return self.tip end)
        rows[i] = row
    end
    return rows
end

local function Shortcut(parent, x, width, name, detail, emblem, go)
    local b = Pin(CreateFrame("Button", nil, parent), x, 408, width, 81)
    R.CraftLook.PanelFace(b, "chestnut")
    b.hover = R.CraftLook.Sheet(b, "hover-rim", { layer = "OVERLAY", sub = 2, corner = 8 }); b.hover:Hide()
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 9, -5); icon:SetSize(42, 42); UI.Icon(icon, emblem, 42)
    local title = Label(b, 55, 4, width - 63, 42, 17, true, nil, true)
    UI.Set(title, name)
    UI.Set(Label(b, 12, 49, width - 24, 30, 12, false, UI.MUTED, true), detail)
    b:SetScript("OnEnter", function(self) self.hover:Show() end)
    b:SetScript("OnLeave", function(self) self.hover:Hide() end)
    b:SetScript("OnClick", go)
end

local function OpenQuest()
    local d = O.questEntries and O.questEntries[1]
    local entry = O.next
    local inst = d and d.instance or entry and entry.instance
    if inst then W.Open("journal", { instance = inst.id, tab = "quests", questID = d and d.id, quest = d and d.title })
    else W.Open("progression") end
end

local function OpenGroups()
    local entry = O.next
    if entry and not entry.upcoming then W.FindGroups(entry.instance)
    else W.Open("groupFinder") end
end

local function OpenMap()
    W.Open("journal", { instance = O.next and O.next.instance.id, tab = "map" })
end

local function OpenTankAssist()
    for _, tile in ipairs(O.cards) do
        local inst = tile.entry and tile.entry.instance
        if inst and inst.kind == "dungeon" and A.Routing.ShowPopout(inst) then W.Hide(); return end
    end
    W.Open("journal", { tab = "map", tankAssist = true })
end

local function OpenWish()
    W.Open("loot", { wished = true, reset = true })
end

local function Build(host)
    local hero = Pin(UI.Panel(host, "walnut"), 0, 0, MAIN, 144)
    O.illustration = UI.Banner(hero)
    O.illustration:SetPoint("TOPLEFT", 3, -3); O.illustration:SetSize(MAIN - 6, 138)
    local shade = R.Look.Solid(hero, "ARTWORK", { .10, .06, .04 }, 1)
    shade:SetDrawLayer("ARTWORK", 2); shade:SetAllPoints(O.illustration)
    R.Look.Fade(shade, { .09, .052, .034 }, .94, .04, "HORIZONTAL")
    local crest = Pin(UI.Panel(hero, "espresso"), 12, 10, 122, 122)
    O.portrait = crest:CreateTexture(nil, "ARTWORK")
    O.portrait:SetPoint("TOPLEFT", 5, -5); O.portrait:SetPoint("BOTTOMRIGHT", -5, 5)
    O.portraitBadge = crest:CreateTexture(nil, "OVERLAY"); O.portraitBadge:SetSize(32, 32); O.portraitBadge:SetPoint("BOTTOMRIGHT", 5, -5)
    O.hello = Label(hero, 146, 20, MAIN - 169, 46, 32, true)
    O.line = Label(hero, 148, 70, MAIN - 169, 23, 16, false)
    O.sideLine = Label(hero, 149, 98, MAIN - 169, 19, 13, false, UI.GOLD)

    local rec = Pin(UI.Card(host, "Your next adventure", "overview", "Browse Journal", function() W.Open("journal") end),
        0, 156, MAIN, 240)
    O.cards = {}
    for i = 1, 3 do O.cards[i] = W.Card(rec.body, 220, 187) end
    O.recEmpty = UI.Empty(rec.body, MAIN - 24, 162, "overview"); O.recEmpty:SetPoint("TOPLEFT")
    O.recEmpty:Set("Choose an adventure", "Explore dungeons and raids by level in the Adventure Journal.",
        "Browse Journal", function() W.Open("journal") end)

    local tileWidth = math.floor((MAIN - 3 * GAP) / 4)
    Shortcut(host, 0, tileWidth, "Dungeon quests", "See what you can pick up.", "quests", OpenQuest)
    Shortcut(host, tileWidth + GAP, tileWidth, "Preparation", "Check your gear and supplies.", "readiness", function() W.Open("readiness") end)
    Shortcut(host, (tileWidth + GAP) * 2, tileWidth, "Gear upgrades", "Find equipment worth a trip.", "loot",
        function() W.Open("loot", { mode = "upgrades", reset = true }) end)
    Shortcut(host, (tileWidth + GAP) * 3, MAIN - (tileWidth + GAP) * 3, "Find a group", "Look for adventurers.", "groupFinder", OpenGroups)

    local bottomHeight = W.CONTENT_H - 501
    O.activity = Pin(UI.Card(host, "Recent activity", "history", "Run History", function() W.Open("history") end), 0, 501, HALF, bottomHeight)
    O.quests = Pin(UI.Card(host, "Dungeon quests", "quests", "Quest Planner", OpenQuest),
        HALF + GAP, 501, MAIN - HALF - GAP, bottomHeight)
    O.runRows = Rows(O.activity.body, 3, HALF - 24, 43)
    O.questRows = Rows(O.quests.body, 4, MAIN - HALF - GAP - 24, 35)
    O.runReview = UI.Button(O.activity.body, "Review party", 0, 125, 117, 23, function()
        if O.lastRun then W.Open("players", { run = O.lastRun.id }) end
    end)
    O.runOpen = UI.Button(O.activity.body, "Run summary", 124, 125, 117, 23, function()
        if not O.lastRun or not A.Tracker then return end
        if O.lastRun.state == "active" then A.Tracker.Toggle()
        else A.Tracker.ShowSummary(O.lastRun) end
    end)
    O.runDetail = Label(O.activity.body, 4, 51, HALF - 34, 39, 13, false, UI.MUTED, true)
    O.runDetail:SetJustifyV("TOP")
    O.runProgress = UI.Progress(O.activity.body, HALF - 28, 8); O.runProgress:SetPoint("TOPLEFT", 2, -99)
    O.noRun = Pin(CreateFrame("Frame", nil, O.activity.body), 0, 0, HALF - 24, bottomHeight - 51)
    local camp = UI.Banner(O.noRun)
    camp:SetPoint("TOPLEFT"); camp:SetSize(HALF - 24, 108)
    camp:SetPainting(UI.Scene("camp"), 2, .50, .68)
    local runShade = R.Look.Solid(O.noRun, "ARTWORK", { .06, .04, .03 }, 1)
    runShade:SetDrawLayer("ARTWORK", 2); runShade:SetAllPoints(camp)
    R.Look.Fade(runShade, { .08, .05, .03 }, .14, .95, "VERTICAL")
    UI.Set(Label(O.noRun, 11, 33, HALF - 45, 25, 18, true), "Your first run awaits")
    UI.Set(Label(O.noRun, 11, 58, HALF - 45, 46, 13, false, UI.IVORY, true),
        "Enter a party dungeon or raid to record bosses, loot and your group automatically.")
    UI.Button(O.noRun, "Find a group", 0, 111, 128, 26, OpenGroups, "confirmation")
    O.noQuests = Label(O.quests.body, 5, 14, MAIN - HALF - GAP - 36, 52, 14, false, UI.MUTED, true)
    O.noQuests:SetText("No nearby quests in the journal or your quest log.")
    O.browseQuests = UI.Button(O.quests.body, "Browse quests", 5, 72, 133, 26, OpenQuest)

    local right = MAIN + GAP
    local glance = Pin(UI.Card(host, "At a glance", "progression"), right, 0, SIDE, 149)
    O.stats = {}
    local stats = {
        { "level", "Level", "progression" },
        { "clear", "Instances cleared", "history" },
        { "wish", "Wishlist items", "wishlist" },
        { "players", "Players met", "players" },
    }
    for i, spec in ipairs(stats) do
        local y = (i - 1) * 24
        local icon = glance.body:CreateTexture(nil, "ARTWORK"); icon:SetSize(19, 19); icon:SetPoint("TOPLEFT", 0, -y)
        UI.Icon(icon, spec[3], 19)
        Label(glance.body, 27, y, 138, 20, 13):SetText(spec[2])
        local value = Label(glance.body, SIDE - 76, y, 50, 20, 14, true, UI.GOLD)
        value:SetJustifyH("RIGHT")
        O.stats[spec[1]] = value
    end

    local ready = Pin(UI.Card(host, "Readiness", "readiness", nil, nil, true), right, 161, SIDE, 182)
    O.readyDial = UI.ReadinessDial(ready.body, 88); O.readyDial:SetPoint("TOPLEFT", 0, -1)
    O.readyName = Label(ready.body, 95, 1, SIDE - 119, 34, 14, true, nil, true)
    local profileTip = CreateFrame("Frame", nil, ready.body)
    profileTip:SetAllPoints(O.readyName); profileTip:EnableMouse(true)
    UI.Tip(profileTip, function() return O.readyProfileName end)
    O.readyState = Label(ready.body, 95, 36, SIDE - 119, 28, 13, true, nil, true)
    O.readyLine = Label(ready.body, 95, 64, SIDE - 119, 35, 12, false, UI.MUTED, true); O.readyLine:SetJustifyV("TOP")
    UI.Button(ready.body, "Open Readiness", 0, 106, SIDE - 24, 30, function() W.Open("readiness") end, "confirmation")

    local goals = Pin(UI.Card(host, "Next milestones", "progression"), right, 355, SIDE, 146)
    O.goals, host.goalsCard = goals, goals
    O.levelLine = Label(goals.body, 0, -1, SIDE - 24, 20, 13, false, UI.IVORY)
    O.levelBar = UI.Progress(goals.body, SIDE - 24, 8); O.levelBar:SetPoint("TOPLEFT", 0, -24)
    O.levelProgress = Label(goals.body, 0, 36, SIDE - 24, 19, 12, false, UI.MUTED)
    O.goal = UI.Button(goals.body, "View progression", 0, 65, SIDE - 24, 26, function() W.Open("progression") end)
    UI.Tip(O.goal, "Next milestones", function() return O.goalTip end)

    local links = Pin(UI.Card(host, "Quick links", "journal"), right, 513, SIDE, 163)
    O.links, host.linksCard = links, links
    host.tankLink = UI.Button(links.body, "Dungeon Routes", 0, 0, SIDE - 24, 30, OpenTankAssist)
    UI.Button(links.body, "Dungeon map", 0, 37, SIDE - 24, 30, OpenMap)
    UI.Button(links.body, "My wishlist", 0, 74, SIDE - 24, 30, OpenWish)
end

local function PaintItinerary()
    local entries = Rc.Journey(#O.cards)
    O.next = entries[1]
    O.recEmpty:SetShown(#entries == 0)
    if #entries == 0 then
        for _, c in ipairs(O.cards) do c:SetEntry(nil) end
        return
    end
    local width = math.floor((MAIN - 24 - (#entries - 1) * 10) / #entries)
    for i, c in ipairs(O.cards) do
        c:ClearAllPoints(); c:SetPoint("TOPLEFT", (i - 1) * (width + 10), 0)
        c:SetCardWidth(width)
        c:SetEntry(entries[i], i == 1)
    end
end

local states = { complete = "Completed", partial = "Partial clear", abandoned = "Left early" }
local function PaintRuns()
    local ongoing = A.Runs.Current()
    local history = A.Runs.History(nil, #O.runRows)
    local runs = {}
    if ongoing then runs[1] = ongoing end
    for _, run in ipairs(history) do
        if #runs == #O.runRows then break end
        if not ongoing or ongoing.id ~= run.id then runs[#runs + 1] = run end
    end
    O.lastRun = runs[1]
    O.noRun:SetShown(not O.lastRun)
    O.runDetail:SetShown(#runs == 1)
    O.runProgress:SetShown(false)
    if #runs == 1 then
        local latest = runs[1]
        local killed, required = A.Runs.Progress(latest)
        local detail = { UI.Money(latest.gold) .. " looted", (latest.deaths or 0) .. " deaths" }
        if #(latest.loot or {}) > 0 then detail[#detail + 1] = #latest.loot .. " loot records" end
        O.runDetail:SetText(table.concat(detail, " · "))
        if required > 0 then O.runProgress:SetValue(killed / required); O.runProgress:Show() end
    end
    O.runReview:SetShown(O.lastRun and #(O.lastRun.party or {}) > 0)
    O.runOpen:SetShown(O.lastRun ~= nil)
    O.runOpen:SetText(ongoing and "Show tracker" or "Run summary")
    for i, row in ipairs(O.runRows) do
        local run = runs[i]
        row:SetShown(run ~= nil)
        if run then
            local killed, required, _, recorded = A.Runs.Progress(run)
            local progress = required > 0 and (" · " .. killed .. "/" .. required .. " bosses")
                or recorded > 0 and (" · " .. recorded .. " recorded") or ""
            local state = states[run.state] or (run.completedAt and "Clear recorded")
                or (A.Runs.inside and "In progress" or "Paused")
            UI.SetInstanceIcon(row.icon, A.Runs.Content(run))
            row.fullName = run.name
            UI.Set(row.name, run.name)
            UI.Set(row.detail, state .. progress)
            row.status:SetText(UI.Duration(A.Runs.Elapsed(run)))
            row.status:SetTextColor(unpack(run.state == "complete" and UI.GREEN or UI.GOLD))
            row.tip = UI.Money(run.gold) .. " looted · " .. (run.deaths or 0) .. " deaths" .. progress
            row.go = function()
                if run.state == "active" then A.Tracker.Toggle()
                else W.Open("history", { run = run.id }) end
            end
        end
    end
end

local function PaintQuests(who)
    local rows = Rc.QuestAgenda(who.level, who.side)
    O.questEntries = rows
    O.noQuests:SetShown(#rows == 0)
    O.browseQuests:SetShown(#rows == 0)
    for i, row in ipairs(O.questRows) do
        local d = rows[i]
        row:SetShown(d ~= nil)
        if d then
            local quest = d.quest
            local state = d.rank == 1 and "Turn in" or d.rank == 2 and "In your log" or d.rank == 3 and "Check pickup" or "Level " .. quest.min
            UI.SetInstanceIcon(row.icon, d.instance)
            row.fullName, row.tip = d.title, quest and quest.start or (state .. " · " .. d.instance.name)
            UI.Set(row.name, d.title)
            UI.Set(row.detail, d.instance.name)
            row.status:SetText(state)
            row.status:SetTextColor(unpack(d.rank == 1 and UI.GREEN or d.rank == 2 and UI.GOLD or UI.MUTED))
            row.go = function() W.Open("journal", { instance = d.instance.id, tab = "quests", questID = d.id, quest = d.title }) end
        end
    end
end

local function PaintReadiness()
    local _, profile, suggested = A.Readiness.Current()
    local check = profile and A.Readiness.Evaluate(profile)
    O.readyProfileName = profile and profile.name
    UI.Set(O.readyName, suggested and "Suggested profile" or O.readyProfileName or "Choose a profile")
    local state, color, percent
    if check then state, color, percent = UI.ReadinessState(check) end
    O.readyDial:SetScore(percent, color or UI.MUTED)
    UI.Set(O.readyState, state or "")
    O.readyState:SetTextColor(unpack(color or UI.MUTED))
    local tasks = {}
    if check then
        local unknown = check.unknownRequired or 0
        if unknown > 0 then tasks[#tasks + 1] = unknown .. " required unknown" end
        if #check.withdraw > 0 then tasks[#tasks + 1] = #check.withdraw .. " from bank" end
        if check.shoppingRequired > 0 then tasks[#tasks + 1] = check.shoppingRequired .. " required to get" end
        if check.shoppingOptional > 0 then tasks[#tasks + 1] = check.shoppingOptional .. " optional" end
        if unknown == 0 and check.unknown > 0 then tasks[#tasks + 1] = check.unknown .. " optional unknown" end
    end
    local status = #tasks > 0 and table.concat(tasks, " · ") or ""
    UI.Set(O.readyLine, status)
end

-- Level progress means nothing at the level cap (60 on Forever), so the card goes and Quick links moves up into its place.
-- Bring it back here when the card has something else to say at max level (attunement help, for instance).
local MAX_LEVEL = 60
local function AtMaxLevel(level)
    if IsPlayerAtEffectiveMaxLevel and A.Ids.Plain(IsPlayerAtEffectiveMaxLevel()) == true then return true end
    return type(level) == "number" and level >= MAX_LEVEL
end

local function PaintMilestones(level)
    local Plain = A.Ids.Plain
    local capped = AtMaxLevel(level)
    O.goals:SetShown(not capped)
    O.links:ClearAllPoints()
    O.links:SetPoint("TOPLEFT", MAIN + GAP, -(capped and 355 or 513))
    if capped then return end
    local xp, max = Plain(UnitXP and UnitXP("player")), Plain(UnitXPMax and UnitXPMax("player"))
    local hasXP = type(xp) == "number" and type(max) == "number" and max > 0 and level
    O.levelLine:SetText(hasXP and ("On the way to level " .. (level + 1)) or "Level progress")
    O.levelBar:SetShown(not not hasXP)
    O.levelBar:SetValue(hasXP and xp / max or 0)
    O.levelProgress:SetText(hasXP and (math.floor(xp / max * 100) .. "% to next level") or "See your adventure milestones")
    O.goalTip = O.next and ("Browse upcoming content, quests and gear to plan after " .. O.next.instance.name .. ".")
        or "Browse upcoming content, quests and gear."
end

local function Render(dirty)
    if dirty and dirty.xp and next(dirty) == "xp" and not next(dirty, "xp") then
        PaintMilestones(Rc.Level())
        return
    end
    local who = W.Who()
    local scene = who.side == "Alliance" and "alliance" or "welcome"
    O.illustration:SetPainting(UI.Scene(scene), scene == "welcome" and 4 or 2)
    if O.portraitCharacter ~= who.name or O.portraitRevision ~= A.portraitRevision then
        UI.CharacterPortrait(O.portrait, who)
        O.portraitCharacter, O.portraitRevision = who.name, A.portraitRevision
    end
    O.portraitBadge:SetTexture(UI.ClassBadge(who.class, true))
    O.portraitBadge:SetShown(who.class ~= nil)
    UI.Set(O.hello, "Welcome, " .. who.name)
    UI.Set(O.line, table.concat({ who.level and ("Level " .. who.level) or "", who.race or "", who.className or "" }, " "):gsub("^%s+", ""))
    UI.Set(O.sideLine, who.side or "")
    local db = A.Store.DB()
    local wished, players, cleared = 0, 0, {}
    for _ in pairs(db.wishlist) do wished = wished + 1 end
    for _ in pairs(db.players) do players = players + 1 end
    for _, run in ipairs(db.runs) do
        if run.state == "complete" then cleared[run.content or run.instance or run.name or run.id] = true end
    end
    local clears = 0
    for _ in pairs(cleared) do clears = clears + 1 end
    O.stats.level:SetText(who.level or "—")
    O.stats.clear:SetText(clears)
    O.stats.wish:SetText(wished)
    O.stats.players:SetText(players)
    PaintItinerary()
    PaintRuns()
    PaintQuests(who)
    PaintReadiness()
    PaintMilestones(who.level)
end

W.Register("overview", { label = "Overview", icon = "overview",
    tip = "Plan your next dungeon, check supplies and revisit your recent adventures.", Build = Build, Render = Render })
