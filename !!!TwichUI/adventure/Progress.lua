-- Character milestones and faction discovery. Suggested levels and routes come from the reference;
-- recorded runs, quest log activity and standing are read from the character or local history.
local R = TwichUI
local A = R.Adventure
local UI, W = A.UI, A.Window
local Plain = A.Ids.Plain

local PG = { mode = "near" }
A.Progression = PG
local RP = { text = "", mode = "all" }
local STANDING = { "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }
local GAP, ROW_H = 12, 43
local TABARD = R.PATH .. [[media\npcs\tabard-small]]

local function FactionArt(faction)
    return UI.FactionArt and UI.FactionArt(faction) or UI.Scene("reputation")
end

local function Line(parent, x, y, width, height, size, serif, color, wrap)
    local line = UI.Text(parent, size, serif, color, wrap)
    line:SetPoint("TOPLEFT", x, -y)
    line:SetSize(width, height)
    if wrap then line:SetJustifyV("TOP") end
    return line
end

local function Place(frame, x, y)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", x, -y)
end

local function MakeList(card, width, limit, click)
    return UI.List(card.body, 0, 0, width - 24, limit * ROW_H + 4, {
        rowHeight = ROW_H,
        build = function(row)
            row.icon = row:CreateTexture(nil, "ARTWORK")
            row.icon:SetSize(37, 37); row.icon:SetPoint("LEFT", 5, 0)
            row.name = UI.Text(row, 14)
            row.name:SetPoint("TOPLEFT", 50, -5); row.name:SetPoint("RIGHT", -7, 0)
            row.detail = UI.Text(row, 12, false, UI.MUTED)
            row.detail:SetPoint("BOTTOMLEFT", 50, 6); row.detail:SetPoint("RIGHT", -136, 0)
            row.state = UI.Text(row, 12, false, UI.GOLD)
            row.state:SetPoint("BOTTOMRIGHT", -7, 6); row.state:SetWidth(123); row.state:SetJustifyH("RIGHT")
            UI.Tip(row, function(self) return self.data and self.data.name end, function(self)
                local d = self.data
                return d and (d.detail .. (d.state and ("\n" .. d.state) or ""))
            end)
        end,
        paint = function(row, d)
            row.icon:SetTexture(d.icon)
            UI.FrameInstanceIcon(row.icon, d.inst ~= nil and not d.item)
            row.icon:SetTexCoord(d.item and .07 or 0, d.item and .93 or 1, d.item and .07 or 0, d.item and .93 or 1)
            UI.Set(row.name, d.name); row.name:SetTextColor(unpack(d.color or UI.IVORY))
            UI.Set(row.detail, d.detail)
            UI.Set(row.state, d.state); row.state:SetTextColor(unpack(d.stateColor or UI.GOLD))
        end,
        click = click,
    })
end

local function SetList(card, list, data, message, limit)
    local height = math.min(limit, math.max(2, #data)) * ROW_H + 4
    list:SetVisibleRows(math.min(limit, math.max(2, #data)))
    card:SetHeight(height + 50)
    list:SetData(data, message)
end

local function Stats(id, data)
    local function n(field)
        local value = Plain(data[field])
        return type(value) == "number" and value or nil
    end
    local reaction = n("reaction")
    if not reaction or not STANDING[reaction] then return nil end
    return { faction = id, reaction = reaction, lo = n("currentReactionThreshold"), hi = n("nextReactionThreshold"),
        cur = n("currentStanding"), watched = Plain(data.isWatched) == true }
end

local function FactionData(id)
    local fn = C_Reputation and C_Reputation.GetFactionDataByID
    if type(fn) ~= "function" then return nil end
    local ok, d = pcall(fn, id)
    d = ok and Plain(d) or nil
    return type(d) == "table" and Stats(id, d) or nil
end

local function BarValue(d)
    if not d then return nil end
    if d.reaction == 8 then return 1 end
    if d.lo and d.hi and d.cur and d.hi > d.lo then
        local threshold = d.hi - d.lo
        local progress = math.max(0, math.min(threshold, d.cur - d.lo))
        return progress / threshold, progress, threshold
    end
end

local function FactionContext(rep, who)
    local ref = A.Reference.factions[rep.faction] or {}
    local early, level = ref.early, who.level
    if early and level and level >= early.level and level <= early.untilLevel
        and (not early.class or early.class == who.class) and (not early.side or early.side == who.side) then
        return ref, early, true
    end
    local availableRoute = #rep.instances == 0
    for _, id in ipairs(rep.instances) do
        if A.Content.IsAvailable(A.Content.Instance(id)) then availableRoute = true; break end
    end
    return ref, ref, availableRoute and level and ref.level and level >= ref.level and (not rep.side or rep.side == who.side)
end

local function KnownFactions(who)
    local byID, out = {}, {}
    for _, rep in ipairs(A.Content.Reputation()) do
        local ref, where, relevant = FactionContext(rep, who)
        local d = FactionData(rep.faction)
        local e = { rep = rep, data = d, ref = ref, where = where, relevant = relevant, curated = true }
        byID[rep.faction] = e
        out[#out + 1] = e
    end
    local C = C_Reputation
    if not C or not C.GetNumFactions or not C.GetFactionDataByIndex then return out end
    local ok, n = pcall(C.GetNumFactions)
    n = ok and Plain(n) or nil
    if type(n) ~= "number" then return out end
    for i = 1, math.min(n, 180) do
        local okRow, row = pcall(C.GetFactionDataByIndex, i)
        row = okRow and Plain(row) or nil
        if type(row) == "table" and (Plain(row.isHeader) ~= true or Plain(row.isHeaderWithRep) == true) then
            local name, id = Plain(row.name), Plain(row.factionID)
            if type(id) == "number" and id > 0 and type(name) == "string" and name ~= "" then
                local data = Stats(id, row)
                local e = byID[id]
                if e then
                    e.data = data or e.data
                    e.inPanel = true
                else
                    local desc = Plain(row.description)
                    local rep = { faction = id, name = name, summary = type(desc) == "string" and desc or nil, rewards = {}, instances = {} }
                    e = { rep = rep, data = data, ref = {}, where = {}, inPanel = true }
                    byID[id] = e
                    out[#out + 1] = e
                end
            end
        end
    end
    return out
end

local function FactionPriority(e)
    if e.data and e.data.watched then return 5 end
    if e.relevant then return 4 end
    if e.inPanel and e.data then return 3 end
    if e.data then return 2 end
    return 1
end

local function SortFactions(factions)
    table.sort(factions, function(a, b)
        local pa, pb = FactionPriority(a), FactionPriority(b)
        if pa ~= pb then return pa > pb end
        if (a.where.class ~= nil) ~= (b.where.class ~= nil) then return a.where.class ~= nil end
        if a.relevant and b.relevant and (a.where ~= a.ref) ~= (b.where ~= b.ref) then return a.where ~= a.ref end
        if (a.data ~= nil) ~= (b.data ~= nil) then return a.data ~= nil end
        return a.rep.name < b.rep.name
    end)
    return factions
end

local function Journal(inst, tab, quest, questID)
    W.Open("journal", { instance = inst.id, tab = tab, quest = quest, questID = questID })
end

local function ProgressAdventures(level, side)
    local ready, upcoming = {}, {}
    if not level then return ready end
    for _, inst in ipairs(A.Content.Available()) do
        if inst.levels and (not inst.side or not side or inst.side == side) then
            local lo, hi = inst.levels[1], inst.levels[2]
            if level >= lo and level <= hi then
                ready[#ready + 1] = A.Recommend.For(inst)
            elseif lo > level then
                upcoming[#upcoming + 1] = inst
            end
        end
    end
    table.sort(ready, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return a.instance.name < b.instance.name
    end)
    table.sort(upcoming, function(a, b)
        if a.levels[1] ~= b.levels[1] then return a.levels[1] < b.levels[1] end
        return a.name < b.name
    end)
    local rows = {}
    for i = 1, math.min(#ready, #upcoming > 0 and 2 or 5) do
        local e, inst = ready[i], ready[i].instance
        rows[#rows + 1] = { inst = inst, name = inst.name, icon = UI.Art(inst, 64),
            detail = W.LevelText(inst) .. (e.quests and (" · " .. e.quests .. " in your log") or ""), state = "Fits your level", stateColor = UI.GREEN }
    end
    for i = 1, math.min(#upcoming, 5 - #rows) do
        local inst = upcoming[i]
        rows[#rows + 1] = { inst = inst, name = inst.name, icon = UI.Art(inst, 64),
            detail = W.LevelText(inst), state = (inst.levels[1] - level) .. (inst.levels[1] - level == 1 and " level to go" or " levels to go") }
    end
    return rows
end

local function ProgressQuests(level, side)
    local rows = {}
    for _, entry in ipairs(A.Recommend.QuestAgenda(level, side)) do
        local rank, inst, quest = entry.rank, entry.instance, entry.quest
        rows[#rows + 1] = { inst = inst, questID = entry.id, name = entry.title,
            detail = inst.name, icon = UI.Art(inst, 64),
            state = rank == 1 and "Ready to turn in" or rank == 2 and "In your log" or rank == 3 and "Check pickup" or "Min. level " .. quest.min,
            stateColor = rank == 1 and UI.GREEN or rank == 2 and UI.GOLD or UI.MUTED }
    end
    return rows
end

local function GearGoals()
    local wish = {}
    for id in pairs(A.Store.DB().wishlist) do
        local entry = A.Content.Item(id)
        local src
        for _, source in ipairs(entry and entry.sources or {}) do
            if not source.instance or A.Content.IsAvailable(A.Content.Instance(source.instance)) then src = source; break end
        end
        if not entry or src then
            local info = A.Items.Get(id, src and (src.expected or entry.name))
            local name, color = UI.ItemName(id)
            if info.state == "mismatch" then src = nil end
            local count = A.Items.Count(id, false)
            wish[#wish + 1] = { item = id, name = name, color = color, icon = info.icon or [[Interface\Icons\INV_Misc_QuestionMark]],
                detail = src and A.LootRow.SourceText(src) or "Source unavailable",
                state = count == nil and "Bags unknown" or count > 0 and "In bags" or "Wanted",
                stateColor = count and count > 0 and UI.GREEN or UI.GOLD }
        end
    end
    table.sort(wish, function(a, b) if a.name ~= b.name then return a.name < b.name end return a.item < b.item end)
    return wish
end

local function Milestones(level)
    local cleared, keys, done, seen = {}, {}, {}, 0
    local me = A.Store.CharKey()
    for _, run in ipairs(A.Runs.History(nil, nil)) do
        local inst = A.Runs.Content(run)
        local identity = inst and inst.id or run.instance or run.name
        if run.char == me then seen = seen + 1 end
        if run.state == "complete" and not done[identity] then
            done[identity] = true
            cleared[#cleared + 1] = { id = run.id, inst = inst, name = inst and inst.name or run.name,
                detail = UI.Date(run.ended or run.started) .. " · " .. UI.Duration((run.ended or run.last or run.started) - run.started),
                state = run.char == me and "This character" or "Account clear", stateColor = UI.GREEN, icon = UI.Art(inst, 64) }
        end
    end
    for _, inst in ipairs(A.Content.Available()) do
        for _, key in ipairs(inst.keys or {}) do
            local k = A.Readiness.Key(key)
            keys[#keys + 1] = { inst = inst, key = key, name = key.name .. (key.optional and " (optional)" or ""),
                detail = inst.name, icon = UI.Art(inst, 64),
                state = k.stale and "Bank snapshot" or k.have == true and "Ready" or k.have == false and "Still needed" or "Unknown",
                stateColor = k.have and not k.stale and UI.GREEN or UI.MUTED }
        end
    end
    if level then
        table.sort(keys, function(a, b)
            local al, bl = a.inst.levels and a.inst.levels[1] or math.huge, b.inst.levels and b.inst.levels[1] or math.huge
            if (al <= level) ~= (bl <= level) then return al <= level end
            if al ~= bl then return al < bl end
            return a.name < b.name
        end)
    end
    return cleared, keys, seen
end

-- Find the supported way to obtain a key using the same exact item/quest
-- cross-references as the Loot Index and the Journal.
function PG.KeyGuide(d, side)
    local key = d.key
    local function Quest(id)
        local entry = A.Content.QuestByID(id)
        if entry and A.Content.IsAvailable(entry.instance)
            and (not entry.quest.side or entry.quest.side == "Both" or entry.quest.side == side) then
            return entry
        end
    end
    if key.quest then return Quest(key.quest) end
    local item = key.item and A.Content.Item(key.item)
    local encounter, adventure
    for _, source in ipairs(item and item.sources or {}) do
        if source.kind == "quest" and source.provenance ~= "inherited" then
            local entry = Quest(source.questID)
            if entry then return entry end
        elseif source.dropType == "boss" and source.boss and source.provenance ~= "inherited" then
            local inst = A.Content.Instance(source.instance)
            if A.Content.IsAvailable(inst) then encounter, adventure = source.boss, inst end
        end
    end
    return nil, encounter and A.Content.BossByKey(adventure, encounter), adventure
end

local function ShowKeyGuide(d)
    local panel, key = PG.guide, d.key
    local entry, boss, source = PG.KeyGuide(d, W.Who().side)
    local current = A.Readiness.Key(key)
    panel.title:SetText(d.name)
    panel.requirement:SetText(d.inst.name .. " · " .. (key.why or "Access requirement"))
    panel.status:SetText(current.stale and "Bank snapshot needs a refresh" or current.have == true and "Ready"
        or current.have == false and "Still needed" or "Completion unknown")
    panel.action:SetText(entry and "Open Quest Journey" or boss and "View encounter" or "Open Adventure Journal")
    local nextStep
    if entry then
        local q = entry.quest
        nextStep = (q.requires and #q.requires > 0 and "Review the prerequisites for " or "Check the quest ") .. q.name
        if q.min then nextStep = nextStep .. " · Required level " .. q.min end
        if q.start then nextStep = nextStep .. "\nPickup · " .. q.start end
    elseif boss then
        nextStep = "Defeat " .. boss.name .. " in " .. source.name .. " for a chance at the key."
    else
        nextStep = "An acquisition route is unconfirmed for this requirement."
    end
    if current.have == true and not current.stale then nextStep = "You have met this requirement. Review the adventure or how to obtain it." end
    panel.nextStep:SetText(nextStep)
    panel.action:SetScript("OnClick", function()
        panel:Hide()
        if entry then
            W.Open("journal", { instance = entry.instance.id, tab = "quests", questID = entry.quest.id, questTree = true })
        elseif boss then
            W.Open("journal", { instance = source.id, tab = "bosses", boss = boss.key })
        else
            Journal(d.inst, "prep")
        end
    end)
    panel:Show()
end

local function SelectProgress(mode)
    PG.mode = mode
    PG.near:SetShown(mode == "near"); PG.long:SetShown(mode == "long")
    PG.nearTab:Select(mode == "near"); PG.longTab:Select(mode == "long")
end

local function BuildProgression(host)
    local w, heroH = W.CONTENT_W, 152
    local left = math.floor((w - GAP) * .58)
    local right = w - left - GAP
    PG.left, PG.right = left, right
    local hero = UI.Panel(host, "chestnut")
    hero:SetPoint("TOPLEFT"); hero:SetSize(w, heroH)
    PG.art = UI.Banner(hero)
    PG.art:SetPoint("TOPLEFT", 3, -3); PG.art:SetPoint("BOTTOMRIGHT", -3, 3)
    PG.art:SetPainting(UI.Scene("progression"), 4, .5, .60)
    local shade = R.Look.Solid(hero, "ARTWORK", { .095, .068, .048 }, 1); shade:SetDrawLayer("ARTWORK", 2)
    shade:SetPoint("TOPLEFT", PG.art); shade:SetPoint("BOTTOMLEFT", PG.art); shade:SetWidth(math.floor(w * .68))
    R.Look.Fade(shade, { .095, .068, .048 }, .91, 0, "HORIZONTAL")
    local badge = hero:CreateTexture(nil, "OVERLAY")
    badge:SetTexture(UI.Art("progression")); badge:SetSize(54, 54); badge:SetPoint("TOPLEFT", 17, -17)
    Line(hero, 85, 15, 350, 32, 28, true, UI.IVORY):SetText("Progression")
    PG.level = Line(hero, 86, 55, 310, 25, 21, true, UI.GOLD)
    PG.xp = UI.Progress(hero, 335, 12); PG.xp:SetPoint("TOPLEFT", 86, -90)
    PG.xpText = Line(hero, 86, 113, 380, 19, 13, false, UI.IVORY)
    PG.nearTab = UI.Segment(host, "Next steps", 0, heroH + 12, 132, function() SelectProgress("near"); PG.Render() end)
    PG.longTab = UI.Segment(host, "Long-term milestones", 139, heroH + 12, 182, function() SelectProgress("long"); PG.Render() end)
    PG.near = CreateFrame("Frame", nil, host); PG.near:SetPoint("TOPLEFT", 0, -(heroH + 51)); PG.near:SetSize(w, W.CONTENT_H - heroH - 51)
    PG.long = CreateFrame("Frame", nil, host); PG.long:SetAllPoints(PG.near)
    PG.adventures = UI.Card(PG.near, "Adventure milestones", "explore", "View next adventure", function()
        if PG.nextAdventure then Journal(PG.nextAdventure) end
    end, true)
    PG.adventures:SetPoint("TOPLEFT"); PG.adventures:SetWidth(left)
    PG.adventureList = MakeList(PG.adventures, left, 4, function(d) Journal(d.inst) end)
    PG.quests = UI.Card(PG.near, "Dungeon quests", "guide", "Quest Planner", function()
        local first = PG.questList.data[1]
        if first then Journal(first.inst, "quests", first.name, first.questID)
        else W.Open("journal", { instance = PG.nextAdventure and PG.nextAdventure.id, tab = "quests" }) end
    end)
    PG.quests:SetWidth(left)
    PG.questList = MakeList(PG.quests, left, 4, function(d) Journal(d.inst, "quests", d.name, d.questID) end)
    PG.wish = UI.Card(PG.near, "Gear goals", "lootType", "Find upgrades", function() W.Open("loot", { mode = "upgrades", reset = true, usable = true }) end)
    PG.wish:SetPoint("TOPLEFT", left + GAP, 0); PG.wish:SetSize(right, 178)
    PG.wishList = MakeList(PG.wish, right, 4, function(d)
        W.Open("loot", { item = d.item, reset = true })
    end)
    PG.rep = UI.Card(PG.near, "Reputation lead", "markers", "View faction", function()
        W.Open("reputation", PG.faction and { faction = PG.faction } or nil)
    end)
    PG.rep:SetSize(right, 132)
    PG.repArt = PG.rep.body:CreateTexture(nil, "BACKGROUND"); PG.repArt:SetSize(148, 73); PG.repArt:SetPoint("TOPRIGHT", 0, -2)
    local repShade = R.Look.Solid(PG.rep.body, "BACKGROUND", { .10, .072, .052 }, 1)
    repShade:SetDrawLayer("BACKGROUND", 1); repShade:SetAllPoints(PG.repArt)
    R.Look.Fade(repShade, { .10, .072, .052 }, .96, .2, "HORIZONTAL")
    PG.repIcon = PG.rep.body:CreateTexture(nil, "ARTWORK"); PG.repIcon:SetSize(35, 35); PG.repIcon:SetPoint("TOPLEFT", 0, -2)
    PG.repName = Line(PG.rep.body, 45, 0, right - 78, 20, 15, true, UI.GOLD)
    PG.repText = Line(PG.rep.body, 45, 25, right - 78, 40, 13, false, UI.IVORY, true)
    PG.repLink = CreateFrame("Button", nil, PG.rep.body); PG.repLink:SetAllPoints()
    PG.repLink:SetScript("OnClick", function() if PG.faction then W.Open("reputation", { faction = PG.faction }) end end)
    UI.Tip(PG.repLink, "Faction guide", "Open this faction’s standing, locations and rewards.")
    PG.cleared = UI.Card(PG.long, "Completed adventures", "journeyChronicle", "Run History", function() W.Open("history") end)
    PG.cleared:SetPoint("TOPLEFT"); PG.cleared:SetSize(left, 410)
    PG.clearCount = Line(PG.cleared.body, 0, 0, left - 24, 22, 14, false, UI.GOLD)
    PG.clearList = MakeList(PG.cleared, left, 7, function(d) W.Open("history", { run = d.id }) end)
    Place(PG.clearList, 0, 30)
    PG.keys = UI.Card(PG.long, "Keys and attunements", "markers")
    PG.keys:SetPoint("TOPLEFT", left + GAP, 0); PG.keys:SetSize(right, 410)
    PG.keyList = MakeList(PG.keys, right, 7, ShowKeyGuide)
    local guide = UI.Panel(PG.long, "chestnut")
    PG.guide = guide
    guide:SetSize(445, 207); guide:SetPoint("CENTER"); guide:SetFrameStrata("DIALOG"); guide:EnableMouse(true)
    guide.title = Line(guide, 15, 13, 408, 28, 20, true, UI.IVORY)
    guide.requirement = Line(guide, 15, 46, 412, 36, 13, false, UI.MUTED, true)
    guide.status = Line(guide, 15, 81, 412, 20, 14, true, UI.GOLD)
    guide.nextStep = Line(guide, 15, 105, 412, 60, 14, false, UI.IVORY, true)
    guide.action = UI.Button(guide, "Open Quest Journey", 15, 166, 180, 27, nil, "confirmation")
    UI.Button(guide, "Close", 330, 166, 100, 27, function() guide:Hide() end)
    PG.long:HookScript("OnHide", function() guide:Hide() end)
    guide:Hide()
    SelectProgress("near")
end

function PG.Render()
    local who = W.Who()
    local level = who.level
    PG.level:SetText(level and ("Level " .. level) or "Level unavailable")
    local current, total = Plain(UnitXP and UnitXP("player")), Plain(UnitXPMax and UnitXPMax("player"))
    local known = level and type(current) == "number" and type(total) == "number" and total > 0
    PG.xp:SetShown(known == true)
    if known then PG.xp:SetValue(current / total) end
    PG.xpText:SetText(known and ("%d / %d XP toward level %d"):format(current, total, level + 1)
        or level and level >= 60 and "Plan your endgame milestones below." or "Experience progress is unavailable.")
    local adventures = ProgressAdventures(level, who.side)
    PG.nextAdventure = adventures[1] and adventures[1].inst
    PG.adventures.action:SetShown(PG.nextAdventure ~= nil)
    if PG.mode == "long" then
        local cleared, keys, runs = Milestones(level)
        PG.clearCount:SetText(runs .. (runs == 1 and " recorded run" or " recorded runs") .. " on this character · " .. #cleared .. " unique account clears")
        PG.clearList:SetData(cleared, "Your first recorded full clear will appear here.")
        PG.keyList:SetData(keys, "No keys or attunements are in the current reference.")
        return
    end
    SetList(PG.adventures, PG.adventureList, adventures, "No suggested level ranges match this character. All instances are in the Adventure Journal.", 4)
    Place(PG.quests, 0, PG.adventures:GetHeight() + GAP)
    SetList(PG.quests, PG.questList, ProgressQuests(level, who.side), "No current or nearby dungeon quests in this catalog.", 4)
    local wish = GearGoals()
    SetList(PG.wish, PG.wishList, wish, "Star a reward in the Loot Index to track its source and whether it is in your bags.", 4)
    Place(PG.rep, PG.left + GAP, PG.wish:GetHeight() + GAP)
    local lead
    for _, e in ipairs(SortFactions(KnownFactions(who))) do
        if e.relevant and e.where.location then lead = e; break end
    end
    PG.faction = lead and lead.rep.faction
    PG.repLink:SetShown(lead ~= nil)
    PG.rep.action:SetText(lead and "View faction" or "Browse factions")
    PG.rep.action:SetWidth(124)
    PG.repArt:SetTexture(FactionArt(PG.faction))
    PG.repIcon:SetTexture(lead and lead.ref.icon or TABARD)
    UI.Set(PG.repName, lead and lead.rep.name or "Your standings")
    UI.Set(PG.repText, lead and ((lead.data and STANDING[lead.data.reaction] .. " · " or "") .. lead.where.location)
        or "Open Reputation to see the factions your character knows.")
end

W.Register("progression", { label = "Progression", icon = "diagOperations",
    tip = "Level progress, upcoming adventures and quests, wishlist goals, faction leads and long-term milestones.",
    Build = BuildProgression, Render = PG.Render })

local function Factions()
    local out, query = {}, RP.text:lower()
    for _, e in ipairs(RP.factions or {}) do
        local rep = e.rep
        if RP.mode == "all" or e.relevant or e.inPanel and e.data then
            local matches = query == "" or rep.name:lower():find(query, 1, true) or (e.where.location or ""):lower():find(query, 1, true)
            if not matches then
                for _, r in ipairs(rep.rewards) do
                    if (r.name or ""):lower():find(query, 1, true) then matches = true; break end
                end
            end
            if matches then out[#out + 1] = e end
        end
    end
    return out
end

local function OpenMap(button)
    local fn = C_Map and C_Map.OpenWorldMap
    if not button.map or not fn then return end
    if InCombatLockdown and InCombatLockdown() then R.Print("Open the world map after combat."); return end
    if pcall(fn, button.map) then W.Hide()
    else R.Print("The world map could not open for this location.") end
end

local function BuildReputation(host)
    local w, h = W.CONTENT_W, W.CONTENT_H
    local left = math.floor(w * .32)
    local right = w - left - GAP
    local badge = host:CreateTexture(nil, "ARTWORK")
    badge:SetSize(42, 42); badge:SetPoint("TOPLEFT", 3, -1); badge:SetTexture(UI.Art("reputation"))
    Line(host, 53, 0, 300, 28, 23, true, UI.IVORY):SetText("Reputation")
    Line(host, 53, 29, 330, 18, 13, false, UI.MUTED):SetText("Standings, routes and rewards")
    RP.search = UI.Edit(host, nil, nil, 278, "Search factions or rewards", function(t) RP.text = t or ""; RP.Refresh() end)
    RP.search:SetPoint("TOPRIGHT", 0, -10)

    local browser = UI.Panel(host, "espresso")
    browser:SetPoint("TOPLEFT", 0, -57); browser:SetSize(left, h - 57)
    RP.all = UI.Segment(browser, "All factions", 10, 10, math.floor((left - 27) / 2), function() RP.mode = "all"; RP.Refresh() end)
    RP.localFactions = UI.Segment(browser, "Your factions", RP.all:GetWidth() + 16, 10, left - RP.all:GetWidth() - 26,
        function() RP.mode = "local"; RP.Refresh() end)
    RP.list = UI.List(browser, 7, 45, left - 14, h - 109, {
        rowHeight = 55,
        build = function(row)
            row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(34, 34); row.icon:SetPoint("LEFT", 7, 0)
            row.name = UI.Text(row, 15, true); row.name:SetPoint("TOPLEFT", 48, -7); row.name:SetPoint("RIGHT", -9, 0)
            row.standing = UI.Text(row, 12, false, UI.GOLD); row.standing:SetPoint("TOPLEFT", 48, -29); row.standing:SetSize(92, 16)
            row.bar = UI.Progress(row, left - 171, 5); row.bar:SetPoint("TOPLEFT", 144, -35)
            UI.Tip(row, function(self) return self.data and self.data.rep.name end, function(self)
                return self.data and self.data.where.location
            end)
        end,
        paint = function(row, e)
            UI.Set(row.name, e.rep.name); row.icon:SetTexture(e.ref.icon or TABARD)
            row.standing:SetText(e.data and STANDING[e.data.reaction] or "Unknown")
            row.standing:SetTextColor(unpack(e.data and UI.GOLD or UI.MUTED))
            local value = BarValue(e.data)
            row.bar:SetShown(value ~= nil); row.bar:SetValue(value)
        end,
        selected = function(e) return e.rep.faction == RP.selection end,
        click = function(e) RP.selection = e.rep.faction; RP.list:Paint(); RP.Paint(e) end,
    })

    RP.detail = CreateFrame("Frame", nil, host); RP.detail:SetPoint("TOPLEFT", left + GAP, -57); RP.detail:SetSize(right, h - 57)
    local hero = UI.Panel(RP.detail, "chestnut"); hero:SetPoint("TOPLEFT"); hero:SetSize(right, 154)
    RP.heroArt = UI.Banner(hero)
    RP.heroArt:SetPoint("TOPRIGHT", -3, -3); RP.heroArt:SetPoint("BOTTOMRIGHT", -3, 3); RP.heroArt:SetWidth(math.floor(right * .62))
    local shade = R.Look.Solid(hero, "ARTWORK", { .10, .068, .048 }, 1); shade:SetDrawLayer("ARTWORK", 2)
    shade:SetPoint("TOPLEFT", RP.heroArt); shade:SetPoint("BOTTOMLEFT", RP.heroArt); shade:SetWidth(math.floor(right * .38))
    R.Look.Fade(shade, { .10, .068, .048 }, 1, 0, "HORIZONTAL")
    RP.icon = hero:CreateTexture(nil, "OVERLAY"); RP.icon:SetSize(53, 53); RP.icon:SetPoint("TOPLEFT", 16, -17)
    RP.title = Line(hero, 82, 14, right - 97, 37, 27, true, UI.IVORY)
    RP.standing = Line(hero, 83, 61, right - 97, 21, 14, true, UI.GOLD)
    RP.bar = UI.Progress(hero, math.floor(right * .51), 12); RP.bar:SetPoint("TOPLEFT", 83, -92)
    RP.note = Line(hero, 83, 115, right - 97, 21, 13, false, UI.IVORY)

    RP.route = UI.Card(RP.detail, "Where to earn standing", "markers")
    Place(RP.route, 0, 165); RP.route:SetSize(right, 180)
    RP.routeLabel = UI.Text(RP.route, 12, false, UI.MUTED); RP.routeLabel:SetPoint("TOPRIGHT", -13, -13)
    local route = RP.route.body
    RP.summary = Line(route, 1, 0, right - 27, 42, 13, false, UI.IVORY, true)
    RP.method = Line(route, 1, 45, right - 27, 23, 15, true, UI.GOLD)
    RP.method:SetText("Ways to earn standing")
    RP.how = Line(route, 1, 49, right - 27, 106, 13, false, UI.IVORY, true)
    RP.links = CreateFrame("Frame", nil, route); RP.links:SetSize(right - 26, 28)
    RP.map = UI.Button(RP.links, "World map", 0, 0, 110, 26, OpenMap)
    RP.location = Line(RP.links, 118, 0, right - 143, 26, 13, false, UI.GOLD)
    UI.Tip(RP.map, "Open world map", "Shows the zone associated with this faction’s reference route.")
    RP.related = UI.Button(route, "Related adventures", nil, nil, 166, 27, function(self)
        local entries = {}
        for _, inst in ipairs(self.instances or {}) do
            entries[#entries + 1] = { text = inst.name, action = function() Journal(inst) end }
        end
        UI.Menu(self, "Related adventures", entries, 258)
    end)

    RP.catalog = UI.Card(RP.detail, "Reward discoveries", "lootType", "Open in Loot Index", function()
        W.Open("loot", { mode = "reputation", faction = RP.selection, reset = true })
    end)
    RP.catalog:SetSize(right, 205)
    RP.rewardHint = Line(RP.catalog.body, 1, 0, right - 27, 19, 12, false, UI.MUTED)
    RP.rewards = UI.List(RP.catalog.body, 0, 24, right - 24, 3 * 42 + 4, {
        rowHeight = 42,
        build = function(row)
            row.icon = UI.ItemIcon(row, 34); row.icon:SetPoint("LEFT", 5, 0)
            row.name = UI.Text(row, 14); row.name:SetPoint("TOPLEFT", 47, -4); row.name:SetPoint("RIGHT", -157, 0)
            row.why = UI.Text(row, 12, false, UI.MUTED); row.why:SetPoint("BOTTOMLEFT", 47, 5); row.why:SetPoint("RIGHT", -157, 0)
            row.need = UI.Text(row, 12, true); row.need:SetPoint("RIGHT", -36, 0); row.need:SetJustifyH("RIGHT"); row.need:SetWidth(113)
            row.star = UI.Star(row, 20); row.star:SetPoint("RIGHT", -8, 0)
            UI.Tip(row, function(self) return self.data and self.data.name end, function(self)
                return self.data and (STANDING[self.data.standing] .. " standing required. " ..
                    (A.LootRow.PROVENANCE_TIP[self.data.provenance] or A.LootRow.PROVENANCE_TIP.inherited))
            end)
        end,
        paint = function(row, r)
            row.icon:SetItem(r.item, nil, r.name)
            local name, color = UI.ItemName(r.item, r.name)
            local item = A.Items.Get(r.item, r.name)
            UI.Set(row.name, item.state == "mismatch" and r.name or name); row.name:SetTextColor(unpack(color))
            UI.Set(row.why, r.why or r.kind or "Reputation reward")
            local reached = RP.selectedData and RP.selectedData.reaction >= r.standing
            row.need:SetText((STANDING[r.standing] or "?") .. (reached and " · reached" or ""))
            row.need:SetTextColor(unpack(reached and UI.GREEN or UI.GOLD))
            row.star:SetReference(r.item, r.name)
        end,
    })
    RP.empty = UI.Empty(host, right, 250, "markers"); RP.empty:SetPoint("TOPLEFT", left + GAP, -60)
end

function RP.Paint(e)
    RP.detail:SetShown(e ~= nil)
    RP.empty:SetShown(e == nil)
    if not e then
        RP.empty:Set("No factions match", "Try a faction, a location or the name of a reward.", "Clear search", function()
            RP.text = ""; RP.search:SetText(""); RP.mode = "all"; RP.Refresh()
        end)
        return
    end
    local rep, d = e.rep, e.data
    RP.selectedData = d
    RP.icon:SetTexture(e.ref.icon or TABARD); UI.Set(RP.title, rep.name)
    UI.Set(RP.standing, d and STANDING[d.reaction] or "Standing unavailable")
    local value, progress, threshold = BarValue(d)
    RP.bar:SetShown(value ~= nil); RP.bar:SetValue(value)
    UI.Set(RP.note, progress and ("%d / %d · %d to %s"):format(progress, threshold, threshold - progress, STANDING[d.reaction + 1])
        or d and (d.reaction == 8 and "Maximum standing" or "Current character standing")
        or "This client has no standing to show for this character.")
    local related = {}
    for _, id in ipairs(rep.instances) do
        local inst = A.Content.Instance(id)
        if A.Content.IsAvailable(inst) then related[#related + 1] = inst end
    end
    RP.heroArt:SetPainting(FactionArt(rep.faction), 2, .5, .62)

    local early = e.where ~= e.ref
    RP.routeLabel:SetText(early and "Near-term · Forever beta"
        or e.ref.level and ("Long-term · Lv " .. e.ref.level .. "+") or "")
    RP.method:SetText(early and "Near-term activity" or "Earn reputation")
    UI.Set(RP.summary, e.where.location and ("Start at " .. e.where.location) or "Location unavailable")
    local summaryH = math.max(20, RP.summary:GetStringHeight()) + 4
    RP.summary:SetHeight(summaryH)
    local how = {}
    if e.where ~= e.ref and e.where.text then how[#how + 1] = e.where.text end
    if not early then for i = 1, math.min(3, #(rep.how or {})) do how[#how + 1] = "• " .. rep.how[i] end end
    UI.Set(RP.how, #how > 0 and table.concat(how, "\n") or "Earning routes for this faction are missing from this catalog.")
    Place(RP.method, 1, summaryH + 6)
    Place(RP.how, 1, summaryH + 34)
    local howH = math.max(19, RP.how:GetStringHeight()) + 5
    RP.how:SetHeight(howH)
    local y = summaryH + howH + 45
    local where = e.where.location
    RP.links:SetShown(where ~= nil)
    if where then
        RP.map.map = e.where.map
        local canMap = RP.map.map and C_Map and C_Map.OpenWorldMap
        RP.map:SetShown(canMap ~= nil)
        Place(RP.location, canMap and 118 or 1, 0)
        UI.Set(RP.location, where)
        Place(RP.links, 0, y)
        y = y + 34
    end
    RP.related.instances = related
    RP.related:SetShown(#related > 0)
    if #related > 0 then Place(RP.related, 0, y); y = y + 34 end
    RP.route:SetHeight(y + 49)

    local rewards, query = {}, RP.text:lower()
    local byFaction = query == "" or rep.name:lower():find(query, 1, true) or (e.where.location or ""):lower():find(query, 1, true)
    local beta, foreverRef
    for _, r in ipairs(rep.rewards) do
        if byFaction or (r.name or ""):lower():find(query, 1, true) then
            rewards[#rewards + 1] = r
            beta = beta or r.provenance == "foreverbeta"
            foreverRef = foreverRef or r.provenance == "foreverreference"
        end
    end
    table.sort(rewards, function(a, b)
        if d then
            local reachedA, reachedB = d.reaction >= a.standing, d.reaction >= b.standing
            if reachedA ~= reachedB then return not reachedA end
        end
        if a.standing ~= b.standing then return a.standing < b.standing end
        return a.name < b.name
    end)
    RP.rewardHint:SetShown(#rewards > 0)
    local count, printed = #rep.rewards, #rewards
    local summary = printed .. (printed == 1 and " listed reward" or " listed rewards")
    if printed < count then summary = summary .. " of " .. count end
    RP.rewardHint:SetText(summary .. (foreverRef and " · Forever reference" or beta and " · Forever beta sources" or " · Classic reference"))
    RP.catalog.action:SetShown(count > 0)
    local listHeight = math.min(3, math.max(2, #rewards)) * 42 + 4
    RP.rewards:SetHeight(listHeight)
    RP.rewards:SetData(rewards, #rep.rewards > 0 and "No reward names match this search." or "Reward coverage for this faction is pending.")
    Place(RP.catalog, 0, 177 + RP.route:GetHeight())
    RP.catalog:SetHeight(listHeight + 74)
end

function RP.Refresh()
    if not RP.list then return end
    RP.all:Select(RP.mode == "all"); RP.localFactions:Select(RP.mode == "local")
    local list = Factions()
    local current, index
    for i, e in ipairs(list) do if e.rep.faction == RP.selection then current, index = e, i; break end end
    current = current or list[1]
    RP.selection = current and current.rep.faction or nil
    RP.list:SetData(list, "No matching factions.")
    if index then RP.list:ScrollTo(index) end
    RP.Paint(current)
end

W.Register("reputation", { label = "Reputation", icon = "markers",
    tip = "Find the factions you know, where to earn standing and the rewards in the Adventure Center catalog.",
    Build = BuildReputation,
    Shown = function(arg)
        if type(arg) == "table" and arg.faction then
            RP.selection, RP.text, RP.mode = arg.faction, "", "all"
            RP.search:SetText("")
        end
    end,
    Render = function(dirty)
        dirty = dirty or {}
        if not RP.factions or dirty.open or dirty.reputation or dirty.context then
            RP.factions = SortFactions(KnownFactions(W.Who()))
        end
        RP.Refresh()
    end })
