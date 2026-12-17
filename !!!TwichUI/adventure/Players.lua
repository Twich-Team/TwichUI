-- Adventure Center: the Player Journal. Private, account-wide notes about people you have grouped with: a 1-5 rating,
-- tags, a note, and the runs you shared. It is never sent anywhere (no addon channel, no chat, no setups or backups:
-- its saved variable's name starts with "TwichUI"), never aggregated, and never acts on anyone: no kick, no decline.
-- A bare name is matched only when it cannot mean two people (Ids.Find); otherwise it is shown as a possible match.
local R = TwichUI
local A = R.Adventure or {}
R.Adventure = A
local P = {}
A.Players = P
local Store, Ids = A.Store, A.Ids

P.version = 0
local function Changed() P.version = P.version + 1; Ids.Invalidate(); if A.Changed then A.Changed("players") end end

local function Count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end

-- Makes (or finds) the record for a full identity. who: { key, name, guid?, class? }.
function P.Ensure(who)
    if type(who) ~= "table" or type(who.key) ~= "string" then return nil end
    local db = Store.DB()
    local p = db.players[who.key]
    if p and p.guid and who.guid and p.guid ~= who.guid then return nil, "identity" end
    if not p then
        if Count(db.players) >= Store.LIMITS.players then return nil, "full" end
        p = { name = who.name or who.key, tags = {}, runs = {}, t = time() }
        db.players[who.key] = p
        Ids.Invalidate()
    end
    if who.guid and not p.guid then p.guid = who.guid end
    if who.class then p.class = who.class end
    return p
end

function P.Get(key) return Store.DB().players[key] end

-- rating: 1-5 or nil (clears). tags: set. note: text or nil.
function P.Review(key, rating, tags, note)
    local p = P.Get(key)
    if not p then return false, "Unknown player." end
    if rating ~= nil and not (type(rating) == "number" and rating % 1 == 0 and rating >= 1 and rating <= 5) then return false, "Rate from 1 to 5 stars." end
    p.rating = rating
    if tags ~= nil then p.tags = Store.CleanTags(tags) end
    if note ~= nil then
        note = type(note) == "string" and note:gsub("[%c]", " "):sub(1, Store.LIMITS.note) or nil
        p.note = note ~= "" and note or nil
    end
    p.updated = time()
    Changed()
    return true
end
function P.Clear(key)
    local p = P.Get(key)
    if not p then return false end
    p.rating, p.tags, p.note, p.updated = nil, {}, nil, time()
    Changed()
    return true
end
-- Removes the whole record (the player's own data: only on an explicit click).
function P.Forget(key)
    local db = Store.DB()
    if not db.players[key] then return false end
    db.players[key] = nil
    Changed()
    return true
end

-- Every party member of a finished run gets a "runs together" line (bounded), so history survives run retention.
function P.RecordRun(run)
    if type(run) ~= "table" or type(run.party) ~= "table" then return end
    for _, member in ipairs(run.party) do
        local p = P.Ensure(member)
        if p then
            local found = false
            for _, r in ipairs(p.runs) do if r.id == run.id then found = true; r.state = run.state end end
            if not found then
                table.insert(p.runs, { id = run.id, instance = run.content or run.instance, name = run.name, t = run.started,
                    seen = run.last or run.started, state = run.state })
                while #p.runs > Store.LIMITS.playerRuns do table.remove(p.runs, 1) end
            end
            p.seen = math.max(p.seen or 0, run.last or run.started)
        end
    end
    Changed()
end

function P.RemoveSharedRun(run)
    local changed
    for _, player in pairs(Store.DB().players) do
        local removed
        for i = #player.runs, 1, -1 do
            if player.runs[i].id == run.id then table.remove(player.runs, i); removed = true end
        end
        if removed then
            if player.seen == (run.last or run.started) then
                local latest
                for _, record in ipairs(player.runs) do latest = math.max(latest or 0, record.seen or record.t or 0) end
                player.seen = latest
            end
            changed = true
        end
    end
    if changed then Changed() end
end

-- For a name the client gave (a Group Finder leader, a party member): { record, key, how, rating, possible }.
function P.Lookup(name, guid)
    local p, key, how, list = Ids.Find(name, guid)
    if p then return { record = p, key = key, how = how, rating = p.rating, runs = #p.runs } end
    if how == "ambiguous" then return { how = "ambiguous", possible = list } end
    return nil
end

-- Sorted list for the Players page. filter: { text, rated = true, tag }.
function P.List(filter)
    filter = filter or {}
    local text = type(filter.text) == "string" and filter.text:lower() or ""
    local out = {}
    for key, p in pairs(Store.DB().players) do
        local ok = true
        if filter.rated and not p.rating then ok = false end
        if ok and filter.tag and not p.tags[filter.tag] then ok = false end
        if ok and text ~= "" then
            local hay = key .. " " .. (p.note or "")
            for tag in pairs(p.tags) do hay = hay .. " " .. tag end
            if not hay:lower():find(text, 1, true) then ok = false end
        end
        if ok then out[#out + 1] = { key = key, record = p } end
    end
    table.sort(out, function(a, b)
        local as, bs = a.record.seen or a.record.t or 0, b.record.seen or b.record.t or 0
        if as ~= bs then return as > bs end
        return a.key < b.key
    end)
    return out
end

-- Party members with a private rating, for the optional local note when a group forms. Never sent.
function P.PartyRatings()
    local out = {}
    local n = GetNumGroupMembers and Ids.Plain(GetNumGroupMembers()) or 0
    local raid = IsInRaid and Ids.Plain(IsInRaid()) == true
    for i = 1, math.min(type(n) == "number" and n or 0, 40) do
        local unit = raid and ("raid" .. i) or (i == 1 and "player" or "party" .. (i - 1))
        local who = Ids.Unit(unit)
        if who and not (UnitIsUnit and Ids.Plain(UnitIsUnit(unit, "player"))) then
            local found = P.Lookup(who.key, who.guid)
            if found and found.record then out[#out + 1] = { key = found.key, name = who.name, rating = found.rating, runs = found.runs } end
        end
    end
    return out
end
