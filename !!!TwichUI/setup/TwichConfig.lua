-- TwichUI: configuration sharing, TwichUI's own settings
--
-- Setup sharing (Setups.lua, Share.lua) carries other addons' saved settings tables. TwichUI's own data is never
-- one of those (a name starting TwichUI is refused wherever a table could arrive). This file is the one place that
-- says which of TwichUI's own settings travel, as a part of a setup of its own beside the EllesmereUI profile:
--
--   pack.twichui = { schema, status, made, addon, groups = { [group] = { [slot] = { [key] = value } } },
--                    unknown, rejected }
--
-- Nothing here walks saved variables to decide what a setting is. The schema below names every shared setting
-- (its group, where it is kept, its kind and range); a feature's own DEFAULTS and LIMITS supply the numbers, so the
-- two cannot drift apart (tests/test_twichui_share.lua checks that every shared and every kept-local setting is
-- accounted for). What stays on this computer is listed in TC.LOCAL, each with its reason.
--
-- Scope. Almost everything is the profile in use (Profiles.lua): it is exported as the effective values, and an
-- import changes the profile this character is using (or a new copy of it, if asked). A few entries are
-- account-wide (the settings window's motion preference, stat weights): they are marked so, exported as they are
-- and applied account-wide. Nothing per character (talent tree choices, the waypoint each character placed) and
-- nothing that identifies a character travels.
--
-- Applying: the whole import is checked first (group by group; a group with any value this version cannot use is
-- skipped whole), then written with plain assignments, then the features are told once through Profiles.Refresh
-- (the same steps as a profile change). The values it replaced are kept as one Undo copy in TwichUIDB.setup.
-- Nothing is run: data is read as data and only fields named here are ever written.

local R = TwichUI
local ST = R.Setups
local TC = {}
R.TwichConfig = TC

TC.SCHEMA = 1          -- the shape of pack.twichui. Not the addon's version, TwichUIDB.schema or a pack's format.

-- Bounds on what is accepted from outside, so a damaged or hostile entry can't make the checks run on without end.
-- A full entry is about 1,000 fixed settings plus your own lists; stat weights for every class and tree are the
-- largest of those (about 6,000). TwichUI 2.5 stops at 1,000 values and counts only the groups it knows, so a
-- setting added after 2.5 goes in a NEW group, never into an existing one (tests/test_twichui_share_budget.lua).
TC.LIMITS = { values = 20000, units = 96, stats = 48, ranked = 16, name = 100, list = 200, sound = 64, weight = 1000, line = 9999999,
    classes = 24, addon = 40 }
local L = TC.LIMITS

---------------------------------------------------------------------------
-- What stays on this computer, and why. Every key TwichUI saves is either in a group below or here (a test
-- checks it, so a setting added later has to be placed). A path names a key; an entry also covers everything
-- under it.
---------------------------------------------------------------------------
TC.STAYS = {
    { code = "acts", text = "Anything that acts for you in the game: selling, whether vendor restocking is on and your confirmation that it may buy without asking, whether Magic Inventory is on, filling trades by itself, accepting summons, resurrections or duels, releasing your spirit, placing the waypoint, and Loot Rolls (its switch, its rules and its automatic Need, Greed or Pass). These only turn on by your own choice." },
    { code = "network", text = "What TwichUI sends to or accepts from other players: configuration sharing, accepting setups, the group check, how you send, and whether Party pins and Map pings are on, and whether you send and take in pings. Also Vendors and trainers: whether it is on, which of them your map shows, and how lists others send you are taken in." },
    { code = "place", text = "Where windows, cards and buttons sit: that stays as you placed it on this screen." },
    { code = "other", text = "RestedXP's on/off switch (it chooses RestedXP's own theme), records of this character, map pins, the vendors and trainers you have noted, your reminders (they can name your characters), your action bar glow choices (looks and spells, by class), your Magic Inventory rules and recipients, the Journey Chronicle, backups, Undo copies and the setups you have received." },
}

TC.LOCAL = {
    -- acts for you
    ["modules.mageSell"] = "acts", ["modules.mageSellFood"] = "acts", ["modules.mageSellDrink"] = "acts",
    ["modules.mageSellDryRun"] = "acts", ["modules.mageRefreshmentsAutoFill"] = "acts",
    ["modules.qolSummons"] = "acts", ["modules.qolResurrect"] = "acts", ["modules.qolResurrectCombat"] = "acts",
    ["modules.qolReleasePvP"] = "acts", ["modules.qolDuels"] = "acts", ["modules.qolDuelsToDeath"] = "acts",
    ["modules.qolInvites"] = "acts", ["modules.qolDeclineInvites"] = "acts",
    ["modules.qolGuideWaypoint"] = "acts", ["modules.qolMageConjureFoodDrink"] = "acts",
    ["modules.qolGuideAuto"] = "acts", ["modules.qolGuideAutoDungeon"] = "acts", ["modules.qolGuideAutoRaid"] = "acts",
    ["modules.qolGuideAutoPvP"] = "acts", ["modules.qolGuideAutoGroup"] = "acts", ["modules.qolGuideAutoResting"] = "acts",
    ["modules.qolGuideAutoFlight"] = "acts", ["modules.qolGuideTracker"] = "acts",
    ["ui.qol"] = "acts", ["ui.mageSell"] = "acts", ["ui.guideWaypoint"] = "acts", ["ui.guideAuto"] = "acts",
    ["ui.guideTracker"] = "acts",
    ["modules.restock"] = "acts", ["ui.restockAck"] = "acts",
    ["modules.magicInventory"] = "acts",
    ["modules.lootRolls"] = "acts", ["ui.lootRolls"] = "acts",
    -- sent to or accepted from other players
    ["modules.setupSharing"] = "network", ["modules.acceptSetups"] = "network", ["modules.groupCheck"] = "network",
    ["modules.partyPins"] = "network", ["shareTransport"] = "network",
    ["modules.mapPings"] = "network", ["modules.mapPingsSend"] = "network", ["modules.mapPingsReceive"] = "network",
    ["modules.npcMap"] = "network", ["ui.npcMap"] = "network", ["guildLoc"] = "network",
    ["ui.buffBack.thank"] = "network", ["ui.buffBack.thankEmote"] = "network", ["ui.buffBack.thankDelay"] = "network", ["ui.buffBack.thankAfterReturn"] = "network",
    -- where things sit
    ["modules.foodDrinkUnlock"] = "place", ["ui.foodDrinkPosition"] = "place", ["ui.trainingPosition"] = "place",
    ["ui.welcomeBackPlace"] = "place", ["ui.friendLoginPlace"] = "place", ["ui.settingsWindow"] = "place", ["ui.euiMove"] = "other",
    ["ui.markerBarPosition"] = "place", ["ui.actionBarPositions"] = "place", ["ui.radial"] = "acts", ["modules.actionBars"] = "other", ["actionBars"] = "other", ["ui.campingBarPosition"] = "place", ["ui.campingRestPosition"] = "place", ["ui.campingBar.unlockMode"] = "place", ["ui.campingBar.eatItem"] = "other", ["ui.refreshments.position"] = "place", ["ui.partyPins.position"] = "place", ["ui.classBarsPosition"] = "place", ["ui.cozyBag"] = "place", ["ui.cozyBagButton.x"] = "place", ["ui.cozyBagButton.y"] = "place",
    ["ui.databarPositions"] = "place", ["modules.databars"] = "other", ["ui.databars"] = "other",
    ["ui.navigation.position"] = "place", ["ui.navigation.arrowPosition"] = "place", ["ui.navigation.unlockMode"] = "place",
    ["ui.healerWatch.point"] = "place", ["ui.healerWatch.x"] = "place", ["ui.healerWatch.y"] = "place",
    
    ["ui.timeflow.x"] = "place", ["ui.timeflow.y"] = "place", ["ui.timeflow.frameScale"] = "place", ["ui.timeflow.unlockMode"] = "place",
    ["ui.timeflow.version"] = "other",
    ["ui.personalVitals"] = "other", ["modules.personalVitals"] = "other", ["modules.personalCast"] = "other",   -- not shared until it has its own group
    ["ui.auraweave.playerAnchor"] = "place", ["ui.auraweave.playerMatchWidth"] = "place", ["ui.auraweave.playerWidth"] = "place",
    ["ui.auraweave.playerX"] = "place", ["ui.auraweave.playerY"] = "place", ["ui.auraweave.playerGrow"] = "place", ["ui.auraweave.playerScale"] = "place",
    ["ui.auraweave.anchor"] = "place", ["ui.auraweave.matchWidth"] = "place", ["ui.auraweave.width"] = "place",
    ["ui.auraweave.x"] = "place", ["ui.auraweave.y"] = "place", ["ui.auraweave.grow"] = "place", ["ui.auraweave.scale"] = "place",
    ["ui.auraweave.version"] = "other",
    ["ui.buffBack.x"] = "place", ["ui.buffBack.y"] = "place", ["ui.buffBack.unlockMode"] = "place",
    -- the rest
    ["ui.designAppearance"] = "other",   -- profile theme overrides need their own reviewed, versioned scope
    ["modules.restedxpSkin"] = "other", ["modules.qolTwichUISettingsButton"] = "other",
    ["modules.qolHideErrors"] = "other", ["modules.qolHideErrorsKeep"] = "other", ["modules.qolHideErrorSpeech"] = "other",
    ["ui.adventure.trackerX"] = "place", ["ui.adventure.trackerY"] = "place", ["ui.adventure.trackerScale"] = "place", ["ui.adventure.trackerLocked"] = "place",
    ["modules.qolLootSparkles"] = "other", ["modules.qolGroupFinderZones"] = "other",
    ["modules.qolHerbSparkles"] = "other", ["modules.qolOreSparkles"] = "other",
    ["modules.reminders"] = "other", ["ui.reminders"] = "other",
    ["ui.auctionHouse"] = "acts",
    ["ui.workshopVendorJunk"] = "acts", ["ui.workshopJunk"] = "acts", ["workshopJunkIgnore"] = "other",
    ["ui.magicInventory"] = "other", ["magicInventory"] = "other",
    ["ui.restedxpSkinState"] = "other", ["ui.showAdvanced"] = "other", ["gear.trees"] = "other",
    ["pins"] = "other", ["npcs"] = "other", ["ui.mapToolsIntro"] = "other", ["ui.navTravel"] = "other", ["ui.cozyBagOffer"] = "other", ["ui.barGlows"] = "other", ["ui.barGlowsMemory"] = "other", ["setup"] = "other", ["storedData"] = "other", ["whisperProbe"] = "other", ["welcome"] = "other", ["onboarding"] = "other",
    ["schema"] = "other", ["migrated"] = "other", ["heldStored"] = "other",
    ["profiles"] = "other", ["profileKeys"] = "other", ["profileState"] = "other", ["profileRecovery"] = "other", ["layouts"] = "other", ["workshop"] = "other", ["quickAccess"] = "other", ["unlockLibrary"] = "other",   -- shared through its own groups below
}

local function Copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = Copy(x) end
    return t
end

local function Show(v)
    if v == true then return "on" elseif v == false then return "off" end
    return tostring(v)
end

---------------------------------------------------------------------------
-- Kinds of value: what each may be
---------------------------------------------------------------------------
local function Finite(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end
local function Whole(v) return Finite(v) and v % 1 == 0 end
local function PlainText(v, max) return type(v) == "string" and #v >= 1 and #v <= max and not v:find("[%c|]") end

local KIND = {
    bool = function(_, v) return type(v) == "boolean" end,
    int = function(f, v) return Whole(v) and v >= f.min and v <= f.max end,
    enum = function(f, v) return type(v) == "string" and f.values[v] == true end,
    color = function(_, v) return type(v) == "string" and v:match("^%x%x%x%x%x%x%x%x$") ~= nil end,
    name = function(_, v) return PlainText(v, L.name) end,     -- a font or texture, by its name
    sound = function(_, v) return PlainText(v, L.sound) end,
    -- a longer encoded list; the group's own check decides whether it means anything
    text = function(_, v) return PlainText(v, 1200) end,
    -- an order or a set of ids, comma separated; empty is the feature's own order
    list = function(_, v) return type(v) == "string" and #v <= L.list and v:match("^[%w_,]*$") ~= nil end,
}

local function Set(list)
    local s = {}
    for _, v in ipairs(list) do s[v] = true end
    return s
end

local ENUM = {
    outline = Set({ "none", "outline", "thick" }),
    notifyOutline = Set({ "shadow", "none", "outline", "thick" }),
    layout = Set({ "horizontal", "vertical" }),
    buttonStyle = Set({ "filled", "outline" }),
    density = Set({ "comfortable", "compact" }),
    tiling = Set({ "auto", "tile", "stretch" }),
    labels = Set({ "hover", "always" }),
    minimapLabels = Set({ "off", "hover", "always" }),
    clicks = Set({ "alt", "altshift", "altright", "none" }),
    pingGesture = Set({ "ctrlalt", "ctrlaltright", "none" }),
    barText = Set({ "count", "number", "label", "none" }),
    channel = Set({ "SFX", "Dialog", "Ambience", "Master" }),
    footer = Set({ "subtle", "hidden", "normal" }),
    dividers = Set({ "subtle", "full" }),
    scrollbar = Set({ "slim", "original" }),
    stepLabel = Set({ "step", "total", "percent", "both" }),
    timeOutline = Set({ "inherit", "none", "outline", "thick" }),
    gradient = Set({ "none", "horizontal", "vertical" }),
    shape = Set({ "round", "square" }),
    reveal = Set({ "compare", "alt", "ctrl", "always" }),
    strictness = Set({ "cautious", "balanced", "eager" }),
    bagStyle = Set({ "gold", "gilded", "green", "badge" }),
    clock = Set({ "12", "24" }),
    gives = Set({ "share", "owed" }),
    sellMode = Set({ "direct", "ellesmere" }),
    restockMode = Set({ "ask", "auto" }),
}

---------------------------------------------------------------------------
-- Timeflow's choices for single abilities: { spells = { { name, track, removed, countdown, outline, shadow, sound,
-- lane, ready, id }, ... } },
-- by spell name. Applying merges: what the share says about an ability is set, everything else is kept.
---------------------------------------------------------------------------
local TimeflowSpells = {}
local RULE_FIELDS = { "track", "removed", "item", "countdown", "outline", "shadow", "sound", "lane", "ready", "id" }
local RULE_MAX = 300

local function TimeflowRuleValue(field, v)
    if field == "lane" then
        for _, c in ipairs(R.TimeflowConfig.LANES) do if c[1] == v then return true end end
    elseif field == "ready" then
        for _, c in ipairs(R.TimeflowConfig.BEHAVIORS) do if c[1] == v then return true end end
    elseif field == "outline" then
        for _, c in ipairs(R.TimeflowConfig.CHOICES.textOutline) do if c[1] == v then return true end end
    elseif field == "sound" and R.TimeflowConfig.SoundRule then
        return R.TimeflowConfig.SoundRule(v)
    elseif field == "id" or field == "item" then
        return Whole(v) and v >= 1 and v <= L.line
    else
        return type(v) == "boolean"
    end
    return false
end

-- This character's rules as { { name, track, ... } }, by name; only what is valid.
local function TimeflowRules()
    local out = {}
    for name, rule in pairs(R.TimeflowConfig.Rules()) do
        local e = { name = name }
        for _, field in ipairs(RULE_FIELDS) do
            if rule[field] ~= nil and TimeflowRuleValue(field, rule[field]) then e[field] = rule[field] end
        end
        if PlainText(name, 80) and next(e, next(e)) ~= nil then out[#out + 1] = e end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

function TimeflowSpells.usable() return R.TimeflowConfig ~= nil and R.TimeflowConfig.CanEdit() end
function TimeflowSpells.count() return #TimeflowRules() end
function TimeflowSpells.label(n) return n == 1 and "1 ability" or (("%d abilities"):format(n)) end

function TimeflowSpells.export()
    local list = TimeflowRules()
    for i = #list, RULE_MAX + 1, -1 do list[i] = nil end
    if #list == 0 then return nil end
    return { spells = list }
end

function TimeflowSpells.clean(raw)
    if not R.TimeflowConfig then return nil, "feature" end
    if type(raw) ~= "table" or type(raw.spells) ~= "table" then return nil, "shape" end
    local n = 0
    for k in pairs(raw.spells) do
        if type(k) ~= "number" then return nil, "shape" end
        n = n + 1
        if n > RULE_MAX then return nil, "too-large" end
    end
    local out, seen, values = {}, {}, 0
    for i = 1, n do
        local e = raw.spells[i]
        if type(e) ~= "table" or not PlainText(e.name, 80) or seen[e.name] then return nil, "invalid" end
        seen[e.name] = true
        local clean = { name = e.name }
        values = values + 1
        for _, field in ipairs(RULE_FIELDS) do
            if e[field] ~= nil then
                if not TimeflowRuleValue(field, e[field]) then return nil, "invalid" end
                clean[field] = e[field]
                values = values + 1
            end
        end
        out[#out + 1] = clean
    end
    if #out == 0 then return nil, "empty" end
    return { spells = out }, values
end

function TimeflowSpells.plan(clean)
    local rules, changes = R.TimeflowConfig.Rules(), {}
    for _, e in ipairs(clean.spells) do
        local cur, what = rules[e.name], {}
        for _, field in ipairs(RULE_FIELDS) do
            if e[field] ~= nil and (not cur or cur[field] ~= e[field]) then
                what[#what + 1] = ("%s %s"):format(field, Show(e[field]))
            end
        end
        if #what > 0 then changes[#changes + 1] = { entry = e, had = cur ~= nil, what = table.concat(what, ", ") } end
    end
    return changes
end

function TimeflowSpells.review(clean)
    local changes, rows = TimeflowSpells.plan(clean), {}
    for _, c in ipairs(changes) do
        rows[#rows + 1] = { label = c.entry.name, key = "spell:" .. c.entry.name, old = c.had and "your choice" or "automatic", new = c.what }
    end
    return rows, #clean.spells - #changes
end

local function TimeflowSaved()
    if type(TwichUIDB.ui) ~= "table" then TwichUIDB.ui = {} end
    if type(TwichUIDB.ui.timeflow) ~= "table" then TwichUIDB.ui.timeflow = { version = R.TimeflowConfig.VERSION } end
    local saved = TwichUIDB.ui.timeflow
    if type(saved.spells) ~= "table" then saved.spells = {} end
    return saved.spells
end

function TimeflowSpells.apply(clean, plan, deferRefresh)
    local spells, undo = TimeflowSaved(), {}
    for _, c in ipairs(plan) do
        local name = c.entry.name
        undo[#undo + 1] = { name = name, old = type(spells[name]) == "table" and Copy(spells[name]) or nil }
        local rule = type(spells[name]) == "table" and Copy(spells[name]) or {}
        for _, field in ipairs(RULE_FIELDS) do
            if c.entry[field] ~= nil then rule[field] = c.entry[field] end
        end
        -- tracking it in the share brings back an ability taken off the list here
        if c.entry.track == true and not c.entry.removed then rule.removed = nil end
        spells[name] = rule
    end
    if not deferRefresh then R.TimeflowConfig.Notify("spells") end
    return undo
end

function TimeflowSpells.restore(records)
    if not TimeflowSpells.usable() then return 0 end
    local spells, n = TimeflowSaved(), 0
    for _, r in ipairs(records) do
        if type(r) == "table" and type(r.name) == "string" then
            spells[r.name] = type(r.old) == "table" and Copy(r.old) or nil
            n = n + 1
        end
    end
    R.TimeflowConfig.Notify("spells")
    return n
end

---------------------------------------------------------------------------
-- Auraweave's buff, debuff and player bar looks, which differ from the shared design only where changed:
-- { looks = { { scope, key, value }, ... } }. Applying merges: the share's changes are set, yours are kept.
---------------------------------------------------------------------------
local AuraweaveLooks = {}
local LOOK_SCOPES = { "helpful", "harmful", "player" }
local LOOK_SCOPE_LABEL = { helpful = "Buff bars", harmful = "Debuff bars", player = "Player bars" }

local function AuraweaveScope(scope, create)
    local saved = TwichUIDB.ui and TwichUIDB.ui.auraweave
    if type(saved) ~= "table" then
        if not create then return nil end
        if type(TwichUIDB.ui) ~= "table" then TwichUIDB.ui = {} end
        saved = { version = R.AuraweaveConfig.VERSION }
        TwichUIDB.ui.auraweave = saved
    end
    if type(saved.appearance) ~= "table" then
        if not create then return nil end
        saved.appearance = {}
    end
    if type(saved.appearance[scope]) ~= "table" then
        if not create then return nil end
        saved.appearance[scope] = {}
    end
    return saved.appearance[scope]
end

local function AuraweaveOverrides()
    local AC, out = R.AuraweaveConfig, {}
    for _, scope in ipairs(LOOK_SCOPES) do
        local t = AuraweaveScope(scope)
        local keys = {}
        for key in pairs(t or {}) do
            if AC.SCOPED[key] and AC.Valid(key, t[key]) then keys[#keys + 1] = key end
        end
        table.sort(keys)
        for _, key in ipairs(keys) do out[#out + 1] = { scope = scope, key = key, value = t[key] } end
    end
    return out
end

function AuraweaveLooks.usable() return R.AuraweaveConfig ~= nil and R.AuraweaveConfig.CanEdit() end
function AuraweaveLooks.count() return #AuraweaveOverrides() end
function AuraweaveLooks.label(n) return n == 1 and "1 change" or (("%d changes"):format(n)) end

function AuraweaveLooks.export()
    local list = AuraweaveOverrides()
    if #list == 0 then return nil end
    return { looks = list }
end

function AuraweaveLooks.clean(raw)
    local AC = R.AuraweaveConfig
    if not AC then return nil, "feature" end
    if type(raw) ~= "table" or type(raw.looks) ~= "table" then return nil, "shape" end
    local n, max = 0, 0
    for _ in pairs(AC.SCOPED) do max = max + #LOOK_SCOPES end
    for k in pairs(raw.looks) do
        if type(k) ~= "number" then return nil, "shape" end
        n = n + 1
        if n > max then return nil, "too-large" end
    end
    local out, seen = {}, {}
    for i = 1, n do
        local e = raw.looks[i]
        if type(e) ~= "table" or not LOOK_SCOPE_LABEL[e.scope] or type(e.key) ~= "string" or not AC.SCOPED[e.key]
            or not AC.Valid(e.key, e.value) or seen[e.scope .. "." .. e.key] then
            return nil, "invalid"
        end
        seen[e.scope .. "." .. e.key] = true
        out[#out + 1] = { scope = e.scope, key = e.key, value = e.value }
    end
    if #out == 0 then return nil, "empty" end
    return { looks = out }, #out * 3
end

function AuraweaveLooks.plan(clean)
    local changes = {}
    for _, e in ipairs(clean.looks) do
        local t = AuraweaveScope(e.scope)
        local cur
        if t then cur = t[e.key] end
        if cur ~= e.value then changes[#changes + 1] = { entry = e, old = cur } end
    end
    return changes
end

function AuraweaveLooks.review(clean)
    local changes, rows = AuraweaveLooks.plan(clean), {}
    for _, c in ipairs(changes) do
        local e = c.entry
        local old = "as the shared design"
        if c.old ~= nil then old = Show(c.old) end
        rows[#rows + 1] = { label = LOOK_SCOPE_LABEL[e.scope] .. ": " .. TC.Humanize(e.key):lower(), key = e.scope .. "." .. e.key,
            old = old, new = Show(e.value) }
    end
    return rows, #clean.looks - #changes
end

function AuraweaveLooks.apply(clean, plan, deferRefresh)
    local undo = {}
    for _, c in ipairs(plan) do
        local e = c.entry
        local t = AuraweaveScope(e.scope, true)
        undo[#undo + 1] = { scope = e.scope, key = e.key, old = t[e.key] }
        t[e.key] = e.value
    end
    if not deferRefresh then R.AuraweaveConfig.Notify(nil) end
    return undo
end

function AuraweaveLooks.restore(records)
    if not AuraweaveLooks.usable() then return 0 end
    local n = 0
    for _, r in ipairs(records) do
        if type(r) == "table" and LOOK_SCOPE_LABEL[r.scope] and type(r.key) == "string" then
            AuraweaveScope(r.scope, true)[r.key] = r.old
            n = n + 1
        end
    end
    R.AuraweaveConfig.Notify(nil)
    return n
end

---------------------------------------------------------------------------
-- Layout Studio's saved layouts. A received layout is added to the list and moves nothing by itself: the player
-- applies it from Layout Studio, which shows what will change first.
---------------------------------------------------------------------------
local function Studio() return R.LayoutStudio end

-- One kind of saved entry ("layout" or "preset") as a share group. TC.only[kind] names the one entry to send, set only
-- while Layout Studio's Share is composing that package.
local function Saved(kind, noun, holds)
    local G, field = {}, kind .. "s"
    local function Has(entry)
        for _, mine in ipairs(Studio().List(kind)) do
            local same = mine.name == entry.name
            for _, key in ipairs(holds) do same = same and R.Unlock.Same(mine[key] or {}, entry[key] or {}) end
            if same then return true end
        end
    end

    function G.usable() return R.LayoutStudio ~= nil end
    function G.count() return #Studio().List(kind) end
    function G.label(n) return n == 1 and ("1 " .. noun) or (("%d %ss"):format(n, noun)) end

    function G.export()
        local list, only = {}, TC.only and TC.only[kind]
        for _, entry in ipairs(Studio().List(kind)) do
            if not only or entry.name == only then list[#list + 1] = Studio().Clean(kind, entry) end
        end
        if #list == 0 then return nil end
        return { [field] = list }
    end

    function G.clean(raw)
        if not Studio() then return nil, "feature" end
        if type(raw) ~= "table" or type(raw[field]) ~= "table" then return nil, "shape" end
        local out = {}
        for i = 1, Studio().MAX do
            if raw[field][i] == nil then break end
            local entry = Studio().Clean(kind, raw[field][i])
            if not entry then return nil, "invalid" end
            out[#out + 1] = entry
        end
        if #out == 0 then return nil, "empty" end
        return { [field] = out }
    end

    function G.plan(clean)
        local add, room = {}, Studio().MAX - #Studio().List(kind)
        for _, entry in ipairs(clean[field]) do
            if #add < room and not Has(entry) then add[#add + 1] = entry end
        end
        return add
    end

    function G.review(clean)
        local add, rows = G.plan(clean), {}
        for _, entry in ipairs(add) do
            rows[#rows + 1] = { label = noun:gsub("^%l", string.upper) .. ": " .. entry.name, key = kind .. ":" .. entry.name,
                old = "not saved here", new = kind == "databar" and "added to Instrument Designer" or "added to Layout Studio" }
        end
        return rows, #clean[field] - #add
    end

    function G.apply(_, plan)
        local undo = {}
        for _, entry in ipairs(plan) do
            local added = Studio().Keep(kind, entry)
            if added then undo[#undo + 1] = { name = added.name } end
        end
        return undo
    end

    function G.restore(records)
        local n = 0
        for _, record in ipairs(records) do
            for index, entry in ipairs(Studio().List(kind)) do
                if type(record) == "table" and entry.name == record.name then
                    Studio().Delete(kind, index)
                    n = n + 1
                    break
                end
            end
        end
        return n
    end
    return G
end
local SharedLayouts = Saved("layout", "layout", { "elements", "anchors", "groups" })
local SharedPresets = Saved("preset", "preset", { "switches" })
local SharedDatabars = Saved("databar", "arrangement", { "bar" })
SharedDatabars.depth = 10

---------------------------------------------------------------------------
-- The schema. Built when first needed (the features are all loaded by then, and nothing is built at login).
-- A group whose feature is not there, or whose registry lacks something a field needs, is marked incomplete and
-- shares nothing, rather than sharing part of itself.
---------------------------------------------------------------------------
local function NewGroup(id, label, opts)
    return { id = id, label = label, page = opts and opts.page, note = opts and opts.note, scope = (opts and opts.scope) or "profile",
        fields = {}, index = {}, complete = true }
end

local function AddField(g, f)
    f.group = g.id
    f.scope = f.scope or g.scope
    g.fields[#g.fields + 1] = f
    g.index[f.slot] = g.index[f.slot] or {}
    g.index[f.slot][f.key] = f
end

local function Switches(g, keys)
    for _, key in ipairs(keys) do
        local d = R.DEFAULT_MODULES and R.DEFAULT_MODULES[key]
        if type(d) ~= "boolean" then g.complete = false
        else AddField(g, { slot = "modules", at = { "modules" }, key = key, kind = "bool", default = d, switch = true }) end
    end
end

-- One saved table: keys named explicitly; each key's default and range come from the feature's own registry.
-- at: where it is kept under TwichUIDB. enums: { [key] = set }. kinds: { [key] = "sound" } where a text is not a plain name.
local function Table(g, at, source, keys, enums, kinds, slot)
    local defaults = type(source) == "table" and source.DEFAULTS
    local limits = type(source) == "table" and source.LIMITS or {}
    if type(defaults) ~= "table" then g.complete = false return end
    for _, key in ipairs(keys) do
        local d = defaults[key]
        local f = { slot = slot or at[#at], at = at, key = key, default = d }
        local kind = kinds and kinds[key]
        if d == nil then
            g.complete = false
        elseif kind then
            f.kind = kind
        elseif type(d) == "boolean" then
            f.kind = "bool"
        elseif type(d) == "number" then
            local lim = limits[key]
            if type(lim) ~= "table" then g.complete = false else f.kind, f.min, f.max = "int", lim[1], lim[2] end
        elseif type(d) == "string" then
            local e = enums and enums[key]
            if e then f.kind, f.values = "enum", e
            elseif d:match("^%x%x%x%x%x%x%x%x$") then f.kind = "color"
            elseif d == "" then f.kind = "list"
            else f.kind = "name" end
        else
            g.complete = false
        end
        if f.kind then AddField(g, f) end
    end
end

-- One value of its own, kept at at[key].
local function Scalar(g, at, key, kind, default, extra)
    local f = { slot = at[#at], at = at, key = key, kind = kind, default = default }
    for k, v in pairs(extra or {}) do f[k] = v end
    if default == nil or (kind == "enum" and type(f.values) ~= "table") then g.complete = false return end
    AddField(g, f)
end

local LOOK = { "bgTexture", "bgColor", "bgOpacity", "borderTexture", "borderColor", "borderOpacity", "borderSize" }
local LOOK_TILED = { "bgTexture", "bgColor", "bgOpacity", "bgTiling", "bgTileSize", "bgInset",
    "borderTexture", "borderColor", "borderOpacity", "borderSize" }
local LOOK_ENUMS = { bgTiling = ENUM.tiling }

local function ChoiceSet(list)   -- { { key, label }, ... } -> set of keys
    local s = {}
    for _, c in ipairs(type(list) == "table" and list or {}) do if type(c) == "table" and type(c[1]) == "string" then s[c[1]] = true end end
    return s
end

---------------------------------------------------------------------------
-- Stat weights: the one group that is not flat. By class and talent tree, account-wide.
---------------------------------------------------------------------------
local Weights = {}

local function StatSets()
    local W = R.GearWeights
    if not (W and type(W.EDITOR) == "table" and type(W.ITEM_POINT) == "table") then return nil end
    local all = {}
    for _, group in ipairs(W.EDITOR) do
        for _, stat in ipairs(group[2]) do all[stat] = true end
    end
    local ranked = {}
    for stat in pairs(W.ITEM_POINT) do ranked[stat] = true end
    return all, ranked
end

local function ValidClass(c) return type(c) == "string" and #c >= 1 and #c <= 24 and c:match("^%u+$") ~= nil end
local function ValidLine(n) return Whole(n) and n >= 1 and n <= L.line end

-- A unit's three parts, each validated; nil, reason when one is unusable. Returns { weights, priority, use }.
local function CleanUnit(raw, all, ranked)
    local out = {}
    local n = 0
    if raw.weights ~= nil then
        if type(raw.weights) ~= "table" then return nil end
        out.weights = {}
        for stat, w in pairs(raw.weights) do
            n = n + 1
            if n > L.stats or type(stat) ~= "string" or not all[stat] or not Finite(w) or w < 0 or w > L.weight then return nil end
            out.weights[stat] = w
        end
        if next(out.weights) == nil then out.weights = nil end
    end
    if raw.priority ~= nil then
        if type(raw.priority) ~= "table" then return nil end
        local list, seen, count = {}, {}, 0
        for k in pairs(raw.priority) do
            count = count + 1
            if type(k) ~= "number" or count > L.ranked then return nil end
        end
        for i = 1, count do
            local stat = raw.priority[i]
            if type(stat) ~= "string" or not ranked[stat] or seen[stat] then return nil end
            seen[stat] = true
            list[i] = stat
        end
        if #list > 0 then out.priority = list end
    end
    if raw.use ~= nil then
        if type(raw.use) ~= "boolean" then return nil end
        out.use = raw.use == true or nil
    end
    if not (out.weights or out.priority or out.use) then return nil end
    return out
end

local function Same(a, b)
    if type(a) ~= type(b) then return false end
    if type(a) ~= "table" then return a == b end
    for k, v in pairs(a) do if not Same(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

-- The live tables, as units: { ["CLASS:line"] = { class, line, weights, priority, use } }.
local function LiveUnits()
    local gear = type(TwichUIDB) == "table" and type(TwichUIDB.gear) == "table" and TwichUIDB.gear or {}
    local units = {}
    local function Unit(class, line)
        local key = class .. ":" .. line
        units[key] = units[key] or { class = class, line = line }
        return units[key]
    end
    for field, name in pairs({ weights = "weights", priority = "priority", use = "usePriority" }) do
        local all = gear[name]
        if type(all) == "table" then
            for class, byClass in pairs(all) do
                if ValidClass(class) and type(byClass) == "table" then
                    for line, value in pairs(byClass) do
                        if ValidLine(line) and value ~= nil then Unit(class, line)[field] = value end
                    end
                end
            end
        end
    end
    return units
end

function Weights.export()
    local all, ranked = StatSets()
    if not all then return nil end
    local list = {}
    for _, u in pairs(LiveUnits()) do
        local clean = CleanUnit(u, all, ranked)
        if clean then
            clean.class, clean.line = u.class, u.line
            list[#list + 1] = clean
        end
    end
    table.sort(list, function(a, b) if a.class ~= b.class then return a.class < b.class end return a.line < b.line end)
    if #list > L.units then
        for i = #list, L.units + 1, -1 do list[i] = nil end
    end
    if #list == 0 then return nil end
    return { units = list }
end

-- raw is what arrived. Returns the cleaned group, the number of values, or nil, reason.
function Weights.clean(raw)
    if type(raw) ~= "table" or type(raw.units) ~= "table" then return nil, "shape" end
    local all, ranked = StatSets()
    if not all then return nil, "feature" end
    local out, n, seen = {}, 0, {}
    for k in pairs(raw.units) do
        if type(k) ~= "number" then return nil, "shape" end
        n = n + 1
        if n > L.units then return nil, "too-large" end
    end
    local values = 0
    for i = 1, n do
        local u = raw.units[i]
        if type(u) ~= "table" or not ValidClass(u.class) or not ValidLine(u.line) then return nil, "invalid" end
        local key = u.class .. ":" .. u.line
        if seen[key] then return nil, "invalid" end
        seen[key] = true
        local clean = CleanUnit(u, all, ranked)
        if not clean then return nil, "invalid" end
        clean.class, clean.line = u.class, u.line
        out[#out + 1] = clean
        values = values + 1
        for _ in pairs(clean.weights or {}) do values = values + 1 end
        values = values + (clean.priority and #clean.priority or 0)
    end
    if #out == 0 then return nil, "empty" end
    return { units = out }, values
end

-- The units that applying would change here: { { class, line, what } }.
function Weights.plan(clean)
    local live = LiveUnits()
    local changes = {}
    for _, u in ipairs(clean.units) do
        local cur = live[u.class .. ":" .. u.line] or {}
        local diff = {}
        if not Same(u.weights, cur.weights) then diff[#diff + 1] = "stat weights" end
        if not Same(u.priority, cur.priority) then diff[#diff + 1] = "stat ranking" end
        if (u.use or false) ~= (cur.use or false) then diff[#diff + 1] = "weighing by ranking" end
        if #diff > 0 then changes[#changes + 1] = { class = u.class, line = u.line, what = table.concat(diff, ", ") } end
    end
    return changes
end

local function Gear()
    if type(TwichUIDB.gear) ~= "table" then TwichUIDB.gear = {} end
    local gear = TwichUIDB.gear
    for _, k in ipairs({ "weights", "priority", "usePriority" }) do
        if type(gear[k]) ~= "table" then gear[k] = {} end
    end
    return gear
end

local function WriteUnit(class, line, weights, priority, use)
    local gear = Gear()
    local function Put(name, value)
        local byClass = gear[name][class]
        if type(byClass) ~= "table" then
            if value == nil then return end
            byClass = {}
            gear[name][class] = byClass
        end
        byClass[line] = value
        if next(byClass) == nil then gear[name][class] = nil end
    end
    Put("weights", weights)
    Put("priority", priority)
    Put("usePriority", use)
end

-- Records what the changed units hold now, and puts the shared ones in place. Returns the undo records.
function Weights.apply(clean, plan)
    local live = LiveUnits()
    local changed = {}
    for _, c in ipairs(plan) do changed[c.class .. ":" .. c.line] = true end
    local undo = {}
    for _, u in ipairs(clean.units) do
        local key = u.class .. ":" .. u.line
        if changed[key] then
            local cur = live[key] or {}
            undo[#undo + 1] = { class = u.class, line = u.line, w = Copy(cur.weights), p = Copy(cur.priority), u = cur.use and true or nil }
            WriteUnit(u.class, u.line, Copy(u.weights), Copy(u.priority), u.use)
        end
    end
    return undo
end

function Weights.restore(records)
    local n = 0
    for _, r in ipairs(records) do
        if type(r) == "table" and ValidClass(r.class) and ValidLine(r.line) then
            WriteUnit(r.class, r.line, type(r.w) == "table" and Copy(r.w) or nil, type(r.p) == "table" and Copy(r.p) or nil, r.u == true or nil)
            n = n + 1
        end
    end
    return n
end

-- What every group that isn't flat answers (Weights here, the restock list below):
--   usable(), count(), label(count): whether it can be shared here, how much it holds, its line in the window
--   export() -> data | nil; clean(raw) -> clean, values | nil, reason
--   plan(clean) -> what applying would change; review(clean) -> rows { label, old, new, scope }, unchanged count
--   apply(clean, plan) -> undo records; restore(records) -> how many were put back
function Weights.usable() return StatSets() ~= nil end
function Weights.count() return #((Weights.export() or { units = {} }).units) end
function Weights.label() return "by class and tree" end
function Weights.review(clean)
    local changes = Weights.plan(clean)
    local rows = {}
    for _, c in ipairs(changes) do
        rows[#rows + 1] = { label = ("%s, tree %d"):format(TC.Humanize(c.class:lower()), c.line), old = "your values", new = c.what,
            scope = "account" }
    end
    return rows, #clean.units - #changes
end

---------------------------------------------------------------------------
-- The vendor restocking list (modules/Restock.lua): { items = { { id, target, enabled }, ... } }, in its order. Applying
-- merges by item ID: an item the share names takes the share's target and on/off (a new one goes at the end of
-- your list); items it doesn't name are left as they are, and nothing is removed. Bag counts, merchants and
-- purchases are never part of it.
---------------------------------------------------------------------------
local RestockList = {}

local function RestockRules() return R.Restock and R.Restock.Rules() or {} end

local function ItemLabel(id)
    local name = C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(id)
    if issecretvalue and issecretvalue(name) then name = nil end
    if type(name) == "string" and name ~= "" and not name:find("[%c|]") then return name:sub(1, L.name) end
    return ("Item %d"):format(id)
end

local function RuleText(rule)
    if not rule then return "not on your list" end
    return ("keep %d, %s"):format(rule.target, rule.enabled and "on" or "off")
end

function RestockList.usable() return R.Restock ~= nil end
function RestockList.count() return #RestockRules() end
function RestockList.label(n) return n == 1 and "1 item" or (("%d items"):format(n)) end

function RestockList.export()
    local list = {}
    for i, rule in ipairs(RestockRules()) do list[i] = { id = rule.id, target = rule.target, enabled = rule.enabled } end
    if #list == 0 then return nil end
    return { items = list }
end

function RestockList.clean(raw)
    local RS = R.Restock
    if not RS then return nil, "feature" end
    if type(raw) ~= "table" or type(raw.items) ~= "table" then return nil, "shape" end
    local n = 0
    for k in pairs(raw.items) do
        if type(k) ~= "number" then return nil, "shape" end
        n = n + 1
        if n > RS.MAX_ITEMS then return nil, "too-large" end
    end
    local out, seen = {}, {}
    for i = 1, n do
        local e = raw.items[i]
        if type(e) ~= "table" or type(e.enabled) ~= "boolean" then return nil, "invalid" end
        local rule = RS.CleanRule(e)
        if not rule or seen[rule.id] then return nil, "invalid" end
        seen[rule.id] = true
        out[#out + 1] = rule
    end
    if #out == 0 then return nil, "empty" end
    return { items = out }, #out * 3
end

-- { { id, old = rule or nil, new = rule } } for each item that would change, in the share's order; items that would
-- not fit on a full list are counted in .full.
function RestockList.plan(clean)
    local live, byId = RestockRules(), {}
    for _, rule in ipairs(live) do byId[rule.id] = rule end
    local changes, room = { full = 0 }, R.Restock.MAX_ITEMS - #live
    for _, rule in ipairs(clean.items) do
        local cur = byId[rule.id]
        if not cur then
            if room > 0 then
                room = room - 1
                changes[#changes + 1] = { id = rule.id, new = rule }
            else
                changes.full = changes.full + 1
            end
        elseif cur.target ~= rule.target or cur.enabled ~= rule.enabled then
            changes[#changes + 1] = { id = rule.id, old = cur, new = rule }
        end
    end
    return changes
end

function RestockList.review(clean)
    local changes = RestockList.plan(clean)
    local rows = {}
    for _, c in ipairs(changes) do
        -- keyed by item ID, so a name that loads between the review and the approval doesn't change what was approved
        rows[#rows + 1] = { label = ItemLabel(c.id), key = "item:" .. c.id, old = RuleText(c.old), new = RuleText(c.new) }
    end
    if changes.full > 0 then
        rows[#rows + 1] = { label = "Items that don't fit", key = "full", old = "your full list", new = ("%d left out"):format(changes.full) }
    end
    return rows, #clean.items - #changes - changes.full
end

-- Plain writes into the restock list in use. Returns undo records: { id, had, target, enabled, at }.
function RestockList.apply(clean, plan)
    if type(TwichUIDB.ui) ~= "table" then TwichUIDB.ui = {} end
    local ui = TwichUIDB.ui
    if type(ui.restock) ~= "table" then ui.restock = {} end
    local list = RestockRules()
    local undo = {}
    for _, c in ipairs(plan) do
        local at
        for i, rule in ipairs(list) do if rule.id == c.id then at = i end end
        if at then
            undo[#undo + 1] = { id = c.id, had = true, target = list[at].target, enabled = list[at].enabled, at = at }
            list[at] = { id = c.id, target = c.new.target, enabled = c.new.enabled }
        else
            undo[#undo + 1] = { id = c.id, had = false }
            list[#list + 1] = { id = c.id, target = c.new.target, enabled = c.new.enabled }
        end
    end
    ui.restock.items = list
    return undo
end

function RestockList.restore(records)
    local RS = R.Restock
    if not RS then return 0 end
    if type(TwichUIDB.ui) ~= "table" then TwichUIDB.ui = {} end
    if type(TwichUIDB.ui.restock) ~= "table" then TwichUIDB.ui.restock = {} end
    local list = RestockRules()
    local n = 0
    for i = #records, 1, -1 do
        local u = records[i]
        if type(u) == "table" and type(u.id) == "number" then
            local at
            for j, rule in ipairs(list) do if rule.id == u.id then at = j end end
            if u.had == true then
                local rule = RS.CleanRule({ id = u.id, target = u.target, enabled = u.enabled })
                if rule then
                    if at then list[at] = rule else table.insert(list, math.min(math.max(1, tonumber(u.at) or #list + 1), #list + 1), rule) end
                    n = n + 1
                end
            elseif at then
                table.remove(list, at)
                n = n + 1
            end
        end
    end
    TwichUIDB.ui.restock.items = list
    return n
end

-- What an import means for spending, said in the review apart from the list of values.
local function RestockSpending(vals)
    local RS = R.Restock
    local out = {}
    local t = vals and vals.restock
    if not (RS and t) then return out end
    if t.mode == "auto" and RS.Get("mode") ~= "auto" then
        if RS.Acknowledged() then
            out[#out + 1] = "Vendor restocking: chooses Purchase automatically. You confirmed automatic buying on this account, so while restocking is on it buys at merchants without asking."
        else
            out[#out + 1] = "Vendor restocking: chooses Purchase automatically. It keeps asking before each purchase until you confirm automatic buying yourself (Vendor restocking settings)."
        end
    elseif t.mode == "ask" and RS.Get("mode") == "auto" then
        out[#out + 1] = "Vendor restocking: asks before purchasing again."
    end
    local useLimit = t.useLimit
    if useLimit == nil then useLimit = RS.Get("useLimit") end
    local limit = t.limit or RS.Get("limit")
    if useLimit ~= RS.Get("useLimit") or (useLimit and limit ~= RS.Get("limit")) then
        out[#out + 1] = useLimit and ("Vendor restocking: spending limit for a visit set to %s."):format(RS.MoneyText(limit))
            or "Vendor restocking: no spending limit of its own (only the money you have)."
    end
    return out
end

local function RestockItemsSpending(clean)
    local changes = RestockList.plan(clean)
    local enabled = 0
    for _, c in ipairs(changes) do if c.new.enabled then enabled = enabled + 1 end end
    if #changes == 0 then return {} end
    return { ("Vendor restocking: changes %s on your restock list, %d of them on. While restocking is on, merchants that sell them are bought from (asked first unless you confirmed automatic buying)."):format(
        RestockList.label(#changes), enabled) }
end

---------------------------------------------------------------------------
-- The ammunition registered for reminders about ammunition (reminders/AmmoItems.lua): { items = { { id, kind }, ... } }, kind "arrow" or
-- "bullet". Applying merges by item ID: an item the share names takes the share's kind (a new one goes at the end of your
-- list); items it doesn't name are left as they are, and nothing is removed. Registering says only what an ID is; it
-- never says anything is equipped or carried, and nothing about your bags or equipment is part of it.
---------------------------------------------------------------------------
local AmmoList = {}

local function AmmoEntries() return R.AmmoItems and R.AmmoItems.List() or {} end

local function AmmoKindText(entry)
    if not entry then return "not on your list" end
    return R.AmmoItems.KindLabel(entry.kind):lower()
end

function AmmoList.usable() return R.AmmoItems ~= nil end
function AmmoList.count() return #AmmoEntries() end
function AmmoList.label(n) return n == 1 and "1 item" or (("%d items"):format(n)) end

function AmmoList.export()
    local list = {}
    for i, e in ipairs(AmmoEntries()) do list[i] = { id = e.id, kind = e.kind } end
    if #list == 0 then return nil end
    return { items = list }
end

function AmmoList.clean(raw)
    local AI = R.AmmoItems
    if not AI then return nil, "feature" end
    if type(raw) ~= "table" or type(raw.items) ~= "table" then return nil, "shape" end
    local n = 0
    for k in pairs(raw.items) do
        if type(k) ~= "number" then return nil, "shape" end
        n = n + 1
        if n > AI.MAX then return nil, "too-large" end
    end
    local out, seen = {}, {}
    for i = 1, n do
        local entry = AI.CleanEntry(raw.items[i])
        if not entry or seen[entry.id] then return nil, "invalid" end
        seen[entry.id] = true
        out[#out + 1] = entry
    end
    if #out == 0 then return nil, "empty" end
    return { items = out }, #out * 2
end

-- { { id, old = entry or nil, new = entry } } for each item that would change, in the share's order; items that would not
-- fit on a full list are counted in .full.
function AmmoList.plan(clean)
    local live, byId = AmmoEntries(), {}
    for _, e in ipairs(live) do byId[e.id] = e end
    local changes, room = { full = 0 }, R.AmmoItems.MAX - #live
    for _, e in ipairs(clean.items) do
        local cur = byId[e.id]
        if not cur then
            if room > 0 then
                room = room - 1
                changes[#changes + 1] = { id = e.id, new = e }
            else
                changes.full = changes.full + 1
            end
        elseif cur.kind ~= e.kind then
            changes[#changes + 1] = { id = e.id, old = cur, new = e }
        end
    end
    return changes
end

function AmmoList.review(clean)
    local changes = AmmoList.plan(clean)
    local rows = {}
    for _, c in ipairs(changes) do
        -- keyed by item ID, so a name that loads between the review and the approval doesn't change what was approved
        rows[#rows + 1] = { label = ItemLabel(c.id), key = "item:" .. c.id, old = AmmoKindText(c.old), new = AmmoKindText(c.new) }
    end
    if changes.full > 0 then
        rows[#rows + 1] = { label = "Items that don't fit", key = "full", old = "your full list", new = ("%d left out"):format(changes.full) }
    end
    return rows, #clean.items - #changes - changes.full
end

local function WriteAmmo(list, deferRefresh)
    if type(TwichUIDB.ui) ~= "table" then TwichUIDB.ui = {} end
    local ui = TwichUIDB.ui
    if type(ui.ammoCustom) ~= "table" then ui.ammoCustom = {} end
    ui.ammoCustom.items = list
    -- what was built from the list is dropped, the page redraws, and running reminders read their ammunition again
    if not deferRefresh then
        if R.AmmoItems then R.AmmoItems.Reindex() end
        if R.Reminders then R.Reminders.Invalidate() end
    end
end

-- Plain writes into the list in use. Returns undo records: { id, had, kind, at }.
function AmmoList.apply(clean, plan, deferRefresh)
    local list = AmmoEntries()
    local undo = {}
    for _, c in ipairs(plan) do
        local at
        for i, e in ipairs(list) do if e.id == c.id then at = i end end
        if at then
            undo[#undo + 1] = { id = c.id, had = true, kind = list[at].kind, at = at }
            list[at] = { id = c.id, kind = c.new.kind }
        else
            undo[#undo + 1] = { id = c.id, had = false }
            list[#list + 1] = { id = c.id, kind = c.new.kind }
        end
    end
    WriteAmmo(list, deferRefresh)
    return undo
end

function AmmoList.restore(records)
    local AI = R.AmmoItems
    if not AI then return 0 end
    local list = AmmoEntries()
    local n = 0
    for i = #records, 1, -1 do
        local u = records[i]
        if type(u) == "table" and type(u.id) == "number" then
            local at
            for j, e in ipairs(list) do if e.id == u.id then at = j end end
            if u.had == true then
                local entry = AI.CleanEntry({ id = u.id, kind = u.kind })
                if entry then
                    if at then list[at] = entry else table.insert(list, math.min(math.max(1, tonumber(u.at) or #list + 1), #list + 1), entry) end
                    n = n + 1
                end
            elseif at then
                table.remove(list, at)
                n = n + 1
            end
        end
    end
    WriteAmmo(list)
    return n
end

---------------------------------------------------------------------------
-- Healer Watch's chat phrases (healer/Config.lua): { phrases = { { text, mode }, ... } }, mode "word" or "exact", each
-- checked as the feature checks its own (cleaned text only: a phrase that isn't already clean refuses the group).
-- Applying merges by the phrase's text: a phrase the share names takes the share's way of matching, or goes at the end of
-- your list while there is room; nothing is removed. Undo puts your list back exactly as it was (the default three
-- included, when you had never changed it). A phrase is literal text; it is never run or used as a pattern.
---------------------------------------------------------------------------
local HealerPhrases = {}

local function PhraseList() return R.HealerWatch and R.HealerWatch.Phrases() or {} end

local function PhraseMode(entry)
    if not entry then return "not on your list" end
    return entry.mode == "exact" and "whole message" or "whole words"
end

function HealerPhrases.usable() return R.HealerWatch ~= nil end
function HealerPhrases.count() return #PhraseList() end
function HealerPhrases.label(n) return n == 1 and "1 phrase" or (("%d phrases"):format(n)) end

function HealerPhrases.export()
    local list = {}
    for i, p in ipairs(PhraseList()) do list[i] = { text = p.text, mode = p.mode } end
    if #list == 0 then return nil end
    return { phrases = list }
end

function HealerPhrases.clean(raw)
    local HW = R.HealerWatch
    if not HW then return nil, "feature" end
    if type(raw) ~= "table" or type(raw.phrases) ~= "table" then return nil, "shape" end
    local n = 0
    for k in pairs(raw.phrases) do
        if type(k) ~= "number" then return nil, "shape" end
        n = n + 1
        if n > HW.MAX_PHRASES then return nil, "too-large" end
    end
    local out, seen = {}, {}
    for i = 1, n do
        local p = raw.phrases[i]
        if type(p) ~= "table" or (p.mode ~= "word" and p.mode ~= "exact") then return nil, "invalid" end
        local text = HW.CleanPhrase(p.text)
        if not text or text ~= p.text or seen[text] then return nil, "invalid" end
        seen[text] = true
        out[#out + 1] = { text = text, mode = p.mode }
    end
    if #out == 0 then return nil, "empty" end
    return { phrases = out }, #out * 2
end

-- { { text, old = entry or nil, new = entry } } for each phrase that would change, in the share's order; phrases that
-- would not fit on a full list are counted in .full.
function HealerPhrases.plan(clean)
    local live, byText = PhraseList(), {}
    for _, p in ipairs(live) do byText[p.text] = byText[p.text] or p end
    local changes, room = { full = 0 }, R.HealerWatch.MAX_PHRASES - #live
    for _, p in ipairs(clean.phrases) do
        local cur = byText[p.text]
        if not cur then
            if room > 0 then
                room = room - 1
                changes[#changes + 1] = { text = p.text, new = p }
            else
                changes.full = changes.full + 1
            end
        elseif cur.mode ~= p.mode then
            changes[#changes + 1] = { text = p.text, old = cur, new = p }
        end
    end
    return changes
end

function HealerPhrases.review(clean)
    local changes = HealerPhrases.plan(clean)
    local rows = {}
    for _, ch in ipairs(changes) do
        rows[#rows + 1] = { label = "\"" .. ch.text .. "\"", key = "phrase:" .. ch.text, old = PhraseMode(ch.old), new = PhraseMode(ch.new) }
    end
    if changes.full > 0 then
        rows[#rows + 1] = { label = "Phrases that don't fit", key = "full", old = "your full list", new = ("%d left out"):format(changes.full) }
    end
    return rows, #clean.phrases - #changes - changes.full
end

local function HealerWatchTable()
    if type(TwichUIDB.ui) ~= "table" then TwichUIDB.ui = {} end
    local ui = TwichUIDB.ui
    if type(ui.healerWatch) ~= "table" then ui.healerWatch = {} end
    return ui.healerWatch
end

-- Plain writes into the list in use. Returns one undo record: { count, had (whether a list of your own was stored),
-- list (a copy of it) }.
function HealerPhrases.apply(clean, plan)
    local t = HealerWatchTable()
    local had = type(t.phrases) == "table"
    local before = {}
    for i, p in ipairs(had and PhraseList() or {}) do before[i] = { text = p.text, mode = p.mode } end
    local list = PhraseList()
    for _, ch in ipairs(plan) do
        local at
        for i, p in ipairs(list) do if not at and p.text == ch.text then at = i end end
        if at then list[at] = { text = ch.text, mode = ch.new.mode } else list[#list + 1] = { text = ch.text, mode = ch.new.mode } end
    end
    t.phrases = list
    return { count = #plan, had = had, list = before }
end

function HealerPhrases.restore(records)
    local HW = R.HealerWatch
    if not HW or type(records) ~= "table" then return 0 end
    local t = HealerWatchTable()
    if records.had ~= true then
        t.phrases = nil
    else
        local list = {}
        for _, p in ipairs(type(records.list) == "table" and records.list or {}) do
            local text = type(p) == "table" and HW.CleanPhrase(p.text) or nil
            if text and (p.mode == "word" or p.mode == "exact") and #list < HW.MAX_PHRASES then list[#list + 1] = { text = text, mode = p.mode } end
        end
        t.phrases = list
    end
    return type(records.count) == "number" and records.count or 1
end

---------------------------------------------------------------------------
-- Hazard alerts' rules (hazard/Config.lua): { rules = { { name, spell, trigger, category, throttle, enabled }, ... },
-- off = { builtinRuleId, ... } }. Every field is checked as the feature checks its own; one that fails refuses the group.
-- Applying merges: a rule is matched by its spell and trigger and takes the share's name, category, cooldown and on/off
-- (a new one goes at the end, while there is room); a built-in rule the share turns off is turned off. Nothing is removed
-- and nothing is turned back on. A rule only names an aura; it plays no sound until the alerts are on and the category has
-- one. Undo puts the rules and the built-in choices back exactly as they were.
---------------------------------------------------------------------------
local HazardRules = {}

local function HzRuleText(rule)
    if not rule then return "not on your list" end
    local cat = R.Hazard.CATEGORY[rule.category]
    return ("%s, %s, %ds, %s"):format(cat and cat[2] or rule.category, R.Hazard.TRIGGER[rule.trigger][2]:lower(), rule.throttle, rule.enabled and "on" or "off")
end

function HazardRules.usable() return R.Hazard ~= nil end
function HazardRules.count()
    local n = R.Hazard.Count()
    for _ in pairs(R.Hazard.BuiltinOff()) do n = n + 1 end
    return n
end
function HazardRules.label(n) return n == 1 and "1 rule" or (("%d rules"):format(n)) end

function HazardRules.export()
    local HZ = R.Hazard
    local rules, off = {}, {}
    for i, r in ipairs(HZ.List()) do
        rules[i] = { name = r.name, spell = r.spell, trigger = r.trigger, category = r.category, throttle = r.throttle, enabled = r.enabled }
    end
    for id in pairs(HZ.BuiltinOff()) do off[#off + 1] = id end
    table.sort(off)
    if #rules == 0 and #off == 0 then return nil end
    return { rules = rules, off = off }
end

function HazardRules.clean(raw)
    local HZ = R.Hazard
    if not HZ then return nil, "feature" end
    if type(raw) ~= "table" then return nil, "shape" end
    local rules, off = {}, {}
    local seen = {}
    if raw.rules ~= nil then
        if type(raw.rules) ~= "table" then return nil, "shape" end
        local n = 0
        for k in pairs(raw.rules) do
            if type(k) ~= "number" then return nil, "shape" end
            n = n + 1
            if n > HZ.MAX_CUSTOM then return nil, "too-large" end
        end
        for i = 1, n do
            local r = raw.rules[i]
            if type(r) ~= "table" then return nil, "invalid" end
            local rule = HZ.CleanRule({ id = "c0", enabled = r.enabled, name = r.name, spell = r.spell, trigger = r.trigger,
                category = r.category, throttle = r.throttle })
            local key = rule and (rule.spell .. ":" .. rule.trigger)
            if not rule or seen[key] then return nil, "invalid" end
            seen[key] = true
            rules[#rules + 1] = rule
        end
    end
    if raw.off ~= nil then
        if type(raw.off) ~= "table" then return nil, "shape" end
        local n, ids = 0, {}
        for k, id in pairs(raw.off) do
            if type(k) ~= "number" then return nil, "shape" end
            n = n + 1
            if n > HZ.MAX_BUILTIN_OFF then return nil, "too-large" end
            if not HZ.ValidRuleId(id) or ids[id] then return nil, "invalid" end
            ids[id] = true
        end
        for i = 1, n do off[#off + 1] = raw.off[i] end
    end
    if #rules == 0 and #off == 0 then return nil, "empty" end
    return { rules = rules, off = off }, (#rules + #off) * 2
end

-- { { rule = new, old = existing or nil } or { off = id } ... }; rules that would not fit are counted in .full.
function HazardRules.plan(clean)
    local HZ = R.Hazard
    local changes = { full = 0 }
    local room = HZ.MAX_CUSTOM - HZ.Count()
    for _, new in ipairs(clean.rules) do
        local old = HZ.Duplicate(new.spell, new.trigger)
        if not old then
            if room > 0 then
                room = room - 1
                changes[#changes + 1] = { rule = new }
            else
                changes.full = changes.full + 1
            end
        elseif old.name ~= new.name or old.category ~= new.category or old.throttle ~= new.throttle or old.enabled ~= new.enabled then
            changes[#changes + 1] = { rule = new, old = old }
        end
    end
    local current = HZ.BuiltinOff()
    for _, id in ipairs(clean.off) do
        if not current[id] then changes[#changes + 1] = { off = id } end
    end
    return changes
end

function HazardRules.review(clean)
    local changes = HazardRules.plan(clean)
    local rows = {}
    for _, c in ipairs(changes) do
        if c.rule then
            rows[#rows + 1] = { label = c.rule.name, key = "hazard:" .. c.rule.spell .. ":" .. c.rule.trigger, old = HzRuleText(c.old), new = HzRuleText(c.rule) }
        else
            rows[#rows + 1] = { label = "Built-in rule " .. c.off, key = "hazard-off:" .. c.off, old = "on", new = "off" }
        end
    end
    if changes.full > 0 then
        rows[#rows + 1] = { label = "Rules that don't fit", key = "full", old = "your full list", new = ("%d left out"):format(changes.full) }
    end
    return rows, #clean.rules + #clean.off - #changes - changes.full
end

local function HzStore(name, create)
    if type(TwichUIDB.ui) ~= "table" then TwichUIDB.ui = {} end
    local ui = TwichUIDB.ui
    if type(ui[name]) ~= "table" then
        if not create then return nil end
        ui[name] = {}
    end
    return ui[name]
end

-- Plain writes. Returns undo records: { rule = id, had = false } | { rule = id, had = true, old = rule } | { off = id }.
function HazardRules.apply(clean, plan, deferRefresh)
    local HZ = R.Hazard
    local undo = {}
    local store = HzStore("hazardCustom", true)
    if type(store.rules) ~= "table" then store.rules = {} end
    for _, c in ipairs(plan) do
        if c.rule then
            if c.old then
                for i, stored in ipairs(store.rules) do
                    if type(stored) == "table" and stored.id == c.old.id then
                        undo[#undo + 1] = { rule = c.old.id, had = true, old = HZ.CleanRule(stored) }
                        store.rules[i] = { id = c.old.id, enabled = c.rule.enabled, name = c.rule.name, spell = c.rule.spell,
                            trigger = c.rule.trigger, category = c.rule.category, throttle = c.rule.throttle }
                    end
                end
            else
                local n = type(store.next) == "number" and store.next or 0
                local taken = {}
                for _, r in ipairs(store.rules) do if type(r) == "table" then taken[r.id] = true end end
                repeat n = n + 1 until not taken["c" .. n]
                store.next = n
                local id = "c" .. n
                store.rules[#store.rules + 1] = { id = id, enabled = c.rule.enabled, name = c.rule.name, spell = c.rule.spell,
                    trigger = c.rule.trigger, category = c.rule.category, throttle = c.rule.throttle }
                undo[#undo + 1] = { rule = id, had = false }
            end
        else
            local b = HzStore("hazardBuiltin", true)
            if type(b.off) ~= "table" then b.off = {} end
            b.off[c.off] = true
            undo[#undo + 1] = { off = c.off }
        end
    end
    if not deferRefresh then HZ.Invalidate() end
    return undo
end

function HazardRules.restore(records)
    local HZ = R.Hazard
    if not HZ then return 0 end
    local n = 0
    local store = HzStore("hazardCustom", false)
    for i = #records, 1, -1 do
        local u = records[i]
        if type(u) == "table" then
            if type(u.off) == "string" then
                local b = HzStore("hazardBuiltin", false)
                if b and type(b.off) == "table" and b.off[u.off] then b.off[u.off] = nil; n = n + 1 end
            elseif type(u.rule) == "string" and store and type(store.rules) == "table" then
                for j, stored in ipairs(store.rules) do
                    if type(stored) == "table" and stored.id == u.rule then
                        if u.had == true then
                            local old = HZ.CleanRule(u.old)
                            if old then store.rules[j] = old; n = n + 1 end
                        else
                            table.remove(store.rules, j)
                            n = n + 1
                        end
                        break
                    end
                end
            end
        end
    end
    HZ.Invalidate()
    return n
end

---------------------------------------------------------------------------
-- Chat cleaning's channels and rules (modules/ChatClean.lua): { channels = { [key] = { on, spam, repeats, recruit,
-- politics, lgbt, olympus, label } }, rules = { { name, mode, text, case, enabled, all, channels }, ... } }. Every channel key, flag, label and
-- rule is checked as the feature checks its own (a Lua pattern for shape and cost too); one that fails refuses the
-- group. Applying merges: a channel the share names takes the share's choice, a rule is matched by what it matches
-- (mode, case and text) and takes the share's name, on/off and channels, a new one goes at the end; nothing is
-- removed. Hidden messages, senders, counts and the repeat memory are never part of it. Undo puts back the channel
-- choices and rules exactly as they were.
---------------------------------------------------------------------------
local ChatCleanConfig = {}
local CC_FLAGS = { "on", "spam", "repeats", "recruit", "politics", "lgbt", "olympus" }

local function CCPlain(text) return R.ChatCleanMatch and R.ChatCleanMatch.Plain(text) or tostring(text) end

local function RuleIdentity(r) return r.mode .. "\0" .. (r.case and "1" or "0") .. "\0" .. r.text end

local function SameSet(a, b)
    for k in pairs(a) do if not b[k] then return false end end
    for k in pairs(b) do if not a[k] then return false end end
    return true
end

local function ChannelText(e)
    if not (e and e.on) then return "not cleaned" end
    local what = {}
    for _, c in ipairs(R.ChatClean.CATEGORIES) do if e[c.key] then what[#what + 1] = c.short:lower() end end
    return #what > 0 and ("cleaned: " .. table.concat(what, ", ")) or "cleaned: custom rules only"
end

local function ChatRuleText(r)
    if not r then return "not in your rules" end
    local where
    if r.all then where = "all cleaned channels"
    else
        local names = {}
        for key in pairs(r.channels) do names[#names + 1] = R.ChatClean.ChannelLabel(key) end
        table.sort(names)
        where = table.concat(names, ", ")
    end
    return CCPlain(("%s, %s%s"):format(r.enabled and "on" or "off", where, r.name and (", named \"" .. r.name .. "\"") or ""))
end

function ChatCleanConfig.usable() return R.ChatClean ~= nil and R.ChatCleanMatch ~= nil end
function ChatCleanConfig.count()
    local n = #R.ChatClean.Rules()
    for _ in pairs(R.ChatClean.Channels()) do n = n + 1 end
    return n
end
function ChatCleanConfig.label() return "channels and rules" end

function ChatCleanConfig.export()
    local CC = R.ChatClean
    local channels, rules = {}, {}
    for key, e in pairs(CC.Channels()) do
        channels[key] = { on = e.on, spam = e.spam, repeats = e.repeats, recruit = e.recruit, politics = e.politics,
            lgbt = e.lgbt, olympus = e.olympus, label = e.label }
    end
    for i, r in ipairs(CC.Rules()) do
        local copy = CC.CopyRule(r)
        copy.id = nil
        rules[i] = copy
    end
    return { channels = channels, rules = rules }
end

function ChatCleanConfig.clean(raw)
    local CC = R.ChatClean
    if not CC then return nil, "feature" end
    if type(raw) ~= "table" then return nil, "shape" end
    local out, values = { channels = {}, rules = {} }, 0
    if raw.channels ~= nil then
        if type(raw.channels) ~= "table" then return nil, "shape" end
        local n = 0
        for key, e in pairs(raw.channels) do
            n = n + 1
            if n > CC.MAX_CHANNELS then return nil, "too-large" end
            if not CC.ValidKey(key) or type(e) ~= "table" then return nil, "invalid" end
            for _, flag in ipairs(CC_FLAGS) do
                if e[flag] ~= nil and type(e[flag]) ~= "boolean" then return nil, "invalid" end
            end
            if e.label ~= nil and not PlainText(e.label, CC.LABEL_MAX * 4) then return nil, "invalid" end
            out.channels[key] = CC.CleanChannel(e)
            values = values + 5
        end
    end
    if raw.rules ~= nil then
        if type(raw.rules) ~= "table" then return nil, "shape" end
        local n = 0
        for k in pairs(raw.rules) do
            if type(k) ~= "number" then return nil, "shape" end
            n = n + 1
            if n > CC.MAX_RULES then return nil, "too-large" end
        end
        local seen = {}
        for i = 1, n do
            local e = raw.rules[i]
            if type(e) ~= "table" then return nil, "invalid" end
            for _, flag in ipairs({ "case", "enabled", "all" }) do
                if e[flag] ~= nil and type(e[flag]) ~= "boolean" then return nil, "invalid" end
            end
            if e.channels ~= nil and type(e.channels) ~= "table" then return nil, "invalid" end
            local rule = CC.CheckRule({ name = e.name, mode = e.mode, text = e.text, case = e.case, enabled = e.enabled,
                all = e.all, channels = e.channels })
            if not rule then return nil, "invalid" end
            local ident = RuleIdentity(rule)
            if not seen[ident] then
                seen[ident] = true
                rule.id = nil
                out.rules[#out.rules + 1] = rule
                values = values + 7
            end
        end
    end
    if next(out.channels) == nil and #out.rules == 0 then return nil, "empty" end
    return out, values
end

-- { channels = { { key, old, new } }, rules = { { id (yours, if it is there), old, new } }, fullChannels, fullRules }
function ChatCleanConfig.plan(clean)
    local CC = R.ChatClean
    local changes = { channels = {}, rules = {}, fullChannels = 0, fullRules = 0 }
    local cur, n = CC.Channels(), 0
    for _ in pairs(cur) do n = n + 1 end
    local keys = {}
    for key in pairs(clean.channels) do keys[#keys + 1] = key end
    table.sort(keys)
    for _, key in ipairs(keys) do
        local e, c = clean.channels[key], cur[key]
        if not c then
            if n < CC.MAX_CHANNELS then
                n = n + 1
                changes.channels[#changes.channels + 1] = { key = key, new = e }
            else
                changes.fullChannels = changes.fullChannels + 1
            end
        elseif c.on ~= e.on or c.spam ~= e.spam or c.repeats ~= e.repeats or c.recruit ~= e.recruit
            or c.politics ~= e.politics or c.lgbt ~= e.lgbt or c.olympus ~= e.olympus then
            changes.channels[#changes.channels + 1] = { key = key, old = c, new = e }
        end
    end
    local live, byIdent = CC.Rules(), {}
    for _, r in ipairs(live) do byIdent[RuleIdentity(r)] = r end
    local room = CC.MAX_RULES - #live
    for _, r in ipairs(clean.rules) do
        local c = byIdent[RuleIdentity(r)]
        if not c then
            if room > 0 then
                room = room - 1
                changes.rules[#changes.rules + 1] = { new = r }
            else
                changes.fullRules = changes.fullRules + 1
            end
        elseif c.name ~= r.name or c.enabled ~= r.enabled or c.all ~= r.all or not SameSet(c.channels, r.channels) then
            changes.rules[#changes.rules + 1] = { id = c.id, old = c, new = r }
        end
    end
    return changes
end

function ChatCleanConfig.review(clean)
    local CC = R.ChatClean
    local changes = ChatCleanConfig.plan(clean)
    local rows = {}
    for _, c in ipairs(changes.channels) do
        local label = (c.new.label and not c.key:find("^zone:")) and c.new.label or CC.ChannelLabel(c.key)
        rows[#rows + 1] = { label = "Channel: " .. CCPlain(label), key = "channel:" .. c.key, old = ChannelText(c.old), new = ChannelText(c.new) }
    end
    for _, c in ipairs(changes.rules) do
        rows[#rows + 1] = { label = "Rule: " .. CCPlain(R.ChatCleanMatch.Summary(c.new)), key = "rule:" .. RuleIdentity(c.new),
            old = ChatRuleText(c.old), new = ChatRuleText(c.new) }
    end
    if changes.fullChannels > 0 then
        rows[#rows + 1] = { label = "Channels that don't fit", key = "full-channels", old = "your channel choices",
            new = ("%d left out"):format(changes.fullChannels) }
    end
    if changes.fullRules > 0 then
        rows[#rows + 1] = { label = "Rules that don't fit", key = "full-rules", old = "your full list", new = ("%d left out"):format(changes.fullRules) }
    end
    local total = #clean.rules
    for _ in pairs(clean.channels) do total = total + 1 end
    return rows, total - #changes.channels - #changes.rules - changes.fullChannels - changes.fullRules
end

local function ChatStore()
    if type(TwichUIDB.ui) ~= "table" then TwichUIDB.ui = {} end
    if type(TwichUIDB.ui.chatClean) ~= "table" then TwichUIDB.ui.chatClean = {} end
    return TwichUIDB.ui.chatClean
end

-- Plain writes into the channel choices and rules in use. Returns undo records: one snapshot of both as they were.
function ChatCleanConfig.apply(clean, plan)
    local CC = R.ChatClean
    local t = ChatStore()
    local undo = { { kind = "chatClean", had = type(t.channels) == "table", channels = Copy(t.channels), rules = Copy(t.rules),
        nextId = t.nextId } }
    undo.count = #plan.channels + #plan.rules
    local channels = CC.Channels()
    for _, c in ipairs(plan.channels) do
        local e = CC.CleanChannel(c.new)
        e.label = e.label or (channels[c.key] and channels[c.key].label)
        channels[c.key] = e
    end
    t.channels = channels
    local list, top = CC.Rules(), 0
    for _, r in ipairs(list) do if r.id > top then top = r.id end end
    if type(t.nextId) == "number" and t.nextId > top + 1 then top = t.nextId - 1 end
    for _, c in ipairs(plan.rules) do
        local rule = CC.CopyRule(c.new)
        if c.id then
            for i, cur in ipairs(list) do
                if cur.id == c.id then rule.id = c.id; list[i] = rule end
            end
        else
            top = top + 1
            rule.id = top
            list[#list + 1] = rule
        end
    end
    local out = {}
    for i, r in ipairs(list) do out[i] = CC.CopyRule(r) end
    t.rules = out
    t.nextId = top + 1
    return undo
end

function ChatCleanConfig.restore(records)
    if not R.ChatClean then return 0 end
    local n = 0
    for _, u in ipairs(records) do
        if type(u) == "table" and u.kind == "chatClean" then
            local t = ChatStore()
            t.channels = (u.had == true and type(u.channels) == "table") and Copy(u.channels) or nil
            t.rules = type(u.rules) == "table" and Copy(u.rules) or nil
            t.nextId = type(u.nextId) == "number" and u.nextId or nil
            n = n + (type(records.count) == "number" and records.count or 1)
        end
    end
    return n
end

-- What an import means for what is hidden in your chat, said in the review apart from the list of values.
local function ChatCleanSwitchDisclose(vals)
    local on = vals and vals.modules and vals.modules.chatClean
    local CC = R.ChatClean
    if not CC then return {} end
    if on == true and not CC.Enabled() then
        return { "Chat cleaning: turns on. Messages matching its filters and rules are hidden from your chat in the channels it cleans (Chat cleaning settings › Live view shows them while it is open). Whispers, group, guild and system messages are never touched." }
    elseif on == false and CC.Enabled() then
        return { "Chat cleaning: turns off. Nothing is hidden from your chat by TwichUI." }
    end
    return {}
end

local function ChatCleanDisclose(clean)
    local CC, M = R.ChatClean, R.ChatCleanMatch
    local changes = ChatCleanConfig.plan(clean)
    local out = {}
    if #changes.channels + #changes.rules == 0 then return out end
    out[1] = ("Chat cleaning: changes %d channel %s and %d custom %s.%s"):format(#changes.channels,
        #changes.channels == 1 and "choice" or "choices", #changes.rules, #changes.rules == 1 and "rule" or "rules",
        CC.Enabled() and " They hide messages from your chat as soon as they are applied." or " Chat cleaning is off here, so nothing is hidden until you turn it on.")
    for _, c in ipairs(changes.rules) do
        local warning = c.new.enabled and M.Warning(c.new)
        if warning and warning.code == "everything" then
            out[#out + 1] = ("Chat cleaning: the rule %s matches every message, so it would hide everything in its channels."):format(CCPlain(M.Summary(c.new)))
        end
    end
    return out
end

---------------------------------------------------------------------------
-- Class resource bar overrides (classbars/Config.lua): { overrides = { { key = "CLASS:RESOURCE", colorSource, color,
-- text, show }, ... } }, in key order. An entry is what one resource of one class does differently from the shared
-- style; a field it does not name is inherited. Applying replaces the entries the share names and leaves every other
-- entry (every other class) alone; nothing is removed. Every key and field is checked as the feature checks its own.
-- Positions, resource values and anything live are never part of it.
---------------------------------------------------------------------------
local ClassBarOverrides = {}
local CBO_FIELDS = { "colorSource", "color", "text", "show" }

local function CBOEntry(key)
    local CB = R.ClassBars
    local entry
    for _, f in ipairs(CBO_FIELDS) do
        local v = CB.GetOverride(key, f)
        if v ~= nil then
            entry = entry or {}
            entry[f] = v
        end
    end
    return entry
end

local function CBOText(entry)
    if not entry then return "following the shared style" end
    local parts = {}
    if entry.colorSource then parts[#parts + 1] = "color: " .. entry.colorSource end
    if entry.color then parts[#parts + 1] = "color " .. entry.color:sub(3) end
    if entry.text then parts[#parts + 1] = "text: " .. entry.text end
    if entry.show then parts[#parts + 1] = "show: " .. entry.show end
    return table.concat(parts, ", ")
end

local function CBOSame(a, b)
    for _, f in ipairs(CBO_FIELDS) do
        if (a and a[f]) ~= (b and b[f]) then return false end
    end
    return true
end

local function CBOLabel(key)
    local class, resource = key:match("^(%u[%u_]*):(%u[%u_]*)$")
    local CBR = R.ClassBarResources
    return ("%s, %s"):format(TC.Humanize(class:lower()), CBR and CBR.Label(resource) or resource)
end

function ClassBarOverrides.usable() return R.ClassBars ~= nil and R.ClassBarResources ~= nil end
function ClassBarOverrides.count() return #R.ClassBars.OverrideKeys() end
function ClassBarOverrides.label(n) return n == 1 and "1 resource" or (("%d resources"):format(n)) end

function ClassBarOverrides.export()
    local CB = R.ClassBars
    local list = {}
    for _, key in ipairs(CB.OverrideKeys()) do
        local entry = CBOEntry(key)
        if entry then
            entry.key = key
            list[#list + 1] = entry
        end
    end
    if #list == 0 then return nil end
    return { overrides = list }
end

function ClassBarOverrides.clean(raw)
    local CB = R.ClassBars
    if not CB then return nil, "feature" end
    if type(raw) ~= "table" or type(raw.overrides) ~= "table" then return nil, "shape" end
    local n = 0
    for k in pairs(raw.overrides) do
        if type(k) ~= "number" then return nil, "shape" end
        n = n + 1
        if n > CB.MAX_OVERRIDES then return nil, "too-large" end
    end
    local out, seen, values = {}, {}, 0
    for i = 1, n do
        local e = raw.overrides[i]
        if type(e) ~= "table" or not CB.ValidOverrideKey(e.key) or seen[e.key] then return nil, "invalid" end
        seen[e.key] = true
        local clean = { key = e.key }
        local fields = 0
        for field, v in pairs(e) do
            if field ~= "key" then
                if not CB.OverrideValid(field, v) then return nil, "invalid" end
                clean[field] = v
                fields = fields + 1
            end
        end
        if fields == 0 then return nil, "invalid" end
        out[#out + 1] = clean
        values = values + fields + 1
    end
    if #out == 0 then return nil, "empty" end
    return { overrides = out }, values
end

-- { { key, old = entry or nil, new = entry } } for each entry that would change.
function ClassBarOverrides.plan(clean)
    local CB = R.ClassBars
    local changes = { full = 0 }
    local room = CB.MAX_OVERRIDES - #CB.OverrideKeys()
    for _, e in ipairs(clean.overrides) do
        local cur = CBOEntry(e.key)
        if not CBOSame(cur, e) then
            if cur or room > 0 then
                if not cur then room = room - 1 end
                changes[#changes + 1] = { key = e.key, old = cur, new = e }
            else
                changes.full = changes.full + 1
            end
        end
    end
    return changes
end

function ClassBarOverrides.review(clean)
    local changes = ClassBarOverrides.plan(clean)
    local rows = {}
    for _, c in ipairs(changes) do
        rows[#rows + 1] = { label = CBOLabel(c.key), key = "bars:" .. c.key, old = CBOText(c.old), new = CBOText(c.new) }
    end
    if changes.full > 0 then
        rows[#rows + 1] = { label = "Resources that don't fit", key = "full", old = "your full list", new = ("%d left out"):format(changes.full) }
    end
    return rows, #clean.overrides - #changes - changes.full
end

local function CBOStore()
    if type(TwichUIDB.ui) ~= "table" then TwichUIDB.ui = {} end
    if type(TwichUIDB.ui.classBarsOverrides) ~= "table" then TwichUIDB.ui.classBarsOverrides = {} end
    return TwichUIDB.ui.classBarsOverrides
end

-- Plain writes. Returns undo records: { key, had, entry }.
function ClassBarOverrides.apply(clean, plan)
    local t = CBOStore()
    local undo = {}
    for _, c in ipairs(plan) do
        local old = t[c.key]
        undo[#undo + 1] = { key = c.key, had = type(old) == "table", entry = type(old) == "table" and Copy(old) or nil }
        local entry = {}
        for _, f in ipairs(CBO_FIELDS) do entry[f] = c.new[f] end
        t[c.key] = entry
    end
    return undo
end

function ClassBarOverrides.restore(records)
    local CB = R.ClassBars
    if not CB then return 0 end
    local t = CBOStore()
    local n = 0
    for i = #records, 1, -1 do
        local u = records[i]
        if type(u) == "table" and CB.ValidOverrideKey(u.key) then
            if u.had == true and type(u.entry) == "table" then
                local entry = {}
                for _, f in ipairs(CBO_FIELDS) do
                    if u.entry[f] ~= nil and CB.OverrideValid(f, u.entry[f]) then entry[f] = u.entry[f] end
                end
                t[u.key] = next(entry) and entry or nil
            else
                t[u.key] = nil
            end
            n = n + 1
        end
    end
    return n
end

---------------------------------------------------------------------------
-- Marker cycling's orders: for each kind (target, world), the eight markers in order and the ones skipped,
-- checked by markers/Markers.lua (the eight known ids, each once; skipped ones known and once). Shared and
-- replaced per kind, as a whole. The keys are the game's key bindings: never part of a share, never changed by
-- an import. The cycle's position isn't saved, so it can't travel either.
---------------------------------------------------------------------------
local MarkerOrders = {}

local function MOText(kind, e)
    local M = R.Markers
    local skipped = {}
    for _, id in ipairs(e.off) do skipped[id] = true end
    local on, off = {}, {}
    for _, id in ipairs(e.order) do
        local list = skipped[id] and off or on
        list[#list + 1] = M.Name(kind, id)
    end
    local text = #on > 0 and table.concat(on, ", ") or "every marker skipped"
    if #off > 0 and #on > 0 then text = text .. " (skipped: " .. table.concat(off, ", ") .. ")" end
    return text
end

local function MOCurrent(kind)
    local M = R.Markers
    return M.Export()[kind]
end

local function MOSame(a, b)
    local M = R.Markers
    return M.SameList(a.order, b.order) and M.SameList(a.off, b.off)
end

function MarkerOrders.usable() return R.Markers ~= nil end
function MarkerOrders.count() return 2 end
function MarkerOrders.label() return "target and world marker orders" end
function MarkerOrders.export() return R.Markers.Export() end

function MarkerOrders.clean(raw)
    local clean, why = R.Markers.Clean(raw)
    if not clean then return nil, why end
    local values = 0
    for _, e in pairs(clean) do values = values + #e.order + #e.off end
    return clean, values
end

function MarkerOrders.plan(clean)
    local changes = {}
    for _, kind in ipairs(R.Markers.KINDS) do
        local e = clean[kind]
        if e and not MOSame(MOCurrent(kind), e) then changes[#changes + 1] = { kind = kind, new = e } end
    end
    return changes
end

local MO_LABEL = { target = "Target marker order", world = "World marker order" }

function MarkerOrders.review(clean)
    local rows, same = {}, 0
    for _, kind in ipairs(R.Markers.KINDS) do
        local e = clean[kind]
        if e then
            local cur = MOCurrent(kind)
            if MOSame(cur, e) then same = same + 1
            else rows[#rows + 1] = { label = MO_LABEL[kind], key = "markers:" .. kind, old = MOText(kind, cur), new = MOText(kind, e) } end
        end
    end
    return rows, same
end

-- Plain writes. Returns undo records (markers/Markers.lua's ApplyClean).
function MarkerOrders.apply(clean, plan)
    local only = {}
    for _, c in ipairs(plan) do only[c.kind] = clean[c.kind] end
    if type(TwichUIDB.ui) ~= "table" then TwichUIDB.ui = {} end
    return R.Markers.ApplyClean(only)
end

function MarkerOrders.restore(records)
    if not R.Markers then return 0 end
    return R.Markers.RestoreRecords(records)
end

---------------------------------------------------------------------------
-- The groups
---------------------------------------------------------------------------
local schema   -- built once everything it needs was there

local function Define()
    local groups = {}
    local function Group(id, label, opts)
        local g = NewGroup(id, label, opts)
        groups[#groups + 1] = g
        return g
    end
    local g

    g = Group("general", "General", { page = "overview" })
    Switches(g, { "media", "quietLogin" })
    Scalar(g, { "ui" }, "reduceSettingsMotion", "bool", false, { scope = "account" })
    do
        local feedback = R.UIFeedback
        if feedback then
            Scalar(g, { "ui" }, feedback.ENABLED_KEY, "bool", true, { scope = "account" })
            Scalar(g, { "ui" }, feedback.VOLUME_KEY, "enum", feedback.DEFAULT_VOLUME,
                { scope = "account", values = ChoiceSet(feedback.VOLUME_CHOICES) })
            local sounds = ChoiceSet(feedback.Choices())
            for _, spec in ipairs(feedback.GROUPS) do
                Scalar(g, { "ui" }, spec.key, "enum", spec.default, { scope = "account", values = sounds })
            end
        end
    end

    g = Group("notifications", "Notifications", { page = "notifications" })
    Switches(g, { "arrival", "arrivalSubzones", "arrivalDungeons", "arrivalReducedMotion", "trainingNotice",
        "friendLogin", "friendLoginSound", "partyDeath", "partyDeathSound",
        "notificationCenter", "notificationCenterCooldowns", "notificationCenterTraining" })
    do
        local A, F = R.Arrival, R.FriendLogin
        local holds = {}
        for _, h in ipairs(A and A.HOLDS or {}) do holds[h.key] = true end
        Scalar(g, { "ui" }, "arrivalHold", "enum", A and A.HOLD_DEFAULT, { values = holds })
        local T = R.Training
        local styles = {}
        for _, style in ipairs(T and T.STYLES or {}) do styles[style.key] = true end
        Scalar(g, { "ui" }, "trainingStyle", "enum", T and T.STYLE_DEFAULT, { values = styles })
        Scalar(g, { "ui" }, "friendLoginChannel", "enum", F and F.CHANNEL_DEFAULT, { values = ENUM.channel })
        Scalar(g, { "ui" }, "friendLoginChime", "sound", F and F.SOUND_DEFAULT)
        Scalar(g, { "ui" }, "previewSounds", "bool", false)
    end

    g = Group("notificationLook", "Notification appearance", { page = "notificationsLook",
        note = "Fonts, colors, opacity and backdrop of the notification cards: the shared look, and any card's own. Previews are never shared." })
    do
        local NL = R.NotifyLook
        if NL then
            local dividers = {}
            for _, style in ipairs(NL.DIVIDER_STYLES) do dividers[style.key] = true end
            Scalar(g, { "ui" }, "notifyDivider", "enum", NL.DIVIDER_DEFAULT, { values = dividers })
            for _, scope in ipairs({ "shared", "arrival", "training", "friend", "welcome" }) do
                local keys = {}
                for _, key in ipairs(NL.Keys(scope)) do keys[#keys + 1] = key end
                if scope ~= "shared" then keys[#keys + 1] = "own" end
                Table(g, { "ui", NL.SAVED[scope] }, NL.Source(scope), keys, { outline = ENUM.notifyOutline })
            end
        else
            g.complete = false
        end
    end

    g = Group("qol", "Quality of life", { page = "qol",
        note = "Only the Quick Keybind button is shared. The automatic ones (summons, resurrection, release, duels, group invitations, the waypoint) stay yours." })
    Switches(g, { "qolQuickKeybind" })

    g = Group("markers", "Marker cycling", { page = "markersTarget",
        note = "Whether target and world marker cycling are on, which unit a target-marker key marks, and whether removing markers also restarts the cycle. Your keys are the game's key bindings and stay yours." })
    Switches(g, { "markersTarget", "markersWorld" })
    Table(g, { "ui", "markers" }, R.Markers, { "targetUnit", "targetClearRestarts", "worldClearRestarts", "targetRestartAfterCombat" },
        { targetUnit = R.Markers and R.Markers.UNITS or {} })
    do
        local idx = g.index.markers
        if idx and idx.targetUnit and idx.targetClearRestarts and idx.worldClearRestarts and idx.targetRestartAfterCombat then
            idx.targetRestartAfterCombat.label = "Restart the target-marker cycle when combat ends"
            idx.targetUnit.label = "Target-marker key marks"
            idx.targetClearRestarts.label, idx.worldClearRestarts.label = "Removing your target's marker restarts the cycle", "Removing world markers restarts the cycle"
        end
    end

    g = Group("markerBar", "Marker bar", { page = "markersBar",
        note = "Whether the marker bar is on, the key held to show it, where it appears and what it does in combat, which markers are on it, its size and its look. Where you put its fixed place on your screen stays yours." })
    Switches(g, { "markersBar" })
    do
        local MB = R.MarkerBar
        local keys = { "modifier", "where", "combat", "side", "offsetX", "offsetY", "iconSize", "spacing", "scale", "remove", "order" }
        for id = 1, 8 do keys[#keys + 1] = "show" .. id end
        Table(g, { "ui", "markerBar" }, MB, keys, MB and MB.ENUMS or {})
        local idx = g.index.markerBar
        if idx and R.Markers then
            for id = 1, 8 do if idx["show" .. id] then idx["show" .. id].label = R.Markers.Name("target", id) .. " on the marker bar" end end
            if idx.where then idx.where.label = "Marker bar placement" end
            if idx.combat then idx.combat.label = "Marker bar in combat" end
            if idx.remove then idx.remove.label = "Marker bar Clear marker button" end
            if idx.order then idx.order.label = "Marker bar order" end
        end
        Table(g, { "ui", "markerBarStyle" }, MB and MB.Style, LOOK, LOOK_ENUMS)
    end

    g = Group("markerOrder", "Marker order", { page = "markersTarget",
        note = "The order of the target markers and of the world markers, and which ones are skipped. Each kind replaces yours as a whole. Keys and the cycle's position never travel." })
    g.custom = MarkerOrders

    g = Group("food", "Food and drink", { page = "food" })
    Switches(g, { "foodDrink", "foodDrinkFood", "foodDrinkDrink" })
    Table(g, { "ui", "foodDrink" }, R.FoodDrink, { "size", "spacing", "layout", "borderTexture", "borderSize", "borderColor",
        "borderClass", "borderOpacity", "zoom", "showCount", "buttonOpacity", "mouseover", "idleOpacity", "preferConjured", "useBuffFood" },
        { layout = ENUM.layout })

    g = Group("camping", "Camping bar", { page = "camping" })
    Switches(g, { "campingBar" })
    do
        local CB = R.Camping
        local keys = {}
        if CB then
            for _, key in ipairs(CB.LOOK_KEYS) do keys[#keys + 1] = key end
            for _, key in ipairs({ "showFire", "showBag", "best", "onlyBags", "eat", "eatMode", "eatSit", "order" }) do keys[#keys + 1] = key end
            for _, grp in ipairs(R.CampingData.GROUPS) do
                keys[#keys + 1] = "grp_" .. grp.key
                for _, o in ipairs(grp.objects) do keys[#keys + 1] = "obj_" .. o.item end
            end
            for _, key in ipairs({ "hideParty", "hideRaid", "hidePvp", "hideResting", "hideCombat", "onlyNearFire", "restShow" }) do
                keys[#keys + 1] = key
            end
            for _, key in ipairs(CB.REST_KEYS) do keys[#keys + 1] = key end
        end
        Table(g, { "ui", "campingBar" }, CB, keys, { layout = ENUM.layout, eatMode = Set({ "auto", "choose" }),
            restTimer = Set({ "off", "remaining", "elapsed", "next" }) })
    end

    g = Group("auction", "Gold Ledger", { page = "goldLedger" })
    Switches(g, { "auctionPosting", "mailGoldSummary", "workshopAutoScan" })

    g = Group("restock", "Vendor restocking", { page = "restock",
        note = "How restocking buys: asking first or automatically, and the spending limit for a visit, and how the question window looks. Whether restocking is on stays yours, and so does your confirmation that it may buy without asking." })
    do
        local RS = R.Restock
        Table(g, { "ui", "restock" }, RS, { "mode", "useLimit", "limit" }, { mode = ENUM.restockMode })
        Table(g, { "ui", "restockPromptStyle" }, R.RestockPrompt and R.RestockPrompt.Style, LOOK, LOOK_ENUMS)
        local idx = g.index.restock
        if idx and idx.mode and idx.useLimit and idx.limit then
            idx.mode.label, idx.useLimit.label, idx.limit.label = "Purchasing", "Limit spending per visit", "Spending limit per visit"
            idx.limit.show = function(v) return RS.MoneyText(v) end
        end
        g.disclose = RestockSpending
    end

    g = Group("restockItems", "Restock items", { page = "restockItems",
        note = "The items on your restock list, each with its target and whether it is on. Merged by item: what the share names is set, the rest of your list is kept. Bag counts and purchases are never shared." })
    g.custom = RestockList
    g.disclose = RestockItemsSpending

    g = Group("chatClean", "Chat cleaning", { page = "chatClean",
        note = "Whether chat cleaning is on. Which channels it cleans and your rules are the next part." })
    Switches(g, { "chatClean" })
    g.disclose = ChatCleanSwitchDisclose

    g = Group("chatCleanRules", "Chat cleaning channels and rules", { page = "chatCleanChannels",
        note = "Which channels are cleaned, with which built-in filters, and your custom rules with the channels they apply to. Merged: what the share names is set, the rest is kept. Hidden messages, senders and counts are never shared." })
    g.custom = ChatCleanConfig
    g.disclose = ChatCleanDisclose

    g = Group("classBars", "Class resource bars", { page = "classBars",
        note = "Whether the bars are on, when they show, their sizes and spacing, fill, text and effects. Where they sit on your screen stays yours. The bars never hide or move another addon's." })
    Switches(g, { "classBars" })
    do
        local CB = R.ClassBars
        local keys = {}
        for _, part in ipairs({ "behavior", "layout", "appearance", "effects" }) do
            for _, key in ipairs(CB and CB.GROUPS[part] or {}) do keys[#keys + 1] = key end
        end
        local enums = {}
        if CB then
            for key in pairs(CB.DEFAULTS) do
                if CB.ENUM[key] then enums[key] = CB.ENUM[key] end
            end
        end
        Table(g, { "ui", "classBars" }, CB, keys, enums)
    end

    g = Group("classBarsLook", "Class resource bar background and border", { page = "classBarsLook" })
    do
        local CB = R.ClassBars
        Table(g, { "ui", "classBarsLook" }, CB and CB.Look, LOOK, LOOK_ENUMS)
    end

    g = Group("classBarsOverrides", "Class resource bar overrides", { page = "classBarsLook",
        note = "What one resource of one class does differently from the shared style (its color, text and when it shows). Merged: what the share names is set, every other class's is kept." })
    g.custom = ClassBarOverrides

    g = Group("actionBars", "Action bars", { page = "actionBars",
        note = "Which of TwichUI's bars are on, their shape, look and effects, in place of theirs. Never what is on the bars, a key, where a bar sits, or whether TwichUI's bars are in use." })
    g.custom = R.ActionBarShare

    g = Group("bindings", "Key bindings", { page = "bindings",
        note = "Sends your actual keys, only when ticked. Spell and item bindings only: macros are never sent, nor bindings for one character or marked to leave out. Added to theirs; one on a key already in use arrives turned off." })
    g.custom = R.BindingShare

    g = Group("ammoCustom", "Known ammunition", { page = "ammoCustom",
        note = "The ammunition you registered for ammunition reminders, arrows or bullets, by item ID. Merged: what the share names is set, the rest of your list is kept. Registering says only what an item is; it never says anything is equipped or carried." })
    g.custom = AmmoList

    g = Group("healerWatch", "Healer Watch", { page = "healerWatch",
        note = "Whether Healer Watch is on, where and when it shows, what it shows and how it looks. Where it sits on your screen stays yours, and who you watch is never part of it. It only informs; it never sends anything or acts for you." })
    Switches(g, { "healerWatch" })
    do
        local HW = R.HealerWatch
        local keys, enums = {}, {}
        if HW then
            for key in pairs(HW.DEFAULTS) do
                if key ~= "point" and key ~= "x" and key ~= "y" then keys[#keys + 1] = key end
                if HW.ENUM[key] then enums[key] = HW.ENUM[key] end
            end
            table.sort(keys)
        end
        Table(g, { "ui", "healerWatch" }, HW, keys, enums, { chatSoundName = "sound" })
    end

    g = Group("healerWatchBar", "Healer Watch mana bar border", { page = "healerWatch" })
    do
        local HW = R.HealerWatch
        Table(g, { "ui", "healerWatchBarLook" }, HW and HW.BarLook, LOOK, LOOK_ENUMS)
    end

    g = Group("healerWatchPhrases", "Healer Watch chat phrases", { page = "healerWatch",
        note = "The words that count as a mana message from the healer you watch, and how each matches. Merged: what the share names is added or set, the rest of your list is kept. They are plain text; nothing about who said what is part of it." })
    g.custom = HealerPhrases

    g = Group("buffBack", "Return the Favor", { page = "buffBack",
        note = "Whether Return the Favor is on, how long a name stays, where it pauses and how the list looks. Where it sits on your screen and whether you thank people with an emote stay yours. Who buffed you is never part of it." })
    Switches(g, { "buffBack" })
    do
        local BB = R.BuffBack
        local keys, enums = {}, {}
        local mine = { x = true, y = true, unlockMode = true, thank = true, thankEmote = true, thankDelay = true, thankAfterReturn = true }
        if BB then
            for key in pairs(BB.DEFAULTS) do
                if not mine[key] then keys[#keys + 1] = key end
                if BB.ENUM[key] then enums[key] = BB.ENUM[key] end
            end
            table.sort(keys)
        end
        Table(g, { "ui", "buffBack" }, BB, keys, enums)
    end

    g = Group("buffBackLook", "Return the Favor rows", { page = "buffBack" })
    do
        local BB = R.BuffBack
        Table(g, { "ui", "buffBackLook" }, BB and BB.Look, LOOK, LOOK_ENUMS)
    end

    g = Group("barGlows", "Action bar glows", { page = "barGlows",
        note = "Whether your action bar buttons glow at all. Which spells glow and how each looks stay yours: they are chosen per class and per character." })
    Switches(g, { "barGlows" })

    g = Group("targetArt", "Target Portrait Decorations", { page = "targetArt",
        note = "Decorate the target portrait by enemy classification with automatic modern frames or customizable legacy dragons. It only decorates; it needs EllesmereUI on the receiving side to show." })
    Switches(g, { "targetArt" })
    do
        local TA = R.TargetArt
        local keys = {}
        if TA then
            for _, k in ipairs(TA.KINDS) do keys[#keys + 1] = TA.MapKey(k[1]) end
            for _, key in ipairs({ "style", "opacity", "scale", "framePoint", "artPoint", "x", "y", "mirror", "layer", "hideEllesmere" }) do keys[#keys + 1] = key end
            for _, id in ipairs(TA.ART_ORDER) do
                for _, part in ipairs({ "X", "Y", "Scale" }) do keys[#keys + 1] = TA.TuneKey(id, part) end
            end
        end
        Table(g, { "ui", "targetArt" }, TA, keys, TA and TA.ENUM)
    end

    g = Group("auraweave", "Auraweave", { page = "auraweave",
        note = "Basic Auraweave appearance and aura filters. Screen placement stays yours. The rest of the design is in the two Auraweave groups below." })
    g.usable = function() return R.AuraweaveConfig and R.AuraweaveConfig.CanEdit() end
    Switches(g, { "auraweave" })
    do
        local AC = R.AuraweaveConfig
        local keys = {}
        if AC then
            -- TwichUI 2.5 counts every value of a group it knows against its
            -- 1,000-value limit, so this group keeps its first inventory; the
            -- rest of the Studio design travels in the groups below.
            local common = AC.LEGACY_DEFAULTS or AC.DEFAULTS
            for key in pairs(AC.DEFAULTS) do
                if common[key] ~= nil and not TC.LOCAL["ui.auraweave." .. key] then
                    keys[#keys + 1] = key
                end
            end
            table.sort(keys)
        end
        Table(g, { "ui", "auraweave" }, AC, keys, AC and AC.ENUM)
        -- Validate the basic inventory against the module's current bounds
        -- before any received fields apply.
        g.check = function(data)
            if not AC then return false end
            for key,value in pairs(data.auraweave or {}) do
                if not AC.Valid(key,value) then return false end
            end
            return true
        end
    end

    g = Group("auraweaveStudio", "Auraweave Studio and player bars", { page = "auraweave",
        note = "The rest of the Auraweave design: colors, text, effects, your spell colors, hidden auras and whether player bars show and what they list. Where the bars sit and their size on screen stay yours." })
    g.usable = function() return R.AuraweaveConfig and R.AuraweaveConfig.CanEdit() end
    do
        local AC = R.AuraweaveConfig
        local keys, kinds = {}, { customSpells = "text", defaultsShown = "text" }
        if AC then
            for key in pairs(AC.DEFAULTS) do
                if AC.LEGACY_DEFAULTS[key] == nil and not AC.ID_LISTS[key] and not TC.LOCAL["ui.auraweave." .. key] then keys[#keys + 1] = key end
            end
            table.sort(keys)
        end
        Table(g, { "ui", "auraweave" }, AC, keys, AC and AC.ENUM, kinds)
        g.check = function(data)
            if not AC then return false end
            for key, value in pairs(data.auraweave or {}) do
                if not AC.Valid(key, value) then return false end
            end
            return true
        end
    end

    g = Group("auraweavePlayerList", "Auraweave player bar effects", { page = "auraweave",
        note = "The effects your player bar always shows and the ones you took off it." })
    g.usable = function() return R.AuraweaveConfig and R.AuraweaveConfig.CanEdit() end
    do
        local AC = R.AuraweaveConfig
        Table(g, { "ui", "auraweave" }, AC, AC and { "playerAddedSpells", "playerRemovedSpells" } or {}, nil,
            { playerAddedSpells = "text", playerRemovedSpells = "text" })
        g.check = function(data)
            if not AC then return false end
            for key, value in pairs(data.auraweave or {}) do
                if not AC.Valid(key, value) then return false end
            end
            return true
        end
    end

    g = Group("auraweaveLooks", "Auraweave buff, debuff and player bar looks", { page = "auraweave",
        note = "Where the buff, debuff or player bars differ from the shared design. Merged: the changes in the share are set, your other changes are kept." })
    g.custom = AuraweaveLooks

    g = Group("echoesOfFaith", "Echoes of Faith", { page = "echoesOfFaith",
        note = "Whether the Prayer of Mending tracker is on, when it shows and how it looks. Where it sits on your screen stays yours. It only reads and shows; it never casts or acts for you." })
    Switches(g, { "echoesOfFaith" })
    do
        local EC = R.EchoesConfig
        local keys = {}
        if EC then
            for key in pairs(EC.DEFAULTS) do
                -- The sound cues are their own group below: TwichUI 2.5 counts new keys in a group it knows.
                if not key:find("^sound") and not key:find("^messenger") then keys[#keys + 1] = key end
            end
            table.sort(keys)
        end
        Table(g, { "ui", "echoes" }, EC, keys, EC and EC.ENUM)
    end

    g = Group("echoesSounds", "Echoes of Faith sounds", { page = "echoesOfFaith",
        note = "The sound each Prayer of Mending moment plays." })
    do
        local EC = R.EchoesConfig
        Table(g, { "ui", "echoes" }, EC, { "soundJump", "soundLast", "soundExpired", "soundLost" }, EC and EC.ENUM)
    end

    g = Group("echoesMessenger", "Divine Messenger", { page = "echoesOfFaith",
        note = "The sprite that shows who has your Prayer of Mending: whether it is on, where it sits on the frame and how it looks." })
    do
        local EC = R.EchoesConfig
        local keys = {}
        for key in pairs(EC and EC.DEFAULTS or {}) do
            if key:find("^messenger") then keys[#keys + 1] = key end
        end
        table.sort(keys)
        Table(g, { "ui", "echoes" }, EC, keys, EC and EC.ENUM)
    end

    g = Group("timeflow", "Timeflow", { page = "timeflow",
        note = "Whether Timeflow is on, how the timeline looks, what it tracks and its sounds. Where it sits and its scale stay on this computer." })
    g.usable = function() return R.TimeflowConfig and R.TimeflowConfig.CanEdit() end
    Switches(g, { "timeflow" })
    do
        local TF = R.TimeflowConfig
        local keys, enums = {}, {}
        if TF then
            for key in pairs(TF.DEFAULTS) do
                if not TC.LOCAL["ui.timeflow." .. key] then keys[#keys + 1] = key end
                if TF.CHOICES[key] then enums[key] = ChoiceSet(TF.CHOICES[key]) end
            end
            table.sort(keys)
        end
        Table(g, { "ui", "timeflow" }, TF, keys, enums, { textColor = "color", readySound = "sound",
            importantSound = "sound", multipleSound = "sound", warningSound = "sound", ambientSound = "sound" })
    end

    g = Group("timeflowSpells", "Timeflow ability choices", { page = "timeflow",
        note = "Which abilities you track or hide, their lanes and what happens when they are ready. Merged by spell name: what the share says is set, your other choices are kept." })
    g.custom = TimeflowSpells

    g = Group("executeRange", "Execute Range", { page = "executeRange",
        note = "A personal health threshold on compatible EllesmereUI target and enemy nameplate health bars. Active highlighting is hidden when health is restricted; the marker remains available." })
    Switches(g, { "executeRange" })
    Table(g, { "ui", "executeRange" }, R.ExecuteRange, { "threshold", "target", "nameplates", "appearance", "color", "opacity", "texture" }, R.ExecuteRange and R.ExecuteRange.ENUM)

    g = Group("classPortrait", "Class Portrait Decorations", { page = "classPortrait",
        note = "Class artwork around the EllesmereUI player portrait, with automatic fit and relative size and position adjustments. Needs a compatible EllesmereUI player portrait on the receiving side." })
    Table(g, { "ui", "classPortrait" }, R.ClassPortrait, { "enabled", "automatic", "size", "x", "y", "above", "strata", "artwork" }, R.ClassPortrait and R.ClassPortrait.ENUM)

    g = Group("hazard", "Hazard alerts", { page = "hazard",
        note = "Whether the alerts are on, which categories play and the sound each uses. The game plays the sounds when an aura you list is put on you. No combat log is read." })
    Switches(g, { "hazardAlerts" })
    do
        local HZ = R.Hazard
        local enums = {}
        if HZ then for key in pairs(HZ.DEFAULTS) do if HZ.ENUM[key] then enums[key] = HZ.ENUM[key] end end end
        Table(g, { "ui", "hazard" }, HZ, { "highOn", "lowOn", "failOn", "highSound", "lowSound", "failSound", "channel" }, enums,
            { highSound = "sound", lowSound = "sound", failSound = "sound" })
    end

    g = Group("hazardRules", "Hazard alert rules", { page = "hazardRules",
        note = "The auras you listed, by spell ID, and the built-in rules you turned off. Merged: what the share names is set, the rest of your list is kept. A rule only names an aura; nothing plays until the alerts are on." })
    g.custom = HazardRules

    g = Group("unlockLayouts", "Saved screen layouts", { page = "layoutStudio", scope = "account",
        note = "The layouts you saved in Layout Studio. They are added to the receiver's list; nothing on their screen moves until they apply one." })
    g.custom = SharedLayouts

    g = Group("unlockPresets", "Saved feature presets", { page = "layoutStudio", scope = "account",
        note = "The feature presets you saved in Layout Studio. They are added to the receiver's list; nothing turns on or off until they apply one." })
    g.custom = SharedPresets

    g = Group("databarArrangements", "Saved instrument arrangements", { page = "databarDesigner", scope = "account",
        note = "Saved bar arrangements are added to the receiver’s Instrument Designer. Readings and screen positions stay local." })
    g.custom = SharedDatabars

    g = Group("cozyBag", "Cozy Sleeping Bag guide", { page = "cozyBag",
        note = "Whether the unlock card and the guide button are on, and how the button looks. Where the button sits, and whether this character has hidden it or been told, stay on this computer." })
    Switches(g, { "cozyBagNotice", "cozyBagButton" })
    do
        local CB = R.CozyBagButton
        Table(g, { "ui", "cozyBagButton" }, CB, { "label", "size", "opacity" }, CB and CB.ENUM or nil)
    end

    g = Group("adventure", "Adventure Center", { page = "adventure",
        note = "Which parts are on and what the tracker shows. Where the tracker sits and its size stay on this computer. Your wishlist, runs, ratings, notes and readiness profiles are never shared." })
    Switches(g, { "adventureCenter" })
    do
        local AS = R.Adventure and R.Adventure.Store
        Table(g, { "ui", "adventure" }, AS and { DEFAULTS = AS.DEFAULTS, LIMITS = AS.LIMITS_UI } or nil,
            { "trackerShown", "trackerCompact", "trackerOpacity", "trackerEmblem", "trackerProgress", "trackerHoverControls",
            "statTime", "statGold", "statDeaths", "statWishlist", "statLoot", "statXP", "statQuests", "statWipes", "summaryShown", "reviewReminder", "badgeWishlist", "badgeRating",
            "badgeRecommend", "ratingTooltips" })
    end

    g = Group("adventureTrackerLook", "Dungeon Tracker appearance", { page = "adventureTrackerLook" })
    do
        local AS, MS = R.Adventure and R.Adventure.Store, R.MenuStyle
        Table(g, { "ui", "adventure" }, AS and { DEFAULTS = AS.DEFAULTS, LIMITS = AS.LIMITS_UI },
            { "trackerCustomLook", "trackerPadding", "trackerFrameScale", "trackerStrata", "trackerFont", "trackerTextScale", "trackerTextColorOn", "trackerTextColor" },
            { trackerStrata = AS and AS.STRATA_SET })
        Table(g, { "ui", "adventureTrackerLook" }, AS and MS and { DEFAULTS = AS.LOOK_DEFAULTS, LIMITS = MS.LIMITS } or nil, LOOK, LOOK_ENUMS)
    end

    g = Group("chronicle", "Journey Chronicle", { page = "chronicle",
        note = "Which events are written down and how the window reads. The entries and notes themselves are never shared." })
    Switches(g, { "chronicle", "chronicleLevels", "chronicleZones", "chronicleBosses", "chronicleDeaths", "chronicleGold",
        "chronicleRiding", "chronicleProfessions", "chronicleSound", "chronicleChat", "welcomeBack" })
    Scalar(g, { "ui" }, "chronicleClock", "enum", "12", { values = ENUM.clock })

    g = Group("chronicleLook", "Chronicle appearance", { page = "chronicleLook" })
    do
        local A, MS = R.ChronicleAppearance, R.MenuStyle
        Table(g, { "ui", "chronicleLook" }, A and MS and { DEFAULTS = A.LOOK_DEFAULTS, LIMITS = MS.LIMITS } or nil, LOOK_TILED, LOOK_ENUMS)
        Table(g, { "ui", "chronicleAppearance" }, A, { "worn", "headerColor", "listColor", "accentColor", "dividerColor",
            "showDividers", "hoverOpacity", "buttonStyle", "scrollThumbColor", "scrollTrackColor", "font", "headingFont",
            "outline", "customSizes", "titleSize", "headingSize", "bodySize", "metaSize", "titleColor", "headingColor",
            "bodyColor", "metaColor", "textOpacity", "lineSpacing", "padding", "windowOpacity" },
            { buttonStyle = ENUM.buttonStyle, outline = ENUM.outline })
    end

    g = Group("pins", "Party pins", { page = "pins",
        note = "Whether Party pins are on stays yours; how they behave, sound and show is shared. Your pins themselves are never shared." })
    do
        local PL = R.PinsLook
        Table(g, { "ui", "partyPins" }, PL and { DEFAULTS = PL.PREF_DEFAULTS } or nil,
            { "localClick", "partyClick", "labels", "minimap", "minimapLabels", "wayAlso", "toolbar", "npcSearch", "npcFilter", "toolbarOrder", "toolbarOff" },
            { localClick = ENUM.clicks, partyClick = ENUM.clicks, labels = ENUM.labels, minimapLabels = ENUM.minimapLabels })
        Table(g, { "ui", "pinsBroker" }, PL and PL.Bar, { "text", "icon", "customColor", "color", "flash", "flashSeconds", "flashColor" },
            { text = ENUM.barText })
        Table(g, { "ui", "pinsSound" }, PL and PL.Sound, { "enabled", "sound", "channel" }, { channel = ENUM.channel }, { sound = "sound" })
        Table(g, { "ui", "pinsPing" }, PL and PL.Ping, { "gesture", "hint", "sound", "soundFile", "channel", "seconds", "list",
            "listSize", "listMinutes", "reducedMotion" }, { gesture = ENUM.pingGesture, channel = ENUM.channel }, { soundFile = "sound" })
        -- The two clicks never share a pin: the same rule the setter keeps.
        g.check = function(vals)
            local p = vals.partyPins
            if p and p.localClick and p.partyClick and p.localClick ~= "none" and p.localClick == p.partyClick then return false end
            return true
        end
    end

    g = Group("pinsLook", "Pin appearance", { page = "pinsLook" })
    do
        local PL = R.PinsLook
        Table(g, { "ui", "pinsAppearance" }, PL, { "font", "textSize", "accentColor", "density" }, { density = ENUM.density })
        Table(g, { "ui", "pinsMapText" }, PL and PL.MapText, { "font", "size", "color", "outline", "shadow" }, { outline = ENUM.outline })
        Table(g, { "ui", "pinsLook" }, PL and PL.Look, LOOK, LOOK_ENUMS)
        Table(g, { "ui", "pinsBrokerMenu" }, PL and PL.MenuLook, LOOK, LOOK_ENUMS)
        Table(g, { "ui", "pinsEditorLook" }, PL and PL.EditorLook, LOOK, LOOK_ENUMS)
    end

    g = Group("navigation", "Navigation", { page = "navigation",
        note = "Whether navigation is on, what it shows, how near counts as arrived and how it looks. Where its frame and arrow sit stays yours. Destinations and routes are never shared." })
    Switches(g, { "navigation" })
    do
        local NP = R.NavPrefs
        local keys = {}
        for _, part in ipairs({ "behavior", "appearance" }) do
            for _, key in ipairs(NP and NP.GROUPS[part] or {}) do keys[#keys + 1] = key end
        end
        Table(g, { "ui", "navigation" }, NP, keys, { trailStyle = NP and NP.ENUM.trailStyle, speed = NP and NP.ENUM.speed }, { font = "name" })
        Table(g, { "ui", "navigationLook" }, NP and NP.Look, LOOK, LOOK_ENUMS)
    end

    g = Group("worldMap", "World map", { page = "worldMap",
        note = "Whether map exploration is on, how the zoom behaves, the terrain detail and which places show. Where you looked and the way back are never saved or shared." })
    Switches(g, { "mapExplore" })
    do
        local MXP = R.MapExplorePrefs
        local keys = {}
        for _, part in ipairs({ "behavior", "detail", "places" }) do
            for _, key in ipairs(MXP and MXP.GROUPS[part] or {}) do keys[#keys + 1] = key end
        end
        Table(g, { "ui", "mapExplore" }, MXP, keys, { unexplored = MXP and MXP.ENUM.unexplored })
    end

    g = Group("gear", "Gear comparison", { page = "gear" })
    Switches(g, { "gearHints", "gearBagIcons", "gearRollIcons" })
    Table(g, { "gear" }, R.GearPrefs, { "glancePossible", "futureLevels", "reveal", "strictness", "bagStyle" },
        { reveal = ENUM.reveal, strictness = ENUM.strictness, bagStyle = ENUM.bagStyle })

    g = Group("gearWeights", "Gear stat weights", { page = "statWeights", scope = "account",
        note = "Kept by class and talent tree, for every profile. An entry for a class you don't play is stored and used when you do." })
    g.custom = Weights

    g = Group("mage", "Mage", { page = "mage",
        note = "Used when you play a Mage; the settings are stored either way. Selling and filling trades by itself stay yours: whether they are on, Dry run and your never-sell list never travel. How selling is handled (sell directly, or mark as junk with EllesmereUI) does; marking waits for your own confirmation on this computer." })
    Switches(g, { "mageTravel", "mageConjure", "mageRefreshments", "mageRefreshmentsTrade" })
    do
        local MT, MC, RB, RT, RF, RP = R.MageTravel, R.MageConjure, R.RefreshmentsBroker, R.RefreshmentsTrade, R.Refreshments, R.RefreshmentsPanel
        Scalar(g, { "ui" }, "mageTravelText", "enum", MT and MT.DEFAULT_TEXT, { values = ChoiceSet(MT and MT.TEXTS) })
        Scalar(g, { "ui" }, "mageConjureText", "enum", MC and MC.DEFAULT_TEXT, { values = ChoiceSet(MC and MC.TEXTS) })
        Scalar(g, { "ui" }, "refreshmentsText", "enum", RB and RB.DEFAULT_TEXT, { values = ChoiceSet(RB and RB.TEXTS) })
        Scalar(g, { "ui" }, "refreshmentsTradeGives", "enum", RT and RT.DEFAULT_GIVES, { values = ENUM.gives })
        local SL = R.MageSell
        Scalar(g, { "ui" }, "mageSellMode", "enum", SL and SL.DEFAULT_MODE, { values = ENUM.sellMode })
        local MS = R.MenuStyle
        Table(g, { "ui", "brokerMenu" }, MS, LOOK, LOOK_ENUMS)
        Table(g, { "ui", "refreshmentsStyle" }, RP and RP.Style, LOOK, LOOK_ENUMS)
        if RF and type(RF.CLASSES) == "table" and type(RF.CONTEXTS) == "table" and type(RF.KINDS) == "table"
            and type(RF.DEFAULTS) == "table" and type(RF.RESERVE_DEFAULT) == "table" and Whole(RF.MAX) then
            for _, context in ipairs(RF.CONTEXTS) do
                for _, class in ipairs(RF.CLASSES) do
                    for _, kind in ipairs(RF.KINDS) do
                        AddField(g, { slot = context .. "." .. class, at = { "ui", "refreshments", context, class }, key = kind,
                            kind = "int", min = 0, max = RF.MAX, default = RF.DEFAULTS[class] and RF.DEFAULTS[class][kind] or 0 })
                    end
                end
            end
            for _, kind in ipairs(RF.KINDS) do
                AddField(g, { slot = "reserve", at = { "ui", "refreshments", "reserve" }, key = kind, kind = "int", min = 0,
                    max = RF.MAX, default = RF.RESERVE_DEFAULT[kind] or 0 })
            end
        else
            g.complete = false
        end
    end

    g = Group("skins", "Addon skins", { page = "skins",
        note = "Each needs its addon, and takes effect after a reload." })
    Switches(g, { "attuneSkin", "foreverDungeonJournalSkin", "whatsTrainingSkin" })

    g = Group("restedxp", "RestedXP guide window", { page = "restedxp",
        note = "The look only. Whether the skin is on stays yours: turning it on chooses RestedXP's own theme. Needs RestedXP." })
    do
        local Sk = R.RestedXPSkin
        Table(g, { "ui", "restedxpSkin" }, Sk and Sk.Look, LOOK, LOOK_ENUMS)
        Table(g, { "ui", "restedxpSkinText" }, Sk and Sk.Text, { "titleFont", "titleOutline", "titleColor", "bodyFont", "bodyOutline",
            "bodyColor", "tintScrollbar", "showLogo", "showClassIcon", "showTitle", "showCog", "showResizeHandle", "futureFade",
            "arrowShape", "arrowColor", "arrowOpacity", "arrowSize", "arrowTextShown", "arrowTextSize", "customSizes",
            "titleSize", "activeSize", "listSize", "lineSpacing", "stepPadding", "footer", "dividers", "scrollbar", "stepLabel",
            "settingsButton" },
            { titleOutline = ENUM.outline, bodyOutline = ENUM.outline, footer = ENUM.footer, dividers = ENUM.dividers,
              scrollbar = ENUM.scrollbar, stepLabel = ENUM.stepLabel })
        local T = Sk and Sk.Timers
        Table(g, { "ui", "restedxpTimerLook" }, T and T.Look, LOOK, LOOK_ENUMS)
        Table(g, { "ui", "restedxpTimerText" }, T and T.Opt, { "skinTimers", "fillTexture", "fillColor", "fillColor2", "fillGradient",
            "fillOpacity", "labelFont", "labelOutline", "labelSize", "labelColor", "timeFont", "timeOutline", "timeSize",
            "timeColor", "barHeight", "textPadding", "showIcon" },
            { fillGradient = ENUM.gradient, labelOutline = ENUM.outline, timeOutline = ENUM.timeOutline })
    end

    local complete = true
    for _, grp in ipairs(groups) do if not grp.complete then complete = false end end
    return groups, complete
end

-- The groups, in the order the window lists them. { id, label, page, note, scope, fields, index, complete, custom, check }
function TC.Groups()
    if schema then return schema end
    local groups, complete = Define()
    if complete then schema = groups end
    return groups
end

function TC.Group(id)
    for _, g in ipairs(TC.Groups()) do if g.id == id then return g end end
end

-- Whether a group can be shared on this client right now (its feature and everything it needs are there).
local function Usable(g)
    if not g.complete then return false end
    -- Feature-owned schema holds are dynamic across profile changes.
    if g.usable and not g.usable() then return false end
    if g.custom then return g.custom.usable() end
    return #g.fields > 0
end
TC.Usable = Usable

---------------------------------------------------------------------------
-- Reading what is set here
---------------------------------------------------------------------------
local function Container(f, create)
    local t = TwichUIDB
    for _, k in ipairs(f.at) do
        if type(t) ~= "table" then return nil end
        local nextT = t[k]
        if type(nextT) ~= "table" then
            if not create then return nil end
            nextT = {}
            t[k] = nextT
        end
        t = nextT
    end
    return t
end

local function Raw(f)
    local c = Container(f)
    if c then return c[f.key] end
end

-- What the feature is using: the saved value when it is usable, the default otherwise.
local function Effective(f)
    local v = Raw(f)
    if v ~= nil and KIND[f.kind](f, v) then return v end
    return f.default
end

local function Humanize(key)
    local s = key:gsub("(%l)(%u)", "%1 %2"):gsub("(%a)(%d)", "%1 %2"):lower()
    return (s:gsub("^%l", string.upper))
end
TC.Humanize = Humanize

---------------------------------------------------------------------------
-- What you include (kept in TwichUIDB.setup.twichui; Setups.lua checks its shape at load)
---------------------------------------------------------------------------
-- Reading the choice never writes anything: until you tick something, nothing of it is saved.
local function Peek()
    local db = ST.db
    local t = db and db.twichui
    if type(t) == "table" then return t end
end

local function Ensure()
    local db = ST.db
    if not db then return nil end
    if type(db.twichui) ~= "table" then db.twichui = { included = false, skip = {} } end
    if type(db.twichui.skip) ~= "table" then db.twichui.skip = {} end
    return db.twichui
end

function TC.Included()
    local t = Peek()
    return t ~= nil and t.included == true
end

-- Included, and at least one feature ticked that can be shared here.
function TC.WillInclude()
    if not TC.Included() then return false end
    for _, g in ipairs(TC.Groups()) do
        if TC.GroupSelected(g.id) and Usable(g) then return true end
    end
    return false
end

function TC.SetIncluded(on)
    local t = Ensure()
    if t then t.included = on and true or false end
end

-- A group that is only shared when its box is ticked (kept as skip[id] == false).
local OPT_IN = { bindings = true }
function TC.GroupSelected(id)
    local t = Peek()
    if OPT_IN[id] then return t ~= nil and type(t.skip) == "table" and t.skip[id] == false end
    return not (t and type(t.skip) == "table" and t.skip[id] == true)
end

function TC.SetGroupSelected(id, on)
    local t = Ensure()
    if not t then return end
    if OPT_IN[id] then
        if on then t.skip[id] = false else t.skip[id] = nil end
    else
        t.skip[id] = (not on) and true or nil
    end
end

-- { { id, label, page, note, scope, count, selected, usable } } for the window.
function TC.GroupList()
    local list = {}
    for _, g in ipairs(TC.Groups()) do
        local count = g.custom and (Usable(g) and g.custom.count() or 0) or #g.fields
        list[#list + 1] = { id = g.id, label = g.label, page = g.page, note = g.note, scope = g.scope, count = count,
            selected = TC.GroupSelected(g.id), usable = Usable(g), custom = g.custom ~= nil,
            customLabel = g.custom and g.custom.label(count) or nil }
    end
    return list
end

---------------------------------------------------------------------------
-- Building what goes out
---------------------------------------------------------------------------
local function AddonVersion()
    local ok, v = pcall(C_AddOns.GetAddOnMetadata, R.ADDON, "Version")
    if ok and type(v) == "string" then return v:sub(1, L.addon) end
end

-- The entry saved with your setup: effective values of the groups you included, as they are now. nil when
-- nothing is included. opts.all includes every usable group (a test); opts.selection overrides the saved choice.
function TC.Build(opts)
    opts = opts or {}
    local entry = { schema = TC.SCHEMA, status = "ok", made = time(), addon = AddonVersion(), groups = {} }
    local n, values = 0, 0
    for _, g in ipairs(TC.Groups()) do
        local want
        if opts.all then want = true
        elseif opts.selection then want = opts.selection[g.id] ~= false
        else want = TC.GroupSelected(g.id) end
        if want and Usable(g) then
            local data
            if g.custom then
                data = g.custom.export()
            else
                data = {}
                for _, f in ipairs(g.fields) do
                    data[f.slot] = data[f.slot] or {}
                    data[f.slot][f.key] = Effective(f)
                end
            end
            if data then
                entry.groups[g.id] = data
                n = n + 1
            end
        end
    end
    if n == 0 then return nil end
    return entry
end

-- For the offer: a few small numbers, nothing of the settings.
function TC.OfferInfo(entry)
    if type(entry) ~= "table" or entry.status ~= "ok" or type(entry.groups) ~= "table" then return nil end
    local n = 0
    for _ in pairs(entry.groups) do n = n + 1 end
    return { schema = entry.schema, groups = n }
end

---------------------------------------------------------------------------
-- Checking what arrives (or is read back): plain data, bounded, only named fields. Returns a table that shares
-- nothing with the input. Always returns a table for a non-nil input:
--   status "ok"       groups holds what passed; rejected[group] = how many values a group was dropped for
--   status "newer"    made by a TwichUI whose payload this one doesn't read: nothing is taken from it
--   status "damaged"  not a usable entry
---------------------------------------------------------------------------
-- Values under t, to a bounded depth (a deeper or looping table is counted as past the limit).
local function CountValues(t, limit, depth)
    depth = depth or 1
    if depth > limit then return L.values + 1 end
    local n = 0
    for _, v in pairs(t) do
        if type(v) == "table" then n = n + CountValues(v, limit, depth + 1) else n = n + 1 end
        if n > L.values then return n end
    end
    return n
end

function TC.CleanEntry(raw)
    if raw == nil then return nil end
    if type(raw) ~= "table" then return { status = "damaged" } end
    local schemaNo = raw.schema
    if not Whole(schemaNo) or schemaNo < 1 then return { status = "damaged" } end
    if schemaNo > TC.SCHEMA then
        return { schema = schemaNo, status = "newer", addon = PlainText(raw.addon, L.addon) and raw.addon or nil }
    end
    if type(raw.groups) ~= "table" then return { schema = schemaNo, status = "damaged" } end
    local entry = {
        schema = schemaNo, status = "ok", groups = {}, unknown = 0, rejected = {},
        made = Finite(raw.made) and raw.made or nil,
        addon = PlainText(raw.addon, L.addon) and raw.addon or nil,
    }
    local total, examined = 0, 0
    local byId = {}
    for _, g in ipairs(TC.Groups()) do byId[g.id] = g end
    for id, data in pairs(raw.groups) do
        examined = examined + 1
        if examined > L.values then return { schema = schemaNo, status = "damaged", why = "too-large" } end
        local g = type(id) == "string" and byId[id]
        if not g or not Usable(g) then
            entry.unknown = entry.unknown + 1
        elseif type(data) ~= "table" then
            entry.rejected[g.id] = 1
        elseif g.custom then
            total = total + CountValues(data, g.custom.depth or 6)
            if total > L.values then return { schema = schemaNo, status = "damaged", why = "too-large" } end
            local clean = g.custom.clean(data)
            if clean then entry.groups[g.id] = clean else entry.rejected[g.id] = 1 end
        else
            local out, bad = {}, 0
            for slot, vals in pairs(data) do
                examined = examined + 1
                if examined > L.values then return { schema = schemaNo, status = "damaged", why = "too-large" } end
                local idx = type(slot) == "string" and g.index[slot]
                if type(vals) ~= "table" then
                    bad = bad + 1
                elseif not idx then
                    entry.unknown = entry.unknown + 1
                else
                    for key, v in pairs(vals) do
                        total, examined = total + 1, examined + 1
                        if total > L.values or examined > L.values then return { schema = schemaNo, status = "damaged", why = "too-large" } end
                        local f = type(key) == "string" and idx[key]
                        if not f then
                            entry.unknown = entry.unknown + 1
                        elseif not KIND[f.kind](f, v) then
                            bad = bad + 1
                        else
                            out[slot] = out[slot] or {}
                            out[slot][key] = v
                        end
                    end
                end
            end
            if bad == 0 and g.check and not g.check(out) then bad = 1 end
            if bad > 0 then entry.rejected[g.id] = bad
            elseif next(out) ~= nil then entry.groups[g.id] = out end
        end
    end
    return entry
end

---------------------------------------------------------------------------
-- The review: everything that would change, before anything does
---------------------------------------------------------------------------
local function Profiles()
    local PF = R.Profiles
    if not PF then return nil end
    return PF
end

-- A short fingerprint of what a review shows: the destination profile (and how many characters share it) and,
-- for each ticked group, each setting with the value it would replace and the one it would bring. Two reviews
-- with the same fingerprint would do exactly the same thing. Used to refuse an approval given for a review that
-- is no longer true (the profile or a setting changed while the question was open). Reads only.
function TC.PlanKey(plan)
    if type(plan) ~= "table" or not plan.ok then return "" end
    local parts = { tostring(plan.profile), tostring(plan.sharedWith) }
    for _, g in ipairs(plan.groups) do
        if g.selected and g.state == "changed" then
            parts[#parts + 1] = g.id
            for _, c in ipairs(g.changes) do
                parts[#parts + 1] = tostring(c.slot) .. "." .. tostring(c.key or c.label) .. "=" .. tostring(c.old) .. ">" .. tostring(c.new)
            end
        end
    end
    return table.concat(parts, "|")
end

-- opts.selection = { [groupId] = false } leaves groups out.
-- Returns { ok, why, status, groups = { { id, label, scope, note, state, changes = { { label, old, new, reload } },
--   same, rejected } }, changed, reload = { labels }, absent = { labels }, profile, sharedWith, unknown, scopes }
function TC.Plan(entry, opts)
    opts = opts or {}
    local plan = { groups = {}, changed = 0, reload = {}, absent = {}, unknown = 0, turnsOn = {}, turnsOff = {}, spending = {} }
    if type(entry) ~= "table" then plan.why = "There are no TwichUI settings in this setup." return plan end
    plan.status, plan.schema, plan.addon, plan.made = entry.status, entry.schema, entry.addon, entry.made
    if entry.status == "newer" then
        plan.why = "These TwichUI settings were made by a newer TwichUI than this one. Update TwichUI to read them; nothing was taken from them."
        return plan
    elseif entry.status ~= "ok" then
        plan.why = "These TwichUI settings arrived damaged and can't be used. Ask for the setup to be sent again."
        return plan
    end
    -- Checked again against this client's schema: a received copy was cleaned when it arrived, possibly by an
    -- earlier version of the schema.
    local clean = TC.CleanEntry(entry)
    if clean.status ~= "ok" then
        plan.status = clean.status
        plan.why = "These TwichUI settings arrived damaged and can't be used. Ask for the setup to be sent again."
        return plan
    end
    plan.unknown = (clean.unknown or 0) + (type(entry.unknown) == "number" and entry.unknown or 0)
    -- a group dropped when the setup arrived is still reported: it is not in the stored copy any more
    if type(entry.rejected) == "table" then
        for id, n in pairs(entry.rejected) do
            if type(id) == "string" and clean.rejected[id] == nil and type(n) == "number" then clean.rejected[id] = n end
        end
    end
    local PF = Profiles()
    plan.profile = PF and PF.Current() or nil
    plan.sharedWith = (PF and plan.profile) and #PF.UsedBy(plan.profile, true) or 0
    plan.profilesAvailable = PF and (PF.Available()) or false
    local W = R.Switches
    for _, g in ipairs(TC.Groups()) do
        local data = clean.groups[g.id]
        local rejected = clean.rejected[g.id]
        local row = { id = g.id, label = g.label, scope = g.scope, note = g.note, page = g.page, changes = {}, same = 0,
            selected = opts.selection == nil or opts.selection[g.id] ~= false }
        if rejected then
            row.state, row.rejected = "invalid", rejected
            plan.groups[#plan.groups + 1] = row
        elseif data then
            if not Usable(g) then
                row.state = "unavailable"
            elseif g.custom then
                local rows, same = g.custom.review(data)
                for _, c in ipairs(rows) do row.changes[#row.changes + 1] = c end
                row.same = same
                row.state = #rows > 0 and "changed" or "same"
            else
                for _, f in ipairs(g.fields) do
                    local v = data[f.slot] and data[f.slot][f.key]
                    if v ~= nil then
                        local cur = Effective(f)
                        if cur ~= v then
                            local reload = f.switch and W and W.NeedsReload(f.key) or false
                            local show = f.show or Show
                            row.changes[#row.changes + 1] = { label = f.label or Humanize(f.key), key = f.key, slot = f.slot, old = show(cur),
                                new = show(v), reload = reload, scope = f.scope }
                            if reload and row.selected then plan.reload[#plan.reload + 1] = Humanize(f.key) end
                            -- a feature's own on/off switch changing is said plainly, apart from the long list of values
                            if f.switch and row.selected then
                                local list = v and plan.turnsOn or plan.turnsOff
                                list[#list + 1] = Humanize(f.key)
                            end
                        else
                            row.same = row.same + 1
                        end
                    end
                end
                row.state = #row.changes > 0 and "changed" or "same"
            end
            -- what a change means for spending is said plainly, apart from the list of values
            if g.disclose and row.selected and row.state == "changed" then
                for _, line in ipairs(g.disclose(data)) do plan.spending[#plan.spending + 1] = line end
            end
            plan.groups[#plan.groups + 1] = row
            if row.selected then plan.changed = plan.changed + #row.changes end
        elseif Usable(g) then
            plan.absent[#plan.absent + 1] = g.label
        end
    end
    plan.ok = #plan.groups > 0
    if not plan.ok then plan.why = "This setup holds no TwichUI settings this version can use." end
    plan.entry = clean
    return plan
end

---------------------------------------------------------------------------
-- Applying
---------------------------------------------------------------------------
local FAILURE = {
    combat = "That has to wait until you're out of combat.",
    stale = "Your profile or the settings it would change are not what you reviewed (something changed while you were deciding), so nothing was applied. Review it again.",
    nothing = "There is nothing to change: your settings already match.",
    none = "There are no TwichUI settings in this setup.",
    held = "A feature's configuration is read-only in this version. Nothing was restored. Update TwichUI before retrying.",
}

function TC.Explain(code, extra)
    if FAILURE[code] then return FAILURE[code] end
    if code == "profiles" and R.Profiles then return R.Profiles.Explain(extra) end
    return "That couldn't be done."
end

local function TakenProfile(name)
    if R.Profiles.NameTaken then return R.Profiles.NameTaken(name) end
    local low = name:lower()
    for _, other in ipairs(R.Profiles.List()) do
        if other:lower() == low then return true end
    end
    return false
end

-- A free profile name for an import from `who`.
function TC.NewProfileName(who)
    local P = R.Persist
    local base = ("From " .. tostring(who or "a friend")):gsub("[%c|]", ""):gsub("%s+", " ")
    if P.ProfileName(base) == nil then base = "Shared settings" end
    return P.FreeProfileName(base, TakenProfile) or P.FreeProfileName("Shared settings", TakenProfile)
end

-- These containers hold the imported settings and custom libraries.
-- Remember each original table and its entries so an aborted write can restore absent containers,
-- explicit false values and existing table references, even if a custom writer failed before
-- returning its Undo records. This copy only lives for the duration of the import.
local function RememberImportConfig()
    local db = TwichUIDB
    local groups = { "modules", "ui", "gear", "unlockLibrary" }
    local roots, saved = {}, {}
    local function Remember(t)
        if type(t) ~= "table" or saved[t] then return end
        local entries = {}
        saved[t] = entries
        for k, v in next, t do
            entries[k] = v
            Remember(v)
        end
    end
    for _, group in ipairs(groups) do
        roots[group] = db[group]
        Remember(db[group])
    end
    return function()
        for original, entries in pairs(saved) do
            for k in next, original do rawset(original, k, nil) end
            for k, v in pairs(entries) do rawset(original, k, v) end
        end
        for _, group in ipairs(groups) do db[group] = roots[group] end
    end
end

-- entry: a cleaned entry (pack.twichui). opts: selection, from (a name, for the Undo copy and the profile name),
-- newProfile (true: a copy of the profile in use is made and used first), expect (the TC.PlanKey of the review
-- that was approved: if what would happen now differs, nothing is applied and the reason is "stale").
-- Returns true, report | false, reason code, extra.
--   report = { changed, groups = { label }, reload = { label }, reloadPending, failed = { part }, profile, newProfile, scopes }
function TC.Apply(entry, opts)
    opts = opts or {}
    if InCombatLockdown and InCombatLockdown() then return false, "combat" end
    local PF = R.Profiles
    local available, why = PF.Available()
    if not available then return false, "profiles", why end
    local plan = TC.Plan(entry, opts)
    if not plan.ok then return false, "none" end
    if plan.changed == 0 then return false, "nothing" end
    if opts.expect and TC.PlanKey(plan) ~= opts.expect then return false, "stale" end

    local newName
    if opts.newProfile then
        newName = TC.NewProfileName(opts.from)
        if not newName then return false, "profiles", "taken" end
    end

    local restoreConfig = RememberImportConfig()
    local data = plan.entry.groups
    local undo = { created = time(), from = type(opts.from) == "string" and opts.from:sub(1, 64) or nil,
        fields = {}, weights = {}, custom = {} }
    local writes, groups = {}, {}
    local weightPlans = {}
    local prepared, prepareError = pcall(function()
        for _, row in ipairs(plan.groups) do
            if row.selected and row.state == "changed" then
                groups[#groups + 1] = row.label
                local g = TC.Group(row.id)
                if g.custom then
                    weightPlans[#weightPlans + 1] = { g = g, plan = g.custom.plan(data[row.id]), data = data[row.id] }
                else
                    for _, f in ipairs(g.fields) do
                        local v = data[row.id][f.slot] and data[row.id][f.slot][f.key]
                        if v ~= nil and Effective(f) ~= v then
                            writes[#writes + 1] = { f = f, value = v }
                            local raw = Raw(f)
                            undo.fields[#undo.fields + 1] = { g = g.id, s = f.slot, k = f.key, had = raw ~= nil, v = Copy(raw) }
                        end
                    end
                end
            end
        end
    end)
    if not prepared then
        restoreConfig()
        R.Fault("preparing TwichUI settings", prepareError)
        return false, "failed"
    end

    local transaction
    if PF.BeginImport then
        local reason
        transaction, reason = PF.BeginImport()
        if not transaction then
            restoreConfig()
            return false, "profiles", reason
        end
    elseif newName then
        return false, "profiles", "loading"
    end

    -- Custom writers defer their notifications until Profiles.Refresh, so an aborted import has not
    -- applied the new values to features. The original profile association is kept with the transaction.
    local duplicateFailure
    local ok, err = pcall(function()
        if newName then
            local duplicated, code = PF.Duplicate(newName)
            if not duplicated then duplicateFailure = code or "failed" return end
        end
        undo.profile = PF.Current()
        for _, w in ipairs(writes) do Container(w.f, true)[w.f.key] = w.value end
        for _, wp in ipairs(weightPlans) do
            local records = wp.g.custom.apply(wp.data, wp.plan, true)
            if type(records) ~= "table" then error("missing import Undo records") end
            if wp.g.custom == Weights then
                for _, r in ipairs(records) do undo.weights[#undo.weights + 1] = r end
            else
                undo.custom[wp.g.id] = records
            end
        end
        undo.count = #undo.fields + #undo.weights
        for _, records in pairs(undo.custom) do
            undo.count = undo.count + (type(records.count) == "number" and records.count or #records)
        end
    end)
    if not ok or duplicateFailure then
        if transaction then
            local restored, reason = PF.RollbackImport(transaction, restoreConfig)
            PF.EndImport(transaction)
            if not restored then R.Fault("restoring import profile", reason) end
        else
            restoreConfig()
        end
        if duplicateFailure then return false, "profiles", duplicateFailure end
        R.Fault("applying TwichUI settings", err)
        return false, "failed"
    end

    if transaction then PF.EndImport(transaction) end
    if ST.db then ST.db.twichUndo = undo end

    local refreshOk, _, info = PF.Refresh("import")
    local report = {
        changed = plan.changed, groups = groups, reload = plan.reload,
        reloadPending = refreshOk and info and info.reload or false,
        failed = refreshOk and info and info.failed or {}, profile = PF.Current(), newProfile = newName,
        from = opts.from,
    }
    TC.last = report
    return true, report
end

---------------------------------------------------------------------------
-- Undo: the values the last import replaced, put back
---------------------------------------------------------------------------
-- Shape check of an Undo copy (our own data, but a hand-edited file is possible).
local function CleanUndo(u)
    if type(u) ~= "table" or type(u.profile) ~= "string" or type(u.fields) ~= "table" or type(u.weights) ~= "table" then return false end
    if u.custom ~= nil and type(u.custom) ~= "table" then return false end
    return true
end
TC.CleanUndo = CleanUndo

function TC.Undo()
    local snap = ST.db and ST.db.twichUndo
    if not CleanUndo(snap) then return false, "none" end
    if InCombatLockdown and InCombatLockdown() then return false, "combat" end
    local PF = R.Profiles
    local available, why = PF.Available()
    if not available then return false, "profiles", why end
    if PF.Current() ~= snap.profile then return false, "profile", snap.profile end
    -- Refuse the transaction before any write; keep its undo copy intact when
    -- an owning feature now holds a newer schema or read-only configuration.
    for _, u in ipairs(snap.fields) do
        local g = type(u) == "table" and type(u.g) == "string" and TC.Group(u.g)
        if g and g.usable and not Usable(g) then return false, "held" end
    end
    for id in pairs(snap.custom or {}) do
        local g = type(id) == "string" and TC.Group(id)
        if g and (g.custom == TimeflowSpells or g.custom == AuraweaveLooks) and not g.custom.usable() then
            return false, "held"
        end
    end
    local n = 0
    for i = #snap.fields, 1, -1 do
        local u = snap.fields[i]
        local g = type(u) == "table" and type(u.g) == "string" and TC.Group(u.g)
        local f = g and g.index[u.s] and g.index[u.s][u.k]
        if f then
            local c = Container(f, true)
            if c then
                if u.had then c[f.key] = u.v else c[f.key] = nil end
                n = n + 1
            end
        end
    end
    n = n + Weights.restore(snap.weights)
    for id, records in pairs(snap.custom or {}) do
        local g = type(id) == "string" and TC.Group(id)
        if g and g.custom and g.custom ~= Weights and type(records) == "table" then n = n + g.custom.restore(records) end
    end
    ST.db.twichUndo = nil
    local ok, _, info = PF.Refresh("import-undo")
    return true, { restored = n, reloadPending = ok and info and info.reload or false }
end

-- Whether there is an Undo copy, and what it would put back: { count, profile, from, created } or nil.
function TC.UndoInfo()
    local snap = ST.db and ST.db.twichUndo
    if not CleanUndo(snap) then return nil end
    local PF = R.Profiles
    return { count = (type(snap.count) == "number" and snap.count) or (#snap.fields + #snap.weights), profile = snap.profile,
        from = snap.from, created = snap.created, here = PF and PF.Current() == snap.profile }
end

-- For the Saved data window.
function TC.StorageItem()
    local snap = ST.db and ST.db.twichUndo
    if not CleanUndo(snap) then return nil end
    return {
        key = "twichui-undo", kind = "Undo copy",
        label = "Undo for imported TwichUI settings",
        detail = ("%d settings, replaced %s"):format(type(snap.count) == "number" and snap.count or (#snap.fields + #snap.weights),
            date("%b %d", type(snap.created) == "number" and snap.created or 0)),
        bytes = ST.SizeOf(snap), remove = function() ST.db.twichUndo = nil end,
        warn = "Without it, the last import of TwichUI settings can't be undone.",
    }
end

---------------------------------------------------------------------------
-- Words for the window
---------------------------------------------------------------------------
-- Size, for the offer and the "about" figures.
function TC.Bytes(entry)
    if type(entry) ~= "table" or type(entry.groups) ~= "table" then return 0 end
    return ST.SizeOf(entry.groups)
end
