-- Adventure Center: shared widgets, one owner for every page (fonts, rows, tables, menus, item icons, stars).
-- Built on the crafted look (CraftLook.lua) and FrameLook buttons; textures only, no per-frame work.
local R = TwichUI
local A = R.Adventure
local UI = {}
A.UI = UI

UI.IVORY, UI.MUTED, UI.GOLD, UI.GREEN, UI.AMBER, UI.RED = { .98, .92, .80 }, { .83, .77, .67 }, { .94, .77, .46 }, { .67, .84, .51 }, { .98, .75, .32 }, { .92, .49, .40 }
UI.STAR = R.PATH .. [[media\adventure\emblem-wishlist.tga]]
UI.GF = R.PATH .. [[media\groupfinder\]]
UI.DONE = R.PATH .. [[media\guides\status-done-small]]
UI.TODO = R.PATH .. [[media\guides\status-current-small]]
UI.FAILED = R.PATH .. [[media\guides\status-failed-small]]

local function L() return R.Look end
local function CL() return R.CraftLook end
local raidArt = { [249] = "onyxia", [409] = "molten-core", [469] = "blackwing-lair", [533] = "naxxramas", [509] = "ahnqiraj",
    [531] = "ahnqiraj", [3052] = "barrow-deeps", [2981] = "hyjal-summit" }
function UI.Plain(v) return type(v) == "string" and v:gsub("|", "||") or v == nil and "" or tostring(v) end
function UI.Text(parent, size, serif, color, wrap)
    local t = L().Text(parent, "body")
    CL().Font(t, size == 12 and 13 or size or 13, true, serif == true and "serif" or serif == "strong" and "strong" or "functional")
    t:SetTextColor(unpack(color or UI.IVORY)); t:SetJustifyH("LEFT"); t:SetJustifyV("MIDDLE"); t:SetWordWrap(wrap == true)
    return t
end
function UI.Set(t, v) t:SetText(UI.Plain(v)) end
-- A wrapping text that fills its parent's width less `inset` (two anchors alone leave some renderers without a width).
function UI.FillWidth(t, parent, inset)
    local function Fit() local w = parent:GetWidth(); if w and w > 0 then t:SetWidth(w - (inset or 0)) end end
    parent:HookScript("OnSizeChanged", Fit); Fit()
    return t
end
-- Explanatory tooltips use the shared surface; native item tooltips keep the game's own contents.
local function HideNativeTip(owner)
    if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(owner) then GameTooltip:Hide() end
end
function UI.CloseTips(root)
    if not root then return end
    if R.QuietForged then
        local ctx = R.QuietForged.Context(root)
        if ctx.activeTooltip then ctx.activeTooltip:Hide() end
    end
    local owner = GameTooltip and GameTooltip.GetOwner and GameTooltip:GetOwner()
    while owner do
        if owner == root then GameTooltip:Hide(); return end
        owner = owner:GetParent()
    end
end
function UI.Tip(host, title, body)
    if host.SetMotionScriptsWhileDisabled then host:SetMotionScriptsWhileDisabled(true) end
    local tip
    local function Resolve(value)
        if type(value) == "function" then value = value(host) end
        return value and UI.Plain(value)
    end
    host:HookScript("OnEnter", function(self)
        local a, b = Resolve(title), Resolve(body)
        if not (a or b) then return end
        if R.QuietForged and R.DesignComponents then
            if not tip then
                tip = R.DesignComponents.Tooltip(R.QuietForged.Context(self), self, {
                    title = function() return Resolve(title) end,
                    text = function() return Resolve(body) end,
                })
                tip:Open()
            end
        elseif GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(a or "Adventure Center", 1, .94, .80)
            if b and b ~= "" then GameTooltip:AddLine(b, .85, .80, .70, true) end
            GameTooltip:Show()
        end
    end)
    host:HookScript("OnLeave", HideNativeTip)
    host:HookScript("OnHide", HideNativeTip)
end
function UI.Rule(parent, x, y, width)
    local t = L().Solid(parent, "BORDER", { .43, .33, .23 }, .55)
    t:SetPoint("TOPLEFT", x, -y); t:SetSize(width, 1); return t
end
-- Buttons are made on a plain holder and then moved under `parent`, so the crafted window's automatic dressing does not claim them
-- before their own silhouette (segment, dropdown) is chosen.
local holder
local CRAFT = { confirmation = "confirmation", danger = "danger", segment = "segment", dropdown = "dropdown", chip = "chip" }
function UI.Button(parent, label, x, y, width, height, action, kind)
    holder = holder or CreateFrame("Frame", nil, UIParent)
    local b = R.FrameLook.Button(holder, label, width, kind == "confirmation" and "primary" or kind == "danger" and "danger" or "secondary", action)
    CL().Control(b, CRAFT[kind] or "secondary")
    b:SetParent(parent)
    if x then b:SetPoint("TOPLEFT", x, -y) end
    b:SetHeight(height or 26)
    if b.text then
        CL().Font(b.text, 14, true, kind == "confirmation" and "strong" or "functional")
        b.text:SetWordWrap(false)
        -- FrameLook creates its own label region. Dynamic labels need to write to that region.
        function b:SetText(value) self.text:SetText(value) end
        function b:GetText() return self.text:GetText() end
    end
    return b
end
function UI.Edit(parent, x, y, width, placeholder, changed, numeric, maxLetters)
    local b = L().EditBox(parent, width, 26)
    if x then b:SetPoint("TOPLEFT", x, -y) end
    CL().Dress(b, "field"); CL().Font(b, 13, true)
    b:SetAutoFocus(false); b:SetMaxLetters(maxLetters or (numeric and 4 or 128))
    if numeric then b:SetNumeric(true) end
    b:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    b:SetScript("OnEnterPressed", function(self) self:ClearFocus(); if self.onEnter then self.onEnter(self:GetText()) end end)
    b:SetScript("OnTextChanged", function(self, user)
        -- text set from code (a saved note) hides the placeholder too, not only typing
        if self.hint then self.hint:SetShown(not self:HasFocus() and (self:GetText() or "") == "") end
        if user and changed then changed(self:GetText()) end
    end)
    if placeholder and changed then
        b.hint = CL().SearchDecoration(b, placeholder)   -- a live filter: magnifying glass and hint
    elseif placeholder then
        -- a plain field (a note, an item ID): a hint without the search glass
        b:SetTextInsets(8, 8, 0, 0)
        local hint = UI.Text(b, 12, false, UI.MUTED); hint:SetPoint("LEFT", 8, 0); hint:SetWidth(width - 16); hint:SetText(placeholder)
        local function Paint() hint:SetShown(not b:HasFocus() and (b:GetText() or "") == "") end
        b:HookScript("OnEditFocusGained", Paint); b:HookScript("OnEditFocusLost", Paint)
        b.hint = hint
        Paint()
    end
    return b
end
function UI.Panel(parent, kind)
    local p = CreateFrame("Frame", nil, parent)
    CL().PanelFace(p, kind or "espresso")
    return p
end
function UI.Segment(parent, label, x, y, width, action)
    local b = UI.Button(parent, label, x, y, width, 26, action, "segment")
    function b:Select(on) if self.SetSelected then self:SetSelected(on == true) end end
    return b
end

-- Content tabs use the shared tab selection and feedback renderer.
function UI.Tab(parent, label, x, y, width, action)
    local b = R.DesignComponents.Tab(R.QuietForged.Context(parent), parent, label, width, action, 26)
    if x then b:SetPoint("TOPLEFT", x, -y) end
    function b:Select(on) self:SetSelected(on == true) end
    return b
end

-- A small icon button with a hover tooltip.
function UI.IconButton(parent, texture, size, action, title, body)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(); b.icon:SetTexture(texture)
    if R.GameplayLook then
        b.hl = R.GameplayLook.Highlight(b, "HIGHLIGHT")
        b.hl:SetAlpha(.4)
    else
        b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetTexture(texture); b.hl:SetBlendMode("ADD"); b.hl:SetAlpha(.35)
    end
    b:SetScript("OnClick", function(self) if action then action(self) end end)
    if title then UI.Tip(b, title, body) end
    return b
end

-- Wishlist star: a real button; filled and "On wishlist" text in its tooltip, so state is not colour alone.
function UI.Star(parent, size)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size or 18, size or 18)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(); b.icon:SetTexture(UI.STAR)
    function b:Paint(on)
        self.on = on
        if on then self.icon:SetVertexColor(1, 1, 1); self.icon:SetDesaturated(false)
        else self.icon:SetVertexColor(.67, .55, .42); self.icon:SetDesaturated(true) end
    end
    function b:SetReference(id, expected)
        self.item, self.expected = id, expected
        local info = id and A.Items.Get(id, expected)
        local mismatch = info and info.state == "mismatch"
        self:SetEnabled(not mismatch or A.Loot.IsWished(id))
        self:Paint(id ~= nil and A.Loot.IsWished(id))
    end
    b:SetScript("OnClick", function(self)
        if not self.item then return end
        local info = A.Items.Get(self.item, self.expected)
        if info.state == "mismatch" and not A.Loot.IsWished(self.item) then return end
        local ok, why = A.Loot.Toggle(self.item)
        if not ok and why then R.Print("%s", why) end
        self:SetReference(self.item, self.expected)
    end)
    UI.Tip(b, function(self) return self.on and "On your wishlist" or "Add to wishlist" end,
        "One wishlist across the Loot Index, Group Finder, tracker and run summary. Private to you.")
    b:Paint(false)
    return b
end

-- Item icon with a quality rim and the game's item tooltip.
function UI.ItemIcon(parent, size)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetPoint("TOPLEFT", 1, -1); b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(.07, .93, .07, .93)
    b.rim = L().Solid(b, "BACKGROUND", { .3, .25, .2 }, 1); b.rim:SetAllPoints()
    b.count = UI.Text(b, 11, false, UI.IVORY); b.count:SetPoint("BOTTOMRIGHT", -1, 1); b.count:SetJustifyH("RIGHT")
    function b:SetItem(id, count, expected)
        self.item, self.expected = id, expected
        local info = id and A.Items.Get(id, expected)
        self.icon:SetTexture(info and info.state ~= "mismatch" and info.icon or [[Interface\Icons\INV_Misc_QuestionMark]])
        local q = info and A.Items.QUALITY[info.quality]
        if q then self.rim:SetColorTexture(q[1] * .8, q[2] * .8, q[3] * .8, 1) else self.rim:SetColorTexture(.3, .25, .2, 1) end
        self.count:SetText(count and count > 1 and tostring(count) or "")
    end
    b:SetScript("OnEnter", function(self)
        if not self.item or not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local info = A.Items.Get(self.item, self.expected)
        if info.state == "mismatch" then
            GameTooltip:SetText(UI.Plain(self.expected), 1, .94, .80)
            GameTooltip:AddLine(UI.Plain("Item " .. self.item .. " resolves to " .. info.name .. " in this client."), 1, .76, .36, true)
            GameTooltip:AddLine("The catalog identity is unverified.", .85, .80, .70, true)
        elseif GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.item)
        else GameTooltip:SetHyperlink("item:" .. self.item) end
        if self.extra then GameTooltip:AddLine(self.extra, .85, .80, .70, true) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", HideNativeTip)
    b:HookScript("OnHide", HideNativeTip)
    b:SetScript("OnClick", function(self)
        if self.item and IsModifiedClick and IsModifiedClick("CHATLINK") then
            local info = A.Items.Get(self.item, self.expected)
            if info and info.state == "ready" and info.link and ChatEdit_InsertLink then ChatEdit_InsertLink(info.link) end
        end
    end)
    return b
end

-- Item name text coloured by quality, with a word for states colour cannot carry.
function UI.ItemName(row, expected)
    local info = row and A.Items.Get(row, expected)
    if not info then return "Unknown item", UI.MUTED end
    if info.state == "loading" then return (info.name or expected or ("Item " .. row)) .. " (loading)", UI.MUTED end
    if info.state == "mismatch" then return info.name .. " (reference said " .. (info.expected or "?") .. ")", UI.AMBER end
    if info.state == "unavailable" then return (expected or ("Item " .. row)) .. " (unavailable)", UI.MUTED end
    return info.name, A.Items.QUALITY[info.quality] or UI.IVORY
end

---------------------------------------------------------------------------
-- A scrolling list of pooled rows. spec: { rowHeight, build(row), paint(row, data, index) }
---------------------------------------------------------------------------
function UI.List(parent, x, y, width, height, spec)
    local list = CreateFrame("Frame", nil, parent)
    list:SetPoint("TOPLEFT", x, -y); list:SetSize(width, height)
    list.rows, list.data, list.offset = {}, {}, 0
    local visible = math.floor((height - 4) / spec.rowHeight)
    list.visible = visible
    local painting = false
    local function Change(_, value)
        if not painting then list.offset = math.floor(value + .5); list:Paint() end
    end
    local Q, C = R.QuietForged, R.DesignComponents
    if Q then
        list.slider = C.Scrollbar(Q.Context(list), list, function(value) Change(nil, value) end, 1, 1)
        list.slider:SetPoint("TOPRIGHT", -2, -4)
        list.slider:SetHeight(height - 8)
    else
        list.slider = CreateFrame("Slider", nil, list); list.slider:SetPoint("TOPRIGHT", -2, -4); list.slider:SetSize(10, height - 8)
        list.slider:SetOrientation("VERTICAL"); list.slider:SetMinMaxValues(0, 0); list.slider:SetValueStep(1)
        list.slider:SetThumbTexture(R.PATH .. [[media\style-v2\craft\slider-thumb.tga]])
        local thumb = list.slider:GetThumbTexture()
        thumb:SetSize(5, 24)
        list.slider:SetScript("OnValueChanged", Change)
    end
    list.ScrollBar = list.slider
    if not Q then CL().ScrollRail(list) end
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta)
        list.offset = math.max(0, math.min(math.max(0, #list.data - visible), list.offset - delta)); list:Paint()
    end)
    for i = 1, visible do
        local row = CreateFrame("Button", nil, list)
        row:SetPoint("TOPLEFT", 2, -2 - (i - 1) * spec.rowHeight); row:SetSize(width - (Q and 20 or 14), spec.rowHeight)
        if Q then
            row.sharedRow = Q.Row(row)
            row.sharedRow:SetStripe(i % 2 == 0)
        else
            row.bg = L().Solid(row, "BACKGROUND", { .14, .105, .076 }, i % 2 == 0 and .22 or .06); row.bg:SetAllPoints()
            row.sel = CL().Sheet(row, "selection", { layer = "BACKGROUND", sub = 3, corner = 8, inset = { 1, 1, 1, 1 } }); row.sel:Hide()
            row.hover = CL().Sheet(row, "selection-hot", { layer = "BACKGROUND", sub = 2, corner = 8, inset = { 1, 1, 1, 1 } }); row.hover:SetAlpha(.55); row.hover:Hide()
            row:SetScript("OnEnter", function(self) self.hover:Show() end)
            row:SetScript("OnLeave", function(self) self.hover:Hide() end)
        end
        row:SetScript("OnClick", function(self, button) if self.data and spec.click then spec.click(self.data, button, self) end end)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row.index = i
        spec.build(row)
        list.rows[i] = row
    end
    list.empty = UI.Text(list, 14, true, UI.MUTED, true); list.empty:SetPoint("CENTER", 0, 10); list.empty:SetSize(width - 60, 80)
    list.empty:SetJustifyH("CENTER")
    function list:SetData(data, emptyText, focus)
        self.data = data or {}
        self.offset = math.max(0, math.min(math.max(0, #self.data - visible), self.offset))
        self.emptyText = emptyText
        self:ScrollTo(focus, true)
        self:Paint()
    end
    function list:SetVisibleRows(count)
        visible = math.max(1, math.min(#self.rows, count))
        self.visible = visible
        self:SetHeight(visible * spec.rowHeight + 4)
        self.slider:SetHeight(self:GetHeight() - 8)
        self.offset = math.max(0, math.min(math.max(0, #self.data - visible), self.offset))
    end
    function list:Paint()
        painting = true
        local max = math.max(0, #self.data - visible)
        self.slider:SetHeight(self:GetHeight() - 8)
        if Q then
            self.slider:SetMetrics(#self.data, visible, self.offset)
        else
            self.slider:SetMinMaxValues(0, max); self.slider:SetValue(self.offset)
            if self.materialRail then self.materialRail.Fit(#self.data * spec.rowHeight + 4)
            else self.slider:SetShown(max > 0) end
        end
        for i, row in ipairs(self.rows) do
            local d = i <= visible and self.data[self.offset + i] or nil
            row.data = d
            row:SetShown(d ~= nil)
            if d then
                local selected = spec.selected and spec.selected(d) or false
                if row.sharedRow then row.sharedRow:SetSelected(selected) else row.sel:SetShown(selected) end
                spec.paint(row, d, self.offset + i)
            end
        end
        self.empty:SetShown(#self.data == 0)
        UI.Set(self.empty, self.emptyText or "Nothing to show.")
        painting = false
    end
    function list:ScrollTo(index, deferPaint)
        if index and (index <= self.offset or index > self.offset + visible) then
            self.offset = math.max(0, math.min(math.max(0, #self.data - visible), index - 1))
            if not deferPaint then self:Paint() end
        end
    end
    return list
end

---------------------------------------------------------------------------
-- One shared pop-up menu: entries { text, icon?, checked?, disabled?, header?, action }
---------------------------------------------------------------------------
local menu, sharedMenu, sharedEntries
function UI.IsMenuShown(owner) return menu and menu.owner == owner and menu:IsShown() end
function UI.CloseMenu(owner)
    if menu and (owner == nil or owner == menu.owner) then menu:Hide() end
end
function UI.MenuShown() return menu ~= nil and menu:IsShown() end
function UI.Menu(anchor, title, entries, width)
    local Q, C = R.QuietForged, R.DesignComponents
    width = width or 240
    if Q and C then
        UI.CloseMenu()
        sharedEntries={}
        for _,entry in ipairs(entries) do
            sharedEntries[#sharedEntries+1]={label=entry.text,icon=entry.icon,checked=entry.checked,disabled=entry.disabled or entry.header,
                color=entry.header and UI.GOLD or nil,keep=entry.keep,action=entry.action}
        end
        if sharedMenu then sharedMenu:CloseMenu()
        else
            sharedMenu=C.ContextMenu(Q.Context(UIParent),UIParent,width,function() return sharedEntries end,{maxRows=10,maxEntries=512})
        end
        sharedMenu:SetMenuAnchor(anchor,width,false)
        menu=sharedMenu:PopupFrame();menu.owner=anchor;menu.menuController=sharedMenu
        sharedMenu:OpenMenu()
        return menu
    end
    if not menu then
        menu = CreateFrame("Frame", nil, UIParent)
        menu:SetFrameStrata("FULLSCREEN_DIALOG"); menu:EnableMouse(true); menu:SetClampedToScreen(true)
        if Q then C.Floating(Q.Context(menu), UIParent, menu) else CL().PanelFace(menu, "walnut") end
        menu.title = UI.Text(menu, 15, true); menu.title:SetPoint("TOPLEFT", 12, -8)
        menu.close = R.FrameLook.Close(menu, function() UI.CloseMenu() end); menu.close:SetPoint("TOPRIGHT", -6, -6); menu.close:SetSize(20, 20)
        menu.scroll = CreateFrame("ScrollFrame", nil, menu, "UIPanelScrollFrameTemplate")
        menu.content = CreateFrame("Frame", nil, menu.scroll); menu.content:SetSize(100, 1); menu.scroll:SetScrollChild(menu.content)
        if Q then Q.Scroll(menu.scroll, { shared = true }) else CL().ScrollRail(menu.scroll) end
        menu.items = {}
    end
    local scale = anchor:GetEffectiveScale() / UIParent:GetEffectiveScale()
    menu.owner = anchor
    menu:SetScale(scale)
    local rowH, n = 24, #entries
    local height = math.min(36 + n * rowH + 10, 420)
    menu:SetSize(width, height); menu:ClearAllPoints(); menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -3)
    UI.Set(menu.title, title or "")
    menu.scroll:ClearAllPoints(); menu.scroll:SetPoint("TOPLEFT", 8, -32); menu.scroll:SetPoint("BOTTOMRIGHT", -26, 8)
    menu.content:SetWidth(width - 36)
    for i, e in ipairs(entries) do
        local b = menu.items[i]
        if not b then
            b = CreateFrame("Button", nil, menu.content)
            if not Q then b.hover = L().Solid(b, "BACKGROUND", { .27, .22, .15 }, .55); b.hover:SetAllPoints(); b.hover:Hide() end
            b.text = UI.Text(b, 13); b.text:SetPoint("LEFT", 24, 0); b.text:SetPoint("RIGHT", -4, 0)
            b.mark = b:CreateTexture(nil, "OVERLAY"); b.mark:SetSize(14, 14); b.mark:SetPoint("LEFT", 5, 0)
            if not Q then
                b:SetScript("OnEnter", function(self) if self:IsEnabled() then self.hover:Show() end end)
                b:SetScript("OnLeave", function(self) self.hover:Hide() end)
            end
            b:SetScript("OnClick", function(self) local en = self.entry; if en and en.action then en.action(); if not en.keep then UI.CloseMenu() end end end)
            menu.items[i] = b
        end
        b.entry = e
        b:ClearAllPoints(); b:SetPoint("TOPLEFT", 0, -(i - 1) * rowH); b:SetSize(width - 36, rowH - 1)
        if Q and not b.sharedRow then b.sharedRow = Q.Row(b, { variant = "category" }) end
        b:SetEnabled(not e.disabled and not e.header); b:Show()
        UI.Set(b.text, e.text)
        b.text:SetTextColor(unpack(e.header and UI.GOLD or e.disabled and UI.MUTED or UI.IVORY))
        b.mark:SetTexture(e.icon or R.PATH .. [[media\loot\check-small]])
        b.mark:SetShown(e.icon ~= nil or e.checked == true)
        if b.sharedRow then b.sharedRow:SetSelected(e.checked == true) end
    end
    for i = n + 1, #menu.items do menu.items[i]:Hide() end
    menu.content:SetHeight(math.max(1, n * rowH))
    if menu.scroll.materialRail then menu.scroll.materialRail.Fit(n * rowH) end
    menu.scroll:SetVerticalScroll(0)
    menu:Show()
    return menu
end
-- A dropdown button that shows its current choice.
function UI.Dropdown(parent, x, y, width, getLabel, getEntries, title)
    local Q, C = R.QuietForged, R.DesignComponents
    if Q and C then
        local ready = false
        local function Entries()
            local entries = {}
            if ready then
                for _, entry in ipairs(getEntries()) do
                    entries[#entries + 1] = {
                        label = UI.Plain(entry.text), icon = entry.icon, checked = entry.checked,
                        disabled = entry.disabled or entry.header, color = entry.header and UI.GOLD or nil,
                        keep = entry.keep, action = entry.action,
                    }
                end
            end
            return entries
        end
        local config = { context = true, label = UI.Plain(getLabel()), height = 26,
            maxRows = 10, maxEntries = 512, menuWidth = math.max(width, 220) }
        local b = C.Dropdown(Q.Context(parent), parent, width, Entries, nil, nil, config)
        ready = true
        if x then b:SetPoint("TOPLEFT", x, -y) end
        local Open = b.OpenMenu
        function b:OpenMenu()
            if menu and menu.owner ~= self then UI.CloseMenu() end
            menu = self:PopupFrame(); menu.owner = self; menu.menuController = self
            Open(self)
        end
        function b:Refresh()
            config.label = UI.Plain(getLabel())
            self:SetLabel(config.label)
        end
        b:Refresh()
        return b
    end
    local b = UI.Button(parent, "", x, y, width, 26, nil, "dropdown")
    if R.DesignComponents then
        local arrow=R.DesignComponents.Art(R.QuietForged.Context(parent),b,"Controls/dropdown_chevron","OVERLAY")
        arrow:SetSize(16,12);arrow:SetPoint("RIGHT",-8,0)
    else L().Chevron(b, b, "RIGHT", -10, 0, true, UI.IVORY) end
    b.text:ClearAllPoints(); b.text:SetPoint("LEFT", 10, 0); b.text:SetPoint("RIGHT", -24, 0); b.text:SetJustifyH("LEFT")
    b:SetScript("OnClick", function(self)
        if menu and menu:IsShown() and menu.owner == self then UI.CloseMenu(); return end
        UI.Menu(self, title, getEntries(), math.max(width, 220))
    end)
    function b:Refresh() self.text:SetText(UI.Plain(getLabel())) end
    b:Refresh()   -- a label from the start (a fixed one such as "New profile" is never refreshed by a page)
    return b
end

function UI.Money(copper)
    if type(copper) ~= "number" then return "—" end
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    if g > 0 then return ("%dg %02ds"):format(g, s) end
    if s > 0 then return ("%ds %02dc"):format(s, c) end
    return ("%dc"):format(c)
end
function UI.Duration(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    local h, m, s = math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60
    if h > 0 then return ("%d:%02d:%02d"):format(h, m, s) end
    return ("%d:%02d"):format(m, s)
end
function UI.Ago(t)
    if type(t) ~= "number" then return "never" end
    local d = math.max(0, time() - t)
    if d < 3600 then return math.max(1, math.floor(d / 60)) .. " min ago" end
    if d < 86400 then return math.floor(d / 3600) .. " h ago" end
    return math.floor(d / 86400) .. " d ago"
end
function UI.Date(t) return type(t) == "number" and date("%d %b %Y", t) or "—" end

-- Standalone Group Finder keeps its medallions. Adventure Center uses a border-free square
-- thumbnail and one frame, regardless of which sheet the illustration came from.
function UI.Art(inst, size)
    if type(inst) == "string" then return UI.Emblem(inst, size) end
    local name = inst and (inst.art or raidArt[inst.id]) or "dungeon-entrance"
    return UI.ADV .. "thumb-" .. name .. ".tga"
end
function UI.FrameInstanceIcon(texture, show)
    if not texture.instanceRim and show then
        local rim = {}
        local root = texture:GetParent()
        for i = 1, 4 do rim[i] = L().Solid(root, "OVERLAY", { .66, .46, .25 }, .94) end
        rim[1]:SetPoint("TOPLEFT", texture); rim[1]:SetPoint("TOPRIGHT", texture); rim[1]:SetHeight(1)
        rim[2]:SetPoint("BOTTOMLEFT", texture); rim[2]:SetPoint("BOTTOMRIGHT", texture); rim[2]:SetHeight(1)
        rim[3]:SetPoint("TOPLEFT", texture); rim[3]:SetPoint("BOTTOMLEFT", texture); rim[3]:SetWidth(1)
        rim[4]:SetPoint("TOPRIGHT", texture); rim[4]:SetPoint("BOTTOMRIGHT", texture); rim[4]:SetWidth(1)
        texture.instanceRim = rim
    end
    for _, edge in ipairs(texture.instanceRim or {}) do edge:SetShown(show) end
end
function UI.SetInstanceIcon(texture, inst)
    texture:SetTexture(UI.Art(inst))
    texture:SetTexCoord(0, 1, 0, 1)
    UI.FrameInstanceIcon(texture, true)
end

-- Stars as text plus icons: "4/5" is always written beside them.
function UI.Stars(parent, size, onClick)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size * 5 + 40, size)
    f.stars = {}
    for i = 1, 5 do
        local s = CreateFrame("Button", nil, f)
        s:SetSize(size, size); s:SetPoint("LEFT", (i - 1) * size, 0)
        s.icon = s:CreateTexture(nil, "ARTWORK"); s.icon:SetAllPoints(); s.icon:SetTexture(UI.STAR)
        s:SetScript("OnClick", function() if onClick then onClick(i) end end)
        s:EnableMouse(onClick ~= nil)
        f.stars[i] = s
    end
    f.label = UI.Text(f, 12, false, UI.MUTED); f.label:SetPoint("LEFT", size * 5 + 6, 0)
    function f:SetRating(r)
        for i, s in ipairs(self.stars) do
            local on = r and i <= r
            s.icon:SetVertexColor(on and 1 or .4, on and .84 or .37, on and .38 or .33); s.icon:SetDesaturated(not on)
        end
        self.label:SetText(r and (r .. "/5") or "Not rated")
    end
    f:SetRating(nil)
    return f
end

---------------------------------------------------------------------------
-- Shared page components (every page uses these; no page draws its own cards, banners, chips or empty states)
---------------------------------------------------------------------------
UI.SPACE = 14   -- section padding, from docs/settings-design-system.md
UI.ADV = R.PATH .. [[media\adventure\]]

local emblems = {
    overview = "wayfinder", groupFinder = "company", journal = "journal", loot = "treasure",
    readiness = "readiness", players = "traveler", history = "hourglass", tracker = "hourglass",
    progression = "milestone", reputation = "pennant", quests = "scroll", supplies = "treasure",
    wishlist = "wishlist",
}
function UI.Emblem(key, size)
    local name = emblems[key]
    if name then return UI.ADV .. "emblem-" .. name .. (size and size <= 24 and "-small" or "") .. ".tga" end
end
function UI.Scene(key) return UI.ADV .. "scene-" .. key end
local factionScenes = { [749] = "hydraxian", [529] = "argent", [59] = "thorium", [609] = "cenarion",
    [576] = "timbermaw", [910] = "brood", [270] = "zandalar", [2819] = "watchers", [2765] = "hyjal", [2747] = "barkskin" }
function UI.FactionArt(id) return UI.Scene(factionScenes[id] or "reputation") end

-- Resolve the native portrait only after the Journal name agrees with the encounter. An ID from
-- DungeonEncounter is not necessarily an ID in JournalEncounter.
local function EncounterDisplay(boss, inst)
    if not (type(boss) == "table" and EJ_GetCreatureInfo) then return end
    if boss.displayInfo then return boss.displayInfo end
    if boss.displayChecked then return end
    boss.displayChecked = true
    local expected = A.Content.Normalize(boss.name)
    local id = boss.referenceEncounter
    if id and EJ_GetEncounterInfo then
        local ok, name = pcall(EJ_GetEncounterInfo, id)
        if not ok or A.Content.Normalize(A.Ids.Plain(name)) ~= expected then id = nil end
    else id = nil end
    if not id and inst and C_EncounterJournal and C_EncounterJournal.GetInstanceForGameMap and EJ_GetEncounterInfoByIndex then
        local ok, journal = pcall(C_EncounterJournal.GetInstanceForGameMap, inst.instance)
        journal = ok and A.Ids.Plain(journal)
        if type(journal) == "number" and journal > 0 then
            for i = 1, 40 do
                local got, name, _, encounter = pcall(EJ_GetEncounterInfoByIndex, i, journal)
                name = got and A.Ids.Plain(name)
                if type(name) ~= "string" then break end
                if A.Content.Normalize(name) == expected then id = A.Ids.Plain(encounter); break end
            end
        end
    end
    if type(id) == "number" then
        local ok, _, _, _, display = pcall(EJ_GetCreatureInfo, 1, id)
        display = ok and A.Ids.Plain(display)
        if type(display) == "number" and display > 0 then boss.displayInfo = display end
    end
    return boss.displayInfo
end

function UI.EncounterPortrait(texture, boss, inst)
    texture:SetTexCoord(0, 1, 0, 1)
    texture.encounterMember = nil
    local known
    if inst and A.Reference.portraits then
        local byName = A.Reference.portraits[inst.id]
        local name = type(boss) == "table" and boss.name or boss
        known = byName and byName[A.Content.Normalize(name)]
        if known and type(boss) == "table" and boss.npc and boss.npc ~= (known[5] or known[2]) then
            known = nil
        end
    end
    -- The first Journal creature for a group can differ from the verified representative.
    local member = known and known[4]
    local display = member and known[1] or EncounterDisplay(boss, inst) or (known and known[1])
    if display and SetPortraitTextureFromCreatureDisplayID then
        local ok, accepted = pcall(SetPortraitTextureFromCreatureDisplayID, texture, display)
        if ok and accepted ~= false then
            texture.encounterMember = member
            return "client"
        end
    end
    texture:SetTexture(UI.Emblem("journal"))
    return "placeholder"
end

function UI.Icon(texture, id, size)
    local path = UI.Emblem(id, size)
    if path then
        texture:SetTexture(path); texture:SetTexCoord(0, 1, 0, 1)
    elseif R.Icons and R.Icons.Apply then
        R.Icons.Apply(texture, id, size)
    end
    return texture
end

-- A section card: walnut face, a painted icon and a Spectral heading, an optional quiet action at the right.
-- card.body is where content goes (inset by the header). card:SetTitle(text), card.action (a button, if given).
function UI.Card(parent, title, icon, actionLabel, action, raised)
    local c = UI.Panel(parent, raised and "chestnut" or "walnut")
    c.icon = c:CreateTexture(nil, "ARTWORK"); c.icon:SetSize(26, 26); c.icon:SetPoint("TOPLEFT", 11, -7)
    if icon then UI.Icon(c.icon, icon, 26) else c.icon:Hide() end
    c.title = UI.Text(c, raised and 20 or 18, true); c.title:SetPoint("TOPLEFT", icon and 42 or 14, -9); c.title:SetPoint("RIGHT", -12, 0)
    UI.Set(c.title, title or "")
    if actionLabel then
        c.action = UI.Button(c, actionLabel, nil, nil, 104, 24, action)
        c.action:SetPoint("TOPRIGHT", -10, -9)
        local w = c.action.text and c.action.text:GetStringWidth() or 80
        c.action:SetWidth(math.max(80, math.min(170, w + 28)))
        c.title:SetPoint("RIGHT", c.action, "LEFT", -8, 0)
    end
    c.body = CreateFrame("Frame", nil, c); c.body:SetPoint("TOPLEFT", 12, -40); c.body:SetPoint("BOTTOMRIGHT", -12, 10)
    function c:SetTitle(text) UI.Set(self.title, text) end
    return c
end

-- Dedicated landscapes only. Instances without one use the shared waygate scene.
local dedicated = {
    ["ragefire-chasm"] = true, deadmines = true, ["wailing-caverns"] = true, ["shadowfang-keep"] = true,
    ["blackfathom-deeps"] = true, ["blackrock-depths"] = true, scholomance = true, onyxia = true,
    gnomeregan = true, uldaman = true,
    ["zul-farrak"] = true, stockade = true, ["scarlet-monastery"] = true, ["ancient-zul-gurub"] = true,
    ["molten-core"] = true, ["blackwing-lair"] = true, naxxramas = true, ahnqiraj = true,
    ["hall-of-thanes"] = true, ["ruins-of-lordaeron"] = true, ["drowned-city"] = true, ["kroldok-stronghold"] = true,
    ["shapers-terrace"] = true, ["barrow-deeps"] = true, ["hyjal-summit"] = true, ["alcaz-prison"] = true,
    ["razorfen-kraul"] = true, ["razorfen-downs"] = true, maraudon = true, ["sunken-temple"] = true,
    ["dire-maul"] = true, stratholme = true, ["city-of-dalaran"] = true, ["blackmaw-hold"] = true,
    ["excavation-site-wetlands"] = true,
    ["lower-blackrock-spire"] = "blackrock-spire", ["upper-blackrock-spire"] = "blackrock-spire",
}
function UI.BannerPath(inst)
    local art = inst and (inst.art or raidArt[inst.id])
    local scene = dedicated[art]
    return UI.ADV .. "banner-" .. (type(scene) == "string" and scene or scene and art or "waygate")
end
-- The texture is always cropped to its own proportions (never stretched): wider frames show a band around `focus`
-- (0 top .. 1 bottom of the 2:1 painting), narrower ones a centred slice.
function UI.Banner(parent)
    local t = parent:CreateTexture(nil, "ARTWORK", nil, 1)
    function t:SetPainting(path, naturalAspect, focus, horizontalFocus)
        self:SetTexture(path)
        local w, h = self:GetWidth(), self:GetHeight()
        if not (w and h and w > 0 and h > 0) then self:SetTexCoord(0, 1, 0, 1); return end
        local aspect = w / h
        if aspect >= naturalAspect then
            local fy = naturalAspect / aspect
            local top = math.max(0, math.min(1 - fy, (focus or .5) - fy / 2))
            self:SetTexCoord(0, 1, top, top + fy)
        else
            local fx = aspect / naturalAspect
            local left = math.max(0, math.min(1 - fx, (horizontalFocus or .5) - fx / 2))
            self:SetTexCoord(left, left + fx, 0, 1)
        end
    end
    function t:SetInstance(inst, focus)
        self:SetPainting(UI.BannerPath(inst), 2, focus, .60)
    end
    return t
end

-- A filter chip with its own clear button: an active filter is always visible and always removable.
function UI.Chip(parent, onClear)
    local b = UI.Button(parent, "", nil, nil, 100, 24, nil, "chip")
    b.text:ClearAllPoints(); b.text:SetPoint("LEFT", 10, 0); b.text:SetJustifyH("LEFT"); CL().Font(b.text, 12, true)
    b.x = UI.Text(b, 13, false, UI.MUTED); b.x:SetPoint("RIGHT", -8, 0); b.x:SetText("×")
    b:SetScript("OnClick", function(self) if onClear then onClear(self.key) end end)
    function b:SetChip(key, label)
        self.key = key
        UI.Set(self.text, label)
        self:SetWidth(math.min(260, self.text:GetStringWidth() + 34))
        self:Show()
    end
    UI.Tip(b, "Active filter", "Click to remove this filter.")
    return b
end
-- A row of chips laid out left to right. row:Set({ { key, label }, ... }); row.width after layout.
function UI.ChipRow(parent, onClear)
    local r = CreateFrame("Frame", nil, parent); r:SetSize(10, 24)
    r.chips = {}
    function r:Set(list)
        local x = 0
        for i, e in ipairs(list) do
            local chip = self.chips[i]
            if not chip then chip = UI.Chip(self, onClear); self.chips[i] = chip end
            chip:SetChip(e[1], e[2]); chip:ClearAllPoints(); chip:SetPoint("LEFT", x, 0)
            x = x + chip:GetWidth() + 6
        end
        for i = #list + 1, #self.chips do self.chips[i]:Hide() end
        self.width = x
        self:SetWidth(math.max(1, x))
    end
    return r
end

function UI.Progress(parent, width, height)
    return CL().Progress(parent, width, height or 8)
end

-- Each atlas cell holds one percent of the ring. The position math also lives
-- in make_adventure_art.py so the pieces meet at their original pixel positions.
function UI.ReadinessDial(parent, size)
    local dial = CreateFrame("Frame", nil, parent)
    dial:SetSize(size, size)
    local scale = size / 256
    local track = dial:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints(); track:SetTexture(UI.ADV .. "readiness-dial-track.tga")
    local bezel = dial:CreateTexture(nil, "ARTWORK", nil, 3)
    bezel:SetAllPoints(); bezel:SetTexture(UI.ADV .. "readiness-dial-bezel.tga")
    local parts = {}
    for i = 0, 99 do
        local radians = (i + .5) * math.pi / 50
        local x = math.floor(128 + 84 * math.sin(radians) + .5) - 18
        local y = math.floor(128 - 84 * math.cos(radians) + .5) - 18
        local u, v = (i % 10) * 40 + 2, math.floor(i / 10) * 40 + 2
        local part = dial:CreateTexture(nil, "ARTWORK", nil, 1)
        part:SetTexture(UI.ADV .. "readiness-dial-fill.tga")
        part:SetTexCoord(u / 512, (u + 36) / 512, v / 512, (v + 36) / 512)
        part:SetSize(36 * scale, 36 * scale)
        part:SetPoint("TOPLEFT", x * scale, -y * scale)
        part:Hide()
        parts[i + 1] = part
    end
    dial.percent = UI.Text(dial, math.floor(size * .25), true)
    dial.percent:SetPoint("CENTER"); dial.percent:SetJustifyH("CENTER"); dial.percent:SetJustifyV("MIDDLE")
    function dial:SetScore(percent, tone)
        local count = math.max(0, math.min(100, math.floor((percent or 0) + .5)))
        if self.count == count and self.tone == tone and self.reported == (percent ~= nil) then return end
        self.count, self.tone, self.reported = count, tone, percent ~= nil
        for i, part in ipairs(parts) do
            part:SetShown(i <= count)
            if i <= count then part:SetVertexColor(unpack(tone or UI.GOLD)) end
        end
        self.percent:SetText(percent and (count .. "%") or "—")
        self.percent:SetWidth(math.ceil(self.percent:GetUnboundedStringWidth()) + 2)
        self.percent:SetHeight(0)
        self.percent:SetHeight(math.ceil(self.percent:GetStringHeight()) + 2)
    end
    return dial
end

-- Evaluation scores the readable checks. Only show an overall score once every required check is readable.
function UI.ReadinessState(e)
    local unknown = e.unknownRequired or 0
    if not e.percent then return unknown > 0 and "Checks unavailable" or "Nothing required", UI.MUTED end
    local percent = unknown == 0 and e.percent or nil
    if e.met < e.required - unknown then return "Preparation needed", UI.AMBER, percent end
    if unknown > 0 then return "Checks pending", UI.AMBER end
    return "Ready", UI.GREEN, percent
end

function UI.CharacterPortrait(texture, who)
    texture:SetTexCoord(0, 1, 0, 1)
    if SetPortraitTexture and pcall(SetPortraitTexture, texture, "player", true) then
        texture.portraitSource = "player"
    else
        texture:SetTexture(UI.ClassBadge(who.class) or UI.Emblem("players"))
        texture.portraitSource = "class"
    end
end

-- A designed empty state: painted icon, a heading, one or two sentences and the action that fills it.
function UI.Empty(parent, width, height, icon)
    local e = CreateFrame("Frame", nil, parent); e:SetSize(width, height)
    e.icon = e:CreateTexture(nil, "ARTWORK"); e.icon:SetSize(40, 40); e.icon:SetPoint("TOP", 0, -math.max(6, height / 2 - 70))
    UI.Icon(e.icon, icon or "explore", 40)
    e.title = UI.Text(e, 17, true); e.title:SetPoint("TOP", e.icon, "BOTTOM", 0, -8); e.title:SetWidth(width - 40); e.title:SetJustifyH("CENTER")
    e.body = UI.Text(e, 13, false, UI.MUTED, true); e.body:SetPoint("TOP", e.title, "BOTTOM", 0, -6); e.body:SetWidth(width - 60)
    e.body:SetJustifyH("CENTER"); e.body:SetJustifyV("TOP"); e.body:SetHeight(48)
    e.button = UI.Button(e, "", nil, nil, 180, 26, function() if e.action then e.action() end end, "confirmation")
    e.button:SetPoint("TOP", e.body, "BOTTOM", 0, -6)
    function e:Set(title, body, label, action, iconID)
        if iconID then UI.Icon(self.icon, iconID, 40) end
        UI.Set(self.title, title); UI.Set(self.body, body or "")
        self.action = action
        self.button:SetShown(label ~= nil and action ~= nil)
        if label then self.button:SetText(label); self.button:SetWidth(math.max(140, self.button.text:GetStringWidth() + 36)) end
        self:Show()
    end
    return e
end

-- Class colours and class/role badges (packaged art).
function UI.ClassColor(class)
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    return c and { c.r, c.g, c.b } or UI.IVORY
end
function UI.ClassBadge(class, small)
    return class and (R.PATH .. [[media\guildloc\class-]] .. class .. (small and "-small" or "")) or nil
end
UI.ROLE_ART = { TANK = "tank", HEALER = "healer", DAMAGER = "dps" }
function UI.RoleBadge(role) return UI.ROLE_ART[role] and (R.PATH .. [[media\partydeath\role-]] .. UI.ROLE_ART[role]) or nil end

-- A label + value pair on one line: "Level  13–18".
function UI.Fact(parent, label, width)
    local f = CreateFrame("Frame", nil, parent); f:SetSize(width or 200, 18)
    f.label = UI.Text(f, 12, false, UI.MUTED); f.label:SetPoint("LEFT"); f.label:SetWidth(96); f.label:SetText(label)
    f.value = UI.Text(f, 13); f.value:SetPoint("LEFT", 100, 0); f.value:SetPoint("RIGHT")
    function f:SetValue(v) UI.Set(self.value, v) end
    return f
end

-- Provenance words used everywhere (status is never colour alone).
UI.PROVENANCE = { forever = "Verified on Forever", observed = "Seen in your game", communityobserved = "Recorded by Forever players", inherited = "Classic reference, unverified",
    foreverdb = "Seen in Forever, ForeverDB.net", foreverdbclassic = "Classic data, ForeverDB.net",
    historicalobserved = "Recorded in an earlier Forever build", foreverbeta = "Forever beta reference, unverified on live" }
UI.PROVENANCE_SHORT = { forever = "Forever", observed = "Seen", communityobserved = "Player records",
    historicalobserved = "Earlier records", inherited = "Classic reference",
    foreverdb = "ForeverDB", foreverdbclassic = "Classic data",
    foreverreference = "Forever reference", foreverbeta = "Beta reference" }
