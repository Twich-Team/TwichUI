-- TwichUI: core
-- The folder starts with "!!!" so the game loads it before other addons.
-- Setup Sharing depends on that (see setup/Setups.lua); media also benefits,
-- since fonts and sounds are registered before any addon builds its lists.

local ADDON = ...
local R = {}
_G.TwichUI = R
R.ADDON = ADDON
R.PATH = [[Interface\AddOns\]] .. ADDON .. [[\]]
R.ICON = R.PATH .. [[media\icon]]
R.GOLD = "|cffC9A24A"
R.GREY = "|cff8a857c"
R.RED = "|cffc0504a"
R.GREEN = "|cff8FB35A"

local DEFAULT_MODULES = {
    media = true,            -- fonts and sounds for LibSharedMedia
    whatsTrainingSkin = true, -- EllesmereUI look for WhatsTraining's window
    foreverDungeonJournalSkin = true, -- EllesmereUI look for Forever Dungeon Journal
    attuneSkin = true,       -- EllesmereUI look for Attune
    restedxpSkin = false,    -- TwichUI's look for the RestedXP guide window (needs RestedXP; opt-in; not through EllesmereUI)
    setupSharing = true,     -- capture / send / receive / apply setups
    acceptSetups = true,     -- let friends offer setups (always asks first)
    quietLogin = true,       -- hide addon welcome messages at login/reload
    gearHints = true,        -- "Likely upgrade" line in item tooltips (stat weights: /twichui gear)
    gearBagIcons = false,    -- ... and a mark on upgrades in your bags (opt-in)
    gearRollIcons = false,   -- ... and a mark on upgrades on group loot rolls (opt-in)
    groupCheck = true,       -- version hello / group check / DM probe (group channel)
    adventureCenter = false, -- Adventure Center (opt-in): journal, loot index and wishlist, run tracker, readiness, private player journal (off: the Group Finder stays standalone)
    chronicle = true,        -- Journey Chronicle: write automatic entries (your own notes always work)
    chronicleLevels = true,  -- ... level milestones
    chronicleZones = true,   -- ... arriving in a new zone
    chronicleBosses = true,  -- ... defeating an encounter
    chronicleDeaths = false, -- ... dying (off until chosen, even with the rest on)
    chronicleGold = true,    -- ... gold earned milestones (10, 50, 100 ... 10,000)
    chronicleRiding = true,  -- ... learning a new Riding rank
    chronicleProfessions = true, -- ... learning a profession and reaching its skill milestones
    chronicleSound = true,   -- a soft page-turn sound when the Chronicle opens
    chronicleChat = true,    -- ... and say so in your own chat frame when an automatic entry is added
    welcomeBack = true,      -- a small bookmark at login: the Chronicle's last noted place and when
    arrival = true,          -- title card when arriving in a new zone (in place of the game's zone text)
    arrivalSubzones = true,  -- ... and a quieter one for smaller places within a zone
    arrivalDungeons = true,  -- ... a card with the name when walking into a dungeon or raid
    arrivalReducedMotion = false, -- ... fade only, no upward settle
    trainingNotice = true,   -- a small card after a level-up when new class spells or ranks are available to train
    notificationCenter = true,          -- the list of things waiting for you, on its data bar instrument
    notificationCenterCooldowns = true, -- ... a profession cooldown that is ready
    notificationCenterTraining = true,  -- ... class training waiting at your trainer
    cozyBagNotice = true,    -- one quiet card when the Cozy Sleeping Bag becomes available to this character (level 14, chain not finished)
    cozyBagButton = true,    -- a small movable button that opens the Cozy Sleeping Bag guide while it is available (hide it from its menu)
    friendLogin = true,      -- a small card when a Battle.net friend comes online, in place of the game's own pop-up
    friendLoginSound = true, -- ... with a soft chime (TwichUI Friend)
    partyDeath = true,       -- a card when another player in your party dies
    partyDeathSound = true,  -- ... with a lament (LAMENT.mp3), once
    personalVitals = false,  -- Personal Vitals: your health and power on screen, beside the game's frames (opt-in; vitals/)
    personalCast = false,    -- Personal Vitals: your cast bar on screen, beside the game's own (opt-in; vitals/)
    actionBars = false,      -- Action bars: TwichUI's own, in place of the game's or EllesmereUI's (opt-in through Interface ownership; same slots and keys; actionbars/)
    databars = false,        -- Optional Forged Instruments HUD, alongside native panels.
    foodDrink = false,       -- Food and Drink buttons: you click, they eat or drink the best food or drink in your bags (opt-in)
    foodDrinkFood = true,    -- ... the Food button
    foodDrinkDrink = true,   -- ... the Drink button
    foodDrinkUnlock = false, -- ... moved in EllesmereUI's Unlock Mode instead of Edit Mode (needs EllesmereUI; opt-in, explicit true only)
    campingBar = false,      -- Camping bar: the campfire kit, camp objects your professions make and the Cozy Sleeping Bag, filled in for you (opt-in; you click; camping/)
    mageTravel = true,       -- Mage Travel launcher on a data bar: teleports and portals, cast by your click (Mages only)
    mageConjure = true,      -- Mage Conjuring launcher on a data bar: food and water ranks, cast by your click (Mages only)
    mageRefreshments = false, -- Mage refreshments panel: plan food and water for your group, conjure by click or key, a checklist (Mages only, opt-in)
    mageRefreshmentsTrade = true, -- ... and a Fill trade button under the trade window, and counting completed trades (needs the one above)
    mageRefreshmentsAutoFill = true, -- ... and filling a group member's trade by itself when it opens (needs the one above)
    mageSell = false,        -- Mage: sell ordinary (non-conjured) food and drink at merchants (Mages only, opt-in; explicit true only)
    mageSellFood = true,     -- ... ordinary food (needs the one above)
    mageSellDrink = true,    -- ... ordinary drink (needs the first one)
    mageSellDryRun = true,   -- ... only say what would be sold, sell nothing (on until turned off)
    auctionPosting = true,   -- inert: the legacy "Sell from Bags" tab is gone; the key stays for saved profiles and shares
    workshopAutoScan = false, -- Workshop: kept for a later decision; prices are updated only by the player's own Scan prices click (WorkshopAuto.POLICY = "manual"), whatever this says
    mailGoldSummary = true,  -- one chat line when you close the mailbox: the money you took from mail during that visit (nothing is saved)
    restock = false,         -- Vendor restocking: keep chosen items at a target in your bags, bought from merchants (opt-in, explicit true only; asks first unless you confirm otherwise)
    magicInventory = false,  -- Magic Inventory: rules that prepare items to mail or deposit; moves them only when you review and click at a mailbox, bank or guild bank (opt-in, explicit true only; inventory/)
    chatClean = false,       -- Chat cleaning: hide unwanted messages in the public channels you choose (opt-in, explicit true only)
    classBars = false,       -- Class resource bars: your class's resources as bars (opt-in; nothing else's bars are hidden or moved)
    targetArt = false,       -- Target Portrait Decorations: a dragon on EllesmereUI's target frame by the target's classification (opt-in; needs EllesmereUI's target frame; decoration only)
    timeflow = false,        -- Cooldown timeline; display only, opt in.
    auraweave = false,       -- Native current-target aura bars; opt in from Auraweave Studio.
    executeRange = false,    -- Personal health threshold on verified EllesmereUI target and enemy nameplate health bars (visual only)
    hazardAlerts = false,    -- Hazard alerts: the game plays a sound when an aura you list lands on you, grows or fades (opt-in; no combat log is read, nothing is automated)
    reminders = true,        -- Reminders: artwork, an icon or text when conditions you set are true (none exist until you make one, and each starts turned off; reminders/)
    barGlows = true,         -- Action bar glows: your bar buttons glow for a missing buff, weapon buff, seal or tracking, a low reagent or item, a ready cooldown, a proc or an old rank (each spell can be turned off; reads only, never casts; glows/)
    lootRolls = false,       -- Loot Rolls: a card for each group-loot roll, and optional rules that can choose Need, Greed or Pass after a countdown you can stop (opt-in; loot/)
    buffBack = false,        -- Return the Favor: who just buffed you, in a short list; click a name to buff them back (opt-in; casts only when you click; buffback/)
    echoesOfFaith = false,   -- Echoes of Faith: your own Prayer of Mending tracked and shown by your portrait (opt-in, Priests only; informs only, never casts or acts)
    healerWatch = false,     -- Healer Watch: one healer's mana, confirmed drinking and recent mana messages in a small panel, in dungeons (opt-in; informs only, never sends or decides anything; healer/)
    qolSummons = false,      -- Quality of Life (all opt-in, see qol/QoL.lua): accept summons
    qolResurrect = false,    -- ... accept a resurrection offered to you
    qolResurrectCombat = false, -- ... including a combat resurrection (needs the one above)
    qolReleasePvP = false,   -- ... release your spirit after dying in a battleground
    qolDuels = false,        -- ... decline duel requests (except from the people you choose)
    qolDuelsToDeath = false, -- ... and duels to the death (needs the one above)
    qolInvites = false,      -- ... accept a group invitation from the friends and/or guild members you choose
    qolDeclineInvites = false, -- ... decline group invitations (except from the friends and/or guild members you choose)
    qolQuickKeybind = false, -- ... a Quick Keybind button in the Game Menu
    qolLootSparkles = false, -- ... keep the game's quest item sparkles on, including after graphics preset changes
    qolGroupFinderZones = false, -- ... show the leader's zone on each Group Finder listing, marked when it is your zone
    qolHerbSparkles = false, -- ... sparkle on the nearby herb selected by the game's interaction targeting
    qolOreSparkles = false,  -- ... sparkle on the nearby ore selected by the game's interaction targeting
    qolHideErrors = false,   -- ... hide the red error messages (and their voice and sound); see qol/ErrorMessages.lua
    qolHideErrorsKeep = true, -- ... but still show a full bag, a full quest log and a few others (needs the one above)
    qolHideErrorSpeech = false, -- ... silence the spoken part of error messages (the game's Enable Error Speech setting)
    qolGuideWaypoint = false, -- ... the game's waypoint on RestedXP's current destination (needs RestedXP)
    qolGuideAuto = false,    -- ... hide RestedXP's guide in the situations you choose, and show it again after (needs RestedXP)
    qolGuideAutoDungeon = true,  -- ... in a dungeon (needs the one above)
    qolGuideAutoRaid = true,     -- ... in a raid
    qolGuideAutoPvP = true,      -- ... in a battleground or arena
    qolGuideAutoGroup = false,   -- ... in a party or raid, anywhere
    qolGuideAutoResting = false, -- ... while resting (an inn or a city)
    qolGuideAutoFlight = false,  -- ... on a flight path
    qolGuideTracker = false,     -- EllesmereUI's quest tracker on mouseover while RestedXP's guide is shown, and back when hidden (needs RestedXP and EllesmereUI's Quest Tracker)
    qolMageConjureFoodDrink = false, -- ... show conjure food/water when no consumables are in bags and player is a mage
    qolTwichUISettingsButton = true,  -- TwichUI button in the Game Menu (core feature, always enabled)
    markersTarget = false,   -- Marker cycling: a key marks your target with the next target marker in your order (opt-in; markers/)
    markersWorld = false,    -- ... and a key places the next world marker at the mouse pointer (opt-in)
    markersBar = false,      -- ... and a bar of target markers appears while you hold a modifier key, to click one (opt-in)
    partyPins = true,        -- Party pins: named map pins of your own, and ones shared with party members who have TwichUI (on; a profile that already saved false keeps it)
    mapPings = true,         -- ... and map pings: a spot on the world map shared with your group for a few seconds (works only while Party pins is on)
    mapPingsSend = true,     -- ... your gesture sends a ping to your group
    mapPingsReceive = true,  -- ... pings from your group are taken in (shown, listed, with a sound)
    navigation = false,      -- Navigation: walking routes to a place you choose, with a frame, an arrow and trails on the maps (opt-in; nav/)
    mapExplore = false,      -- World map exploration: deeper zoom and panning, terrain detail, cave and dungeon maps, places and travel links (opt-in; map/)
    npcMap = true,           -- Vendors and trainers: note the NPCs you deal with and show the kinds you choose on the world map; pass new finds to your group and guild and take theirs in (on by default, each part can be turned off; npcs/)
}
R.DEFAULT_MODULES = DEFAULT_MODULES   -- Switches.lua and the settings window (each switch's default)

function R.Print(fmt, ...)
    print((R.GOLD .. "TwichUI:|r " .. fmt):format(...))
end

function R:Enabled(key)
    return TwichUIDB and TwichUIDB.modules and TwichUIDB.modules[key] ~= false
end

-- Turns a switch on or off from somewhere other than its checkbox. It goes through Switches.lua, so the
-- feature's own update runs once, an open settings window follows, and a later click on the checkbox is judged
-- against the right value. alreadyApplied: the caller has done what the change needs.
function R:SetEnabled(key, on, alreadyApplied)
    if R.Switches then
        R.Switches.Set(key, on, alreadyApplied)
    elseif TwichUIDB and type(TwichUIDB.modules) == "table" then
        TwichUIDB.modules[key] = on and true or false
    end
end

---------------------------------------------------------------------------
-- Instrumentation points for TwichUI_Diagnostics (a load-on-demand addon; docs/diagnostics.md).
-- Until a capture runs, R.Perf.on is false and every function here does nothing. A call site is
--     local pt = Perf.on and Perf.Start("npcs.search")  ...  if pt then Perf.Stop(pt) end
-- which costs one table read and a test while off: no timer, clock read, table, string or stack.
-- Perf.Call(id, fn, ...) runs fn(...) inside a scope and returns all its results (a tail call while off).
-- TwichUI_Diagnostics puts its own Start, Stop, Count, ... here while it records and sets `on`; the
-- core never times anything itself. Ids are stable "area.operation" names; Describe and Gauge only
-- note a description or a reader (a function returning a number) for the diagnostics window.
---------------------------------------------------------------------------
local Perf = { on = false, captureID = 0, ops = {}, gauges = {} }
R.Perf = Perf
local function Nothing() end
Perf.Start, Perf.Stop, Perf.Count, Perf.Fault, Perf.Received, Perf.Callback = Nothing, Nothing, Nothing, Nothing, Nothing, Nothing
-- Elapsed waits/milestones are distributions, never synchronous CPU scopes.
Perf.Observe = Nothing
-- A point on the Developer Lab's session timeline: Perf.Event(category, kind, detail). Nothing unless it records.
Perf.Event = Nothing
function Perf.Finish(_, ...) return ... end
function Perf.Call(id, fn, ...)
    if not Perf.on then return fn(...) end
    return Perf.Finish(Perf.Start(id), fn(...))
end
-- Perf.Wrap(id, fn) is fn that runs inside a scope while a capture records (for a hook or a frame's OnEvent, where there
-- is no call site of ours to guard); while off, one test and a tail call.
function Perf.Wrap(id, fn)
    return function(...)
        if not Perf.on then return fn(...) end
        return Perf.Finish(Perf.Start(id), fn(...))
    end
end
-- spec: { module = "npcs", label = "plain words", kind = "rebuild" | "layout" | "search" | "init" | ..., visible = gaugeId }
function Perf.Describe(id, spec) Perf.ops[id] = spec end
-- spec: { label, unit = "count" | "KB" | ..., kind = "pool" | "cache" | "listeners" | "state", read = function() -> number }
function Perf.Gauge(id, spec)
    spec.id = id
    for i, g in ipairs(Perf.gauges) do if g.id == id then Perf.gauges[i] = spec return end end
    Perf.gauges[#Perf.gauges + 1] = spec
end

-- An error caught in one of our own handlers: noted for the troubleshooting report (if loaded), then
-- handed to the game's error handler exactly as before. Nothing is hidden or replaced.
-- The last few caught errors, this session only, for /tui ahdiagnose.
R.RecentFaults = {}
local function Fault(source, err)
    local recent = R.RecentFaults
    if #recent >= 10 then table.remove(recent, 1) end
    recent[#recent + 1] = tostring(source) .. ": " .. tostring(err):sub(1, 300)
    if R.MapTrace and type(source) == "string" and source:match("^map ") then R.MapTrace("map-error") end
    if R.Diag then R.Diag.Error(source, err) end
    if Perf.on then Perf.Fault(source, err) end
    geterrorhandler()(err)
end
R.Fault = Fault

---------------------------------------------------------------------------
-- Fitting a window to the screen. TwichUI's windows are a fixed size in screen units, so a small game
-- window (or a high UI scale) can leave less room than a window needs, and its edge, close box or buttons
-- end up off screen. FitToScreen only ever makes a window smaller, and only as much as it takes; it sets
-- the scale from the window's own size each time (never multiplying an earlier result), so the window is
-- back at full size as soon as there is room. Text is never resized on its own. Cards and movers keep
-- their saved places and are not touched by this.
---------------------------------------------------------------------------
local FIT_MARGIN, FIT_MIN_SCALE = 24, 0.6

-- The scale (FIT_MIN_SCALE to 1) at which a width by height window fits a screen of those units, leaving a margin.
function R.FitScale(width, height, screenWidth, screenHeight)
    local function Usable(n) return type(n) == "number" and n == n and n > 0 and n < math.huge end
    if not (Usable(width) and Usable(height) and Usable(screenWidth) and Usable(screenHeight)) then return 1 end
    local scale = math.min(1, (screenWidth - FIT_MARGIN * 2) / width, (screenHeight - FIT_MARGIN * 2) / height)
    return math.max(FIT_MIN_SCALE, scale)
end

-- For a window parented to UIParent. Usable directly as an OnShow handler.
function R.FitToScreen(frame)
    if not (frame and UIParent) then return end
    local scale = R.FitScale(frame:GetWidth(), frame:GetHeight(), UIParent:GetWidth(), UIParent:GetHeight())
    if math.abs((frame:GetScale() or 1) - scale) > 0.001 then frame:SetScale(scale) end
end

---------------------------------------------------------------------------
-- Tiny event bus so modules can share one frame and run in a known order.
-- A listener may add or remove listeners (itself included) while its event is being delivered: the
-- delivery in progress still reaches every listener that is still registered, once, in order. A listener
-- removed during delivery is only marked (false) and the list is tidied when the delivery ends.
-- Registering the same function for the same event twice is one registration.
---------------------------------------------------------------------------
local listeners = {}

local function Tidy(event, list)
    for i = #list, 1, -1 do
        if not list[i] then table.remove(list, i) end
    end
    list.dirty = false
    if #list == 0 then
        listeners[event] = nil
        if event~="PLAYER_LOGOUT" then R.frame:UnregisterEvent(event) end
    end
end

function R:On(event, fn)
    local list = listeners[event]
    if not list then
        list = { busy = 0 }
        listeners[event] = list
    end
    for i = 1, #list do
        if list[i] == fn then return end
    end
    table.insert(list, fn)
    R.frame:RegisterEvent(event)
end

-- Stops calling fn for event; the event itself is unregistered once nobody listens.
function R:Off(event, fn)
    local list = listeners[event]
    if not list then return end
    for i = #list, 1, -1 do
        if list[i] == fn then
            if list.busy > 0 then
                list[i] = false
                list.dirty = true
            else
                table.remove(list, i)
            end
        end
    end
    if list.busy == 0 then Tidy(event, list) end
end

-- Read only, for TwichUI_Diagnostics: how many listeners each event has now, into `into`.
function R.ListenerCounts(into)
    for event, list in pairs(listeners) do
        local n = 0
        for i = 1, #list do if list[i] then n = n + 1 end end
        into[event] = n
    end
    return into
end

R.frame = CreateFrame("Frame")
local function FinalizeSavedData(event)
    if event~="PLAYER_LOGOUT" then return end
    local failures={}
    if R.Profiles and R.Profiles.BeforeSave then
        local ok,err=pcall(R.Profiles.BeforeSave);if not ok then failures[#failures+1]=err end
    end
    if R.Persist and R.Persist.Release then
        local ok,err=pcall(R.Persist.Release);if not ok then failures[#failures+1]=err end
    end
    for _,err in ipairs(failures) do Fault("saved data finalization",err) end
end
R.frame:RegisterEvent("PLAYER_LOGOUT")
R.frame:SetScript("OnEvent", function(_, event, ...)
    local list = listeners[event]
    if not list then FinalizeSavedData(event);return end
    local perf = Perf.on   -- while a capture runs: one received event, then each callback it reaches
    if perf then Perf.Received(event, list) end
    list.busy = list.busy + 1
    for i = 1, #list do    -- the count as delivery began: listeners added meanwhile wait for the next one
        local fn = list[i]
        if fn then
            local pt = perf and Perf.Callback(event, fn, i)
            local ok, err = pcall(fn, ...)
            if pt then Perf.Stop(pt) end
            if not ok then Fault("event " .. event, err) end
        end
    end
    list.busy = list.busy - 1
    if list.busy == 0 and list.dirty then Tidy(event, list) end
    FinalizeSavedData(event)
end)

---------------------------------------------------------------------------
-- Where the addon is in its start-up, and the game's world state.
-- Distinct on purpose: code loaded, saved variables validated, configuration ready, startup hooks run,
-- logged in, and in the world. A feature being switched on is none of these. Features that need the
-- world (bags, location, friend lists) ask InWorld() and listen for PLAYER_ENTERING_WORLD to try again.
-- Reason codes are counted for /tui diagnostics: a short fixed vocabulary, never names or text.
---------------------------------------------------------------------------
local Life = {
    savedVariables = "pending",   -- "pending" | "ready" | "failed"
    configReady = false, hooksRun = 0, hookFailures = 0, loggedIn = false, worldEntries = 0,
    notes = {}, noteKinds = 0, notesDropped = 0,
}
R.Life = Life
local MAX_NOTE_KINDS = 32
local inWorld = false

function Life.InWorld() return inWorld end

-- Counts one occurrence of a reason code ("deferred-combat", "cancelled-stale", ...). Bounded.
function Life.Note(code)
    if type(code) ~= "string" then return end
    local n = Life.notes[code]
    if n then Life.notes[code] = n + 1
    elseif Life.noteKinds < MAX_NOTE_KINDS then Life.notes[code], Life.noteKinds = 1, Life.noteKinds + 1
    else Life.notesDropped = Life.notesDropped + 1 end
end

-- Read only, for /tui diagnostics.
function Life.Snapshot()
    local copy = {}
    for k, v in pairs(Life.notes) do copy[k] = v end
    return {
        savedVariables = Life.savedVariables, configReady = Life.configReady, hooksRun = Life.hooksRun,
        hookFailures = Life.hookFailures, loggedIn = Life.loggedIn, inWorld = inWorld, worldEntries = Life.worldEntries,
        notes = copy, notesDropped = Life.notesDropped,
    }
end

-- Registered here, before any module's listener, so the state is already right when theirs run.
R:On("PLAYER_LOGIN", function() Life.loggedIn = true end)
R:On("PLAYER_ENTERING_WORLD", function() inWorld = true; Life.worldEntries = Life.worldEntries + 1 end)
R:On("PLAYER_LEAVING_WORLD", function() inWorld = false end)

-- Hooks run once, right after our saved variables load (before other addons).
R.initHooks = {}
function R:OnInit(fn) table.insert(R.initHooks, fn) end

R.frame:RegisterEvent("ADDON_LOADED")
R.frame:HookScript("OnEvent", function(_, event, name)
    if event ~= "ADDON_LOADED" or name ~= ADDON then return end
    -- A start-up capture armed in TwichUI_Diagnostics begins here (DiagnosticsLauncher.lua): the earliest moment
    -- TwichUI's own code can watch, after its files ran and its saved data was read. Nothing happens unless armed.
    if R.DiagnosticsLauncher then R.DiagnosticsLauncher.ArmedBoot() end
    -- Schema, upgrade, defaults and damaged-data repair live in Persist.lua (see docs/persistence.md).
    local pt = Perf.on and Perf.Start("core.savedData")
    local loaded, loadErr = pcall(R.Persist.LoadMain)
    if pt then Perf.Stop(pt) end
    Life.savedVariables = loaded and "ready" or "failed"
    if not loaded then Fault("saved data", loadErr) end
    -- Only matters if Persist failed part way: the rest of the addon needs these to be tables.
    if type(TwichUIDB) ~= "table" then TwichUIDB = {} end
    TwichUIBackupDB = type(TwichUIBackupDB) == "table" and TwichUIBackupDB or {}
    TwichUIShareDB = type(TwichUIShareDB) == "table" and TwichUIShareDB or {}   -- only your saved setup (what make_pack ships)
    if type(TwichUIDB.modules) ~= "table" then TwichUIDB.modules = {} end
    -- This character's profile is put in place before anything reads the settings (Profiles.lua).
    if R.Profiles then
        local ok, err = pcall(R.Profiles.Load)
        if not ok then Fault("profiles", err) end
    end
    for k, v in pairs(DEFAULT_MODULES) do
        if TwichUIDB.modules[k] == nil then TwichUIDB.modules[k] = v end
    end
    Life.configReady = true
    for i, fn in ipairs(R.initHooks) do
        local hpt = Perf.on and Perf.Start("core.startupHook", i)
        local ok, err = pcall(fn)
        if hpt then Perf.Stop(hpt) end
        Life.hooksRun = Life.hooksRun + 1
        if not ok then
            Life.hookFailures = Life.hookFailures + 1
            Life.Note("init-failed")
            Fault("startup hook " .. i, err)
        end
    end
end)

---------------------------------------------------------------------------
-- EllesmereUI skinning. We load before EllesmereUI, so register once it has
-- loaded. EllesmereUI hands us its skin toolkit (S) at login, if the user
-- has third-party skins switched on. S stays nil otherwise; every consumer
-- falls back to a plain look.
---------------------------------------------------------------------------
R.S = nil
R.skinCallbacks = {}
function R:OnSkin(fn)
    if R.S then fn(R.S) else table.insert(R.skinCallbacks, fn) end
end

local function RegisterWithEllesmere()
    if R.euiRegistered or not (EllesmereUI and EllesmereUI.RegisterSkin) then return end
    R.euiRegistered = true
    EllesmereUI.RegisterSkin("TwichUI", function(S)
        R.S = S
        for _, fn in ipairs(R.skinCallbacks) do
            local ok, err = pcall(fn, S)
            if not ok then Fault("EllesmereUI skin", err) end
        end
        wipe(R.skinCallbacks)
    end)
end

R:On("ADDON_LOADED", function(name)
    if name == "EllesmereUI" then RegisterWithEllesmere() end
end)
R:On("PLAYER_LOGIN", RegisterWithEllesmere)   -- in case EllesmereUI loaded oddly

---------------------------------------------------------------------------
-- Entry points
---------------------------------------------------------------------------
-- R:OpenSettings(page, setting) is in SettingsLauncher.lua.
function TwichUI_OnCompartmentClick(_, button)
    if button == "RightButton" then R:OpenSettings()
    elseif R.Window then R.Window:Toggle() end
end

---------------------------------------------------------------------------
-- Slash commands: /twichui and /tui share one parser.
-- /pack and /aeskin are gone; use /tui share and /tui skin.
---------------------------------------------------------------------------
local COMMANDS   -- ordered: { name, usage, description, fn(arg) }

local function Unavailable(what) R.Print("%s isn't available right now.", what) end

local function ShowHelp()
    R.Print("/tui (or /twichui) commands:")
    for _, c in ipairs(COMMANDS) do
        if not c.hidden then print(("  %s/tui %s|r %s- %s|r"):format(R.GOLD, c.usage, R.GREY, c.desc)) end
    end
end

COMMANDS = {
    { name = "help", usage = "help", desc = "this list", fn = ShowHelp },
    { name = "options", usage = "options", desc = "open TwichUI settings", fn = function() R:OpenSettings() end },
    { name = "legacysettings", usage = "legacysettings", hidden = true, desc = "open TwichUI settings", fn = function() R:OpenSettings() end },
    { name = "share", usage = "share [test|status]", desc = "share setup window; test sends to yourself", fn = function(arg)
        R.ShareCommand(arg)
    end },
    { name = "check", usage = "check", desc = "group's TwichUI versions and missing addons", fn = function()
        if R.Group then R.Group:RunCheck() else Unavailable("Group check") end
    end },
    { name = "version", usage = "version", desc = "your TwichUI version", fn = function()
        if R.Group then R.Print("version %s.", R.Group.Version()) else Unavailable("Version") end
    end },
    { name = "restore", usage = "restore", desc = "backups window", fn = function()
        if R.Window then R.Window:Show("backups") else Unavailable("Backups") end
    end },
    { name = "data", usage = "data|saved", desc = "what your addons keep between sessions; saved: TwichUI's own, and what Send sends (read-only unless you turn on advanced cleanup)", fn = function()
        if R.StoredDataWindow then R.StoredDataWindow:Show() else Unavailable("Addon data") end
    end },
    { name = "saved", usage = "saved", desc = "TwichUI's own saved data, and what Send sends (read-only unless you turn on advanced cleanup; listed with data)", hidden = true, fn = function()
        if R.ExplorerWindow then R.ExplorerWindow.Show() else Unavailable("Saved Data Explorer") end
    end },
    { name = "gear", usage = "gear", desc = "stat weights for upgrade hints", fn = function()
        if R.GearWindow then R.GearWindow:Show() else Unavailable("Gear window") end
    end },
    { name = "adventure", usage = "adventure [finder|journal|loot|readiness|players|history|progress|reputation]", desc = "the Adventure Center: where to go next, the run tracker, loot, readiness and your progress", fn = function(arg)
        local pages = { finder = "groupFinder", group = "groupFinder", journal = "journal", loot = "loot", readiness = "readiness", ready = "readiness", players = "players", overview = "overview",
            history = "history", runs = "history", progress = "progression", progression = "progression", reputation = "reputation", rep = "reputation" }
        if not R.Adventure or not R.Adventure.Toggle then Unavailable("Adventure Center") return end
        arg = type(arg) == "string" and arg:lower():match("^%s*(%S*)") or ""
        R.Adventure.Toggle(pages[arg])
    end },
    { name = "chronicle", usage = "chronicle", desc = "your journey chronicle", fn = function()
        if R.ChronicleWindow then R.ChronicleWindow:Toggle() else Unavailable("Journey Chronicle") end
    end },
    { name = "bars", usage = "bars", desc = "class resource bars settings (listed in their options)", hidden = true, fn = function() R:OpenSettings("classBars") end },
    { name = "refreshments", usage = "refreshments", desc = "Mage refreshments panel (Mages)", fn = function()
        if R.RefreshmentsPanel then R.RefreshmentsPanel.Toggle() else Unavailable("Mage refreshments") end
    end },
    { name = "pins", usage = "pins", desc = "your map pins and your party's (Party pins; listed in its options)", hidden = true, fn = function()
        if not R.PinsWindow then Unavailable("Party pins") return end
        if not R:Enabled("partyPins") then R.Print("Party pins are turned off. Turn them on in /tui options (Pins and Pings).") return end
        R.PinsWindow.Toggle()
    end },
    { name = "ping", usage = "ping", desc = "ping your group on the world map: the next map click (Map pings; listed in the Pins and Pings options)", hidden = true, fn = function()
        if not R.MapPingView then Unavailable("Map pings") return end
        if not R:Enabled("partyPins") or not R:Enabled("mapPings") then R.Print("Map pings are turned off. Turn them on in /tui options (Pins and Pings).") return end
        R.MapPingView.Arm()
    end },
    { name = "bag", usage = "bag", desc = "the Cozy Sleeping Bag guide (listed in its options)", hidden = true, fn = function()
        if R.CozyBagWindow then R.CozyBagWindow.Toggle() else Unavailable("The Cozy Sleeping Bag guide") end
    end },
    { name = "cozybag", alias = "bag", hidden = true },
    { name = "nav", usage = "nav [x y|waypoint|stop|recalc]", desc = "walk to a place: coordinates on your map, or the game's waypoint; stop or plan again (Navigation; listed in its options)", hidden = true, fn = function(arg)
        if R.Nav then R.Nav.Command(arg) else Unavailable("Navigation") end
    end },
    { name = "npcs", usage = "npcs [send party|guild|<name>|probe]", desc = "vendors and trainers on your map: their options; send your list; probe what the game reports (listed in its options)", hidden = true, fn = function(arg)
        if R.NpcCommand then R.NpcCommand(arg) else Unavailable("Vendors and trainers") end
    end },
    { name = "sell", usage = "sell", desc = "what selling ordinary food and drink would keep and sell (Mages; listed in the Mage options)", hidden = true, fn = function()
        if R.MageSellWindow then R.MageSellWindow.Toggle() else Unavailable("Selling ordinary food and drink") end
    end },
    { name = "about", usage = "about", desc = "show a short introduction to TwichUI", fn = function()
        if R.Welcome then R.Welcome.Show() else Unavailable("The welcome") end
    end },
    { name = "welcome", usage = "welcome", desc = "preview the Chronicle's Welcome Back bookmark now", fn = function()
        if not R.WelcomeBack then Unavailable("Welcome Back") return end
        local ok, why = R.WelcomeBack.Preview()
        if not ok then R.Print(why) end
    end },
    { name = "training", usage = "training [level]", desc = "preview the new training card for a level", fn = function(arg)
        if not R.Training then Unavailable("New training") return end
        local level = (arg or ""):match("^(%d+)$")
        local ok, why
        if level then ok, why = R.Training.Preview(tonumber(level))
        elseif (arg or "") == "" then ok, why = R.Training.Preview()
        else ok, why = false, "Type /tui training, or /tui training 20 for another level." end
        if not ok then R.Print(why) end
    end },
    { name = "friend", usage = "friend", desc = "preview the Battle.net friend login card now", fn = function()
        if R.FriendLogin then R.FriendLogin.Preview() else Unavailable("Friend login") end
    end },
    { name = "support", usage = "support [test|status]", desc = "Support Center: errors TwichUI ran into, and reporting them; test raises a real error on purpose, status says what is listening", fn = function(arg)
        if not R.Support then Unavailable("Support Center")
        elseif (arg or ""):lower() == "test" and R.Support.RaiseTestError then R.Support.RaiseTestError()
        elseif (arg or ""):lower() == "status" then for _, line in ipairs(R.Support.Status()) do R.Print(line) end
        else R.Support.Open() end
    end },
    { name = "areas", usage = "areas", desc = "record the room names the game gives as you walk a dungeon; type again for the list", hidden = true, fn = function()
        local position = R.Adventure and R.Adventure.DungeonPosition
        if position then position.ToggleAreaLog() else Unavailable("Area names") end
    end },
    { name = "diagnostics", usage = "diagnostics [start|stop|clear|status]", desc = "troubleshooting report to copy; start or stop tracing", fn = function(arg)
        if R.DiagWindow then R.DiagWindow.Command(arg) else Unavailable("Troubleshooting") end
    end },
    { name = "perf", usage = "perf [start [preset]|stop|cancel|mark [note]|status|arm]", desc = "TwichUI Diagnostics: record and inspect TwichUI's performance, and export a report (loads only when used; listed on the Troubleshooting page)", hidden = true, fn = function(arg)
        if R.DiagnosticsLauncher then R.DiagnosticsLauncher.Command(arg) else Unavailable("TwichUI Diagnostics") end
    end },
    { name = "mapdiag", usage = "mapdiag", desc = "capture a map issue and copy an AI-readable report", fn = function()
        if R.DiagnosticsLauncher then R.DiagnosticsLauncher.OpenMap() else Unavailable("Map Diagnostics") end
    end },
    { name = "unlock", usage = "unlock", desc = "Unlock Mode: move and size TwichUI's elements on your screen, then Save & Lock", fn = function()
        if R.Unlock and R.Unlock.Open then R.Unlock.Toggle() else Unavailable("Unlock Mode") end
    end },
    { name = "bars", usage = "bars [on|off|status]", desc = "TwichUI's own action bars: use them, or go back to the bars you had", fn = function(arg)
        if R.ActionBars then R.ActionBars.Command(arg) else Unavailable("Action bars") end
    end },
    { name = "bind", usage = "bind", desc = "quick bind: point at a TwichUI bar button and press a key", fn = function()
        if R.QuickBind then R.QuickBind.Command() else Unavailable("Key bindings") end
    end },
    { name = "databars", usage = "databars [on|off|status|recover]", desc = "show, hide or recover your Databars", fn = function(arg)
        if R.Databars and R.Databars.Command then R.Databars.Command(arg) else Unavailable("Databars") end
    end },
    { name = "layout", usage = "layout", desc = "Layout Studio: saved and included layouts, presets and guided setup", fn = function(arg)
        local word, rest = (arg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
        if word == "firstrun" and R.Onboarding then R.Onboarding.Command(rest) return end
        local mode
        -- for the person who makes TwichUI's layouts: the Release tab of Layout Studio
        if word == "author" and R.LayoutRelease then
            R.LayoutRelease.SetAuthor(rest ~= "off")
            R.Print("layout releasing is %s.", rest == "off" and "off" or "on: Layout Studio has a Release tab")
            if rest == "off" then return end
            mode = "release"
        end
        if not R.LayoutStudio then Unavailable("Layout Studio") return end
        R.LayoutStudio.openMode = mode
        R:OpenSettings("layoutStudio")
    end },
    { name = "ahpreview", usage = "ahpreview", desc = "open the standalone Auction House preview (replacement and transactions off)", hidden = true, fn = function()
        if R.WorkshopLauncher then R.WorkshopLauncher.AuctionPreview() else Unavailable("Auction House preview") end
    end },
    { name = "ahdebug", usage = "ahdebug on|off|status", desc = "experimental Auction House replacement", fn = function(arg)
        if R.AuctionHost then R.AuctionHost.DebugCommand(arg) else Unavailable("Auction House") end
    end },
    { name = "ahdiagnose", usage = "ahdiagnose", desc = "copy a report about the Auction House window (run it with the window open)", fn = function()
        if R.AHDiagnose then R.AHDiagnose.Show() else Unavailable("Auction House diagnosis") end
    end },
    { name = "ahproof", usage = "ahproof [on|off|status]", desc = "AH-1a lifecycle diagnostic (default off, 30 seconds, no replacement pages)", hidden = true, fn = function(arg)
        if R.AuctionHost then R.AuctionHost.Command(arg) else Unavailable("AH-1a diagnostic") end
    end },
    { name = "workshop", usage = "workshop", desc = "the Workshop: your professions' recipes, a craft queue and the materials still needed (listed on the Workshop page and the TwichUI menu; loads only when opened)", hidden = true, fn = function(arg)
        if R.WorkshopLauncher then R.WorkshopLauncher.Command(arg) else Unavailable("The Workshop") end
    end },
    { name = "fish", usage = "fish [help]", desc = "TwichUI Fishing: status, sessions and options for the fishing key (Key Bindings > TwichUI; loads it when first used)", hidden = true, fn = function(arg)
        if R.FishingLauncher then R.FishingLauncher.Command(arg) else Unavailable("TwichUI Fishing") end
    end },
    { name = "hidden", usage = "hidden", desc = "welcome messages hidden at login", fn = function()
        if R.Quiet then R.Quiet:ShowHidden() else Unavailable("Quiet login") end
    end },
    { name = "commtest", usage = "commtest party|guild|direct <name>", desc = "test addon messages with another TwichUI user", fn = function(arg)
        if R.CommTest then R.CommTest.Run(arg) else Unavailable("Comm test") end
    end },
    { name = "timeflow", usage = "timeflow [add | remove | list | move | report]", desc = "Timeflow, the cooldown timeline, and its settings", fn = function(arg)
        if R.Timeflow then R.Timeflow.Command(arg) else Unavailable("Timeflow") end
    end },
    { name = "auraweave", usage = "auraweave status | preview", desc = "Auraweave target aura bars and their settings", fn = function(arg)
        if R.AuraweaveNative then R.AuraweaveNative.Command(arg) else Unavailable("Auraweave") end
    end },
    -- Kept for confirming Prayer of Mending's IDs and what the game lets addons read (docs/echoes-of-faith.md).
    { name = "eof", usage = "eof probe | native | slots [log] | messenger | dawn [0-5] | preview | sim", desc = "Echoes of Faith: probe what the game says about Prayer of Mending", hidden = true, fn = function(arg)
        local a = (arg or ""):lower():match("^%s*(%S*)")
        if a == "probe" and R.EchoesTracker then R.EchoesTracker.Probe()
        elseif a == "dawn" and R.EchoesDawn then
            local n = (arg or ""):lower():match("dawn%s+(%S+)")
            local ok, why = R.EchoesDawn.PreviewLayout(tonumber(n))
            R.Print("Echoes Dawnweaver layout preview (mock gems): %s", ok and (n and (tonumber(n) and (n .. " lit") or "off") or "off") or tostring(why))
        elseif a == "messenger" and R.EchoesMessenger then R.EchoesMessenger.PrintDiagnostics()
        elseif a == "native" and R.EchoesNative then R.EchoesNative.PrintDiagnostics()
        elseif a == "slots" and R.EchoesSlots then R.EchoesSlots.PrintDiagnostics((arg or ""):lower():find("log") ~= nil)
        elseif a == "preview" and R.EchoesNative then R.Print("Echoes native layout preview (mock values): %s", R.EchoesNative.Preview() and "on" or "off")
        elseif a == "sim" and R.EchoesDawn then R.EchoesDawn.TogglePreview()
        elseif R.EchoesTracker then R.Print("usage: /tui eof probe | native | slots [log] | messenger | dawn [0-5] | preview | sim")
        else Unavailable("Echoes of Faith") end
    end },
    -- Kept for checking the Food and Drink buttons' item rules against the game; also /tui diagnostics probe.
    { name = "probe", usage = "probe", desc = "list what the game says about consumables in your bags", hidden = true, fn = function()
        if R.FoodDrinkProbe then R.FoodDrinkProbe.Run() else Unavailable("Probe") end
    end },
    -- Kept for checking the Cozy Sleeping Bag progress bar's signals against the game (docs/camping-bar.md).
    { name = "camp", usage = "camp probe [watch|show|stop]", desc = "what the game says about resting in the Cozy Sleeping Bag; watch records a few minutes", hidden = true, fn = function(arg)
        if R.CampingRest and (arg or ""):lower():match("^%s*probe") then R.CampingRest.Probe((arg or ""):lower():match("^%s*probe%s*(.*)$"))
        elseif R.CampingRest then R.Print("usage: /tui camp probe [watch|show|stop]")
        else Unavailable("Camping bar") end
    end },
    -- The old temporary friend diagnostics now live in /tui diagnostics.
    { name = "frienddiag", usage = "frienddiag", desc = "now /tui diagnostics", hidden = true, fn = function(arg)
        if R.DiagWindow then R.DiagWindow.LegacyFriendDiag(arg) else Unavailable("Troubleshooting") end
    end },
    { name = "troubleshoot", alias = "diagnostics", hidden = true },
    { name = "performance", alias = "perf", hidden = true },
    { name = "profiler", alias = "perf", hidden = true },
    { name = "profile", usage = "profile diagnose", desc = "read-only profile diagnosis and previewed recovery", fn = function(arg)
        if R.Profiles and R.Profiles.Command then R.Profiles.Command(arg) else Unavailable("Profiles") end
    end },
    { name = "settings", alias = "options", hidden = true },
    { name = "config", alias = "options", hidden = true },
    { name = "journal", alias = "chronicle", hidden = true },
    { name = "fishing", alias = "fish", hidden = true },
    { name = "notes", alias = "chronicle", hidden = true },
    { name = "?", alias = "help", hidden = true },
}

local function FindCommand(word)
    for _, c in ipairs(COMMANDS) do
        if c.name == word then return c.alias and FindCommand(c.alias) or c end
    end
    -- unique prefix of a command name, e.g. "res" for "restore"
    local hit, n = nil, 0
    for _, c in ipairs(COMMANDS) do
        if not c.alias and c.name:sub(1, #word) == word then hit, n = c, n + 1 end
    end
    if n == 1 then return hit end
    return nil, n
end

function R.RunCommand(msg)
    local word, arg = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    word = word:lower()
    if word == "" then ShowHelp() return end
    -- The exact development entry exists only when the excluded Test Lab companion is installed.
    if word=="dev" and (arg:lower():match("^capture%s+") or arg:lower()=="hover" or arg:lower()=="hover stop") and R.DesignTheme then
        R.DesignTheme.RunLabCommand("modern "..arg:lower()); return
    end
    if word == "dev" and arg:lower() == "design" and R.DesignTheme and R.DesignTheme.OpenStudio() then return end
    if word == "dev" and R.OpenDeveloperLab(arg) then return end
    local cmd, ambiguous = FindCommand(word)
    if cmd then cmd.fn(arg) return end
    if ambiguous and ambiguous > 1 then
        R.Print("'%s' could mean more than one command. Type /tui help.", word)
    else
        R.Print("unknown command '%s'. Type /tui help.", word)
    end
end

SLASH_TWICHUI1 = "/twichui"
SLASH_TWICHUI2 = "/tui"
SlashCmdList.TWICHUI = R.RunCommand

function TwichUI_OnCompartmentEnter(_, button)
    GameTooltip:SetOwner(button or UIParent, "ANCHOR_LEFT")
    GameTooltip:SetText("TwichUI", 1, 1, 1)
    GameTooltip:AddLine("Left-click: share and back up your setup", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("Right-click: settings", 0.8, 0.8, 0.8)
    GameTooltip:Show()
end
function TwichUI_OnCompartmentLeave() GameTooltip:Hide() end

function R.ShareCommand(msg)
    if not R:Enabled("setupSharing") then
        R.Print("Configuration Sharing is turned off. Turn it on in /tui options.")
        return
    end
    if (msg or ""):lower():find("status") and R.Share then
        R.Share:Status()
        return
    end
    if (msg or ""):lower():find("test") and R.Share then
        local ok, why = R.Share:SendToSelf()
        if not ok then R.Print(why) end
        return
    end
    if R.Window then R.Window:Toggle() end
end

-- The Developer Lab is a development addon of its own that releases never carry (docs/developer-lab.md). It is loaded
-- only by asking for it, so without it, and until then, this costs nothing. False when it is not installed.
function R.OpenDeveloperLab(arg)
    local name = "TwichUI_DeveloperLab"
    if not (C_AddOns and C_AddOns.DoesAddOnExist and C_AddOns.DoesAddOnExist(name)) then return false end
    if not (R.DevLab and R.DevLab.Command) then
        if InCombatLockdown and InCombatLockdown() then R.Print("Open the Developer Lab outside combat.") return true end
        local ok, loaded, reason = pcall(C_AddOns.LoadAddOn, name)
        if not ok or not loaded or not (R.DevLab and R.DevLab.Command) then
            R.Print("The Developer Lab could not load (%s).", tostring(ok and reason or loaded))
            return true
        end
    end
    R.DevLab.Command(arg)
    return true
end

-- Register the development command while its optional companion is still
-- unloaded. Loading Test Lab replaces this forwarder with the real dispatcher.
if C_AddOns and C_AddOns.DoesAddOnExist and C_AddOns.DoesAddOnExist("TwichUI_TestLab") then
    SLASH_TWICHUILAB1="/tuilab"
    SlashCmdList.TWICHUILAB=function(arg)
        if (arg or "")=="" and R.OpenDeveloperLab("") then return end
        if R.DesignTheme and R.DesignTheme.RunLabCommand then R.DesignTheme.RunLabCommand(arg) end
    end
end
