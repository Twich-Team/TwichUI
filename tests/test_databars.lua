local path = arg[0]:match("^(.*)[/\\]") or "."
local ROOT = path .. "/../!!!TwichUI/databars/"
local now, inWorld = 100, true
local timers, events, faults = {}, {}, {}
local hidden = setmetatable({}, {
    __index = function() error("restricted table indexed") end,
    __lt = function() error("restricted value compared") end,
})
function issecretvalue(value) return rawequal(value, hidden) end
function GetTime() return now end
local wakeups = 0
C_Timer = {}
function C_Timer.NewTimer(delay, callback)
    local timer = { at = now + delay, callback = callback }
    function timer:Cancel() timers[self] = nil end
    timers[timer] = true
    return timer
end

local function Advance(seconds)
    local finish = now + seconds
    while true do
        local nextTimer
        for timer in pairs(timers) do
            assert(not nextTimer, "more than one databar timer")
            if timer.at <= finish then nextTimer = timer end
        end
        if not nextTimer then break end
        timers[nextTimer] = nil
        now = nextTimer.at
        wakeups = wakeups + 1
        nextTimer.callback()
    end
    now = finish
end

TwichUI = {
    Life = { InWorld = function() return inWorld end }, Perf = {},
    Fault = function(source, err) faults[#faults + 1] = { source, err } end,
}
function TwichUI:On(event, callback)
    assert(not events[event], "duplicate event registration for " .. event)
    events[event] = callback
end
function TwichUI:Off(event, callback)
    assert(events[event] == callback, "unregistered wrong callback for " .. event)
    events[event] = nil
end
local function Event(event, ...)
    assert(events[event], "missing event " .. event)(...)
end
local function Inactive()
    assert(not next(timers), "live timer after teardown")
    assert(not next(events), "live event after teardown")
end

local currencyReads, currencies = {}, {}
currencies[12] = { name = "Marks", quantity = 0, maxQuantity = 50, totalEarned = 8, useTotalEarnedForMaxQty = true }
currencies[24] = { name = "Tokens", quantity = 67, maxQuantity = 0, useTotalEarnedForMaxQty = false }
C_CurrencyInfo = { GetCurrencyInfo = function(id)
    currencyReads[id] = (currencyReads[id] or 0) + 1
    return currencies[id]
end }
local itemReads, itemRequests = 0, 0
local itemName = nil
C_Item = {
    DoesItemExistByID = function(id) return id == 345 end,
    GetItemNameByID = function() return itemName end,
    RequestLoadItemDataByID = function(id) assert(id == 345); itemRequests = itemRequests + 1 end,
    GetItemIconByID = function() return 77 end,
    GetItemCount = function(id, bank, uses, reagentBank, accountBank)
        assert(id == 345 and bank == false and uses == false and reagentBank == false and accountBank == false)
        itemReads = itemReads + 1
        return 0
    end,
}
local netReads, homeMS, worldMS = 0, 45, 0
function GetNetStats() netReads = netReads + 1; return 0, 0, homeMS, worldMS end
local money = 2483612
function GetMoney() return money end
local fps, fpsReads = 59.7, 0
function GetFramerate() fpsReads = fpsReads + 1; return fps end
local localClock, serverHour, serverMinute = { hour = 8, min = 55, sec = 58 }, 23, 59
function date(format) assert(format == "*t"); return localClock end
function GetGameTime() return serverHour, serverMinute end
local zoneReads = 0
function GetZoneText() zoneReads = zoneReads + 1; return "Durotar" end
function GetSubZoneText() return "" end
local mapReads, mapRestricted = 0, false
Enum = { AddOnRestrictionType = { Map = 4, Combat = 0 }, AddOnRestrictionState = { Inactive = 0, Activating = 1 },
    BagIndex = { Backpack = 0, Bag_4 = 4, ReagentBag = 5 } }
C_RestrictedActions = { IsAddOnRestrictionActive = function(kind) assert(kind == 4); return mapRestricted end }
C_Map = {
    GetBestMapForUnit = function() mapReads = mapReads + 1; return 42 end,
    GetPlayerMapPosition = function() return { GetXY = function() return 0, 0.389 end } end,
}
local bagFree = 0
C_Container = {
    GetContainerNumSlots = function(bag)
        if bag == 0 then return 16 elseif bag == 5 then return 8 end
        return 0
    end,
    GetContainerNumFreeSlots = function(bag)
        if bag == 0 then return bagFree, 0 end
        assert(bag == 5)
        return 3, 0x80000
    end,
}
local equipped = {}
function GetInventoryItemDurability(slot)
    local row = equipped[slot]
    if row then return row[1], row[2] end
end

for _, file in ipairs({ "Registry", "Snapshots", "Native", "Progress", "Extras", "Artwork", "Adaptive", "Interactions", "Config", "Layout", "Presets" }) do
    dofile(ROOT .. file .. ".lua")
end
local D = TwichUI.Databars

do
    local function Readout(provider, data, extra, expanded, compact)
        local spec = { instance = { provider = provider }, sample = { status = "ready", data = data },
            DetailSample = function(_, id) return extra and extra[id] end }
        return D.Readout(spec, true, compact, expanded)
    end
    local gold = Readout("money", { copper = 2483612 })
    assert(gold.primary == "248g 36s 12c" and gold.sections[1][1].value == "+12g 40s 00c")
    assert(gold.primaryCoins == 2483612 and gold.sections[1][1].coins == 124000 and gold.sections[1][1].delta)
    assert(gold.coinStyle == "forged" and Readout("money", { copper = 2483612 }, nil, true).coinStyle == "forged")
    local compactGold = Readout("money", { copper = 2483612 }, nil, false, true)
    assert(compactGold.coinStyle == "forged" and compactGold.primaryCoins == 2483612 and not compactGold.sections)
    assert(gold.sections[1][1].tone == "success" and gold.sections[1][3].label == "Expenses")
    local slots = { { slot = 1, percent = 82, icon = 77 }, { slot = 5, percent = 8 }, { slot = 8, percent = 28 },
        { slot = 9, percent = 64 }, { slot = 18, percent = 90 } }
    local condition = { lowest = 8, amount = 272, total = 500, slots = slots }
    local glance = Readout("durability", condition)
    local all = Readout("durability", condition, nil, true)
    assert(glance.sections[1][1].progress == 8 and glance.sections[1][1].tone == "error")
    assert(glance.sections[1][2].tone == "warning" and glance.sections[1][5].label == "1 more equipped")
    assert(all.sections[1][1].progress == 82 and all.sections[1][1].icon == 77 and #all.sections[1] == #slots)
    assert(all.primary == "8%" and all.primaryUnit == "lowest" and all.sections[1][5].label == "Ranged")
    local performance = Readout("fps", { amount = 60 }, {
        fps = { status = "ready", data = { amount = 60 } },
        world_latency = { status = "ready", data = { home = 0, worldRestricted = true } },
        server_clock = { status = "ready", data = { hour = 7, minute = 12 } },
    })
    assert(not performance.primary and performance.sections[1][1].value == "60 fps" and performance.sections[1][2].value == "0 ms")
    assert(performance.sections[1][3].value == "Restricted" and performance.sections[1][3].tone == nil)
    assert(D.MemoryText(50687.5) == "49.50 MiB" and D.MemoryText(31374.8) == "30.64 MiB")
    assert(D.MemoryText(1023) == "1023.0 KiB" and D.MemoryText(1024) == "1.00 MiB")
    assert(D.MemoryText(1048576) == "1.00 GiB")
    assert(performance.sections[2].title == "Addon Lua memory" and performance.sections[2][1].value == "Unavailable")
    local clock = Readout("server_clock", { hour = 7, minute = 12 }, {
        server_clock = { status = "ready", data = { hour = 7, minute = 12 } },
    })
    assert(clock.title == "Clock" and #clock.sections == 1 and clock.sections[1][2].value == "7:12 AM")
    local quick = { provider = "micro_menu" }
    assert(D.ResolveClick(quick, "LeftButton") == "menu" and D.CheckedAction(quick, "layout") == "layout")
    assert(#D.ReadoutCommands(quick) == 3 and D.CheckedAction(quick, "bags") == "bags")
    local inventory = Readout("bags", { free = 2, amount = 14, total = 16 })
    assert(inventory.primary == "14 / 16" and inventory.sections[1][2].tone == "warning")
    local xp = Readout("xp", { level = 24, amount = 6800, total = 10000, rested = 2000 })
    assert(xp.primary == "Level 24" and xp.sections[1][1].progress == 68)
    assert(xp.sections[1][4].label == "Rested experience" and xp.sections[1][4].value == "2000")
    local faction = "Durotar Supply and Logistics"
    local reputation = Readout("watched_reputation", { name = faction, rank = "Honored", amount = 900, total = 12000 })
    assert(reputation.title == faction and reputation.summary == "Honored")
    assert(reputation.sections[1][1].label == "Standing progress" and reputation.sections[1][1].compactProgress)
    assert(D.Attention({ provider = "bags", attention = { critical = 2, warning = 6 } }, { free = 2 }) == "critical")
    local durability = { provider = "durability" }
    local worn = { lowest = 40, amount = 82, total = 200 }
    assert(D.InstrumentTextColor(durability, worn, "ready") == "error")
    durability.format = "weighted"
    assert(D.InstrumentTextColor(durability, worn, "ready") == "bodyText")
    worn.amount = 80
    assert(D.InstrumentTextColor(durability, worn, "ready", "warning") == "error")
    assert(D.InstrumentTextColor(durability, nil, "unavailable") == "supportText")
end
do
    local layout = D.Config.Normalize({ bars = { { instances = {
        { provider = "money", leftClick = "menu", rightClick = "gold" },
        { provider = "bags", leftClick = "gold", rightClick = "none" },
        { provider = "module_launcher", destination = "workshop" },
        { provider = "dungeon", format = "time" },
    } } } })
    local gold, bags, launcher, dungeon = unpack(layout.bars[1].instances)
    assert(D.ResolveClick(gold, "LeftButton") == "menu" and D.ResolveClick(gold, "RightButton") == "gold")
    assert(D.ResolveClick(bags, "LeftButton") == "bags" and D.ResolveClick(bags, "RightButton") == "none")
    assert(D.ResolveClick(launcher, "LeftButton") == "workshop" and D.ResolveClick(launcher, "RightButton") == "menu")
    local value, state = D.Present(dungeon)
    assert(value == "No active run" and state == "empty" and dungeon.format == "time")
    local implicit, selected = D.SourceKey(D.providers.hearthstone, { provider = "hearthstone" })
    assert(implicit == "hearthstone:6948" and selected == 6948)
    assert(D.SourceKey(D.providers.hearthstone, { provider = "hearthstone", itemID = 6948 }) == implicit)
    assert(D.SourceKey(D.providers.hearthstone, { provider = "hearthstone", itemID = 234 }) == "hearthstone:234")
end
do
    GetProfessions = function() return 1, nil, 4 end
    GetProfessionInfo = function(slot)
        if slot == 1 then return "Alchemy", 41, 43, 75, nil, nil, 171 end
        return "Fishing", 84, 20, 75, nil, nil, 356
    end
    local skills = D.Professions()
    assert(#skills == 2 and skills[2].id == 356)
    local snapshot = { status = "ready", data = { learned = skills } }
    local text, status, icon = D.Present({ provider = "profession", professionID = 356, professionName = "off" }, snapshot)
    assert(text == "20 / 75" and status == "ready" and icon == 84)
    assert(select(2, D.Present({ provider = "profession", professionID = 99 }, snapshot)) == "empty")
    local current, linked, seconds = true, false, 3670
    C_TradeSkillUI = {
        GetBaseProfessionInfo = function() return { professionID = 171 } end,
        IsTradeSkillLinked = function() return linked end,
        IsNPCCrafting = function() return false end, IsTradeSkillGuild = function() return false end,
        GetFilteredRecipeIDs = function() return { 11479, 555, 666 } end,
        GetRecipeInfo = function(id)
            if current and (id == 11479 or id == 555 or id == 666) then
                return { learned = id ~= 666, name = "Recipe " .. id }
            end
        end,
        GetRecipeCooldown = function(id) return id == 555 and 60 or seconds end,
    }
    local state = {}
    local function ReadSkill()
        local status, data = D.sources.professions.read(nil, state)
        assert(status == "ready")
        return data.learned[1]
    end
    local selected = { provider = "profession", professionID = 171, recipeID = 11479 }
    local skill = ReadSkill()
    assert(#skill.cooldowns == 2 and D.SelectedCooldown(selected, skill).value == "1h 01m")
    assert(D.FormatDuration(329580) == "3d 19h" and D.FormatDuration(86400) == "1d 0h")
    selected.professionCooldown = "off"
    assert(D.Present(selected, { status = "ready", data = { learned = { skill } } }) == "Alchemy · 43 / 75")
    selected.professionCooldown = nil
    local previousClock = GetServerTime
    GetServerTime = function() return 1798473600 end
    seconds = 329580
    local long = D.SelectedCooldown(selected, ReadSkill())
    assert(long.status == "Cooling" and long.value == "3d 19h" and long.availableAt == 1798803180)
    GetServerTime, seconds = previousClock, 3670
    skill = ReadSkill()
    assert(D.Present(selected, { status = "ready", data = { learned = { skill } } }):find("Recipe 11479", 1, true))
    local forge = D.Config.Normalize({ bars = { { railMaterial = "obsidian", instances = {
        { provider = "adaptive_centerpiece", adaptiveTransition = "awakening2" },
    } } } })
    local restored = D.Config.Normalize(forge).bars[1]
    assert(restored.railMaterial == "obsidian" and restored.instances[1].adaptiveTransition == "awakening2")
    restored.railMaterial, restored.instances[1].adaptiveTransition = "living-ember", "awakening3"
    restored.style.topRim, restored.style.bottomRim = "off", "on"
    local ember = D.Config.Normalize({ bars = { restored } }).bars[1]
    assert(ember.railMaterial == "living-ember" and ember.instances[1].adaptiveTransition == "awakening3")
    assert(ember.style.topRim == "off" and ember.style.bottomRim == "on")
    ember.railMaterial, ember.instances[1].adaptiveTransition = "tempered", "tempered"
    local tempered = D.Config.Normalize({ bars = { ember } }).bars[1]
    assert(tempered.railMaterial == "tempered" and tempered.instances[1].adaptiveTransition == "tempered")
    assert(tempered.style.topRim == "off" and tempered.style.bottomRim == "on")
    assert(not D.CombatLens().bars[1].railMaterial)
    local unconfigured = { provider = "profession" }
    assert(D.LearnedProfession(unconfigured, { learned = { skill } }) == skill)
    assert(not D.LearnedProfession(unconfigured, snapshot.data))
    assert(D.ReadingArtwork(unconfigured, { learned = { skill } }) == "forged_profession_alchemy")
    local oldTime = now
    now, current = now + 4000, false
    local finished = ReadSkill()
    assert(D.SelectedCooldown(selected, finished).value == "Ready", "a countdown that ran out is ready")
    assert(D.ProfessionReady(selected, finished) and D.ProfessionReady({ provider = "profession" }, finished),
        "the indicator lights for the chosen recipe, or any cooldown when none is chosen")
    assert(not D.ProfessionReady({ provider = "profession", recipeReady = "off" }, finished))
    current, seconds, linked = true, 500, true
    assert(D.SelectedCooldown(selected, ReadSkill()).value == "Ready", "other player's recipes ignored")
    seconds, linked = nil, false
    assert(D.SelectedCooldown(selected, ReadSkill()).value == "Ready")

    local oldDB, oldGUID = TwichUIDB, UnitGUID
    local character, epoch = "Player-1-1", 1798473600
    local book, learned, cooldownAPI = true, true, C_TradeSkillUI.GetRecipeCooldown
    TwichUIDB = { ui = { databarPositions = {} } }
    UnitGUID = function(unit) assert(unit == "player"); return character end
    GetServerTime = function() return epoch end
    C_TradeSkillUI.GetBaseProfessionInfo = function() if book then return { professionID = 171 } end end
    C_TradeSkillUI.GetRecipeInfo = function(id)
        if id == 11479 then return { learned = learned, name = "Recipe " .. id } end
    end
    state, seconds = {}, 3670
    local captured = D.SelectedCooldown(selected, ReadSkill())
    assert(captured.availableAt == epoch + 3670)
    assert(TwichUIDB.professionCooldowns[character][171][11479].availableAt == captured.availableAt)

    book, seconds, now, epoch = false, 0, 4, epoch + 70
    character, state = "Player-1-2", {}
    assert(D.SelectedCooldown(selected, ReadSkill()).status == "Unknown", "another character's cooldown is isolated")
    character, state = "Player-1-1", {}
    local resumed = D.SelectedCooldown(selected, ReadSkill())
    assert(resumed.name == "Recipe 11479" and resumed.value == "1h 00m" and resumed.remaining == 3600)
    assert(resumed.availableAt == captured.availableAt and resumed.progress > 0, "saved expiry and progress survive a new session")
    learned, state = false, {}
    assert(D.SelectedCooldown(selected, ReadSkill()).status == "Cooling", "an unloaded book cannot disprove a saved observation")
    learned = true
    C_TradeSkillUI.GetRecipeCooldown = nil
    assert(D.SelectedCooldown(selected, ReadSkill()).status == "Cooling", "a missing API can still show a verified countdown")
    epoch = captured.availableAt
    local expired = D.SelectedCooldown(selected, ReadSkill())
    assert(expired.status == "Ready" and not expired.remaining and not expired.availableAt)
    state = {}
    assert(D.SelectedCooldown(selected, ReadSkill()).status == "Ready", "a finished cooldown stays ready next session")

    C_TradeSkillUI.GetRecipeCooldown, book, seconds = cooldownAPI, true, 120
    assert(D.SelectedCooldown(selected, ReadSkill()).remaining == 120)
    seconds = 0
    assert(D.SelectedCooldown(selected, ReadSkill()).status == "Ready")
    assert(not TwichUIDB.professionCooldowns[character][171][11479], "confirmed readiness clears a saved cooldown")
    seconds = 120
    assert(D.SelectedCooldown(selected, ReadSkill()).remaining == 120)
    learned, state = false, {}
    assert(D.SelectedCooldown(selected, ReadSkill()).status == "Unknown")
    assert(not TwichUIDB.professionCooldowns[character][171][11479], "confirmed unlearning invalidates the saved cooldown")
    TwichUIDB, UnitGUID, GetServerTime = oldDB, oldGUID, previousClock
    C_TradeSkillUI.GetRecipeCooldown = nil
    assert(D.SelectedCooldown(selected, ReadSkill()).value == "Unavailable")
    C_TradeSkillUI, now = nil, oldTime
    GetProfessions, GetProfessionInfo = nil, nil

    local travel = { provider = "hearthstone" }
    local reading = { status = "ready", data = { name = "Hearthstone", destination = "Orgrimmar", remaining = 0, icon = 77 } }
    assert(D.Present(travel, reading) == "Orgrimmar" and D.ResolveClick(travel, "LeftButton", reading) == "hearth")
    reading.data.remaining = 83
    assert(D.Present(travel, reading) == "Orgrimmar · 1:23" and D.ResolveClick(travel, "LeftButton", reading) == "details")
    RegisterStateDriver, UnregisterStateDriver = function() end, function() end
    C_Item.IsEquippableItem = function(item) assert(item == "item:345"); return false end
    local item = { provider = "item_quantity", itemID = 345, rightClick = "use_item" }
    local cell = { instance = item, sample = { status = "ready", data = { amount = 1 } } }
    assert(D.ResolveClick(item, "RightButton") == "use_item" and D.SecureItem(cell) == 345)
    C_Item.IsEquippableItem = function() return hidden end
    assert(D.SecureItem(cell) == nil)
    C_Item.IsEquippableItem = function() return true end
    assert(D.SecureItem(cell) == nil)
    RegisterStateDriver, UnregisterStateDriver, C_Item.IsEquippableItem = nil, nil, nil

    local broker = { provider = "external_broker", brokerName = "fixture" }
    local original, clicked = D.BrokerObject
    D.BrokerObject = function() return { OnClick = function(_, button) clicked = button end } end
    local right = D.ResolveClick(broker, "RightButton")
    assert(right == "broker" and D.ResolveClick(broker, "LeftButton") == "broker")
    D.ActionInfo(right).run({ instance = broker, frame = {} }, "RightButton")
    assert(clicked == "RightButton")
    D.BrokerObject = original

    local rawStyle = { backgroundTint = { .3, .4, .5 }, backgroundOpacity = 0, topRim = "off", bottomRim = "on", opacity = 75 }
    local layout = D.Config.Normalize({ bars = { { style = rawStyle, instances = {
        { provider = "micro_menu", menuEntries = { { id = "map", group = 1, hidden = true }, { id = "settings", group = 1 },
            { id = "unlock", group = 1 }, { id = "map", group = 2 }, { id = "invalid" } } },
    } } } })
    local bar = D.Config.Normalize(layout).bars[1]
    local style = D.Config.Style({}, bar.style)
    assert(style.backgroundTint[2] == .4 and style.backgroundOpacity == 0 and style.opacity == .75)
    assert(style.topRim == "off" and style.bottomRim == "on")
    local menu = D.ReadoutCommands(bar.instances[1])
    assert(menu[1][1][1] == "settings" and menu[1][2][1] == "unlock")
    for _, group in ipairs(menu) do for _, row in ipairs(group) do assert(row[1] ~= "map") end end

    local adaptive = { provider = "adaptive_centerpiece" }
    assert(D.ResolveClick(adaptive, "RightButton") == "quick_access")
    adaptive.rightClick = "map"
    assert(D.ResolveClick(adaptive, "RightButton") == "map")
    assert(D.MenuOwner(bar, adaptive) == bar.instances[1])
    local custom = D.Config.Normalize({ bars = { { instances = { adaptive,
        { provider = "mail", style = { icon = 112 }, mailPresentIcon = 123 },
        { provider = "profession", professionID = 197, recipeID = 18560, recipeName = "off" } },
        menuEntries = { { id = "invisible", group = 2 }, { id = "sharing", group = 3 }, { id = "map", group = 1 } } } } })
    local owner = D.Config.Normalize(custom).bars[1]
    assert(D.MenuOwner(owner, owner.instances[1]) == owner)
    local entries, sharing = D.MicroEntries(owner), 0
    for _, entry in ipairs(entries) do
        assert(entry.id ~= "invisible")
        if entry.id == "sharing" then sharing = sharing + 1 end
    end
    assert(sharing == 1 and entries[1].group == 2 and not entries[2].hidden)
    local mail, profession = owner.instances[2], owner.instances[3]
    assert(mail.style.icon == 112 and D.ReadingArtwork(mail, { pending = true }) == 123)
    assert(D.ReadingArtwork({provider="mail"}, {pending=false}) == "forged_mail_absent")
    assert(D.ReadingArtwork({provider="mail"}, {pending=true}) == "forged_mail_present")
    assert(profession.professionID == 197 and profession.recipeID == 18560 and profession.recipeName == "off")
    local privacy = "sharing"
    TwichUI.GuildLoc = { State = function() return privacy end }
    TwichUI.SettingsBrokerMenu = { ReadoutAction = function(id)
        return function() privacy = id end, privacy ~= "off", nil, privacy == "off" and "Off" or nil
    end }
    local toggle = D.ActionInfo("sharing")
    assert(toggle.state() == "Sharing" and privacy == "sharing")
    toggle.run()
    assert(privacy == "invisible" and toggle.state() == "Invisible")
    toggle.run()
    assert(privacy == "sharing")
    privacy = "off"
    assert(not toggle.available() and toggle.state() == "Off")
    TwichUI.GuildLoc, TwichUI.SettingsBrokerMenu = nil, nil
    local curated = D.ReadoutCommands({ provider = "micro_menu" })
    assert(#curated[1] == 3 and #curated[2] == 5 and #curated[3] == 4)
    assert(curated[1][3][1] == "friends" and curated[3][4][1] == "reload_ui")
    local menuOwner = D.MenuOwner(owner, owner.instances[1])
    local centerpieceMenu = D.ReadoutCommands({ provider = "micro_menu", menuEntries = menuOwner.menuEntries })
    local foundPins
    for _, entry in ipairs(centerpieceMenu[2]) do if entry[1] == "map_pins" then foundPins = entry end end
    assert(foundPins and foundPins[3] == "Map Pins", "existing centerpiece menus gain Map Pins")

    local currency = { provider = "currency", currencyNearCap = 75 }
    assert(D.Attention(currency, { cap = 80, capAmount = 60 }) == "warning")
    assert(D.Attention(currency, { cap = 80, capAmount = 80 }) == "critical")
    assert(D.Attention(currency, { cap = 80 }) == nil and D.Attention(currency, { amount = 100 }) == nil)
    local rep = { provider = "watched_reputation", reputationName = "off", reputationRank = "off", reputationAmount = "on" }
    assert(D.Present(rep, { status = "ready", data = { name = "Faction", rank = "Neutral", amount = 5, total = 10 } }) == "5 / 10 · 50%")

    local updates = 0
    function UpdateAddOnMemoryUsage() updates = updates + 1 end
    C_AddOns = { GetNumAddOns = function() return 3 end,
        GetAddOnInfo = function(index) return ({ "Other", "TwichUI_Test", "Unloaded" })[index] end,
        IsAddOnLoaded = function(name) return name ~= "Unloaded" end }
    function GetAddOnMemoryUsage(name) return name == "Other" and 2100 or 600 end
    local memory = D.MemoryUsage(true)
    assert(memory.rows[1].name == "Other" and memory.total == 2700 and memory.twich == 600)
    assert(D.MemoryUsage() == memory and updates == 1)
    UpdateAddOnMemoryUsage, C_AddOns, GetAddOnMemoryUsage = nil, nil, nil

    local function Junk(slot, cost, count)
        return { slot = slot, bag = 0, id = slot, link = "item:" .. slot, count = count, quest = false, inSet = false,
            locked = false, bound = false, conjured = false,
            facts = { sellPrice = cost, classID = 15, subclassID = 0, bindType = 0, quality = 0 } }
    end
    local junk, cheaper, quest, unknown = Junk(1, 5, 10), Junk(2, 10, 2), Junk(3, 1, 1), Junk(4, nil, 1)
    quest.quest = true
    local cursor, picked
    GetCursorInfo = function() return cursor end
    C_Container.GetContainerItemQuestInfo = function() return { isQuestItem = false } end
    C_Container.PickupContainerItem = function(_, slot) picked, cursor = slot, "item" end
    TwichUI.MagicInventory = { ReadBags = function() return { stacks = { junk, cheaper, quest, unknown } } end,
        ReadSlot = function() return cheaper end }
    local proposal, price = D.BagCandidate()
    assert(proposal == cheaper and price == 20 and not picked)
    cursor = "spell"; assert(not D.PickupBagCandidate(proposal) and not picked)
    cursor = nil; assert(D.PickupBagCandidate(proposal) and picked == 2)
    local oldCount = proposal.count
    cheaper = Junk(2, 10, oldCount + 1)
    cursor = nil; assert(not D.PickupBagCandidate(proposal))
    TwichUI.MagicInventory, GetCursorInfo, C_Container.PickupContainerItem, C_Container.GetContainerItemQuestInfo = nil, nil, nil, nil
end
do
    local base = D.CombatLens()
    local original = base.bars[1]
    local copy = D.Config.CopyBar(base, original)
    assert(copy.id ~= original.id and copy.instances[1].id ~= original.instances[1].id)
    local restored = D.Config.CopyBar(base, original, original.id)
    assert(restored.id == original.id and restored.instances[1].id == original.instances[1].id)
    assert(#D.Presets == 4)
    for _, preset in ipairs(D.Presets) do
        local bar = D.PresetBar(preset)
        assert(bar and #bar.instances > 0)
    end
    local config = D.Config.Normalize({ bars = { { presence = { mode = "rule", opacity = 12, rule = {
        match = "any", conditions = { { state = "dungeon", negate = true }, { state = "moving" }, hidden },
    } }, instances = { { provider = "mail", presence = { mode = "relevant", opacity = 0 } } } } } })
    local bar = config.bars[1]
    assert(bar.presence.rule.match == "any" and #bar.presence.rule.conditions == 1)
    assert(bar.presence.rule.conditions[1].negate == true and bar.instances[1].presence.opacity == 0)
    local scoped = D.Config.Normalize({ bars = { {
        groupPresence = { right = { mode = "never", restOpacity = 30, combatOpacity = 60, hoverOpacity = 90 } },
        instances = { { provider = "bags", group = "right" },
            { provider = "durability", group = "right", presence = { mode = "never", restOpacity = 0 } } },
    } } }).bars[1]
    local inherited = D.InstrumentPresence(scoped, scoped.instances[1])
    assert(D.ContextAlpha(inherited, { facts = { resting = true } }) == .3)
    assert(D.ContextAlpha(inherited, { combat = true, facts = { resting = true } }) == .6)
    assert(D.ContextAlpha(inherited, { over = true, combat = true }) == .9)
    assert(D.ContextAlpha(D.InstrumentPresence(scoped, scoped.instances[2]), { facts = { resting = true } }) == 0)
end
do
    local old = C_Item
    local quantity, calls, duration = 1, 0, 12
    C_Item = {
        GetItemCount = function() return quantity end,
        GetItemNameByID = function() return "Hearthstone" end,
        GetItemIconByID = function() return 134414 end,
        GetItemCooldown = function(id)
            assert(id == 6948)
            calls = calls + 1
            return now, duration, true
        end,
    }
    local first, second
    local stopFirst = D.Subscribe({ provider = "hearthstone" }, function(sample) first = sample end)
    local stopSecond = D.Subscribe({ provider = "hearthstone", itemID = 6948 }, function(sample) second = sample end)
    Advance(0)
    assert(first == second and first.data.remaining == 12 and calls == 1)
    duration = 0
    Event("BAG_UPDATE_COOLDOWN")
    Advance(.05)
    assert(first == second and first.data.remaining == 0 and calls == 2)
    quantity = hidden
    Event("BAG_UPDATE_DELAYED")
    Advance(.05)
    assert(first.status == "restricted" and first.data == nil)
    quantity = 0
    Event("BAG_UPDATE_DELAYED")
    Advance(.05)
    assert(first.status == "empty")
    stopFirst()
    stopSecond()
    Inactive()
    C_Item = old
end
Inactive()

do
    local object, listeners = { text = "7 ready", label = "Trades", icon = 77 }, {}
    local library = {
        GetDataObjectByName = function(_, key) if key == "Trades" then return object end end,
        RegisterCallback = function(owner, event, callback) listeners[event] = { owner, callback } end,
        UnregisterAllCallbacks = function(owner)
            for event, registration in pairs(listeners) do
                if registration[1] == owner then listeners[event] = nil end
            end
        end,
    }
    LibStub = { GetLibrary = function(_, name) assert(name == "LibDataBroker-1.1"); return library end }
    local node = { provider = "external_broker", brokerName = "Trades" }
    local first, second
    local closeOne = D.Subscribe(node, function(sample) first = sample end)
    local closeTwo = D.Subscribe(node, function(sample) second = sample end)
    Advance(0)
    assert(first == second and first.data.text == "7 ready")
    local event = "LibDataBroker_AttributeChanged_Trades"
    object.text = "8 ready"
    listeners[event][2](event, "Trades", "text")
    Advance(.051)
    assert(first == second and first.data.text == "8 ready")
    closeOne()
    assert(listeners[event])
    closeTwo()
    assert(not next(listeners))
    LibStub = nil
    Inactive()
end

local function Follow(instance)
    local seen = {}
    local stop, cached = D.Subscribe(instance, function(snapshot) seen[#seen + 1] = snapshot end)
    return stop, seen, cached
end

do
    local changed, clicked, count = nil, nil, 2
    local broker, enabled = TwichUI.PinsBroker, TwichUI.Enabled
    TwichUI.Enabled = function(_, id) return id == "partyPins" end
    TwichUI.PinsBroker = {
        Snapshot = function() return { text = count .. " pins", icon = "mapPinsBroker", enabled = true,
            localCount = count, party = 0, kept = 0, removed = 0 } end,
        Watch = function(listener) changed = listener; return function() changed = nil end end,
        Click = function(frame, button) clicked = frame; assert(button == "LeftButton") end,
    }
    local pins = { provider = "map_pins" }
    local stop, seen = Follow(pins)
    Advance(0)
    local text, status, icon = D.Present(pins, seen[1])
    assert(text == "2 pins" and status == "ready" and icon == "mapPinsBroker")
    count = 3; changed(); Advance(1)
    assert(D.Present(pins, seen[2]) == "3 pins")
    local cell = { instance = pins, sample = seen[2], frame = {} }
    assert(D.Readout(cell).sections[1][1].value == "3")
    local action = D.ActionInfo(D.ResolveClick(pins, "LeftButton"))
    assert(action.available(cell)); action.run(cell)
    assert(clicked == cell.frame and D.ResolveClick(pins, "RightButton") == "map_pins_settings")
    stop(); assert(changed == nil)
    TwichUI.PinsBroker, TwichUI.Enabled = broker, enabled
    Inactive()
end

local marks = { provider = "currency", currencyID = 12, format = "compact" }
local otherMarks = { provider = "currency", currencyID = 12 }
local tokens = { provider = "currency", currencyID = 24 }
local stopMarks, marksSeen = Follow(marks)
local stopOther, otherSeen = Follow(otherMarks)
local stopTokens, tokensSeen = Follow(tokens)
Advance(0)
assert(currencyReads[12] == 1 and currencyReads[24] == 1)
assert(marksSeen[1] == otherSeen[1] and marksSeen[1] ~= tokensSeen[1])
assert(marksSeen[1].data.amount == 0 and marksSeen[1].data.cap == 50 and marksSeen[1].data.capAmount == 8)
assert(tokensSeen[1].data.capKnown and tokensSeen[1].data.cap == nil and D.Present(marks, marksSeen[1]) == "0 / 50")
assert(D.Present(otherMarks, otherSeen[1]) == "Marks: 0 / 50")
local stopCached, cachedSeen, cached = Follow(marks)
assert(cached == marksSeen[1] and #cachedSeen == 0)
stopCached()
currencies[12].quantity = 5
for _ = 1, 20 do Event("CURRENCY_DISPLAY_UPDATE", 12) end
Advance(0.049)
assert(currencyReads[12] == 1)
Advance(0.002)
assert(currencyReads[12] == 2 and currencyReads[24] == 1 and #marksSeen == 2 and #otherSeen == 2)
assert(marksSeen[2].revision > marksSeen[1].revision and marksSeen[1].data.amount == 0)
Event("CURRENCY_DISPLAY_UPDATE", nil)
Advance(0.051)
local same, sampledAt = D.Peek(marks)
assert(currencyReads[12] == 3 and currencyReads[24] == 2 and same == marksSeen[2] and #marksSeen == 2)
assert(sampledAt > same.changedAt)
currencies[12].quantity = hidden
Event("CURRENCY_DISPLAY_UPDATE", 12)
Advance(0.051)
assert(marksSeen[3].status == "restricted" and marksSeen[3].data == nil)
stopMarks(); stopMarks(); stopOther()
assert(events.CURRENCY_DISPLAY_UPDATE and D.Peek(marks) == nil)
stopTokens()
Inactive()
assert(D.Subscribe({ provider = "currency", currencyID = hidden }, error) == nil)
assert(D.Present({ provider = "currency" }) == "Choose Currency")

local item = { provider = "item_quantity", itemID = 345 }
local stopItem, itemSeen = Follow(item)
local stopSecondItem = Follow(item)
Advance(0)
assert(itemSeen[1].status == "loading" and itemReads == 0 and itemRequests == 1)
Event("ITEM_DATA_LOAD_RESULT", 999, true)
assert(not next(timers))
Event("BAG_UPDATE_DELAYED")
Advance(0.051)
assert(#itemSeen == 1 and itemRequests == 1)
itemName = "Badge"
Event("ITEM_DATA_LOAD_RESULT", 345, true)
Advance(0.051)
local text, status, icon = D.Present(item, itemSeen[2])
assert(text == "Badge: 0" and status == "ready" and icon == 77 and itemReads == 1)
stopItem(); stopSecondItem()
Inactive()
local stopUnknown, unknownSeen = Follow({ provider = "item_quantity", itemID = 543 })
Advance(0)
assert(unknownSeen[1].status == "unavailable" and itemReads == 1 and itemRequests == 1)
stopUnknown()
Inactive()

local world = { provider = "world_latency" }
local stopHome, homeSeen = Follow({ provider = "home_latency" })
local stopWorld, worldSeen = Follow(world)
Advance(0)
assert(netReads == 1 and homeSeen[1] == worldSeen[1] and D.Present(world, worldSeen[1]) == "0 ms")
Advance(9.99)
assert(netReads == 1)
worldMS = hidden
Advance(0.02)
local text, status = D.Present(world, worldSeen[2])
assert(netReads == 2 and text == "Restricted" and status == "restricted")
inWorld = false
Event("PLAYER_LEAVING_WORLD")
Advance(0.051)
assert(worldSeen[3].status == "loading" and not next(timers))
Advance(20)
assert(netReads == 2)
inWorld = true
Event("PLAYER_ENTERING_WORLD")
Advance(0.051)
assert(netReads == 3 and #worldSeen == 4)
stopHome(); stopWorld()
Inactive()

local originalStats = GetNetStats
GetNetStats = nil
local stopMissing, missingSeen = Follow(world)
Advance(0)
assert(missingSeen[1].status == "unavailable" and missingSeen[1].reason == "missing-api" and not next(timers))
GetNetStats = originalStats
Event("PLAYER_ENTERING_WORLD")
Advance(0.051)
assert(missingSeen[2].status == "ready")
stopMissing()
Inactive()

local localTime = { provider = "local_clock" }
local serverTime = { provider = "server_clock", format = "24h" }
local stopLocal, localSeen = Follow(localTime)
local stopServer, serverSeen = Follow(serverTime)
local stopFPS, fpsSeen = Follow({ provider = "fps" })
Advance(0)
assert(D.Present(localTime, localSeen[1]) == "8:55 AM")
assert(D.Present(serverTime, serverSeen[1]) == "23:59")
assert(D.Present({ provider = "fps" }, fpsSeen[1]) == "60 fps")
fps = 62.1
Advance(1.01)
assert(fpsReads == 2 and #fpsSeen == 2 and #localSeen == 1 and #serverSeen == 1)
stopFPS()
localClock.min, localClock.sec = 56, 0
serverHour, serverMinute = 0, 0
Advance(1)
assert(D.Present(localTime, localSeen[2]) == "8:56 AM" and #serverSeen == 1)
Advance(3)
assert(D.Present(serverTime, serverSeen[2]) == "00:00" and fpsReads == 2)
stopLocal(); stopServer()
Inactive()

local zone, subzone = { provider = "zone" }, { provider = "subzone" }
local stopZone, zonesSeen = Follow(zone)
local stopSub, subsSeen = Follow(subzone)
Advance(0)
assert(zoneReads == 1 and zonesSeen[1] == subsSeen[1])
local text, status = D.Present(subzone, subsSeen[1])
assert(text == "None" and status == "empty" and D.Present(zone, zonesSeen[1]) == "Durotar")
stopZone(); stopSub()
Inactive()

local gold = { provider = "money", format = "compact" }
local stopMoney, moneySeen = Follow(gold)
Advance(0)
assert(D.Present(gold, moneySeen[1]) == "248g 36s")
assert(D.Present({ provider = "money" }, moneySeen[1]) == "248g 36s 12c")
assert(moneySeen[1].data.copper == 2483612)
do
    local layout = D.Config.Normalize({ bars = { { instances = {
        { provider = "money", moneyDenominations = "forged" },
        { provider = "money", moneyDenominations = "inherit" },
    } } } })
    local instances = D.Config.Normalize(layout).bars[1].instances
    assert(instances[1].moneyDenominations == "forged" and instances[2].moneyDenominations == nil)
    assert(D.Present(instances[1], moneySeen[1]) == "248g 36s 12c", "provider output stays plain for tooltips")
    local suffix = { gold = "[G]", silver = "[S]", copper = "[C]" }
    local format = D.providers.money.format
    assert(format(instances[1], moneySeen[1].data, suffix) == "248[G] 36[S] 12[C]")
    assert(format(gold, moneySeen[1].data, suffix) == "248[G] 36[S]")
    assert(format({ format = "whole_gold" }, moneySeen[1].data, suffix) == "248[G]")
    assert(format(gold, { copper = 78 }, suffix) == "0[G] 00[S] 78[C]")
end
money = 0
Event("PLAYER_MONEY")
stopMoney()
local before = wakeups
Advance(1)
assert(wakeups == before and #moneySeen == 1)
Inactive()

local coordinates = { provider = "coordinates" }
local stopCoords, coordsSeen = Follow(coordinates)
Advance(0)
assert(mapReads == 1 and D.Present(coordinates, coordsSeen[1]) == "0.0, 38.9")
mapRestricted = true
Event("ADDON_RESTRICTION_STATE_CHANGED", Enum.AddOnRestrictionType.Map, Enum.AddOnRestrictionState.Activating)
assert(mapReads == 1 and coordsSeen[2].status == "restricted" and not coordsSeen[2].data)
Advance(0.051)
assert(mapReads == 1 and #coordsSeen == 2)
mapRestricted = false
Event("ADDON_RESTRICTION_STATE_CHANGED", Enum.AddOnRestrictionType.Map, Enum.AddOnRestrictionState.Inactive)
Advance(0.051)
assert(mapReads == 2 and coordsSeen[3].status == "ready")
stopCoords()
Inactive()

local stopBags, bagsSeen = Follow({ provider = "bags" })
local stopGear, gearSeen = Follow({ provider = "durability" })
Advance(0)
assert(bagsSeen[1].data.total == 24 and bagsSeen[1].data.amount == 21 and bagsSeen[1].data.free == 3)
assert(bagsSeen[1].data.bags[2].family == 0x80000)
assert(gearSeen[1].status == "empty")
bagFree = hidden
equipped[1], equipped[5] = { 0, 40 }, { 60, 60 }
Event("BAG_UPDATE_DELAYED")
Event("PLAYER_EQUIPMENT_CHANGED", 5)
Advance(0.051)
assert(bagsSeen[2].status == "restricted")
assert(D.Present({ provider = "durability" }, gearSeen[2]) == "0%")
assert(D.Present({ provider = "durability", format = "weighted" }, gearSeen[2]) == "60%")
stopBags(); stopGear()
Inactive()

local raw = { enabled = true, bars = {
    { name = "Top Rail", instances = {
        { id = "instrument-2", provider = "currency", currencyID = 12, display = "both", group = "right" },
        { id = "instrument-2", provider = "item_quantity", itemID = -345, presentation = "not-a-style" },
    } },
    { id = "bar-1", instances = {
        { id = "instrument-3", provider = "custom_text", text = " Hello |Ttoken " },
        { provider = "missing_or_future" },
    } },
} }
local config = D.Config.Normalize(raw)
assert(config.enabled and config.bars[2].id == "bar-1" and config.bars[1].id ~= "bar-1")
local row = config.bars[1].instances
assert(row[1].id == "instrument-2" and row[1].currencyID == 12 and row[1].group == "right")
assert(row[2].id ~= row[1].id and row[2].id ~= "instrument-3" and not row[2].itemID and not row[2].presentation)
assert(config.bars[2].instances[2].provider == "missing_or_future")
assert(D.Present(config.bars[2].instances[1]) == "Hello |Ttoken")
local serial = config.nextSerial
row[1], row[2] = row[2], row[1]
local normalizedAgain = D.Config.Normalize(config)
assert(normalizedAgain.bars[1].instances[2].id == "instrument-2" and normalizedAgain.nextSerial == serial)
assert(raw.bars[1].instances[2].id == "instrument-2" and raw.bars[1].id == nil)
assert(D.Config.Normalize({ version = 3 }) == nil and not D.Config.Normalize(nil).enabled)
assert(#faults == 0)

local level, experience, faction = 24, 0, nil
function UnitLevel() return level end
function GetMaxPlayerLevel() return 60 end
function UnitXP() return experience end
function UnitXPMax() return 10000 end
function GetXPExhaustion() return 2000 end
C_Reputation = { GetWatchedFactionData = function() return faction end }
FACTION_STANDING_LABEL5 = "Friendly"
local stopXP, xp = Follow({ provider = "xp" })
local stopRep, rep = Follow({ provider = "watched_reputation" })
Advance(0)
assert(xp[1].data.amount == 0 and xp[1].data.rested == 2000 and rep[1].status == "empty")
experience = 6800
faction = { factionID = 33, name = "Argent Dawn", reaction = 5,
    currentStanding = 5520, currentReactionThreshold = 3000, nextReactionThreshold = 9000 }
Event("PLAYER_XP_UPDATE", "player")
Event("UPDATE_FACTION")
Advance(.051)
assert(D.Present({ provider = "xp" }, xp[2]) == "Level 24  ·  68%")
assert(D.Present({ provider = "watched_reputation" }, rep[2]) == "Argent Dawn · Friendly · 42%")
do
    local barOnly = { provider = "watched_reputation", reputationDisplay = "bar", progressWidth = 94 }
    assert(D.Present(barOnly, rep[2]) == "")
    assert(not D.InstrumentShowsIcon(barOnly) and D.InstrumentTrackWidth(barOnly) == 94)
    C_Reputation.IsFactionParagonForCurrentPlayer = function() return true end
    C_Reputation.GetFactionParagonInfo = function() return 12400, 10000, 5, true end
    local status, data = D.sources.watched_reputation.read()
    assert(status == "ready" and data.amount == 2400 and data.total == 10000 and data.rewardPending)
    C_Reputation.IsFactionParagonForCurrentPlayer, C_Reputation.GetFactionParagonInfo = nil, nil
    local previousGossip = C_GossipInfo
    C_GossipInfo = { GetFriendshipReputation = function()
        return { friendshipFactionID = 1, reaction = "Best Friend", standing = 42000, reactionThreshold = 42000 }
    end }
    status, data = D.sources.watched_reputation.read()
    assert(status == "ready" and data.capped and data.rank == "Best Friend")
    C_GossipInfo = previousGossip
end

experience, faction.currentStanding = hidden, hidden
Event("PLAYER_XP_UPDATE", "player")
Event("UPDATE_FACTION")
Advance(.051)
assert(xp[3].status == "restricted" and rep[3].status == "restricted")
level = 60
faction = { factionID = 40, name = "Exalted faction", reaction = 8 }
Event("PLAYER_LEVEL_UP", 60)
Event("UPDATE_FACTION")
Advance(.051)
assert(xp[4].data.capped and rep[4].data.capped and rep[4].data.factionID == 40)
stopXP(); stopRep()
Inactive()

local defaults = { spacing = 2, padding = 8, iconSize = 16, alignment = "CENTER", border = "forged", opacity = .94 }
local combat = D.CombatLens().bars[1]
local L = D.Layout
do
    local layout = D.CombatLens()
    local bar = layout.bars[1]
    local node, sibling = bar.instances[2], bar.instances[6]
    assert(D.Config.PlaceInstrument(bar, node, "right", sibling.id))
    assert(bar.instances[5] == node and bar.instances[6] == sibling and node.group == "right")
    assert(not D.Config.PlaceInstrument(bar, node, "left", sibling.id))
    assert(not D.Config.PlaceInstrument(bar, node, "right", sibling.id))
    local new = { id = D.Config.NextID(layout, "instrument"), provider = "money" }
    assert(D.Config.PlaceInstrument(bar, new, "left"))
    local saved = D.Config.Normalize(layout)
    assert(saved.bars[1].instances[#bar.instances].id == new.id)
    assert(saved.bars[1].instances[5].id == node.id)
    local positions = { [bar.id] = { dock = "bottom" } }
    local originalDB = TwichUIDB
    TwichUIDB = { ui = { databarPositions = positions } }
    assert(D.SetLayout(saved) and TwichUIDB.ui.databarPositions == positions)
    assert(not D.SetLayout(false) and D.GetLayout().bars[1].instances[5].id == node.id)
    assert(not D.SetLayout(saved, "bar-absent") and positions[bar.id].dock == "bottom")
    positions.other = { dock = "floating" }
    assert(D.SetLayout(saved, bar.id) and not positions[bar.id] and positions.other.dock == "floating")
    assert(D.SetLayout(nil) and TwichUIDB.ui.databars == nil and TwichUIDB.ui.databarPositions == positions)
    TwichUIDB = originalDB
end
do
    local bar = D.CombatLens().bars[1]
    bar.instances[1].style.iconSize = 20
    local hud = L.Plan(bar, 1280, L.Height(bar), defaults, 1.5, 1920)
    assert(hud.shells[1].x == -320 and hud.shells[1].w == 1920)
    assert(hud.nodes["instrument-2"].style.iconSize == 20)
    assert(hud.nodes["instrument-3"].style.iconSize * 1.5 == 18)
    for _, bounds in pairs(hud.nodes) do assert(bounds.x >= 0 and bounds.x + bounds.w <= 1280) end
end
do
    local bar = D.CombatLens().bars[1]
    local width, height = 920, L.Height(bar)
    local plan = L.Plan(bar, width, height, defaults, 1)
    local center = assert(plan.nodes["instrument-5"])
    assert(center.x + 1 < width / 3 and center.x + center.w - 1 > width * 2 / 3,
        "both visible shoulders extend beyond the middle third")
    local left = L.Insertion(bar, plan.nodes, center.x + 1, center.h / 2)
    local right = L.Insertion(bar, plan.nodes, center.x + center.w - 1, center.h / 2)
    assert(left.side == "center" and left.before == "instrument-5" and left.x == center.x)
    assert(right.side == "center" and right.after and not right.before and right.x == center.x + center.w)

    local wing = assert(plan.nodes["instrument-4"])
    local gap = center.x - wing.x - wing.w
    assert(gap > 2)
    local fromWing = L.Insertion(bar, plan.nodes, wing.x + wing.w + gap * .25, center.h / 2)
    local fromCenter = L.Insertion(bar, plan.nodes, center.x - gap * .25, center.h / 2)
    local midpoint = L.Insertion(bar, plan.nodes, center.x - gap / 2, center.h / 2)
    assert(fromWing.side == "left" and fromWing.target.id == "instrument-4" and fromWing.after)
    assert(fromCenter.side == "center" and fromCenter.before == "instrument-5")
    assert(midpoint.before == "instrument-5", "the middle of a gap points to the following edge")
    local unchanged, overSource = L.Insertion(bar, plan.nodes, center.x + 1, center.h / 2, "instrument-5")
    assert(not unchanged and overSource)

    local empty = D.Config.Normalize({ bars = { { instances = {} } } }).bars[1]
    assert(not L.Insertion(empty, {}, width * .5, height / 2), "an empty rail leaves room for explicit group targets")
    local coin = { id = "instrument-2", provider = "money", style = {} }
    assert(D.Config.PlaceInstrument(empty, coin, "right") and empty.instances[1] == coin and coin.group == "right")

    local bags = bar.instances[5]
    assert(D.Config.PlaceInstrument(bar, bags, left.side, left.before))
    assert(plan.shells[1].kind == "connected")
    for _, displayWidth in ipairs({ 655, 920, 1920, 3440 }) do
        local geometry = L.Plan(bar, displayWidth, height, defaults, 1, displayWidth, "top")
        local shell = geometry.shells[1]
        local first, second = assert(geometry.nodes[bags.id]), assert(geometry.nodes["instrument-5"])
        assert(shell.kind == "connected" and shell.terminals == "flush")
        assert(first.housed and second.housed and first.h == second.h)
        assert(first.insetLeft > 0 and first.insetRight == 0 and second.insetLeft == 0 and second.insetRight > 0)
        assert(first.x + first.w <= second.x and math.abs(second.x + second.w - first.x - shell.centerWidth) < .001)
        assert(math.abs(first.x + shell.centerWidth / 2 - displayWidth / 2) < .001)
    end
    assert(bar.instances[4] == bags and bar.instances[5].id == "instrument-5")

    bar.orientation = "vertical"
    local vertical = L.Plan(bar, 180, L.Height(bar), defaults)
    local gold = assert(vertical.nodes["instrument-8"])
    local below = L.Insertion(bar, vertical.nodes, gold.x + 8, gold.y + gold.h * .8)
    assert(below.side == "right" and below.line == "h" and below.y == gold.y + gold.h)
end
for _, width in ipairs({ 655, 1280, 1920, 3440 }) do
    local plan = L.Plan(combat, width, L.Height(combat), defaults)
    assert(#plan.shells == 1 and plan.shells[1].w == width and plan.shells[1].x == 0)
    local center = assert(plan.nodes["instrument-5"])
    assert(center.x + center.w / 2 == width / 2 and center.h == plan.shells[1].h)
    assert(center.housed and center.shoulder and plan.shells[1].kind == "connected")
    assert(plan.shells[1].centerWidth == center.w and center.w - 2 * center.shoulder >= 77.99)
    local clock = plan.nodes["instrument-2"]
    assert(math.abs(clock.y + clock.h - center.h) < .001 and clock.h < center.h)
    local nodes = {}
    for _, node in pairs(plan.nodes) do nodes[#nodes + 1] = node end
    table.sort(nodes, function(a, b) return a.x < b.x end)
    for index, node in ipairs(nodes) do
        assert(node.x >= 0 and node.x + node.w <= width and node.w >= node.minimum)
        if index > 1 then assert(node.x + .001 >= nodes[index - 1].x + nodes[index - 1].w) end
    end
    assert(#nodes == 7, "baseline compact layout retains all seven readouts")
end
for _, display in ipairs({ { 1920, 1080, .9 }, { 3440, 1440, 1.2 } }) do
    local width, screenHeight = display[1] / display[3], display[2] / display[3]
    local bar, ppu = D.CombatLens().bars[1], display[3]
    local height = L.Height(bar)
    local safeWidth = width * .7
    assert(L.Dock(0, height, screenHeight, 6) == "top")
    assert(L.Dock(screenHeight - height, height, screenHeight, 6) == "bottom")
    assert(not L.Dock(100, height, screenHeight, 6))
    local function Compose(dock)
        return L.Plan(bar, safeWidth, height, defaults, ppu, width, dock)
    end
    local top, bottom, floating = Compose("top"), Compose("bottom"), Compose()
    assert(L.HasRailTerminals(bar) and bar.terminalStyle == "automatic")
    assert(top.shells[1].terminals == "flush" and bottom.shells[1].terminals == "flush")
    assert(floating.shells[1].terminals == "decorative")
    assert(top.shells[1].flipped and not bottom.shells[1].flipped and not floating.shells[1].flipped)
    assert(top.shells[1].w == width and top.shells[1].y == 0)
    for id, bounds in pairs(top.nodes) do
        local other = assert(bottom.nodes[id])
        assert(bounds.x == other.x and bounds.w == other.w and bounds.h == other.h)
        assert(math.abs(bounds.y + bounds.h + other.y - height) < .001)
        assert(bounds.y >= 0 and bounds.y + bounds.h <= height and bounds.x + bounds.w <= safeWidth)
    end
    for index, divider in ipairs(top.dividers) do
        assert(divider.y == 0 and math.abs(bottom.dividers[index].y + divider.h - height) < .001)
    end
    for _, terminalStyle in ipairs({ "decorative", "flush", "borderless" }) do
        bar.terminalStyle = terminalStyle
        local explicit = Compose("top")
        assert(explicit.shells[1].terminals == terminalStyle and Compose().shells[1].terminals == terminalStyle)
        assert(explicit.shells[1].x == top.shells[1].x and explicit.shells[1].w == top.shells[1].w)
        for id, bounds in pairs(explicit.nodes) do
            local original = top.nodes[id]
            assert(bounds.x == original.x and bounds.y == original.y and bounds.w == original.w and bounds.h == original.h)
        end
    end
    bar.terminalStyle, bar.fullWidth = "automatic", false
    local narrowDock = Compose("top").shells[1]
    assert(narrowDock.terminals == "decorative" and narrowDock.w == safeWidth)
    bar.fullWidth = true
    bar.centerpieceOrientation = "downward"
    assert(Compose().shells[1].flipped and Compose("bottom").shells[1].flipped)
    bar.centerpieceOrientation = "upward"
    assert(not Compose("top").shells[1].flipped)
    bar.centerpieceOrientation = "flush"
    local flat = Compose("top")
    assert(flat.shells[1].flat and flat.shells[1].flipped and L.Height(bar) == height)
    for id, bounds in pairs(flat.nodes) do
        assert(bounds.y == 0 and bounds.h == top.nodes["instrument-2"].h)
        assert(bounds.x == top.nodes[id].x and bounds.w == top.nodes[id].w)
    end
    local flatFloating = Compose().nodes["instrument-5"]
    assert(flatFloating.y == (height - flatFloating.h) / 2)
    bar.arrangement = "floating"
    bar.centerpieceOrientation = "downward"
    local detached = Compose()
    assert(#detached.shells == 0 and detached.nodes["instrument-2"].y == 0)
    bar.centerpieceOrientation = "upward"
    local raised = Compose()
    assert(raised.nodes["instrument-2"].y == 12 and raised.nodes["instrument-5"].y == 0)
end
do
    local normalized = D.Config.Normalize({ bars = {
        {}, { centerpieceOrientation = "downward", terminalStyle = "borderless" },
        { centerpieceOrientation = hidden, terminalStyle = hidden },
    } })
    assert(normalized.bars[1].centerpieceOrientation == "automatic")
    assert(D.Config.Normalize(normalized).bars[2].centerpieceOrientation == "downward")
    assert(normalized.bars[3].centerpieceOrientation == "automatic")
    assert(normalized.bars[1].terminalStyle == "automatic" and normalized.bars[3].terminalStyle == "automatic")
    assert(D.Config.Normalize(normalized).bars[2].terminalStyle == "borderless")
end
do
    local plain = D.CombatLens().bars[1]
    table.remove(plain.instances, 4)
    local rail = L.Plan(plain, 900, L.Height(plain), defaults)
    assert(rail.shells[1].kind == "rail" and not rail.shells[1].centerWidth)
end
local config = D.Config.Normalize({ bars = { {
    arrangement = "groups", height = 29, style = { font = "bodyRegular", opacity = 85, border = "quiet" },
    groups = { right = { material = "worked_iron" } },
    instances = {
        { provider = "fps", id = "instrument-10" },
        { provider = "zone", id = "instrument-11", group = "center" },
        { provider = "money", id = "instrument-12", group = "right", style = { font = "headingMedium", shadow = false } },
    },
} } })
local groupBar = D.Config.Normalize(config).bars[1]
local plan = L.Plan(groupBar, 900, L.Height(groupBar), defaults)
assert(#plan.shells == 3 and plan.shells[2].x > plan.shells[1].x + plan.shells[1].w)
local goldStyle = plan.nodes["instrument-12"].style
assert(goldStyle.font == "headingMedium" and goldStyle.opacity == .85 and not goldStyle.shadow)
assert(goldStyle.material == "worked_iron" and goldStyle.border == "quiet")
groupBar.arrangement = "floating"
groupBar.presentation = "instrument"
plan = L.Plan(groupBar, 900, L.Height(groupBar), defaults)
assert(#plan.shells == 0 and plan.nodes["instrument-12"].kind == "instrument")
groupBar.orientation = "vertical"
groupBar.arrangement = "continuous"
plan = L.Plan(groupBar, 180, L.Height(groupBar), defaults)
assert(plan.shells[1].vertical and plan.nodes["instrument-10"].y < plan.nodes["instrument-11"].y)

assert(#plan.shells == 3, "vertical groups stack three independent horizontal housings")
for _, shell in ipairs(plan.shells) do
    assert(shell.w == 180 and shell.h == 29 and shell.kind == "instrument")
end
local narrow = L.Plan(groupBar, 24, L.Height(groupBar), defaults)
assert(#narrow.shells == 0, "insufficient width cannot stretch or invert caps")
local tint = { .2, .4, .6 }
local inherited = D.Config.Style(defaults, { trimColor = tint }, { fillColor = tint }, { textColor = tint })
tint[1] = 1
assert(inherited.trimColor[1] == .2 and inherited.fillColor[1] == .2 and inherited.textColor[1] == .2)
assert(D.Config.Style(defaults, inherited, nil, { trimColor = false }).trimColor == false)
assert(not D.Config.Style(defaults, { trimColor = { hidden, 1, 2 } }).trimColor)
assert(combat.instances[4].dungeon and combat.instances[4].coordinates)
do
    local function Bounds(bottom, top, visible)
        return {
            GetBottom = function() return bottom end, GetTop = function() return top end,
            GetEffectiveScale = function() return 1 end, IsVisible = function() return visible end,
        }
    end
    UIParent = Bounds(0, 800, true)
    function UIParent:GetHeight() return 800 end
    TwichUI.Experience = { Anchors = {}, Context = {} }
    TwichUI.DesignTheme = { Tokens = { spacing = { sm = 6 } } }
    TwichUI.Ownership = { Register = function() end }
    TwichUI.Profiles = { OnApply = function() end }
    local init
    function TwichUI:OnInit(callback) init = callback end
    EllesmereUIDataBarsBar1 = Bounds(0, 14, true)
    EABBar_MainBar = Bounds(20, 52, true)
    EABBar_Bar2 = Bounds(54, 88, true)
    MainActionBar = Bounds(89, 126, false)
    EABBar_Bar3 = Bounds(190, 226, true)
    dofile(ROOT .. "HUD.lua")
    assert(D.DockInset("bottom") == 20, "existing Ellesmere databar edge inset")
    assert(D.DockInset("bottom", 24) == 94, "bottom dock clears the adjoining visible action bars")
    assert(D.DockInset("top") == 0, "bottom action bars do not move the top dock")
    assert(D.ResolveDockOffset({ dock = "bottom", dockOffset = 0, safeArea = "full" }, "bottom", 24, false) == 0,
        "explicit flush placement overrides nearby controls")
    assert(D.ResolveDockOffset({ dock = "bottom", dockOffset = 4, safeArea = "automatic" }, "bottom", 24, true) == 94,
        "automatic avoidance remains available with explicit docking")
    assert(D.ResolveDockOffset({ dock = "bottom", dockOffset = 0, safeArea = "automatic" }, "bottom", 24, true) == 0)
    assert(D.ResolveDockOffset({ safeArea = "automatic" }, "bottom", 24, true, 4) == 4)
    local refresh, calls = D.Refresh, 0
    D.Refresh = function() calls = calls + 1 end
    init()
    assert(calls == 0, "HUD waits until the first world entry")
    Event("PLAYER_ENTERING_WORLD")
    assert(calls == 1 and not events.PLAYER_ENTERING_WORLD, "HUD refreshes once on startup without a switch change")
    D.Refresh = refresh
end

do
    local defaults = { font = "body", fontSize = 13, padding = 0, spacing = 2, iconSize = 16, alignment = "CENTER", opacity = 1 }
    local layout = D.Config.Normalize({ version = 1, bars = { { id = "bar-1", name = "Existing",
        arrangement = "continuous", instances = { { id = "instrument-2", provider = "local_clock", group = "right" } } } } })
    assert(layout.version == D.Config.VERSION and not layout.bars[1].placement and layout.bars[1].instances[1].group == "right")

    local function Node(id, provider, width, anchor, group)
        return { id = "instrument-" .. id, provider = provider, width = width, display = "text",
            anchor = anchor, group = group }
    end
    local function Fixture(placement, nodes, extra)
        local bar = { placement = placement, fullWidth = true, safeArea = "full", spacing = 6, height = 26, instances = nodes }
        for key, value in pairs(extra or {}) do bar[key] = value end
        return D.Config.Normalize({ bars = { bar } }).bars[1]
    end
    local function Fit(bar, width)
        local plan = D.Layout.Plan(bar, width, D.Layout.Height(bar), defaults, 1, width, "top")
        local right = 0
        for _, entry in ipairs(plan.ordered) do
            assert(entry.x >= right - .001 and entry.x + entry.w <= width + .001)
            right = entry.x + entry.w
        end
        return plan
    end
    local zone = Node(3, "zone", 240, 50, "center")
    zone.presentation = "centerpiece"
    local clock, gold = Node(2, "local_clock", 86, 0), Node(4, "money", 104, 100, "right")
    local anchored = Fixture("anchored", { clock, zone, gold })
    local unfinished = { id = "instrument-20", provider = "durability", style = {} }
    assert(D.Config.PositionInstrument(anchored, unfinished, { anchor = 73 }))
    assert(Fit(anchored, 1920).nodes[unfinished.id], "a library drag can preview a new instrument before normalization")
    table.remove(anchored.instances)
    for _, width in ipairs({1920, 3440}) do
        local plan = Fit(anchored, width)
        assert(plan.nodes[clock.id].x == 0 and plan.nodes[gold.id].x + plan.nodes[gold.id].w == width)
        local center = plan.nodes[zone.id]
        assert(center.housed and math.abs(center.x + center.w / 2 - width / 2) < 1)
        assert(plan.shells[1].w == width and math.abs(plan.shells[1].centerShift) < 1)
        local cursor = D.Layout.PlacementAt(anchored, plan, width * .73, 0)
        assert(cursor.anchor == 73)
        assert(L.PlacementAt(anchored, plan, 4, 0, clock.id, 8).guide == "Edge")
        assert(L.PlacementAt(anchored, plan, width / 2 + 3, 0, clock.id, 8).anchor == 50)
        assert(L.PlacementAt(anchored, plan, plan.nodes[gold.id].x - 3, 0, clock.id, 8).guide == "Instrument edge")
        anchored.snapGuides = "quarters"
        assert(L.PlacementAt(anchored, plan, width / 4 + 3, 0, clock.id, 8).guide == "Guide")
        assert(not L.PlacementAt(anchored, plan, width / 4 + 3, 0, clock.id, 0).guide)
    end

    local edge = Fixture("anchored", { gold, Node(21, "bags", 80, 100), zone, clock })
    local width = 1920
    local before = Fit(edge, width)
    local drop = L.PlacementAt(edge, before, width - 2, 0, gold.id, 8)
    assert(drop.edge == "finish" and D.Config.PositionInstrument(edge, edge.instances[1], drop))
    edge = D.Config.Normalize({ bars = { edge } }).bars[1]
    local after = Fit(edge, width)
    assert(after.nodes[gold.id].x + after.nodes[gold.id].w == width, "dragging existing Gold wins a far-right anchor tie")

    -- The saved Combat Lens had already recorded 100%, finish, offset 0.
    -- Automatic minimap avoidance used to move that exact anchor inwards.
    for _, physical in ipairs({ 1920, 3440 }) do
        for _, scale in ipairs({ .75, 1, 1.2 }) do
            for _, dock in ipairs({ "top", "bottom" }) do
                local span = physical / scale
                local pins = Fixture("anchored", { clock, zone, gold, Node(23, "bags", 88, 92) })
                pins.safeArea = nil
                local place = { width = span, railWidth = span, height = L.Height(pins), ppu = scale,
                    dock = dock, safeLeft = 8, safeRight = span * .22 }
                local original = L.PlanPlacement(pins, place, defaults)
                for _, point in ipairs({ { clock.id, 1 }, { gold.id, span - 1 } }) do
                    local hit = L.PlacementAt(pins, original, point[2], 0, point[1], 8)
                    assert(hit.edge and D.Config.PositionInstrument(pins, original.nodes[point[1]].instance, hit))
                end
                pins = D.Config.Normalize({ bars = { pins } }).bars[1]
                for _, size in ipairs({ 80, 165 }) do
                    pins.instances[#pins.instances].width = size
                    local p = L.PlanPlacement(pins, place, defaults)
                    local endCell, middle, other = p.nodes[gold.id], p.nodes[zone.id], p.nodes["instrument-23"]
                    assert(p.nodes[clock.id].x == 0 and math.abs((endCell.x + endCell.w) * scale - physical) < .001)
                    assert(endCell.style.alignment == "RIGHT" and math.abs(middle.x + middle.w / 2 - span / 2) < .001)
                    assert(other.x + other.w <= span - place.safeRight + .001)
                end
                local neighbor
                for _, node in ipairs(pins.instances) do
                    if node.id == "instrument-23" then neighbor = node; break end
                end
                local plan = L.PlanPlacement(pins, place, defaults)
                local nextToGold = L.PlacementAt(pins, plan, plan.nodes[gold.id].x - 2, 0, neighbor.id, 8)
                assert(nextToGold.besideEdge == "finish" and not nextToGold.edge)
                assert(D.Config.PositionInstrument(pins, neighbor, nextToGold))
                pins = D.Config.Normalize({ bars = { pins } }).bars[1]
                local goldNode = pins.instances[#pins.instances]
                goldNode.width = 85
                local beside = L.PlanPlacement(pins, place, defaults)
                local endCell, neighborCell = beside.nodes[gold.id], beside.nodes[neighbor.id]
                assert(endCell.x + endCell.w == span)
                assert(math.abs(neighborCell.x + neighborCell.w + pins.spacing - endCell.x) < .001)

                pins.rightInset = 25
                local inset = L.PlanPlacement(pins, place, defaults).nodes[gold.id]
                assert(math.abs(inset.x + inset.w - span + 25) < .001)
            end
        end
    end

    local faction = Node(22, "watched_reputation", nil, 35)
    local fitted = Fixture("anchored", { faction, gold })
    local wide = Fit(fitted, width)
    local narrow = L.Plan(fitted, width, L.Height(fitted), defaults, 1, width, "top", nil, nil, { [faction.id] = 39 })
    assert(narrow.nodes[faction.id].w < wide.nodes[faction.id].w and narrow.nodes[gold.id].x == wide.nodes[gold.id].x)

    local legacy = Fixture("classic", { clock, zone, gold })
    local old = L.Plan(legacy, 1920, L.Height(legacy), defaults, 1, 1920, "top")
    assert(L.ConvertToFree(legacy, old, 1920) and legacy.placement == "anchored")
    local converted = Fit(legacy, 1920)
    for _, instance in ipairs(legacy.instances) do
        assert(math.abs(old.nodes[instance.id].x - converted.nodes[instance.id].x) <= 1,
            "legacy conversion preserves the visible instrument positions")
    end

    local fixed, stretch = Node(5, "spacer", 34), Node(6, "spacer", 22)
    stretch.flexible = true
    local fps, bags, durability = Node(7, "fps", 96), Node(8, "bags", 92), Node(9, "durability", 86)
    local flow = Fixture("flow", { clock, fps, fixed, stretch, bags, durability, gold }, { presentation = "bare" })
    for _, width in ipairs({1920, 3440}) do
        local plan = Fit(flow, width)
        assert(#plan.shells == 0 and plan.nodes[clock.id].x == 0)
        assert(math.abs(plan.nodes[fixed.id].w - 34) < .001 and plan.nodes[stretch.id].w > width / 2)
        assert(math.abs(plan.nodes[gold.id].x + plan.nodes[gold.id].w - width) < .001)
    end

    clock.cluster, fps.cluster, bags.cluster, durability.cluster = 1, 1, 2, 2
    local multi = Fixture("anchored", { clock, fps, zone, bags, durability, gold }, {
        centerAnchor = 53, clusters = { [1] = { anchor = 16, alignment = "start", style = { padding = 4 } },
            [2] = { anchor = 86, alignment = "finish" } }, safeArea = "manual", leftInset = 12, rightInset = 25,
    })
    for _, width in ipairs({1920, 3440}) do
        local plan = Fit(multi, width)
        local clusterStart = width * .16
        assert(math.abs(plan.nodes[clock.id].x - clusterStart) < .01 and plan.nodes[clock.id].style.padding == 4)
        assert(math.abs(plan.nodes[fps.id].x - plan.nodes[clock.id].x - plan.nodes[clock.id].w - 6) < .01)
        assert(plan.shells[1].centerShift > 20 and plan.nodes[zone.id].housed)
        assert(math.abs(plan.nodes[gold.id].x + plan.nodes[gold.id].w - (width - 25)) < .01)
    end
    local editable = multi.instances[1]
    assert(D.Config.PositionInstrument(multi, editable, { anchor = 24 }) and multi.clusters[1].anchor == 24)
    assert(D.Config.Normalize({ bars = { multi } }).bars[1].clusters[1].anchor == 24)
    for _, width in ipairs({ 1600, 2866.6667 }) do
        local owner = D.CombatLens().bars[1]
        owner.fullWidth, owner.instances[4].width = true, 374
        local safeRight = width * .22
        local classic = { width = width - 2 * safeRight, height = L.Height(owner), ppu = 1.2,
            railWidth = width, dock = "top", shift = 0 }
        local free = { width = width, height = classic.height, ppu = classic.ppu,
            railWidth = width, dock = "top", shift = 0, safeLeft = 6, safeRight = safeRight }
        assert(L.ConvertToFree(owner, L.PlanPlacement(owner, classic, defaults), free.width, safeRight))
        assert(owner.centerAnchor == 50 and owner.centerOffset == 0)
        for _, dock in ipairs({ "top", "bottom" }) do
            free.dock = dock
            local placed = L.PlanPlacement(owner, free, defaults)
            local shell = placed.shells[1]
            assert(math.abs(shell.x + shell.w / 2 + shell.centerShift - width / 2) < .001,
                "22 percent right-side avoidance does not turn the owner's converted 50 percent anchor into 39 percent")
            for _, row in ipairs(placed.anchors) do
                if row.key == "centerpiece" then assert(math.abs(row.resolved - width / 2) < .001) end
            end
        end
    end
    local vertical = Fixture("anchored", { clock, gold }, { fullWidth = false, orientation = "vertical", arrangement = "floating", width = 180 })
    local plan = D.Layout.Plan(vertical, 180, 340, defaults, 1)
    assert(plan.nodes[clock.id].y == 0 and plan.nodes[gold.id].y + plan.nodes[gold.id].h == 340)
end

-- Opening the character window from addon code fails on secret health, so the click is the player's own.
do
    local attributes, scripts, clicked = {}, {}, nil
    local cover = { SetAttribute = function(_, k, v) attributes[k] = v end, SetScript = function(_, k, v) scripts[k] = v end,
        RegisterForClicks = function() end, RegisterEvent = function() end, SetFrameStrata = function() end,
        SetFrameLevel = function() end, ClearAllPoints = function() end, SetPoint = function() end, SetSize = function() end,
        Show = function(self) self.shown = true end, Hide = function(self) self.shown = false end }
    local saved = { CreateFrame, UIParent, CharacterMicroButton, InCombatLockdown }
    CreateFrame = function(_, _, _, template) assert(template == "SecureActionButtonTemplate"); return cover end
    UIParent = { GetEffectiveScale = function() return 1 end }
    CharacterMicroButton = { name = "character" }
    local combat = false
    InCombatLockdown = function() return combat end
    assert(D.Opener("equipment") == CharacterMicroButton and not D.Opener("details"))
    local owner = { GetRect = function() return 1, 2, 3, 4 end, GetEffectiveScale = function() return 1 end,
        GetFrameStrata = function() return "HIGH" end, GetFrameLevel = function() return 1 end,
        IsVisible = function() return true end }
    D.Cover(owner, D.Opener("equipment"), nil, { click = function(button) clicked = button end })
    assert(cover.shown and attributes.type1 == "click" and attributes.clickbutton1 == CharacterMicroButton and not attributes.type2)
    scripts.PostClick(cover, "LeftButton")
    assert(clicked == "LeftButton" and not D.clickingCover)
    scripts.OnEvent(cover, "PLAYER_REGEN_DISABLED")
    assert(not cover.shown)
    combat = true
    D.Cover(owner, CharacterMicroButton, nil, {})
    assert(not cover.shown, "no secure changes in combat")
    CreateFrame, UIParent, CharacterMicroButton, InCombatLockdown = saved[1], saved[2], saved[3], saved[4]
end

print("PASSED: databar snapshots, event batching, safe reads, cleanup and stable layout IDs")
