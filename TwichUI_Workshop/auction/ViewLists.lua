-- Lists tab: "My Lists" on the left; on the right the selected list's header, its price actions and a compact section
-- of item rows. Quantity and max price are optional goals (a row with no quantity is a wishlist entry, not a shortage).
-- Opening a list never scans. Checking prices is explicit, one item at a time through the same read layer (and
-- throttling) as Browse; it only updates the prices shown here. Nothing in this file buys anything.
local R, W = TwichUI, TwichUI.Workshop
local A, UI, L, AD, D = W.AuctionUI, W.UI, W.AuctionLists, W.AdvisorData, W.AuctionBrowseData
local V = {}
A.Lists = V
local page
local GOOD = { 0.45, 0.88, 0.5 }
local WARN = { 0.95, 0.72, 0.35 }
local ROW_H = 60
local RIGHT = { edit = 8, check = 58, price = 150 }   -- right offsets of the row's right-hand controls
local NAME_R = 290

local function MoneyText(copper)
    if not copper then return "" end
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local out = {}
    if g > 0 then out[#out + 1] = g .. "g" end
    if s > 0 then out[#out + 1] = s .. "s" end
    if c > 0 or #out == 0 then out[#out + 1] = c .. "c" end
    return table.concat(out, " ")
end
local function Stored(item)
    local ok, src = pcall(W.Market.Source)
    local row = ok and D.Row(item, src and src.market) or nil
    return row and row.unit and { unit = row.unit, at = row.at } or nil
end
local function Selected() return L.Get(page and page.selected) end
local rollRows = setmetatable({}, { __mode = "k" })
local function Roll(d)   -- the exact roll's name, when the game can tell us
    local fake = rollRows[d]
    if not fake then
        fake = { item = d.item, info = AD.Info(d.item), itemKey = { itemID = d.item, itemLevel = 0, itemSuffix = d.suffix, battlePetSpeciesID = 0 } }
        rollRows[d] = fake
    end
    local ok, label = pcall(A.Variants.Describe, fake)
    return ok and label or nil
end

---------------------------------------------------------------------------
-- Price checks: one item at a time through W.AuctionReads.Search. Results are recorded by the read layer
-- (L.Observe) and shown in the rows; no page opens and nothing is bought.
---------------------------------------------------------------------------
local TRANSIENT = { "already pending", "busy", "awaiting", "not supplied", "supplied yet" }
local function Transient(why)
    for _, t in ipairs(TRANSIENT) do if tostring(why):find(t, 1, true) then return true end end
    return false
end
local function Step(p)
    local reads = W.AuctionReads
    if not p.queue then return end
    if not A.Live() then p.queue = nil; return end
    if #p.queue == 0 then
        if reads.Pending() == 0 then p.queue = nil; p.checked = p.total end
        return
    end
    if reads.Pending() > 0 then return end
    local e = p.queue[1]
    -- Same request Browse makes: a name browse (the exact-match filter is not used; rows are matched by item ID). (A search keyed from an item ID alone is never answered for
    -- gear, which would leave the read layer uncertain.)
    local name = AD.Info(e.item).name
    local ok, why
    if not name then AD.Request(e.item, true); ok, why = false, "item name not supplied yet"
    else
        local query, reason = reads.BrowseQuery({ text = name })
        if not query then ok, why = false, reason
        else
            L.awaiting = { query = query, item = e.item, suffix = e.suffix or 0, key = e.key }
            ok, why = reads.Begin("browse", query)
            if not ok then L.awaiting = nil end
        end
    end
    if ok then
        table.remove(p.queue, 1)
        p.searched = (p.searched or 0) + 1
    elseif Transient(why) then
        p.retry[e.key] = (p.retry[e.key] or 0) + 1
        if p.retry[e.key] > 6 then
            table.remove(p.queue, 1); A.Note("Skipped an item the game would not look up: " .. AD.Info(e.item).name)
        else C_Timer.NewTimer(1.5, function() A.Schedule() end) end
    else
        p.queue = nil; A.Note(why or "Checking stopped.")
    end
end
local function Queue(p, entries)
    local q = {}
    for _, e in ipairs(entries) do q[#q + 1] = { key = e.key, item = e.item, suffix = e.suffix } end
    if #q == 0 then return end
    p.queue, p.total, p.searched, p.retry, p.checked = q, #q, 0, {}, nil
    Step(p); A.Schedule()
end
V.Queue = Queue
V.Busy = function() return page and page.queue ~= nil end

-- View Auctions: opens Browse results for this item. An exact roll opens only that roll, never a broader search.
local function ViewAuctions(d)
    local suffix = d.suffix or 0
    if not A.Live() then
        if suffix > 0 then A.Note("An exact roll can only be viewed at an auctioneer; a wider search could show other rolls.") return end
        A.OpenBrowse(d.item, d.qty, { live = true }); return
    end
    if suffix > 0 and not L.KnownKey(d.item, suffix) then
        A.Note("Exact roll not found yet: showing every roll of this item. Choose yours from the results.")
        suffix = 0
    end
    A.OpenBrowse(d.item, d.qty, { live = true, suffix = suffix })
end

---------------------------------------------------------------------------
-- Goals popover: Wanted quantity and Max price per item, both optional.
---------------------------------------------------------------------------
local goals
local function Goals()
    if goals then return goals end
    local f = CreateFrame("Frame", "TwichUIAuctionListGoals", UIParent)
    f:SetFrameStrata("FULLSCREEN_DIALOG"); f:SetClampedToScreen(true); f:EnableMouse(true); f:Hide(); f:SetSize(310, 292)
    UI.Panel(f, "card")
    local catcher = CreateFrame("Button", nil, UIParent)
    catcher:SetAllPoints(UIParent); catcher:SetFrameStrata("FULLSCREEN"); catcher:Hide()
    catcher:SetScript("OnClick", function() f:Hide() end)
    f.title = A.Text(f, "", 15, 14, -12, -14, UI.K.bronzeText)
    A.Text(f, "Wanted quantity (optional)", 12, 14, -42, -14, UI.K.textDim)
    f.qty = UI.L.EditBox(f, 110, 28); UI.CL.Dress(f.qty, "field")
    f.qty:SetPoint("TOPLEFT", 14, -60); f.qty:SetMaxLetters(6); f.qty:SetNumeric(true)
    local qnote = A.Text(f, "Counted from your bags only. The bank and your other characters are not included.", 11, 14, -92, -14, UI.K.textDim)
    qnote:SetWordWrap(true); qnote:SetHeight(30)
    A.Text(f, "Max price per item (optional)", 12, 14, -130, -14, UI.K.textDim)
    f.price = UI.Search(f, 170, 28, "e.g. 12g 50s")
    f.price:SetPoint("TOPLEFT", 14, -148); f.price:SetMaxLetters(14)
    f.price:HookScript("OnTextChanged", function(self) self.hint:SetShown(self:GetText() == "" and not self:HasFocus()) end)
    local pnote = A.Text(f, "A live price at or below this is highlighted. It never buys anything.", 11, 14, -180, -14, UI.K.textDim)
    pnote:SetWordWrap(true); pnote:SetHeight(30)
    f.done = UI.Button(f, "Done", 96, "primary", function() f:Hide() end, 28)
    f.done:SetPoint("BOTTOMLEFT", 14, 50)
    f.view = UI.Button(f, "View Auctions", 120, "secondary", function()
        local e = f.entry
        f:Hide()
        if e then ViewAuctions(e) end
    end, 28)
    f.view:SetPoint("LEFT", f.done, "RIGHT", 8, 0)
    f.remove = UI.Button(f, "Remove from list", 140, "secondary", function()
        if f.entry and f.list then f.skip = true; L.Remove(f.list, f.entry.key) end
        f:Hide(); if page then A.Render() end
    end, 26)
    f.remove:SetPoint("BOTTOMLEFT", 14, 14)
    UI.Tip(f.remove, "Remove from list", "Removes this item from this list only. Other lists keep it.")
    UI.Tip(f.view, "View Auctions", "Opens this item's current auctions in Browse. Nothing is bought.")
    local function Enter() f:Hide() end
    f.qty:SetScript("OnEnterPressed", Enter); f.price:SetScript("OnEnterPressed", Enter)
    f.qty:SetScript("OnEscapePressed", Enter); f.price:SetScript("OnEscapePressed", Enter)
    function f:Commit()
        local e = self.entry
        if not (e and self.list) then return end
        local qtext = self.qty:GetText()
        local n = tonumber(qtext)
        if qtext == "" then L.SetQty(self.list, e.key, nil) elseif n and n >= 1 then L.SetQty(self.list, e.key, n) end
        local copper, blank = L.ParseMoney(self.price:GetText())
        if copper == false then A.Note("Max price: enter an amount like 12g 50s, or leave it blank.")
        elseif blank then L.SetPrice(self.list, e.key, nil)
        elseif not L.SetPrice(self.list, e.key, copper) then A.Note("That max price is not valid.") end
    end
    f:SetScript("OnShow", function() catcher:Show() end)
    f:SetScript("OnHide", function(self)
        catcher:Hide()
        if not self.skip then self:Commit() end
        self.skip = nil
        if page and A.Mode() == "lists" then A.Render() end
    end)
    if UISpecialFrames then tinsert(UISpecialFrames, "TwichUIAuctionListGoals") end
    goals = f
    return f
end
function V.EditGoals(anchor, listID, entry)
    local f = Goals()
    if f:IsShown() then f:Hide() end
    f.list, f.entry, f.skip = listID, entry, nil
    f.title:SetText(AD.Info(entry.item).name or ("Item " .. entry.item))
    f.qty:SetText(entry.qty and tostring(entry.qty) or ""); f.price:SetText(MoneyText(entry.price))
    f.price.hint:SetShown(f.price:GetText() == "")
    f.view:SetEnabled((entry.suffix or 0) == 0 or A.Live())
    f:ClearAllPoints(); f:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
    f:Show(); f:Raise()
    f.qty:SetFocus()
end

---------------------------------------------------------------------------
-- Item rows
---------------------------------------------------------------------------
local function MakeRow(parent)
    local r = CreateFrame("Button", nil, parent)
    UI.Hover(r)
    r.pic = UI.ItemIcon(r, 36); r.pic:SetPoint("LEFT", 8, 0)
    local function Line(size, y, color)
        local t = UI.Text(r, size, color or UI.K.text); t:SetJustifyH("LEFT"); t:SetWordWrap(false)
        t:SetPoint("TOPLEFT", 54, y); t:SetPoint("RIGHT", -NAME_R, 0)
        return t
    end
    r.name = Line(14, -8)
    r.need = Line(13, -27)
    r.detail = Line(11, -44, UI.K.textDim)
    r.main = UI.Text(r, 13, UI.K.text); r.main:SetWidth(132); r.main:SetJustifyH("CENTER"); r.main:SetPoint("RIGHT", -RIGHT.price, 9)
    r.sub = UI.Text(r, 11, UI.K.textDim); r.sub:SetWidth(132); r.sub:SetJustifyH("CENTER"); r.sub:SetPoint("RIGHT", -RIGHT.price, -9)
    r.check = UI.Button(r, "Check price", 86, "secondary", function()
        local d = r.data
        if d then Queue(page, { d }) end
    end, 26)
    r.check:SetPoint("RIGHT", -RIGHT.check, 0)
    UI.Tip(r.check, "Check price", "Looks up this item's lowest live price and shows it here. Nothing opens and nothing is bought.")
    r.edit = UI.Button(r, "Edit", 46, "secondary", function()
        local d, list = r.data, Selected()
        if d and list then V.EditGoals(r.edit, list.id, d) end
    end, 26)
    r.edit:SetPoint("RIGHT", -RIGHT.edit, 0)
    UI.Tip(r.edit, "Edit goals", "Set a wanted quantity and a max price per item, or remove this item from the list.")
    for _, child in ipairs({ r.check, r.edit }) do r:Follow(child) end
    r:RegisterForClicks("LeftButtonUp")
    r:SetScript("OnClick", function(self) if self.data then ViewAuctions(self.data) end end)
    r.TipEnter = function(self)
        local d = self.data
        if not (d and GameTooltip) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(d.item)
        GameTooltip:AddLine("Click to view this item's auctions in Browse.", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end
    r.TipLeave = function(self) R.Interact.HideTip(self) end
    r.fill = function(self, d)
        self.data = d
        local info = AD.Info(d.item)
        if not info.known then AD.Request(d.item, true) end
        local title = info.name or ("Item " .. d.item)
        if (d.suffix or 0) > 0 then
            local roll = Roll(d)
            title = title .. " |cff9d9d9d· " .. (roll and (roll .. " (exact roll)") or "exact roll") .. "|r"
        end
        self.pic.tex:SetTexture(info.icon or UI.ICON_BLANK)
        self.name:SetText(title); UI.ItemQuality(self.name, info.quality)

        -- Quantity: "Need 12" first, then "8 in bags / 20 wanted". No goal means a wishlist entry, not a shortage.
        local bags, verified = L.Bags(d)
        local short = L.Shortfall(d, bags, verified)
        local detail = {}
        if not d.qty then
            self.need:SetText("Wishlist"); UI.Paint(self.need, UI.K.textDim)
            if bags ~= nil and verified then detail[#detail + 1] = bags .. " in bags" end
        elseif bags == nil then
            self.need:SetText("Bag count unavailable"); UI.Paint(self.need, WARN)
            detail[#detail + 1] = d.qty .. " wanted"
        elseif short == nil then
            self.need:SetText("Can't verify this exact roll in your bags"); UI.Paint(self.need, WARN)
            detail[#detail + 1] = d.qty .. " wanted"
        elseif short > 0 then
            self.need:SetText("Need " .. short); UI.Paint(self.need, UI.K.bronzeText)
            detail[#detail + 1] = bags .. " in bags / " .. d.qty .. " wanted"
        else
            self.need:SetText("Enough in bags"); UI.Paint(self.need, GOOD)
            detail[#detail + 1] = bags .. " in bags / " .. d.qty .. " wanted"
        end
        if d.price then detail[#detail + 1] = "Max " .. MoneyText(d.price) .. " each" end
        self.detail:SetText(table.concat(detail, " · "))

        -- Price: live, last seen, no listings and not checked stay distinct. A cached price never meets a goal.
        local reads = W.AuctionReads
        local st = L.Status(d.key, Stored(d.item), GetTime(), time(), reads.epoch)
        local hit = L.AtTarget(d, st)
        if st.state == "live" then
            self.main:SetText(UI.Money(st.unit)); UI.Paint(self.main, hit and GOOD or UI.K.text)
            self.sub:SetText(hit and "Live · within your max" or "Lowest live price, each")
            UI.Paint(self.sub, hit and GOOD or UI.K.textDim)
        elseif st.state == "none" then
            self.main:SetText("No listings"); UI.Paint(self.main, UI.K.text)
            self.sub:SetText("Checked just now"); UI.Paint(self.sub, UI.K.textDim)
        elseif st.state == "last" then
            self.main:SetText(UI.Money(st.unit)); UI.Paint(self.main, UI.K.textDim)
            self.sub:SetText("Last seen " .. UI.Ago(st.at)); UI.Paint(self.sub, UI.K.textDim)
        elseif st.state == "none-old" then
            self.main:SetText("No listings"); UI.Paint(self.main, UI.K.textDim)
            self.sub:SetText("Checked " .. UI.Ago(st.at)); UI.Paint(self.sub, UI.K.textDim)
        else
            self.main:SetText("Not checked yet"); UI.Paint(self.main, UI.K.textDim); self.sub:SetText("")
        end
        self.status, self.atTarget, self.shortfall = st, hit, short
        self.check:SetEnabled(A.Live() and reads.Available() and page.queue == nil)
        self:SetSelected(hit)
    end
    return r
end

---------------------------------------------------------------------------
-- Left pane: My Lists
---------------------------------------------------------------------------
local function ListRow(parent)
    local r = CreateFrame("Button", nil, parent)
    UI.Hover(r)
    r.text = UI.Text(r, 14, UI.K.bronzeText); r.text:SetJustifyH("LEFT"); r.text:SetWordWrap(false)
    r.text:SetPoint("TOPLEFT", 12, -7); r.text:SetPoint("RIGHT", -8, 0)
    r.count = UI.Text(r, 11, UI.K.textDim); r.count:SetJustifyH("LEFT")
    r.count:SetPoint("TOPLEFT", 12, -25); r.count:SetPoint("RIGHT", -8, 0)
    r:SetScript("OnClick", function(self)
        if not self.data then return end
        page.selected = self.data.id; page.naming = nil; page.checked = nil
        A.Render()
    end)
    r.fill = function(self, list)
        self.data = list
        self.text:SetText(list.name)
        local n = #(list.items or {})
        self.count:SetText(n .. (n == 1 and " item" or " items"))
        self:SetSelected(page.selected == list.id)
    end
    return r
end
local function Naming(p, mode)
    local list = Selected()
    if mode == "rename" and not list then return end
    p.naming = mode
    p.nameBox:SetText(mode == "rename" and list.name or ""); p.nameBox:Show(); p.nameBox:SetFocus()
    A.Render()
end
local function FinishNaming(p)
    local text, mode = p.nameBox:GetText(), p.naming
    if not mode then return end
    if mode == "new" then
        local id, why = L.Create(text)
        if not id then A.Note(why or "Could not create the list."); return end
        p.selected = id
    else
        local list = Selected()
        if list and not L.Rename(list.id, text) then A.Note("Enter a list name."); return end
    end
    p.naming = nil; p.nameBox:Hide(); p.nameBox:ClearFocus()
    A.Render()
end
function V.Options(anchor)
    local list = Selected()
    if not list then return end
    A.ActionMenu(anchor, {
        { text = "Rename list", run = function() Naming(page, "rename") end },
        { text = "Delete list", run = function()
            A.ActionMenu(anchor, {
                { text = "Yes, delete \"" .. UI.Shorten(list.name, 18) .. "\"", run = function()
                    L.Delete(list.id); page.selected = nil; A.Render()
                end },
                { text = "Keep it", quiet = true },
            })
        end },
    })
end

---------------------------------------------------------------------------
-- Add Items: go to Browse with a banner naming the list and a way back. It reuses Browse's bookmarks.
---------------------------------------------------------------------------
function V.BeginAdd(id)
    local list = L.Get(id)
    if not list then return false end
    V.adding = id
    A.Go("browse")
    local root, browse = A.Frame(), A.views.browse
    if not (root and root.content and browse) then return false end
    local bar = root.addBar
    if not bar then
        bar = CreateFrame("Frame", nil, root.content); UI.Panel(bar, "card"); bar:SetHeight(34)
        bar:SetPoint("TOPLEFT", 0, 0); bar:SetPoint("TOPRIGHT", 0, 0)
        bar.text = UI.Text(bar, 13, UI.K.text); bar.text:SetPoint("LEFT", 12, 0); bar.text:SetPoint("RIGHT", -140, 0)
        bar.text:SetJustifyH("LEFT"); bar.text:SetWordWrap(false)
        bar.back = UI.Button(bar, "Back to list", 116, "secondary", function() V.EndAdd(true) end, 24)
        bar.back:SetPoint("RIGHT", -6, 0)
        root.addBar = bar
    end
    bar.text:SetText("Adding to " .. list.name .. ". Click the bookmark on an item to save it there.")
    bar:Show()
    browse:ClearAllPoints()
    browse:SetPoint("TOPLEFT", root.content, "TOPLEFT", 0, -40); browse:SetPoint("BOTTOMRIGHT", root.content, "BOTTOMRIGHT", 0, 0)
    return true
end
function V.EndAdd(back)
    local root, browse = A.Frame(), A.views.browse
    V.adding = nil
    if root and root.addBar then root.addBar:Hide() end
    if root and root.content and browse then browse:ClearAllPoints(); browse:SetAllPoints(root.content) end
    if back then A.Go("lists") end
end
A.OnPage = function(key) if V.adding and key ~= "browse" then V.EndAdd(false) end end

---------------------------------------------------------------------------
-- Page
---------------------------------------------------------------------------
local function Build(p)
    page = p
    p.queue = nil
    local card = A.Card(p, "My Lists", 100); p.pickCard = card
    card:SetWidth(214); card:SetPoint("TOPLEFT", 0, 0); card:SetPoint("BOTTOMLEFT", 0, 0)
    p.newButton = UI.Button(card, "+ New List", 194, "primary", function() Naming(p, "new") end, 30)
    p.newButton:SetPoint("TOPLEFT", 10, -38)
    p.nameBox = UI.Search(card, 100, 30, "List name…")
    p.nameBox:SetPoint("TOPLEFT", 10, -38); p.nameBox:SetPoint("TOPRIGHT", -10, -38); p.nameBox:SetMaxLetters(L.NAME_MAX); p.nameBox:Hide()
    p.nameBox:SetScript("OnEnterPressed", function() FinishNaming(p) end)
    p.nameBox:SetScript("OnEscapePressed", function(self) p.naming = nil; self:Hide(); self:ClearFocus(); A.Render() end)
    p.nameBox:HookScript("OnTextChanged", function(self) self.hint:SetShown(self:GetText() == "" and not self:HasFocus()) end)
    p.pick = UI.List(card, 46, ListRow, 360, false, true)
    p.pick.box:SetPoint("TOPLEFT", 6, -78); p.pick.box:SetPoint("BOTTOMRIGHT", -6, 8)

    local body = A.Card(p, "", 100); p.body = body
    body:SetPoint("TOPLEFT", card, "TOPRIGHT", 10, 0); body:SetPoint("BOTTOMRIGHT", 0, 0)
    body.heading:Hide()
    -- Header: name, summary and the one primary action.
    p.title = UI.Text(body, 20, UI.K.bronzeText, "serif"); p.title:SetJustifyH("LEFT"); p.title:SetWordWrap(false)
    p.title:SetPoint("TOPLEFT", 16, -14); p.title:SetPoint("RIGHT", -190, 0)
    p.summary = UI.Text(body, 12, UI.K.textDim); p.summary:SetJustifyH("LEFT")
    p.summary:SetPoint("TOPLEFT", 16, -42); p.summary:SetPoint("RIGHT", -190, 0)
    p.options = UI.Button(body, "Options", 66, "secondary", function() V.Options(p.options) end, 30)
    p.options:SetPoint("TOPRIGHT", -12, -12)
    UI.Tip(p.options, "List options", "Rename or delete this list.")
    p.addItems = UI.Button(body, "+ Add Items", 108, "primary", function()
        local list = Selected()
        if list then V.BeginAdd(list.id) end
    end, 30)
    p.addItems:SetPoint("RIGHT", p.options, "LEFT", -8, 0)
    UI.Tip(p.addItems, "Add items", "Opens Browse. Use the bookmark on any item to save it to this list.")
    -- Price actions: secondary, and named for what they do (they update prices here, they don't open results).
    p.checkAll = UI.Button(body, "Check Prices", 112, "secondary", function()
        local list = Selected()
        if list then Queue(p, L.Items(list.id)) end
    end, 28)
    p.checkAll:SetPoint("TOPLEFT", 16, -70)
    UI.Tip(p.checkAll, "Check Prices", "Looks up the lowest live price for every item in this list, one at a time, and shows it in the rows. Nothing opens and nothing is bought.")
    p.checkMissing = UI.Button(body, "Check Missing", 140, "secondary", function()
        local list = Selected()
        if list then Queue(p, L.Missing(list.id)) end
    end, 28)
    p.checkMissing:SetPoint("LEFT", p.checkAll, "RIGHT", 8, 0)
    UI.Tip(p.checkMissing, "Check Missing", "Checks only the items you still need: they have a wanted quantity that your bags (bank and alts are not counted) don't cover, or an exact roll that can't be verified. Wishlist items and covered items are skipped.")
    p.status = UI.Text(body, 12, UI.K.textDim); p.status:SetJustifyH("LEFT"); p.status:SetWordWrap(false)
    -- The rows' own compact section, directly under the header.
    p.list = UI.List(body, ROW_H, MakeRow, 360, false, true)
    p.list.box:SetPoint("TOPLEFT", 12, -108); p.list.box:SetPoint("TOPRIGHT", -12, -108)
    -- Empty states: one obvious action each.
    local e = CreateFrame("Frame", nil, body); p.empty = e
    e:SetPoint("TOPLEFT", 24, -90); e:SetPoint("BOTTOMRIGHT", -24, 24)
    e.title = UI.Text(e, 20, UI.K.bronzeText, "serif"); e.title:SetPoint("TOP", 0, -50); e.title:SetWidth(380)
    e.text = UI.Text(e, 13, UI.K.textDim); e.text:SetPoint("TOP", e.title, "BOTTOM", 0, -12); e.text:SetWidth(380)
    e.text:SetWordWrap(true); e.text:SetJustifyH("CENTER")
    e.action = UI.Button(e, "", 150, "primary", function()
        if e.mode == "none" then Naming(p, "new") else local l = Selected(); if l then V.BeginAdd(l.id) end end
    end, 32)
    e.action:SetPoint("TOP", e.text, "BOTTOM", 0, -20)
    p.events = CreateFrame("Frame", nil, p)
    p.events:SetScript("OnEvent", function() if A.Mode() == "lists" then A.Schedule() end end)
end

local function Render(p)
    local lists = L.Lists()
    if not L.Get(p.selected) then p.selected = lists[1] and lists[1].id or nil end
    for _, ev in ipairs({ "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED" }) do p.events:RegisterEvent(ev) end
    if p.queue then Step(p) end
    p.pick:SetData(lists)
    p.nameBox:SetShown(p.naming ~= nil); p.newButton:SetShown(p.naming == nil)
    local list = Selected()
    local items = list and L.Items(list.id) or {}
    local live = A.Live() and W.AuctionReads.Available()
    local idle = p.queue == nil
    local none, empty = list == nil, list ~= nil and #items == 0
    -- Header
    for _, w in ipairs({ p.title, p.summary, p.options }) do w:SetShown(list ~= nil) end
    p.addItems:SetShown(list ~= nil and not empty)
    p.title:SetText(list and list.name or "")
    local goals, needed = 0, 0
    for _, e in ipairs(items) do
        if e.qty then goals = goals + 1; if L.Needs(e) then needed = needed + 1 end end
    end
    local summary = #items .. (#items == 1 and " item" or " items")
    if goals > 0 then summary = summary .. " · " .. (needed > 0 and (needed .. " still needed") or "everything covered") end
    p.summary:SetText(list and summary or "")
    -- Price actions
    local show = list ~= nil and not empty
    p.checkAll:SetShown(show); p.checkMissing:SetShown(show and goals > 0)
    local missing = show and goals > 0 and #L.Missing(list.id) or 0
    p.checkAll:SetEnabled(show and live and idle)
    p.checkMissing.text:SetText("Check Missing" .. (missing > 0 and (" (" .. missing .. ")") or ""))
    p.checkMissing:SetEnabled(missing > 0 and live and idle)
    p.status:ClearAllPoints()
    p.status:SetPoint("LEFT", goals > 0 and p.checkMissing or p.checkAll, "RIGHT", 12, 0); p.status:SetPoint("RIGHT", -16, 0)
    p.status:SetShown(show)
    if p.queue then
        local done = math.max(0, (p.searched or 0) - (W.AuctionReads.Pending() > 0 and 1 or 0))
        p.status:SetText("Checking prices… " .. done .. " of " .. (p.total or 0))
    elseif not live then p.status:SetText("Prices can only be checked at an auctioneer.")
    elseif p.checked then p.status:SetText("Prices checked. Nothing was bought.")
    else p.status:SetText("") end
    -- Item section: only as tall as its rows, scrolling when the list is long.
    p.list.box:SetShown(show)
    if show then
        local room = (p.body:GetHeight() or 0) - 124
        if room < ROW_H then room = 360 end
        p.list.box:SetHeight(math.min(room, #items * ROW_H + 8))
        p.list:SetData(items)
    end
    -- Empty states
    p.empty:SetShown(none or empty)
    if none or empty then
        p.empty.mode = none and "none" or "empty"
        p.empty.title:SetText(none and "Create your first list" or "Add items from Browse")
        p.empty.text:SetText(none and "A list keeps the items you want to buy, with how many you need and the most you'll pay for each."
            or "Save an item with the bookmark on any Browse result and it appears here.")
        p.empty.action.text:SetText(none and "+ New List" or "+ Add Items")
    end
end
local function Release(p)
    p.queue = nil; p.naming = nil
    if p.events then p.events:UnregisterAllEvents() end
    if p.nameBox then p.nameBox:Hide() end
    if A.CloseSaveMenu then A.CloseSaveMenu() end
    if goals then goals:Hide() end
end
A.Register("lists", { Build = Build, Render = Render, Release = Release })
