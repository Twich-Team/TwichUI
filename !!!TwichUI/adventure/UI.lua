-- Adventure Center: shared widgets, one owner for every page (fonts, rows, tables, menus, item icons, stars).
-- Built on the crafted look (CraftLook.lua) and FrameLook buttons; textures only, no per-frame work.
local R = TwichUI
local A = R.Adventure
local UI = {}
A.UI = UI

UI.IVORY, UI.MUTED, UI.GOLD, UI.GREEN, UI.AMBER, UI.RED = { .97, .91, .78 }, { .68, .63, .54 }, { .86, .70, .40 }, { .63, .80, .47 }, { .96, .74, .30 }, { .86, .42, .36 }
UI.STAR = [[Interface\Common\ReputationStar]]
UI.GF = R.PATH .. [[media\groupfinder\]]
UI.DONE = R.PATH .. [[media\guides\status-done-small]]
UI.TODO = R.PATH .. [[media\guides\status-current-small]]
UI.FAILED = R.PATH .. [[media\guides\status-failed-small]]

local function L() return R.Look end
local function CL() return R.CraftLook end
function UI.Plain(v) return type(v) == "string" and v:gsub("|", "||") or v == nil and "" or tostring(v) end
function UI.Text(parent, size, serif, color, wrap)
    local t = L().Text(parent, "body")
    CL().Font(t, size or 13, true, serif and "serif" or nil)
    t:SetTextColor(unpack(color or UI.IVORY)); t:SetJustifyH("LEFT"); t:SetJustifyV("MIDDLE"); t:SetWordWrap(wrap == true)
    return t
end
function UI.Set(t, v) t:SetText(UI.Plain(v)) end
function UI.Tip(host, title, body)
    if host.SetMotionScriptsWhileDisabled then host:SetMotionScriptsWhileDisabled(true) end
    host:HookScript("OnEnter", function(self)
        local a, b = title, body
        if type(a) == "function" then a = a(self) end
        if type(b) == "function" then b = b(self) end
        if not GameTooltip or not (a or b) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(UI.Plain(a or "Adventure Center"), 1, .94, .80)
        if b and b ~= "" then GameTooltip:AddLine(UI.Plain(b), .85, .80, .70, true) end
        GameTooltip:Show()
    end)
    host:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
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
    if b.text then CL().Font(b.text, 13, true); b.text:SetWordWrap(false) end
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

-- A small icon button with a hover tooltip.
function UI.IconButton(parent, texture, size, action, title, body)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(); b.icon:SetTexture(texture)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetTexture(texture); b.hl:SetBlendMode("ADD"); b.hl:SetAlpha(.35)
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
        if on then self.icon:SetTexCoord(0, .5, 0, .5); self.icon:SetVertexColor(1, .86, .4); self.icon:SetDesaturated(false)
        else self.icon:SetTexCoord(0, .5, 0, .5); self.icon:SetVertexColor(.45, .42, .38); self.icon:SetDesaturated(true) end
    end
    b:SetScript("OnClick", function(self)
        if not self.item then return end
        local ok, why = A.Loot.Toggle(self.item)
        if not ok and why then R.Print("%s", why) end
        self:Paint(A.Loot.IsWished(self.item))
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
        self.item = id
        local info = id and A.Items.Get(id, expected)
        self.icon:SetTexture(info and info.icon or [[Interface\Icons\INV_Misc_QuestionMark]])
        local q = info and A.Items.QUALITY[info.quality]
        if q then self.rim:SetColorTexture(q[1] * .8, q[2] * .8, q[3] * .8, 1) else self.rim:SetColorTexture(.3, .25, .2, 1) end
        self.count:SetText(count and count > 1 and tostring(count) or "")
    end
    b:SetScript("OnEnter", function(self)
        if not self.item or not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.item) else GameTooltip:SetHyperlink("item:" .. self.item) end
        if self.extra then GameTooltip:AddLine(self.extra, .85, .80, .70, true) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    b:SetScript("OnClick", function(self)
        if self.item and IsModifiedClick and IsModifiedClick("CHATLINK") then
            local info = A.Items.Get(self.item)
            if info and info.link and ChatEdit_InsertLink then ChatEdit_InsertLink(info.link) end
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
    list.slider = CreateFrame("Slider", nil, list); list.slider:SetPoint("TOPRIGHT", -2, -4); list.slider:SetSize(6, height - 8)
    list.slider:SetOrientation("VERTICAL"); list.slider:SetMinMaxValues(0, 0); list.slider:SetValueStep(1)
    list.slider:SetThumbTexture(R.PATH .. [[media\style-v2\switch-thumb.tga]])
    local thumb = list.slider:GetThumbTexture(); thumb:SetSize(5, 28); thumb:SetVertexColor(.72, .51, .28)
    local painting = false
    list.slider:SetScript("OnValueChanged", function(_, value) if not painting then list.offset = math.floor(value + .5); list:Paint() end end)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta)
        list.offset = math.max(0, math.min(math.max(0, #list.data - visible), list.offset - delta)); list:Paint()
    end)
    for i = 1, visible do
        local row = CreateFrame("Button", nil, list)
        row:SetPoint("TOPLEFT", 2, -2 - (i - 1) * spec.rowHeight); row:SetSize(width - 14, spec.rowHeight)
        row.bg = L().Solid(row, "BACKGROUND", { .14, .105, .076 }, i % 2 == 0 and .22 or .06); row.bg:SetAllPoints()
        row.sel = L().Solid(row, "ARTWORK", { .035, .16, .125 }, .85); row.sel:SetAllPoints(); row.sel:Hide()
        row.rail = L().Solid(row, "OVERLAY", { 1, .65, .13 }, 1); row.rail:SetPoint("TOPLEFT"); row.rail:SetPoint("BOTTOMLEFT"); row.rail:SetWidth(3); row.rail:Hide()
        row.hover = L().Solid(row, "ARTWORK", { .34, .27, .17 }, .2); row.hover:SetAllPoints(); row.hover:Hide()
        row:SetScript("OnEnter", function(self) self.hover:Show() end)
        row:SetScript("OnLeave", function(self) self.hover:Hide() end)
        row:SetScript("OnClick", function(self, button) if self.data and spec.click then spec.click(self.data, button, self) end end)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row.index = i
        spec.build(row)
        list.rows[i] = row
    end
    list.empty = UI.Text(list, 14, true, UI.MUTED, true); list.empty:SetPoint("CENTER", 0, 10); list.empty:SetSize(width - 60, 80)
    list.empty:SetJustifyH("CENTER")
    function list:SetData(data, emptyText)
        self.data = data or {}
        self.offset = math.max(0, math.min(math.max(0, #self.data - visible), self.offset))
        self.emptyText = emptyText
        self:Paint()
    end
    function list:Paint()
        painting = true
        local max = math.max(0, #self.data - visible)
        self.slider:SetMinMaxValues(0, max); self.slider:SetValue(self.offset); self.slider:SetShown(max > 0)
        for i, row in ipairs(self.rows) do
            local d = self.data[self.offset + i]
            row.data = d
            row:SetShown(d ~= nil)
            if d then
                local selected = spec.selected and spec.selected(d) or false
                row.sel:SetShown(selected); row.rail:SetShown(selected)
                spec.paint(row, d, self.offset + i)
            end
        end
        self.empty:SetShown(#self.data == 0)
        UI.Set(self.empty, self.emptyText or "Nothing to show.")
        painting = false
    end
    function list:ScrollTo(index)
        if index and (index <= self.offset or index > self.offset + visible) then
            self.offset = math.max(0, math.min(math.max(0, #self.data - visible), index - 1)); self:Paint()
        end
    end
    return list
end

---------------------------------------------------------------------------
-- One shared pop-up menu: entries { text, checked?, radio?, disabled?, header?, action, secondary? }
---------------------------------------------------------------------------
local menu
function UI.CloseMenu() if menu then menu:Hide() end end
function UI.Menu(anchor, title, entries, width)
    width = width or 240
    if not menu then
        menu = CreateFrame("Frame", nil, UIParent)
        menu:SetFrameStrata("FULLSCREEN_DIALOG"); menu:EnableMouse(true); menu:SetClampedToScreen(true)
        CL().PanelFace(menu, "walnut")
        menu.title = UI.Text(menu, 15, true); menu.title:SetPoint("TOPLEFT", 12, -8)
        menu.close = R.FrameLook.Close(menu, UI.CloseMenu); menu.close:SetPoint("TOPRIGHT", -6, -6); menu.close:SetSize(20, 20)
        menu.scroll = CreateFrame("ScrollFrame", nil, menu, "UIPanelScrollFrameTemplate")
        menu.content = CreateFrame("Frame", nil, menu.scroll); menu.content:SetSize(100, 1); menu.scroll:SetScrollChild(menu.content)
        CL().ScrollRail(menu.scroll)
        menu.items = {}
    end
    local scale = anchor:GetEffectiveScale() / UIParent:GetEffectiveScale()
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
            b.hover = L().Solid(b, "BACKGROUND", { .27, .22, .15 }, .55); b.hover:SetAllPoints(); b.hover:Hide()
            b.text = UI.Text(b, 13); b.text:SetPoint("LEFT", 24, 0); b.text:SetPoint("RIGHT", -4, 0)
            b.mark = b:CreateTexture(nil, "OVERLAY"); b.mark:SetSize(14, 14); b.mark:SetPoint("LEFT", 5, 0); b.mark:SetTexture(R.PATH .. [[media\loot\check-small]])
            b:SetScript("OnEnter", function(self) if self:IsEnabled() then self.hover:Show() end end)
            b:SetScript("OnLeave", function(self) self.hover:Hide() end)
            b:SetScript("OnClick", function(self) local en = self.entry; if en and en.action then en.action(); if not en.keep then UI.CloseMenu() end end end)
            menu.items[i] = b
        end
        b.entry = e
        b:ClearAllPoints(); b:SetPoint("TOPLEFT", 0, -(i - 1) * rowH); b:SetSize(width - 36, rowH - 1)
        b:SetEnabled(not e.disabled and not e.header); b:Show()
        UI.Set(b.text, e.text)
        b.text:SetTextColor(unpack(e.header and UI.GOLD or e.disabled and UI.MUTED or UI.IVORY))
        b.mark:SetShown(e.checked == true)
    end
    for i = n + 1, #menu.items do menu.items[i]:Hide() end
    menu.content:SetHeight(math.max(1, n * rowH))
    menu.scroll:SetVerticalScroll(0)
    menu:Show()
    return menu
end
-- A dropdown button that shows its current choice.
function UI.Dropdown(parent, x, y, width, getLabel, getEntries, title)
    local b = UI.Button(parent, "", x, y, width, 26, nil, "dropdown")
    L().Chevron(b, b, "RIGHT", -10, 0, true, UI.IVORY)
    b.text:ClearAllPoints(); b.text:SetPoint("LEFT", 10, 0); b.text:SetPoint("RIGHT", -24, 0); b.text:SetJustifyH("LEFT")
    b:SetScript("OnClick", function(self)
        if menu and menu:IsShown() and menu.owner == self then UI.CloseMenu(); return end
        UI.Menu(self, title, getEntries(), math.max(width, 220)); menu.owner = self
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

-- Instance artwork: the Group Finder's packaged doorway paintings; raids and unknown places use the place markers.
function UI.Art(inst, size)
    local suffix = size and (size <= 32 and "-tiny" or size <= 64 and "-small" or "") or ""
    if inst and inst.art then return UI.GF .. inst.art .. suffix end
    if inst and inst.kind == "raid" then return R.PATH .. [[media\textures\place-raid]] end
    return UI.GF .. "dungeon-entrance" .. suffix
end

-- Stars as text plus icons: "4/5" is always written beside them.
function UI.Stars(parent, size, onClick)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size * 5 + 40, size)
    f.stars = {}
    for i = 1, 5 do
        local s = CreateFrame("Button", nil, f)
        s:SetSize(size, size); s:SetPoint("LEFT", (i - 1) * size, 0)
        s.icon = s:CreateTexture(nil, "ARTWORK"); s.icon:SetAllPoints(); s.icon:SetTexture(UI.STAR); s.icon:SetTexCoord(0, .5, 0, .5)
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
