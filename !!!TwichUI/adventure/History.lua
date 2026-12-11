-- Adventure Center: Run History. Every run this account recorded, searchable and filtered by instance, character,
-- content type and how it ended, with the chosen run's detail: bosses, time, gold you looted, deaths, loot, quests and
-- the group (class-coloured, with your private ratings). Opens the run summary, the Player Journal review and the
-- instance's journal page. Figures are what the tracker recorded; gaps are stated, not guessed.
local R = TwichUI
local A = R.Adventure
local UI, W = A.UI, A.Window
local H = { f = {} }
local LIST_W = 470

local STATE = { active = "In progress", complete = "Complete", partial = "Partial clear", abandoned = "Left early" }
local function StateText(run) return STATE[run.state] or "Ended" end
local function CharName(key) return (key or ""):match("^(.-) %- ") or key or "?" end

local function Filtered()
    local f, out = H.f, {}
    local text = (f.text or ""):lower()
    for _, run in ipairs(A.Runs.History(nil, nil)) do
        local inst = A.Runs.Content(run)
        local ok = (not f.instance or (inst and inst.id == f.instance)) and (not f.char or run.char == f.char)
            and (not f.kind or (run.kind or (inst and inst.kind)) == f.kind) and (not f.state or run.state == f.state)
        if ok and text ~= "" then
            local hay = (run.name or "") .. " " .. CharName(run.char)
            for _, m in ipairs(run.party) do hay = hay .. " " .. (m.name or m.key) end
            ok = hay:lower():find(text, 1, true) ~= nil
        end
        if ok then out[#out + 1] = run end
    end
    return out
end

local function Build(host)
    H.search = UI.Edit(host, 0, 0, 230, "Search runs, instances, players", function(t) H.f.text = t; H.Refresh() end)
    H.dInst = UI.Dropdown(host, 238, 0, 200, function() local i = H.f.instance and A.Content.Instance(H.f.instance); return i and i.name or "All instances" end, function()
        local e = { { text = "All instances", checked = not H.f.instance, action = function() H.f.instance = nil; H.Refresh() end } }
        local seen = {}
        for _, run in ipairs(A.Runs.History(nil, nil)) do
            local inst = A.Runs.Content(run)
            if inst and not seen[inst.id] then seen[inst.id] = true
                e[#e + 1] = { text = inst.name, checked = H.f.instance == inst.id, action = function() H.f.instance = inst.id; H.Refresh() end } end
        end
        return e
    end, "Instance")
    H.dChar = UI.Dropdown(host, 446, 0, 170, function() return H.f.char and CharName(H.f.char) or "All characters" end, function()
        local e = { { text = "All characters", checked = not H.f.char, action = function() H.f.char = nil; H.Refresh() end } }
        local seen = {}
        for _, run in ipairs(A.Runs.History(nil, nil)) do
            if run.char and not seen[run.char] then seen[run.char] = true
                e[#e + 1] = { text = CharName(run.char), checked = H.f.char == run.char, action = function() H.f.char = run.char; H.Refresh() end } end
        end
        return e
    end, "Character")
    H.dKind = UI.Dropdown(host, 624, 0, 130, function() return H.f.kind == "raid" and "Raids" or H.f.kind == "dungeon" and "Dungeons" or "All content" end, function()
        return { { text = "All content", checked = not H.f.kind, action = function() H.f.kind = nil; H.Refresh() end },
            { text = "Dungeons", checked = H.f.kind == "dungeon", action = function() H.f.kind = "dungeon"; H.Refresh() end },
            { text = "Raids", checked = H.f.kind == "raid", action = function() H.f.kind = "raid"; H.Refresh() end } }
    end, "Content")
    H.dState = UI.Dropdown(host, 762, 0, 150, function() return H.f.state and STATE[H.f.state] or "Any outcome" end, function()
        local e = { { text = "Any outcome", checked = not H.f.state, action = function() H.f.state = nil; H.Refresh() end } }
        for _, k in ipairs({ "complete", "partial", "abandoned", "active" }) do
            e[#e + 1] = { text = STATE[k], checked = H.f.state == k, action = function() H.f.state = k; H.Refresh() end }
        end
        return e
    end, "Outcome")
    H.clear = UI.Button(host, "Clear", 920, 0, 66, 26, function() H.f = {}; H.search:SetText(""); H.Refresh() end)
    H.chips = UI.ChipRow(host, function(key) if key == "text" then H.search:SetText("") end; H.f[key] = nil; H.Refresh() end)
    H.chips:SetPoint("TOPLEFT", 0, -36)
    H.count = UI.Text(host, 12, false, UI.MUTED); H.count:SetPoint("TOPRIGHT", 0, -40); H.count:SetJustifyH("RIGHT"); H.count:SetWidth(200)
    H.list = UI.List(host, 0, 66, LIST_W, W.CONTENT_H - 66, { rowHeight = 50,
        build = function(row)
            row.art = row:CreateTexture(nil, "ARTWORK"); row.art:SetSize(38, 38); row.art:SetPoint("LEFT", 6, 0)
            row.name = UI.Text(row, 14); row.name:SetPoint("TOPLEFT", 52, -7); row.name:SetPoint("RIGHT", -110, 0)
            row.detail = UI.Text(row, 12, false, UI.MUTED); row.detail:SetPoint("BOTTOMLEFT", 52, 8); row.detail:SetPoint("RIGHT", -110, 0)
            row.when = UI.Text(row, 12, false, UI.MUTED); row.when:SetPoint("TOPRIGHT", -10, -8); row.when:SetJustifyH("RIGHT"); row.when:SetWidth(100)
            row.char = UI.Text(row, 11, false, UI.MUTED); row.char:SetPoint("BOTTOMRIGHT", -10, 8); row.char:SetJustifyH("RIGHT"); row.char:SetWidth(100)
        end,
        paint = function(row, run)
            row.art:SetTexture(UI.Art(A.Runs.Content(run), 64)); UI.Set(row.name, run.name)
            local k, req, _, extra = A.Runs.Progress(run)
            row.detail:SetText(StateText(run) .. (req > 0 and (" · " .. k .. "/" .. req .. " bosses") or "") .. (extra > 0 and (" +" .. extra) or "")
                .. " · " .. UI.Duration(A.Runs.Elapsed(run)))
            row.when:SetText(UI.Date(run.started)); UI.Set(row.char, CharName(run.char))
        end,
        selected = function(run) return run == H.run end,
        click = function(run) H.run = run; H.list:Paint(); H.Paint() end })
    -- Detail
    local x, w = LIST_W + 14, W.CONTENT_W - LIST_W - 14
    H.detail = UI.Card(host, "", "diagTimeline"); H.detail:SetPoint("TOPLEFT", x, -66); H.detail:SetSize(w, W.CONTENT_H - 66)
    local b = H.detail.body
    H.dState2 = UI.Text(b, 13, false, UI.MUTED); H.dState2:SetPoint("TOPLEFT"); H.dState2:SetPoint("RIGHT")
    H.bar = UI.Progress(b, w - 24, 8); H.bar:SetPoint("TOPLEFT", 0, -22)
    H.stats = {}
    for i, k in ipairs({ { "time", "Time" }, { "gold", "Gold you looted" }, { "deaths", "Deaths" }, { "xp", "Experience" } }) do
        local f = UI.Fact(b, k[2], (w - 36) / 2); f.label:SetWidth(110); f.value:ClearAllPoints(); f.value:SetPoint("LEFT", 114, 0); f.value:SetPoint("RIGHT")
        f:SetPoint("TOPLEFT", ((i - 1) % 2) * ((w - 24) / 2), -40 - math.floor((i - 1) / 2) * 22)
        H.stats[k[1]] = f
    end
    H.bossTitle = UI.Text(b, 13, true, UI.GOLD); H.bossTitle:SetPoint("TOPLEFT", 0, -94); H.bossTitle:SetText("Bosses")
    H.bosses = UI.Text(b, 12, false, UI.IVORY, true); H.bosses:SetPoint("TOPLEFT", 0, -112); H.bosses:SetPoint("RIGHT"); H.bosses:SetHeight(84); H.bosses:SetJustifyV("TOP")
    UI.FillWidth(H.bosses, b)
    H.lootTitle = UI.Text(b, 13, true, UI.GOLD); H.lootTitle:SetPoint("TOPLEFT", 0, -204); H.lootTitle:SetText("Your loot")
    H.loot = {}
    for i = 1, 10 do local ic = UI.ItemIcon(b, 34); ic:SetPoint("TOPLEFT", (i - 1) * 40, -224); H.loot[i] = ic end
    H.lootNone = UI.Text(b, 12, false, UI.MUTED); H.lootNone:SetPoint("TOPLEFT", 0, -230)
    H.partyTitle = UI.Text(b, 13, true, UI.GOLD); H.partyTitle:SetPoint("TOPLEFT", 0, -270); H.partyTitle:SetText("Group")
    H.party = {}
    for i = 1, 5 do
        local r = CreateFrame("Frame", nil, b); r:SetSize(w - 24, 26); r:SetPoint("TOPLEFT", 0, -290 - (i - 1) * 28)
        r.badge = r:CreateTexture(nil, "ARTWORK"); r.badge:SetSize(22, 22); r.badge:SetPoint("LEFT")
        r.name = UI.Text(r, 13); r.name:SetPoint("LEFT", 30, 0); r.name:SetWidth(200)
        r.rating = UI.Text(r, 12, false, UI.MUTED); r.rating:SetPoint("RIGHT"); r.rating:SetJustifyH("RIGHT"); r.rating:SetWidth(220)
        H.party[i] = r
    end
    H.partyNone = UI.Text(b, 12, false, UI.MUTED); H.partyNone:SetPoint("TOPLEFT", 0, -292)
    H.summary = UI.Button(b, "Run summary", nil, nil, 120, 26, function() if H.run and A.Tracker then A.Tracker.ShowSummary(H.run) end end, "confirmation")
    H.summary:SetPoint("BOTTOMLEFT")
    H.review = UI.Button(b, "Review group", nil, nil, 120, 26, function() if H.run then W.Open("players", { run = H.run.id }) end end)
    H.review:SetPoint("LEFT", H.summary, "RIGHT", 8, 0)
    H.journal = UI.Button(b, "Adventure Journal", nil, nil, 150, 26, function()
        local inst = H.run and A.Runs.Content(H.run); if inst then W.Open("journal", { instance = inst.id, tab = "history" }) end end)
    H.journal:SetPoint("LEFT", H.review, "RIGHT", 8, 0)
    H.empty = UI.Empty(host, W.CONTENT_W, W.CONTENT_H - 66, "diagTimeline"); H.empty:SetPoint("TOPLEFT", 0, -66); H.empty:Hide()
end

function H.Paint()
    local run = H.run
    H.detail:SetShown(run ~= nil)
    if not run then return end
    H.detail:SetTitle(run.name or "Run")
    local inst = A.Runs.Content(run)
    local k, req, _, extra = A.Runs.Progress(run)
    H.dState2:SetText(StateText(run) .. " · " .. UI.Date(run.started) .. " · " .. UI.Plain(CharName(run.char)))
    H.bar:SetValue(req > 0 and k / req or 0, run.state == "complete" and UI.GREEN or UI.GOLD)
    H.stats.time:SetValue(UI.Duration(A.Runs.Elapsed(run)))
    H.stats.gold:SetValue(UI.Money(run.gold))
    H.stats.deaths:SetValue((run.deaths == 0 and "None" or (run.deaths .. " (yours)")) .. ((run.groupDeaths or 0) > 0 and (" · " .. run.groupDeaths .. " group") or ""))
    H.stats.xp:SetValue(run.xpKnown and tostring(run.xp) or "Not recorded")
    -- Two lines, not one per boss: what fell (with the time into the run) and what did not.
    local down, left = {}, {}
    if inst then
        for _, boss in ipairs(inst.bosses) do
            local kill = run.kills[boss.key]
            if kill then down[#down + 1] = boss.name .. (kill.t and run.started and (" " .. UI.Duration(kill.t - run.started)) or "")
            elseif not (boss.optional or boss.rare) then left[#left + 1] = boss.name end
        end
    else
        for _, kill in pairs(run.kills) do down[#down + 1] = kill.name or "?" end
    end
    local text
    if #down == 0 and #left == 0 then text = "The boss list for this instance is not in the reference; no kills were recorded."
    else
        text = "Defeated (" .. #down .. "): " .. (#down > 0 and table.concat(down, ", ") or "none")
        if #left > 0 then text = text .. "\nNot defeated (" .. #left .. "): " .. table.concat(left, ", ") end
    end
    UI.Set(H.bosses, text)
    local mine = {}
    for _, e in ipairs(run.loot) do if e.self then mine[#mine + 1] = e end end
    for i, ic in ipairs(H.loot) do local e = mine[i]; ic:SetShown(e ~= nil); if e then ic:SetItem(e.item, e.count) end end
    H.lootNone:SetShown(#mine == 0); H.lootNone:SetText(#run.loot > 0 and ("No items for you · " .. #run.loot .. " seen in the group") or "No items recorded.")
    for i, r in ipairs(H.party) do
        local m = run.party[i]
        r:SetShown(m ~= nil)
        if m then
            r.badge:SetTexture(UI.ClassBadge(m.class, true)); UI.Set(r.name, m.name or m.key); r.name:SetTextColor(unpack(UI.ClassColor(m.class)))
            local p = A.Players.Get(m.key)
            r.rating:SetText(p and p.rating and ("Your rating " .. p.rating .. "/5") or "Not rated")
        end
    end
    H.partyNone:SetShown(#run.party == 0); H.partyNone:SetText("No group members recorded (solo, or the group was not readable).")
    H.review:SetShown(#run.party > 0); H.journal:SetShown(inst ~= nil)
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
    H.chips:Set(chips)
    local runs = Filtered()
    local total = #A.Store.DB().runs
    H.count:SetText(#runs .. " of " .. total .. (total == 1 and " run" or " runs"))
    H.list:SetData(runs, "No runs match these filters. Remove a filter above.")
    if H.run then local keep = false; for _, r in ipairs(runs) do if r == H.run then keep = true end end; if not keep then H.run = nil end end
    H.run = H.run or runs[1]
    H.empty:SetShown(total == 0); H.list:SetShown(total > 0)
    if total == 0 then
        H.empty:Set("No runs recorded yet", "When you enter a party dungeon or raid, the tracker records bosses, time, gold, deaths, loot and your group. Finished runs appear here.",
            "Find a group", function() W.Open("groupFinder") end, "diagTimeline")
        H.detail:Hide()
        return
    end
    H.Paint()
end

W.Register("history", { label = "Run History", icon = "diagTimeline",
    tip = "Every run you recorded: search and filter, then open a run's bosses, loot, group and summary.",
    Build = Build,
    Shown = function(arg)
        if type(arg) == "table" and arg.run then H.run = A.Runs.ByID(arg.run) end
        if type(arg) == "table" and arg.instance then H.f = { instance = arg.instance } end
    end,
    Render = function() H.Refresh() end })
