-- TwichUI Workshop: the window
-- The shared Workshop shell: a title bar, illustrated page navigation, a recessed content surface and a footer showing local and server
-- market status beside the last action's message. The pages are the views (ViewOverview,
-- ViewOpportunities, ViewCrafting, ViewShopping.lua): each builds once into its own frame and draws what Session.lua says. "Compact view" in the
-- header swaps the window for the small companion (Compact.lua), which listens to the bags itself while it is shown. Opened with
-- /tui workshop, the TwichUI menu or the settings page; it never opens by itself. It opens on Overview the first time; the page shown is
-- kept only while the game runs. No position, size or page is saved.
--
-- While the window is shown it listens for the profession window's changes (TRADE_SKILL_*), for bag changes and for item
-- names arriving; a burst of events becomes one redraw of the page shown (never of the hidden ones). Hidden, it listens to nothing,
-- forgets the recipe lists it read and holds no rows of work (Watch.lua, not this window, remembers the professions opened while it is
-- hidden). The first thing shown after opening is read fresh, so readiness is never from before the window was closed.

local R = TwichUI
local W = R.Workshop
local S, Q = W.Session, W.Queue
local PR, SC, St, MK = W.Prices, W.Scan, W.Storage, W.Market
local UI = W.UI
local Win = {}
W.Window = Win

local NAME = "TwichUIWorkshop"
local WIDTH, HEIGHT = 1200, 700   -- (P2: 1080 wide until the strategy block; the Opportunities details and its list both need the room)
local HEADER_H, FOOTER_H, NAV_W, PAD = 54, 38, 184, 14
local NAV_ROW, NAV_ICON = 42, 28
local PAGE_TOP, PAGE_BOTTOM = HEADER_H + 12, FOOTER_H + 13
local SETTLE = 0.2
-- The page list: the views registered themselves (UI.Register) in this order. The second group, under the divider, is the Gold Ledger.
local NAV_GROUPS = { { "overview", "opps", "craft", "shop", "advisor" }, { "ledger" } }

local L, K
local Design, Components=R.QuietForged,R.DesignComponents
local f               -- the window
local pages = {}      -- key -> the page's frame
local navItems = {}   -- key -> its row in the page list
local mode = "overview"
local fillToken = 0   -- changes whenever a pending batch of recipe reading should be forgotten
local token = 0       -- changes whenever a pending redraw should be forgotten
local scheduled = false
local fillPending = false
local dirtyRead = false
local dirtyMerchant = false
local dirtyBags = false     -- a settled bag change since the last redraw (Notice.lua looks at what became ready)
local renders, flushes = 0, 0

local EVENTS = {
    TRADE_SKILL_SHOW = "read", TRADE_SKILL_LIST_UPDATE = "read", TRADE_SKILL_DATA_SOURCE_CHANGED = "read",
    PLAYER_REGEN_ENABLED = "read",
    MERCHANT_SHOW = "merchant", MERCHANT_UPDATE = "merchant",
    BAG_UPDATE_DELAYED = "draw", GET_ITEM_INFO_RECEIVED = "draw", ITEM_DATA_LOAD_RESULT = "draw",
    MODIFIER_STATE_CHANGED = "modifier",
    SKILL_LINES_CHANGED = "draw",
    AUCTION_HOUSE_SHOW = "draw", AUCTION_HOUSE_CLOSED = "draw", AUCTION_HOUSE_DISABLED = "draw",
}

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
-- The footer's price status chip (Market.Status decides the words: freshness and completeness are separate properties). The market's
-- whole name, the scan time, the coverage and the limits are in its tooltip, not in the footer; the age is worked out here, when the
-- window draws (no timer keeps it current).
local TONES = { good = "sage", warn = "bronzeText", bad = "ember", quiet = "textDim" }
local function PaintStatus()
    local st = MK.Status()
    f.chip.tipLines = st.tip
    local text=st.state=="none" and "No local scan yet" or "Local · "..st.text
    f.chip:Set(text, st.icon, K[TONES[st.tone] or "text"])
    f.chip.state = st.state
    local external=W.Bridge.Freshness()
    f.externalChip.tipLines=external.tip
    f.externalChip:Set('Server · '..external.text..' · Reload…',nil,K[TONES[external.tone] or 'textDim'])
end

function Win.Render()
    if not f or not f:IsShown() then return end
    local Perf = R.Perf
    local pt = Perf and Perf.on and Perf.Start("workshop.render")
    renders = renders + 1
    local def = UI.pages[mode]
    if def and def.Render then def.Render(pages[mode]) end
    PaintStatus()
    if UI.StrategyView then UI.StrategyView.Refresh() end   -- the strategy view and its confirmation draw what the plans now say
    f.note:SetText(S.Note() or (Q.Held() and "This queue was saved by a newer TwichUI and is read-only." or ""))
    if pt then Perf.Stop(pt) end
end
local Schedule
-- Synchronous player actions retain immediate feedback. Asynchronous pricing
-- and opportunity publications share the existing coalesced render queue.
UI.Redraw = function(deferred)
    if deferred then
        if f and f:IsShown() then Schedule("draw") end
    else Win.Render() end
end

-- Reads the recipes' materials and output a batch at a time, so a long list doesn't hold up the game. It runs on every page but Crafting
-- after a profession is read, so what the window learned is complete (and kept: Session.FillSome saves it when the last batch is in); those
-- pages are drawn between batches.
local FILL_BATCH = 120
local function Prepare()
    fillToken = fillToken + 1
    local mine = fillToken
    fillPending = true
    local function Step()
        if mine ~= fillToken or not (f and f:IsShown()) then return end
        local pt=R.Perf and R.Perf.on and R.Perf.Start("workshop.fill")
        local left, did = S.FillSome(FILL_BATCH)
        if pt then R.Perf.Stop(pt) end
        fillPending=left>0
        if did and mode ~= "craft" then Win.Render() end
        if left > 0 then C_Timer.After(0, Step) end
    end
    Step()
end

local function PaintNav()
    for key, item in pairs(navItems) do
        local on = key == mode
        item.on = on
        if item.navSkin then item.navSkin:SetSelected(on)
        else item.sel:SetShown(on);UI.Paint(item.text,on and K.text or K.textDim) end
    end
end

function Win.SetMode(m)
    if not UI.pages[m] then return end
    if m ~= mode then
        -- The opportunity catalog belongs exclusively to Overview and
        -- Opportunities; queue estimation uses only its own bounded inputs.
        if m ~= "opps" and m ~= "overview" then S.PauseOpportunities() end
        if UI.StrategyView then UI.StrategyView.Close() end
        if m ~= "opps" then W.Strategy.Pause("opp") end
        if m ~= "craft" and m ~= "shop" and m ~= "advisor" then W.Strategy.Pause("queue") end
        if m ~= "shop" then W.Strategy.Pause("suggest") end
        W.Strategy.Pause("confirm")
    end
    mode = m
    if not f then return end
    for key, page in pairs(pages) do page:SetShown(key == m) end
    PaintNav()
    if f:IsShown() then
        if m ~= "craft" then Prepare() end
        Win.Render()
    end
end
function Win.Mode() return mode end
UI.Go = function(m) Win.SetMode(m) end

local function Flush()
    scheduled = false
    if not (f and f:IsShown()) then return end
    flushes = flushes + 1
    if dirtyRead then
        dirtyRead = false
        R.Perf.Call("workshop.read", S.Observe)
        Prepare()
    end
    if dirtyMerchant then
        dirtyMerchant = false
        R.Perf.Call("workshop.read", S.ReadMerchant)
    end
    if dirtyBags then
        dirtyBags = false
        if W.Notice then W.Notice.BagsChanged() end
    end
    Win.Render()
end

Schedule = function(kind)
    if kind == "read" then dirtyRead = true end
    if kind == "merchant" then dirtyMerchant = true end
    if scheduled then return end
    scheduled = true
    local mine = token
    C_Timer.After(SETTLE, function()
        if mine ~= token then return end
        Flush()
    end)
end

---------------------------------------------------------------------------
-- Building
---------------------------------------------------------------------------
-- Shared title and footer band. The fallback supports tests without the design core.
local function Band(frame)
    if Design then return Components.Material(Design.Context(frame),frame,"charcoal_panel","panel") end
    local CL = R.CraftLook
    CL.Tile(frame, "BACKGROUND", -4, "dark", 1, { 0.90, 0.94, 0.98 })
    CL.Tile(frame, "BACKGROUND", -3, "warm", 0.04, { 0.70, 0.83, 0.96 })
    CL.QuietTile(frame, "header", "BACKGROUND", -2)
end

local function BuildShell()
    local F, CL = R.FrameLook, R.CraftLook
    local RL, RT, RR = F.RailInsets()
    f.shell = F.Shell(f, { below = true, follow = true })
    if f.shell.quietForgedWindow then
        f.frameArt = f.shell.quietForgedWindow
    else
        if f.shell.grain then f.shell.grain:Hide() end
        CL.Tile(f.shell, "BACKGROUND", -4, "dark", 1, { 0.90, 0.94, 0.98 }):SetAllPoints(f.shell.interior)
        CL.QuietTile(f.shell, "outer", "BACKGROUND", -3):SetAllPoints(f.shell.interior)
        CL.LegacyRails(f.shell, false)
        f.frameArt = CL.Frame(f.shell)
    end
    F.FadeIn(f)

    -- header: the brand, and the close box
    local header = CreateFrame("Frame", nil, f)
    header:SetPoint("TOPLEFT", RL, -RT)
    header:SetPoint("TOPRIGHT", -RR, -RT)
    header:SetHeight(HEADER_H - 4)
    Band(header)
    if not Design then
        f.shell:Sheen():Place(header, 0, 0, 0, 0)
        f.shell:Groove():Place(header, "BOTTOM", 0, 0, 0)
    else
        local rule=UI.Rule(header);rule:SetPoint("BOTTOMLEFT");rule:SetPoint("BOTTOMRIGHT")
    end
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() f:StartMoving() end)
    header:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
    f.header = header
    local crest = header:CreateTexture(nil, "ARTWORK")
    crest:SetSize(40, 40)
    crest:SetPoint("LEFT", 12, 0)
    crest:SetTexture(R.ICON)
    local brand = UI.Text(header, 25, K.text, "serif")
    brand:SetPoint("LEFT", crest, "RIGHT", 10, 1)
    brand:SetText("TwichUI")
    local title = UI.Text(header, 25, K.bronzeText, "serif")
    title:SetPoint("LEFT", brand, "RIGHT", 8, 0)
    title:SetText("Workshop")
    f.brand, f.title = brand, title
    if Design then f.close=Components.CloseButton(Design.Context(header),header,function() f:Hide() end,28)
    else
        f.close = F.Close(header, function() f:Hide() end)
        f.close:SetSize(28, 28); CL.Control(f.close); CL.Font(f.close.text, 16, true)
    end
    f.close:SetPoint("RIGHT", header, "RIGHT", -10, 0)
    UI.Tip(f.close, "Close", "Closes the Workshop. Your queue is saved; nothing else changes.")
    -- the compact companion (Compact.lua): a small panel to keep up while travelling or crafting; it takes the window's place
    f.compact = UI.ArtButton(header, "Compact view", "npc:leather-backpack", 140, "secondary", function()
        if W.Compact then W.Compact.Show(mode == "craft" and "craft" or "travel") end
    end, 28)
    f.compact:SetPoint("RIGHT", f.close, "LEFT", -10, 0)
    UI.Tip(f.compact, "Compact view", "A small panel to keep open while you travel and craft.")

    -- the page list
    local nav = CreateFrame("Frame", nil, f, "BackdropTemplate")
    nav:SetPoint("TOPLEFT", PAD, -PAGE_TOP)
    nav:SetPoint("BOTTOMLEFT", PAD, PAGE_BOTTOM)
    nav:SetWidth(NAV_W)
    if Design then Design.Panel(nav,"well") else
    L.Surface(nav, K.nav, 0.97, K.bronzeLo, 0.5)
    L.Recess(nav, 1.3)
    nav:SetBackdropColor(0.075, 0.060, 0.048, 1)
    nav:SetBackdropBorderColor(0, 0, 0, 0)
    CL.Tile(nav, "BACKGROUND", 1, "dark", 1, { 0.90, 0.94, 0.98 })
    CL.QuietTile(nav, "outer", "BACKGROUND", 2)
    local edge = CreateFrame("Frame", nil, nav, "BackdropTemplate")
    edge:SetAllPoints(nav)
    edge:SetBackdrop({ edgeFile = CL.FILE.control, edgeSize = 8 })
    edge:SetBackdropBorderColor(0.72, 0.60, 0.48, 0.55)
    end
    -- a faint emblem at the foot of the list, under the pages (the mockups' watermark; it takes no mouse and says nothing)
    local mark = nav:CreateTexture(nil, "BORDER")
    mark:SetSize(84, 84)
    mark:SetPoint("BOTTOM", 0, 22)
    mark:SetTexture(R.ICON)
    mark:SetDesaturated(true)
    mark:SetVertexColor(0.80, 0.66, 0.46, 0.13)
    f.nav = nav

    -- the content well
    local well = CreateFrame("Frame", nil, f)
    well:SetPoint("TOPLEFT", nav, "TOPRIGHT", 12, 0)
    well:SetPoint("BOTTOMRIGHT", -PAD, PAGE_BOTTOM)
    if Design then Design.Panel(well,"well") else
        CL.Slice(well, "recess", "BACKGROUND", 0)
        CL.QuietTile(well, "editor", "BACKGROUND", 3):SetAllPoints(well)
    end
    f.well = well

    -- footer: the price status chip, and the last action's message
    local footer = CreateFrame("Frame", nil, f)
    footer:SetPoint("BOTTOMLEFT", PAD, 13)
    footer:SetPoint("BOTTOMRIGHT", -PAD, 13)
    footer:SetHeight(FOOTER_H - 12)
    Band(footer)
    local rule = UI.Rule(f, 0.6)
    rule:SetPoint("BOTTOMLEFT", footer, "TOPLEFT", 0, 4)
    rule:SetPoint("BOTTOMRIGHT", footer, "TOPRIGHT", 0, 4)
    f.chip = UI.Chip(footer, 220, 22)
    f.chip.maxW = 330
    f.chip:SetPoint("LEFT", 8, 0)
    UI.TipFn(f.chip, "Local auction scans", function(self) return self.tipLines and table.concat(self.tipLines, "\n") or nil end)
    f.externalChip=UI.Chip(footer,220,22)
    f.externalChip.maxW=350
    f.externalChip:SetPoint('LEFT',f.chip,'RIGHT',8,0)
    UI.TipFn(f.externalChip,'Loaded Market server data',function() return table.concat(W.Bridge.Freshness().tip,'\n') end)
    f.externalChip:SetScript('OnMouseUp',function(_,button) if button=='LeftButton' then W.Bridge.RequestReload() end end)
    f.note = UI.Text(footer, 13, K.bronzeText)
    f.note:SetPoint("RIGHT", -10, 0)
    f.note:SetPoint("LEFT", f.externalChip, "RIGHT", 12, 0)
    f.note:SetJustifyH("RIGHT")
    f.footer = footer
end

local function BuildNav()
    local y = -8
    for g, group in ipairs(NAV_GROUPS) do
        if g > 1 then
            local rule = UI.Rule(f.nav, 0.35)
            rule:SetPoint("TOPLEFT", 12, y - 6)
            rule:SetPoint("TOPRIGHT", -12, y - 6)
            y = y - 14
        end
        for _, key in ipairs(group) do
            local def = UI.pages[key]
            if def then
                local item = CreateFrame("Button", nil, f.nav)
                item:SetHeight(NAV_ROW)
                item:SetPoint("TOPLEFT", 6, y)
                item:SetPoint("TOPRIGHT", -6, y)
                if not Design then R.CraftLook.NavItem(item) end
                item.icon = item:CreateTexture(nil, "ARTWORK")
                item.icon:SetSize(NAV_ICON, NAV_ICON)
                item.icon:SetPoint("LEFT", 12, 0)
                UI.Art(item.icon, def.icon, NAV_ICON)
                item.text = UI.Text(item, 15, K.textDim)
                item.text:SetPoint("LEFT", 12 + NAV_ICON + 10, 0)
                item.text:SetPoint("RIGHT", -6, 0)
                item.text:SetText(def.nav)
                item.mode = key
                if Design and Design.Navigation then
                    item.navSkin=Design.Navigation(item,{text=item.text})
                    if def.tip then UI.Tip(item,def.nav,def.tip) end
                else
                    item:SetScript("OnEnter", function(self)
                        self.hover:SetAlpha(self.on and 0 or 0.55)
                        if def.tip then UI.ShowTip(self, def.nav, def.tip) end
                    end)
                    item:SetScript("OnLeave", function(self) self.hover:SetAlpha(0); R.Interact.HideTip(self) end)
                end
                item:SetScript("OnClick", function(self) Win.SetMode(self.mode) end)
                function item:SetOn(on) self.on = on and true or false end
                navItems[key] = item
                y = y - NAV_ROW - 4
            end
        end
    end
    -- the names the tests and the simulator scenario use
    f.tabAdvisor = navItems.advisor
    f.tabOverview, f.tabOpps, f.tabCraft, f.tabShop = navItems.overview, navItems.opps, navItems.craft, navItems.shop
    f.tabLedger = navItems.ledger
end

function UI.ShowTip(owner, title, body)
    if not GameTooltip then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:AddLine(title, 1, 0.82, 0)
    GameTooltip:AddLine(body, 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
end

local function BuildPages()
    for _, def in ipairs(UI.order) do
        local page = CreateFrame("Frame", nil, f.well)
        page:SetPoint("TOPLEFT", 18, -14)
        page:SetPoint("BOTTOMRIGHT", -18, 14)
        page.heading = UI.Text(page, 32, K.text, "serif")
        page.heading:SetPoint("TOPLEFT", 0, 0)
        page.heading:SetText(def.title)
        page.sub = UI.Text(page, 14, K.textDim)
        page.sub:SetPoint("TOPLEFT", 1, -38)
        page.sub:SetText(def.sub or "")
        page:Hide()
        pages[def.key] = page
        def.Build(page, f)
    end
end

local function Build()
    local perf=R.Perf and R.Perf.on and R.Perf.Start("workshop.build")
    UI.Init()
    L, K = UI.L, UI.K
    f = CreateFrame("Frame", NAME, UIParent)
    f:Hide()
    f:SetSize(WIDTH, HEIGHT)
    f:SetPoint("CENTER")   -- without an anchor the frame is "shown" but never drawn (the window was invisible)
    f:SetFrameStrata("MEDIUM")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    if f.SetDontSavePosition then f:SetDontSavePosition(true) end
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    f:SetScript("OnEvent", function(_, event, a, b)
        local kind = EVENTS[event]
        if kind == "modifier" then
            local row = UI.hoverRow
            if row and row:IsShown() then row:ShowTip() end   -- Shift pressed or released while over a row: the other tooltip
        elseif kind then
            if event=='PLAYER_REGEN_ENABLED'then S.RetryOpportunities()end
            if (event=='GET_ITEM_INFO_RECEIVED' or event=='ITEM_DATA_LOAD_RESULT')and type(a)=='number'then S.ItemsChanged({[a]=true});UI.itemInfoRevision=(UI.itemInfoRevision or 0)+1 end
            if (event=="GET_ITEM_INFO_RECEIVED" or event=="ITEM_DATA_LOAD_RESULT") and mode=="advisor" and UI.Advisor then UI.Advisor.ItemReady(a,b) end
            if event == "BAG_UPDATE_DELAYED" then W.Strategy.Bump(); dirtyBags = true end   -- what is owned changed: plans are worked out again
            Schedule(kind)
        end
    end)
    f:HookScript("OnShow", function(self)
        token = token + 1
        scheduled, dirtyRead, dirtyMerchant = false, false, false
        R.FitToScreen(self)
        for event in pairs(EVENTS) do self:RegisterEvent(event) end
        R.Perf.Call("workshop.read", S.Observe)   -- fresh before anything is shown as ready
        R.Perf.Call("workshop.read", S.ReadMerchant)   -- a merchant window already open is read too (nothing happens when none is)
        Win.Render()
        Prepare()
        if W.Notice and not W.Notice.Stats().armed then W.Notice.Arm() end   -- what is ready now is remembered, never announced
    end)
    f:HookScript("OnHide", function(self)
        token = token + 1
        fillToken = fillToken + 1
        fillPending=false
        scheduled, dirtyRead, dirtyMerchant = false, false, false
        self:UnregisterAllEvents()
        UI.hoverRow = nil
        for _, def in ipairs(UI.order) do if def.Reset then def.Reset() end end
        if not (W.Compact and W.Compact.IsShown()) then   -- the compact view, if it took the window's place, keeps the session
            if W.Notice then W.Notice.Disarm() end
            S.Reset()
            Q.Unload()
        else
            S.PauseOpportunities()
            W.Strategy.Pause("opp"); W.Strategy.Pause("suggest"); W.Strategy.Pause("confirm")
        end
    end)
    BuildShell()
    BuildPages()
    BuildNav()
    for key, page in pairs(pages) do page:SetShown(key == mode) end
    PaintNav()
    local function Compact() if W.Compact and W.Compact.IsShown() then W.Compact.Schedule() end end   -- the compact view draws the same plans
    W.Strategy.onChange = function()   -- a plan was finished (or dropped by a change)
        if f and f:IsShown() then Schedule("draw") end
        Compact()
    end
    SC.OnChange = function() if f and f:IsShown() then Schedule("draw") end end
    St.OnChange = function()   -- the bank or guild bank was seen, or the choice changed: what can be planned with changed, so plans are worked out again
        W.Strategy.Bump()
        if f and f:IsShown() then Schedule("draw") end
        Compact()
    end
    if UISpecialFrames then tinsert(UISpecialFrames, NAME) end   -- Esc closes it (never the game menu's handler list)
    if perf then R.Perf.Stop(perf) end
    return f
end

---------------------------------------------------------------------------
-- Opening
---------------------------------------------------------------------------
function Win.Show()
    if not W.Active() then return false end
    -- Normal Workshop use resumes its existing native scan-button integration
    -- after an earlier preview-only service load.
    if W.AuctionButton then W.AuctionButton.Start() end
    if not f then Build() end
    f:Show()
end
function Win.Hide() if f then f:Hide() end end
function Win.Toggle()
    if f and f:IsShown() then f:Hide() else Win.Show() end
end
function Win.IsShown() return f ~= nil and f:IsShown() end
function Win.Frame() return f end
function Win.Lists() return UI.lists end
function Win.ReviewState()
    local opp=S.OpportunityStatus and S.OpportunityStatus() or {}
    local activePage = pages[mode]
    local dataPage = mode == "overview" or mode == "opps"
    local strategyState = activePage and activePage.strategyState
    local strategyPending = activePage and activePage.strategyPending or 0
    local estimatePending = activePage and activePage.estimatePending or 0
    local why
    if not Win.IsShown() then why = "window hidden"
    elseif fillPending then why = "recipe batches"
    elseif dataPage and opp.error then why = "opportunity calculation failed"
    elseif dataPage and (opp.running or (opp.pending or 0) > 0) then why = "opportunity calculation"
    elseif dataPage and (opp.waiting or 0) > 0 then why = "waiting for item or market references"
    elseif dataPage and (opp.refreshing or opp.notifying) then why = "ranking publication"
    elseif strategyState == "planning" then why = "crafting strategy"
    elseif strategyState == "failed" then why = "crafting strategy failed"
    elseif strategyPending > 0 or estimatePending > 0 then why = "waiting for plan references"
    elseif scheduled then why = "scheduled render" end
    return {mode=mode, ready=not why, readyWhy=why or "ready",
        strategyState=strategyState, strategyPending=strategyPending, estimatePending=estimatePending,
        scheduled=scheduled, fillPending=fillPending, renders=renders, flushes=flushes,
        opportunityRunning=opp.running==true, opportunityPending=opp.pending or 0,
        opportunityWaiting=opp.waiting or 0, opportunityRefreshing=opp.refreshing==true,
        opportunitySettled=opp.settled or 0, opportunityKnown=opp.known or 0, opportunityBatches=opp.batches or 0,
        opportunityWorstBatch=opp.worstBatch or 0, opportunityInvalidations=(opp.invalidations or 0)+(opp.fullInvalidations or 0)}
end
function Win.Page(key) return pages[key] end
function Win.Shop() return pages.shop end      -- the Shopping view (for the tests)
function Win.Opps() return pages.opps end      -- the Opportunities view (for the tests)
function Win.Craft() return pages.craft end    -- the Crafting view (for the tests)
function Win.Overview() return pages.overview end
function Win.Heads() return UI.heads end       -- the sortable column headings of Opportunities (for the tests)

-- For the diagnostics gauges and the tests. Read only.
function W.Snapshot()
    local s = S.Snapshot()
    local events = 0
    if f and f:IsShown() then for _ in pairs(EVENTS) do events = events + 1 end end
    local rows = 0
    for _, l in pairs(UI.lists) do rows = rows + #l.rows end
    s.shown = f ~= nil and f:IsShown() or false
    s.built = f ~= nil
    s.events = events
    s.watchEvents = W.Watch and W.Watch.Events() or 0
    s.watchReads = W.Watch and W.Watch.reads or 0
    s.bankEvents = W.Bank and W.Bank.Events() or 0
    s.bankReads = W.Bank and (W.Bank.reads + W.Bank.guildReads) or 0
    s.storedItems = s.stored and (s.stored.bankItems + s.stored.guildItems) or 0
    local adv=UI.Advisor and UI.Advisor.Stats()
    s.advisorItems,s.advisorResults=adv and adv.items or 0,adv and adv.results or 0
    s.rows = rows
    s.mode = mode
    s.renders = renders
    s.flushes = flushes
    -- P2.1: the compact view, progress and notices (counts only)
    local cs = W.Compact and W.Compact.Stats() or nil
    s.compactShown, s.compactRenders, s.compactEvents = cs and cs.shown or false, cs and cs.renders or 0, cs and cs.events or 0
    local ps = W.Progress and W.Progress.Stats() or nil
    s.progressCredited, s.progressAuto = ps and ps.credited or 0, ps and ps.auto or false
    local ns = W.Notice and W.Notice.Stats() or nil
    s.noticesShown, s.noticesRefused = ns and ns.submitted or 0, ns and ns.refused or 0
    return s
end

W.Open = Win.Show
W.Toggle = Win.Toggle
function W.Suspend()
    if W.suspended then return end
    W.suspended = true
    if W.MerchantReview then W.MerchantReview.Stop() end
    if W.AuctionUI then W.AuctionUI.Hide() end
    if W.Compact then W.Compact.Hide() end
    Win.Hide()
    if W.StrategyView then W.StrategyView.Close() end
    if W.Notice then W.Notice.Stop() end
    if W.Scan then W.Scan.Stop() end -- an already-committing atomic save may finish
    if W.AuctionReads then W.AuctionReads.Stop() end
    if W.Bridge then W.Bridge.Cancel() end
    if W.Watch then W.Watch.Stop() end
    if W.Bank then W.Bank.Stop() end
    if W.WorthTip then W.WorthTip.Stop() end
    if W.Junk then W.Junk.Stop() end
    if W.AuctionButton then W.AuctionButton.Stop() end
    S.Reset()
    Q.Unload()
end
function W.Resume()
    if not W.suspended then return end
    local l = R.WorkshopLauncher
    if l and l.Enabled and not l.Enabled() then return end
    W.suspended = nil
    if not W.Active() then return end
    if W.Bridge and W.Bridge.RecognizeSummary then W.Bridge.RecognizeSummary() end
    if W.MerchantReview then W.MerchantReview.Start() end
    if W.Watch then W.Watch.Start() end
    if W.Bank then W.Bank.Start() end
    if W.WorthTip then W.WorthTip.Start() end
    if W.Junk then W.Junk.Start() end
    if W.AuctionReads then W.AuctionReads.Start() end
    if W.AuctionButton then W.AuctionButton.Resume() end
end
if not W.Active() then W.suspended = true end
W.ready = true
if W.Bridge and W.Bridge.RecognizeSummary then W.Bridge.RecognizeSummary() end
