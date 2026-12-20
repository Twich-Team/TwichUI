-- Real pages, synthetic Mage/profile, handler-level input only. No game actions or real SavedVariables.
local R = TwichUI
local params = SIMLAB_PARAMS or {}
local key = params.page or "overview"
-- Settings availability fixtures only: never load or restyle external addons.
if key == "skins" and params.integration then
    C_AddOns.LoadAddOn("TwichUI_Settings")
    local kit, state = R.SettingsKit, params.integration
    local originalState, originalLoaded = kit.AddonState, kit.Loaded
    local targets = { Attune = true, ForeverDungeonJournal = true, WhatsTraining = true, EllesmereUI = true }
    kit.AddonState = function(name) if targets[name] then return state == "absent" and "missing" or "loaded" end; return originalState(name) end
    kit.Loaded = function(name) if targets[name] then return state ~= "absent" end; return originalLoaded(name) end
    if state ~= "absent" then R.S = R.S or {} end
    if state == "disabled" then
        for _, name in ipairs({ "attuneSkin", "foreverDungeonJournalSkin", "whatsTrainingSkin" }) do R:SetEnabled(name, false) end
    end
end
-- Nested rule fixtures need value comparison, including numeric keys; Lab.Digest is intentionally shallow.
local function RuleDigest(value)
    if type(value) ~= "table" then return type(value) .. ":" .. tostring(value) end
    local keys, parts = {}, {}
    for k in pairs(value) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, k in ipairs(keys) do parts[#parts + 1] = RuleDigest(k) .. "=" .. RuleDigest(value[k]) end
    return "{" .. table.concat(parts, ";") .. "}"
end
A_Admin.SetManualClock(GetTime())
Lab.Solo()
if key == "qol" then
    -- Isolated handler/real-frame fixture, not native object detection or combat acceptance.
    Lab.Step("gathering sparkle lifecycle", function()
        local G = R.QoLGathering
        Lab.Check("init", "gathering module loads before settings", true, G ~= nil)
        local originals = { get = C_CVar.GetCVar, set = C_CVar.SetCVar, plate = C_NamePlate.GetNamePlateForUnit,
            object = UnitIsGameObject, exists = UnitExists, guid = UnitGUID, cursor = SetUnitCursorTexture }
        local values = { SoftTargetInteract = "0", SoftTargetNameplateInteract = "0", SoftTargetInteractRange = "10",
            SoftTargetInteractArc = "1", SoftTargetInteractOnlyInRange = "1", SoftTargetIconGameObject = "0" }
        local target = "herb"
        local plate = CreateFrame("Frame", nil, UIParent)
        plate:SetSize(80, 30); plate:SetPoint("CENTER"); plate:Show()
        plate.UnitFrame = CreateFrame("Frame", nil, plate); plate.UnitFrame:SetAlpha(0.8)
        local probes = {}
        C_CVar.GetCVar = function(name) if values[name] then return values[name] end; return originals.get(name) end
        C_CVar.SetCVar = function(name, value)
            if values[name] then values[name] = tostring(value); return true end
            return originals.set(name, value)
        end
        UnitIsGameObject = function(unit) if unit == "softinteract" then return values.SoftTargetInteract ~= "0" end; return originals.object(unit) end
        UnitExists = function(unit) if unit == "softinteract" then return false end; return originals.exists(unit) end
        UnitGUID = function(unit) if unit == "softinteract" then return "GameObject-fixture-" .. target end; return originals.guid(unit) end
        C_NamePlate.GetNamePlateForUnit = function(unit, ...)
            if unit == "softinteract" then return values.SoftTargetNameplateInteract == "1" and plate or nil end
            return originals.plate(unit, ...)
        end
        SetUnitCursorTexture = function(texture, unit, ...)
            if unit ~= "softinteract" then return originals.cursor(texture, unit, ...) end
            if not probes[texture] then probes[texture] = texture.GetTexture end
            texture.GetTexture = function() return target == "herb" and "Interface\\Cursor\\GatherHerbs" or "Interface\\Cursor\\Mine" end
            return true
        end
        R:SetEnabled("qolHerbSparkles", true)
        Lab.Check("state", "herb fixture gets one overlay", 1, G.stats.shown)
        Lab.Check("state", "one reusable effect frame", 1, G.stats.frames)
        Lab.Check("state", "one bounded poll ticker", 1, G.stats.timers)
        target = "ore"; G.Poll()
        Lab.Check("state", "herb choice does not enable ore", 0, G.stats.shown)
        R:SetEnabled("qolOreSparkles", true)
        Lab.Check("state", "ore has its own switch", 1, G.stats.shown)
        R:SetEnabled("qolHerbSparkles", false); R:SetEnabled("qolOreSparkles", false)
        Lab.Check("cleanup", "disabled overlay is hidden", 0, G.stats.shown)
        Lab.Check("cleanup", "disabled ticker is cancelled", 0, G.stats.timers)
        Lab.Check("cleanup", "disabled listeners removed", 0, G.stats.listeners)
        Lab.Check("cleanup", "native targeting restored", "0", values.SoftTargetInteract)
        Lab.Check("cleanup", "native range restored", "10", values.SoftTargetInteractRange)
        Lab.Check("cleanup", "nameplate alpha restored", true, math.abs(plate.UnitFrame:GetAlpha() - 0.8) < 0.001)
        C_CVar.GetCVar, C_CVar.SetCVar, C_NamePlate.GetNamePlateForUnit = originals.get, originals.set, originals.plate
        UnitIsGameObject, UnitExists, UnitGUID, SetUnitCursorTexture = originals.object, originals.exists, originals.guid, originals.cursor
        for texture, getter in pairs(probes) do texture.GetTexture = getter end
        plate:Hide()
    end)
end
UnitClass = function() return "Mage", "MAGE" end
TwichUIDB.ui.settingsWindow = { w = params.narrow and 936 or 1240, h = params.narrow and 660 or 960 }
-- UI contract fixtures only: real integration engines are covered by their dedicated unit tests.
-- These fixtures never call the third-party addon or claim real-addon compatibility.
if params.integration and key == "restedxp" then
    local skin = R.RestedXPSkin
    local state = params.integration
    R:SetEnabled("restedxpSkin", state ~= "disabled")
    skin.Status = function()
        local available = state ~= "absent"
        return { code = state == "disabled" and "off" or available and "active" or key .. "-missing",
            addon = available and "ready" or "missing", loaded = available, integrated = available,
            switchOn = available, conflict = false }
    end
end
if params.data and (key == "ammoCustom" or key == "restockItems") then
    local name, info = C_Item.GetItemNameByID, C_Item.GetItemInfo
    local function Fixture(id)
        if id == 2512 or (id >= 2513 and id <= 2520) or (id >= 17020 and id <= 17028) then
            if params.data == "unavailable" then return nil end
            return "Expedition supplies with an exceptionally long descriptive item name " .. id
        end
        return name and name(id)
    end
    C_Item.GetItemNameByID = Fixture
    C_Item.GetItemInfo = function(id)
        if (id >= 2512 and id <= 2520) or (id >= 17020 and id <= 17028) then return Fixture(id) end
        return info(id)
    end
    if key == "restockItems" then
        R.Restock.ScanBags = function(wanted)
            local counts, unknown = {}, {}
            for id in pairs(wanted) do counts[id] = 7; if params.data == "unavailable" or params.data == "inventory" then unknown[id] = true end end
            return { counts = counts, unknown = unknown }
        end
    end
end
if key == "chatCleanChannels" and params.data then
    R.ChatClean.KnownChannels = function()
        local list = {}
        for i = 1, 6 do
            local id = i == 1 and "zone:2" or "custom:fixture" .. i
            list[i] = { key = id, label = "Expedition community channel with a long descriptive name " .. i,
                joined = i % 2 == 1, number = i, kind = "custom",
                choice = R.ChatClean.Channels()[id] or { on = false } }
        end
        return list
    end
end
Lab.Step("open", function()
    Lab.Check("init", "open settings", true, Lab.Open(key))
    local K, UI = R.SettingsKit, R.SettingsUI
    Lab.Check("construct", "selected page", key, UI.Selected())
    if params.filled and key == "magicInventory" then
        local mi = R.MagicInventory
        mi.SaveRule({ name = "Keep herbs ready for the next adventure", kind = "keep", cats = { "7:9" }, keep = 20, enabled = true })
        mi.SaveRule({ name = "Cloth for the bank", kind = "bank", cats = { "7:5" }, keep = 40, enabled = false })
        local dest = mi.DestNamed("mail", "Crafting materials")
        mi.SaveRule({ name = "Extra materials for my other character", kind = "mail", cats = { "7:7" }, dest = dest, keep = 10, enabled = false })
        Lab.Settle(.3)
    end
    if key == "magicInventory" and params.count then
        local mi = R.MagicInventory
        for _, rule in ipairs(mi.Rules()) do mi.DeleteRule(rule.id) end
        for i = 1, params.count do
            mi.SaveRule({ name = i == 1 and "Expedition supplies for crafting and adventures on another journey" or "Expedition materials " .. i, kind = "bank", flow = i % 2 == 0 and "balance" or "deposit", cats = { "7:5" }, keep = i, enabled = false })
        end
        Lab.Settle(.3)
    end
    for _, page in ipairs(K.NavOrder()) do
        Lab.Say("inventory", page.key, page.name, "rows=" .. #page.rows, "host=" .. tostring(page.def.host ~= nil))
    end
end)
if key == "workshop" and params.editor then
    Lab.Step("Workshop junk safeguards", function()
        local L,P=R.WorkshopLauncher,R.WorkshopJunkSettings
        -- Disposable bag identities; never use, move, mark or sell an item.
        local names={[211527]="Cozy Sleeping Bag",[12037]="Mystery Meat",[2589]="Linen Cloth"}
        local ids={211527,12037,2589}
        local oldInfo=C_Item.GetItemInfo
        C_Item.GetItemInfo=function(id)
            if names[id] then return names[id],nil,1,1,1,"Trade Goods","",1,"",134400,10,7,0,0 end
            return oldInfo(id)
        end
        C_Container.GetContainerNumSlots=function(bag) return bag==0 and #ids or 0 end
        C_Container.GetContainerItemInfo=function(bag,slot)
            if bag==0 and ids[slot] then return {itemID=ids[slot]} end
        end
        local loaded=L.Loaded()
        Lab.Check("interact","never-mark picker opens",true,P.Open())
        Lab.Settle(.2)
        Lab.Check("state","picker keeps Workshop load state",loaded,L.Loaded())
        local f=P.Frame()
        Lab.Check("construct","bag choices are bounded",7,#f.rows)
        Lab.Check("state","bag choices include held items",3,#P.Entries("bags"))
        for _,row in ipairs(f.rows) do
            if row.entry and row.entry.id==211527 then
                Lab.Check("state","sleeping bag cannot lose protection",false,row.action:IsEnabled())
            elseif row.entry and row.entry.id==12037 then
                row.action:Click()
                Lab.Check("interact","bag choice is saved",true,L.JunkIgnored(12037))
            end
        end
        local cursor,clear=GetCursorInfo,ClearCursor
        GetCursorInfo=function() return "item",2589 end
        local cleared=false
        ClearCursor=function() cleared=true end
        f.drop:GetScript("OnReceiveDrag")()
        GetCursorInfo,ClearCursor=cursor,clear
        Lab.Check("interact","drop saves item ID",true,L.JunkIgnored(2589))
        Lab.Check("interact","drop returns cursor item",true,cleared)
        f.ignored:Click()
        Lab.Check("state","ignored list is visible",2,#P.Entries("ignored"))
        f.bags:Click();Lab.Settle(.2)
    end)
end
if key == "workshop" and params.filled then
    Lab.Step("Workshop preference integration", function()
        local K, UI, L = R.SettingsKit, R.SettingsUI, R.WorkshopLauncher
        local v = UI.View("workshop")
        v.taskButtons[1]:Click()
        local load
        for _, row in ipairs(K.pages.workshop.rows) do
            if row:GetName() == "Workshop options" then load = v.rows[row.id].control end
        end
        Lab.Check("construct", "explicit load action exists", true, load ~= nil)
        Lab.Check("state", "fresh Workshop starts experimental and off", false, L.Enabled())
        v.rows.workshopEnabled.control:Click()
        Lab.Settle(.3) -- dependency controls refresh on the settings window's next frame
        Lab.Check("interact", "experimental control enables Workshop", true, L.Enabled())
        Lab.Check("interact", "enabled options action becomes available", true, load:IsEnabled())
        local start = debugprofilestop and debugprofilestop()
        load:Click()
        if start then Lab.Say("timing", "Workshop options load click ms", debugprofilestop() - start) end
        Lab.Settle(.3)
        local w = R.Workshop
        Lab.Check("state", "options action loads Workshop", true, L.Loaded())
        Lab.Check("state", "loading options builds no Workshop window", nil, w.Window.Frame())
        Lab.Check("state", "loading options starts no plan", 0, w.Strategy.Stats().started)
        Lab.Check("state", "loading options starts no scan", false, w.Scan.Busy())
        v.rows.workshopDetailedPrices.control:Click()
        Lab.Check("interact", "price control calls existing preference", true, w.Session.PriceDetail())
        local found
        for i,task in ipairs(v.tasks) do if task[1]=="Crafting & Shopping" then v.taskButtons[i]:Click();found=true;break end end
        Lab.Check("construct","Crafting & Shopping task exists",true,found==true);Lab.Settle(.2)
        local function Pick(id, value)
            v.rows[id].control:Click()
            local menu = rawget(_G, "TwichUISettingsMenu")
            for _, row in ipairs(menu and menu.rows or {}) do
                if row:IsShown() and row.choice and row.choice.value == value then row:Click(); return true end
            end
            return false
        end
        Lab.Check("interact", "cash objective is selectable", true, Pick("workshopObjective", "cash"))
        Lab.Check("state", "objective changes the real planner preference", "cash", w.Session.Objective())
        Lab.Check("interact", "compact Craft is selectable", true, Pick("workshopCompactMode", "craft"))
        Lab.Check("state", "compact mode is saved and applied", "craft", w.Compact.Mode())
        v.rows.workshopUseGuild.control:Click()
        Lab.Check("interact", "guild control uses existing stock preference", true, w.Storage.UseGuild())
        v.rows.workshopProgressNotices.control:Click()
        Lab.Check("interact", "notice control uses existing preference", false, w.Notice.On())
        Lab.Check("state", "preferences keep full window hidden", nil, w.Window.Frame())
        Lab.Check("state", "preferences keep compact window hidden", false, w.Compact.IsShown())
        Lab.Check("state", "unverified progress remains disabled", false, w.Progress.auto)
        local watchEvents,bankEvents=w.Watch.Events(),w.Bank.Events()
        Lab.Check("interact", "experimental disable applies immediately", true, L.SetEnabled(false))
        Lab.Check("state", "disabled Workshop observers stop", "0|0|0", w.Watch.Events().."|"..w.Bank.Events().."|"..w.WorthTip.Events())
        Lab.Check("state", "disabled Workshop cannot reopen", false, L.Load())
        Lab.Check("state", "disable keeps crafting preference", "cash", w.Session.Objective())
        Lab.Check("interact", "experimental re-enable applies immediately", true, L.SetEnabled(true))
        Lab.Check("state", "Workshop observers resume once", watchEvents.."|"..bankEvents, w.Watch.Events().."|"..w.Bank.Events())
        K.ResetPage("workshop"); Lab.Settle(.2)
        Lab.Check("state", "page defaults restore economic objective", "economic", w.Session.Objective())
        Lab.Check("state", "page defaults restore compact Travel", "travel", w.Session.CompactMode())
        Lab.Check("state", "page defaults leave login loading off", false, L.LoadOnLogin())
        Lab.Check("state", "page defaults leave experimental Workshop off", false, L.Enabled())
    end)
end
Lab.Step("disclosures and navigation", function()
    local K, UI, W = R.SettingsKit, R.SettingsUI, R.SettingsWidgets
    local view = assert(UI.View(key))
    local changed = #K.Changed()
    Lab.Check("construct", "fixed heading", true, view.chrome ~= nil and view.chrome:IsShown())
    if view.tabs then
        for _, button in ipairs({ view.tabs:GetChildren() }) do
            if button.text and button.text.GetStringWidth then
                Lab.Check("construct", "tab label fits " .. button.text:GetText(), true,
                    button.text:GetStringWidth() <= button.text:GetWidth() + .1)
            end
        end
    end
    if view.taskButtons then
        for i, button in ipairs(view.taskButtons) do
            button:Click()
            Lab.Check("interact", "task choice " .. i, view.tasks[i][1], view.task)
            Lab.Check("construct", "task label fits " .. i, true, button.text:GetStringWidth() <= button.text:GetWidth() + .1)
        end
        view.taskButtons[1]:Click()
    end
    local companion = R.SettingsCompanion
    if companion and companion.Supports(key) then
        UI.Layout(view)
        Lab.Check("state", "isolated companion", key, companion.Active())
        view.sampleButton:Click()
        Lab.Check("state", "sample dismissed", nil, companion.Active())
        view.sampleButton:Click()
        Lab.Check("state", "sample restored", key, companion.Active())
        local hits = companion.Hits()
        local hit = hits and (hits.title or hits.panel)
        if hit then
            hit:Click()
            Lab.Check("interact", "sample opens its appearance page", true, UI.Selected() == "notificationsLook" or UI.Selected() == "chronicleLook" or UI.Selected() == "navigationLook" or UI.Selected() == "healerWatch")
            UI.Navigate(key)
        end
    end
    for _, section in ipairs(view.sections) do
        if section.toggle then
            local initial = section.expanded
            section.toggle:Click()
            Lab.Check("interact", "disclosure opens " .. section.id, not initial, section.expanded)
            section.toggle:Click()
            Lab.Check("interact", "disclosure restores " .. section.id, initial, section.expanded)
            local target = section.rows[1]
            if target then
                UI.Navigate(key, target.row.id)
                Lab.Check("interact", "direct reveal " .. target.row.id, true, section.expanded)
                section.expanded = initial
            end
        end
    end
    for _, row in ipairs(K.pages[key].rows) do
        local v = view.rows[row.id]
        if v and row.kind == "dropdown" and row:Shown() and row:Enabled() then
            UI.Navigate(key, row.id)
            v.control:Click()
            Lab.Check("interact", "dropdown opens " .. row.id, true, W.MenuShown())
            W.CloseMenu()
            Lab.Check("interact", "dropdown closes " .. row.id, false, W.MenuShown())
            break
        end
    end
    local result = R.SettingsSearch.Run(K.pages[key].name)[1]
    Lab.Check("construct", "page searchable", true, result ~= nil)
    UI.SetQuery("zzzznoexistingfeaturezzzz")
    if companion then Lab.Check("state", "search hides companion", nil, companion.Active()) end
    Lab.Check("interact", "empty search", 0, #R.SettingsSearch.Run("zzzznoexistingfeaturezzzz"))
    UI.SetQuery("")
    UI.Navigate(key)
    local drawn = UI.Stats().drawn
    UI.Close(); UI.Open(key)
    Lab.Check("construct", "reopening reuses page", view, UI.View(key))
    Lab.Check("construct", "no extra page", drawn, UI.Stats().drawn)
    Lab.Check("state", "navigation preserves settings", changed, #K.Changed())
    -- Restore the initial disclosure pose for screenshots; search can reveal a folded row.
    for _, section in ipairs(view.sections) do
        if section.collapsible then section.expanded = false end
    end
    UI.Layout(view)
    local scroll = view.frame:GetParent():GetParent()
    scroll:SetVerticalScroll(0)
    if key == "worldMapPlaces" then
        local prefs = R.MapExplorePrefs
        local before = prefs.Get("caves")
        local row = K.rowsById.mapExploreCaves
        row.setting:SetValue(not before); Lab.Settle(.1)
        Lab.Check("interact", "place layer binding", not before, prefs.Get("caves"))
        row.setting:SetValue(before); Lab.Settle(.1)
        Lab.Check("state", "place choices restored", before, prefs.Get("caves"))
        if params.data == "empty" then R.MapExploreData = nil end
        if params.data == "on" then R:SetEnabled("mapExplore", true) end
        if params.data == "advanced" or params.data == "empty" then
            for _, sec in ipairs(view.sections) do if sec.collapsible then sec.toggle:Click() end end
        end
        UI.Layout(view)
    elseif key == "skins" then
        for _, name in ipairs({ "attuneSkin", "foreverDungeonJournalSkin", "whatsTrainingSkin" }) do
            local row = K.switchRows[name]
            if params.integration == "absent" then
                Lab.Check("state", name .. " unavailable", false, row:Enabled())
            elseif params.integration then
                local before = row.setting:GetValue()
                row.setting:SetValue(not before); Lab.Settle(.1)
                Lab.Check("interact", name .. " saved preference", not before, R:Enabled(name))
                row.setting:SetValue(before); Lab.Settle(.1)
            end
        end
        UI.Layout(view)
    end
    if key == "auction" then
        for _, switch in ipairs({ "auctionPosting", "mailGoldSummary" }) do
            local row = K.switchRows[switch]
            local control = view.rows[row.id].control
            local value = R:Enabled(switch)
            control:Click(); Lab.Settle(.1)
            Lab.Check("interact", switch .. " toggles independently", not value, R:Enabled(switch))
            control:Click(); Lab.Settle(.1)
            Lab.Check("state", switch .. " restored", value, R:Enabled(switch))
        end
        -- Settings only: no auction window, scan or transaction action is invoked.
        if params.data == "off" then
            K.switchRows.auctionPosting.setting:SetValue(false)
            K.switchRows.mailGoldSummary.setting:SetValue(false)
        end
        for _, section in ipairs(view.sections) do
            if section.collapsible and params.data == "advanced" then section.toggle:Click(); Lab.Settle(.1) end
        end
        Lab.Check("construct", "two independent auction cards", true, view.sections[1].isCard and view.sections[2].isCard)
        UI.Layout(view)
        if params.narrow and params.data == "advanced" then
            scroll:SetVerticalScroll(120); Lab.Settle(.1)
            Lab.Check("interact", "auction details scroll within viewport", true, scroll:GetVerticalScroll() > 0)
        end
    end
    if key == "overview" then
        local hero = view.hero
        hero.find:SetText("zzzznoexistingfeaturezzzz")
        Lab.Settle(.1)
        Lab.Check("interact", "local no-result search", true, hero.empty:IsShown())
        hero.find:SetText("reminders")
        Lab.Settle(.1)
        local shown = 0
        for _, cell in ipairs(hero.grid) do if cell:IsShown() then shown = shown + 1 end end
        Lab.Check("interact", "local feature search", 1, shown)
        hero.find:SetText("")
        Lab.Settle(.1)
        hero.all:Click()
        Lab.Check("interact", "all features", "explore", hero.shown)
        hero.all:Click()
        Lab.Check("interact", "back home", "home", hero.shown)
        for _, mode in ipairs({ "appearance", "changed" }) do
            hero.views[mode]:Click()
            Lab.Check("interact", "home action " .. mode, mode, hero.shown)
        end
        hero.shown = "home"
        UI.Layout(view)
        Lab.Check("state", "Home actions preserve settings", changed, #K.Changed())
        scroll:SetVerticalScroll(0)
    end
    if view.taskButtons then view.taskButtons[1]:Click() end
    if params.task and view.taskButtons and view.taskButtons[params.task] then view.taskButtons[params.task]:Click() end
    if key == "magicInventory" then
        local page = R.MagicInventoryPage
        for _, task in ipairs({ "destinations", "guild", "protected", "rules" }) do
            Lab.Check("interact", "inventory task " .. task, true, page.SetTask(task)); Lab.Settle(.1)
            Lab.Check("state", "inventory selected task", task, page.Task())
        end
        if params.task then page.SetTask(({ "rules", "destinations", "guild", "protected" })[params.task] or "rules"); Lab.Settle(.2) end
        if params.editor then
            if params.editor == "existing" then
                R.MagicInventory.SaveRule({ name = "Bank supply rule", kind = "bank", flow = "balance", keep = 5, include = { [2589] = true }, exclude = { [2447] = true }, enabled = false })
                Lab.Settle(.2)
                page.Control("rule" .. #R.MagicInventory.Rules() .. "edit"):Click()
            else page.NewFromTemplate("cloth") end
            Lab.Settle(.2)
            if params.task == 5 then
                local draft = page.Editing(); draft.name = "Bank supply rule"; draft.kind = "bank"; draft.dest = nil; draft.flow = "balance"; draft.keep = 5
                draft.include = { [2589] = true }
                local originalFacts = R.MagicInventory.ItemFacts
                R.MagicInventory.ItemFacts = function(id)
                    local facts = originalFacts(id)
                    if id ~= 2589 and id ~= 2447 then return facts end
                    local copy = {}; for k, v in pairs(facts or {}) do copy[k] = v end
                    copy.id, copy.name, copy.icon = id, (params.data == "include" or params.data == "long") and "Linen Cloth for expedition supplies with a very long descriptive item name" or "Linen Cloth", R.PATH .. [[media\npcs\cloth-bolts]]
                    if id == 2447 then copy.name, copy.icon = "Peacebloom", R.PATH .. [[media\icons\magicReagents-small]] end
                    return copy
                end
                page.QueueRefresh(); Lab.Settle(.2)
            end
            local draft, mi = page.Editing(), R.MagicInventory
            local actions = UI.View(key).hostFooter
            Lab.Check("construct", "rule actions are outside the scrolling form", false, actions:GetParent() == view.frame)
            Lab.Check("construct", "the page reset is absent", nil, view.reset)
            local footerBottom = actions:GetBottom()
            local beforeScroll = scroll:GetVerticalScroll()
            scroll:SetVerticalScroll(scroll:GetVerticalScrollRange()); Lab.Settle(.1)
            Lab.Check("state", "the rule form scrolls", true, scroll:GetVerticalScroll() > 0)
            Lab.Check("state", "rule footer stays in place", footerBottom, actions:GetBottom())
            Lab.Check("construct", "the form stops above the footer", true, scroll:GetBottom() >= actions:GetTop())
            Lab.Check("state", "Save stays visible while scrolling", true, page.Control("eSave"):IsVisible())
            scroll:SetVerticalScroll(beforeScroll); Lab.Settle(.1)
            local saved = RuleDigest(mi.Rules())
            local kind, flow, dest, keep = draft.kind, draft.flow, draft.dest, draft.keep
            for _, choice in ipairs(mi.KIND_ORDER) do
                page.Control("destinationChoice" .. choice):Click(); Lab.Settle(.1)
                Lab.Check("interact", "destination choice " .. choice, choice, draft.kind)
                if mi.HAS_FLOW[choice] then
                    for _, direction in ipairs(mi.FLOW_ORDER) do
                        page.Control("flowChoice" .. direction):Click(); Lab.Settle(.1)
                        Lab.Check("interact", choice .. " movement " .. direction, direction, draft.flow)
                    end
                else
                    Lab.Check("state", choice .. " hides movement", true, page.Control("noFlow"):IsShown())
                end
            end
            draft.kind, draft.flow, draft.dest, draft.keep = kind, flow, dest, keep
            page.QueueRefresh(); Lab.Settle(.1)
            page.Control("keepPlus"):Click(); Lab.Settle(.1)
            Lab.Check("interact", "keep stepper", keep + 1, draft.keep)
            page.Control("keepMinus"):Click(); Lab.Settle(.1)
            Lab.Check("state", "keep restored", keep, draft.keep)
            Lab.Check("construct", "banner owns its headline", page.Control("summaryBanner"), page.Control("builderSummary"):GetParent())
            Lab.Check("construct", "readiness owns its label", page.Control("reviewStatusFace"), page.Control("builderReady"):GetParent())
            if params.task == 5 then
                Lab.Check("state", "named item is visible", true, page.Control("selectedIncludename"):GetText():find("Linen Cloth", 1, true) ~= nil)
                page.Control("selectedIncluderemove"):Click(); Lab.Settle(.1)
                Lab.Check("interact", "remove selected item from draft", nil, next(draft.include))
                draft.include[2589] = true; page.QueueRefresh(); Lab.Settle(.1)
            end
            Lab.Check("state", "builder choices never write saved rules", saved, RuleDigest(mi.Rules()))
            if params.narrow then scroll:SetVerticalScroll(36); Lab.Settle(.1) end
            local builderHeight, parentScroll = page.Height(), scroll:GetVerticalScroll()
            page.Control("moreItemFilters"):Click(); Lab.Settle(.2)
            Lab.Check("construct", "focused filter editor opens", true, page.Control("filterEditor"):IsShown())
            Lab.Check("state", "filters do not expand builder", builderHeight, page.Height())
            local qualityArt, qualityCount = {}, 0
            for i = 1, 6 do qualityArt[page.Control("e1q" .. i .. "art").tex:GetTexture()] = true end
            for _ in pairs(qualityArt) do qualityCount = qualityCount + 1 end
            Lab.Check("state", "six distinct quality illustrations", 6, qualityCount)
            local inclusions, exclusions = RuleDigest(draft.include), RuleDigest(draft.exclude)
            local originalQuality, originalEquip, originalBind, originalCats = {}, draft.equip, draft.bind, {}
            for q, v in pairs(draft.qualities) do originalQuality[q] = v end
            for i, cat in ipairs(draft.cats) do originalCats[i] = cat end
            page.Control("e1q1"):Click(); Lab.Settle(.1)
            page.Control("e1q5"):Click(); page.Control("e1q6"):Click(); Lab.Settle(.2)
            Lab.Check("interact", "multiple qualities selected", true, draft.qualities[3] and draft.qualities[4])
            Lab.Check("state", "filter editing stays open", true, page.Control("filterEditor"):IsShown())
            page.Control("e1eq2"):Click(); page.Control("e1b2"):Click(); Lab.Settle(.2)
            Lab.Check("state", "exclusive equipment value", "equipment", draft.equip)
            Lab.Check("state", "exclusive binding value", "boe", draft.bind)
            page.Control("e1q1"):Click(); Lab.Settle(.1)
            Lab.Check("interact", "Any quality clears quality only", true, next(draft.qualities) == nil and draft.equip == "equipment" and draft.bind == "boe")
            page.Control("e1q5"):Click(); page.Control("e1q6"):Click(); page.Control("e1eq3"):Click(); page.Control("e1b3"):Click(); Lab.Settle(.2)
            Lab.Check("state", "quality selection has a check indicator", true, page.Control("e1q5mark"):IsShown())
            Lab.Check("state", "main card summarizes filters", true, page.Control("activeItemFilters"):GetText():find("Rare", 1, true) ~= nil)
            page.Control("filterTabcategories"):Click(); Lab.Settle(.2)
            local selectedCats = RuleDigest(draft.cats)
            local search = page.Control("filterCategorySearch")
            search:SetText("zzzznoexistingcategory"); Lab.Settle(.1)
            Lab.Check("interact", "category search has empty feedback", true, page.Control("filterNoCategories"):IsShown())
            Lab.Check("state", "category search preserves choices", selectedCats, RuleDigest(draft.cats))
            search:SetText(""); Lab.Settle(.1)
            page.Control("e1cat1"):Click(); Lab.Settle(.1)
            Lab.Check("interact", "category tile updates draft", true, selectedCats ~= RuleDigest(draft.cats))
            page.Control("e1cat1"):Click(); Lab.Settle(.1)
            Lab.Check("state", "category toggling restores choices", selectedCats, RuleDigest(draft.cats))
            Lab.Check("construct", "category list can scroll", true, page.Control("filterScroll"):GetVerticalScrollRange() > 0)
            page.Control("filterTabinclude"):Click(); Lab.Settle(.1)
            Lab.Check("state", "filter changes preserve explicit inclusions", inclusions, RuleDigest(draft.include))
            Lab.Check("state", "filter changes preserve explicit exclusions", exclusions, RuleDigest(draft.exclude))
            page.Control("filterDone"):Click(); Lab.Settle(.2)
            Lab.Check("interact", "Done returns to builder", false, page.Control("filterEditor"):IsShown())
            Lab.Check("state", "Done restores parent position", parentScroll, scroll:GetVerticalScroll())
            Lab.Check("state", "filter changes are unsaved", saved, RuleDigest(mi.Rules()))
            local beforeShortcut = RuleDigest(draft)
            page.Control("quickCategory3"):Click(); Lab.Settle(.1)
            Lab.Check("interact", "equipment shortcut opens focused editor", true, page.Control("filterEditor"):IsShown())
            Lab.Check("state", "shortcut never changes criteria", beforeShortcut, RuleDigest(draft))
            page.Control("filterDone"):Click(); Lab.Settle(.1)
            page.OpenItemFilters("filters"); Lab.Settle(.1)
            TwichUISettingsEsc:Hide(); Lab.Settle(.1)
            Lab.Check("interact", "Escape closes filters before settings", true, UI.IsShown() and not page.Control("filterEditor"):IsShown() and page.Editing() ~= nil)
            if params.data ~= "active" and params.data ~= "filters" and params.data ~= "hover" and params.data ~= "advanced" then
                draft.qualities, draft.equip, draft.bind, draft.cats = originalQuality, originalEquip, originalBind, originalCats
                page.QueueRefresh(); Lab.Settle(.1)
            end
            -- Save/Cancel/reopen through actual builder controls, with disposable rules only.
            local oldId = draft.id
            page.OpenItemFilters("filters"); Lab.Settle(.1)
            page.Control("filterSaveRule"):Click(); Lab.Settle(.2)
            Lab.Check("interact", "filter Save delegates to rule Save", nil, page.Editing())
            Lab.Check("state", "the rule footer hides on the list", false, actions:IsShown())
            local savedRule = oldId and mi.Rule(oldId) or mi.Rules()[#mi.Rules()]
            local index
            for i, rule in ipairs(mi.Rules()) do if rule.id == savedRule.id then index = i end end
            page.Control("rule" .. index .. "edit"):Click(); Lab.Settle(.2)
            Lab.Check("state", "saved filters round trip", RuleDigest(savedRule), RuleDigest(page.Editing()))
            local persisted = RuleDigest(mi.Rules())
            page.OpenItemFilters("filters"); Lab.Settle(.1)
            page.Control("e1q1"):Click(); page.Control("e1eq1"):Click(); Lab.Settle(.1)
            page.Control("filterCancelRule"):Click(); Lab.Settle(.2)
            Lab.Check("state", "Cancel discards filter draft", persisted, RuleDigest(mi.Rules()))
            page.Control("rule" .. index .. "edit"):Click(); Lab.Settle(.2)
            Lab.Check("state", "reopen after Cancel retains saved criteria", RuleDigest(savedRule), RuleDigest(page.Editing()))
            if params.categories or params.data == "categories" or params.data == "families" then page.OpenItemFilters("categories")
            elseif params.data == "include" or params.data == "popup" then page.OpenItemFilters("include")
            elseif params.data == "filters" or params.data == "hover" or params.data == "advanced" then page.OpenItemFilters("filters") end
            Lab.Settle(.2)
            if params.data == "families" then
                local inner = page.Control("filterScroll")
                inner:SetVerticalScroll(math.min(176, inner:GetVerticalScrollRange())); Lab.Settle(.1)
                Lab.Check("state", "category families remain scrollable", true, inner:GetVerticalScroll() > 0)
            end
            if params.narrow and params.data == "advanced" then
                local inner = page.Control("filterScroll")
                inner:SetVerticalScroll(inner:GetVerticalScrollRange()); Lab.Settle(.1)
                Lab.Check("interact", "narrow filter contents scroll", true, inner:GetVerticalScroll() > 0)
                Lab.Check("state", "narrow filter end matches active content", inner.content:GetHeight() - inner:GetHeight(), inner:GetVerticalScroll())
            end
            if params.data == "popup" then
                page.Control("e1incPick"):Click(); Lab.Settle(.2)
                Lab.Check("interact", "bag picker opens from filters", true, mi.Picker.IsShown())
                Lab.Check("state", "Escape defers to bag picker", false, TwichUISettingsEsc:IsShown())
            end
            if params.data == "hover" then local b = page.Control("e1q5"); local enter = b:GetScript("OnEnter"); if enter then enter(b) end end

        end
    elseif params.editor and key == "chatCleanRules" then
        R.ChatCleanRulesPage.Open(nil)
        local editor = R.ChatCleanRulesPage.Frame()
        for _, mode in ipairs({ "contains", "wildcard", "pattern" }) do
            editor.mode.onPick(mode); Lab.Settle(.1)
            Lab.Say("match geometry", mode, "textTop=" .. tostring(editor.modeHelp:GetTop()), "regionBottom=" .. tostring(editor.modeHelp:GetBottom()),
                "textHeight=" .. tostring(editor.modeHelp:GetStringHeight()), "fieldTop=" .. tostring(editor.name:GetTop()))
            Lab.Check("construct", "match help clears name field " .. mode, true,
                editor.modeHelp:GetTop() - editor.modeHelp:GetStringHeight() >= editor.name:GetTop() + 5)
        end
        editor.mode.onPick(params.editor == "pattern" and "pattern" or "contains")
    elseif params.editor and key == "hazardRules" then R.HazardRulesPage.Open(nil)
    elseif params.editor and key == "barGlowsSpells" then R.BarGlowsSpellsPage.Edit("missingBuff", nil, "All missing buffs") end
    -- Let queued search reveals and their finite highlight settle before the screenshot's top pose.
    Lab.Settle(2.6)
    scroll:SetVerticalScroll(0)
    Lab.Settle(.2)
    if params.search then
        UI.Frame().craftElements.search:SetText("sound")
        Lab.Settle(.3)
        Lab.Check("interact", "search field drives results", false, UI.IsPageActive(key))
    end
end)
-- Focused hosted-page exercises use disposable settings and never open a merchant or move items.
if key == "ammoCustom" or key == "restockItems" or key == "chatCleanChannels" then
    Lab.Step("hosted editor", function()
        local page = key == "ammoCustom" and R.AmmoItemsPage or key == "restockItems" and R.RestockItemsPage or R.ChatCleanChannelsPage
        local frame = page.Frame()
        Lab.Check("construct", "host visible", true, frame:IsShown())
        Lab.Check("construct", "list and scroll exist", true, frame.content ~= nil and frame.scroll ~= nil)
        if key == "ammoCustom" then
            local ok = page.AddFromText("2512")
            Lab.Check("interact", "register ammunition", true, ok == true)
            Lab.Settle(.3)
            Lab.Check("state", "registration exists", true, R.AmmoItems.Entry(2512) ~= nil)
            for _, row in ipairs({ frame.content:GetChildren() }) do
                if row.id == 2512 then row.kind.onPick("bullet") end
            end
            Lab.Check("state", "classification saved", "bullet", R.AmmoItems.Entry(2512).kind)
            for id = 2513, 2520 do R.AmmoItems.Add(id, "arrow") end
            page.Refresh(); Lab.Settle(.2)
            Lab.Check("state", "long ammunition list scrolls", true, frame.scroll:GetVerticalScrollRange() > 0)
            if params.data ~= "stress" then for id = 2513, 2520 do R.AmmoItems.Remove(id) end end
            if not params.filled then R.AmmoItems.Remove(2512); page.Say("") end
        elseif key == "restockItems" then
            local ok = page.AddFromText("17020")
            Lab.Check("interact", "add restock item", true, ok == true)
            Lab.Settle(.3)
            Lab.Check("state", "restock item exists", true, R.Restock.Rule(17020) ~= nil)
            for _, row in ipairs({ frame.content:GetChildren() }) do
                if row.id == 17020 and row.target then row.target:ClearFocus() end
            end
            for _, row in ipairs({ frame.content:GetChildren() }) do
                if row.id == 17020 and row.target then
                    row.target:SetFocus(); row.target:SetText("45"); row.target:ClearFocus()
                end
            end
            Lab.Check("state", "target saved", 45, R.Restock.Rule(17020).target)
            for _, row in ipairs({ frame.content:GetChildren() }) do
                if row.id == 17020 and row.target then
                    row.target:SetFocus(); row.target:SetText("0"); row.target:ClearFocus()
                    Lab.Check("interact", "invalid field restored", "45", row.target:GetText())
                end
            end
            Lab.Check("state", "invalid target refused", false, R.Restock.SetTarget(17020, 0))
            for id = 17021, 17028 do R.Restock.Add(id) end
            page.Refresh(); Lab.Settle(.2)
            Lab.Check("state", "long restock list scrolls", true, frame.scroll:GetVerticalScrollRange() > 0)
            if params.data ~= "stress" then for id = 17021, 17028 do R.Restock.Remove(id) end end
            if not params.filled then R.Restock.Remove(17020); page.Say("") end
        else
            local known = R.ChatClean.KnownChannels
            R.ChatClean.KnownChannels = function() return {} end
            page.Refresh()
            Lab.Check("state", "empty channels explained", true, frame.empty:IsShown())
            R.ChatClean.KnownChannels = known
            page.Refresh()
            local ok = R.ChatClean.SetChannel("zone:2", "on", true, "Trade")
            Lab.Check("interact", "enable channel", true, ok == true)
            Lab.Check("state", "channel choice saved", true, R.ChatClean.Channels()["zone:2"].on)
            Lab.Check("interact", "change filter", true, R.ChatClean.SetChannel("zone:2", "spam", false, "Trade"))
            Lab.Check("state", "filter choice saved", false, R.ChatClean.Channels()["zone:2"].spam)
            Lab.Settle(.3)
            for _, row in ipairs({ frame.content:GetChildren() }) do
                if row.ch and row.ch.key == "zone:2" then row.cats.spam:Click() end
            end
            Lab.Check("interact", "filter control changes choice", true, R.ChatClean.Channels()["zone:2"].spam)
            R.ChatClean.KnownChannels = function()
                local result = {}
                for i = 1, 5 do
                    result[i] = { key = "custom:fixture" .. i, label = "Channel " .. i, joined = true, choice = { on = true } }
                end
                return result
            end
            page.Refresh(); Lab.Settle(.2)
            Lab.Check("state", "long channel list scrolls", true, frame.scroll:GetVerticalScrollRange() > 0)
            R.ChatClean.KnownChannels = params.data == "empty" and function() return {} end or known
            page.Refresh()
        end
        Lab.Settle(.3)
        for _, row in ipairs({ frame.content:GetChildren() }) do
            if params.data == "inventory" and key == "restockItems" and row.id == 17020 then
                Lab.Check("state", "unknown inventory never shown as zero", true, row.status:GetText():find("Couldn't count", 1, true) ~= nil)
            end
            if row.name and row.status and row:IsShown() then
                Lab.Check("construct", "name clears status", true, row.name:GetBottom() >= row.status:GetTop())
            end
        end
        frame.scroll:SetVerticalScroll(frame.scroll:GetVerticalScrollRange() or 0)
        Lab.Check("interact", "scroll remains in range", true, (frame.scroll:GetVerticalScroll() or 0) >= 0)
        frame.scroll:SetVerticalScroll(0)
        R.SettingsUI.Navigate("overview")
        Lab.Check("state", "host hidden on navigation", false, frame:IsVisible())
        R.SettingsUI.Navigate(key)
        Lab.Settle(.3)
        Lab.Check("state", "host reopens", true, frame:IsShown())
        if params.filled and params.editor then
            for _, row in ipairs({ frame.content:GetChildren() }) do
                if key == "ammoCustom" and row.id == 2512 then
                    row.kind:Click()
                    Lab.Check("interact", "classification menu opens", true, R.SettingsWidgets.MenuShown())
                elseif key == "restockItems" and row.id == 17020 then
                    row.target:SetFocus()
                    Lab.Check("interact", "quantity field focused", true, row.target:HasFocus())
                end
            end
        end
    end)
end
if key == "statWeights" then
    Lab.Step("stat group browsing", function()
        local GW = R.GearWindow
        local frame = GW.Frame()
        local parts = GW.Parts()
        local function ClickIt(control) control:Click() Lab.Settle(.1) end
        Lab.Check("construct", "a card for each talent tree", true, #parts.trees >= 2 and parts.trees[1]:IsShown())
        Lab.Check("construct", "stat group buttons", true, frame.filters ~= nil and #frame.filters > 2)
        ClickIt(frame.modeWeights)
        local filter = frame.filters[2]
        ClickIt(filter)
        local shown = 0
        for _, group in ipairs(parts.groups) do if group.box:IsShown() then shown = shown + 1 end end
        Lab.Check("interact", "one group's card is shown", 1, shown)
        ClickIt(frame.filters[1])
        shown = 0
        for _, group in ipairs(parts.groups) do if group.box:IsShown() then shown = shown + 1 end end
        Lab.Check("interact", "all groups restored", #parts.groups, shown)
        ClickIt(frame.modePriority)
        Lab.Check("construct", "a card for each ranked stat", true, parts.ranked[1] ~= nil and parts.ranked[1]:IsShown())
        Lab.Check("construct", "the unranked stats can be dragged in", true, next(parts.chips) ~= nil)
        local class = UnitClass
        UnitClass = function() return "Unsupported", "UNSUPPORTED" end
        GW:Refresh()
        Lab.Check("state", "unsupported class explained", true, frame.noClass:IsShown())
        UnitClass = class
        GW:Refresh()
        Lab.Check("state", "class controls restored", false, frame.noClass:IsShown())
        if params.editor then ClickIt(frame.modeWeights); ClickIt(frame.filters[1]) end   -- the weights pose: every group's card
    end)
end
if key == "restedxp" then
    Lab.Step("integration preferences", function()
        local skin = R.RestedXPSkin
        local style = skin.Style or skin.Text
        local property = "lineSpacing"
        local before = style.Get(property)
        style.Set(property, before + 1)
        Lab.Check("state", "appearance preference saved", before + 1, style.Get(property))
        style.Set(property, before)
        Lab.Check("state", "preference restored", before, style.Get(property))
        local view = R.SettingsUI.View(key)
        local status
        for _, row in ipairs(R.SettingsKit.pages[key].rows) do
            if row.kind == "status" and row:GetName():find("availability", 1, true) then status = row end
        end
        Lab.Check("construct", "integration status row", true, status ~= nil)
        if params.integration then
            Lab.Check("state", "availability is accurate", params.integration ~= "absent" and "Loaded" or "Not installed", status.value())
        end
        R.SettingsUI.Navigate("overview")
        R.SettingsUI.Navigate(key)
        Lab.Check("state", "navigation reuses integration page", view, R.SettingsUI.View(key))
        if params.editor then
            for _, row in ipairs(R.SettingsKit.pages[key].rows) do
                if row.kind == "dropdown" and row:Enabled() then
                    R.SettingsUI.Navigate(key, row.id)
                    view.rows[row.id].control:Click()
                    Lab.Check("interact", "appearance menu opens", true, R.SettingsWidgets.MenuShown())
                    break
                end
            end
        end
    end)
end
if key == "magicInventory" and not params.editor then
    Lab.Step("rule search and draft safety", function()
        local page, mi = R.MagicInventoryPage, R.MagicInventory
        local before = RuleDigest(mi.Rules())
        for i, rule in ipairs(mi.Rules()) do
            if not mi.Problem(rule, false) then
                local enabled = rule.enabled
                page.Control("rule" .. i .. "on"):Click(); Lab.Settle(.1)
                Lab.Check("interact", "crafted rule switch writes canonical setting", not enabled, mi.Rule(rule.id).enabled)
                page.Control("rule" .. i .. "on"):Click(); Lab.Settle(.1)
                Lab.Check("state", "crafted rule switch restores saved value", before, RuleDigest(mi.Rules()))
                break
            end
        end
        for i = 1, #mi.Rules() do
            local label, badge = page.Control("rule" .. i .. "action"), page.Control("rule" .. i .. "actionbadge")
            Lab.Check("construct", "behavior text above badge " .. i, badge, label:GetParent())
            Lab.Check("construct", "behavior label visible " .. i, true, label:IsShown() and label:GetText() ~= "")
            Lab.Check("construct", "compact row height " .. i, true, page.Control("tr" .. i):GetHeight() <= 70)
        end
        if params.count and params.count > 0 then
            local title = page.Control("rule1name")
            Lab.Check("construct", "long name fits row", true, title:GetStringHeight() <= title:GetHeight() + .1)
        end
        local find = page.Control("findRule")
        find:SetText("zzzznoexistingrule"); Lab.Settle(.3)
        Lab.Check("interact", "search empty feedback", true, page.Control("listNone"):IsShown())
        find:SetText(""); Lab.Settle(.3)
        local filter = page.Control("ruleFilter")
        filter.onPick("enabled"); Lab.Settle(.3)
        filter.onPick("all"); Lab.Settle(.3)
        if #mi.Rules() > 0 then
            find:SetText(mi.Rules()[1].name); Lab.Settle(.3)
            page.StartRuleDrag(page.Control("tr1"))
            Lab.Check("state", "filtered reordering refused", false, page.Drag.Active())
            find:SetText(""); Lab.Settle(.3)
        end
        Lab.Check("state", "search and filter preserve priority", before, RuleDigest(mi.Rules()))
        page.NewFromTemplate("custom"); Lab.Settle(.3)
        page.Control("eName"):SetText("Unsaved draft")
        page.Control("eCancel"):Click(); Lab.Settle(.3)
        Lab.Check("state", "cancel is transactional", before, RuleDigest(mi.Rules()))
        if #mi.Rules() > 0 and params.categories then
            page.Control("rule1edit"):Click(); Lab.Settle(.2)
            page.Control("eCancel"):Click(); Lab.Settle(.2)
            page.Control("rule1more"):Click(); Lab.Settle(.2)
            Lab.Check("interact", "rule context menu opens", true, R.SettingsWidgets.MenuShown())
        end
        if #mi.Rules() > 0 and params.data == "drag" then
            local row = page.Control("tr1")
            local scale = row:GetEffectiveScale()
            -- Deterministic cursor coordinates for the drag handler; this is not native pointer injection.
            GetCursorPosition = function() return (row:GetLeft() + 30) * scale, (row:GetTop() - 20) * scale end
            page.StartRuleDrag(row); Lab.Settle(.1)
            Lab.Check("interact", "unfiltered drag starts", true, page.Drag.Active())
            Lab.Check("state", "drag picture does not reorder", before, RuleDigest(mi.Rules()))
        end
    end)
end
if (key == "worldMapPlaces" and (params.data == "advanced" or params.data == "empty")) or (key == "skins" and params.data == "bottom") then
    Lab.Step("remaining page detail viewport", function()
        local view = R.SettingsUI.View(key)
        local scroll = view.frame:GetParent():GetParent()
        local section = view.sections[key == "worldMapPlaces" and 3 or #view.sections].card
        scroll:SetVerticalScroll(math.max(0, scroll:GetTop() - section:GetTop() + scroll:GetVerticalScroll()))
        Lab.Settle(.1)
        Lab.Check("state", "detail section accessible", true, section:IsShown())
    end)
end
-- Keep Blizzard's unrelated PTR feedback button visible beside the capture, not over addon controls.
if key == "auction" and params.narrow and params.data == "advanced" then
    Lab.Step("auction explanation viewport", function()
        local view = R.SettingsUI.View(key)
        local scroll = view.frame:GetParent():GetParent()
        local section = view.sections[3].card
        local position = math.max(0, scroll:GetTop() - section:GetTop() + scroll:GetVerticalScroll())
        scroll:SetVerticalScroll(position); Lab.Settle(.1)
        Lab.Check("state", "final auction explanation position", true, scroll:GetVerticalScroll() > 0)
    end)
end
-- Local Forever source: Blizzard_PTRFeedback_Frames.lua creates PTR_IssueReporter.ReportBug.
-- Fixture positioning only; no simulator code, addon frame or saved state is changed.
if PTR_IssueReporter then
    PTR_IssueReporter:ClearAllPoints()
    PTR_IssueReporter:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 8, -200)
end
if key == "magicInventory" and params.bankReview then
    Lab.Step("character bank review", function() Lab.BankReview(params.bankReview) end)
end
if key=="workshop" and params.editor then
    Lab.Step("never-mark picker capture",function()
        R.SettingsUI.Navigate("workshop")
        Lab.Check("interact","picker reopens after settings lifecycle checks",true,R.WorkshopJunkSettings.Open())
        Lab.Settle(.2)
    end)
end
if key=="junkMarking" and params.editor then
    -- The rule builder over synthetic saved rules and a synthetic bag. Handler-level input; the item test uses the
    -- real evaluator (JunkJudge and its trace) over fixture facts, because the Workshop addon is not loaded here.
    local pose=type(params.editor)=="string" and params.editor or "simple"
    Lab.Step("junk rule builder: "..pose,function()
        local B,S,L=R.JunkBuilder,R.JunkSession,R.WorkshopLauncher
        local function Group(match,...) return {type="group",match=match,children={...}} end
        while #L.JunkRules()>0 do L.RemoveJunkRule(1) end
        local function Save(name,on,tree)
            local rule=L.NewJunkRule(name);rule.on=on;rule.tree=tree
            assert(L.SaveJunkRule(#L.JunkRules()+1,rule,L.JunkRules()))
        end
        Save("Poor-quality gear",true,Group("all",{type="kind",value="gear"},{type="quality",min=0,max=0}))
        Save("Gear that is not an upgrade",true,Group("all",{type="kind",value="gear"},{type="quality",min=0,max=2},{type="upgrade",value=false}))
        Save("Poor or Common gear",true,Group("all",{type="kind",value="gear"},Group("any",{type="quality",min=0,max=0},{type="quality",min=1,max=1})))
        Save("Spare materials",false,Group("all",{type="kind",value="materials"},{type="profession",value=true}))
        L.SetJunkIgnored(2589,true);L.SetJunkIgnored(2592,true)
        -- the item test, over a synthetic bag
        local items={
            {id=4306,name="Silk Cloth",icon=132905,class=7,quality=1,facts={profession=true}},
            {id=2589,name="Linen Cloth",icon=132905,class=7,quality=1,facts={}},
            {id=1625,name="Worn Leather Boots",icon=132537,class=4,quality=1,facts={upgrade=false,wearable=true}},
        }
        R.Workshop={Junk={Start=function() end,
            Find=function(id) for i,x in ipairs(items) do if x.id==id then return {bag=0,slot=i} end end end,
            Inspect=function(bag,slot,rule)
                local x=items[slot];if not x then return {state="empty"} end
                x.facts.quality=x.quality
                local out={state="ok",bag=bag,slot=slot,item={id=x.id,name=x.name,icon=x.icon,count=1},quality=x.quality,class=x.class,facts=x.facts,wanted=true,touched=false}
                local trace={}
                out.verdict=L.JunkJudge(x.id,x.class,x.facts,{rule},trace)
                out.trace=trace;out.why=L.JunkIgnored(x.id) and "never" or nil
                out.vendor=true;out.advice="vendor";out.reserved=0;out.marker="markable"
                return out
            end,
            Survey=function(rule,done) done({items=3,match=1,protected=1,unknown=0,blocked=0,names={"Worn Leather Boots"}}) end,
        }}
        R.WorkshopJunkSettings.Entries=function() local out={} for i,x in ipairs(items) do out[i]={id=x.id,name=x.name,icon=x.icon,bag=0,slot=i} end return out end
        local escape=R.SettingsUI
        Lab.Check("interact","the page opens the builder",true,(function() R.SettingsKit.RefreshOverview();return B.Open(pose=="nested" and 3 or (pose=="tested" or pose=="nomatch" or pose=="protected") and 2 or 1) end)())
        Lab.Check("construct","builder window is shown",true,B.Shown())
        Lab.Check("construct","rail lists the saved rules",4,#S.Rows())
        if pose=="nested" then
            Lab.Check("state","nested rule has a group",true,S.Tree().children[2].type=="group")
            Lab.Check("state","its sentence is the saved tree",S.Summary(),"Mark an item as junk when it is Gear and (its quality is Poor or its quality is Common).")
        elseif pose=="list" then
            Lab.Check("interact","New rule starts an empty unsaved rule",true,(function() B.New();return S.IsNew() and #S.Tree().children==0 end)())
            Lab.Check("state","the new rule is not saved",4,#L.JunkRules())
            Lab.Check("state","an empty rule cannot be switched on",false,(S.SetOn(true)))
        elseif pose=="tested" then
            Lab.Check("interact","an item is tested",true,(function() B.TestSlot(0,3);return B.Frame().strip.result:GetText()~=nil end)())
            B.Survey()
        elseif pose=="nomatch" then
            Lab.Check("interact","a non-matching item is tested",true,(function() B.TestSlot(0,1);return B.Frame().strip.result:GetText()=="Does not match" end)())
        elseif pose=="protected" then
            Lab.Check("interact","a never-mark item is reported as protected",true,(function() B.TestSlot(0,2);return B.Frame().strip.result:GetText():find("Protected")~=nil end)())
        elseif pose=="build" then
            -- edit through the same handlers the buttons and menus call
            B.New()
            local root=S.Tree()
            B.Do(S.Add("kind"))
            local any=S.Add("any");B.Do(any)
            S.Add("quality",any);S.Add("quality",any)
            S.Set(any.children[1],"min",0);S.Set(any.children[1],"max",0);S.Set(any.children[2],"min",1);S.Set(any.children[2],"max",1)
            Lab.Check("state","built nested rule saved nothing yet",4,#L.JunkRules())
            Lab.Check("state","built sentence",S.Summary(),"Mark an item as junk when it is Gear and (its quality is Poor or its quality is Common).")
            Lab.Check("interact","switch on",true,(S.SetOn(true)))
            Lab.Check("interact","Save",true,(B.Save()))
            Lab.Check("state","Save stored one rule",5,#L.JunkRules())
        end
        B.Refresh()
        Lab.Settle(.2)
    end)
end
if key == "guildLocations" then
    Lab.Step("Guild Locations diagnostic panel", function()
        local GL = R.GuildLoc
        local before, record = GL.Snapshot(), TwichUIDB.guildLoc
        Lab.Check("init", "diagnostic panel opens", true, GL.Window.Show())
        Lab.Check("state", "panel visible", true, GL.Window.IsShown())
        Lab.Check("privacy", "opening sends no diagnostic requests", 0, GL.Diagnostics.Snapshot().requests)
        Lab.Check("privacy", "opening preserves saved record", record, TwichUIDB.guildLoc)
        local frame = _G.TwichUIGuildLocationsDiagnostics
        frame.member:SetText("Synthetic Member")
        frame.member:GetScript("OnEnterPressed")(frame.member)
        Lab.Check("interact", "explicit inspection watches the selected member", true, GL.Diagnostics.Snapshot().watching)
        Lab.Check("state", "inspection identifies the selected member", true, GL.Window.Text():find("Member: Synthetic Member", 1, true) ~= nil)
        local result = GL.Diagnostics.SelfTest()
        Lab.Check("state", "synthetic protocol checks pass", false, result:find("FAIL:", 1, true) ~= nil)
        Lab.Check("privacy", "self-test preserves real records", before.records, GL.Snapshot().records)
        Lab.Check("privacy", "self-test sends no diagnostic requests", 0, GL.Diagnostics.Snapshot().requests)
        GL.Window.Hide()
        Lab.Check("cleanup", "closing cancels inspection", false, GL.Diagnostics.Snapshot().watching)
        Lab.Check("cleanup", "closing removes synthetic preview", false, GL.Map.Snapshot().synthetic)
        Lab.Check("init", "reopening reuses panel", true, GL.Window.Show())
        Lab.Check("state", "local report readable", true, GL.Window.Text():find("Guild Locations diagnostics", 1, true) ~= nil)
        local clicked = false
        for _, child in ipairs({ frame:GetChildren() }) do
            if child.text and child.text.GetText and child.text:GetText() == "Local self-test" then
                child:Click(); clicked = true break
            end
        end
        Lab.Check("interact", "actual self-test button runs", true, clicked)
        Lab.Check("state", "self-test results appear in the report", true, GL.Window.Text():find("PASS: Decode", 1, true) ~= nil)
        Lab.Check("construct", "report has visible height", true, frame.edit:GetHeight() > 0)
        Lab.Say("guild diagnostic geometry", "report-height=" .. frame.edit:GetHeight(), "report-width=" .. frame.edit:GetWidth(),
            "report-lines=" .. frame.edit:GetNumLines(), "report-shown=" .. tostring(frame.edit:IsShown()))
        if params.task ~= "diagnostics" then GL.Window.Hide() end
        Lab.Settle(.3)
    end)
end
if key == "echoesOfFaith" then
    Lab.Step("synthetic Divine Messenger artwork preview", function()
        local M, A, C, UI = R.EchoesMessenger, R.EchoesMessengerArt, R.EchoesConfig, R.SettingsUI
        Lab.Check("init", "messenger renderer loaded without enabling tracking", true, M ~= nil and A ~= nil)
        Lab.Check("state", "messenger starts disabled", false, C.Get("messengerEnabled"))
        Lab.Check("state", "Mage preview has no live aura shells", 0, M.Diagnostics().entries)
        Lab.Check("interact", "synthetic messenger preview opens", true, M.Preview(true))
        Lab.Settle(.1)
        local panel = M.PreviewFrame()
        local function Parts()
            local frames, count, textures = { panel }, 0, {}
            while count < #frames and count < 32 do
                count = count + 1
                local frame = frames[count]
                for _, region in ipairs({ frame:GetRegions() }) do
                    if region:IsObjectType("Texture") then
                        local path = region:GetTexture()
                        if type(path) == "string" and path:find("Messenger", 1, true) then
                            Lab.Check("construct", "authored messenger texture uses additive blending", "ADD", region:GetBlendMode())
                            for _, name in ipairs({ "Core", "Halo", "Wisps", "Dust", "Arrival" }) do
                                if path:find("Messenger" .. name, 1, true) then textures[name] = region end
                            end
                        end
                    end
                end
                for _, child in ipairs({ frame:GetChildren() }) do frames[#frames + 1] = child end
            end
            return count, textures
        end
        local frames, textures = Parts()
        Lab.Check("construct", "preview contains all five authored layers", true,
            textures.Core ~= nil and textures.Halo ~= nil and textures.Wisps ~= nil and textures.Dust ~= nil and textures.Arrival ~= nil)
        local labeled = false
        for _, region in ipairs({ panel:GetRegions() }) do
            if region:IsObjectType("FontString") and region:GetText() and region:GetText():find("made-up", 1, true) then labeled = true end
        end
        Lab.Check("construct", "preview explicitly labels synthetic values", true, labeled)
        local saved = C.Snapshot()
        C.Set("messengerSize", 40); C.Set("messengerIntensity", 0)
        C.Set("messengerSide", "RIGHT"); C.Set("messengerX", 11); C.Set("messengerY", -7)
        Lab.Settle(.1)
        Lab.Check("state", "preview applies size to square core", true,
            math.abs(textures.Core:GetWidth() - 40) < 1 and textures.Core:GetWidth() == textures.Core:GetHeight())
        Lab.Check("state", "zero glow preserves readable core", true, math.abs(textures.Core:GetAlpha() - .95) < .001)
        Lab.Check("state", "zero glow removes halo", 0, textures.Halo:GetAlpha())
        local host = textures.Core:GetParent():GetParent():GetParent()
        local point, _, relative, x, y = host:GetPoint()
        Lab.Check("state", "preview applies attachment side and offsets", true,
            point == "LEFT" and relative == "RIGHT" and math.abs(x - 14) < 1 and math.abs(y + 7) < 1)
        C.Set("messengerIntensity", 65); C.Set("messengerReducedMotion", true)
        Lab.Settle(.1)
        Lab.Check("state", "reduced motion retains faint static halo", true, math.abs(textures.Halo:GetAlpha() - .065) < .001)
        Lab.Check("state", "reduced motion removes ribbon layer", 0, textures.Wisps:GetAlpha())
        Lab.Check("state", "reduced motion removes arrival layer", 0, textures.Arrival:GetAlpha())
        for _, name in ipairs({ "messengerSize", "messengerIntensity", "messengerSide", "messengerX", "messengerY", "messengerReducedMotion" }) do C.Set(name, saved[name]) end
        UI.Close(); Lab.Settle(.1)
        Lab.Check("cleanup", "closing settings stops messenger preview", false, M.IsPreview())
        UI.Open(key)
        Lab.Check("interact", "messenger preview reopens", true, M.Preview(true))
        Lab.Check("construct", "reopening reuses preview frame", panel, M.PreviewFrame())
        Lab.Check("construct", "appearance changes allocate no new preview frames", frames, (Parts()))
        local l, b, w, h = panel:GetRect()
        local scale = panel:GetEffectiveScale() / UIParent:GetEffectiveScale()
        Lab.Check("construct", "synthetic messenger preview fits screen", true, l ~= nil and b ~= nil and
            l * scale >= -1 and b * scale >= -1 and (l + w) * scale <= UIParent:GetWidth() + 1 and (b + h) * scale <= UIParent:GetHeight() + 1)
        Lab.Check("state", "preview does not start live tracking", false, M.Diagnostics().running)
        Lab.Check("state", "preview does not allocate native aura shells", 0, M.Diagnostics().entries)
        Lab.Say("evidence", "Divine Messenger uses made-up preview values only; native combat tracking is not exercised.")
        M.Preview(false)
        Lab.Settle(.2)
    end)
    Lab.Step("Echoes settings tasks and private live sample", function()
        local C, M, UI, K = R.EchoesConfig, R.EchoesMessenger, R.SettingsUI, R.SettingsKit
        local companion = R.SettingsCompanion
        local view = assert(UI.View(key))
        local function Task(name)
            for i, task in ipairs(view.tasks or {}) do
                if task[1] == name then view.taskButtons[i]:Click(); Lab.Settle(.1); return true end
            end
            return false
        end
        local names = {}
        for _, task in ipairs(view.tasks or {}) do names[#names + 1] = task[1] end
        Lab.Check("construct", "Echoes presents four focused tasks", "Overview|Messenger|Dawnweaver|Tracker & tests", table.concat(names, "|"))
        Lab.Check("interact", "Messenger task is reachable", true, Task("Messenger"))
        UI.Layout(view); Lab.Settle(.1)
        Lab.Check("state", "private Echoes sample accompanies settings", key, companion.Active())
        local scene = companion.EchoesScene()
        Lab.Check("construct", "private sample factory creates a messenger surface", true, scene ~= nil and scene.messenger ~= nil)
        if not scene or not scene.messenger then return end
        local m = scene.messenger
        Lab.Check("state", "Messenger task selects messenger artwork", "messenger", scene.renderedMode)
        Lab.Check("state", "disabled module stays disabled while customizing", false, R:Enabled("echoesOfFaith"))
        Lab.Check("state", "sample works on a non-Priest", false, R.Echoes.Available())
        Lab.Check("state", "appearance remains editable while live module is off", true, K.rowsById.echoesMessengerSize:Enabled())
        Lab.Check("state", "private sample does not start model simulation", false, R.Echoes.IsPreview())
        Lab.Check("state", "private sample creates no live aura shells", 0, M.Diagnostics().entries)
        local saved = C.Snapshot()
        local function Set(name, value)
            local suffix = name:sub(1, 1):upper() .. name:sub(2)
            local row = K.rowsById["echoes" .. suffix]
            local setting = row and row.data and row.data.setting
            Lab.Check("construct", "appearance control registered " .. name, true, setting ~= nil)
            if setting then setting:SetValue(value) end
        end
        Set("messengerPlacement", "overlay"); Set("messengerPoint", "CENTER")
        Set("messengerX", 0); Set("messengerY", 0); Set("messengerSize", 36)
        Lab.Settle(.15)
        local own, relativeFrame, relative, x, y = m.host:GetPoint()
        Lab.Check("state", "live sample places artwork over frame center", true,
            own == "CENTER" and relativeFrame == m.sample and relative == "CENTER" and x == 0 and y == 0)
        Lab.Check("state", "live sample reflects control size immediately", true, math.abs(m.art.layers.core:GetWidth() - 36) < 1)
        Set("messengerPoint", "TOPRIGHT"); Set("messengerX", -4); Set("messengerY", -3)
        Lab.Settle(.15)
        own, relativeFrame, relative, x, y = m.host:GetPoint()
        Lab.Check("state", "corner sample uses the same overlay placement contract", true,
            own == "TOPRIGHT" and relativeFrame == m.sample and relative == "TOPRIGHT" and x == -4 and y == -3)
        local surface = scene.frame
        Lab.Check("interact", "Dawnweaver task is reachable", true, Task("Dawnweaver"))
        Lab.Check("state", "Dawnweaver task selects private portrait artwork", "dawnweaver", scene.renderedMode)
        Lab.Check("construct", "task switch reuses the private sample scene", surface, companion.EchoesScene().frame)
        Lab.Check("state", "private Dawnweaver sample leaves live portrait theme unchanged", saved.theme, C.Get("theme"))
        Lab.Check("interact", "Messenger task returns without replacing scene", true, Task("Messenger"))
        Lab.Check("construct", "Messenger returns to retained surface", surface, companion.EchoesScene().frame)
        UI.Navigate("notifications"); Lab.Settle(.1)
        Lab.Check("state", "legacy notification companion still opens", "notifications", companion.Active())
        Lab.Check("cleanup", "leaving Echoes stops its private animation", false, scene.running)
        UI.Navigate(key); Lab.Settle(.1); Task("Messenger")
        Lab.Check("construct", "returning from a legacy sample reuses Echoes", surface, companion.EchoesScene().frame)
        local original = R.Profiles.Current()
        local profileName = "Echoes sample QA"
        local copied = R.Profiles.Duplicate(profileName)
        Lab.Check("interact", "synthetic profile copy succeeds", true, copied)
        if copied then
            C.Set("messengerSize", 44); C.Set("messengerPoint", "BOTTOMLEFT"); Lab.Settle(.15)
            Lab.Check("state", "sample reads changed profile choices", true, math.abs(m.art.layers.core:GetWidth() - 44) < 1)
            Lab.Check("interact", "original profile restored", true, R.Profiles.Switch(original))
            Lab.Settle(.15)
            own, _, relative = m.host:GetPoint()
            Lab.Check("state", "profile switch refreshes sample instead of retaining old snapshot", true,
                math.abs(m.art.layers.core:GetWidth() - 36) < 1 and own == "TOPRIGHT" and relative == "TOPRIGHT")
            R.Profiles.Delete(profileName)
        end
        for _, name in ipairs({ "messengerPlacement", "messengerPoint", "messengerX", "messengerY", "messengerSize" }) do C.Set(name, saved[name]) end
        Lab.Settle(.1)
        UI.Close(); Lab.Settle(.1)
        Lab.Check("cleanup", "closing settings hides companion", nil, companion.Active())
        Lab.Check("cleanup", "closing settings stops private sample animations", false, scene.running)
        Lab.Check("cleanup", "closing settings leaves external preview stopped", false, M.IsPreview())
        UI.Open(key); Lab.Settle(.1)
        local finalTask = type(params.task) == "string" and params.task or "Messenger"
        Lab.Check("interact", "capture task selected", true, Task(finalTask))
        if finalTask == "Messenger" and (params.data == "overlay" or params.data == "center") then
            Set("messengerPlacement", "overlay")
            Set("messengerPoint", params.data == "center" and "CENTER" or "TOPRIGHT")
            Set("messengerX", 0); Set("messengerY", 0)
            UI.Navigate(key, "echoesMessengerPlacement"); Lab.Settle(.1)
            Lab.Check("state", "overlay capture keeps point control visible", true, K.rowsById.echoesMessengerPoint:Shown())
        end
        Lab.Check("construct", "reopening retains private sample scene", surface, companion.EchoesScene().frame)
        Lab.Check("state", "all settings interactions leave live tracker disabled", false, M.Diagnostics().running)
        Lab.Check("state", "all settings interactions allocate no aura shells", 0, M.Diagnostics().entries)
        Lab.Check("state", "all settings interactions leave live simulation off", false, R.Echoes.IsPreview())
        Lab.Say("evidence", "Echoes task and artwork checks use a private Mage sample with made-up values; native recipient tracking is not exercised.")
        Lab.Settle(.2)
    end)
end
Lab.Finish()
