-- Browse bookmark and its small anchored "Save to list" menu. Presentation only:
-- membership lives in W.AuctionLists. The menu toggles immediately (no Save
-- button, no modal) and never touches the Browse search, selection or scroll.
local R, W = TwichUI, TwichUI.Workshop
local A, UI, L = W.AuctionUI, W.UI, W.AuctionLists
local ROW, MAX_ROWS = 26, 8
local GOLD = { 1.0, 0.82, 0.25 }
local menu

-- Drawn from solid shapes (no font glyph or texture file): a ribbon with a
-- pointed tail. Outline = muted outer shape with a dark inner shape; saved =
-- the same shape filled gold. Always visible, so it is discoverable without hover.
local function Shape(parent, w, color, alpha)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, 16); f:EnableMouse(false)
    f.body = UI.L.Solid(f, "OVERLAY", color, alpha or 1)
    f.body:SetPoint("TOPLEFT"); f.body:SetSize(w, 10)
    f.tail = UI.Triangle(f, w, color)
    f.tail:SetPoint("TOP", f, "TOP", 0, -10)
    return f
end
function A.Bookmark(parent, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(22, 24)
    b.outer = Shape(b, 11, UI.K.stone or { 0.55, 0.52, 0.48 }); b.outer:SetPoint("CENTER", 0, 0)
    b.inner = Shape(b, 7, { 0.10, 0.08, 0.07 }); b.inner.body:SetSize(7, 8); b.inner:SetPoint("TOP", b.outer, "TOP", 0, -2)
    b.inner.tail:ClearAllPoints(); b.inner.tail:SetPoint("TOP", b.inner, "TOP", 0, -8)
    function b:SetSaved(saved)
        self.saved = saved and true or false
        local c = self.saved and GOLD or (UI.K.stone or { 0.55, 0.52, 0.48 })
        self.outer.body:SetColorTexture(c[1], c[2], c[3], 1); self.outer.tail:SetColor(c, 1)
        self.inner:SetShown(not self.saved)
    end
    b:RegisterForClicks("LeftButtonUp")
    b:SetScript("OnClick", function(self) if onClick then onClick(self) end end)
    b:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.saved and "Saved to a list" or "Save to list"); GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    b:SetSaved(false)
    return b
end

local function MenuRow(parent)
    local r = CreateFrame("Button", nil, parent)
    UI.Hover(r)
    r.check = r:CreateTexture(nil, "ARTWORK"); r.check:SetSize(16, 16); r.check:SetPoint("LEFT", 8, 0)
    r.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    r.text = UI.Text(r, 13, UI.K.text); r.text:SetJustifyH("LEFT")
    r.text:SetPoint("LEFT", 30, 0); r.text:SetPoint("RIGHT", -8, 0)
    r:SetScript("OnClick", function(self) if self.data and menu then menu:Choose(self.data) end end)
    r.fill = function(self, d)
        self.data = d
        if d.list then
            self.check:SetShown(d.member)
            self.text:SetText(d.list.name); UI.Paint(self.text, UI.K.text)
        else
            self.check:Hide(); self.text:SetText("+ New list…"); UI.Paint(self.text, UI.K.bronzeText)
        end
    end
    return r
end

local function Menu()
    if menu then return menu end
    local f = CreateFrame("Frame", "TwichUIAuctionSaveMenu", UIParent)
    f:SetFrameStrata("FULLSCREEN_DIALOG"); f:SetClampedToScreen(true); f:EnableMouse(true); f:Hide(); f:SetWidth(230)
    UI.Panel(f, "card")
    local catcher = CreateFrame("Button", nil, UIParent)
    catcher:SetAllPoints(UIParent); catcher:SetFrameStrata("FULLSCREEN"); catcher:Hide()
    catcher:SetScript("OnClick", function() f:Hide() end)
    f.list = UI.List(f, ROW, MenuRow, ROW * 3, false, true)
    f.list.box:SetPoint("TOPLEFT", 6, -6)
    f.name = UI.Search(f, 100, 26, "New list name…")
    f.name:SetPoint("BOTTOMLEFT", 6, 6); f.name:SetPoint("BOTTOMRIGHT", -6, 6); f.name:SetMaxLetters(L.NAME_MAX); f.name:Hide()
    f.name:SetScript("OnEscapePressed", function() f:Hide() end)
    f.name:HookScript("OnTextChanged", function(self) self.hint:SetShown(self:GetText() == "" and not self:HasFocus()) end)
    f.name:SetScript("OnEnterPressed", function(self)
        local id, why = L.Create(self:GetText())
        if not id then A.Note(why or "Could not create the list."); return end
        f:Apply(id)
        self:SetText(""); f:Refresh()
    end)
    function f:Refresh()
        local rows = {}
        for _, list in ipairs(L.Lists()) do
            rows[#rows + 1] = { list = list, member = L.Has(list.id, self.key) }
        end
        if not self.creating then rows[#rows + 1] = { new = true } end
        local shown = math.max(1, math.min(#rows, MAX_ROWS))
        local footer = self.creating and 38 or 6
        self.list.box:SetPoint("BOTTOMRIGHT", -6, footer)
        self:SetHeight(12 + shown * ROW + (self.creating and 32 or 0))
        self.list:SetData(rows, "No lists yet")
        self.name:SetShown(self.creating == true)
        if self.onChange then self.onChange() end
    end
    -- Toggle membership immediately; "+ New list…" opens the inline name field.
    function f:Choose(d)
        if d.new then
            self.creating = true; self:Refresh(); self.name:SetFocus(); return
        end
        local state, why = L.Toggle(d.list.id, self.item, self.suffix)
        if state == nil then A.Note(why or "Could not update the list."); return end
        self:Refresh()
    end
    function f:Apply(id)   -- add the current item to a freshly created list
        local state, why = L.Toggle(id, self.item, self.suffix)
        if state == nil then A.Note(why or "Could not add the item.") end
        self.creating = false
    end
    f:SetScript("OnShow", function() catcher:Show() end)
    f:SetScript("OnHide", function(self) catcher:Hide(); self.creating = false; self.name:Hide(); self.onChange = nil end)
    if UISpecialFrames then tinsert(UISpecialFrames, "TwichUIAuctionSaveMenu") end
    menu = f
    return f
end

-- item/suffix identify what is saved; onChange re-draws the caller's rows.
function A.OpenSaveMenu(anchor, item, suffix, onChange)
    local key = L.Key(item, suffix)
    if not key then return false end
    local f = Menu()
    if f:IsShown() and f.anchor == anchor then f:Hide(); return false end
    f.anchor, f.item, f.suffix, f.key, f.creating, f.onChange = anchor, item, suffix or 0, key, false, onChange
    f:ClearAllPoints(); f:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", -4, -2)
    f:Show(); f:Raise()
    f:Refresh()
    return true
end
function A.CloseSaveMenu() if menu then menu:Hide() end end
function A.SaveMenu() return menu end
