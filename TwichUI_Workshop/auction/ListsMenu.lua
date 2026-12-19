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
    -- No button chrome (no bevel, wash or border): only the art is drawn. Hover animates the texture alone.
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(26, 26); b.icon:SetPoint("CENTER", 0, 0)
    b.lift = b:CreateTexture(nil, "OVERLAY"); b.lift:SetSize(26, 26); b.lift:SetPoint("CENTER", 0, 0)
    b.lift:SetBlendMode("ADD"); b.lift:SetAlpha(0)
    b.hovered = false
    local function Apply(v)   -- v 0..1: 100% to 112%, a slight brightening of the same shape
        local side = 26 * (1 + 0.12 * v)
        b.icon:SetSize(side, side); b.lift:SetSize(side, side)
        b.lift:SetAlpha(0.22 * v)
        b.scale = 1 + 0.12 * v
    end
    local M = UI.L.Motion
    b.fade = M and M.Fader(Apply, 0) or nil
    b.motion = 0
    local function Go(v)
        b.motion = v
        if b.fade then b.fade:To(v, 0.1) else Apply(v) end
    end
    function b:Rest()   -- instantly back to rest (a recycled or hidden row never carries scale or brightness along)
        b.motion = 0
        if b.fade then b.fade:Set(0) else Apply(0) end
    end
    -- Outline visibility: saved is always shown; hollow only on row or bookmark hover or while its menu is open.
    function b:Refresh()
        local menu = A.SaveMenu and A.SaveMenu()
        local open = menu and menu:IsShown() and menu.anchor == self
        local show = self.saved or self.hovered or parent.hovered or open
        self.visible = show and true or false
        self.icon:SetAlpha(show and 1 or 0)
        self.lift:SetShown(show)
    end
    function b:SetSaved(saved, identity)
        saved = saved and true or false
        self.saved = saved
        self.art = ART[saved]; self.icon:SetTexture(self.art); self.lift:SetTexture(self.art)
        if identity ~= self.identity then   -- another item now owns this recycled button
            self.identity = identity
            self.hovered = self.IsMouseOver and self:IsMouseOver() or false
            if self.hovered then if self.fade then self.fade:Set(1) end Apply(1); self.motion = 1 else self:Rest() end
        end
        self:Refresh()
    end
    b:SetScript("OnEnter", function(self)
        self.hovered = true; Go(1); self:Refresh()
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self.saved and "Manage lists" or "Save to list"); GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function(self)
        self.hovered = false; Go(0); self:Refresh()
        R.Interact.HideTip(self)
    end)
    b:SetScript("OnHide", function(self) self.hovered = false; self:Rest(); self.identity = nil end)
    b:RegisterForClicks("LeftButtonUp")
    b:SetScript("OnClick", function(self) if onClick then onClick(self) end end)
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
    f.head = UI.Text(f, 12, UI.K.textDim); f.head:SetPoint("TOPLEFT", 12, -8); f.head:SetPoint("RIGHT", -10, 0); f.head:SetJustifyH("LEFT"); f.head:SetWordWrap(false)
    f.name = UI.Search(f, 100, 26, "New list name…")
    f.name:SetPoint("BOTTOMLEFT", 6, 6); f.name:SetPoint("BOTTOMRIGHT", -6, 6); f.name:SetMaxLetters(L.NAME_MAX); f.name:Hide()
    f.name:SetScript("OnEscapePressed", function() f:Hide() end)
    f.name:HookScript("OnTextChanged", function(self) self.hint:SetShown(self:GetText() == "" and not self:HasFocus()) end)
    f.name:SetScript("OnEnterPressed", function(self)
        local id, why = L.Create(self:GetText())
        if not id then A.Note(why or "Could not create the list."); return end
        f:Apply(id)
        self:SetText(""); f:Refresh(); f:Hide()
    end)
    function f:Refresh()
        local rows = {}
        for _, list in ipairs(L.Lists()) do
            rows[#rows + 1] = { list = list, member = L.Has(list.id, self.key) }
        end
        if not self.creating then rows[#rows + 1] = { new = true } end
        local shown = math.max(1, math.min(#rows, MAX_ROWS))
        local footer = self.creating and 38 or 6
        local top = self.label and 26 or 6
        self.head:SetText(self.label and ("Saving: " .. self.label) or ""); self.head:SetShown(self.label ~= nil)
        self.list.box:ClearAllPoints(); self.list.box:SetPoint("TOPLEFT", 6, -top)
        self.list.box:SetPoint("BOTTOMRIGHT", -6, footer)
        self:SetHeight(top + 6 + shown * ROW + (self.creating and 32 or 0))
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
        self:Hide()   -- one choice, one click: the menu closes once the list is updated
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
        if a and a.onClosed then a.onClosed(a) end
    end)
    if UISpecialFrames then tinsert(UISpecialFrames, "TwichUIAuctionSaveMenu") end
    menu = f
    return f
end

-- item/suffix identify what is saved; onChange re-draws the caller's rows.
function A.OpenSaveMenu(anchor, item, suffix, onChange, label)
    local key = L.Key(item, suffix)
    if not key then return false end
    local f = Menu()
    if f:IsShown() and f.anchor == anchor then f:Hide(); return false end
    local old = f.anchor
    f.anchor, f.item, f.suffix, f.key, f.creating, f.onChange, f.label = anchor, item, suffix or 0, key, false, onChange, label
    f:ClearAllPoints(); f:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", -4, -2)
    f:Show(); f:Raise()
    f:Refresh()
    if anchor.Refresh then anchor:Refresh() end
    if old and old ~= anchor and old.Refresh then old:Refresh() end
    return true
end
function A.CloseSaveMenu() if menu then menu:Hide() end end
function A.SaveMenu() return menu end

-- A small anchored action menu (list options): entries = { {text=, run=function, quiet=bool}, ... }. One click runs and closes.
local actions
function A.ActionMenu(anchor, entries)
    if not actions then
        local f = CreateFrame("Frame", "TwichUIAuctionActionMenu", UIParent)
        f:SetFrameStrata("FULLSCREEN_DIALOG"); f:SetClampedToScreen(true); f:EnableMouse(true); f:Hide(); f:SetWidth(210)
        UI.Panel(f, "card")
        local catcher = CreateFrame("Button", nil, UIParent)
        catcher:SetAllPoints(UIParent); catcher:SetFrameStrata("FULLSCREEN"); catcher:Hide()
        catcher:SetScript("OnClick", function() f:Hide() end)
        f.rows = {}
        f:SetScript("OnShow", function() catcher:Show() end)
        f:SetScript("OnHide", function() catcher:Hide() end)
        if UISpecialFrames then tinsert(UISpecialFrames, "TwichUIAuctionActionMenu") end
        actions = f
    end
    local f = actions
    if f:IsShown() and f.anchor == anchor then f:Hide(); f.anchor = nil; return false end
    f.anchor = anchor
    for i, e in ipairs(entries) do
        local r = f.rows[i]
        if not r then
            r = CreateFrame("Button", nil, f); UI.Hover(r)
            r.text = UI.Text(r, 13, UI.K.text); r.text:SetPoint("LEFT", 12, 0); r.text:SetPoint("RIGHT", -8, 0); r.text:SetJustifyH("LEFT")
            r:SetScript("OnClick", function(self)
                local run = self.run
                f:Hide(); f.anchor = nil
                if A.MenuSound then A.MenuSound() end
                if run then run() end
            end)
            f.rows[i] = r
        end
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 30); r:SetPoint("TOPRIGHT", -6, -6 - (i - 1) * 30); r:SetHeight(30)
        r.run = e.run; r.text:SetText(e.text); UI.Paint(r.text, e.quiet and UI.K.textDim or UI.K.text)
        r:Show()
    end
    for i = #entries + 1, #f.rows do f.rows[i]:Hide() end
    f:SetHeight(12 + #entries * 30)
    f:ClearAllPoints(); f:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
    f:Show(); f:Raise()
    return true
end
