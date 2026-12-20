-- Lists tab: "My Lists" on the left; on the right the selected list's header, its price actions and a compact section
-- of item rows. Quantity and max price are optional goals (a row with no quantity is a wishlist entry, not a shortage).
-- Opening a list never scans. Checking prices is explicit, one item at a time through the same read layer (and
-- throttling) as Browse; it only updates the prices shown here. Nothing in this file buys anything.
local R, W = TwichUI, TwichUI.Workshop
local A, UI, L, AD, D = W.AuctionUI, (W.AuctionUI.Style or W.UI), W.AuctionLists, W.AdvisorData, W.AuctionBrowseData
local V = {}
A.Lists = V
local page
local GOOD = { 0.45, 0.88, 0.5 }
local WARN = { 0.95, 0.72, 0.35 }
local ROW_H = 42
-- Right-hand columns, measured from the row's right edge: {offset, width}. Close together so a row scans across.
local COL = { buy = { 8, 88 }, price = { 100, 92 }, qty = { 204, 122 } }
local NAME_R = 336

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
    A.OpenBrowse(d.item, d.qty, { live = true, suffix = suffix, named = true })
end

-- Quick Buy reuses the existing flow. A commodity opens the existing quantity box (restock rows prefilled with the
-- shortfall, everything else 1), which then fetches a live quote, shows the total and asks for confirmation; gear is
-- bought one listing at a time, so it opens that item's live listings (an exact roll only by its own key). A cached
-- price on the row informs only: it is never handed to the purchase.
function V.BuyQuantity(d)
    local bags, verified = L.Bags(d)
    local short = L.Shortfall(d, bags, verified)
    return (short and short > 0) and short or 1
end
local function QuickBuy(d)
    if not (A.Live() and W.AuctionReads.Available()) then A.Note("Quick Buy works at an auctioneer."); return false end
    local suffix = d.suffix or 0
    local key = L.KnownKey(d.item, suffix)
    if suffix > 0 and not key then
        A.Note("Can't verify this exact roll's auction yet, so Quick Buy won't guess a different one. Search it in Browse once, then try again.")
        return false
    end
    local qty = V.BuyQuantity(d)
    local ok, info = pcall(C_AuctionHouse.GetItemKeyInfo, key or { itemID = d.item, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 })
    if ok and type(info) == "table" and W.Plain(info.isCommodity) == true then
        return A.QuickBuy({ item = d.item, itemKey = W.AuctionReads.Key({ itemID = d.item }), info = AD.Info(d.item) }, qty)
    end
    return A.OpenBrowse(d.item, qty, { live = true, suffix = suffix, named = true })
end
V.QuickBuy = QuickBuy

---------------------------------------------------------------------------
-- Goals popover: Wanted quantity and Max price per item, both optional.
---------------------------------------------------------------------------
local goals
local function Goals()
    if goals then return goals end
    local f = CreateFrame("Frame", "TwichUIAuctionListGoals", UIParent)
    f:SetFrameStrata("FULLSCREEN_DIALOG"); f:SetClampedToScreen(true); f:EnableMouse(true); f:Hide(); f:SetSize(310, 292)
    if UI.Popup then UI.Popup(f) else UI.Panel(f, "card") end
    local catcher = CreateFrame("Button", nil, UIParent)
    catcher:SetAllPoints(UIParent); catcher:SetFrameStrata("FULLSCREEN"); catcher:Hide()
    catcher:SetScript("OnClick", function() f:Hide() end)
    f.title = A.Text(f, "", 15, 14, -12, -14, UI.K.bronzeText)
    A.Text(f, "Wanted quantity (optional)", 12, 14, -42, -14, UI.K.textDim)
    f.qty = UI.L.EditBox(f, 110, 28); UI.CL.Dress(f.qty, "field")
    f.qty:SetPoint("TOPLEFT", 14, -60); f.qty:SetMaxLetters(6); f.qty:SetNumeric(true)
    local qnote = A.Text(f, "Counted from your bags only. The bank and your other characters are not included.", 11, 14, -92, -14, UI.K.textDim)
    qnote:SetWordWrap(true); qnote:SetHeight(30)
    A.Text(f, "Max price per item (price alert, optional)", 12, 14, -130, -14, UI.K.textDim)
    f.price = UI.Search(f, 170, 28, "e.g. 12g 50s")
    f.price:SetPoint("TOPLEFT", 14, -148); f.price:SetMaxLetters(14)
    f.price:HookScript("OnTextChanged", function(self) self.hint:SetShown(self:GetText() == "" and not self:HasFocus()) end)
    local pnote = A.Text(f, "Price alert: a live price at or below this turns green. It never buys anything.", 11, 14, -180, -14, UI.K.textDim)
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
    f:SetScript("OnShow", function() if not R.QuietForged then catcher:Show() end end)
    f:SetScript("OnHide", function(self)
        catcher:Hide()
        if not self.skip then self:Commit() end
        self.skip = nil;self.anchor=nil
        if page and A.Mode() == "lists" then A.Render() end
    end)
    if UISpecialFrames then tinsert(UISpecialFrames, "TwichUIAuctionListGoals") end
    goals = f
    return f
end
function V.EditGoals(anchor, listID, entry)
    local f = Goals()
    if f:IsShown() then f:Hide() end
    f.list, f.entry, f.skip, f.anchor = listID, entry, nil, anchor
    f.title:SetText(AD.Info(entry.item).name or ("Item " .. entry.item))
    f.qty:SetText(entry.qty and tostring(entry.qty) or ""); f.price:SetText(MoneyText(entry.price))
    f.price.hint:SetShown(f.price:GetText() == "")
    f.view:SetEnabled((entry.suffix or 0) == 0 or A.Live())
    f:ClearAllPoints(); f:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
    A.OpenPopup(f,anchor)
    f.qty:SetFocus()
end

---------------------------------------------------------------------------
-- Item rows
---------------------------------------------------------------------------
local function Sep(r)
    local t = UI.L.Solid(r, "ARTWORK", UI.K.text, 0.07)
    t:SetHeight(1); t:SetPoint("BOTTOMLEFT", 6, 0); t:SetPoint("BOTTOMRIGHT", -6, 0)
    return t
end
local function CommitQty(r)
    local d, list = r.data, Selected()
    if not (d and list) then return end
    local text = r.qty:GetText()
    local n = tonumber(text)
    if text == "" then L.SetQty(list.id, d.key, nil)
    elseif n and n >= 1 then L.SetQty(list.id, d.key, n) end
    A.Render()
end
local function MakeRow(parent)
    local r = CreateFrame("Button", nil, parent)
    UI.Hover(r)
    r.sep = Sep(r)
    -- Group heading mode: To restock / Watching / Stocked
    r.band = UI.L.Solid(r, "BACKGROUND", UI.K.bronzeText, 0.10); r.band:SetPoint("TOPLEFT", 2, 0); r.band:SetPoint("BOTTOMRIGHT", -2, 0)
    r.group = UI.Text(r, 12, UI.K.bronzeText); r.group:SetPoint("LEFT", 12, 0); r.group:SetJustifyH("LEFT")
    -- Item mode
    r.pic = UI.ItemIcon(r, 28); r.pic:SetPoint("LEFT", 8, 0)
    r.name = UI.Text(r, 13, UI.K.text); r.name:SetJustifyH("LEFT"); r.name:SetWordWrap(false)
    r.name:SetPoint("LEFT", 44, 0); r.name:SetPoint("RIGHT", -NAME_R, 0)
    -- In bags / Wanted: "3 / [10]" with Need 7 below; "Set quantity" when there is no goal.
    -- bags (44) + gap (8) + quantity field (70) = the 122-wide column; the field's hint is drawn on the field itself.
    r.bags = UI.Text(r, 13, UI.K.text); r.bags:SetJustifyH("RIGHT"); r.bags:SetWidth(44)
    r.qty = UI.L.EditBox(r, 70, 22); UI.CL.Dress(r.qty, "field")
    r.qty:SetPoint("RIGHT", -COL.qty[1], 7); r.qty:SetJustifyH("CENTER"); r.qty:SetMaxLetters(6); r.qty:SetNumeric(true)
    r.bags:SetPoint("RIGHT", r.qty, "LEFT", -8, 0)
    r.hint = UI.Text(r.qty, 11, UI.K.textDim); r.hint:SetPoint("CENTER", r.qty, "CENTER", 0, 0); r.hint:SetText("Set quantity")
    local function Hint() r.hint:SetShown(r.qty:GetText() == "" and not r.qty:HasFocus()) end
    r.qty:HookScript("OnTextChanged", Hint); r.qty:HookScript("OnEditFocusGained", Hint)
    r.qty:SetScript("OnEscapePressed", function(self) r.revert = true; self:ClearFocus() end)
    r.qty:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    r.qty:SetScript("OnEditFocusLost", function()
        Hint()
        if r.revert then r.revert = nil; A.Render(); return end
        CommitQty(r)
    end)
    UI.Tip(r.qty, "Wanted quantity", "How many you want to keep. Counted from your bags only; the bank and your other characters are not included. Leave it blank to just watch the item.")
    r.need = UI.Text(r, 11, UI.K.textDim); r.need:SetWidth(COL.qty[2]); r.need:SetJustifyH("CENTER")
    r.need:SetPoint("TOP", r.qty, "BOTTOM", -26, -1)
    r.price = UI.Text(r, 13, UI.K.text); r.price:SetWidth(COL.price[2]); r.price:SetJustifyH("CENTER"); r.price:SetPoint("RIGHT", -COL.price[1], 0)
    r.buy = UI.Button(r, "Quick Buy", COL.buy[2], "primary", function()
        if r.data then QuickBuy(r.data) end
    end, 26)
    r.buy:SetPoint("RIGHT", -COL.buy[1], 0)
    for _, child in ipairs({ r.qty, r.buy }) do r:Follow(child) end
    r:RegisterForClicks("LeftButtonUp")
    r:SetScript("OnClick", function(self)
        local d, list = self.data, Selected()
        if d and list and not self.isGroup then V.EditGoals(self.name, list.id, d) end
    end)
    r.TipEnter = function(self)
        local d = self.data
        if self.isGroup or not (d and GameTooltip) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(d.item)
        local st = self.status
        if st and st.state == "last" then GameTooltip:AddLine("Price is last seen " .. UI.Ago(st.at) .. ". Quick Buy fetches live listings.", 0.9, 0.7, 0.35, true)
        elseif st and st.state == "unchecked" then GameTooltip:AddLine("Price not checked yet. Use Refresh prices, or Quick Buy to see live listings.", 0.9, 0.7, 0.35, true) end
        GameTooltip:AddLine("Click for a price alert, View Auctions or Remove.", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end
    r.TipLeave = function(self) R.Interact.HideTip(self) end
    r.fill = function(self, row)
        self.isGroup = row.group ~= nil
        local group = self.isGroup
        self:EnableMouse(not group)
        self.band:SetShown(group); self.group:SetShown(group)
        for _, w in ipairs({ self.pic, self.name, self.bags, self.qty, self.need, self.price, self.buy }) do w:SetShown(not group) end
        if group then
            self.data = nil; self.hint:Hide()
            self.group:SetText(row.group .. "  " .. row.count)
            self:SetSelected(false)
            return
        end
        local d = row.entry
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

        -- In bags / Wanted, then Need. A row with no goal is a wishlist entry, not a shortage.
        local bags, verified = L.Bags(d)
        local short = L.Shortfall(d, bags, verified)
        if not self.qty:HasFocus() then self.qty:SetText(d.qty and tostring(d.qty) or "") end
        self.hint:SetShown(not d.qty and not self.qty:HasFocus())
        self.bags:SetText(bags ~= nil and (tostring(bags) .. (d.qty and " /" or "")) or "—")
        if not d.qty then self.need:SetText(bags ~= nil and "in bags" or "bag count unavailable"); UI.Paint(self.need, UI.K.textDim)
        elseif bags == nil then self.need:SetText("bag count unavailable"); UI.Paint(self.need, WARN)
        elseif short == nil then self.need:SetText("can't verify exact roll"); UI.Paint(self.need, WARN)
        elseif short > 0 then self.need:SetText("Need " .. short); UI.Paint(self.need, UI.K.bronzeText)
        else self.need:SetText("Stocked"); UI.Paint(self.need, GOOD) end

        -- Price each. Cached prices are dimmed and never count as a live match; one shared timestamp sits in the toolbar.
        local reads = W.AuctionReads
        local st = L.Status(d.key, Stored(d.item), GetTime(), time(), reads.epoch)
        local hit = L.AtTarget(d, st)
        if st.state == "live" then self.price:SetText(UI.Money(st.unit)); UI.Paint(self.price, hit and GOOD or UI.K.text)
        elseif st.state == "none" then self.price:SetText("No listings"); UI.Paint(self.price, UI.K.textDim)
        elseif st.state == "last" then self.price:SetText(UI.Money(st.unit)); UI.Paint(self.price, UI.K.textDim)
        elseif st.state == "none-old" then self.price:SetText("No listings"); UI.Paint(self.price, UI.K.textDim)
        else self.price:SetText("—"); UI.Paint(self.price, UI.K.textDim) end
        self.status, self.atTarget, self.shortfall = st, hit, short
        -- Quick Buy: "Buy 7" when the shortfall is known, otherwise the plain action (defaults to 1).
        self.buy.text:SetText(short and short > 0 and ("Buy " .. short) or "Quick Buy")
        self.buy:SetEnabled(A.Live() and reads.Available())
        self:SetSelected(hit)
    end
    return r
end

---------------------------------------------------------------------------
-- List icons: the shared "Choose an image" picker (TwichUI artwork, game icons, search, categories, preview).
---------------------------------------------------------------------------
local DEFAULT_ART = "npc:sealed-scroll"
local function DrawDefault(tex, size)
    tex:SetVertexColor(1, 1, 1, 1); tex:SetAlpha(1); tex:SetTexCoord(0, 1, 0, 1)
    UI.Art(tex, DEFAULT_ART, size)
end
-- A list's icon at `size`; a missing, unavailable or still-loading asset shows the default instead.
local function DrawIcon(tex, ref, size)
    tex:SetTexCoord(0, 1, 0, 1)
    if ref and R.Artwork and R.Artwork.Draw(tex, ref, size) then return true end
    DrawDefault(tex, size)
    return false
end
V.DrawIcon = DrawIcon
local binding
local function Picker()
    if not R.SettingsArtworkPicker and C_AddOns and C_AddOns.LoadAddOn then pcall(C_AddOns.LoadAddOn, "TwichUI_Settings") end
    return R.SettingsArtworkPicker
end
function V.CloseIcon() if binding and R.SettingsArtworkPicker then R.SettingsArtworkPicker.Close(binding.owner) end binding = nil end
-- target: a list id, or "new" for the list being named. Apply changes only that list; Cancel changes nothing.
function V.ChooseIcon(target)
    local p, picker = page, Picker()
    if not p then return false end
    if not picker then A.Note("The icon chooser couldn't load. Reload the UI and try again."); return false end
    if binding then V.CloseIcon(); return false end
    local list = target ~= "new" and L.Get(target) or nil
    if target ~= "new" and not list then return false end
    local b = { owner = p, target = target }
    binding = b
    local current = target == "new" and p.newIcon or L.Icon(list)
    local ok = picker.Open(p, {
        key = b, selection = current,
        subtitle = "Choose an icon for this list.",
        IsCurrent = function() return binding == b and p:IsVisible() and (target == "new" and p.naming == "new" or L.Get(target) ~= nil) end,
        automatic = { label = "Use default icon", name = "Default (scroll)", Draw = DrawDefault },
        OnApply = function(ref)
            if binding ~= b then return false, "That list has changed." end
            if target == "new" then
                p.newIcon = (ref and ref.kind ~= "automatic") and ref or nil
                return true
            end
            return L.SetIcon(target, ref), "Saved data is read-only right now."
        end,
        OnClosed = function() if binding == b then binding = nil end if page then A.Render() end end,
    })
    if not ok and binding == b then binding = nil end
    return ok
end

---------------------------------------------------------------------------
-- Left pane: My Lists
---------------------------------------------------------------------------
local function ListRow(parent)
    local r = CreateFrame("Button", nil, parent)
    UI.Hover(r)
    r.text = UI.Text(r, 14, UI.K.bronzeText); r.text:SetJustifyH("LEFT"); r.text:SetWordWrap(false)
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(22, 22); r.icon:SetPoint("LEFT", 8, 0)
    r.text:SetPoint("TOPLEFT", 38, -7); r.text:SetPoint("RIGHT", -8, 0)
    r.count = UI.Text(r, 11, UI.K.textDim); r.count:SetJustifyH("LEFT")
    r.count:SetPoint("TOPLEFT", 38, -25); r.count:SetPoint("RIGHT", -8, 0)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r:SetScript("OnClick", function(self, button)
        if not self.data then return end
        if button == "RightButton" then V.Options(self, self.data.id); return end
        A.CloseActionMenu()
        page.selected = self.data.id; page.naming = nil; page.renameTarget = nil; page.checked = nil
        A.Render()
    end)
    r.fill = function(self, list)
        if self.data and self.data.id ~= list.id then A.CloseActionMenu(self) end
        self.data = list
        DrawIcon(self.icon, L.Icon(list), 22)
        self.text:SetText(list.name)
        local n = #(list.items or {})
        self.count:SetText(n .. (n == 1 and " item" or " items"))
        self:SetSelected(page.selected == list.id)
    end
    return r
end
local function Naming(p, mode, id)
    local list = L.Get(id or p.selected)
    if mode == "rename" and not list then return end
    p.naming = mode
    p.renameTarget = mode == "rename" and list.id or nil
    p.nameBox:SetText(mode == "rename" and list.name or ""); p.nameDialog:Show(); p.nameBox:SetFocus()
    A.Render()
end
local function CancelNaming(p)
    p.naming = nil; p.renameTarget = nil; p.newIcon = nil; p.nameBox:ClearFocus(); p.nameDialog:Hide()
    A.Render()
end
local function FinishNaming(p)
    local text, mode = p.nameBox:GetText(), p.naming
    if not mode then return end
    if mode == "new" then
        local id, why = L.Create(text, p.newIcon)
        if not id then A.Note(why or "Could not create the list."); return end
        p.selected = id; p.newIcon = nil
    else
        local list = L.Get(p.renameTarget or p.selected)
        if list and not L.Rename(list.id, text) then A.Note("Enter a list name."); return end
    end
    p.naming = nil; p.renameTarget = nil; p.newIcon = nil; p.nameBox:ClearFocus(); p.nameDialog:Hide()
    A.Render()
end
function V.Options(anchor, id)
    local list = L.Get(id or page.selected)
    if not list then return end
    A.ActionMenu(anchor, {
        { label = "Change icon…", action = function() V.ChooseIcon(list.id) end },
        { label = "Rename list", action = function() Naming(page, "rename", list.id) end },
        { label = "Delete list", destructive = true, action = function()
            A.ActionMenu(anchor, {
                { label = "Yes, delete \"" .. UI.Shorten(list.name, 18) .. "\"", destructive = true, action = function()
                    L.Delete(list.id)
                    if page.selected == list.id then page.selected = nil end
                    A.Render()
                end },
                { label = "Keep it", color = UI.K.textDim },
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
local function Label(parent, text, anchor, off, width)
    local t = UI.Text(parent, 11, UI.K.textDim); t:SetJustifyH("CENTER"); t:SetWidth(width)
    t:SetPoint("BOTTOMRIGHT", anchor, "TOPRIGHT", -(off + 20), 5); t:SetText(text)
    return t
end
local function FitHeader(p)
    for _, button in ipairs({ p.options, p.addItems, p.refresh }) do
        -- Native anchor conversion can round an integral logical width slightly below
        -- its target. Reserve one device pixel beyond the measured minimum.
        local minimum=button:PreferredWidth()
        local scale=button:GetEffectiveScale()
        local width=math.ceil(minimum+1/math.max(.1,scale))
        if math.abs(button:GetWidth()-width)>.01 then button:SetWidth(width) end
    end
    local right = p.addItems:IsShown() and p.addItems or p.options
    if p.headerAction == right then return end
    p.headerAction = right
    p.title:ClearAllPoints(); p.title:SetPoint("TOPLEFT", 56, -9); p.title:SetPoint("RIGHT", right, "LEFT", -12, 0)
    p.summary:ClearAllPoints(); p.summary:SetPoint("TOPLEFT", 56, -34); p.summary:SetPoint("RIGHT", right, "LEFT", -12, 0)
end
local function Build(p)
    page = p
    p.queue = nil
    local card = A.Card(p, "My Lists", 100); p.pickCard = card
    card:SetWidth(190); card:SetPoint("TOPLEFT", 0, 0); card:SetPoint("BOTTOMLEFT", 0, 0)
    p.newButton = UI.Button(card, "+ New List", 170, "primary", function() Naming(p, "new") end, 30)
    p.newButton:SetPoint("TOPLEFT", 10, -38)
    -- Naming dialog: a clearly labelled card over the list pane (replaces the old search-style box).
    -- Modal: a dim shade over the whole Lists page with a centred, roomy card on top.
    local dlg = CreateFrame("Frame", nil, p); p.nameDialog = dlg
    dlg:SetAllPoints(p); dlg:SetFrameLevel(p:GetFrameLevel() + 40); dlg:EnableMouse(true)
    dlg.shade = dlg:CreateTexture(nil, "BACKGROUND"); dlg.shade:SetAllPoints(); dlg.shade:SetColorTexture(0, 0, 0, 0.6)
    local box = CreateFrame("Frame", nil, dlg); dlg.card = box
    box:SetSize(400, 250); box:SetPoint("CENTER", dlg, "CENTER", 0, 20); box:SetFrameLevel(dlg:GetFrameLevel() + 2)
    UI.Panel(box, "espresso")
    dlg.title = UI.Text(box, 16, UI.K.text, "serif"); dlg.title:SetPoint("TOPLEFT", 20, -18)
    dlg.nameLabel = UI.Text(box, 12, UI.K.textDim); dlg.nameLabel:SetPoint("TOPLEFT", 20, -52); dlg.nameLabel:SetText("List name")
    p.nameBox = UI.L.EditBox(box, 100, 32); UI.CL.Dress(p.nameBox, "field")
    p.nameBox:SetPoint("TOPLEFT", 20, -72); p.nameBox:SetPoint("TOPRIGHT", -20, -72); p.nameBox:SetMaxLetters(L.NAME_MAX)
    p.nameBox.hint = UI.Text(p.nameBox, 12, UI.K.textDim); p.nameBox.hint:SetPoint("LEFT", p.nameBox, "LEFT", 8, 0); p.nameBox.hint:SetText("e.g. Raid consumables")
    p.nameBox:SetScript("OnEnterPressed", function() FinishNaming(p) end)
    p.nameBox:SetScript("OnEscapePressed", function() CancelNaming(p) end)
    p.nameBox:HookScript("OnTextChanged", function(self) self.hint:SetShown(self:GetText() == "") end)
    -- New List only: optional icon preview plus an explicit "Choose icon" button.
    dlg.iconLabel = UI.Text(box, 12, UI.K.textDim); dlg.iconLabel:SetPoint("TOPLEFT", 20, -122); dlg.iconLabel:SetText("Icon (optional)")
    p.newIconButton = CreateFrame("Button", nil, box); p.newIconButton:SetSize(40, 40); p.newIconButton:SetPoint("TOPLEFT", 20, -142)
    p.newIconButton.tex = p.newIconButton:CreateTexture(nil, "ARTWORK"); p.newIconButton.tex:SetPoint("CENTER")
    p.newIconButton:SetScript("OnClick", function() V.ChooseIcon("new") end)
    UI.Tip(p.newIconButton, "Icon (optional)", "Choose an icon for this list. You can change it later from Options.")
    dlg.iconPick = UI.Button(box, "Choose icon…", 130, "secondary", function() V.ChooseIcon("new") end, 30)
    dlg.iconPick:SetPoint("LEFT", p.newIconButton, "RIGHT", 12, 0)
    dlg.cancel = UI.Button(box, "Cancel", 90, "secondary", function() CancelNaming(p) end, 32)
    dlg.cancel:SetPoint("BOTTOMRIGHT", -20, 18)
    dlg.confirm = UI.Button(box, "Create list", 120, "primary", function() FinishNaming(p) end, 32)
    dlg.confirm:SetPoint("RIGHT", dlg.cancel, "LEFT", -10, 0)
    dlg:Hide()
    p.pick = UI.List(card, 46, ListRow, 360, false, true)
    p.pick.box:SetPoint("TOPLEFT", 6, -78); p.pick.box:SetPoint("BOTTOMRIGHT", -6, 8)

    local body = A.Card(p, "", 100); p.body = body
    body:SetPoint("TOPLEFT", card, "TOPRIGHT", 10, 0); body:SetPoint("BOTTOMRIGHT", 0, 0)
    body.heading:Hide()
    body:HookScript("OnSizeChanged", function() if A.Mode() == "lists" then A.Schedule() end end)
    -- Compact, darker header: title, summary, Add Items, Options.
    local head = CreateFrame("Frame", nil, body); p.header = head
    UI.Panel(head, "espresso"); head:SetHeight(58)
    head:SetPoint("TOPLEFT", 8, -8); head:SetPoint("TOPRIGHT", -8, -8)
    p.iconButton = CreateFrame("Button", nil, head); p.iconButton:SetSize(38, 38); p.iconButton:SetPoint("LEFT", 10, 0)
    p.iconButton.tex = p.iconButton:CreateTexture(nil, "ARTWORK"); p.iconButton.tex:SetPoint("CENTER")
    p.iconButton:SetScript("OnClick", function() local l = Selected(); if l then V.ChooseIcon(l.id) end end)
    UI.Tip(p.iconButton, "Change icon", "Choose an icon for this list.")
    p.title = UI.Text(head, 19, UI.K.bronzeText, "serif"); p.title:SetJustifyH("LEFT"); p.title:SetWordWrap(false)
    p.summary = UI.Text(head, 12, UI.K.textDim); p.summary:SetJustifyH("LEFT")
    p.options = UI.Button(head, "Options", 66, "secondary", function() V.Options(p.options) end, 28)
    p.options:SetPoint("RIGHT", -10, 0)
    UI.Tip(p.options, "List options", "Rename or delete this list.")
    p.addItems = UI.Button(head, "+ Add Items", 108, "primary", function()
        local list = Selected()
        if list then V.BeginAdd(list.id) end
    end, 28)
    p.addItems:SetPoint("RIGHT", p.options, "LEFT", -8, 0)
    UI.Tip(p.addItems, "Add items", "Opens Browse. Use the bookmark on any item to save it to this list.")
    -- One quiet list-level action; prices are shown once, with a single timestamp.
    p.refresh = UI.Button(body, "Refresh prices", 112, "secondary", function()
        local list = Selected()
        if list then Queue(p, L.Items(list.id)) end
    end, 24)
    p.refresh:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 6, -10)
    UI.Tip(p.refresh, "Refresh prices", "Looks up the lowest live price for every item in this list, one at a time, and shows it in the Price each column. Nothing opens and nothing is bought.")
    p.status = UI.Text(body, 12, UI.K.textDim); p.status:SetJustifyH("LEFT"); p.status:SetWordWrap(false)
    p.status:SetPoint("LEFT", p.refresh, "RIGHT", 12, 0); p.status:SetPoint("RIGHT", -14, 0)
    -- The inset table.
    p.list = UI.List(body, ROW_H, MakeRow, 360, false, true)
    p.list.box:SetPoint("TOPLEFT", 12, -136); p.list.box:SetPoint("TOPRIGHT", -12, -136)   -- fills the container
    if UI.HeaderBand then UI.HeaderBand(body,104,31) end
    p.labels = {
        Label(body, "In bags / Wanted", p.list.box, COL.qty[1], COL.qty[2]),
        Label(body, "Price each", p.list.box, COL.price[1], COL.price[2]),
        Label(body, "Quick Buy", p.list.box, COL.buy[1], COL.buy[2]),
    }
    p.itemLabel = UI.Text(body, 11, UI.K.textDim); p.itemLabel:SetText("Item")
    p.itemLabel:SetPoint("BOTTOMLEFT", p.list.box, "TOPLEFT", 12, 5)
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

-- Rows grouped for scanning: To restock, Watching (no goal), Stocked; a group appears only when it has items.
function V.Rows(items)
    local restock, watching, stocked = {}, {}, {}
    for _, e in ipairs(items) do
        if not e.qty then watching[#watching + 1] = e
        elseif L.Needs(e) then restock[#restock + 1] = e
        else stocked[#stocked + 1] = e end
    end
    local rows = {}
    for _, g in ipairs({ { "To restock", restock }, { "Watching", watching }, { "Stocked", stocked } }) do
        if #g[2] > 0 then
            rows[#rows + 1] = { group = g[1], count = #g[2] }
            for _, e in ipairs(g[2]) do rows[#rows + 1] = { entry = e } end
        end
    end
    return rows, #restock
end
local function Checked(items)   -- one shared statement about price freshness
    local newest, fresh
    for _, e in ipairs(items) do
        local q = L.Quote(e.key)
        if q and (not newest or q.wall > newest) then newest = q.wall end
        local st = L.Status(e.key, nil, GetTime(), time(), W.AuctionReads.epoch)
        if st.state == "live" or st.state == "none" then fresh = true end
    end
    if fresh then return "Prices checked just now" end
    if newest then return "Prices last checked " .. UI.Ago(newest) end
    return "Prices not checked yet"
end

local function Render(p)
    local lists = L.Lists()
    if not L.Get(p.selected) then p.selected = lists[1] and lists[1].id or nil end
    for _, ev in ipairs({ "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED" }) do p.events:RegisterEvent(ev) end
    if p.queue then Step(p) end
    p.pick:SetData(lists)
    local dlg, isNew = p.nameDialog, p.naming == "new"
    dlg:SetShown(p.naming ~= nil); p.newButton:SetShown(p.naming == nil)
    dlg.card:SetHeight(isNew and 250 or 170)
    dlg.title:SetText(isNew and "New list" or "Rename list")
    dlg.confirm.text:SetText(isNew and "Create list" or "Save")
    dlg.iconLabel:SetShown(isNew); dlg.iconPick:SetShown(isNew); p.newIconButton:SetShown(isNew)
    p.nameBox.hint:SetShown(p.nameBox:GetText() == "")
    if isNew then DrawIcon(p.newIconButton.tex, p.newIcon, 28) end
    local list = Selected()
    local items = list and L.Items(list.id) or {}
    local live = A.Live() and W.AuctionReads.Available()
    local none, empty = list == nil, list ~= nil and #items == 0
    local show = list ~= nil and not empty
    -- Header
    p.header:SetShown(list ~= nil)
    p.addItems:SetShown(show)
    FitHeader(p)
    p.title:SetText(list and list.name or "")
    if list then DrawIcon(p.iconButton.tex, L.Icon(list), 32) end
    local rows, restock = V.Rows(items)
    local goals = 0
    for _, e in ipairs(items) do if e.qty then goals = goals + 1 end end
    local summary = #items .. (#items == 1 and " item" or " items")
    if restock > 0 then summary = summary .. " · " .. restock .. " to restock"
    elseif goals > 0 then summary = summary .. " · all stocked" end
    p.summary:SetText(list and summary or "")
    -- Toolbar: Refresh prices and one shared freshness line.
    p.refresh:SetShown(show); p.status:SetShown(show)
    -- Opening a list starts a price refresh at once (once per list per visit, and only at an auctioneer).
    p.autoDone = p.autoDone or {}
    if show and live and p.queue == nil and not p.autoDone[list.id] then
        p.autoDone[list.id] = true
        Queue(p, items)
    end
    p.refresh:SetEnabled(show and live and p.queue == nil)
    if p.queue then
        local done = math.max(0, (p.searched or 0) - (W.AuctionReads.Pending() > 0 and 1 or 0))
        p.status:SetText("Refreshing prices… " .. done .. " of " .. (p.total or 0))
    elseif not live then p.status:SetText("Prices can only be refreshed at an auctioneer.")
    else p.status:SetText(Checked(items)) end
    -- The table: rows grouped, only as tall as needed, as wide as its container.
    p.list.box:SetShown(show)
    for _, w in ipairs(p.labels) do w:SetShown(show) end
    p.itemLabel:SetShown(show)
    if show then
        local room = (p.body:GetHeight() or 0) - 150
        if room < ROW_H then room = 360 end
        p.list.box:SetHeight(math.min(room, #rows * ROW_H + 8))
        p.list:SetData(rows)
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
    p.queue = nil; p.naming = nil; p.renameTarget = nil; p.newIcon = nil; p.autoDone = nil
    A.CloseActionMenu()
    if p.events then p.events:UnregisterAllEvents() end
    if p.nameDialog then p.nameDialog:Hide() end
    if A.CloseSaveMenu then A.CloseSaveMenu() end
    if goals then goals:Hide() end
    V.CloseIcon()
end
A.Register("lists", { Build = Build, Render = Render, Release = Release })
