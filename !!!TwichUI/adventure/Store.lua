-- Adventure Center: saved records and preferences (docs/adventure-center.md).
--
-- TwichUIAdventureDB is account-wide gameplay data written by the player or observed in play. Its name starts with
-- "TwichUI", so configuration sharing, setups and backups never read, send or restore it:
--   { version = 1,
--     wishlist = { [itemID] = { t = added, note? } },                        -- account-wide, one list everywhere
--     players  = { ["Name-Realm"] = { name, realm, guid?, class?, rating?, tags = { tag = true }, note?, t, seen?,
--                                     runs = { { id, instance, name, t }, ... } } },   -- private; never sent
--     runs     = { { id, char, instance, name, kind, difficulty, started, ended?, last, state, bosses = {...},
--                    kills = { [bossKey] = { t, source } }, gold, deaths, loot = { { item, count, who, boss?, t } },
--                    party = { key, ... }, quests?, xp?, flags = {...} }, ... },        -- newest last, bounded
--     active   = { ["Name - Realm"] = runID },
--     observed = { encounters = { [encounterID] = { instance, name, t } }, drops = { [instance] = { [itemID] = { boss?, n, t } } } },
--     chars    = { ["Name - Realm"] = { bank = { t, items = { [itemID] = n }, partial? }, profile? } },
--     profiles = { [id] = { name, activity, role, items = { { item, count, need } } } },
--     route?   = { instance, floor, points = { { x, y, source, note? } } },  -- one private, explicitly saved route
--     nextRun  = n }
-- Preferences (tracker placement, badges, reminders) are configuration and live in TwichUIDB.ui.adventure, so profiles,
-- setups and own-settings backups carry them like every other preference.
local R = TwichUI
local A = R.Adventure or {}
R.Adventure = A
local S = {}
A.Store = S

S.VERSION = 1
S.LIMITS = {
    runs = 300, runDays = 400, runLoot = 120, runParty = 40, playerRuns = 30, players = 3000,
    wishlist = 600, profiles = 24, profileItems = 40, note = 400, tags = 8, tagLength = 24,
    drops = 2500, encounters = 600, bankItems = 2000, routePoints = 160, routeNote = 240,
}
S.TAGS = { "Reliable", "Great tank", "Great healer", "Great DPS", "Knows routes", "Patient", "Friendly", "Left early", "Unprepared", "Ninja loot" }

local function Now() return time and time() or 0 end
local function Int(v, low, high)
    if type(v) == "number" and v == v and v % 1 == 0 and v >= (low or 0) and v <= (high or 2 ^ 53) then return v end
end
S.Int = Int
local function Str(v, max)
    if type(v) == "string" and v ~= "" and not v:find("[%c]") then return v:sub(1, max or 120) end
end
S.Str = Str

function S.CharKey()
    local name = UnitName and UnitName("player") or nil
    local realm = GetRealmName and GetRealmName() or nil
    return (type(name) == "string" and name or "?") .. " - " .. (type(realm) == "string" and realm or "?")
end

---------------------------------------------------------------------------
-- Preferences (TwichUIDB.ui.adventure). Read through Get, written only through Set.
---------------------------------------------------------------------------
S.DEFAULTS = {
    trackerLayout = false, trackerBrokerLayout = false, trackerCustomLayout = false, trackerBrokerCustomLayout = false,
    trackerBrokerScale = 1, trackerBrokerOpacity = 40,
    trackerHoverOnly = false, trackerBrokerShown = true, trackerBrokerOutside = false, trackerBrokerRich = true,
    trackerShown = true,      -- the tracker appears in party dungeons and raids
    trackerCompact = false,
    trackerScale = 0.86,
    trackerOpacity = 60,
    trackerCustomLook = false,   -- draw the tracker's frame with the look chosen in Settings (TwichUIDB.ui.adventureTrackerLook)
    trackerStrata = "MEDIUM", trackerFont = "default", trackerTextScale = 100,
    trackerPadding = 8, trackerTextColorOn = false, trackerTextColor = "ffffffff",
    trackerFrameScale = 100,   -- percent size of the Quiet Forged frame's corners and rails
    trackerEmblem = true,
    trackerProgress = true,
    trackerHoverControls = false,
    trackerLocked = true,
    trackerX = false, trackerY = false,   -- false: the default place under the top centre
    routeMapWidth = 620, routeMapHeight = 420, routeMapScale = 1, routeMapOpacity = 75, routeMapFade = false, routeMapFadeDelay = 6,
    routeMapX = false, routeMapY = false, routeMapLocked = false, routeMapFollow = false,
    routeMapFollowFloor = true, routeAutoProgress = true,
    routeMapCompact = false, routeMapMiniWidth = 340, routeMapMiniHeight = 260,
    statTime = true, statGold = true, statDeaths = true, statWishlist = true, statLoot = true, statXP = false,
    statQuests = true, statWipes = true,
    summaryShown = true,      -- a compact summary card when a run ends
    reviewReminder = false,   -- a small "rate your group" nudge on the summary (opt-in)
    badgeWishlist = false,    -- Group Finder rows: wishlist drops for the listed dungeon (opt-in)
    badgeRating = false,      -- ... your private rating of a leader / solo player you have met (opt-in)
    badgeRecommend = true,    -- the recommendation strip above the Group Finder table
    ratingTooltips = false,   -- your private rating on the tooltip of a player in your Player Journal (opt-in, shown only to you)
}
-- The tracker's custom frame look (a MenuStyle look, saved apart as TwichUIDB.ui.adventureTrackerLook).
S.LOOK_DEFAULTS = {
    bgTexture = "solid", bgColor = "ff2b2117", bgOpacity = 60,
    borderTexture = "solid", borderColor = "ff8c6e38", borderOpacity = 95, borderSize = 1,
}
S.STRATA = { "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG", "TOOLTIP" }
S.STRATA_SET = {}
for _, name in ipairs(S.STRATA) do S.STRATA_SET[name] = true end
S.LIMITS_UI = { trackerScale = { 0.6, 1.6 }, trackerOpacity = { 0, 100 }, trackerTextScale = { 60, 160 }, trackerPadding = { 0, 32 }, trackerFrameScale = { 25, 150 }, trackerX = { -4000, 4000 }, trackerY = { -4000, 4000 },
    routeMapWidth = { 480, 960 }, routeMapHeight = { 340, 800 }, routeMapScale = { .65, 1.25 }, routeMapOpacity = { 0, 100 }, routeMapFadeDelay = { 1, 120 },
    routeMapX = { -4000, 4000 }, routeMapY = { -4000, 4000 },
    routeMapMiniWidth = { 270, 640 }, routeMapMiniHeight = { 180, 520 } }
function S.Valid(key, value)
    local d = S.DEFAULTS[key]
    if d == nil then return false end
    if key == "trackerLayout" or key == "trackerBrokerLayout" or key == "trackerCustomLayout" or key == "trackerBrokerCustomLayout" then
        return value == false or type(value) == "table"
    end
    if key == "trackerX" or key == "trackerY" or key == "routeMapX" or key == "routeMapY" then
        return value == false or type(value) == "number" and value == value and value >= S.LIMITS_UI[key][1] and value <= S.LIMITS_UI[key][2]
    end
    if key == "trackerScale" or key == "routeMapScale" or key == "trackerBrokerScale" then
        local bounds = S.LIMITS_UI[key] or S.LIMITS_UI.trackerScale
        return type(value) == "number" and value == value and value >= bounds[1] and value <= bounds[2]
    end
    if key == "trackerOpacity" or key == "trackerBrokerOpacity" then return Int(value, 0, 100) end
    if key == "trackerPadding" then return Int(value, 0, 32) end
    if key == "trackerFrameScale" then return Int(value, 25, 150) end
    if key == "trackerTextScale" then return Int(value, 60, 160) end
    if key == "trackerStrata" then return S.STRATA_SET[value] == true end
    if key == "trackerFont" then return Str(value, 120) ~= nil end
    if key == "trackerTextColor" then return type(value) == "string" and value:find("^%x%x%x%x%x%x%x%x$") ~= nil end
    if key == "routeMapWidth" or key == "routeMapHeight" or key == "routeMapMiniWidth" or key == "routeMapMiniHeight" or key == "routeMapOpacity" or key == "routeMapFadeDelay" then
        return Int(value, S.LIMITS_UI[key][1], S.LIMITS_UI[key][2])
    end
    return type(value) == type(d)
end
function S.Get(key)
    local ui = type(TwichUIDB) == "table" and TwichUIDB.ui
    local t = type(ui) == "table" and ui.adventure
    local value
    if type(t) == "table" then value = t[key] end
    if S.Valid(key, value) then return value end
    return S.DEFAULTS[key]
end
S.changed = {}
function S.OnChange(id, fn) S.changed[id] = fn end
function S.Set(key, value)
    if not S.Valid(key, value) or type(TwichUIDB) ~= "table" then return false end
    if type(TwichUIDB.ui) ~= "table" then TwichUIDB.ui = {} end
    if type(TwichUIDB.ui.adventure) ~= "table" then TwichUIDB.ui.adventure = {} end
    if TwichUIDB.ui.adventure[key] == value then return true end
    TwichUIDB.ui.adventure[key] = value
    for _, fn in pairs(S.changed) do pcall(fn, key, value) end
    return true
end

---------------------------------------------------------------------------
-- Records (TwichUIAdventureDB)
---------------------------------------------------------------------------
-- A save from a newer TwichUI is never rewritten: the session runs on a private, empty copy and hands the save back.
S.held = false
S.db = nil

local function Table(t, key)
    if type(t[key]) ~= "table" then t[key] = {} end
    return t[key]
end

local function CleanTags(tags)
    local out, n = {}, 0
    if type(tags) == "table" then
        for tag, on in pairs(tags) do
            local text = Str(tag, S.LIMITS.tagLength)
            if text and on == true and n < S.LIMITS.tags and not text:find("|", 1, true) then out[text] = true; n = n + 1 end
        end
    end
    return out
end
S.CleanTags = CleanTags

-- Each record is judged on its own: a bad record is dropped, its neighbours stay.
local function NormalizeRuns(db)
    local runs, keep = db.runs, {}
    for _, run in ipairs(runs) do
        if type(run) == "table" and Int(run.id, 1) and Int(run.instance, 0) and Int(run.started, 0) and Str(run.char, 120) then
            run.bosses = type(run.bosses) == "table" and run.bosses or {}
            run.kills = type(run.kills) == "table" and run.kills or {}
            run.loot = type(run.loot) == "table" and run.loot or {}
            run.party = type(run.party) == "table" and run.party or {}
            run.flags = type(run.flags) == "table" and run.flags or {}
            run.gold = Int(run.gold, 0) or 0
            run.deaths = Int(run.deaths, 0) or 0
            run.last = Int(run.last, 0) or run.started
            if run.state ~= "active" and run.state ~= "complete" and run.state ~= "partial" and run.state ~= "abandoned" then run.state = "partial" end
            keep[#keep + 1] = run
        end
    end
    db.runs = keep
end

local function NormalizePlayers(db)
    for key, p in pairs(db.players) do
        if type(key) ~= "string" or type(p) ~= "table" or not Str(p.name, 80) then
            db.players[key] = nil
        else
            if p.rating ~= nil and not Int(p.rating, 1, 5) then p.rating = nil end
            p.tags = CleanTags(p.tags)
            if p.note ~= nil and type(p.note) ~= "string" then p.note = nil end
            if type(p.note) == "string" then p.note = p.note:sub(1, S.LIMITS.note) end
            p.runs = type(p.runs) == "table" and p.runs or {}
        end
    end
end

-- Retention: the newest S.LIMITS.runs runs, none older than runDays. A run's summary survives in each player
-- record that refers to it, so "runs together" stays readable after the run itself is gone. Player records,
-- ratings, notes and the wishlist are the player's own writing and are never removed by retention.
function S.Prune(db, now)
    db = db or S.db
    if not db then return 0 end
    now = now or Now()
    local cutoff, runs, removed = now - S.LIMITS.runDays * 86400, db.runs, 0
    local keep = {}
    for _, run in ipairs(runs) do
        if run.state == "active" or run.kept or (run.last or run.started) >= cutoff then keep[#keep + 1] = run else removed = removed + 1 end
    end
    while #keep > S.LIMITS.runs do
        local idx
        for i, run in ipairs(keep) do if run.state ~= "active" and not run.kept then idx = i break end end
        if not idx then break end
        table.remove(keep, idx); removed = removed + 1
    end
    db.runs = keep
    return removed
end

S.STEPS = {
    -- 1: the first layout. Repeatable: it only fills what is missing.
    [1] = function(db)
        for _, key in ipairs({ "wishlist", "players", "runs", "active", "observed", "chars", "profiles" }) do Table(db, key) end
        Table(db.observed, "encounters"); Table(db.observed, "drops")
        db.nextRun = Int(db.nextRun, 1) or 1
    end,
}

-- Returns the live table (or a private one while a newer save is held).
function S.Load()
    if type(TwichUIAdventureDB) ~= "table" then TwichUIAdventureDB = {} end
    local db = TwichUIAdventureDB
    local version = Int(db.version, 0) or 0
    if version > S.VERSION then
        S.held = true
        S.db = { version = S.VERSION }
        S.STEPS[1](S.db)
        return S.db
    end
    -- Work on the live table only after every step succeeded on a shallow working copy.
    local work = {}
    for k, v in pairs(db) do work[k] = v end
    local ok = pcall(function()
        for step = 1, S.VERSION do S.STEPS[step](work) end
    end)
    if not ok then
        S.held = true      -- the save is left exactly as it is; this session keeps its records in a private copy
        S.db = { version = S.VERSION }
        S.STEPS[1](S.db)
        return S.db
    end
    for k, v in pairs(work) do db[k] = v end
    db.version = S.VERSION
    pcall(NormalizeRuns, db)
    pcall(NormalizePlayers, db)
    for id, item in pairs(db.wishlist) do
        if not Int(id, 1) or type(item) ~= "table" then db.wishlist[id] = nil end
    end
    S.Prune(db)
    S.db = db
    return db
end

function S.DB()
    return S.db or S.Load()
end
function S.Writable() return not S.held end
function S.Char(key)
    local db = S.DB()
    key = key or S.CharKey()
    return Table(db.chars, key)
end

function S.RoutePoint(x, y, source, note)
    local finite = A.Routing.Finite
    if not (finite(x) and finite(y) and x >= 0 and x <= 1 and y >= 0 and y <= 1) then
        return nil, "Choose a point within the dungeon map."
    end
    if source ~= "native" and source ~= "manual" then return nil, "The mark has no recognized source." end
    if note ~= nil then
        if type(note) ~= "string" or #note > S.LIMITS.routeNote or note:find("[%c]") then
            return nil, "Use a shorter single-line note."
        end
        note = note:match("^%s*(.-)%s*$")
        if note == "" then note = nil end
    end
    return { x = x, y = y, source = source, note = note }
end

local function ReadRoute(route)
    local finite = A.Routing.Finite
    if type(route) ~= "table" or not finite(route.instance) or not Int(route.instance, 1)
        or not finite(route.floor) or not Int(route.floor, 1) or type(route.points) ~= "table" then return end
    local count = #route.points
    if count < 2 or count > S.LIMITS.routePoints then return end
    for index in pairs(route.points) do
        if not finite(index) or not Int(index, 1, count) then return end
    end
    local copy = { instance = route.instance, floor = route.floor, points = {} }
    for i = 1, count do
        local point = route.points[i]
        if type(point) ~= "table" then return end
        local clean = S.RoutePoint(point.x, point.y, point.source, point.note)
        local prior = copy.points[i - 1]
        if not clean or prior and clean.x == prior.x and clean.y == prior.y then return end
        copy.points[i] = clean
    end
    return copy
end

function S.HasRoute() return S.DB().route ~= nil end

function S.Route()
    return ReadRoute(S.DB().route)
end

function S.SaveRoute(route, replace)
    local db = S.DB()
    if not S.Writable() then return false, "The saved Adventure Center data is unavailable for editing." end
    if db.route ~= nil and replace ~= true then return false, "Confirm replacement of the saved route." end
    local clean = ReadRoute(route)
    if not clean then return false, "Add at least two distinct marks before saving." end
    db.route = clean
    return true
end
