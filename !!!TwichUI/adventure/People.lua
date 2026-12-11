-- Adventure Center: Player Journal. Your own private ratings, tags and notes about people you have grouped with, kept
-- on this computer for your account. Nothing is sent, shared, aggregated or acted on: no addon messages, no public
-- score, no automatic kicks or declines. People are matched by full name (and GUID when the client gives one), never
-- by a first name alone.
local R = TwichUI
local A = R.Adventure
local UI, W = A.UI, A.Window
local Pl, Store = A.Players, A.Store

local V = { scope = "all", text = "" }

local function ClassColor(class)
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    return c and { c.r, c.g, c.b } or UI.IVORY
end
local function ClassName(class)
    return class and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or class
end

-- Current party members, with or without a record. { key, name, class, guid, record? }
local function Party()
    local out = {}
    local n = GetNumGroupMembers and A.Ids.Plain(GetNumGroupMembers()) or 0
    local raid = IsInRaid and A.Ids.Plain(IsInRaid()) == true
    for i = 1, math.min(type(n) == "number" and n or 0, 40) do
        local unit = raid and ("raid" .. i) or (i == 1 and "player" or "party" .. (i - 1))
        local who = A.Ids.Unit(unit)
        if who and not (UnitIsUnit and A.Ids.Plain(UnitIsUnit(unit, "player"))) then
            local found = Pl.Lookup(who.key, who.guid)
            out[#out + 1] = { key = found and found.key or who.key, who = who, record = found and found.record }
        end
    end
    return out
end
local function RunParty(run)
    local out = {}
    for _, m in ipairs(run and run.party or {}) do
        local found = Pl.Lookup(m.key, m.guid)
        out[#out + 1] = { key = found and found.key or m.key, who = m, record = found and found.record, late = m.late }
    end
    return out
end

local function Rows()
    if V.scope == "party" then return Party(), "You are not in a group." end
    if V.scope == "run" then
        local run = V.run and A.Runs.ByID(V.run)
        return RunParty(run), run and "Nobody else was in this run." or "That run is no longer in your history."
    end
    local list = Pl.List({ text = V.text, rated = V.scope == "rated" or nil, tag = V.tag })
    local out = {}
    for _, e in ipairs(list) do out[#out + 1] = { key = e.key, record = e.record } end
    return out, (V.text ~= "" or V.tag or V.scope ~= "all") and "Nobody matches." or "Nobody yet. Everyone you finish a dungeon or raid with is added here, unrated, for you to review if you like."
end

-- The record to edit, made on the first review of someone not yet in the journal.
local function Ensure(entry)
    if entry.record then return entry.record end
    local p, why = Pl.Ensure({ key = entry.key, name = entry.who and entry.who.name or entry.key, guid = entry.who and entry.who.guid, class = entry.who and entry.who.class })
    if not p and why == "full" then R.Print("Your Player Journal is full (%d people). Forget someone first.", Store.LIMITS.players) end
    entry.record = p
    return p
end

local function SetScope(scope)
    V.scope = scope
    for id, b in pairs(V.scopes) do b:Select(id == scope) end
    V.list.offset = 0
    W.Render({ scope = true })
end

local function Build(host)
    V.search = UI.Edit(host, 0, 0, 240, "Search names, tags, notes", function(v) V.text = v or ""; if V.scope ~= "all" and V.scope ~= "rated" then SetScope("all") else W.Render({}) end end)
    V.scopes = {}
    local scopes = { { "all", "Everyone", 90 }, { "rated", "Rated", 70 }, { "party", "Current group", 116 }, { "run", "This run", 90 } }
    local x = 248
    for _, s in ipairs(scopes) do
        local id = s[1]
        V.scopes[id] = UI.Segment(host, s[2], x, 0, s[3], function() SetScope(id) end)
        x = x + s[3] + 4
    end
    V.tagDrop = UI.Dropdown(host, x + 4, 0, 150, function() return V.tag or "Any tag" end, function()
        local e = { { text = "Any tag", checked = V.tag == nil, action = function() V.tag = nil; W.Render({}) end } }
        for _, tag in ipairs(Store.TAGS) do e[#e + 1] = { text = tag, checked = V.tag == tag, action = function() V.tag = tag; if V.scope ~= "rated" then V.scope = "all" end; SetScope(V.scope) end } end
        return e
    end, "Tag")
    -- List
    local listW = 420
    local heads = { { "Player", 10 }, { "Rating", 210 }, { "Runs", 290 }, { "Last seen", 340 } }
    for _, h in ipairs(heads) do local t = UI.Text(host, 11, false, UI.GOLD); t:SetPoint("TOPLEFT", h[2], -36); t:SetText(h[1]:upper()) end
    V.list = UI.List(host, 0, 52, listW, W.CONTENT_H - 52, { rowHeight = 34,
        build = function(row)
            row.name = UI.Text(row, 14, true); row.name:SetPoint("TOPLEFT", 10, -3); row.name:SetWidth(196)
            row.class = UI.Text(row, 11, false, UI.MUTED); row.class:SetPoint("TOPLEFT", 10, -19); row.class:SetWidth(196)
            row.rating = UI.Text(row, 13); row.rating:SetPoint("LEFT", 210, 0); row.rating:SetWidth(76)
            row.runs = UI.Text(row, 12, false, UI.MUTED); row.runs:SetPoint("LEFT", 290, 0); row.runs:SetWidth(46)
            row.seen = UI.Text(row, 12, false, UI.MUTED); row.seen:SetPoint("LEFT", 340, 0); row.seen:SetWidth(70)
        end,
        paint = function(row, e)
            local p = e.record
            UI.Set(row.name, e.key)
            local class = p and p.class or e.who and e.who.class
            row.name:SetTextColor(unpack(ClassColor(class)))
            local extra = {}
            if class then extra[#extra + 1] = ClassName(class) end
            if e.late then extra[#extra + 1] = "joined late" end
            if not p then extra[#extra + 1] = "not in your journal yet" end
            if p and next(p.tags) then local n = 0; for _ in pairs(p.tags) do n = n + 1 end; extra[#extra + 1] = n .. (n == 1 and " tag" or " tags") end
            UI.Set(row.class, table.concat(extra, " · "))
            row.rating:SetText(p and p.rating and (p.rating .. "/5") or "—")
            row.rating:SetTextColor(unpack(p and p.rating and UI.GOLD or UI.MUTED))
            row.runs:SetText(p and tostring(#p.runs) or "0")
            row.seen:SetText(p and (p.seen or p.t) and UI.Ago(p.seen or p.t) or "—")
        end,
        selected = function(e) return V.selected == e.key end,
        click = function(e) V.selected = e.key; V.entry = e; V.confirmForget = nil; W.Render({ selected = true }) end })
    -- Detail
    local dx, dw = listW + 12, W.CONTENT_W - listW - 12
    local d = UI.Panel(host, "espresso"); d:SetPoint("TOPLEFT", dx, -36); d:SetSize(dw, W.CONTENT_H - 36); V.detail = d
    V.name = UI.Text(d, 21, true); V.name:SetPoint("TOPLEFT", 16, -12); V.name:SetSize(dw - 32, 26)
    V.meta = UI.Text(d, 12, false, UI.MUTED, true); V.meta:SetPoint("TOPLEFT", 16, -40); V.meta:SetSize(dw - 32, 30); V.meta:SetJustifyV("TOP")
    local label = UI.Text(d, 11, false, UI.GOLD); label:SetPoint("TOPLEFT", 16, -78); label:SetText("YOUR RATING")
    V.stars = UI.Stars(d, 22, function(i)
        local e = V.entry
        local p = e and Ensure(e)
        if not p then return end
        Pl.Review(e.key, p.rating ~= i and i or nil, nil, nil)
    end)
    V.stars:SetPoint("TOPLEFT", 16, -94)
    UI.Tip(V.stars.stars[1], "Rate", "Click a star to rate; click the same star again to remove the rating. Only you can see it.")
    local tagLabel = UI.Text(d, 11, false, UI.GOLD); tagLabel:SetPoint("TOPLEFT", 16, -132); tagLabel:SetText("TAGS")
    V.tags = {}
    for i, tag in ipairs(Store.TAGS) do
        local b = UI.Segment(d, tag, 16 + ((i - 1) % 3) * ((dw - 40) / 3 + 4), 148 + math.floor((i - 1) / 3) * 30, (dw - 40) / 3, function()
            local e = V.entry
            local p = e and Ensure(e)
            if not p then return end
            local tags = {}
            for t in pairs(p.tags) do tags[t] = true end
            tags[tag] = not tags[tag] or nil
            Pl.Review(e.key, p.rating, tags, nil)
        end)
        V.tags[tag] = b
    end
    local noteY = 148 + math.ceil(#Store.TAGS / 3) * 30 + 8
    local noteLabel = UI.Text(d, 11, false, UI.GOLD); noteLabel:SetPoint("TOPLEFT", 16, -noteY); noteLabel:SetText("PRIVATE NOTE")
    V.note = UI.Edit(d, 16, noteY + 16, dw - 32, "A note for yourself (Enter to save)", nil, false, Store.LIMITS.note)
    local function SaveNote()
        local e = V.entry
        if not e then return end
        local text = V.note:GetText() or ""
        local p = e.record
        if not p and text == "" then return end
        p = Ensure(e)
        if p and (p.note or "") ~= text then Pl.Review(e.key, p.rating, nil, text) end
    end
    V.note.onEnter = SaveNote; V.note:HookScript("OnEditFocusLost", SaveNote)
    V.clear = UI.Button(d, "Clear review", 16, noteY + 50, 120, 26, function() if V.entry and V.entry.record then Pl.Clear(V.entry.key) end end)
    UI.Tip(V.clear, "Clear review", "Removes your rating, tags and note. Shared runs stay.")
    V.forget = UI.Button(d, "Forget player", 142, noteY + 50, 130, 26, function()
        local e = V.entry
        if not (e and e.record) then return end
        if V.confirmForget ~= e.key then V.confirmForget = e.key; V.forget:SetText("Click to confirm"); return end
        V.confirmForget = nil; V.forget:SetText("Forget player")
        Pl.Forget(e.key); V.selected, V.entry = nil, nil
    end, "danger")
    UI.Tip(V.forget, "Forget this player", "Removes everything you have about them, including shared runs. Click twice.")
    local runsY = noteY + 90
    local runsLabel = UI.Text(d, 11, false, UI.GOLD); runsLabel:SetPoint("TOPLEFT", 16, -runsY); runsLabel:SetText("RUNS TOGETHER")
    V.runs = UI.List(d, 8, runsY + 16, dw - 16, W.CONTENT_H - 36 - runsY - 24, { rowHeight = 26,
        build = function(row)
            row.when = UI.Text(row, 12, false, UI.MUTED); row.when:SetPoint("LEFT", 8, 0); row.when:SetWidth(90)
            row.name = UI.Text(row, 13); row.name:SetPoint("LEFT", 100, 0); row.name:SetWidth(200)
            row.state = UI.Text(row, 12, false, UI.MUTED); row.state:SetPoint("LEFT", 306, 0); row.state:SetPoint("RIGHT", -8, 0)
        end,
        paint = function(row, r)
            row.when:SetText(UI.Date(r.t)); UI.Set(row.name, r.name)
            row.state:SetText(r.state == "complete" and "Complete" or r.state == "partial" and "Partial" or r.state == "abandoned" and "No bosses" or "In progress")
        end,
        click = function(r) local run = A.Runs.ByID(r.id); if run and A.Tracker then A.Tracker.ShowSummary(run) end end })
    V.none = UI.Text(d, 14, true, UI.MUTED, true); V.none:SetPoint("CENTER"); V.none:SetSize(dw - 60, 80); V.none:SetJustifyH("CENTER")
    V.private = UI.Text(d, 11, false, UI.MUTED, true); V.private:SetPoint("BOTTOMLEFT", 16, 8); V.private:SetSize(dw - 32, 14)
    V.private:SetText("Private to you. Never sent to other players or addons.")
end

local function Render()
    local rows, empty = Rows()
    V.list:SetData(rows, empty)
    V.scopes.run:SetShown(V.run ~= nil); V.tagDrop:Refresh()
    for id, b in pairs(V.scopes) do b:Select(id == V.scope) end
    -- Keep the selected entry fresh (records change underneath it).
    local entry
    for _, e in ipairs(rows) do if e.key == V.selected then entry = e end end
    if not entry and V.selected then
        local p = Pl.Get(V.selected)
        if p then entry = { key = V.selected, record = p } end
    end
    V.entry = entry
    local shown = entry ~= nil
    for _, region in ipairs({ V.name, V.meta, V.stars, V.note, V.clear, V.forget, V.runs }) do region:SetShown(shown) end
    for _, b in pairs(V.tags) do b:SetShown(shown) end
    V.none:SetShown(not shown)
    V.none:SetText(#rows > 0 and "Choose someone to rate them, tag them or write yourself a note." or "")
    if not shown then return end
    local p = entry.record
    UI.Set(V.name, entry.key)
    V.name:SetTextColor(unpack(ClassColor(p and p.class or entry.who and entry.who.class)))
    local meta = {}
    local class = p and p.class or entry.who and entry.who.class
    if class then meta[#meta + 1] = ClassName(class) end
    if p then
        meta[#meta + 1] = #p.runs .. (#p.runs == 1 and " run together" or " runs together")
        meta[#meta + 1] = "first met " .. UI.Date(p.t)
        local last = p.runs[#p.runs]
        if last and last.t then meta[#meta + 1] = "last run " .. UI.Date(last.t) .. " (" .. UI.Plain(last.name or "?") .. ")" end
        meta[#meta + 1] = p.guid and "matched by full name and character ID" or "matched by full name"
    else
        meta[#meta + 1] = "not in your journal yet: rating or tagging adds them"
    end
    UI.Set(V.meta, table.concat(meta, " · "))
    V.stars:SetRating(p and p.rating)
    for tag, b in pairs(V.tags) do b:Select(p and p.tags[tag] == true) end
    if not V.note:HasFocus() then V.note:SetText(p and p.note or "") end
    V.clear:SetEnabled(p ~= nil and (p.rating ~= nil or next(p.tags) ~= nil or p.note ~= nil))
    V.forget:SetEnabled(p ~= nil)
    if V.confirmForget ~= entry.key then V.forget:SetText("Forget player") end
    local runs = {}
    if p then for i = #p.runs, 1, -1 do runs[#runs + 1] = p.runs[i] end end
    V.runs:SetData(runs, "No finished runs together yet.")
end

W.Register("players", { label = "Player Journal", icon = "profiles",
    tip = "Your private Player Journal: ratings, tags and notes on people you have grouped with. Never shared.",
    Build = Build, Render = Render,
    Shown = function(arg)
        if type(arg) == "table" and arg.run then
            V.run = arg.run
            SetScope("run")
            local run = A.Runs.ByID(arg.run)
            local first = run and run.party[1]
            if first then V.selected = first.key end
        elseif type(arg) == "table" and arg.key then
            V.selected = arg.key; SetScope("all")
        elseif V.scope == "run" and not V.run then SetScope("all")
        elseif not V.opened and #Party() > 0 then SetScope("party") end   -- in a group: start with the people around you
        V.opened = true
    end })
