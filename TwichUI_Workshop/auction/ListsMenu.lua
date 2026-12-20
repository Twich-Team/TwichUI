-- Browse bookmark and its small anchored "Save to list" menu. Presentation only:
-- membership lives in W.AuctionLists. The menu toggles immediately (no Save
-- button, no modal) and never touches the Browse search, selection or scroll.
local R, W = TwichUI, TwichUI.Workshop
local A, UI, L = W.AuctionUI, (W.AuctionUI.Style or W.UI), W.AuctionLists
local ROW, MAX_ROWS = 26, 8
local menu

-- The shared Forged Bookmark owns artwork, scale and interaction. Browse
-- retains its visibility policy, membership data and anchored list chooser.
function A.Bookmark(parent, onClick, size)
    local Q, C = R.QuietForged, R.DesignComponents
    local b = C.ListMarker(Q.Context(parent), parent, size or 16, {
        hitWidth=32, hitHeight=36, onClick=onClick,
        title=function(self) return self.saved and "Manage lists" or "Save to list" end,
        text=function(self)
            local names=self.listNames or {}
            if #names==0 then return "Choose a saved item list." end
            return ("%d %s: %s"):format(#names,#names==1 and "list" or "lists",table.concat(names,", "))
        end,
    })
    function b:Refresh()
        local open=menu and menu:IsShown() and menu.anchor==self
        self:SetMarkerVisible(self.saved or self.hovered or parent.hovered or open
            or self.interaction=="focused" or self.interaction=="pressed")
    end
    b.onStateChanged=b.Refresh
    function b:SetSaved(saved, identity, names)
        if identity~=self.identity then
            if menu and menu:IsShown() and menu.anchor==self then
                menu.rebinding=true
                menu:Hide()
            end
            self:DismissTooltip()
            self:Rest()
            self.identity=identity
            if self:IsMouseOver() then self:SetHovered(true) end
        end
        self.saved=saved==true
        self.listNames=names or {}
        self:SetListed(self.saved)
        self:Refresh()
    end
    b:HookScript("OnHide",function(self)
        if menu and menu:IsShown() and menu.anchor==self then
            menu.rebinding=true
            menu:Hide()
        end
        self.identity=nil; self.listNames={}
    end)
    b:SetSaved(false)
    return b
end

local function ToggleMembership(id,item,suffix,changed)
    local state,why=L.Toggle(id,item,suffix)
    if state==nil then A.Note(why or "Could not update the list.");return nil end
    if changed then changed() end
    A.Schedule()
    return state
end

-- Shared context submenu uses the bookmark chooser's identity and controller.
function A.ListMenuEntries(anchor,item,suffix,changed,label)
    local entries={};local key=L.Key(item,suffix)
    for _,list in ipairs(L.Lists()) do
        local id=list.id
        entries[#entries+1]={label=list.name,checked=L.Has(id,key),action=function()
            ToggleMembership(id,item,suffix,changed)
        end}
    end
    entries[#entries+1]={label="+ Create new list...",action=function()
        if A.OpenSaveMenu(anchor,item,suffix,changed,label) then menu:Choose({new=true}) end
    end}
    return entries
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
    if UI.Popup then UI.Popup(f) else UI.Panel(f, "card") end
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
        if f.reviewRows then return end
        local id, why = L.Create(self:GetText())
        if not id then A.Note(why or "Could not create the list."); return end
        f:Apply(id)
        self:SetText(""); f:Refresh(); f:Hide()
    end)
    function f:Refresh()
        local rows = {}
        if self.reviewRows then
            for i,row in ipairs(self.reviewRows) do rows[i]=row end
        else
            for _, list in ipairs(L.Lists()) do
                rows[#rows + 1] = { list = list, member = L.Has(list.id, self.key) }
            end
        end
        if not self.creating then rows[#rows + 1] = { new = true } end
        local shown = math.max(1, math.min(#rows, MAX_ROWS))
        local footer = self.creating and 38 or 6
        local top = self.label and 26 or 6
        local widest=230
        for _,row in ipairs(rows) do
            self.head:SetText(row.list and row.list.name or "New list…")
            widest=math.max(widest,math.ceil(self.head:GetStringWidth() or 0)+54)
        end
        local available=UIParent:GetWidth()*UIParent:GetEffectiveScale()/self:GetEffectiveScale()-24
        self:SetWidth(math.min(420,math.max(1,available),widest))
        self.head:SetText(self.label and ("Saving: " .. self.label) or ""); self.head:SetShown(self.label ~= nil)
        self.list.box:ClearAllPoints(); self.list.box:SetPoint("TOPLEFT", 6, -top)
        self.list.box:SetPoint("BOTTOMRIGHT", -6, footer)
        self:SetHeight(top + 14 + shown * ROW + (self.creating and 32 or 0))
        self.list:SetData(rows, "No lists yet")
        self.name:SetShown(self.creating == true)
        if self.onChange then self.onChange() end
    end
    -- Toggle membership immediately; "+ New list…" opens the inline name field.
    function f:Choose(d)
        if self.reviewRows then return false end
        if d.new then
            self.creating = true; self:Refresh(); self.name:SetFocus(); return
        end
        local state = ToggleMembership(d.list.id, self.item, self.suffix)
        if state == nil then return end
        self:Refresh()
        self:Hide()   -- one choice, one click: the menu closes once the list is updated
    end
    function f:Apply(id)   -- add the current item to a freshly created list
        if self.reviewRows then return false end
        local state = ToggleMembership(id, self.item, self.suffix)
        self.creating = false
    end
    f:SetScript("OnShow", function() if not R.QuietForged then catcher:Show() end end)
    f:SetScript("OnHide", function(self)
        catcher:Hide(); self.creating = false; self.name:Hide(); self.onChange = nil
        local a, rebinding = self.anchor, self.rebinding or self.reviewRows~=nil
        self.anchor = nil; self.rebinding = nil; self.reviewRows=nil
        if a and a.Refresh then a:Refresh() end
        if a and a.onClosed and not rebinding then a.onClosed(a) end
    end)
    if UISpecialFrames then tinsert(UISpecialFrames, "TwichUIAuctionSaveMenu") end
    menu = f
    return f
end

-- item/suffix identify what is saved; onChange re-draws the caller's rows.
function A.OpenSaveMenu(anchor, item, suffix, onChange, label)
    if anchor.reviewOnly then return false end
    local key = L.Key(item, suffix)
    if not key then return false end
    local f = Menu()
    if f:IsShown() and f.anchor == anchor then f:Hide(); return false end
    local old = f.anchor
    f.reviewRows=nil
    f.anchor, f.item, f.suffix, f.key, f.creating, f.onChange, f.label = anchor, item, suffix or 0, key, false, onChange, label
    f:ClearAllPoints(); f:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", -4, -2)
    f:Refresh()
    A.OpenPopup(f,anchor)
    if anchor.Refresh then anchor:Refresh() end
    if old and old ~= anchor and old.Refresh then old:Refresh() end
    return true
end
-- A test-only chooser uses the exact production geometry and row renderer.
-- The synthetic rows never inspect or mutate the user's saved lists.
function A.OpenReviewSaveMenu(anchor, fixture)
    if not (R.TestLab and A.Context()=="preview" and anchor and fixture) then return false end
    local f=Menu()
    if f:IsShown() then f:Hide() end
    f.reviewRows={}
    for i,name in ipairs(fixture.names or {}) do
        f.reviewRows[#f.reviewRows+1]={list={name=W.Text(name,L.NAME_MAX) or "Review list"},member=fixture.members and fixture.members[i]==true}
    end
    f.anchor,f.item,f.suffix,f.key,f.creating,f.onChange,f.label=anchor,nil,nil,nil,false,nil,fixture.label or "Review fixture"
    if anchor.DismissTooltip then anchor:DismissTooltip() end
    f:ClearAllPoints();f:SetPoint("TOPLEFT",anchor,"BOTTOMLEFT",-4,-2)
    f:Refresh(); A.OpenPopup(f,anchor)
    if anchor.Refresh then anchor:Refresh() end
    return true
end
function A.CloseSaveMenu() if menu then menu:Hide() end end
function A.SaveMenu() return menu end

-- List-level actions use the same anchored interaction and sizing as other context menus.
local actions
function A.ActionMenu(anchor, entries)
    local controller = anchor.listOptionsMenu
    if controller and controller:IsMenuOpen() then controller:CloseMenu(); return false end
    if actions then actions:CloseMenu() end
    anchor.listOptionsEntries = entries
    if not controller then
        controller = R.DesignComponents.ContextMenu(R.QuietForged.Context(anchor), anchor, 210,
            function() return anchor.listOptionsEntries end, { maxRows = 3 })
        anchor.listOptionsMenu = controller
    end
    actions = controller
    controller:OpenMenu()
    return true
end
function A.CloseActionMenu(anchor)
    if anchor then
        if anchor.listOptionsMenu then anchor.listOptionsMenu:CloseMenu() end
    elseif actions then actions:CloseMenu() end
end
