-- Adventure Center: run recommendations, each with its reasons. Evidence only: your level against the instance's range,
-- your faction against where its entrance and quests are, wishlist drops (reference or observed), unfinished quests in
-- your own quest log under the instance's header, reference quests for your level and side, reputation you can still
-- raise for a reward, and your own run history. A brand-new character still gets suggestions: level and faction are
-- evidence. An instance with no reason is not recommended; a group listing never claims an activity the client did not
-- give it (Group Finder badges read the listing's own activity IDs).
local R = TwichUI
local A = R.Adventure or {}
R.Adventure = A
local Rc = {}
A.Recommend = Rc
local Content, Loot, Ids, Store = A.Content, A.Loot, A.Ids, A.Store
local Plain = Ids.Plain

local questCache, repCache
function Rc.Invalidate(what)
    if what == nil or what == "quests" then questCache = nil end
    if what == nil or what == "reputation" then repCache = nil end
end

-- header (normalized) -> { count, complete }
local function Quests()
    if questCache then return questCache end
    questCache = {}
    local CQ = C_QuestLog
    if not (CQ and CQ.GetNumQuestLogEntries and CQ.GetInfo) then questCache.unavailable = true; return questCache end
    local n = Plain(CQ.GetNumQuestLogEntries())
    if type(n) ~= "number" then questCache.unavailable = true; return questCache end
    local header
    for i = 1, math.min(n, 200) do
        local info = Plain(CQ.GetInfo(i))
        if type(info) == "table" then
            if Plain(info.isHeader) then header = Content.Normalize(Plain(info.title))
            elseif header then
                local t = questCache[header]
                if not t then t = { count = 0, complete = 0, titles = {} }; questCache[header] = t end
                t.count = t.count + 1
                local id = Plain(info.questID)
                if type(id) == "number" and CQ.IsComplete and Plain(CQ.IsComplete(id)) == true then t.complete = t.complete + 1 end
                local title = Plain(info.title)
                if type(title) == "string" and #t.titles < 6 then t.titles[#t.titles + 1] = title end
            end
        end
    end
    return questCache
end
Rc.Quests = Quests

local STANDING = { [4] = "Neutral", [5] = "Friendly", [6] = "Honored", [7] = "Revered", [8] = "Exalted" }
Rc.STANDING = STANDING
function Rc.Standing(faction)
    repCache = repCache or {}
    if repCache[faction] ~= nil then return repCache[faction] or nil end
    local fn = C_Reputation and C_Reputation.GetFactionDataByID
    local standing = nil
    if type(fn) == "function" then
        local ok, data = pcall(fn, faction)
        data = ok and Plain(data) or nil
        if type(data) == "table" then standing = Plain(data.reaction) end
    end
    repCache[faction] = type(standing) == "number" and standing or false
    return repCache[faction] or nil
end

local function Level()
    local l = Plain(UnitLevel and UnitLevel("player"))
    return type(l) == "number" and l or nil
end
Rc.Level = Level
function Rc.Side()
    local side = Plain(UnitFactionGroup and UnitFactionGroup("player"))
    return (side == "Horde" or side == "Alliance") and side or nil
end

-- Reference quests the character could take for this instance: right side, level in reach. Returns count, best quest.
function Rc.ReferenceQuests(inst, level, side)
    local n, first = 0, nil
    for _, q in ipairs(inst.quests or {}) do
        local sideOK = not q.side or not side or q.side == side or q.side == "Both"
        local levelOK = not level or ((q.min or (q.level and q.level - 8) or 0) <= level and (not q.level or q.level >= level - 6))
        if sideOK and levelOK then n = n + 1; first = first or q end
    end
    return n, first
end

-- One instance's reasons: { instance, score, wish, quests, rep = { ... }, reasons = { text, ... }, fits, level }
function Rc.For(inst)
    local entry = { instance = inst, score = 0, reasons = {}, rep = {} }
    local level, side = Level(), Rc.Side()
    entry.level = level
    -- Level first: it is the one piece of evidence every character has.
    if level and inst.levels then
        local lo, hi = inst.levels[1], inst.levels[2]
        if level >= lo and level <= hi then
            entry.fits = "in"
            entry.score = entry.score + 4 + (level - lo <= (hi - lo) / 2 and 1 or 0)
            entry.reasons[#entry.reasons + 1] = "Suits level " .. level .. " (" .. lo .. (hi > lo and ("–" .. hi) or "") .. ")"
        elseif level >= lo - 2 and level < lo then
            entry.fits = "soon"
            entry.score = entry.score + 2
            entry.reasons[#entry.reasons + 1] = "Opens up soon: suggested from level " .. lo
        elseif level > hi and level <= hi + 3 then
            entry.fits = "past"
            entry.score = entry.score + 1
            entry.reasons[#entry.reasons + 1] = "Slightly below your level (" .. lo .. "–" .. hi .. ")"
        end
    end
    entry.fits = entry.fits or false
    if side and inst.side and inst.side ~= side then
        entry.farSide = true
        entry.score = entry.score - 3
        entry.reasons[#entry.reasons + 1] = "Entrance and quests favour the " .. inst.side
    end
    local wish = Loot.WishedCount(inst.id)
    entry.wish = wish
    if wish > 0 then
        entry.score = entry.score + wish * 3
        entry.reasons[#entry.reasons + 1] = wish == 1 and "1 wishlist item drops here" or wish .. " wishlist items drop here"
    end
    local q = Quests()[Content.Normalize(inst.name)]
    if q and q.count > q.complete then
        local open = q.count - q.complete
        entry.quests = open
        entry.score = entry.score + open * 2
        entry.reasons[#entry.reasons + 1] = open == 1 and "1 unfinished quest in your log" or open .. " unfinished quests in your log"
    elseif entry.fits then
        local n = Rc.ReferenceQuests(inst, level, side)
        if n > 0 then
            entry.refQuests = n
            entry.score = entry.score + 1
            entry.reasons[#entry.reasons + 1] = n == 1 and "1 reference quest for your level" or n .. " reference quests for your level"
        end
    end
    for _, rep in ipairs(Content.REPUTATION) do
        for _, id in ipairs(rep.instances) do
            if id == inst.id or id == inst.instance then
                local standing = Rc.Standing(rep.faction)
                for _, reward in ipairs(rep.rewards) do
                    if standing and standing < reward.standing then
                        entry.rep[#entry.rep + 1] = { faction = rep.name, reward = reward.name, standing = reward.standing, item = reward.item }
                        entry.score = entry.score + 1
                        entry.reasons[#entry.reasons + 1] = rep.name .. ": " .. (STANDING[reward.standing] or "?") .. " unlocks " .. reward.name
                    end
                end
            end
        end
    end
    local runs = A.Runs.History and A.Runs.History({ instance = inst.id }, 50) or {}
    entry.runs = #runs
    if #runs == 0 and entry.fits == "in" then entry.reasons[#entry.reasons + 1] = "Not run yet on this account" end
    if A.Runs.lockouts and A.Runs.lockouts[inst.name] then
        entry.saved = true
        entry.reasons[#entry.reasons + 1] = "You are saved to this raid"
        entry.score = entry.score - 4
    end
    return entry
end

-- Whether a reason is evidence of value (not only a warning such as "saved" or "favours the other side").
local function Valuable(entry)
    return entry.fits or entry.wish > 0 or entry.quests or #entry.rep > 0
end

-- The strongest recommendations, best first. Only instances with at least one evidence-based reason.
function Rc.Top(limit)
    local out = {}
    local level = Level()
    for _, inst in ipairs(Content.All()) do
        local entry = Rc.For(inst)
        local reachable = not level or not inst.levels or level >= inst.levels[1] - 5
        if entry.score > 0 and Valuable(entry) and reachable then out[#out + 1] = entry end
    end
    table.sort(out, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return a.instance.name < b.instance.name
    end)
    while limit and #out > limit do table.remove(out) end
    return out
end

-- Group Finder: the reference entry for a listed activity, by the client's map ID, else by its exact name.
function Rc.ForActivity(activity)
    if type(activity) ~= "table" then return nil end
    return (activity.mapID and Content.ForInstance(activity.mapID)) or Content.ForName(activity.name)
end
-- Signals for one Group Finder row: { wish = n, names = { ... } } from the listing's own activities only.
function Rc.RowSignals(row, activities)
    if type(row) ~= "table" or type(row.activities) ~= "table" then return nil end
    local wish, seen = 0, {}
    for i, id in ipairs(row.activities) do
        local activity
        for _, a in ipairs(activities or {}) do if a.id == id then activity = a break end end
        activity = activity or { name = row.activityNames and row.activityNames[i] }
        local inst = Rc.ForActivity(activity)
        if inst and not seen[inst.id] then
            seen[inst.id] = true
            wish = wish + Loot.WishedCount(inst.id)
        end
    end
    return { wish = wish }
end

-- Group Finder row badges (each opt-in): { wish = "3", met = "4/5" | "Met ×2" | "Name match?", tip = text }.
-- Only your own records; nothing about a listing is claimed beyond its own activities and its leader's exact name.
function A.Badges(row, players, activities)
    local Store, Players = A.Store, A.Players
    if type(row) ~= "table" then return nil end
    local out, tip = {}, {}
    if Store.Get("badgeWishlist") then
        local s = Rc.RowSignals(row, activities)
        if s and s.wish > 0 then
            out.wish = tostring(s.wish)
            tip[#tip + 1] = s.wish == 1 and "1 item on your wishlist drops in this dungeon." or s.wish .. " items on your wishlist drop in this dungeon."
        end
    end
    if Store.Get("badgeRating") and type(row.leader) == "string" then
        local found = Players.Lookup(row.leader, nil)
        if found and found.record then
            local who = players and "You have met this player" or "You have met this group's leader"
            if found.rating then
                out.met = found.rating .. "/5"
                tip[#tip + 1] = who .. ": your private rating " .. found.rating .. "/5, " .. found.runs .. (found.runs == 1 and " run" or " runs") .. " together."
            else
                out.met = "Met ×" .. found.runs
                tip[#tip + 1] = who .. ": " .. found.runs .. (found.runs == 1 and " run" or " runs") .. " together, not rated."
            end
            if found.record.note then tip[#tip + 1] = "Your note: " .. found.record.note end
        elseif found and found.how == "ambiguous" then
            out.met = "Name match?"
            tip[#tip + 1] = "This name matches " .. #found.possible .. " people in your Player Journal. The listing does not say which, so no rating is shown."
        end
    end
    if not out.wish and not out.met then return nil end
    tip[#tip + 1] = "From your private Adventure Center records. Never shared."
    out.tip = table.concat(tip, "\n")
    return out
end
