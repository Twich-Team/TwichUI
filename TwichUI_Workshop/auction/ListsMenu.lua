-- Browse bookmark and its small anchored "Save to list" menu. Presentation only:
-- membership lives in W.AuctionLists. The menu toggles immediately (no Save
-- button, no modal) and never touches the Browse search, selection or scroll.
local R, W = TwichUI, TwichUI.Workshop
local A, UI, L = W.AuctionUI, W.UI, W.AuctionLists
local ROW, MAX_ROWS = 26, 8
local menu

-- The supplied artwork (media/auction/list-bookmark-*.tga, built by tools/make_auction_bookmark_art.py): both states
-- share one canvas and padding, so switching never moves anything. The 32 px file is drawn at 26 units. The button is
-- larger than the art, so it is easy to hit; always visible, no hover needed.
local ART = { [false] = R.PATH .. [[media\auction\list-bookmark-unsaved-small]], [true] = R.PATH .. [[media\auction\list-bookmark-saved-small]] }
function A.Bookmark(parent, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(32, 36)
    UI.Hover(b, 6)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(26, 26); b.icon:SetPoint("CENTER", 0, 0)
    -- Saved items always show the filled bookmark. The hollow outline appears while the row (or the bookmark itself)
    -- is hot or this bookmark's menu is open; the button and its art keep their size, so nothing moves.
    function b:Refresh()
        local menu = A.SaveMenu and A.SaveMenu()
        local open = menu and menu:IsShown() and menu.anchor == self
        local show = self.saved or self.hovered or parent.hovered or open
        self.visible = show and true or false
        self.icon:SetAlpha(show and 1 or 0)
    end
    function b:SetSaved(saved)
        saved = saved and true or false
        self.saved = saved
        self.art = ART[saved]; self.icon:SetTexture(self.art)
        self:Refresh()
    end
    local setHot = b.SetHot
    b.SetHot = function(self, on) setHot(self, on); self:Refresh() end
    b:RegisterForClicks("LeftButtonUp")
    b:SetScript("OnClick", function(self) if onClick then onClick(self) end end)
    b.TipEnter = function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.saved and "Manage lists" or "Save to list"); GameTooltip:Show()
    end
    b.TipLeave = function(self) R.Interact.HideTip(self) end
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
    f:SetScript("OnHide", function(self)
        catcher:Hide(); self.creating = false; self.name:Hide(); self.onChange = nil
        local a = self.anchor; self.anchor = nil
        if a and a.Refresh then a:Refresh() end
    end)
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
    local old = f.anchor
    f.anchor, f.item, f.suffix, f.key, f.creating, f.onChange = anchor, item, suffix or 0, key, false, onChange
    f:ClearAllPoints(); f:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", -4, -2)
    f:Show(); f:Raise()
    f:Refresh()
    if anchor.Refresh then anchor:Refresh() end
    if old and old ~= anchor and old.Refresh then old:Refresh() end
    return true
end
function A.CloseSaveMenu() if menu then menu:Hide() end end
function A.SaveMenu() return menu end
