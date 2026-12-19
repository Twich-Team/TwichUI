-- Shared presentation pieces for the approved AH cards and filters. No game actions.
local R, W = TwichUI, TwichUI.Workshop
local A, UI = W.AuctionUI, W.UI
function A.PatchRows(list,updates)
    for _,row in ipairs(list.rows) do
        if row:IsShown() and row.data and updates[row.data.item] then
            row.fill(row,row.data);W.AuctionBrowseData.Count("rowUpdates")
        end
    end
end

-- Familiar denomination fields using the same coin atlases as the native
-- money input used by Sell from Bags. No search decoration or raw-copper field.
function A.MoneyInputs(parent,changed)
    local f=CreateFrame("Frame",nil,parent);f:SetSize(286,34)
    f.fields={}
    for i,def in ipairs({{"Gold",110,"coin-gold"},{"Silver",80,"coin-silver"},{"Copper",80,"coin-copper"}}) do
        local x=i==1 and 0 or i==2 and 118 or 206
        local box=UI.L.EditBox(f,def[2],32);UI.CL.Dress(box,"field")
        box:SetPoint("TOPLEFT",x,0);box:SetTextInsets(8,30,0,0);box:SetMaxLetters(i==1 and 7 or 2);box:SetNumeric(true)
        box:SetJustifyH("RIGHT")
        -- The field skin uses child frames; keep coin art above that skin.
        box.coinFrame=CreateFrame("Frame",nil,box);box.coinFrame:SetSize(20,20)
        box.coinFrame:SetPoint("RIGHT",-6,0);box.coinFrame:SetFrameLevel(box:GetFrameLevel()+3);box.coinFrame:EnableMouse(false)
        box.coin=box.coinFrame:CreateTexture(nil,"OVERLAY");box.coin:SetAllPoints();box.coin:SetAtlas(def[3])
        UI.Tip(box,def[1],def[1].." portion of the price per item.")
        box:SetScript("OnTextChanged",function() if not f.setting and changed then changed() end end)
        box:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
        f.fields[i]=box
    end
    for i,box in ipairs(f.fields) do
        box:SetScript("OnTabPressed",function() local nextBox=f.fields[i%3+1];nextBox:SetFocus();nextBox:HighlightText() end)
    end
    f.gold,f.silver,f.copper=f.fields[1],f.fields[2],f.fields[3]
    function f:GetCopper() return W.AuctionSellData.Money(self.gold:GetText(),self.silver:GetText(),self.copper:GetText()) end
    function f:SetCopper(n)
        local g,s,c=W.AuctionSellData.Coins(n)
        self.setting=true;self.gold:SetText(g);self.silver:SetText(s);self.copper:SetText(c);self.setting=false
        if changed then changed() end
    end
    return f
end

function A.Text(parent, text, size, x, y, right, color)
    local t = UI.Text(parent, size or 14, color or UI.K.text)
    t:SetPoint("TOPLEFT", x or 12, y or -12)
    t:SetPoint("RIGHT", right or -12, 0); t:SetText(text or "")
    return t
end
function A.Card(parent, title, height)
    local c = CreateFrame("Frame", nil, parent)
    c:SetHeight(height); UI.Panel(c, "card")
    c.heading = A.Text(c, title, 17, 12, -9, -12, UI.K.bronzeText)
    return c
end
-- Dropdown with a TwichUI popup: optional filter box, per-entry colour and art,
-- and the addon's own scroll rail. entry = {value, text, art, depth}.
local DROP_ROW, DROP_MAX = 26, 12
local pop
local function PopupRow(parent)
    local r = CreateFrame("Button", nil, parent)
    UI.Hover(r)
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(20, 20)
    r.text = UI.Text(r, 13, UI.K.text); r.text:SetJustifyH("LEFT")
    r:SetScript("OnClick", function(self)
        local d, owner = self.data, pop and pop.owner
        if not (d and owner) then return end
        pop:Hide()
        if A.MenuSound then A.MenuSound() end
        owner.choose(d.entry[1]); owner:Refresh()
    end)
    r.fill = function(self, d)
        self.data = d
        local e = d.entry
        local left = 8 + (e[4] or 0) * 14
        self.icon:ClearAllPoints()
        self.text:ClearAllPoints()
        if e[3] and pop.owner.opts.art then
            UI.Art(self.icon, e[3], 20); self.icon:SetPoint("LEFT", left, 0); self.icon:Show()
            self.text:SetPoint("LEFT", left + 26, 0)
        else
            self.icon:Hide(); self.text:SetPoint("LEFT", left, 0)
        end
        self.text:SetPoint("RIGHT", -8, 0)
        self.text:SetText(e[2])
        local color = pop.owner.opts.color
        local cr, cg, cb
        if color then cr, cg, cb = color(e) end
        if cr then self.text:SetTextColor(cr, cg, cb) else UI.Paint(self.text, UI.K.text) end
        if self.SetSelected then self:SetSelected(d.selected) end
    end
    return r
end
local function Popup()
    if pop then return pop end
    local f = CreateFrame("Frame", "TwichUIAuctionDropdown", UIParent)
    f:SetFrameStrata("FULLSCREEN_DIALOG"); f:SetClampedToScreen(true); f:EnableMouse(true); f:Hide()
    UI.Panel(f, "card")
    local catcher = CreateFrame("Button", nil, UIParent)
    catcher:SetAllPoints(UIParent); catcher:SetFrameStrata("FULLSCREEN"); catcher:Hide()
    catcher:SetScript("OnClick", function() f:Hide() end)
    f.catcher = catcher
    f.search = UI.Search(f, 100, 26, "Filter…")
    f.search:SetPoint("TOPLEFT", 6, -6); f.search:SetPoint("TOPRIGHT", -6, -6)
    f.search:SetMaxLetters(40)
    f.search:SetScript("OnEscapePressed", function() f:Hide() end)
    f.search:HookScript("OnTextChanged", function(self)
        self.hint:SetShown(self:GetText() == "" and not self:HasFocus())
        if f:IsShown() then f:Apply(true) end
    end)
    pop = f
    f.list = UI.List(f, DROP_ROW, PopupRow, DROP_ROW * 6, false, true)
    function f:Apply(keepScroll)
        local owner = self.owner
        if not owner then return end
        local needle = owner.opts.search and self.search:GetText():lower() or ""
        local rows, current, selectedIndex = {}, owner.current(), nil
        for _, e in ipairs(self.entries) do
            if needle == "" or e[2]:lower():find(needle, 1, true) then
                rows[#rows + 1] = { entry = e, selected = e[1] == current }
                if e[1] == current then selectedIndex = #rows end
            end
        end
        local top = owner.opts.search and 38 or 6
        self.list.box:ClearAllPoints()
        self.list.box:SetPoint("TOPLEFT", 6, -top); self.list.box:SetPoint("BOTTOMRIGHT", -6, 6)
        self.list:SetData(rows, "No matches")
        self:SetHeight(top + math.max(1, math.min(#rows, DROP_MAX)) * DROP_ROW + 10)
        if not keepScroll then
            local first = selectedIndex and math.max(0, selectedIndex - 3) or 0
            self.list.scroll:SetVerticalScroll(first * DROP_ROW)
        else self.list.scroll:SetVerticalScroll(0) end
        self.list:Layout()
    end
    f:SetScript("OnHide", function(self) catcher:Hide(); self.owner = nil end)
    f:SetScript("OnShow", function() catcher:Show() end)
    if UISpecialFrames then tinsert(UISpecialFrames, "TwichUIAuctionDropdown") end
    return f
end
function A.Dropdown(parent, width, choices, current, choose, opts)
    local b
    opts = opts or {}
    b = R.ChronicleStyle.DropButton(parent, width, function()
        local f = Popup()
        if f:IsShown() and f.owner == b then f:Hide(); return end
        f.owner, f.entries = b, choices()
        f.search:SetShown(opts.search == true); f.search:SetText("")
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 0, -2)
        f:SetWidth(math.max(width, opts.width or width))
        f:Show(); f:Raise()
        f:Apply(false)
        if opts.search then f.search:SetFocus() end
    end, UI.K)
    b.opts, b.current, b.choose = opts, current, choose
    b:SetHeight(32); UI.CL.Dress(b, "dropdown")
    function b:Refresh()
        for _, entry in ipairs(choices()) do
            if entry[1] == current() then
                self.text:SetText(entry[2])
                local r, g, bl
                if opts.color then r, g, bl = opts.color(entry) end
                if r then self.text:SetTextColor(r, g, bl) elseif UI.Paint then UI.Paint(self.text, UI.K.text) end
                return
            end
        end
    end
    b:HookScript("OnHide", function() if pop and pop.owner == b then pop:Hide() end end)
    b:Refresh()
    return b
end
-- Keep the top identity and within-row offset independently from selection.
function A.Capture(list, key)
    local pixel = list.scroll:GetVerticalScroll() or 0
    local row = list.data[math.floor(pixel / list.rowH) + 1]
    return { key = row and key(row), offset = pixel % list.rowH, pixel = pixel }
end
function A.Restore(list, view, key)
    local pixel = view and view.pixel or 0
    if view and view.key then
        for i, row in ipairs(list.data) do
            if key(row) == view.key then pixel = (i - 1) * list.rowH + view.offset; break end
        end
    end
    local h = list.scroll:GetHeight() or 0
    if h <= list.rowH then h = list.minH end
    list.scroll:SetVerticalScroll(math.max(0, math.min(pixel, #list.data * list.rowH - h)))
    list:Layout()
end
-- A page-local detail scroller keeps actions below the cards and inside the frame.
function A.Details(parent, width)
    local d = CreateFrame("Frame", nil, parent)
    d:SetWidth(width); UI.Panel(d, "card")
    d.scroll = CreateFrame("ScrollFrame", nil, d, "UIPanelScrollFrameTemplate")
    d.scroll:SetPoint("TOPLEFT", 6, -6); d.scroll:SetPoint("BOTTOMRIGHT", -24, 52)
    UI.CL.ScrollRail(d.scroll, nil, nil, "slim")
    d.body = CreateFrame("Frame", nil, d.scroll)
    d.body:SetSize(width - 32, 620); d.scroll:SetScrollChild(d.body)
    d.scroll:HookScript("OnSizeChanged", function(_, w) if w and w > 1 then d.body:SetWidth(w) end end)
    d.pic = UI.ItemIcon(d.body, 58); d.pic:SetPoint("TOPLEFT", 12, -12)
    d.name = A.Text(d.body, "Choose an item", 22, 82, -14)
    d.name:SetWordWrap(true); d.name:SetHeight(52)
    d.kind = A.Text(d.body, "", 12, 12, -78, -12, UI.K.textDim)
    return d
end
function A.TrackButton(parent, getItem)
    local b
    b = UI.Button(parent, "Track", 100, "secondary", function()
        local item = getItem()
        if item then
            local ok = W.AdvisorData.Track(item)
            A.Note(ok and "Tracking updated in the shared Item Advisor list." or "Tracking could not be saved (list full or saved data read-only).")
            b.text:SetText(W.AdvisorData.Tracked()[item] and "Untrack" or "Track")
        end
    end, 32)
    return b
end

-- Explicit research navigation only. Resolve context before Go releases the source page.
function A.HistoryButton(parent, getContext, width)
    return UI.Button(parent, "Open Market history", width or 240, "secondary", function()
        local item,opt=getContext()
        if item then A.OpenMarket(item,opt) end
    end, 30)
end
