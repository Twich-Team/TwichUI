-- Adventure Center: Player Journal. Your own private ratings, tags and notes about people you have grouped with, kept
-- on this computer for your account. Nothing is sent, shared, aggregated or acted on: no addon messages, no public
-- score, no automatic kicks or declines. People are matched by full name (and GUID when the client gives one), never
-- by a first name alone.
local R = TwichUI
local A = R.Adventure
local UI, W = A.UI, A.Window
local Pl, Store = A.Players, A.Store

local V = { scope = "all", text = "" }

local function ClassName(class)
    return class and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or class
end

-- Current party members, with or without a record. { key, name, class, guid, record? }
local function Party()
    local out = {}
    local n = GetNumGroupMembers and A.Ids.Plain(GetNumGroupMembers()) or 0
    local raid = IsInRaid and A.Ids.Plain(IsInRaid()) == true
    for i = raid and 1 or 2, math.min(type(n) == "number" and n or 0, 40) do
        local unit = raid and ("raid" .. i) or (i == 1 and "player" or "party" .. (i - 1))
        local who = A.Ids.Unit(unit)
        if who and not (UnitIsUnit and A.Ids.Plain(UnitIsUnit(unit, "player"))) then
            local found = Pl.Lookup(who.key, who.guid)
            local level = UnitLevel and A.Ids.Plain(UnitLevel(unit))
            out[#out + 1] = { key = found and found.key or who.key, who = who, record = found and found.record, level = type(level) == "number" and level > 0 and level or nil }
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
    local rows, empty
    if V.scope == "party" then rows, empty = Party(), "You are not in a group." end
    if V.scope == "run" then
        local run = V.run and A.Runs.ByID(V.run)
        rows, empty = RunParty(run), run and "Nobody else was recorded in this run." or "That run is no longer in your history."
    end
    if rows then
        local filtered, needle = {}, V.text:lower()
        for _, e in ipairs(rows) do
            local record = e.record
            if not V.tag or record and record.tags[V.tag] then
                local text = e.key .. " " .. (record and record.note or "")
                for tag in pairs(record and record.tags or {}) do text = text .. " " .. tag end
                if text:lower():find(needle, 1, true) then filtered[#filtered + 1] = e end
            end
        end
        return filtered, #rows > 0 and "Nobody matches these filters." or empty, #rows > 0
    end
    local list = Pl.List({ text = V.text, rated = V.scope == "rated" or nil, tag = V.tag })
    local out = {}
    for _, e in ipairs(list) do out[#out + 1] = { key = e.key, record = e.record } end
    local filtered = V.text ~= "" or V.tag or V.scope ~= "all"
    return out, filtered and "Nobody matches these filters." or "Your teammates appear here after a dungeon or raid. Leave a rating, add tags, or write a private note.", filtered
end

-- The record to edit, made on the first review of someone not yet in the journal.
local function Ensure(entry)
    if entry.record then return entry.record end
    local p, why = Pl.Ensure({ key = entry.key, name = entry.who and entry.who.name or entry.key, guid = entry.who and entry.who.guid, class = entry.who and entry.who.class })
    if not p and why == "full" then R.Print("Your Player Journal is full (%d people). Forget someone first.", Store.LIMITS.players)
    elseif not p and why == "identity" then R.Print("That name belongs to a different character in your Player Journal.") end
    entry.record = p
    return p
end

local function SetScope(scope)
    if V.note and V.note:HasFocus() then V.note:ClearFocus() end
    V.scope = scope
    for id, b in pairs(V.scopes) do b:Select(id == scope) end
    V.list.offset = 0
    W.Render({ scope = true })
end

local function ClearFilters()
    V.text, V.tag = "", nil
    V.search:SetText("")
    W.Render({ scope = true })
end

local function Build(host)
    local contentW = W.CONTENT_W
    local heading = UI.Text(host, 27, true); heading:SetPoint("TOPLEFT", 4, -4); heading:SetText("Player Journal")
    local privacy = UI.Text(host, 13, false, UI.MUTED); privacy:SetPoint("LEFT", heading, "RIGHT", 18, 0)
    privacy:SetText("Ratings, tags and notes are private.")

    V.search = UI.Edit(host, 0, 47, 248, "Search players, tags or notes", function(v) V.text = v or ""; W.Render({}) end)
    V.scopes = {}
    local scopes = { { "all", "Everyone", 96 }, { "rated", "Rated", 74 }, { "party", "Current group", 119 }, { "run", "This run", 93 } }
    local x = 262
    for _, s in ipairs(scopes) do
        local id = s[1]
        V.scopes[id] = UI.Segment(host, s[2], x, 47, s[3], function() SetScope(id) end)
        x = x + s[3] + 4
    end
    V.tagDrop = UI.Dropdown(host, contentW - 245, 47, 150, function() return V.tag or "Any tag" end, function()
        local e = { { text = "Any tag", checked = not V.tag, action = function() V.tag = nil; W.Render({}) end } }
        for _, tag in ipairs(Store.TAGS) do
            e[#e + 1] = { text = tag, checked = V.tag == tag, action = function() V.tag = tag; W.Render({}) end }
        end
        return e
    end, "Filter by tag")
    V.clearFilters = UI.Button(host, "Clear", contentW - 86, 47, 86, 26, ClearFilters)

    local listW, bodyY = 410, 89
    V.roster = UI.Card(host, "Your roster", "profiles"); V.roster:SetPoint("TOPLEFT", 0, -bodyY); V.roster:SetSize(listW, 480)
    V.list = UI.List(V.roster.body, 0, 0, listW - 24, W.CONTENT_H - bodyY - 47, { rowHeight = 55,
        build = function(row)
            row.badge = row:CreateTexture(nil, "ARTWORK"); row.badge:SetPoint("LEFT", 6, 0); row.badge:SetSize(37, 37)
            row.name = UI.Text(row, 15, true); row.name:SetPoint("TOPLEFT", 51, -7); row.name:SetWidth(174)
            row.class = UI.Text(row, 12, false, UI.MUTED); row.class:SetPoint("BOTTOMLEFT", 47, 7); row.class:SetWidth(196)
            row.rating = UI.Stars(row, 13); row.rating:SetPoint("TOPLEFT", 228, -9)
            row.seen = UI.Text(row, 12, false, UI.MUTED); row.seen:SetPoint("BOTTOMLEFT", 228, 8); row.seen:SetWidth(137)
            UI.Tip(row, function(self) return self.data and self.data.key end, function(self)
                local p = self.data and self.data.record
                if not p then return "Available in this group." end
                local tags = {}
                for tag in pairs(p.tags) do tags[#tags + 1] = tag end
                table.sort(tags)
                return (p.rating and ("Your rating " .. p.rating .. "/5") or "Unrated") .. (#tags > 0 and ("\n" .. table.concat(tags, ", ")) or "")
            end)
        end,
        paint = function(row, e)
            local p = e.record
            UI.Set(row.name, e.key)
            local class = p and p.class or e.who and e.who.class
            row.name:SetTextColor(unpack(UI.ClassColor(class)))
            row.badge:SetTexture(UI.ClassBadge(class, true) or (UI.Art and UI.Art("players", 32)))
            local meta = ClassName(class)
            if e.level then meta = "Level " .. e.level .. (meta and (" " .. meta) or "") end
            if p then meta = (meta and (meta .. " · ") or "") .. #p.runs .. (#p.runs == 1 and " run" or " runs")
            elseif e.late then meta = (meta and (meta .. " · ") or "") .. "joined late" end
            UI.Set(row.class, meta or "Character details unavailable")
            row.rating:SetRating(p and p.rating)
            row.seen:SetText(p and (p.seen or p.t) and ("Seen " .. UI.Ago(p.seen or p.t)) or "New teammate")
        end,
        selected = function(e) return V.selected == e.key end,
        click = function(e)
            if V.note:HasFocus() then V.note:ClearFocus() end
            V.selected, V.confirmForget = e.key, nil
            W.Render({ selected = true })
        end })

    local dw = contentW - listW - 14
    local d = CreateFrame("Frame", nil, host); d:SetPoint("TOPLEFT", listW + 14, -bodyY); d:SetSize(dw, W.CONTENT_H - bodyY); V.detail = d
    local hero = UI.Panel(d, "chestnut"); hero:SetPoint("TOPLEFT"); hero:SetSize(dw, 134)
    V.heroArt = UI.Banner(hero); V.heroArt:SetPoint("TOPLEFT", dw * .39, -4); V.heroArt:SetPoint("BOTTOMRIGHT", -4, 4)
    local shade = R.Look.Solid(hero, "ARTWORK", { .10, .062, .043 }, .53)
    shade:SetDrawLayer("ARTWORK", 2); shade:SetAllPoints(V.heroArt)
    V.badge = hero:CreateTexture(nil, "OVERLAY"); V.badge:SetPoint("TOPLEFT", 13, -17); V.badge:SetSize(98, 98)
    V.name = UI.Text(hero, 29, true, nil, true); V.name:SetDrawLayer("OVERLAY", 3); V.name:SetPoint("TOPLEFT", 125, -17); V.name:SetSize(dw - 139, 58); V.name:SetJustifyV("TOP")
    V.meta = UI.Text(hero, 13, false, UI.IVORY, true); V.meta:SetDrawLayer("OVERLAY", 3); V.meta:SetPoint("TOPLEFT", 127, -78); V.meta:SetSize(dw - 142, 29); V.meta:SetJustifyV("TOP")

    local review = UI.Card(d, "Private review", "profiles", nil, nil, true); review:SetPoint("TOPLEFT", 0, -145); review:SetSize(dw, 244)
    local form = review.body
    local ratingLabel = UI.Text(form, 14, true, UI.GOLD); ratingLabel:SetPoint("TOPLEFT", 1, -3); ratingLabel:SetText("Your rating")
    V.stars = UI.Stars(form, 23, function(i)
        local e = V.entry
        local p = e and Ensure(e)
        if p then Pl.Review(e.key, p.rating ~= i and i or nil) end
    end)
    V.stars:SetPoint("LEFT", ratingLabel, "RIGHT", 10, 0)
    for i, star in ipairs(V.stars.stars) do
        UI.Tip(star, "Rate " .. i .. " out of 5", "Click the same rating again to clear it. Only you can see your rating.")
    end
    V.clear = UI.Button(form, "Clear review", nil, nil, 104, 25, function() if V.entry and V.entry.record then Pl.Clear(V.entry.key) end end)
    V.clear:SetPoint("TOPRIGHT", -120, 1)
    UI.Tip(V.clear, "Clear review", "Removes your rating, tags and note. Shared runs are kept.")
    V.forget = UI.Button(form, "Forget player", nil, nil, 112, 25, function()
        local e = V.entry
        if not (e and e.record) then return end
        if V.confirmForget ~= e.key then V.confirmForget = e.key; V.forget:SetText("Confirm forget"); return end
        V.confirmForget = nil; V.forget:SetText("Forget player")
        Pl.Forget(e.key); V.selected, V.entry = nil, nil
    end, "danger")
    V.forget:SetPoint("TOPRIGHT", 0, 1)
    UI.Tip(V.forget, "Forget this player", "Removes their record and review from your Player Journal. Click twice to confirm.")

    local tagLabel = UI.Text(form, 13, true, UI.GOLD); tagLabel:SetPoint("TOPLEFT", 1, -31); tagLabel:SetText("Tags")
    V.tags = {}
    local tagW = (dw - 24 - 24) / 5
    for i, tag in ipairs(Store.TAGS) do
        local b = UI.Segment(form, tag, ((i - 1) % 5) * (tagW + 6), 51 + math.floor((i - 1) / 5) * 30, tagW, function()
            local e = V.entry
            local p = e and Ensure(e)
            if not p then return end
            local tags = {}
            for t in pairs(p.tags) do tags[t] = true end
            tags[tag] = not tags[tag] or nil
            Pl.Review(e.key, p.rating, tags)
        end)
        V.tags[tag] = b
    end
    local noteLabel = UI.Text(form, 13, true, UI.GOLD); noteLabel:SetPoint("TOPLEFT", 1, -119); noteLabel:SetText("Private note")
    V.note = UI.Edit(form, 0, 139, dw - 24, "Write a note for yourself", nil, false, Store.LIMITS.note)
    V.note:SetHeight(52); V.note:SetMultiLine(true); V.note:SetTextInsets(8, 8, 5, 5)
    V.note:HookScript("OnEditFocusGained", function(self) self.entry = V.entry end)
    V.note:HookScript("OnEditFocusLost", function(self)
        local e = self.entry
        self.entry = nil
        if not e then return end
        local note = self:GetText() or ""
        local p = e.record
        if (p and p.note or "") ~= note then
            p = Ensure(e)
            if p then Pl.Review(e.key, p.rating, nil, note) end
        end
    end)
    UI.Tip(V.note, "Private note", "Press Enter or click outside the field to save your note.")

    V.log = UI.Card(d, "Shared adventures", "diagTimeline", "Run History", function()
        if V.scope == "run" and V.run then W.Open("history", { run = V.run }) else W.Open("history") end
    end)
    V.log:SetPoint("TOPLEFT", 0, -401); V.log:SetSize(dw, 181)
    V.runs = UI.List(V.log.body, 0, 0, dw - 24, 152, { rowHeight = 32,
        build = function(row)
            row.art = row:CreateTexture(nil, "ARTWORK"); row.art:SetSize(24, 24); row.art:SetPoint("LEFT", 6, 0)
            row.name = UI.Text(row, 14, true); row.name:SetPoint("LEFT", 38, 0); row.name:SetWidth(dw - 250)
            row.state = UI.Text(row, 12, false, UI.MUTED); row.state:SetPoint("RIGHT", -102, 0); row.state:SetJustifyH("RIGHT"); row.state:SetWidth(100)
            row.when = UI.Text(row, 12, false, UI.MUTED); row.when:SetPoint("RIGHT", -12, 0); row.when:SetJustifyH("RIGHT"); row.when:SetWidth(84)
            UI.Tip(row, function(self) return self.data and self.data.name end, "Open the run record while it is available in Run History.")
        end,
        paint = function(row, r)
            UI.SetInstanceIcon(row.art, A.Content.Instance(r.instance))
            row.when:SetText(UI.Date(r.t)); UI.Set(row.name, r.name)
            row.state:SetText(r.state == "complete" and "Complete" or r.state == "partial" and "Partial" or r.state == "abandoned" and "Left early" or "In progress")
        end,
        click = function(r)
            if A.Runs.ByID(r.id) then W.Open("history", { run = r.id })
            else R.Print("This shared run has aged out of Run History.") end
        end })

    V.emptyCard = UI.Panel(host, "walnut"); V.emptyCard:SetPoint("TOPLEFT", 0, -bodyY); V.emptyCard:SetSize(contentW, 274)
    V.emptyArt = UI.Banner(V.emptyCard); V.emptyArt:SetPoint("TOPLEFT", contentW * .52, -4); V.emptyArt:SetPoint("BOTTOMRIGHT", -4, 4)
    V.empty = UI.Empty(V.emptyCard, contentW * .53, 245, "profiles"); V.empty:SetPoint("TOPLEFT", 7, -7)
end

local function Render()
    local rows, empty, filtered = Rows()
    local hasRows = #rows > 0
    V.roster:SetShown(hasRows); V.detail:SetShown(hasRows); V.emptyCard:SetShown(not hasRows)
    V.scopes.run:SetShown(V.run ~= nil); V.tagDrop:Refresh()
    V.clearFilters:SetEnabled(V.text ~= "" or V.tag ~= nil)
    for id, b in pairs(V.scopes) do b:Select(id == V.scope) end
    if not hasRows then
        if V.note:HasFocus() then V.note:ClearFocus() end
        V.entry = nil
        local heading, label, action
        if filtered then
            heading, label, action = "No matching players", "Show everyone", function() ClearFilters(); SetScope("all") end
        elseif V.scope == "party" then
            heading, label, action = "Your group is empty", "Find a group", function() W.Open("groupFinder") end
        elseif V.scope == "run" then
            heading, label, action = "No party to review", "Open Run History", function() W.Open("history") end
        else
            heading, label, action = "Your story starts here", "Find a group", function() W.Open("groupFinder") end
        end
        V.emptyArt:SetInstance(nil)
        V.emptyArt:SetTexture(UI.Scene("players"))
        V.empty:Set(heading, empty, label, action)
        local emblem = UI.Art("players", 64)
        if emblem then V.empty.icon:SetTexture(emblem) end
        return
    end

    -- Keep the chosen player if still visible. A filter never edits a player hidden by that filter.
    local entry
    for _, e in ipairs(rows) do if e.key == V.selected then entry = e; break end end
    entry = entry or rows[1]
    if V.entry and V.entry.key ~= entry.key and V.note:HasFocus() then V.note:ClearFocus() end
    V.selected, V.entry = entry.key, entry
    V.roster:SetTitle(V.scope == "party" and "Current group" or V.scope == "run" and "This run" or "Your roster")
    V.list:SetData(rows)
    local rowCount = math.min(#rows, V.list.visible)
    V.roster:SetHeight(52 + rowCount * 55); V.list:SetHeight(5 + rowCount * 55)
    local p = entry.record
    local class = p and p.class or entry.who and entry.who.class
    local last = p and p.runs[#p.runs]
    V.heroArt:SetInstance(last and A.Content.Instance(last.instance) or nil)
    if not last then V.heroArt:SetTexture(UI.Scene("players")) end
    V.badge:SetTexture(UI.ClassBadge(class) or UI.Art("players", 64))
    UI.Set(V.name, entry.key)
    V.name:SetTextColor(unpack(UI.ClassColor(class)))
    local meta = {}
    if class or entry.level then meta[#meta + 1] = (entry.level and ("Level " .. entry.level .. " ") or "") .. (ClassName(class) or "") end
    if p then
        meta[#meta + 1] = #p.runs .. (#p.runs == 1 and " run together" or " runs together")
        if p.seen or p.t then meta[#meta + 1] = "seen " .. UI.Ago(p.seen or p.t) end
    else meta[#meta + 1] = entry.late and "Joined late" or "New teammate" end
    UI.Set(V.meta, table.concat(meta, " · "))
    V.stars:SetRating(p and p.rating)
    for tag, b in pairs(V.tags) do b:Select(p and p.tags[tag] == true) end
    if not V.note:HasFocus() then V.note:SetText(p and p.note or "") end
    V.clear:SetEnabled(p ~= nil and (p.rating ~= nil or next(p.tags) ~= nil or p.note ~= nil))
    V.forget:SetEnabled(p ~= nil)
    if V.confirmForget ~= entry.key then V.forget:SetText("Forget player") end
    local runs = {}
    if p then for i = #p.runs, 1, -1 do runs[#runs + 1] = p.runs[i] end end
    V.log:SetHeight(#runs > 0 and (50 + math.min(#runs, V.runs.visible) * 32) or 91)
    V.runs:SetHeight(#runs > 0 and (4 + math.min(#runs, V.runs.visible) * 32) or 45)
    V.runs:SetData(runs, "No finished adventures together yet.")
end

W.Register("players", { label = "Player Journal", icon = "profiles",
    tip = "Your private Player Journal: ratings, tags and notes on people you have grouped with. Never shared.",
    Build = Build, Render = Render,
    Shown = function(arg)
        if type(arg) == "table" and arg.run then
            local party = arg.key and RunParty(A.Runs.ByID(arg.run)) or {}
            local key
            for _, entry in ipairs(party) do if entry.who and entry.who.key == arg.key then key = entry.key; break end end
            V.scope, V.run, V.selected, V.text, V.tag = "run", arg.run, key, "", nil
            V.search:SetText(""); V.list.offset = 0
        elseif type(arg) == "table" and arg.key then
            V.scope, V.run, V.selected, V.text, V.tag = "all", nil, arg.key, "", nil
            V.search:SetText(""); V.list.offset = 0
        elseif V.scope == "run" then V.scope, V.run = "all", nil
        elseif not V.opened and #Party() > 0 then V.scope = "party" end
        V.opened = true
    end,
    Hidden = function()
        if V.note:HasFocus() then V.note:ClearFocus() end
        V.confirmForget = nil
    end })
