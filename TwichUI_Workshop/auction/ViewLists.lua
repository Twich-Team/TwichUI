-- Lists tab: saved item lists with optional target quantity and target unit
-- price, bags-only counts, shortfall and the lowest available price. Opening a
-- list never scans; searches are explicit, sequential and use the same read
-- layer (and its throttling) as Browse. Nothing here buys anything.
local R, W = TwichUI, TwichUI.Workshop
local A, UI, L, AD, D = W.AuctionUI, W.UI, W.AuctionLists, W.AdvisorData, W.AuctionBrowseData
local V = {}
A.Lists = V
local page
local GOOD = { 0.45, 0.88, 0.5 }
-- Column edges, measured from the row's right edge (width).
local COL = { remove = { 8, 22 }, search = { 36, 66 }, status = { 112, 150 }, price = { 270, 84 }, need = { 362, 56 }, bags = { 424, 56 }, qty = { 486, 56 } }
local NAME_RIGHT, ROW_H = 552, 52
local RAIL = 20 -- list box inset + scroll rail, for header alignment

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

---------------------------------------------------------------------------
-- Search queue: one item at a time through W.AuctionReads.Search.
---------------------------------------------------------------------------
local TRANSIENT = { "already pending", "busy", "awaiting", "not supplied" }
local function Transient(why)
    for _, t in ipairs(TRANSIENT) do if tostring(why):find(t, 1, true) then return true end end
    return false
end
local function Step(p)
    local reads = W.AuctionReads
    if not p.queue or #p.queue == 0 then p.queue = nil; return end
    if not A.Live() then p.queue = nil; return end
    if reads.Pending() > 0 then return end
    local e = p.queue[1]
    local ok, why = reads.Search({ itemID = e.item, itemLevel = 0, itemSuffix = e.suffix or 0, battlePetSpeciesID = 0 })
    if ok then
        table.remove(p.queue, 1)
        p.searched = (p.searched or 0) + 1
    elseif Transient(why) then
        p.retry[e.key] = (p.retry[e.key] or 0) + 1
        if p.retry[e.key] > 6 then
            table.remove(p.queue, 1); A.Note("Skipped an item the game would not search: " .. AD.Info(e.item).name)
        else C_Timer.NewTimer(1.5, function() A.Schedule() end) end
    else
        p.queue = nil; A.Note(why or "Search stopped.")
    end
end
local function Queue(p, entries)
    local q = {}
    for _, e in ipairs(entries) do q[#q + 1] = { key = e.key, item = e.item, suffix = e.suffix } end
    if #q == 0 then return end
    p.queue, p.total, p.searched, p.retry = q, #q, 0, {}
    Step(p); A.Schedule()
end
V.Queue = Queue
V.Busy = function() return page and page.queue ~= nil end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------
local function Commit(r)
    local d, list = r.data, Selected()
    if not (d and list) then return end
    local qtext, ptext = r.qty:GetText(), r.price:GetText()
    local n = tonumber(qtext)
    if qtext == "" or (n and n >= 1) then L.SetQty(list.id, d.key, qtext ~= "" and n or nil) end
    local copper, blank = L.ParseMoney(ptext)
    if copper == false then A.Note("Enter a price like 12g 50s.")
    elseif blank then L.SetPrice(list.id, d.key, nil)
    elseif not L.SetPrice(list.id, d.key, copper) then A.Note("That price is not valid.") end
    A.Render()
end
local function Edit(r, name, numeric)
    local box = UI.L.EditBox(r, COL[name][2], 26); UI.CL.Dress(box, "field")
    box:SetPoint("RIGHT", -COL[name][1], 0); box:SetJustifyH("CENTER"); box:SetMaxLetters(numeric and 6 or 14)
    if numeric then box:SetNumeric(true) end
    box:SetScript("OnEscapePressed", function(self) r.revert = true; self:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEditFocusLost", function()
        if r.revert then r.revert = nil; if page then A.Render() end return end
        Commit(r)
    end)
    return box
end
local function Cell(r, name, size)
    local fs = UI.Text(r, size or 13, UI.K.text)
    fs:SetWidth(COL[name][2]); fs:SetJustifyH("CENTER"); fs:SetPoint("RIGHT", -COL[name][1], 0)
    return fs
end
local function MakeRow(parent)
    local r = CreateFrame("Button", nil, parent)
    UI.Hover(r)
    r.pic = UI.ItemIcon(r, 34); r.pic:SetPoint("LEFT", 8, 0)
    r.name = A.Text(r, "", 14, 50, 0, -NAME_RIGHT)
    r.name:ClearAllPoints(); r.name:SetPoint("LEFT", 50, 0); r.name:SetPoint("RIGHT", -NAME_RIGHT, 0)
    r.qty = Edit(r, "qty", true)
    r.bags = Cell(r, "bags")
    r.need = Cell(r, "need")
    r.price = Edit(r, "price", false)
    r.main = UI.Text(r, 13, UI.K.text); r.main:SetWidth(COL.status[2]); r.main:SetJustifyH("CENTER")
    r.main:SetPoint("RIGHT", -COL.status[1], 8)
    r.sub = UI.Text(r, 11, UI.K.textDim); r.sub:SetWidth(COL.status[2]); r.sub:SetJustifyH("CENTER")
    r.sub:SetPoint("RIGHT", -COL.status[1], -9)
    r.search = UI.Button(r, "Search", COL.search[2], "secondary", function()
        local d = r.data
        if d then Queue(page, { d }) end
    end, 26)
    r.search:SetPoint("RIGHT", -COL.search[1], 0)
    r.remove = UI.Glyph(r, "-", function()
        local d, list = r.data, Selected()
        if d and list then L.Remove(list.id, d.key); A.Render() end
    end, 22)
    r.remove:SetPoint("RIGHT", -COL.remove[1], 0)
    UI.Tip(r.remove, "Remove from list", "Removes this item from this list only. Other lists keep it.")
    for _, child in ipairs({ r.qty, r.price, r.search, r.remove }) do r:Follow(child) end
    r:RegisterForClicks("LeftButtonUp")
    r:SetScript("OnClick", function(self)
        local d = self.data
        if d then A.OpenBrowse(d.item, d.qty, { live = true }) end
    end)
    r.TipEnter = function(self)
        local d = self.data
        if not (d and GameTooltip) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(d.item)
        GameTooltip:AddLine("Click to view this item's listings in Browse.", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end
    r.TipLeave = function(self) R.Interact.HideTip(self) end
    r.fill = function(self, d)
        self.data = d
        local info = AD.Info(d.item)
        if not info.known then AD.Request(d.item, true) end
        local title = info.name or ("Item " .. d.item)
        if (d.suffix or 0) > 0 then title = title .. " |cff9d9d9d(variant " .. d.suffix .. ")|r" end
        self.pic.tex:SetTexture(info.icon or UI.ICON_BLANK)
        self.name:SetText(title); UI.ItemQuality(self.name, info.quality)
        if not self.qty:HasFocus() then self.qty:SetText(d.qty and tostring(d.qty) or "") end
        if not self.price:HasFocus() then self.price:SetText(MoneyText(d.price)) end
        -- Bags only: no bank, no alts.
        local bags = L.BagCount(d.item)
        self.bags:SetText(bags ~= nil and tostring(bags) or "—")
        local short = L.Shortfall(d, bags)
        if short == nil then self.need:SetText("—"); UI.Paint(self.need, UI.K.textDim)
        elseif short > 0 then self.need:SetText("Need " .. short); UI.Paint(self.need, UI.K.bronzeText)
        else self.need:SetText("Covered"); UI.Paint(self.need, GOOD) end
        local reads = W.AuctionReads
        local st = L.Status(d.key, Stored(d.item), GetTime(), time(), reads.epoch)
        local hit = L.AtTarget(d, st)
        if st.state == "live" then
            self.main:SetText(UI.Money(st.unit)); UI.Paint(self.main, hit and GOOD or UI.K.text)
            self.sub:SetText(hit and "Live quote · at target" or "Live quote")
        elseif st.state == "none" then
            self.main:SetText("No listings"); UI.Paint(self.main, UI.K.text); self.sub:SetText("Live quote")
        elseif st.state == "last" then
            self.main:SetText(UI.Money(st.unit)); UI.Paint(self.main, UI.K.textDim)
            self.sub:SetText("Last seen " .. UI.Ago(st.at))
        elseif st.state == "none-old" then
            self.main:SetText("No listings"); UI.Paint(self.main, UI.K.textDim)
            self.sub:SetText("Seen " .. UI.Ago(st.at))
        else
            self.main:SetText("Not checked"); UI.Paint(self.main, UI.K.textDim); self.sub:SetText("")
        end
        self.status, self.atTarget = st, hit
        self.search:SetEnabled(A.Live() and reads.Available() and page.queue == nil)
        self:SetSelected(hit)
    end
    return r
end

---------------------------------------------------------------------------
-- Page
---------------------------------------------------------------------------
local function ListRow(parent)
    local r = CreateFrame("Button", nil, parent)
    UI.Hover(r)
    r.text = A.Text(r, "", 14, 12, 0, -50); r.text:ClearAllPoints()
    r.text:SetPoint("LEFT", 12, 0); r.text:SetPoint("RIGHT", -44, 0)
    r.count = UI.Text(r, 12, UI.K.textDim); r.count:SetPoint("RIGHT", -10, 0); r.count:SetWidth(32); r.count:SetJustifyH("RIGHT")
    r:SetScript("OnClick", function(self)
        if not self.data then return end
        page.selected = self.data.id; page.confirm = nil; page.naming = nil
        A.Render()
    end)
    r.fill = function(self, list)
        self.data = list
        self.text:SetText(list.name); UI.Paint(self.text, UI.K.bronzeText)
        self.count:SetText(tostring(#(list.items or {})))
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
local function Build(p)
    page = p
    p.queue = nil
    local card = A.Card(p, "Lists", 100); p.pickCard = card
    card:SetWidth(222); card:SetPoint("TOPLEFT", 0, 0); card:SetPoint("BOTTOMLEFT", 0, 0)
    p.pick = UI.List(card, 42, ListRow, 360, false, true)
    p.pick.box:SetPoint("TOPLEFT", 6, -36); p.pick.box:SetPoint("BOTTOMRIGHT", -6, 84)
    p.nameBox = UI.Search(card, 100, 26, "List name…")
    p.nameBox:SetPoint("BOTTOMLEFT", 8, 44); p.nameBox:SetPoint("BOTTOMRIGHT", -8, 44); p.nameBox:SetMaxLetters(L.NAME_MAX); p.nameBox:Hide()
    p.nameBox:SetScript("OnEnterPressed", function() FinishNaming(p) end)
    p.nameBox:SetScript("OnEscapePressed", function(self) p.naming = nil; self:Hide(); self:ClearFocus(); A.Render() end)
    p.nameBox:HookScript("OnTextChanged", function(self) self.hint:SetShown(self:GetText() == "" and not self:HasFocus()) end)
    p.newButton = UI.Button(card, "New", 62, "primary", function() Naming(p, "new") end, 28)
    p.newButton:SetPoint("BOTTOMLEFT", 8, 10)
    p.renameButton = UI.Button(card, "Rename", 70, "secondary", function() Naming(p, "rename") end, 28)
    p.renameButton:SetPoint("LEFT", p.newButton, "RIGHT", 4, 0)
    p.deleteButton = UI.Button(card, "Delete", 66, "danger", function()
        local list = Selected()
        if not list then return end
        if p.confirm ~= list.id then p.confirm = list.id; A.Render(); return end
        L.Delete(list.id); p.confirm = nil; p.selected = nil; A.Render()
    end, 28)
    p.deleteButton:SetPoint("LEFT", p.renameButton, "RIGHT", 4, 0)
    UI.Tip(p.deleteButton, "Delete list", "Click twice to delete the selected list. Its items stay in your other lists.")

    local body = A.Card(p, "", 100); p.body = body
    body:SetPoint("TOPLEFT", card, "TOPRIGHT", 10, 0); body:SetPoint("BOTTOMRIGHT", 0, 0)
    p.title = body.heading
    p.searchAll = UI.Button(body, "Search All", 104, "primary", function()
        local list = Selected()
        if list then Queue(p, L.Items(list.id)) end
    end, 28)
    p.searchAll:SetPoint("TOPRIGHT", -12, -8)
    p.searchMissing = UI.Button(body, "Search Missing", 124, "secondary", function()
        local list = Selected()
        if list then Queue(p, L.Missing(list.id)) end
    end, 28)
    p.searchMissing:SetPoint("RIGHT", p.searchAll, "LEFT", -8, 0)
    p.summary = A.Text(body, "", 11, 12, -34, -12, UI.K.textDim)
    local function Head(text, name)
        local h = UI.Head(body, text, COL[name][2], "RIGHT")
        h:SetPoint("TOPRIGHT", -(COL[name][1] + RAIL), -58); h:SetJustifyH("CENTER")
        return h
    end
    p.itemHead = A.Text(body, "Item", 13, 14, -58, -NAME_RIGHT, UI.K.bronzeText)
    Head("Target", "qty"); Head("In bags", "bags"); Head("Need", "need"); Head("Target price", "price"); Head("Lowest price", "status")
    p.list = UI.List(body, ROW_H, MakeRow, 360, false, true)
    p.list.box:SetPoint("TOPLEFT", 4, -80); p.list.box:SetPoint("BOTTOMRIGHT", -4, 34)
    p.status = A.Text(body, "", 12, 12, -1, -12, UI.K.textDim)
    p.status:ClearAllPoints(); p.status:SetPoint("BOTTOMLEFT", 12, 10); p.status:SetPoint("RIGHT", -12, 0)
    UI.Tip(p.searchAll, "Search All", "Searches every item in this list, one at a time, at the auctioneer. Nothing is bought.")
    UI.Tip(p.searchMissing, "Search Missing", "Searches only items whose target quantity is above what is in your bags.")
    p.events = CreateFrame("Frame", nil, p)
    p.events:SetScript("OnEvent", function() if A.Mode() == "lists" then A.Schedule() end end)
end

local function Render(p)
    local lists = L.Lists()
    if not L.Get(p.selected) then p.selected = lists[1] and lists[1].id or nil end
    for _, e in ipairs({ "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED" }) do p.events:RegisterEvent(e) end
    p.pick:SetData(lists, "No lists yet. Press New, or use the bookmark in Browse.")
    p.nameBox:SetShown(p.naming ~= nil)
    local list = Selected()
    p.renameButton:SetEnabled(list ~= nil); p.deleteButton:SetEnabled(list ~= nil)
    p.deleteButton.text:SetText(list and p.confirm == list.id and "Sure?" or "Delete")
    p.title:SetText(list and list.name or "Lists")
    local items = list and L.Items(list.id) or {}
    local targets = list and L.HasTargets(list.id)
    local live = A.Live() and W.AuctionReads.Available()
    local idle = p.queue == nil
    p.searchAll:SetEnabled(list ~= nil and #items > 0 and live and idle)
    p.searchMissing:SetShown(targets == true)
    p.searchMissing:SetEnabled(targets == true and #L.Missing(list.id) > 0 and live and idle)
    p.summary:SetText(list and (#items .. (#items == 1 and " item" or " items") .. " · counts are bags only (no bank or alts)") or "")
    p.list:SetData(items, list and "Nothing saved here yet. Use the bookmark on a Browse result." or "Create a list to start.")
    if p.queue then
        p.status:SetText("Searching " .. math.min((p.searched or 0) + 1, p.total or 0) .. " of " .. (p.total or 0) .. "…")
        Step(p)
    elseif not live then p.status:SetText("Open the Auction House at an auctioneer to search. Saved lists are always editable.")
    else p.status:SetText("") end
end
local function Release(p)
    p.queue = nil; p.naming = nil; p.confirm = nil
    if p.events then p.events:UnregisterAllEvents() end
    if p.nameBox then p.nameBox:Hide() end
    if A.CloseSaveMenu then A.CloseSaveMenu() end
end
A.Register("lists", { Build = Build, Render = Render, Release = Release })
