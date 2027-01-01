-- Adventure Center: switch, events and entry points. Everything listens only while the "adventureCenter" switch is on;
-- turning it off removes every listener and timer this feature owns, hides its frames, and leaves the Group Finder
-- exactly as it is without it (its own window, filters and native interactions). Records stay.
local R = TwichUI
local A = R.Adventure
local Store, Runs, Items, Loot, Readiness, Recommend = A.Store, A.Runs, A.Items, A.Loot, A.Readiness, A.Recommend
local Plain = A.Ids.Plain

A.active = false
local handlers = {}
local timers = {}

function A.Enabled() return R:Enabled("adventureCenter") end

-- One coalesced redraw for any change; frames that are hidden do nothing.
local dirty, queued = {}, false
function A.Changed(what)
    dirty[what or "any"] = true
    if queued or not (C_Timer and C_Timer.After) then return end
    queued = true
    C_Timer.After(0.1, function()
        queued = false
        local d = dirty
        dirty = {}
        if not A.active then return end
        if A.Tracker and A.Tracker.Update then R.Perf.Call("adventure.tracker", A.Tracker.Update, d) end
        if A.Window and A.Window.IsShown and A.Window.IsShown() then R.Perf.Call("adventure.render", A.Window.Render, d) end
        if A.Broker and A.Broker.Update then A.Broker.Update() end
    end)
end

local function Debounce(id, delay, fn)
    if timers[id] then timers[id]:Cancel() end
    timers[id] = C_Timer.NewTimer(delay, function() timers[id] = nil; if A.active then fn() end end)
end

-- Interaction types whose money changes are never loot (Enum.PlayerInteractionType; Blizzard_MoneyReceipt does the same).
local BLOCK = { [1] = "trade", [5] = "merchant", [8] = "bank", [17] = "mail", [21] = "auction", [67] = "bank" }
local BANKER = { [8] = true, [67] = true }

local resetPattern
local function ResetPattern()
    if resetPattern == nil then resetPattern = Runs.Pattern(rawget(_G, "INSTANCE_RESET_SUCCESS")) or false end
    return resetPattern or nil
end

local function Handlers()
    local function PortraitChanged()
        A.portraitRevision = (A.portraitRevision or 0) + 1
        A.Changed("portrait")
    end
    handlers.UNIT_PORTRAIT_UPDATE = function(unit)
        if Plain(unit) == "player" then PortraitChanged() end
    end
    handlers.UNIT_MODEL_CHANGED = handlers.UNIT_PORTRAIT_UPDATE
    handlers.PLAYER_ENTERING_WORLD = function(_, reload)
        PortraitChanged()
        Runs.MoneyBaseline(); Runs.XPBaseline()
        Recommend.Invalidate()
        Runs.Check(Plain(reload) == true)
        if RequestRaidInfo then pcall(RequestRaidInfo) end
        A.Changed("context")
    end
    handlers.ZONE_CHANGED_NEW_AREA = function() Debounce("zone", 0.5, function() Runs.Check(false); A.Changed("context") end) end
    handlers.BOSS_KILL = function(id, name) Runs.Kill(Plain(id), Plain(name), "bosskill") end
    handlers.ENCOUNTER_START = function(id, name) Runs.EncounterStart(id, name) end
    handlers.ENCOUNTER_END = function(...) Runs.EncounterEnd(...) end
    handlers.ENCOUNTER_LOOT_RECEIVED = function(...) Runs.EncounterLoot(...) end
    handlers.CHAT_MSG_LOOT = function(text) Runs.LootLine(text) end
    handlers.CHAT_MSG_MONEY = function() Runs.LootMoneyLine() end
    handlers.PLAYER_MONEY = function() Runs.MoneyChanged() end
    handlers.LOOT_OPENED = function() Runs.LootWindow(true) end
    handlers.LOOT_CLOSED = function() C_Timer.After(0.5, function() Runs.LootWindow(false) end) end
    handlers.PLAYER_INTERACTION_MANAGER_FRAME_SHOW = function(kind)
        kind = Plain(kind)
        if BLOCK[kind] then Runs.SetBlocked(BLOCK[kind], true) end
        if BANKER[kind] then Readiness.BankOpened() end
    end
    handlers.PLAYER_INTERACTION_MANAGER_FRAME_HIDE = function(kind)
        kind = Plain(kind)
        if BLOCK[kind] then Runs.SetBlocked(BLOCK[kind], false) end
        if BANKER[kind] then Readiness.BankClosed() end
    end
    handlers.BANKFRAME_OPENED = function() Runs.SetBlocked("bank", true); Readiness.BankOpened() end
    handlers.BANKFRAME_CLOSED = function() Runs.SetBlocked("bank", false); Readiness.BankClosed() end
    handlers.TRADE_SHOW = function() Runs.SetBlocked("trade", true) end
    handlers.TRADE_CLOSED = function() Runs.SetBlocked("trade", false) end
    handlers.PLAYER_DEAD = function() Runs.PlayerDied() end
    handlers.PLAYER_ALIVE = function() Runs.Revived() end
    handlers.PLAYER_UNGHOST = handlers.PLAYER_ALIVE
    handlers.PLAYER_REGEN_DISABLED = function() Runs.CombatStarted() end
    handlers.GROUP_ROSTER_UPDATE = function() Debounce("roster", 1, function() Runs.UpdateParty(); A.Changed("party") end) end
    handlers.QUEST_LOG_UPDATE = function()
        Debounce("quests", 1, function() Recommend.Invalidate("quests"); Runs.QuestsChanged(); A.Changed("quests") end)
    end
    local function QuestOffersChanged()
        if A.Window and A.Window.IsShown() and A.Window.page == "journal" and A.Journal and A.Journal.tab == "quests" then
            A.Changed("questOffers")
        end
    end
    handlers.QUEST_POI_UPDATE = QuestOffersChanged
    handlers.GOSSIP_SHOW = QuestOffersChanged
    handlers.GOSSIP_CLOSED = QuestOffersChanged
    handlers.QUEST_TURNED_IN = function(id) Recommend.Invalidate("quests"); Runs.QuestTurnedIn(Plain(id)); A.Changed("quests") end
    handlers.UPDATE_FACTION = function() Debounce("faction", 1, function() Recommend.Invalidate("reputation"); A.Changed("reputation") end) end
    handlers.UPDATE_INSTANCE_INFO = function() Runs.ReadLockouts(); A.Changed("lockouts") end
    handlers.PLAYER_XP_UPDATE = function()
        Runs.XPChanged()
        if A.Window and A.Window.IsShown() and (A.Window.page == "progression" or A.Window.page == "overview") then A.Changed("xp") end
    end
    handlers.PLAYER_LEVEL_UP = function() A.Changed("context") end
    handlers.CHAT_MSG_SYSTEM = function(text)
        text = Plain(text)    -- secret during chat lockdown: then the reset is simply not seen here
        local p = type(text) == "string" and ResetPattern()
        local name = p and text:match(p)
        if name then Runs.OnReset(name) end
    end
    handlers.GET_ITEM_INFO_RECEIVED = function(id, ok) Items.Received(id, Plain(ok)) end
    handlers.BAG_UPDATE_DELAYED = function() Debounce("bags", 0.3, Readiness.BagsChanged) end
    handlers.UPDATE_INVENTORY_DURABILITY = function() A.Changed("readiness") end
end

function A.Start()
    if A.active then return end
    A.active = true
    Store.Load()
    if not next(handlers) then Handlers() end
    for event, fn in pairs(handlers) do R:On(event, fn) end
    Items.OnReady("loot", function() Loot.version = Loot.version + 1; A.Changed("items") end)
    if R.Life and R.Life.loggedIn then
        Runs.MoneyBaseline(); Runs.XPBaseline(); Runs.Check(true)
        if RequestRaidInfo then pcall(RequestRaidInfo) end
    end
    if A.Broker then A.Broker.Refresh() end
    A.Changed("start")
end

function A.Stop()
    if not A.active then return end
    A.active = false
    for event, fn in pairs(handlers) do R:Off(event, fn) end
    for id, t in pairs(timers) do t:Cancel(); timers[id] = nil end
    Items.OnReady("loot", nil)
    if A.Tracker and A.Tracker.Hide then A.Tracker.Hide() end
    if A.Window and A.Window.Hide then A.Window.Hide() end
    if A.Broker and A.Broker.Update then A.Broker.Update() end
end

function A.Refresh()
    if A.Enabled() then A.Start() else A.Stop() end
end

function A.ListenerCount()
    local n = 0
    if A.active then for _ in pairs(handlers) do n = n + 1 end end
    return n
end

-- The one entry point for the window: page is one of Window.ORDER ("overview", "groupFinder", "journal", "loot",
-- "readiness", "players", "history", "progression", "reputation").
function A.Open(page, arg)
    if not A.Enabled() then
        if page == "groupFinder" and R.GroupFinder then return R.GroupFinder.Open() end
        R.Print("Adventure Center is turned off. Turn it on in /tui options (Adventure Center).")
        return false
    end
    if not A.Window then return false end
    return A.Window.Open(page, arg)
end
function A.Toggle(page)
    if A.Window and A.Window.IsShown() and (not page or A.Window.page == page) then A.Window.Hide() return end
    return A.Open(page)
end

-- Rating lines on unit tooltips for people in your Player Journal (opt-in; your own private notes, shown only to you).
local tooltipHooked = false
local function HookTooltip()
    if tooltipHooked or not (TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType) then return end
    tooltipHooked = true
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tip)
        if not A.active or not Store.Get("ratingTooltips") or not tip or not tip.GetUnit then return end
        local _, unit = tip:GetUnit()
        unit = Plain(unit)
        if type(unit) ~= "string" or not (UnitIsPlayer and Plain(UnitIsPlayer(unit))) then return end
        local who = A.Ids.Unit(unit)
        if not who then return end
        local found = A.Players.Lookup(who.key, who.guid)
        if found and found.record and (found.rating or found.runs > 0) then
            local stars = found.rating and (string.rep("*", found.rating) .. " (" .. found.rating .. "/5)") or "not rated"
            tip:AddLine("Your journal: " .. stars .. " · " .. found.runs .. (found.runs == 1 and " run" or " runs") .. " together", .79, .64, .29)
        end
    end)
end

R:OnInit(function()
    Store.Load()
    HookTooltip()
    A.Refresh()
end)
R:On("PLAYER_LOGIN", function() if A.Broker then A.Broker.Refresh() end end)

R.Perf.Gauge("adventure.listeners", { label = "Adventure Center listeners", unit = "count", kind = "listeners", read = function() return A.ListenerCount() end })
R.Perf.Gauge("adventure.items", { label = "Adventure Center item cache", unit = "count", kind = "cache", read = function() return Items.CacheSize() end })
R.Perf.Gauge("adventure.runs", { label = "Adventure Center saved runs", unit = "count", kind = "cache",
    read = function() return Store.db and #Store.db.runs or 0 end })
