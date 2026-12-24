-- TwichUI: Loot Rolls, what is stored
-- The settings of Loot Rolls (loot cards that replace the game's group-loot roll frames, and rules that can pick Need, Greed or Pass for
-- you, visibly, after a delay you can cancel) and the rules themselves. Nothing here touches a frame, an event or an item: it keeps
-- the saved data, checks it on the way in and on the way out, and says when something changed. Rules.lua decides (pure), Roll.lua
-- watches the game's rolls, Auto.lua acts on a decision, Cards.lua draws, Blizzard.lua lets the default frames step aside.
-- docs/loot-rolls-implementation.md has the design and what has and has not been proved in the client.
--
-- What is stored (the profile in use, TwichUIDB.ui.lootRolls; switch: TwichUIDB.modules.lootRolls, off by default):
--   the settings in DEFAULTS (each checked against LIMITS or CHOICES; an unusable stored value reads as its default and is left as
--   it is), the place (x, y), and `rules`: a list of { id, name, enabled, action, match, delay, result, conditions = { ... } } with
--   `seq`, the number the last rule's id was made from (ids are never reused).
-- Never stored: which items dropped, what you rolled, what anyone else rolled, who won. The cards last for the session only.
--
-- Automation defaults: off. `auto` is the master switch, `autoNeed` separately allows a rule to choose Need, `autoUpgrade` separately
-- allows a rule that asks whether an item is an upgrade to count, `paused` stops everything without touching a rule.

local R = TwichUI
local Ru = R.LootRules
local LR = {}
R.LootRolls = LR

LR.POSITION_LIMIT = 4096
LR.MAX_RULES = 24

local function Finite(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end
local function Whole(v) return Finite(v) and v % 1 == 0 end
LR.Finite, LR.Whole = Finite, Whole

---------------------------------------------------------------------------
-- The settings
---------------------------------------------------------------------------
LR.DEFAULTS = {
    -- the cards
    scale = 100, spacing = 8, growth = "down", maxCards = 4, afterResult = 8,
    showUpgrade = true, showValue = true, showResults = true, timer = "both", animate = true,
    -- fading (milliseconds; "animate" is the master switch) and the countdown bar
    fadeIn = 250, fadeOut = 450,
    -- Sheer (EllesmereUI's bar texture; drawn flat where it is not installed), and the colors: weathered sage, antique gold, burnished ember,
    -- muted crimson (a roll that ran out), and a deep espresso track. A rule's countdown starts from the sage.
    barTexture = "eui:sheer", barHeight = 14, barShine = false, barShift = true,
    barColorHigh = "ff91ad78", barColorMid = "ffd0aa60", barColorLow = "ffd18450", barColorExpired = "ffba5d55", barColorRule = "ff91ad78",
    barTrack = "ff211a16",
    -- confirmed loot-win celebration (independent from rule evaluation)
    victory = true, victoryIntensity = "subtle", victorySound = false, victoryDuration = "normal",
    -- automation (everything starts off)
    auto = false, autoNeed = false, autoUpgrade = false, paused = false, autoDelay = 3,
    -- where the stack sits: its top centre as an offset from the screen's centre, in screen units
    x = 420, y = 300,
}

LR.LIMITS = {
    scale = { 50, 160 }, spacing = { 0, 30 }, maxCards = { 1, 6 }, afterResult = { 2, 60 }, autoDelay = { 1, 15 },
    fadeIn = { 0, 1000 }, fadeOut = { 0, 2000 }, barHeight = { 8, 24 },
    x = { -LR.POSITION_LIMIT, LR.POSITION_LIMIT }, y = { -LR.POSITION_LIMIT, LR.POSITION_LIMIT },
}

LR.CHOICES = {
    victoryIntensity = { { "off", "Off" }, { "subtle", "Subtle" }, { "full", "Full" } },
    victoryDuration = { { "short", "Short" }, { "normal", "Normal" }, { "long", "Long" } },
    growth = {
        { "down", "Downwards", "The first roll is at the top and the stack grows down from there." },
        { "up", "Upwards", "The first roll is at the bottom and the stack grows up from there." },
    },
    timer = {
        { "both", "Bar and seconds", "A bar that empties and the time left, as in the settings preview." },
        { "bar", "Bar only", "Only the bar." },
        { "number", "Seconds only", "Only the time left." },
    },
}
-- Settings that are text and not a choice: a bar texture's id (MenuStyle.StatusBars: "solid", "eui:<key>" or a LibSharedMedia name) and
-- colors ("AARRGGBB", as the swatches save them).
LR.TEXT = { barTexture = "texture", barColorHigh = "color", barColorMid = "color", barColorLow = "color", barColorExpired = "color", barColorRule = "color", barTrack = "color" }
LR.COLOR_KEYS = { "barColorHigh", "barColorMid", "barColorLow", "barColorExpired", "barColorRule", "barTrack" }
LR.ENUM = {}
for key, list in pairs(LR.CHOICES) do
    local set = {}
    for _, c in ipairs(list) do set[c[1]] = true end
    LR.ENUM[key] = set
end

function LR.Valid(key, value)
    local default = LR.DEFAULTS[key]
    if default == nil then return false end
    if type(default) == "boolean" then return type(value) == "boolean" end
    local text = LR.TEXT[key]
    if text == "color" then return type(value) == "string" and value:match("^%x%x%x%x%x%x%x%x$") ~= nil end
    if text == "texture" then return type(value) == "string" and #value > 0 and #value <= 100 and not value:find("[%c|]") end
    if type(default) == "number" then
        local lim = LR.LIMITS[key]
        return Whole(value) and lim ~= nil and value >= lim[1] and value <= lim[2]
    end
    if LR.ENUM[key] then return type(value) == "string" and LR.ENUM[key][value] == true end
    return false
end

---------------------------------------------------------------------------
-- Change notices
---------------------------------------------------------------------------
local subscribers = {}
local rev = 0

function LR.Subscribe(fn) subscribers[#subscribers + 1] = fn end
function LR.Rev() return rev end

-- A change is told once: place, settings, rules, profile, or settings-only artwork.
function LR.Invalidate(what)
    rev = rev + 1
    for _, fn in ipairs(subscribers) do
        local ok, err = pcall(fn, what)
        if not ok then R.Fault("loot rolls", err) end
    end
end

---------------------------------------------------------------------------
-- Reading and writing the settings
---------------------------------------------------------------------------
local function Saved(create)
    local db = TwichUIDB
    if type(db) ~= "table" then return nil end
    if type(db.ui) ~= "table" then
        if not create then return nil end
        db.ui = {}
    end
    if type(db.ui.lootRolls) ~= "table" then
        if not create then return nil end
        db.ui.lootRolls = {}
    end
    return db.ui.lootRolls
end

function LR.Get(key)
    local t = Saved(false)
    local value
    if t then value = t[key] end   -- not "and ... or": a saved false is a value
    if LR.Valid(key, value) then return value end
    return LR.DEFAULTS[key]
end

function LR.Set(key, value)
    if LR.DEFAULTS[key] == nil or not LR.Valid(key, value) then return false end
    local t = Saved(true)
    if not t then return false end
    if t[key] == value then return true end
    t[key] = value
    LR.Invalidate((key == "x" or key == "y") and "place" or "settings")
    return true
end

-- Every setting back to its default (forgotten, so a better default later still applies). The rules and the place are kept (each
-- has a reset of its own) and so is the automation switch: a reset never turns automation on or off.
function LR.ResetSettings()
    local t = Saved(false)
    if t then
        for key in pairs(LR.DEFAULTS) do
            if key ~= "x" and key ~= "y" and key ~= "auto" and key ~= "autoNeed"
                and key ~= "autoUpgrade" and key ~= "paused" then t[key] = nil end
        end
    end
    LR.Invalidate("settings")
end

function LR.Place() return LR.Get("x"), LR.Get("y") end
function LR.ValidOffset(v) return Finite(v) and math.abs(v) <= LR.POSITION_LIMIT end

function LR.SetPlace(x, y)
    if not (LR.ValidOffset(x) and LR.ValidOffset(y)) then return false end
    x, y = math.floor(x + 0.5), math.floor(y + 0.5)
    local t = Saved(true)
    if not t then return false end
    if t.x == x and t.y == y then return true end
    t.x, t.y = x, y
    LR.Invalidate("place")
    return true
end

function LR.ResetPlace()
    local t = Saved(false)
    if not t or (t.x == nil and t.y == nil) then return end
    t.x, t.y = nil, nil
    LR.Invalidate("place")
end

---------------------------------------------------------------------------
-- Automation, in the words the cards use
---------------------------------------------------------------------------
-- Whether rules may act at all right now (the switches only; the roll itself is checked by Auto.lua).
function LR.AutoOn() return LR.Get("auto") == true and LR.Get("paused") ~= true end
function LR.Paused() return LR.Get("paused") == true end

---------------------------------------------------------------------------
-- Rules
---------------------------------------------------------------------------
local function List(create)
    local t = Saved(create)
    if not t then return nil end
    if type(t.rules) ~= "table" then
        if not create then return nil end
        t.rules = {}
    end
    return t.rules
end

local function ValidName(v) return type(v) == "string" and #v > 0 and #v <= Ru.MAX_NAME and not v:find("[%c|]") end
-- a rule always waits at least a second: the window to stop it is not optional
local function ValidDelay(v) return Finite(v) and v >= 1 and v <= 15 end
local function ValidId(v) return type(v) == "string" and v:match("^lr%d+$") ~= nil and #v <= 12 end

local function Find(id)
    local list = List(false)
    if not list then return nil end
    for i, rule in ipairs(list) do
        if type(rule) == "table" and rule.id == id then return rule, i, list end
    end
end

-- A plain copy of a list of conditions (groups and what is in them too), read no deeper than the limits allow; whatever is deeper becomes an
-- unusable condition, so the copy of a rule that goes too deep is as unfinished as the rule.
local function CopyList(list, depth)
    local out = {}
    if type(list) ~= "table" then return out end
    for i, c in ipairs(list) do
        if type(c) == "table" then
            local copy = {}
            for k, val in pairs(c) do if k ~= "conditions" or c.type ~= "group" then copy[k] = val end end
            if c.type == "group" then
                copy.conditions = depth > Ru.MAX_DEPTH and { { type = "too deep" } } or CopyList(c.conditions, depth + 1)
            end
            out[i] = copy
        end
    end
    return out
end

local function UsesUpgrade(list)
    for _, c in ipairs(list) do
        if c.type == "upgrade" then return true end
        if c.type == "group" and type(c.conditions) == "table" and UsesUpgrade(c.conditions) then return true end
    end
    return false
end

-- A rule as the editor and the list read it: a plain copy with what is missing filled in, never the saved table itself.
local function View(rule, index)
    local v = {
        id = rule.id, index = index,
        name = ValidName(rule.name) and rule.name or "Loot rule",
        enabled = rule.enabled == true,
        action = rule.action, display = rule.display or "none",
        match = rule.match == "any" and "any" or "all",
        delay = ValidDelay(rule.delay) and rule.delay or LR.Get("autoDelay"),
        result = rule.result ~= false,
        artwork = rule.artwork and R.Artwork and R.Artwork.Check(rule.artwork) or nil,
        conditions = {},
    }
    if v.artwork and v.artwork.kind == "automatic" then v.artwork = nil end
    v.conditions = CopyList(rule.conditions, 1)
    v.incomplete = Ru.Incomplete(v)
    v.usesUpgrade = UsesUpgrade(v.conditions)
    v.counts = Ru.Measure(v.conditions)   -- { conditions, groups, depth }: what the editor needs to know what may still be added
    v.summary = Ru.Summary(v)
    return v
end

-- The saved rules that count, in order, with their place in the saved list. A rule whose id an earlier rule already has is ignored
-- (a bad import or a hand edit): every lookup by id finds the first one, so the one that decides must be the one that is found.
local function Counted()
    local out, seen = {}, {}
    for i, rule in ipairs(List(false) or {}) do
        if #out >= LR.MAX_RULES then break end   -- a saved list longer than the limit (hand-edited, or from elsewhere) is read only this far
        if type(rule) == "table" and ValidId(rule.id) and not seen[rule.id] then
            seen[rule.id] = true
            out[#out + 1] = { rule = rule, index = i }
        end
    end
    return out
end

function LR.List()
    local out = {}
    for _, entry in ipairs(Counted()) do out[#out + 1] = View(entry.rule, entry.index) end
    return out
end

function LR.Count() return #LR.List() end

function LR.Rule(id)
    local rule, index = Find(id)
    if rule then return View(rule, index) end
end

-- The saved rules in order, for Rules.Decide (it reads them and checks each; it never changes one).
function LR.Active()
    local out = {}
    for _, entry in ipairs(Counted()) do out[#out + 1] = entry.rule end
    return out
end

local function NextId(t)
    local n = Whole(t.seq) and t.seq or 0
    for _, rule in ipairs(t.rules or {}) do
        local k = type(rule) == "table" and type(rule.id) == "string" and tonumber(rule.id:match("^lr(%d+)$"))
        if k and k > n then n = k end
    end
    n = n + 1
    t.seq = n
    return "lr" .. n
end

-- Starting points offered by "New rule". Each starts switched off: turn it on once it says what you mean.
LR.TEMPLATES = {
    { key = "blank", label = "Start from nothing", name = "New rule", action = "none", conditions = { { type = "quality", op = "is", value = 2 } } },
    { key = "greenGear", label = "Greed on green gear", name = "Greed on green gear", action = "greed",
        conditions = { { type = "quality", op = "is", value = 2 }, { type = "class", value = "equipment" } } },
    { key = "recipes", label = "Pass on recipes I already know", name = "Pass known recipes", action = "pass",
        conditions = { { type = "recipe", mode = "known" } } },
    { key = "professionRecipes", label = "Greed on my profession recipes", name = "Greed on profession recipes", action = "greed",
        conditions = { { type = "recipe", mode = "profession" } } },
}

function LR.Create(kind)
    local list = List(true)
    if not list then return false, "Settings are not ready." end
    if #list >= LR.MAX_RULES then return false, ("You can keep up to %d rules."):format(LR.MAX_RULES) end
    local template
    for _, t in ipairs(LR.TEMPLATES) do if t.key == (kind or "blank") then template = t end end
    if not template then return false, "No such starting point." end
    local t = Saved(true)
    local rule = {
        id = NextId(t), name = template.name, enabled = false, action = template.action, display = "none", match = "all",
        delay = LR.Get("autoDelay"), result = true, conditions = {},
    }
    for i, c in ipairs(template.conditions) do
        local copy = {}
        for k, v in pairs(c) do copy[k] = v end
        rule.conditions[i] = copy
    end
    list[#list + 1] = rule
    LR.Invalidate("rules")
    return true, rule.id
end

function LR.Duplicate(id)
    local rule, index, list = Find(id)
    if not rule then return false, "That rule is gone." end
    if #list >= LR.MAX_RULES then return false, ("You can keep up to %d rules."):format(LR.MAX_RULES) end
    local t = Saved(true)
    local copy = { id = NextId(t), enabled = false, conditions = {} }
    for k, v in pairs(rule) do
        if k ~= "id" and k ~= "enabled" and k ~= "conditions" and k ~= "artwork" then copy[k] = v end
    end
    local art = rule.artwork and R.Artwork and R.Artwork.Check(rule.artwork)
    if art and art.kind ~= "automatic" then copy.artwork = art end
    local name = ValidName(rule.name) and rule.name or "Loot rule"
    copy.name = (name .. " (copy)"):sub(1, Ru.MAX_NAME)
    copy.conditions = CopyList(rule.conditions, 1)
    table.insert(list, index + 1, copy)
    LR.Invalidate("rules")
    return true, copy.id
end

function LR.Delete(id)
    local rule, index, list = Find(id)
    if not rule then return false end
    table.remove(list, index)
    LR.Invalidate("rules")
    return true
end

-- delta -1 moves it up (it is read earlier), +1 down.
function LR.Move(id, delta)
    local rule, index, list = Find(id)
    if not rule or (delta ~= -1 and delta ~= 1) then return false end
    local to = index + delta
    if to < 1 or to > #list then return false end
    list[index], list[to] = list[to], list[index]
    LR.Invalidate("rules")
    return true
end

-- Absolute priority for an integrated ordered shelf. The move is announced
-- once, so observers see only the requested final order.
function LR.MoveTo(id, position)
    local rule, index, list = Find(id)
    if not rule or not Whole(position) or position < 1 or position > #list then return false end
    if position == index then return true end
    table.remove(list, index)
    table.insert(list, position, rule)
    LR.Invalidate("rules")
    return true
end

local function Edit(id, fn, reason)
    local rule = Find(id)
    if not rule then return false, "That rule is gone." end
    local changed = fn(rule)
    if changed == false then return false end
    if changed then LR.Invalidate(reason or "rules") end
    return true
end

-- The picker-only automatic choice is represented by absence in saved rules.
function LR.SetArtwork(id, value)
    local art
    if value ~= nil then
        art = R.Artwork and R.Artwork.Check(value)
        if not art then return false, "That icon isn't valid." end
        if art.kind == "automatic" then art = nil end
    end
    return Edit(id, function(r)
        local old = r.artwork
        if old == nil and art == nil then return nil end
        if type(old) == "table" and art and old.kind == art.kind and old.id == art.id then
            -- Store a canonical copy even when the visible reference is unchanged.
            r.artwork = art; return true
        end
        r.artwork = art
        return true
    end, "artwork")
end

function LR.SetName(id, name)
    if type(name) == "string" then name = name:gsub("^%s+", ""):gsub("%s+$", "") end
    if not ValidName(name) then return false, ("A name is 1 to %d characters."):format(Ru.MAX_NAME) end
    return Edit(id, function(r) if r.name == name then return nil end r.name = name return true end)
end

function LR.SetEnabled(id, on)
    if type(on) ~= "boolean" then return false end
    return Edit(id, function(r) if (r.enabled == true) == on then return nil end r.enabled = on return true end)
end

function LR.SetAction(id, action)
    if not Ru.ACTION_LABEL[action] then return false end
    return Edit(id, function(r) if r.action == action then return nil end r.action = action return true end)
end

function LR.SetDisplay(id, display)
    if not Ru.DISPLAY_LABEL[display] then return false end
    return Edit(id, function(r) if (r.display or "none") == display then return nil end r.display = display return true end)
end

local RULE_FIELDS = { "name", "enabled", "action", "display", "match", "delay", "result", "artwork", "conditions" }
local function SameValue(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if not SameValue(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

-- Stores an edited copy of a rule in one step. expected is the rule as the editor read it (LR.Rule): when the saved
-- rule is no longer that, nothing is written. An unfinished rule may be saved; it cannot act until it is complete.
function LR.SaveRule(id, draft, expected)
    if type(draft) ~= "table" or type(expected) ~= "table" then return false, "That rule can't be saved." end
    local rule = Find(id)
    if not rule then return false, "That rule is gone." end
    local now = View(rule)
    for _, key in ipairs(RULE_FIELDS) do
        if not SameValue(now[key], expected[key]) then return false, "This rule changed elsewhere. Discard, then edit it again." end
    end
    local name = type(draft.name) == "string" and draft.name:gsub("^%s+", ""):gsub("%s+$", "") or nil
    if not ValidName(name) then return false, ("A name is 1 to %d characters."):format(Ru.MAX_NAME) end
    if type(draft.enabled) ~= "boolean" or type(draft.result) ~= "boolean" then return false, "That rule can't be saved." end
    if not Ru.ACTION_LABEL[draft.action] then return false, "Choose an automatic choice." end
    if not Ru.DISPLAY_LABEL[draft.display] then return false, "Choose a card presentation." end
    if draft.match ~= "all" and draft.match ~= "any" then return false, "Choose all or any." end
    if not ValidDelay(draft.delay) then return false, "The delay is 1 to 15 seconds." end
    local art
    if draft.artwork ~= nil then
        art = R.Artwork and R.Artwork.Check(draft.artwork)
        if not art then return false, "That icon isn't valid." end
        if art.kind == "automatic" then art = nil end
    end
    if type(draft.conditions) ~= "table" then return false, "That rule can't be saved." end
    local size = Ru.Measure(draft.conditions)
    if size.conditions > Ru.MAX_CONDITIONS or size.groups > Ru.MAX_GROUPS or size.depth > Ru.MAX_DEPTH then
        return false, ("A rule can have up to %d conditions and %d groups, %d levels deep."):format(Ru.MAX_CONDITIONS, Ru.MAX_GROUPS, Ru.MAX_DEPTH)
    end
    rule.name, rule.enabled, rule.action, rule.display, rule.match = name, draft.enabled, draft.action, draft.display, draft.match
    rule.delay, rule.result, rule.artwork = math.floor(draft.delay * 10 + 0.5) / 10, draft.result, art
    rule.conditions = CopyList(draft.conditions, 1)
    LR.Invalidate("rules")
    return true, id
end

-- Conditions and groups are addressed by path: the indexes from the top down ({ 2, 1 } is the first item of the second item, a group).
-- A plain number is a path of one; nil or {} is the top level itself where a group is wanted.
local function ReadPath(p)
    if p == nil then return {} end
    if Whole(p) and p >= 1 then return { p } end
    if type(p) ~= "table" or #p > Ru.MAX_DEPTH + 1 then return nil end
    local out = {}
    for i, k in ipairs(p) do
        if not (Whole(k) and k >= 1) then return nil end
        out[i] = k
    end
    return out
end

-- The stored list of the top level (path {}) or of the group at `path`; nil when the path leads to no group.
local function ListAt(rule, path)
    local list = rule.conditions
    for _, k in ipairs(path) do
        local g = type(list) == "table" and list[k]
        if type(g) ~= "table" or g.type ~= "group" or type(g.conditions) ~= "table" then return nil end
        list = g.conditions
    end
    return type(list) == "table" and list or nil
end

local function Totals(rule) return Ru.Measure(rule.conditions) end

-- all or any, for the whole rule (no path) or for the group at the path.
function LR.SetMatch(id, mode, groupPath)
    if mode ~= "all" and mode ~= "any" then return false end
    local path = ReadPath(groupPath)
    if not path then return false end
    return Edit(id, function(r)
        local node = r
        if #path > 0 then
            local parent = ListAt(r, { unpack(path, 1, #path - 1) })
            node = parent and parent[path[#path]]
            if type(node) ~= "table" or node.type ~= "group" then return false end
        end
        if (node.match or "all") == mode then return nil end
        node.match = mode
        return true
    end)
end

function LR.SetDelay(id, seconds)
    if not ValidDelay(seconds) then return false end
    seconds = math.floor(seconds * 10 + 0.5) / 10
    return Edit(id, function(r) if r.delay == seconds then return nil end r.delay = seconds return true end)
end

function LR.SetShowResult(id, on)
    if type(on) ~= "boolean" then return false end
    return Edit(id, function(r) if (r.result ~= false) == on then return nil end r.result = on return true end)
end

-- Adds a condition of a kind (see Rules.ORDER) with its starting values at the end of the top level, or of the group at groupPath;
-- returns its place in that list, then its whole path.
function LR.AddCondition(id, kind, groupPath)
    local fresh = Ru.NewCondition(kind)
    if not fresh then return false, "No such condition." end
    local path = ReadPath(groupPath)
    if not path then return false, "That group is gone." end
    local index, at
    local why
    local ok, reason = Edit(id, function(r)
        if type(r.conditions) ~= "table" then r.conditions = {} end
        local list = ListAt(r, path)
        if not list then why = "That group is gone." return false end
        if Totals(r).conditions >= Ru.MAX_CONDITIONS then why = ("A rule can have up to %d conditions."):format(Ru.MAX_CONDITIONS) return false end
        list[#list + 1] = fresh
        index = #list
        at = { unpack(path) }
        at[#at + 1] = index
        return true
    end)
    if not ok then return false, why or reason or "That rule is gone." end
    return true, index, at
end

-- Adds an empty group at the end of the top level, or of the group at groupPath. It starts with the opposite of what holds it (a group
-- in an "all" list reads "any"), and the rule is unfinished until something is put in it. Returns the group's path.
function LR.AddGroup(id, groupPath, match)
    if match ~= nil and match ~= "all" and match ~= "any" then return false, "Choose all or any." end
    local path = ReadPath(groupPath)
    if not path then return false, "That group is gone." end
    local at, why
    local ok, reason = Edit(id, function(r)
        if type(r.conditions) ~= "table" then r.conditions = {} end
        local list = ListAt(r, path)
        if not list then why = "That group is gone." return false end
        if #path + 2 > Ru.MAX_DEPTH then why = ("Groups can go %d levels deep."):format(Ru.MAX_DEPTH) return false end
        if Totals(r).groups >= Ru.MAX_GROUPS then why = ("A rule can have up to %d groups."):format(Ru.MAX_GROUPS) return false end
        local parentMatch = r.match
        if #path > 0 then
            local parent = ListAt(r, { unpack(path, 1, #path - 1) })
            parentMatch = parent[path[#path]].match
        end
        list[#list + 1] = { type = "group", match = match or (parentMatch == "any" and "all" or "any"), conditions = {} }
        at = { unpack(path) }
        at[#at + 1] = #list
        return true
    end)
    if not ok then return false, why or reason or "That rule is gone." end
    return true, at
end

-- Changes fields of one condition (a table of the fields to set); the result must still be a complete condition. A group is changed
-- with SetMatch, never here.
function LR.SetCondition(id, where, fields)
    if type(fields) ~= "table" then return false end
    local path = ReadPath(where)
    if not path or #path == 0 then return false end
    return Edit(id, function(r)
        local list = ListAt(r, { unpack(path, 1, #path - 1) })
        local index = path[#path]
        local c = list and list[index]
        if type(c) ~= "table" or c.type == "group" then return false end
        local copy = {}
        for k, v in pairs(c) do copy[k] = v end
        for k, v in pairs(fields) do
            if k ~= "type" then copy[k] = v end
        end
        if Ru.CheckCondition(copy) ~= nil then return false end
        local same = true
        for k, v in pairs(copy) do if c[k] ~= v then same = false end end
        for k in pairs(c) do if copy[k] == nil then same = false end end
        if same then return nil end
        list[index] = copy
        return true
    end)
end

-- Move a node to its final position in a destination group. Resolve both
-- parents before lifting the node, and reject cycles and limits atomically.
function LR.MoveCondition(id, where, destination, position)
    local path, dest = ReadPath(where), ReadPath(destination)
    if not path or #path == 0 or not dest or not Whole(position) then return false end
    if #dest >= #path then
        local descendant = true
        for i, k in ipairs(path) do if dest[i] ~= k then descendant = false; break end end
        if descendant then return false, "A group cannot contain itself." end
    end
    return Edit(id, function(rule)
        local source = ListAt(rule, { unpack(path, 1, #path - 1) })
        local target = ListAt(rule, dest)
        local index = path[#path]
        if not source or not source[index] or not target then return false end
        local limit = #target + (source == target and 0 or 1)
        if position < 1 or position > limit then return false end
        if source == target and position == index then return nil end
        local node = table.remove(source, index)
        table.insert(target, position, node)
        local size = Totals(rule)
        if size.depth > Ru.MAX_DEPTH or size.conditions > Ru.MAX_CONDITIONS or size.groups > Ru.MAX_GROUPS then
            table.remove(target, position)
            table.insert(source, index, node)
            return false
        end
        return true
    end)
end

-- Removes one condition, or a group with everything in it.
function LR.RemoveCondition(id, where)
    local path = ReadPath(where)
    if not path or #path == 0 then return false end
    return Edit(id, function(r)
        local list = ListAt(r, { unpack(path, 1, #path - 1) })
        if not (list and list[path[#path]]) then return false end
        table.remove(list, path[#path])
        return true
    end)
end

---------------------------------------------------------------------------
-- A profile change puts another profile's settings and rules in place: everything is read again.
---------------------------------------------------------------------------
R.Profiles.OnApply("layout", "lootRolls", function() LR.Invalidate("profile") end)
