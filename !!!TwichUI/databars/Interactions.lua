-- Providers declare presentation and capabilities here. Only the shared renderer
-- owns click handlers and floating surfaces.
local R = TwichUI
local D = R.Databars
local actions = {}
local function Action(id, label, available, run)
    assert(not actions[id], "Duplicate databar action " .. id)
    actions[id] = { id = id, label = label, available = available, run = run }
end
D.RegisterAction = Action
local function Native(id, label, method, argument)
    Action(id, label, function() return type(_G[method]) == "function" end, function() _G[method](argument) end)
end
local function Settings(id, label, page)
    Action(id, label, function() return type(R.OpenSettings) == "function" end, function() R:OpenSettings(page) end)
end
local function WorkshopLedger()
    local launcher = R.WorkshopLauncher
    return launcher and launcher.OpenLedger and launcher.Enabled and launcher.Enabled() and launcher
end
Action("gold", "Open Gold Ledger", function() return WorkshopLedger() or R.OpenSettings end, function()
    local launcher = WorkshopLedger()
    if launcher then return launcher.OpenLedger() end
    if R.OpenSettings then return R:OpenSettings("goldLedger") end
end)
Action("gold_reset", "Reset today's gold", function() return R.Ledger and R.Ledger.Today and R.Ledger.Today() ~= nil end,
    function() R.Ledger.ResetToday() end)
Settings("settings", "Open TwichUI Settings")
Settings("designer", "Open Databar Designer", "databarDesigner")
Settings("layout", "Layout Studio", "layoutStudio")
Settings("navigation", "Open Navigation", "navigation")
Settings("notification_settings", "Notification settings", "notificationCenter")
Action("notifications", "Open notifications", function() return R.NotificationCenter ~= nil end,
    function(cell) R.NotificationCenter.Toggle(cell.ctx, cell.frame) end)
Native("bags", "Open bags", "ToggleAllBags")
Native("equipment", "Open equipment", "ToggleCharacter", "PaperDollFrame")
Native("reputation", "Open reputation", "ToggleCharacter", "ReputationFrame")
Native("currency", "Open currencies", "ToggleCharacter", "TokenFrame")
Native("calendar", "Open calendar", "ToggleCalendar")
Native("map", "Open map", "ToggleWorldMap")
Action("map_pins", "Map Pins", function() return R.PinsBroker and R:Enabled("partyPins") end,
    function(cell) R.PinsBroker.Click(cell.frame, "LeftButton") end)
Settings("map_pins_settings", "Map Pins settings", "pins")
Native("friends", "Open friends", "ToggleFriendsFrame")
Native("guild", "Open guild", "ToggleGuildFrame")
Action("spellbook", "Spellbook", function()
    return PlayerSpellsUtil and type(PlayerSpellsUtil.ToggleSpellBookFrame) == "function"
end, function() PlayerSpellsUtil.ToggleSpellBookFrame() end)
-- Blizzard windows opened by an addon call run tainted and fail on secret values (the character
-- window compares the player's health). The player's own click is handed to the game's button
-- instead, through one secure cover laid over the hovered control. The character tabs have no
-- clickable button, so reputation and currency open the character window.
local openers = {
    equipment = "CharacterMicroButton", reputation = "CharacterMicroButton", currency = "CharacterMicroButton",
    spellbook = "SpellbookMicroButton", guild = "GuildMicroButton", friends = "QuickJoinToastButton",
    calendar = "GameTimeFrame", map = function() return MinimapCluster and MinimapCluster.ZoneTextButton end,
}
function D.Opener(id)
    local opener = openers[id]
    if type(opener) == "function" then return opener() end
    return opener and _G[opener]
end
local cover, held
local function Locked() return InCombatLockdown and InCombatLockdown() end
local function ScreenRect(frame)
    local left, bottom, width, height = frame:GetRect()
    if not left then return end
    local k = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return left * k, bottom * k, width * k, height * k
end
function D.Uncover()
    if Locked() or not held then return end
    local old = held
    held = nil
    cover:Hide()
    if old.leave then old.leave() end
end
-- hooks: enter, leave, down, up and click(button), so the covered control behaves as itself.
function D.Cover(owner, left, right, hooks)
    if Locked() or not (left or right) then return end
    local x, y, width, height = ScreenRect(owner)
    if not x then return end
    if not cover then
        cover = CreateFrame("Button", "TwichUIDatabarOpener", UIParent, "SecureActionButtonTemplate")
        cover:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        cover:SetAttribute("useOnKeyDown", false)
        cover:SetScript("OnEnter", function() if held and held.enter then held.enter() end end)
        cover:SetScript("OnLeave", D.Uncover)
        cover:SetScript("OnMouseDown", function() if held and held.down then held.down() end end)
        cover:SetScript("OnMouseUp", function() if held and held.up then held.up() end end)
        cover:SetScript("PostClick", function(_, button)
            if not (held and held.click) then return end
            D.clickingCover = true
            local ok, err = pcall(held.click, button)
            D.clickingCover = nil
            if not ok then geterrorhandler()(err) end
        end)
        -- A scrolled, moved or closed control must never leave its click behind.
        cover:SetScript("OnUpdate", function()
            if not held then return end
            local nx, ny = ScreenRect(held.owner)
            if not held.owner:IsVisible() or nx ~= held.x or ny ~= held.y then D.Uncover() end
        end)
        -- This event arrives before lockdown begins.
        cover:RegisterEvent("PLAYER_REGEN_DISABLED")
        cover:SetScript("OnEvent", function() held = nil; cover:Hide() end)
        cover:Hide()
    end
    if held and held.owner ~= owner then D.Uncover() end
    cover:SetAttribute("type1", left and "click" or nil)
    cover:SetAttribute("clickbutton1", left)
    cover:SetAttribute("type2", right and "click" or nil)
    cover:SetAttribute("clickbutton2", right)
    cover:SetFrameStrata(owner:GetFrameStrata())
    cover:SetFrameLevel(owner:GetFrameLevel() + 10)
    cover:ClearAllPoints()
    cover:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y)
    cover:SetSize(width, height)
    held = { owner = owner, x = x, y = y, enter = hooks.enter, leave = hooks.leave, down = hooks.down,
        up = hooks.up, click = hooks.click }
    cover:Show()
end
Action("performance", "Open Observatory", function() return type(R.OpenPerformance) == "function" end,
    function() R.OpenPerformance() end)
local function AdventureAvailable()
    return R.Adventure and type(R.Adventure.Open) == "function" and type(R.Adventure.Enabled) == "function" and R.Adventure.Enabled()
end
Action("adventure", "Open Adventure Center", AdventureAvailable,
    function() R.Adventure.Open() end)
Action("progression", "Open progression", AdventureAvailable,
    function() R.Adventure.Open("progression") end)
Action("dungeon_run", "Open current run", AdventureAvailable, function()
    local adventure = R.Adventure
    local run = adventure.TrackerLayout and adventure.TrackerLayout.Current()
    local instance = run and adventure.Runs.Content(run)
    if instance then return adventure.Open("journal", { instance = instance.id, tab = "bosses" }) end
    return adventure.Open("overview")
end)
-- The popped-out map for the dungeon you are in; a second click closes it.
Action("dungeon_map", "Open dungeon map", AdventureAvailable, function()
    local adventure = R.Adventure
    local context = adventure.Runs.ReadInstance()
    if not (context and context.inside) then return adventure.Open("overview") end
    local run = adventure.Runs.Current()
    local instance = run and run.instance == context.instance and adventure.Runs.Content(run)
        or adventure.Content.ForInstance(context.instance, context.name)
    if not instance then return adventure.Open("overview") end
    local open = adventure.Routing.Popout()
    if open and open.inst == instance then return adventure.Routing.ClosePopout() end
    if not adventure.Routing.ShowPopout(instance) then
        return adventure.Open("journal", { instance = instance.id, tab = "map" })
    end
end)
local function SearchAvailable()
    return R.NpcSearchBar and (R.NpcSearchBar.Active() or R.NpcSearchBar.CanInline and R.NpcSearchBar.CanInline()) or R.OpenSettings and R.Enabled and R:Enabled("npcMap")
end
local function Search(query)
    if R.NpcSearchBar and R.NpcSearchBar.FocusSearch and R.NpcSearchBar.FocusSearch(query) then return true end
    if R.OpenSettings then return R:OpenSettings("npcsList") end
end
Action("search", "Find vendors, NPCs and items", SearchAvailable, function(cell)
    if cell.OpenInlineSearch and cell:OpenInlineSearch() then return true end
    return Search()
end)
Action("repair_search", "Find repair vendors", SearchAvailable, function() return Search("repair") end)
Action("workshop", "Open Workshop", function() return R.WorkshopLauncher and type(R.WorkshopLauncher.Open) == "function"
        and R.WorkshopLauncher.Enabled() end,
    function() R.WorkshopLauncher.Open() end)
Action("details", "Show details", function() return true end, function(cell) cell:ShowDetails(false) end)
function D.SecureItem(cell)
    local sample, instance = cell.sample, cell.instance
    if not (RegisterStateDriver and UnregisterStateDriver and sample and sample.status == "ready") then return end
    local data = sample.data
    local id = instance.itemID or (instance.provider == "hearthstone" and 6948)
    if not id then return end
    if instance.provider == "hearthstone" then
        if data.remaining ~= 0 then return end
        if id == 6948 then return id end
    elseif instance.provider ~= "item_quantity" or data.amount < 1 then return end
    -- The client's secure item action can equip gear. Accept only known non-equippable items.
    local equippable = C_Item and C_Item.IsEquippableItem and C_Item.IsEquippableItem("item:" .. id)
    if D.Readable(equippable) and equippable == false then return id end
end
Action("hearth", "Use Hearthstone", D.SecureItem)
Action("use_item", "Use carried item", D.SecureItem)
actions.hearth.secure, actions.use_item.secure = true, true
Native("reload_ui", "Reload UI", "ReloadUI")

local function Learned(cell)
    return D.LearnedProfession(cell.instance, cell.sample and cell.sample.data)
end
Action("profession", "Open profession", function(cell)
    return Learned(cell) and (C_TradeSkillUI and C_TradeSkillUI.OpenTradeSkill or ToggleProfessionsBook)
end, function(cell)
    local open = C_TradeSkillUI and C_TradeSkillUI.OpenTradeSkill
    if open and open(Learned(cell).id) then return end
    if ToggleProfessionsBook then ToggleProfessionsBook()
    elseif R.Print then R.Print("The client did not open a window for this profession.") end
end)
Action("memory_collect", "Collect Lua garbage", function()
    return type(collectgarbage) == "function" and D.MemoryUsage
end, function(cell)
    local ok = pcall(collectgarbage, "collect")
    if not ok and R.Print then R.Print("Lua garbage collection is unavailable on this client.") end
    D.MemoryUsage(true)
    cell:ShowDetails(false)
end)
Action("free_slot", "Review a bag slot to free", function(cell)
    return cell.instance.freeSlot == "on" and cell.sample and cell.sample.data and cell.sample.data.free == 0 and D.BagCandidate
end, function(cell)
    local item, estimated = D.BagCandidate()
    cell.bagProposal = { item = item, estimated = estimated }
    cell:ShowDetails(false)
end)
Action("bag_pickup", "Confirm and pick up stack", function(cell)
    return cell.bagProposal and cell.bagProposal.item and D.PickupBagCandidate
end, function(cell)
    local candidate = cell.bagProposal.item
    cell.bagProposal = nil
    local picked = D.PickupBagCandidate(candidate)
    if R.Print then
        R.Print(picked and "Junk stack on cursor. Use the game's delete confirmation or return it to your bag."
            or "The stack or cursor changed. Review the bag slot again.")
    end
end)
Action("bag_cancel", "Cancel", function(cell) return cell.bagProposal ~= nil end, function(cell)
    cell.bagProposal = nil
    cell:ShowDetails(false)
end)
Action("restedxp", "RestedXP guide", function()
    return R.RestedXPBroker and R.RestedXPBroker.GuideOn() ~= nil
end, function() local guide = R.RestedXPBroker; guide.SetGuideOn(not guide.GuideOn()) end)
actions.restedxp.state = function()
    local shown = R.RestedXPBroker and R.RestedXPBroker.GuideOn()
    if shown ~= nil then return shown and "On" or "Off" end
end
Settings("support", "Support", "support")
local legacyMenu = { { "unlock", "Unlock Mode" }, { "quiet", "Quiet Screen" }, { "leave", "Leave me alone" },
    { "spoken", "Spoken notifications" }, { "devlab", "Developer Lab" }, { "sharing", "Guild location sharing" },
    { "glsettings", "Guild Locations settings" } }
local function Legacy(id)
    local menu = R.SettingsBrokerMenu
    if not (menu and menu.ReadoutAction) then return end
    if id == "sharing" then
        local gl = R.GuildLoc
        if not (gl and gl.State) then return end
        local state = gl.State()
        local act, enabled, _, reason = menu.ReadoutAction(state == "sharing" and "invisible" or "sharing")
        return act, enabled, reason or (state == "sharing" and "Sharing" or "Invisible")
    end
    return menu.ReadoutAction(id)
end
for _, option in ipairs(legacyMenu) do
    local id = option[1]
    Action(id, option[2], function()
        local act, enabled = Legacy(id)
        return act and enabled
    end, function() local act, enabled = Legacy(id); if act and enabled then act() end end)
    actions[id].state = function() local _, _, state = Legacy(id); return state end
end
Action("copy", "Copy coordinates", function(cell)
    return cell.sample and cell.sample.status == "ready"
end, function(cell) cell:ShowDetails(true) end)
Action("item", "Show item information", function(cell)
    return cell.sample and cell.sample.status == "ready" and type(cell.instance.itemID) == "number"
        and GameTooltip and type(GameTooltip.SetItemByID) == "function"
end, function(cell)
    GameTooltip:SetOwner(cell.frame, "ANCHOR_NONE")
    GameTooltip:SetItemByID(cell.instance.itemID)
    R.DesignComponents.PlaceFloating(GameTooltip, cell.frame, nil, 6)
    GameTooltip:Show()
end)
local function BrokerClick(cell)
    local object = D.BrokerObject and D.BrokerObject(cell.instance.brokerName)
    local handler = object and object.OnClick
    if D.Readable(handler) and type(handler) == "function" then return handler end
end
Action("broker", "Activate broker", BrokerClick, function(cell, button)
    local click = BrokerClick(cell)
    if click then click(cell.frame, button or "LeftButton") end
end)
D.Launchers = {
    settings = { name = "Settings" }, designer = { name = "Databar Designer" },
    gold = { name = "Gold Ledger" }, performance = { name = "Observatory" },
    adventure = { name = "Adventure Center" }, workshop = { name = "Workshop" },
}
for id, launcher in pairs(D.Launchers) do launcher.actions = { id } end

local function Money(copper) return D.providers.money.format({}, { copper = copper }) end
local function Reading(label, value, tone)
    return { label = label, value = value, tone = tone }
end
local function MoneyReading(label, copper, tone, delta)
    local sign = delta and (copper > 0 and "+" or copper < 0 and "−" or "") or ""
    local row = Reading(label, sign .. Money(math.abs(copper)), tone)
    row.coins, row.delta = copper, delta
    return row
end
local function Gold(_, data, review, expanded)
    local model = { title = "Character gold", icon = "coins", primary = Money(data.copper), primaryCoins = data.copper,
        coinStyle = "forged", sections = {} }
    local ledger = not review and R.Ledger
    local earned, spent
    if ledger and ledger.Today then earned, spent = ledger.Today() end
    if review then earned, spent = 180000, 56000 end
    if earned ~= nil and spent ~= nil then
        local net = earned - spent
        model.sections[1] = { MoneyReading("Today", net, net > 0 and "success" or net < 0 and "error" or nil, true),
            MoneyReading("Income", earned), MoneyReading("Expenses", spent) }
    else
        model.sections[1] = { Reading("Today", "Unavailable", "supportText") }
    end
    if expanded and ledger and ledger.Characters and ledger.CharKey then
        local balances = { title = "Last seen balances" }
        local current, known, count = ledger.CharKey(), data.copper, 0
        for _, character in ipairs(ledger.Characters()) do
            local balance = D.Number(character.lastBalance)
            if current and character.key ~= current and balance then
                if #balances < 5 then balances[#balances + 1] = MoneyReading(character.name, balance) end
                known, count = known + balance, count + 1
            end
        end
        if count > 0 then
            model.sections[#model.sections + 1] = { MoneyReading("Known character balances", known) }
            model.sections[#model.sections + 1] = balances
        end
    end
    return model
end
local function Bags(cell, data, _, expanded)
    local severity = D.Attention(cell.instance, data)
    local counts = { Reading("Occupied slots", tostring(data.amount)), Reading("Free slots", tostring(data.free),
        severity == "critical" and "error" or severity == "warning" and "warning" or nil) }
    local model = { title = "Bags", icon = "bags", primary = ("%d / %d"):format(data.amount, data.total), sections = { counts } }
    if not expanded then return model end
    local inventory = { title = "By bag" }
    for _, bag in ipairs(data.bags or {}) do
        local name = bag.bag == 0 and "Backpack"
            or Enum and Enum.BagIndex and bag.bag == Enum.BagIndex.ReagentBag and "Reagent bag"
            or ("Bag %d"):format(bag.bag)
        inventory[#inventory + 1] = Reading(name, ("%d / %d"):format(bag.total - bag.free, bag.total))
    end
    if #inventory > 0 then model.sections[2] = inventory end
    if cell.bagProposal then
        local item = cell.bagProposal.item
        local section = { title = "Review junk stack" }
        if item then
            section[1] = Reading(item.facts.name or item.link, ("%d items"):format(item.count))
            section[2] = MoneyReading("Estimated vendor value", cell.bagProposal.estimated)
            section[3] = Reading("Pickup only. You can return it.")
        else
            section[1] = Reading("No eligible known-value junk stack found.")
        end
        model.sections[#model.sections + 1] = section
    end
    return model
end
local slots = { {"HEADSLOT", "Head"}, {"NECKSLOT", "Neck"}, {"SHOULDERSLOT", "Shoulders"}, {"SHIRTSLOT", "Shirt"},
    {"CHESTSLOT", "Chest"}, {"WAISTSLOT", "Waist"}, {"LEGSSLOT", "Legs"}, {"FEETSLOT", "Feet"}, {"WRISTSLOT", "Wrist"},
    {"HANDSSLOT", "Hands"}, {"FINGER0SLOT", "Ring"}, {"FINGER1SLOT", "Ring"}, {"TRINKET0SLOT", "Trinket"},
    {"TRINKET1SLOT", "Trinket"}, {"BACKSLOT", "Back"}, {"MAINHANDSLOT", "Main hand"}, {"SECONDARYHANDSLOT", "Off hand"},
    {"RANGEDSLOT", "Ranged"}, {"TABARDSLOT", "Tabard"} }
function D.DurabilitySeverity(percent)
    if percent <= 10 then return "critical" end
    if percent <= 30 then return "warning" end
end

function D.Attention(instance, data, percent)
    local provider = instance.provider
    if provider == "currency" then
        if instance.currencyAttention == "off" or not (data.cap and data.capAmount) then return end
        if data.capAmount >= data.cap then return "critical" end
        if 100 * data.capAmount >= (instance.currencyNearCap or 90) * data.cap then return "warning" end
        return
    end
    if provider ~= "durability" and provider ~= "bags" then return end
    local amount = provider == "durability" and (percent or data.lowest) or data.free
    if amount == nil then return end
    local thresholds = instance.attention
    if provider == "durability" and not thresholds then return D.DurabilitySeverity(amount) end
    local critical, warning = 1, 4
    if thresholds then critical, warning = thresholds.critical, thresholds.warning end
    if amount <= critical then return "critical" end
    if amount <= warning then return "warning" end
end

function D.InstrumentTextColor(instance, data, validity, attention)
    if validity ~= "ready" then return "supportText" end
    if instance.provider == "durability" and D.DurabilityPercent(instance, data) <= 40 then return "error" end
    return attention == "critical" and "error" or attention == "warning" and "warning" or "bodyText"
end

local function Durability(cell, data, review, expanded)
    local equipment = {}
    for _, slot in ipairs(data.slots or {}) do equipment[#equipment + 1] = slot end
    if not expanded then
        table.sort(equipment, function(a, b)
            if a.percent == b.percent then return a.slot < b.slot end
            return a.percent < b.percent
        end)
    end
    local conditions = {}
    for index, slot in ipairs(equipment) do
        if not expanded and index > 4 then break end
        local name = slots[slot.slot]
        local localized = name and _G[name[1]]
        local label = D.Readable(localized) and type(localized) == "string" and localized ~= "" and localized or name and name[2] or "Equipment"
        local severity = D.Attention(cell.instance, data, slot.percent)
        local tone = severity == "critical" and "error" or severity == "warning" and "warning" or "success"
        local state = severity == "critical" and "Critical" or severity == "warning" and "Worn" or "Good"
        local row = Reading(label, ("%d%% · %s"):format(slot.percent, state), tone)
        row.icon, row.progress = slot.icon or "durability", slot.percent
        conditions[#conditions + 1] = row
    end
    if not expanded and #equipment > #conditions then
        conditions[#conditions + 1] = Reading(("%d more equipped"):format(#equipment - #conditions))
    end
    local quote = not review and R.VendorGold and R.VendorGold.RepairQuote and D.Number(R.VendorGold.RepairQuote())
    local sections = #conditions > 0 and { conditions } or {}
    if quote then sections[#sections + 1] = { MoneyReading("Current merchant repair", quote) } end
    return { title = "Equipment durability", icon = "durability", primary = ("%d%%"):format(data.lowest), primaryUnit = "lowest",
        summary = ("%d%% weighted overall"):format(100 * data.amount / data.total),
        sections = sections }
end

local function Clock(cell)
    local format = cell.instance.format
    local localTime = D.Present({ provider = "local_clock", format = format }, cell:DetailSample("local_clock"))
    local server = D.Present({ provider = "server_clock", format = format }, cell:DetailSample("server_clock"))
    return { title = "Clock", icon = "clock",
        sections = { { Reading("Local time", localTime), Reading("Server time", server) } } }
end

local function Performance(cell, _, review, expanded)
    local rate, status = D.Present({ provider = "fps" }, cell:DetailSample("fps"))
    local network = cell:DetailSample("world_latency") or cell:DetailSample("home_latency")
    local latency = {
        Reading("Home latency", (D.Present({ provider = "home_latency" }, network))),
        Reading("World latency", (D.Present({ provider = "world_latency" }, network))),
    }
    table.insert(latency, 1, Reading("Frame rate", rate, status == "ready" and "titleText" or nil))
    local sections, ranked = { latency }, nil
    local memory = not review and D.MemoryUsage and D.MemoryUsage()
    local overview = { title = "Addon Lua memory", Reading("Total", memory and D.MemoryText(memory.total) or "Unavailable") }
    if memory then
        overview[#overview + 1] = Reading("TwichUI and modules", D.MemoryText(memory.twich))
        sections[#sections + 1] = overview
        if expanded then
            ranked = { title = "Loaded addons by Lua memory" }
            for index, row in ipairs(memory.rows) do
                local reading = Reading(row.title, D.MemoryText(row.kb))
                if index <= 4 and memory.rows[1].kb > 0 then
                    reading.progress, reading.material, reading.compactProgress = 100 * row.kb / memory.rows[1].kb, "memory", true
                end
                ranked[#ranked + 1] = reading
            end
        end
    else sections[#sections + 1] = overview end
    return { title = "Performance", icon = "fps", sections = sections, ranked = ranked }
end
local function Location(cell, data)
    local coordinates = D.Present({ provider = "coordinates" }, cell:DetailSample("coordinates"))
    local rows = { Reading("Coordinates", coordinates) }
    if not cell.reviewSamples and R.Nav and R.Nav.Active and R.Nav.Active() then rows[#rows + 1] = Reading("Navigation", "Route active") end
    return { title = "Location", icon = "location", primary = data.zone,
        summary = data.subzone ~= data.zone and data.subzone or nil, sections = { rows } }
end
local function Coordinates(cell)
    local location = cell:DetailSample("zone")
    if location and location.status == "ready" then
        return { title = "Coordinates", icon = "location", primary = cell.fullValue, summary = location.data.zone }
    end
    return { title = "Coordinates", icon = "location", primary = cell.fullValue }
end
local function Members(cell, data, _, expanded)
    local listing = { title = "Online" }
    for _, member in ipairs(data.members or {}) do
        if not expanded and #listing == 4 then break end
        local extra = member.status or member.area or member.class
        if expanded and member.class and extra ~= member.class then extra = member.class .. " · " .. extra end
        listing[#listing + 1] = Reading(member.name, extra)
    end
    if #listing > 0 and data.amount > #listing then
        listing[#listing + 1] = Reading(("%d more online"):format(data.amount - #listing))
    end
    return { title = D.providers[cell.instance.provider].label, icon = "social", summary = data.amount == 0 and "Nobody online"
        or ("%d online"):format(data.amount), sections = #listing > 0 and { listing } or nil }
end
local function Progress(label, amount, total, tone, material)
    local row = Reading(label, ("%d%%"):format(100 * amount / total), tone)
    row.progress = math.min(100, 100 * amount / total)
    row.compactProgress, row.material = true, material
    return row
end
local function XP(_, data)
    local model = { title = "Experience", icon = "xp", primary = data.level and ("Level %d"):format(data.level) or "Experience" }
    if data.capped then model.summary = "Max level"; return model end
    local rows = { Progress("Level progress", data.amount, data.total, "focus", "xp"),
        Reading("Experience", ("%d / %d"):format(data.amount, data.total)), Reading("To next level", tostring(data.total - data.amount)) }
    if data.rested then rows[#rows + 1] = Reading("Rested experience", tostring(data.rested), "accentText") end
    model.sections = { rows }
    return model
end
local function Reputation(_, data)
    local model = { title = data.name, icon = "reputation", summary = data.rank }
    local rows = {}
    if data.kind then rows[#rows + 1] = Reading("Reputation type", data.kind) end
    if data.total then
        rows[#rows + 1] = Progress("Standing progress", data.amount, data.total, "success", "watched_reputation")
        rows[#rows + 1] = Reading("Current standing", ("%d / %d"):format(data.amount, data.total))
        rows[#rows + 1] = Reading("Remaining", tostring(data.total - data.amount))
    elseif data.capped then
        rows[#rows + 1] = Reading("Progress", "Maximum rank")
        rows[#rows + 1] = Reading("Remaining", "0")
    else rows[#rows + 1] = Reading("Progress", "Unavailable") end
    if data.rewardPending then rows[#rows + 1] = Reading("Paragon reward", "Available", "success") end
    model.sections = { rows }
    return model
end
local function Currency(_, data)
    local model = { title = data.name, icon = data.icon or "currency", primary = tostring(data.amount), primaryUnit = "held" }
    if data.cap and data.cap > 0 then
        local rows = { Reading("Cap", tostring(data.cap)) }
        if data.capAmount then rows[#rows + 1] = Progress("Cap progress", data.capAmount, data.cap, "accentText", "currency") end
        model.sections = { rows }
    end
    return model
end
local function Item(_, data)
    return { title = data.name, icon = data.icon or "currency", primary = tostring(data.amount), primaryUnit = "carried" }
end
local function Travel(cell, data)
    local cooldown = D.TravelCooldown(data) or "Ready"
    return { title = data.name, icon = data.icon or "hearth", primary = data.destination or data.name,
        sections = { { Reading("Cooldown", cooldown) } } }
end
local function Mail(_, data)
    local senders = { title = "Recent senders" }
    for _, name in ipairs(data.senders or {}) do senders[#senders + 1] = Reading(name) end
    return { title = "Mail", icon = "mail", summary = data.pending and "New mail" or "No new mail",
        sections = #senders > 0 and { senders } or nil }
end
local function Define(id, list, details, formats, hoverSource, primary)
    local spec = D.providers[id]
    spec.interaction = { actions = list, primary = primary, details = details, hoverSource = hoverSource, formats = formats }
end
local clocks = { {"12h", "12 hour"}, {"24h", "24 hour"} }
local latencies = { {"home", "Home"}, {"world", "World"}, {"both", "Home and world"} }
Define("money", { "gold", "gold_reset", "details" }, nil, { {"compact", "Gold and silver"}, {"whole_gold", "Whole gold"}, {"full", "All denominations"} })
Define("bags", { "bags", "equipment", "details", "free_slot" }, nil, { {"free", "Free slots"}, {"total", "Total slots"}, {"compact", "Occupied / total"} })
Define("durability", { "equipment", "details" }, nil, { {"lowest", "Lowest equipped"}, {"weighted", "Weighted overall"} })
Define("local_clock", { "calendar", "details" }, nil, clocks)
Define("server_clock", { "calendar", "details" }, nil, clocks)
Define("fps", { "performance", "details", "memory_collect", "reload_ui" })
Define("home_latency", { "details", "performance", "memory_collect", "reload_ui" }, nil, latencies)
Define("world_latency", { "details", "performance", "memory_collect", "reload_ui" }, nil, latencies)
Define("zone", { "map", "details", "search", "navigation" }, nil, nil, "coordinates")
Define("subzone", { "map", "details", "search", "navigation" }, nil, nil, "coordinates")
Define("coordinates", { "copy", "map", "details", "search", "navigation" }, nil, nil, "zone")
Define("xp", { "progression", "details" }, nil, { {"full", "Level and progress"}, {"compact", "Progress only"} })
Define("watched_reputation", { "reputation", "details" }, nil, { {"full", "Faction and standing"}, {"compact", "Faction and progress"} })
Define("currency", { "currency", "details" }, nil, { {"full", "Name and amount"}, {"compact", "Amount only"}, {"cap", "Cap progress"} })
Define("item_quantity", { "item", "bags", "details", "use_item" }, nil,
    { {"full", "Name and quantity"}, {"compact", "Quantity only"} })
Define("hearthstone", { "hearth", "details", "bags", "use_item" }, nil, nil, nil, function(data)
    return data and data.remaining == 0 and "hearth" or "details"
end)
if D.providers.profession then Define("profession", { "profession", "details" }) end
Define("friends", { "friends", "details" }, nil, nil, nil, "menu")
Define("guild", { "guild", "details" }, nil, nil, nil, "menu")
Define("mail", { "details" })
if D.providers.notifications then
    Define("notifications", { "notifications", "notification_settings", "details" }, function(_, data)
        if data.count == 0 then return "Nothing is waiting for you." end
        return data.count == 1 and "1 notification is waiting." or data.count .. " notifications are waiting."
    end)
    D.providers.notifications.interaction.right = "notification_settings"
end
if D.providers.map_pins then
    Define("map_pins", { "map_pins", "map_pins_settings", "details" })
    D.providers.map_pins.interaction.right = "map_pins_settings"
end
Define("micro_menu", { "equipment", "spellbook", "bags", "map", "friends", "guild", "calendar", "adventure", "workshop",
    "layout", "settings" }, nil, nil, nil, "menu")
Define("module_launcher", {}, nil, nil, nil, "destination")
if D.providers.external_broker then
    Define("external_broker", { "broker", "details" }, nil, nil, nil, "broker")
    D.providers.external_broker.interaction.right = "broker"
end
Define("dungeon", { "dungeon_run", "adventure", "details" }, nil,
    { {"full", "Run, progress and time"}, {"name", "Run name"}, {"progress", "Progress"}, {"time", "Time"} })
if D.Adaptive then
    Action("quick_access", "Open Quick Access", function() return true end, function(cell) cell:QuickAccess() end)
    Action("nav_recalc", "Recalculate route", function() return R.Nav and R.Nav.Active() end,
        function() R.Nav.Recalculate() end)
    Action("nav_stop", "Stop navigation", function() return R.Nav and R.Nav.Active() end,
        function() R.Nav.Stop("stopped") end)
    Define("adaptive_centerpiece", { "quick_access", "map", "search", "dungeon_map", "dungeon_run", "navigation",
        "details", "gold", "calendar", "nav_recalc", "nav_stop" }, nil, nil, nil,
        function(data)
            local id = data and data.action
            if id == "search" and not SearchAvailable() then return "map" end
            if (id == "dungeon_run" or id == "dungeon_map") and not AdventureAvailable() then return "details" end
            return id or "details"
        end)
    D.providers.adaptive_centerpiece.interaction.right = "quick_access"
end

local nativeDestinations = { title = "Game", { "equipment", "classPortrait", "Character" }, { "spellbook", "journeyChronicle" },
    { "bags", "bags", "Bags" }, { "map", "location", "Map" }, { "friends", "social", "Friends" },
    { "guild", "social", "Guild" }, { "calendar", "clock", "Calendar" } }
local addonDestinations = { title = "TwichUI", { "adventure", "workspaceAdventure", "Adventure Center" },
    { "workshop", "workspaceEconomy", "Workshop" }, { "map_pins", "mapPinsBroker" },
    { "layout", "settingsLayout" }, { "settings", "workspaceSystem", "Settings" } }
local utilityDestinations = { title = "Utilities", { "spoken", "social" }, { "restedxp", "xp" },
    { "quiet", "workspaceSystem" }, { "leave", "workspaceSystem" }, { "performance", "diagOperations" },
    { "support", "diagOperations" }, { "devlab", "diagOperations" }, { "sharing", "location" },
    { "glsettings", "social" }, { "reload_ui", "workspaceSystem" } }
addonDestinations[#addonDestinations + 1] = { "unlock", "settingsLayout" }
D.MicroGroups = { "Game", "TwichUI", "Utilities" }
local defaults, menuCommands = {}, {}
local optional = { bags = true, map = true, guild = true, calendar = true, layout = true, spoken = true,
    restedxp = true, performance = true, support = true, glsettings = true }
function D.MenuVisible(id) return id ~= "devlab" or Legacy(id) ~= nil end
function D.MenuLabel(id) return menuCommands[id][3] or actions[id].label end

-- Each Micro Menu retains its own customization. Adaptive follows the
-- first Micro Menu on its bar. The bar owns the fallback when none exists.
function D.MenuOwner(bar, node)
    if node and node.provider == "micro_menu" then return node end
    for _, part in ipairs(bar.instances) do if part.provider == "micro_menu" then return part end end
    return bar
end
local microSpec = D.providers.micro_menu.interaction
microSpec.actions = {}
for group, commands in ipairs({ nativeDestinations, addonDestinations, utilityDestinations }) do
    for _, command in ipairs(commands) do
        local id = command[1]
        defaults[#defaults + 1] = { id = id, group = group }
        menuCommands[id] = command
        microSpec.actions[#microSpec.actions + 1] = id
    end
end
function D.NormalizeMicroEntries(raw)
    if not D.PlainTable(raw) then return end
    local entries, seen = {}, {}
    -- The first privacy position survives migration. Keep the combined
    -- entry hidden only if neither legacy action was visible.
    for i = 1, #defaults + 1 do
        local row = raw[i]
        if D.PlainTable(row) and D.Readable(row.id) then
            local id = row.id == "invisible" and "sharing" or row.id
            if menuCommands[id] and not seen[id] then
                local entry = { id = id, group = D.Whole(row.group, 1, #D.MicroGroups) or 1, hidden = row.hidden == true or nil }
                entries[#entries + 1], seen[id] = entry, entry
            elseif id == "sharing" and row.hidden ~= true then seen[id].hidden = nil end
        end
    end
    for _, row in ipairs(defaults) do
        if not seen[row.id] then
            entries[#entries + 1] = { id = row.id, group = row.group, hidden = optional[row.id] }
        end
    end
    return entries
end
function D.MicroEntries(instance) return D.NormalizeMicroEntries(instance.menuEntries or {}) end
local function QuickAccess()
    return { title = "Quick access", icon = "micromenu" }
end

D.providers.money.interaction.readout = Gold
D.providers.money.interaction.commands = { { { "gold", "coins" }, { "gold_reset", "coins" } } }
D.providers.durability.interaction.readout = Durability
D.providers.durability.interaction.commands = { { { "equipment", "durability" } } }
D.providers.micro_menu.interaction.readout = QuickAccess
for _, provider in ipairs({ "fps", "home_latency", "world_latency" }) do
    local spec = D.providers[provider].interaction
    spec.readout, spec.detailSources = Performance, { "fps", "world_latency" }
    spec.commands = { { { "performance", "diagOperations" }, { "memory_collect", "diagOperations" }, { "reload_ui", "workspaceSystem" } } }
end
for _, provider in ipairs({ "local_clock", "server_clock" }) do
    local spec = D.providers[provider].interaction
    spec.readout, spec.detailSources = Clock, { "local_clock", "server_clock" }
    spec.commands = { { { "calendar", "clock" } } }
end

local function Rich(provider, build, commands)
    local spec = D.providers[provider].interaction
    spec.readout, spec.commands = build, commands and { commands } or {}
end
Rich("bags", Bags, { { "bags", "bags" }, { "equipment", "durability" } })
Rich("xp", XP, { { "progression", "xp" } })
Rich("watched_reputation", Reputation, { { "reputation", "reputation" } })
local locationCommands = { { "map", "location" }, { "search", "location" }, { "navigation", "workspaceAdventure" } }
Rich("zone", Location, locationCommands)
Rich("subzone", Location, locationCommands)
Rich("coordinates", Coordinates, { { "copy", "location" }, unpack(locationCommands) })
Rich("currency", Currency, { { "currency", "currency" } })
Rich("item_quantity", Item, { { "item", "currency" }, { "bags", "bags" } })
Rich("hearthstone", Travel, { { "bags", "bags" } })
if D.providers.profession then
    Rich("profession", function(cell)
        local skill = Learned(cell)
        local reading = skill and skill.skill and (skill.maximum and ("%d / %d"):format(skill.skill, skill.maximum)
            or tostring(skill.skill))
        local rows = reading and { Reading("Skill", reading) } or {}
        local sections = { rows }
        if skill then
            local partialProgress
            for _, cd in ipairs(skill.cooldowns or {}) do
                local row = Reading(cd.name, cd.value, cd.status == "Ready" and "success" or nil)
                row.progress, row.compactProgress, row.material = cd.progress, true, "profession"
                local details = { row }
                local availability = D.CooldownAvailability(cd)
                if availability then details[#details + 1] = Reading("Available locally", availability) end
                if cd.progress and cd.status == "Cooling" then partialProgress = true end
                sections[#sections + 1] = details
            end
            if partialProgress then
                rows[#rows + 1] = Reading("Cooldown progress", "Since first observed")
            end
            if #(skill.cooldowns or {}) == 0 then
                rows[#rows + 1] = Reading("Cooldowns", skill.missing or "Unknown")
            end
        end
        return skill and { title = skill.name, icon = skill.icon, sections = sections }
            or { title = "Profession", primary = cell.fullValue }
    end, { { "profession", "launcher" } })
end
Rich("friends", Members, { { "friends", "social" } })
Rich("guild", Members, { { "guild", "social" } })
Rich("mail", Mail)
if D.providers.map_pins then
    Rich("map_pins", function(_, data)
        local model = { title = "Map Pins", icon = "mapPinsBroker", summary = not data.enabled and "Off" or nil }
        if data.enabled then
            local counts = { Reading("Local pins", tostring(data.localCount)), Reading("Party pins on your map", tostring(data.party)) }
            if data.kept > 0 then counts[#counts + 1] = Reading("Kept", tostring(data.kept)) end
            if data.removed > 0 then counts[#counts + 1] = Reading("Removed from your map", tostring(data.removed)) end
            model.sections = { counts }
        end
        return model
    end, { { "map_pins", "mapPinsBroker", "Manage map pins" }, { "map_pins_settings", "launcher" } })
end
Rich("module_launcher", function(cell)
    return { title = "Quick access", icon = "launcher", primary = cell.fullValue }
end)
Rich("dungeon", function(cell)
    local run = cell.dungeon
    if not run then return { title = "Dungeon Tracker", summary = "Adventure Center has no tracked run here." } end
    local rows = {}
    if run.required and run.required > 0 then rows[#rows + 1] = Reading("Bosses", ("%d/%d"):format(run.killed, run.required)) end
    if run.time then rows[#rows + 1] = Reading("Elapsed", run.time) end
    if run.deaths then rows[#rows + 1] = Reading("Your deaths", tostring(run.deaths)) end
    return { title = "Dungeon Tracker", primary = run.name, icon = "dungeon", summary = run.nextBoss, sections = { rows } }
end, { { "dungeon_run", "dungeon" }, { "adventure", "workspaceAdventure" } })
if D.Adaptive then
    Rich("adaptive_centerpiece", function(_, data)
        local rows = {}
        for _, row in ipairs(data.rows) do rows[#rows + 1] = Reading(row.label, row.value) end
        return { title = data.contextLabel, primary = data.title, icon = data.icon,
            summary = data.note, wrapPrimary = true, sections = #rows > 0 and { rows } or nil }
    end)
end
if D.providers.external_broker then
    Rich("external_broker", function(_, data)
        return { title = data.label, icon = data.icon or "launcher", primary = data.text }
    end, { { "broker", "launcher" } })
end

-- Feature modules can offer destinations without handling a Databar pointer or panel.
function D.AttachAction(provider, id, icon)
    local spec = D.providers[provider] and D.providers[provider].interaction
    if not (spec and actions[id]) then return false end
    for _, action in ipairs(spec.actions) do if action == id then return false end end
    spec.actions[#spec.actions + 1] = id
    if spec.commands then
        spec.commands[1] = spec.commands[1] or {}
        local group = spec.commands[1]
        group[#group + 1] = { id, icon }
    end
    return true
end
D.AttachAction("bags", "search", "location")
D.AttachAction("durability", "repair_search", "location")

function D.ReadoutCommands(instance, sample)
    if instance.provider == "module_launcher" then return { { { D.Actions(instance)[1], "launcher" } } } end
    local spec = D.InteractionSpec(instance)
    if instance.provider == "micro_menu" then
        local groups = {}
        for group, title in ipairs(D.MicroGroups) do groups[group] = { title = title } end
        for _, row in ipairs(D.MicroEntries(instance)) do
            if not row.hidden and D.MenuVisible(row.id) then
                local cmd = menuCommands[row.id]
                local action = actions[row.id]
                local state = action.state and action.state()
                local label = cmd[3] or action.label
                local group = groups[row.group]
                group[#group + 1] = { cmd[1], cmd[2], label, state and state ~= "" and state or nil }
            end
        end
        return groups
    elseif instance.provider == "bags" and instance.freeSlot == "on" then
        return { unpack(spec.commands), { { "free_slot", "bags" } } }
    end
    if instance.provider == "adaptive_centerpiece" then
        local primary = type(spec.primary) == "function" and spec.primary(sample and sample.data)
        local entries = {}
        if sample and sample.data and sample.data.navigation then
            entries[1], entries[2] = { "nav_stop", "launcher" }, { "nav_recalc", "location" }
        end
        if primary and primary ~= "details" then entries[#entries + 1] = { primary, "launcher" } end
        if primary ~= "map" then entries[#entries + 1] = { "map", "location" } end
        if primary ~= "search" then entries[#entries + 1] = { "search", "location" } end
        return { entries }
    end
    return spec and spec.commands or {}
end

function D.InteractionSpec(instance)
    if instance.dungeon and instance.provider == "zone" then return D.providers.dungeon.interaction end
    local provider = D.providers[instance.provider]
    return provider and provider.interaction
end

function D.Actions(instance)
    local spec = D.InteractionSpec(instance)
    if not spec then return end
    if spec.primary == "destination" then return (D.Launchers[instance.destination] or D.Launchers.settings).actions end
    if instance.provider == "hearthstone" and instance.itemID and instance.itemID ~= 6948 then return D.TravelReadoutActions end
    return spec.actions
end
D.TravelReadoutActions = { "details", "bags", "use_item" }

function D.ActionInfo(id) return actions[id] end

function D.ResolveClick(instance, button, sample)
    local spec = D.InteractionSpec(instance)
    if not spec then return end
    local list = D.Actions(instance)
    local primary = type(spec.primary) == "function" and spec.primary(sample and sample.data) or spec.primary
    if instance.provider == "hearthstone" and instance.itemID and instance.itemID ~= 6948 then primary = "details" end
    return (button == "RightButton" and instance.rightClick or button ~= "RightButton" and instance.leftClick)
        or (button == "RightButton" and (spec.right or "menu")) or (spec.primary == "destination" and list[1])
        or primary or list[1]
end

function D.CheckedAction(instance, id)
    if id == "default" or id == "none" or id == "menu" then return id end
    for _, allowed in ipairs(D.Actions(instance) or {}) do if id == allowed then return id end end
end

function D.Details(cell, review)
    local sample = cell.sample
    local data = sample and sample.status == "ready" and sample.data
    if not data then
        local status = sample and sample.reason
        if status == "no-watched-faction" then return "No watched faction." end
        if status == "no-durable-equipment" then return "No durable equipment." end
        if status == "no-guild" then return "No guild." end
        if status == "travel-item-absent" then return "Travel item is not carried." end
        return cell.fullValue
    end
    local spec = D.InteractionSpec(cell.instance)
    return spec and spec.details and spec.details(cell, data, review) or cell.fullValue
end

function D.Readout(cell, review, compact, expanded)
    local spec = D.InteractionSpec(cell.instance)
    local provider = D.providers[cell.instance.provider]
    if not spec or not spec.readout then return end
    local sample, title = cell.sample, provider.label
    local status = sample and sample.status
    if (provider.source or provider.observe) and status ~= "ready" and (compact or not spec.detailSources) then
        return { title = title, summary = D.Details(cell, review) }
    end
    if compact then
        if provider.id == "money" then
            local copper = sample.data.copper
            return { title = title, primary = Money(copper), primaryCoins = copper, coinStyle = "forged" }
        end
        return { title = title, primary = cell.fullValue }
    end
    return spec.readout(cell, sample and sample.data, review, expanded)
end

-- The visibility decision has no geometry effects. Preserve a slot, readout
-- snapshot and destination identity while a policy makes it less prominent.
local function ContextAlpha(policy, live, relevant)
    if not policy or policy.mode == "never" then return 1 end
    local mode, rest = policy.mode, policy.opacity / 100
    local facts = live.facts or {}
    local presence = R.Experience.Presence
    if mode == "living" then
        return presence.Alpha({ mode = mode, full = 1, quiet = rest, rest = rest, rules = presence.UTILITY }, live)
    end
    if mode == "mouse" or mode == "combat" then
        return presence.Alpha({ mode = mode, full = 1, rest = rest }, live)
    end
    if mode == "rule" and (not policy.rule or #policy.rule.conditions == 0 or presence.Matches(policy.rule, facts)) then return 1 end
    if (mode == "outcombat" and not live.combat)
        or (mode == "dungeon" and (facts.place == "dungeon" or facts.place == "raid"))
        or (mode == "group" and facts.group ~= false)
        or (mode == "relevant" and relevant ~= false) then return 1 end
    return rest
end

function D.ContextAlpha(policy, live, relevant)
    if not policy then return 1 end
    local value
    if live.over then value = policy.hoverOpacity end
    if value == nil and live.combat then value = policy.combatOpacity end
    if value == nil and not live.combat and live.facts and live.facts.resting then value = policy.restOpacity end
    if value ~= nil then return value / 100 end
    return ContextAlpha(policy, live, relevant)
end

function D.InstrumentPresence(bar, instance)
    return instance and (instance.presence or bar and bar.groupPresence and bar.groupPresence[instance.group])
end
