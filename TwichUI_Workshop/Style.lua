-- TwichUI Workshop: the window's presentation helpers (W.UI)
-- Presentation adapters for the shared design components. The Workshop retains its pooled row and view contracts, and can run against
-- the stand-in look in isolated tests. This file does not read or write saved data; the views register in UI.pages and Window.lua calls them.
--
--   UI.Text(parent, size, color, role)      a native font string in the crafted fonts (role "serif" / "strong"; see CraftLook.Font)
--   UI.Panel(frame, kind)                   a card ("card"), editor ("editor"), well ("canvas") or dark ("espresso") surface
--   UI.Button(parent, label, w, kind, onClick, h)   a painted button: kind "secondary", "primary" (the gold confirmation) or "danger"
--   UI.Switch(parent, label, onClick)       the switch with its label on the left (b:SetOn(bool); b.on); the label is part of its hit area
--   UI.Segment(parent, label, w, onClick)   a tab / filter segment (b:SetOn(bool), b.on)
--   UI.Search(parent, w, h, placeholder)    a search field (box.hint)
--   UI.List(parent, rowH, make, minH)       a pooled scrolling list: only the rows that can show exist; :SetData(rows, emptyText)
--   UI.ItemIcon(parent, size)               an item picture in a thin bronze frame (.tex)
--   UI.Art(texture, id, size)               feature artwork (Icons id, "npc:<name>", or "auction:<subcategory>")
--   UI.Rule(parent)                         a quiet divider line
--   UI.Hover(row)                           a row's painted hover and selection (row:SetSelected(bool), row:SetHot(bool), row:Follow(child),
--                                           row:SyncHover()); the row owns OnEnter / OnLeave, tooltips go in row.TipEnter / row.TipLeave
--   UI.WrapHover(frame, on, off)            a hover for a non-row (a card) that wraps its scripts: call after its tooltip is set
--   UI.PassClicks(btn, row)                 a picture's unmodified click chooses the row it sits on
--   UI.Chip(parent, w, h)                   a shared status chip (chip:Set(text, status, tone)) with an optional status picture
--   UI.Chevron(parent)                      a "›" in the heading font
--   UI.Triangle(parent, w)                  a small solid triangle (:SetDirection("up"|"down"), :SetColor(c, a)); no texture file
--   UI.SortHead(parent, text, w, onClick)   a sortable column heading: :SetSort(active, desc) draws the direction, gold when it is the sort
--   UI.ArtButton(parent, label, art, w, kind, onClick, h)   a button with painted artwork ("npc:hammer", an Icons id) or "plus" before its label
--   UI.Glyph(parent, "+"|"-", onClick, size)               a square button drawn with a plus or a minus (no font character)
--   UI.Meter(parent, w, h)                  a recessed progress bar (:SetFraction(0..1), :SetTone(color))
--   UI.AdvancedMarketChart(parent, w, h)    shared interactive history (auction/AdvancedChart.lua); :Set(series, money, context)
--   UI.PriceChart(parent, w, h)             legacy presentation helper retained for compatibility; no Workshop page uses it
--   UI.Ago(at), UI.Shorten(text, n)         "5h ago"; text cut to n characters with an ellipsis
--   UI.TipFn(frame, title, fn)              a tooltip whose text is worked out when it opens

local R = TwichUI
local W = R.Workshop
local UI = { pages = {}, order = {}, lists = {}, heads = {} }   -- lists: recipes, queue, mats, shop, opps; heads: the sortable headings
W.UI = UI

local Q, C = R.QuietForged, R.DesignComponents
local L, K, CL, F   -- Look, its palette, CraftLook, FrameLook: looked up when the window is first built
function UI.Init()
    L, K, CL, F = R.Look, R.Look.pal, R.CraftLook, R.FrameLook
    if Q then
        K = setmetatable({text=Q.Color("bodyText"), textDim=Q.Color("supportText"), stone=Q.Color("supportText"),
            bronzeLo=Q.Color("separator"), bronze=Q.Color("frameAccent"), bronzeText=Q.Color("accentText"),
            ink=Q.Color("inputBackground"), sage=Q.Color("success"), ember=Q.Color("error")}, {__index=K})
        if not R.LegacyDesign then
            CL = setmetatable({}, {__index=CL})
            function CL.ScrollRail(scroll)
                Q.Scroll(scroll,{shared=true})
                local rail=scroll.ScrollBar
                return function(length)
                    local height=scroll:GetHeight()
                    if height>0 then rail:SetMetrics(length,height,scroll:GetVerticalScroll()) end
                end
            end
        end
    end
    UI.L, UI.K, UI.CL, UI.F = L, K, CL, F
end

-- The views register here in the order the navigation shows them: { key, nav, icon, title, sub, Build(page), Render(page) }
function UI.Register(def)
    UI.pages[def.key] = def
    UI.order[#UI.order + 1] = def
end

UI.ICON_BLANK = 134400   -- the game's question-mark icon, for a recipe or item whose icon isn't known yet

---------------------------------------------------------------------------
-- Text and colour
---------------------------------------------------------------------------
function UI.Paint(fs, c, a) fs:SetTextColor(c[1], c[2], c[3], a or 1) end

-- Only verified item quality belongs here; nil is unknown, never common.
-- Reset on every fill so a recycled row cannot keep the previous item's color.
local function ItemColor(quality)
    quality = W.Int(W.Plain(quality), 0, 8)
    if quality == nil then return end
    if C_Item and C_Item.GetItemQualityColor then
        local ok, r, g, b = pcall(C_Item.GetItemQualityColor, quality)
        r, g, b = W.Plain(r), W.Plain(g), W.Plain(b)
        if ok and W.Finite(r) and W.Finite(g) and W.Finite(b)
            and r >= 0 and r <= 1 and g >= 0 and g <= 1 and b >= 0 and b <= 1 then return r, g, b end
    end
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    if c then
        local r, g, b = W.Plain(c.r), W.Plain(c.g), W.Plain(c.b)
        if W.Finite(r) and W.Finite(g) and W.Finite(b)
            and r >= 0 and r <= 1 and g >= 0 and g <= 1 and b >= 0 and b <= 1 then return r, g, b end
    end
end
-- A recipe label can also be the actual output item's name. Only color that
-- case; actions such as "Smelt Bronze" and non-item recipes remain neutral.
function UI.OutputQuality(rec)
    if not (rec and rec.outItem and W.Observe) then return nil end
    local name, _, quality = W.Observe.ItemFacts(rec.outItem)
    if name and name == rec.name then return quality end
end
function UI.ItemQuality(fs, quality)
    local r, g, b = ItemColor(quality)
    if r then fs:SetTextColor(r, g, b) else UI.Paint(fs, UI.K.text) end
end
-- For names sharing a font string with quantity or status, limit color to the name.
function UI.QualityText(text, quality)
    local r, g, b = ItemColor(quality)
    if not r then return text end
    return ("|cff%02x%02x%02x%s|r"):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5), text)
end

function UI.Text(parent, size, color, role, layer)
    local fs = L.Text(parent, "body", layer)
    CL.Font(fs, size or 14, false, role)
    UI.Paint(fs, color or K.text)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    return fs
end

function UI.Money(copper)
    if type(copper) ~= "number" then return "" end
    local neg = copper < 0
    local n = neg and -copper or copper
    local text = type(GetMoneyString) == "function" and GetMoneyString(n, true, nil, true) or (tostring(n) .. "c")
    return neg and ("-" .. text) or text
end

function UI.Plural(n, one, many) return n == 1 and one or many end

-- 23439 -> "23,439"
function UI.Num(n)
    if type(n) ~= "number" then return "" end
    local text = ("%d"):format(n)
    local k
    repeat text, k = text:gsub("^(-?%d+)(%d%d%d)", "%1,%2") until k == 0
    return text
end

---------------------------------------------------------------------------
-- Surfaces
---------------------------------------------------------------------------
function UI.Panel(frame, kind)
    if Q then return Q.Panel(frame, (kind=="canvas" or kind=="editor") and "well" or kind) end
    return CL.PanelFace(frame, kind or "card")
end

function UI.Rule(parent, alpha)
    local t = L.Solid(parent, "ARTWORK", K.bronzeLo, alpha or 0.55)
    t:SetHeight(1)
    return t
end

-- The look of a row: a faint stripe on every other row (row:SetStripe(bool), set by the list), the painted hover (a warmer face, a lit
-- bronze rim and a lit top edge, eased in and out through Look.Motion, so it is bounded and honours the reduced-motion choice), and the
-- chosen state (the selection sheet and a gold bar at the left edge): row:SetSelected(bool). Textures are made once, with the row.
-- The row OWNS its OnEnter / OnLeave (SetScript, once, here): a page that wants a tooltip sets row.TipEnter(row) / row.TipLeave(row) and
-- never replaces the scripts, so the hover cannot be lost to the order two pieces of code touched the row in. A picture or button that sits
-- on the row takes the pointer from it, so row:Follow(child) (after the child's own scripts are final) keeps the row lit while the pointer is
-- on the child. row.hovered says whether the row is lit; row:SyncHover() re-reads the pointer (a recycled row that scrolled under it).
function UI.Hover(row, corner, skin)
    if not skin and R.QuietForged then skin=R.QuietForged.Row(row,{managed=true}) end
    row:EnableMouse(true)
    local stripe, sel, hot, rim, lift, bar, fade
    if not skin then
        local c = corner or 8
        stripe = L.Solid(row, "BACKGROUND", K.text, 0.028)
        stripe:SetDrawLayer("BACKGROUND", 0)
        stripe:SetPoint("TOPLEFT", 2, 0); stripe:SetPoint("BOTTOMRIGHT", -2, 0)
        stripe:Hide()
        sel = CL.Sheet(row, "selection", { layer = "BACKGROUND", sub = 3, corner = c })
        sel:SetShown(false)
        hot = CL.Sheet(row, "selection-hot", { layer = "BACKGROUND", sub = 2, corner = c })
        hot:SetAlpha(0)
        rim = CL.Sheet(row, "hover-rim", { layer = "OVERLAY", sub = 2, corner = c })
        rim:SetAlpha(0)
        lift = L.Solid(row, "OVERLAY", K.bronzeHi, 1)   -- the lit top edge (shown by its alpha)
        lift:SetHeight(1)
        lift:SetPoint("TOPLEFT", 7, -1); lift:SetPoint("TOPRIGHT", -7, -1)
        bar = L.Solid(row, "ARTWORK", K.bronzeText, 0.95)
        bar:SetWidth(3)
        bar:SetPoint("TOPLEFT", 3, -6); bar:SetPoint("BOTTOMLEFT", 3, 6)
        bar:Hide()
        row.twichSel, row.twichHot, row.twichRim, row.twichStripe = sel, hot, rim, stripe
    end
    local M = L.Motion
    local function Apply(v)   -- v: how lit the row is, 0 to 1
        if skin then skin:SetHot(v > 0); return end
        hot:SetAlpha(v * (row.selected and 0.4 or 1))
        rim:SetAlpha(v * (row.selected and 0.6 or 1))
        lift:SetAlpha(v * 0.55)
    end
    fade = not skin and M and M.Fader(Apply, 0) or nil
    row.twichFade = fade
    row.hovered = false
    function row:SetHot(on)
        on = on and true or false
        if self.hovered == on then return end
        self.hovered = on
        if fade then fade:To(on and 1 or 0, M.TIME.hover) else Apply(on and 1 or 0) end
    end
    local function Light(v) if fade then fade:Set(v) else Apply(v) end end
    local follow
    local function Pointer(self)   -- is the pointer on the row, or on a picture or button that sits on it?
        if follow then
            for i = 1, #follow do
                local ch = follow[i]
                if ch:IsShown() and ch.IsMouseOver and ch:IsMouseOver() then return true end
            end
        end
        return false
    end
    row:SetScript("OnEnter", function(self)
        self:SetHot(true)
        if skin and skin.RecordPointer then skin:RecordPointer("enter",self) end
        if self.TipEnter then self:TipEnter() end
    end)
    row:SetScript("OnLeave", function(self)
        if self.TipLeave then self:TipLeave() end
        if not Pointer(self) then self:SetHot(false) end
        if skin and skin.RecordPointer then skin:RecordPointer("leave",self) end
    end)
    local function TipIsMine(self)
        if not (GameTooltip and GameTooltip.GetOwner) then return false end
        local owner = GameTooltip:GetOwner()
        if owner == self then return true end
        for i = 1, follow and #follow or 0 do if owner == follow[i] then return true end end
        return false
    end
    row:HookScript("OnHide", function(self)
        self.hovered = false
        Light(0)
        if TipIsMine(self) then GameTooltip:Hide() end   -- a hidden or recycled row never leaves its tooltip behind
    end)
    function row:Follow(child)
        follow = follow or {}
        follow[#follow + 1] = child
        local enter, leave = child:GetScript("OnEnter"), child:GetScript("OnLeave")
        child:SetScript("OnEnter", function(...) row:SetHot(true);if skin and skin.RecordPointer then skin:RecordPointer("enter",child) end; if enter then enter(...) end end)
        child:SetScript("OnLeave", function(...)
            if leave then leave(...) end
            if not (row.IsMouseOver and row:IsMouseOver()) and not Pointer(row) then row:SetHot(false) end
            if skin and skin.RecordPointer then skin:RecordPointer("leave",child) end
        end)
    end
    function row:SyncHover()
        local c=TwichUI.DesignComponents
        local over = skin and c and c.PointerInside(self) or (not skin and (self.IsMouseOver and self:IsMouseOver() or Pointer(self))) or false
        if over ~= self.hovered then self:SetHot(over) end
    end
    -- after the list filled this row with other data: the lit state follows the pointer, and a tooltip it shows is drawn again from the new data
    function row:RefreshHover()
        self:SyncHover()
        if self.hovered and self.TipEnter and TipIsMine(self) then self:TipEnter() end
    end
    function row:SetSelected(on)
        self.selected = on and true or false
        if skin then skin:SetSelected(self.selected)
        else sel:SetShown(self.selected); bar:SetShown(self.selected) end
        Apply(fade and fade.value or (self.hovered and 1 or 0))   -- hover and the chosen state share the row: re-weigh them
    end
    function row:SetStripe(on)
        self.striped = on and true or false
        if skin then skin:SetStripe(self.striped)
        else stripe:SetShown(on and not self.selected and true or false) end
    end
    -- Auction rows are pooled after page construction. The binder scopes itself
    -- to the Auction House root, leaving other Workshop rows untouched.
    local auction=W.AuctionUI
    if auction and auction.BindSound then auction.BindSound(row) end
end

function UI.ItemIcon(parent, size)
    if Q then
        local frame, _, art=C.Icon(Q.Context(parent),parent,size,nil)
        frame.tex=art; art:Show(); return frame
    end
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(size, size)
    local back = L.Solid(holder, "BACKGROUND", K.ink, 1)
    back:SetAllPoints()
    holder.tex = holder:CreateTexture(nil, "ARTWORK")
    holder.tex:SetPoint("TOPLEFT", 1, -1)
    holder.tex:SetPoint("BOTTOMRIGHT", -1, 1)
    holder.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    -- a thin aged-bronze frame, lit along the top
    local function Edge(p1, p2, w, h, c, a)
        local e = L.Solid(holder, "OVERLAY", c, a)
        e:SetPoint(p1); e:SetPoint(p2)
        if w then e:SetWidth(w) else e:SetHeight(h) end
    end
    Edge("TOPLEFT", "TOPRIGHT", nil, 1, K.bronzeHi, 0.85)
    Edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 1, K.bronzeLo, 0.95)
    Edge("TOPLEFT", "BOTTOMLEFT", 1, nil, K.bronze, 0.9)
    Edge("TOPRIGHT", "BOTTOMRIGHT", 1, nil, K.bronze, 0.9)
    return holder
end

-- Feature artwork: an Icons id, vendor/trainer painting ("npc:coins"), or AH subcategory ("auction:cloth-head").
function UI.Art(texture, id, size)
    local category = id:match("^auction:(.+)$")
    if category then
        texture:SetTexture(R.PATH .. [[media\auction\categories\]] .. category .. ((size or 64) <= 26 and "-small" or ""))
        texture:SetTexCoord(0, 1, 0, 1)
        return
    end
    local npc = id:match("^npc:(.+)$")
    if npc then
        texture:SetTexture(R.PATH .. [[media\npcs\]] .. npc .. ((size or 64) <= 26 and "-small" or ""))
        texture:SetTexCoord(0, 1, 0, 1)
        return
    end
    if R.Icons then R.Icons.Apply(texture, id, size) else texture:SetTexture(R.ICON) end
end

-- A status picture (the shared guide status icons): "done", "failed" or "current"
function UI.Status(texture, which, size)
    texture:SetTexture(R.PATH .. [[media\guides\status-]] .. which .. ((size or 16) <= 26 and "-small" or ""))
end

function UI.Chevron(parent, size)
    local t = UI.Text(parent, size or 20, K.bronzeText, "serif")
    t:SetText("\226\128\186")   -- "›"
    return t
end

---------------------------------------------------------------------------
-- Controls
---------------------------------------------------------------------------
local KIND = { secondary = nil, primary = "confirmation", danger = "danger" }

function UI.Button(parent, label, w, kind, onClick, h)
    local b = F.Button(parent, label, w, kind == "danger" and "danger" or (kind == "primary" and "primary" or "secondary"), onClick)
    b:SetHeight(h or 28)
    CL.Control(b, KIND[kind or "secondary"])
    CL.Font(b.text, (h or 28) <= 24 and 13 or 14)
    return b
end

-- A small square button drawn with a plus or a minus (bars, not a font character, so it reads the same in every font and size)
local function Bars(b, kind, size)
    local len, thick = math.max(8, math.floor(size * 0.46)), 2
    local parts = {}
    local function Bar(w, h)
        local t = L.Solid(b, "OVERLAY", K.text, 1)
        t:SetSize(w, h)
        t:SetPoint("CENTER", 0, 0)
        parts[#parts + 1] = t
    end
    if kind == "plus" then Bar(len, thick); Bar(thick, len)
    else Bar(len, thick) end
    local function Paint(on)
        local c = on and K.text or K.stone
        for _, t in ipairs(parts) do t:SetColorTexture(c[1], c[2], c[3], on and 1 or 0.55) end
    end
    local orig = b.SetEnabled
    b.SetEnabled = function(self, on) orig(self, on); Paint(on ~= false) end
    Paint(true)
    b.bars = parts
end

function UI.Glyph(parent, glyph, onClick, size)
    local b = UI.Button(parent, "", size or 24, "secondary", onClick, size or 24)
    Bars(b, glyph == "+" and "plus" or glyph == "-" and "minus" or glyph, size or 24)
    return b
end

-- A button with artwork before its label: art is an Icons id, "npc:<name>" (the painted vendor art) or "plus" (drawn with two bars)
function UI.ArtButton(parent, label, art, w, kind, onClick, h)
    local b = UI.Button(parent, label, w, kind, onClick, h)
    local hh = h or 28
    local size = math.min(24, hh - 6)
    local holder = CreateFrame("Frame", nil, b)
    holder:SetSize(size, size)
    holder:SetPoint("LEFT", 12, 0)
    holder:EnableMouse(false)
    if art == "plus" then
        local len = math.floor(size * 0.55)
        local a = L.Solid(holder, "OVERLAY", K.text, 1); a:SetSize(len, 2); a:SetPoint("CENTER")
        local v = L.Solid(holder, "OVERLAY", K.text, 1); v:SetSize(2, len); v:SetPoint("CENTER")
        b.artParts = { a, v }
    else
        local t = holder:CreateTexture(nil, "OVERLAY")
        t:SetAllPoints()
        UI.Art(t, art, size)
        b.art = t
    end
    b.artHolder = holder
    b.text:ClearAllPoints()
    b.text:SetPoint("LEFT", holder, "RIGHT", 8, 0)   -- one horizontal anchor: the control's own painting sets the text's width
    b.text:SetJustifyH("LEFT")
    local orig = b.SetEnabled
    b.SetEnabled = function(self, on)
        orig(self, on)
        holder:SetAlpha(on == false and 0.45 or 1)
    end
    return b
end

function UI.Segment(parent, label, w, onClick)
    local b = Q and C.Tab and C.Tab(Q.Context(parent),parent,label,w,onClick,26) or CL.Segment(parent, label, w, onClick)
    b:SetHeight(26)
    CL.Font(b.text, 13)
    function b:SetOn(on) self.on = on and true or false; self:SetSelected(self.on) end
    return b
end

-- A switch with its label on its left; the label is inside the hit area. The caller keeps the state (b:SetOn). Clicking calls onClick(b).
function UI.Switch(parent, label, onClick)
    local b
    b = CL.Pill(parent, function() if onClick then onClick(b) end end)
    b.label = UI.Text(parent, 14, K.textDim)
    b.label:SetPoint("RIGHT", b, "LEFT", -8, 0)
    b.label:SetText(label)
    local lw = math.ceil((b.label:GetStringWidth() or 0) + 10)
    if b.SetHitRectInsets then b:SetHitRectInsets(-lw, 0, -3, -3) end
    b:HookScript("OnShow", function() b.label:Show() end)
    b:HookScript("OnHide", function() b.label:Hide() end)
    function b:SetOn(on)
        self.on = on and true or false
        self:SetChecked(self.on)
        UI.Paint(self.label, self.on and K.text or K.textDim)
    end
    b:SetOn(false)
    return b
end

function UI.Search(parent, w, h, placeholder)
    local box = L.EditBox(parent, w, h or 28)
    CL.Dress(box, "field")
    box.hint = CL.SearchDecoration(box, placeholder)
    return box
end

---------------------------------------------------------------------------
-- A scrolling list that makes only the rows it can show. The caller places list.box. minH is the height assumed until the game has
-- laid the list out (and in the tests, which have no layout); afterwards the real height decides how many rows exist.
---------------------------------------------------------------------------
function UI.HeaderBand(parent,top,height)
    if Q then return C.HeaderSurface(Q.Context(parent),parent,top,height,4) end
end

function UI.List(parent, rowH, make, minH, surface, slim, style)
    local UI = style or UI
    local box = CreateFrame("Frame", nil, parent)
    if surface ~= false then UI.Panel(box, surface or "canvas") end
    local sf = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", 4, -4)
    sf:SetPoint("BOTTOMRIGHT", -16, 4)
    local bar = sf.ScrollBar
    if type(bar) == "table" and bar.ClearAllPoints then
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT", sf, "TOPRIGHT", 3, -16)
        bar:SetPoint("BOTTOMLEFT", sf, "BOTTOMRIGHT", 3, 16)
    end
    local fit = UI.CL.ScrollRail(sf, nil, nil, slim and "slim" or nil)
    local content = CreateFrame("Frame", nil, sf)
    content:SetSize(math.max(1, (sf:GetWidth() or 0)), 1)
    sf:SetScrollChild(content)
    if sf.SetClipsChildren then sf:SetClipsChildren(true) end
    local list = { box = box, scroll = sf, content = content, rows = {}, data = {}, rowH = rowH, fit = fit, minH = minH or rowH * 4 }
    list.empty = UI.Text(box, 14, K.textDim)
    list.empty:SetPoint("TOPLEFT", 14, -14)
    list.empty:SetPoint("RIGHT", box, "RIGHT", -14, 0)
    list.empty:SetWordWrap(true)
    list.empty:SetJustifyV("TOP")
    local function Height()
        local h = sf:GetHeight() or 0
        return h > rowH and h or list.minH
    end
    function list:Layout()
        local perf=R.Perf and R.Perf.on and R.Perf.Start("workshop.listLayout")
        local data, rows = self.data, self.rows
        local total=math.max(#data*rowH,1)
        if math.abs(content:GetHeight()-total)>.01 then content:SetHeight(total) end
        local w=sf:GetWidth() or 0
        if w>1 and math.abs(content:GetWidth()-w)>.01 then content:SetWidth(w) end
        local scrolled=sf:GetVerticalScroll() or 0
        local height=Height()
        local first=math.floor(scrolled/rowH)
        local count=math.ceil(height/rowH)+1
        for i = 1, count do
            local idx = first + i
            local row = rows[i]
            if idx <= #data then
                if not row then
                    row = make(content)
                    row:SetHeight(rowH)
                    rows[i] = row
                end
                if row.twichListIndex~=idx then
                    row.twichListIndex=idx
                    row:ClearAllPoints()
                    row:SetPoint("TOPLEFT",content,"TOPLEFT",0,-(idx-1)*rowH)
                    row:SetPoint("TOPRIGHT",content,"TOPRIGHT",0,-(idx-1)*rowH)
                end
                local rowTop=(idx-1)*rowH-scrolled
                local complete=not self.completeRows or (rowTop>=-.01 and rowTop+rowH<=height+.01)
                row:SetShown(complete)
                if (style or Q) and row.data~=data[idx] and row.quietForgedRow then row.quietForgedRow:Reset();row.hovered,row.selected=false,false end
                row.fill(row, data[idx], idx)
                if row.SetStripe then row:SetStripe(idx % 2 == 0) end
                if row.RefreshHover then row:RefreshHover() end
            elseif row then
                row:Hide()
            end
        end
        for i = count + 1, #rows do rows[i]:Hide() end
        if self.fit then self.fit(#data * rowH) end
        if perf then R.Perf.Stop(perf) end
    end
    local function Viewport()
        list:Layout()
        if list.onViewport then list.onViewport()end
    end
    sf:HookScript("OnVerticalScroll", Viewport)
    sf:HookScript("OnSizeChanged", Viewport)
    function list:SetData(d, emptyText)
        self.data = d
        self.empty:SetText(emptyText or "")
        self.empty:SetShown(#d == 0 and emptyText ~= nil)
        local most = math.max(0, #d * rowH - Height())
        if (sf:GetVerticalScroll() or 0) > most then sf:SetVerticalScroll(most) end
        self:Layout()
    end
    function list:ScrollTop() sf:SetVerticalScroll(0) end
    function list:RowCount() local n = 0 for _, r in ipairs(self.rows) do if r:IsShown() then n = n + 1 end end return n end
    return list
end

-- A column heading over a list (meta text, right-aligned by default)
function UI.Head(parent, text, w, justify)
    local h = UI.Text(parent, Q and 14 or 12, K.stone)
    h:SetWidth(w)
    h:SetJustifyH(justify or "RIGHT")
    h:SetText(text)
    if Q then
        for size=14,11,-1 do
            Q.Font(h,"tableHeader",size)
            if C.TextWidth(h)<=w then break end
        end
        UI.Paint(h,K.stone)
    end
    return h
end

-- An item's tooltip on a button-like frame (Shift-click puts its link in the open chat box, like other item pictures). On a row that owns its
-- hover (UI.Hover) it is the row's tooltip (TipEnter / TipLeave), so the row's lit state is never replaced.
function UI.ItemTip(btn, getItem)
    local function Enter(self)
        local item = getItem()
        if GameTooltip and item then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if not pcall(GameTooltip.SetItemByID, GameTooltip, item) then GameTooltip:Hide()
            elseif UI.Advisor then GameTooltip:AddLine("Right-click: Item Advisor",0.65,0.58,0.45) end
        end
    end
    local function Leave() if GameTooltip then GameTooltip:Hide() end end
    if btn.SetHot then
        btn.TipEnter, btn.TipLeave = Enter, Leave
    else
        btn:SetScript("OnEnter", Enter)
        btn:SetScript("OnLeave", Leave)
    end
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:SetScript("OnClick", function(self, button, ...)
        local item = getItem()
        if item and button=="RightButton" and UI.Advisor then UI.Advisor.Open(item); return end
        if not (item and IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink) then
            if self.twichRowClick then self.twichRowClick(self, ...) end   -- an unmodified click chooses the row it sits on
            return
        end
        local ok, _, link = pcall(C_Item.GetItemInfo, item)
        if ok and type(link) == "string" then pcall(ChatEdit_InsertLink, link) end
    end)
end

-- Shift-click on an item: its link in the open chat box (nothing else; an unmodified click is the caller's)
function UI.LinkItem(item)
    if not (item and IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink) then return false end
    local ok, _, link = pcall(C_Item.GetItemInfo, item)
    if ok and type(link) == "string" then pcall(ChatEdit_InsertLink, link) return true end
    return false
end

-- An item's own tooltip with Workshop's lines under it: extra = { { left, right }, { sentence }, ... }. Without an item (or one the game can't
-- show yet) the title and the lines alone. One tooltip, drawn once per hover: nothing is added to it later.
function UI.ItemTipLines(owner, item, extra, title)
    if not GameTooltip then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local shown = item ~= nil and pcall(GameTooltip.SetItemByID, GameTooltip, item)
    if not shown then
        if GameTooltip.ClearLines then GameTooltip:ClearLines() end
        if title then GameTooltip:AddLine(title, 1, 0.82, 0) end
    end
    if extra and #extra > 0 then
        if shown then
            GameTooltip:AddLine(" ")
            if title then GameTooltip:AddLine(title, 1, 0.82, 0) end
        end
        for _, x in ipairs(extra) do
            if x[2] then GameTooltip:AddDoubleLine(x[1], x[2], 0.8, 0.8, 0.8, 1, 1, 1)
            else GameTooltip:AddLine(x[1], 0.8, 0.8, 0.8, true) end
        end
    end
    GameTooltip:Show()
end

-- Lets a click that a picture would otherwise swallow choose its row: the picture runs the row's own OnClick (the modified-click item link
-- still goes to chat).
function UI.PassClicks(btn, row)
    btn.twichRowClick = function(_, ...)
        local click = row:GetScript("OnClick")
        if click then click(row, ...) end
    end
end

-- Hover for a frame that is not a row (a card): wraps the frame's CURRENT scripts, so call it after the frame's tooltip is set. on(frame) /
-- off(frame) are the painting.
function UI.WrapHover(frame, on, off)
    local enter, leave = frame:GetScript("OnEnter"), frame:GetScript("OnLeave")
    frame:SetScript("OnEnter", function(...) on(frame); if enter then enter(...) end end)
    frame:SetScript("OnLeave", function(...) if leave then leave(...) end; off(frame) end)
    frame:HookScript("OnHide", function() off(frame) end)
end

function UI.Tip(frame, title, body) R.Interact.Tip(frame, title, body) end
function UI.TipFn(frame, title, fn) R.Interact.Tip(frame, title, fn) end

---------------------------------------------------------------------------
-- Small drawn things: a triangle, sortable headings, a meter, the price chart. Every texture is made once, with its owner.
---------------------------------------------------------------------------
-- A solid triangle w units wide (odd), one texture per row; :SetDirection("up"|"down") only moves them
function UI.Triangle(parent, w, color)
    w = (w or 9) % 2 == 1 and (w or 9) or (w or 9) + 1
    local n = (w + 1) / 2
    local t = CreateFrame("Frame", nil, parent)
    t:SetSize(w, n)
    t:EnableMouse(false)
    t.rows = {}
    for i = 1, n do t.rows[i] = L.Solid(t, "OVERLAY", color or K.bronzeText, 1) end
    function t:SetDirection(dir)
        self.dir = dir
        for i, r in ipairs(self.rows) do
            local width = dir == "up" and (1 + 2 * (i - 1)) or (w - 2 * (i - 1))
            r:ClearAllPoints()
            r:SetPoint("TOP", self, "TOP", 0, -(i - 1))
            r:SetSize(width, 1)
        end
    end
    function t:SetColor(c, a)
        for _, r in ipairs(self.rows) do r:SetColorTexture(c[1], c[2], c[3], a or 1) end
    end
    t:SetDirection("down")
    return t
end

-- A column heading that sorts. Not the sort: a quiet pair of small triangles says "this can be sorted"; the sort shows one gold triangle,
-- pointing down for highest first and up for lowest first, so the state is a shape as well as a colour. h.text is the label.
function UI.SortHead(parent, text, w, onClick)
    if Q then
        local ctx=Q.Context(parent)
        local h=CreateFrame("Button",nil,parent); h:SetSize(w,30)
        h.text=UI.Head(h,text,w-16,"RIGHT")
        h.text:SetPoint("TOPRIGHT",-16,0); h.text:SetHeight(16)
        h.sub=UI.Text(h,11,K.stone);h.sub:SetPoint("TOPLEFT",0,-17);h.sub:SetPoint("TOPRIGHT",0,-17);h.sub:SetJustifyH("RIGHT")
        local indicator=C.SortIndicator(ctx,h,h.text,true)
        C.HeaderFeedback(ctx,h)
        h.label,h.indicator=text,indicator
        function h:SetLabel(label,sub)
            self.label=label; self.text:SetText(label); self.sub:SetText(sub or "")
            for size=14,11,-1 do
                Q.Font(self.text,"tableHeader",size)
                if C.TextWidth(self.text)<=w-16 then break end
            end
            UI.Paint(self.text,self.active and K.bronzeText or K.stone)
        end
        function h:SetSort(active,desc)
            self.active,self.desc=active==true,desc==true
            indicator:SetState(self.active,not self.desc)
            UI.Paint(self.text,self.active and K.bronzeText or K.stone)
        end
        h:SetScript("OnClick",function(self) if onClick then onClick(self) end end)
        h:SetSort(false,true)
        return h
    end
    local h = CreateFrame("Button", nil, parent)
    h:SetSize(w, 30)
    h.text = UI.Text(h, 12, K.stone)
    h.text:SetPoint("TOPLEFT", 0, 0)
    h.text:SetPoint("TOPRIGHT", 0, 0)
    h.text:SetHeight(16)
    h.text:SetJustifyH("RIGHT")
    h.text:SetText(text)
    -- an optional second line under the label (a qualification that must stay with the figure: "before fees")
    h.sub = UI.Text(h, 11, K.stone)
    h.sub:SetPoint("TOPLEFT", h.text, "BOTTOMLEFT", 0, -1)
    h.sub:SetPoint("TOPRIGHT", h.text, "BOTTOMRIGHT", 0, -1)
    h.sub:SetJustifyH("RIGHT")
    h.tri = UI.Triangle(h, 7, K.bronzeText)
    h.hintUp = UI.Triangle(h, 5, K.stone)
    h.hintDown = UI.Triangle(h, 5, K.stone)
    h.hintUp:SetDirection("up"); h.hintDown:SetDirection("down")
    h.hintUp:SetColor(K.stone, 0.5); h.hintDown:SetColor(K.stone, 0.5)
    h.label = text
    function h:SetLabel(t, sub) self.label = t; self.text:SetText(t); self.sub:SetText(sub or "") end
    -- active: this heading is the sort; desc: highest first
    function h:SetSort(active, desc)
        self.active, self.desc = active and true or false, desc and true or false
        local width = math.ceil((self.text:GetStringWidth() or 0))
        local at = -(width + 8)
        self.tri:ClearAllPoints(); self.hintUp:ClearAllPoints(); self.hintDown:ClearAllPoints()
        if self.active then
            self.tri:SetDirection(self.desc and "down" or "up")
            self.tri:SetPoint("TOPRIGHT", self, "TOPRIGHT", at, -6)
            self.tri:Show(); self.hintUp:Hide(); self.hintDown:Hide()
            UI.Paint(self.text, K.bronzeText)
        else
            self.hintUp:SetPoint("TOPRIGHT", self, "TOPRIGHT", at, -3)
            self.hintDown:SetPoint("TOPRIGHT", self, "TOPRIGHT", at, -9)
            self.tri:Hide(); self.hintUp:Show(); self.hintDown:Show()
            UI.Paint(self.text, K.stone)
        end
    end
    h:SetScript("OnClick", function(self) if onClick then onClick(self) end end)
    h:SetScript("OnEnter", function(self) if not self.active then UI.Paint(self.text, K.text) end end)
    h:HookScript("OnLeave", function(self) UI.Paint(self.text, self.active and K.bronzeText or K.stone) end)
    h:SetSort(false, true)
    return h
end

-- A recessed progress bar. frac 0..1. The track is a dark well with a bronze rim and a dark inner top edge, its floor a shade lighter than
-- its walls so the unfilled part reads as empty; the fill is a flat tone with a darker lower half, a lit top line and a lit end, so it reads
-- as a raised bar without relying on a gradient. Every texture is made once; :SetFraction only moves the fill's width.
function UI.Meter(parent, w, h)
    if Q then
        local meter,bar=C.Progress(Q.Context(parent),parent,w,h or 10,K.sage,0,false)
        meter.frac=0
        function meter:SetFraction(value)
            self.frac=math.max(0,math.min(1,tonumber(value) or 0)); bar:SetValue(self.frac*100)
        end
        function meter:SetTone(color) bar:SetStatusBarColor(unpack(color)) end
        return meter
    end
    local m = CreateFrame("Frame", nil, parent)
    h = h or 10
    m:SetSize(w, h)
    local track = L.Solid(m, "BACKGROUND", K.ink, 1)
    track:SetAllPoints()
    local floor = L.Solid(m, "BACKGROUND", K.bronzeLo, 0.22)   -- the empty part, a shade lighter than the walls
    floor:SetDrawLayer("BACKGROUND", 1)
    floor:SetPoint("TOPLEFT", 2, -3); floor:SetPoint("BOTTOMRIGHT", -2, 2)
    local function Edge(p1, p2, wd, ht, c, a)
        local e = L.Solid(m, "BORDER", c, a)
        e:SetPoint(p1); e:SetPoint(p2)
        if wd then e:SetWidth(wd) else e:SetHeight(ht) end
    end
    Edge("TOPLEFT", "TOPRIGHT", nil, 1, K.bronze, 0.6)          -- the rim
    Edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 1, K.bronzeHi, 0.5)   -- the lit lower lip of the recess
    Edge("TOPLEFT", "BOTTOMLEFT", 1, nil, K.bronze, 0.6)
    Edge("TOPRIGHT", "BOTTOMRIGHT", 1, nil, K.bronze, 0.6)
    local inner = L.Solid(m, "BORDER", K.ink, 0.9)   -- the shadow just under the top rim
    inner:SetPoint("TOPLEFT", 1, -1); inner:SetPoint("TOPRIGHT", -1, -1); inner:SetHeight(1)
    m.fill = L.Solid(m, "ARTWORK", K.sage, 1)
    m.fill:SetPoint("TOPLEFT", 2, -2); m.fill:SetPoint("BOTTOMLEFT", 2, 2)
    m.shade = L.Solid(m, "OVERLAY", { 0, 0, 0 }, 0.26)
    m.shade:SetDrawLayer("OVERLAY", 1)
    m.shade:SetPoint("BOTTOMLEFT", m.fill, "BOTTOMLEFT", 0, 0); m.shade:SetPoint("BOTTOMRIGHT", m.fill, "BOTTOMRIGHT", 0, 0)
    m.shade:SetHeight(math.max(1, math.floor((h - 4) * 0.45)))
    m.shine = L.Solid(m, "OVERLAY", { 1, 1, 1 }, 0.30)
    m.shine:SetDrawLayer("OVERLAY", 2)
    m.shine:SetPoint("TOPLEFT", m.fill, "TOPLEFT", 0, 0); m.shine:SetPoint("TOPRIGHT", m.fill, "TOPRIGHT", 0, 0); m.shine:SetHeight(1)
    m.cap = L.Solid(m, "OVERLAY", { 1, 1, 1 }, 0.38)
    m.cap:SetDrawLayer("OVERLAY", 2)
    m.cap:SetPoint("TOPRIGHT", m.fill, "TOPRIGHT", 0, 0); m.cap:SetPoint("BOTTOMRIGHT", m.fill, "BOTTOMRIGHT", 0, 0); m.cap:SetWidth(1)
    m.parts = { m.fill, m.shade, m.shine, m.cap }
    m.frac = 0
    function m:SetFraction(f)
        f = math.max(0, math.min(1, tonumber(f) or 0))
        self.frac = f
        local room = math.max(1, (self:GetWidth() or w) - 4)
        local px = math.floor(room * f + 0.5)
        if f > 0 and px < 3 then px = 3 end   -- a start is always visible
        self.px = px
        for _, t in ipairs(self.parts) do t:SetShown(px > 0) end
        if px > 0 then self.fill:SetWidth(px) end
    end
    function m:SetTone(c) self.fill:SetColorTexture(c[1], c[2], c[3], 1) end
    m:HookScript("OnSizeChanged", function(self) self:SetFraction(self.frac) end)
    m:SetFraction(0)
    return m
end

-- A status chip with an optional status picture. status is "done" | "current" | "failed" | nil; tone is a palette colour for the text.
-- The caller supplies its domain tooltip and click behavior, if any.
function UI.Chip(parent, w, h, style)
    local UI = style or UI
    local chip = Q and C.Chip(Q.Context(parent),parent,w,"",{kind="info"}) or CreateFrame("Frame",nil,parent)
    h = h or 24
    chip:SetSize(w,h);chip:EnableMouse(true)
    if Q then chip.button:EnableMouse(false) else chip.sheet=style and style.ChipSkin(chip,h) or CL.Sheet(chip,"chip",{layer="ARTWORK",sub=4,corner=12}) end
    chip.icon = chip:CreateTexture(nil, "OVERLAY")
    chip.icon:SetSize(14, 14)
    chip.icon:SetPoint("LEFT", 10, 0)
    if Q then chip.text:ClearAllPoints() else chip.text=UI.Text(chip,13,K.text) end
    chip.text:SetPoint("LEFT", chip.icon, "RIGHT", 6, 0)
    chip.text:SetPoint("RIGHT", -12, 0)
    function chip:Set(text, status, tone)
        self.text:SetText(text or "")
        UI.Paint(self.text, tone or K.text)
        if status then
            UI.Status(self.icon, status, 14)
            self.icon:Show()
            self.text:ClearAllPoints()
            self.text:SetPoint("LEFT", self.icon, "RIGHT", 6, 0)
            self.text:SetPoint("RIGHT", -12, 0)
        else
            self.icon:Hide()
            self.text:ClearAllPoints()
            self.text:SetPoint("LEFT", 12, 0)
            self.text:SetPoint("RIGHT", -12, 0)
        end
        self.status = status
        local want = (Q and C.TextWidth(self.text) or math.ceil((self.text:GetStringWidth() or 0))) + (status and 30 or 12) + 12
        self:SetWidth(math.max(90, math.min(self.maxW or want, want)))
    end
    return chip
end

function UI.Ago(at)
    local age = W.Prices.Age(at)
    if not age then return "" end
    if age < 60 then return "just now" end
    if age < 3600 then return ("%dm ago"):format(math.floor(age / 60)) end
    if age < 86400 then return ("%dh ago"):format(math.floor(age / 3600)) end
    return ("%dd ago"):format(math.floor(age / 86400))
end

-- Cuts text to n characters (never inside a multi-byte character) and adds an ellipsis; the whole text belongs in a tooltip
function UI.Shorten(text, n)
    if type(text) ~= "string" or #text <= n then return text end
    local cut = text:sub(1, n - 1)
    local i = #cut
    while i > 0 and cut:byte(i) >= 0x80 and cut:byte(i) < 0xC0 do i = i - 1 end
    if i > 0 and cut:byte(i) >= 0xC0 then cut = cut:sub(1, i - 1) end
    return cut:gsub("%s+$", "") .. "\226\128\166"
end

-- The price chart: the observed days of one item as dots (a stem to the floor of the plot), placed by their real day number, so a day with
-- no scan is a gap and nothing joins two days. Draws only what Market.Series holds (the last observed days; older groups are named in the
-- caption, not drawn). chart:Set(series, money) where series is Market.Series' answer or nil. Textures are made once (MAX dots).
-- A trend needs two observed days. With none or one the chart says so in words ("More scans needed to show a price trend."), with the one
-- observed price and when it was seen, and draws no dots: a lone dot in an empty plot looks unfinished and says nothing a number does not.
-- chart.state is "empty" (no recent day), "single" (one day) or "series" (a trend): a later chart engine takes over from here.
local MAX_DOTS = 8
local function DayWords(day)
    local today = math.floor((time and time() or 0) / 86400)
    local ago = today - day
    if ago <= 0 then return "seen today" end
    if ago == 1 then return "seen yesterday" end
    return ("seen %d days ago"):format(ago)
end
function UI.PriceChart(parent, w, h, opt)
    local maxDots = opt and W.Int(opt.maxDots, 2, 60) or MAX_DOTS
    local c = CreateFrame("Frame", nil, parent)
    c.maxDots = maxDots
    c:SetSize(w, h)
    UI.Panel(c, "canvas")
    c.plot = CreateFrame("Frame", nil, c)
    c.plot:SetPoint("TOPLEFT", 10, -10)
    c.plot:SetPoint("BOTTOMRIGHT", -74, 10)
    c.guides = {}
    for i = 1, 3 do
        local g = L.Solid(c.plot, "BACKGROUND", K.bronzeLo, 0.30)
        g:SetHeight(1)
        g:SetPoint("LEFT", c.plot, "BOTTOMLEFT", 0, 0); g:SetPoint("RIGHT", c.plot, "BOTTOMRIGHT", 0, 0)
        c.guides[i] = g
    end
    c.dots, c.stems = {}, {}
    for i = 1, maxDots do
        c.stems[i] = L.Solid(c.plot, "ARTWORK", opt and opt.gold and K.bronzeLo or K.tealLo, 0.9)
        c.stems[i]:SetWidth(2)
        c.dots[i] = L.Solid(c.plot, "OVERLAY", K.bronzeText, 1)
        c.dots[i]:SetSize(7, 7)
    end
    c.hi = UI.Text(c, 11, K.textDim)
    c.hi:SetPoint("TOPRIGHT", -8, -8); c.hi:SetWidth(62); c.hi:SetJustifyH("RIGHT")
    c.lo = UI.Text(c, 11, K.textDim)
    c.lo:SetPoint("BOTTOMRIGHT", -8, 8); c.lo:SetWidth(62); c.lo:SetJustifyH("RIGHT")
    -- the words shown instead of a trend: a headline and, under it, the one observed price when there is one
    c.msg = UI.Text(c, 12, K.textDim)
    c.msg:SetPoint("LEFT", 14, 0); c.msg:SetPoint("RIGHT", -14, 0)
    c.msg:SetPoint("BOTTOM", c, "CENTER", 0, 1)
    c.msg:SetWordWrap(true); c.msg:SetJustifyH("CENTER"); c.msg:SetJustifyV("BOTTOM")
    c.note = UI.Text(c, 11, K.stone)
    c.note:SetPoint("LEFT", 14, 0); c.note:SetPoint("RIGHT", -14, 0)
    c.note:SetPoint("TOP", c, "CENTER", 0, -3)
    c.note:SetJustifyH("CENTER")
    c.state = "empty"
    local function Words(self, headline, note)
        for i = 1, maxDots do self.dots[i]:Hide(); self.stems[i]:Hide() end
        for _, g in ipairs(self.guides) do g:Hide() end
        self.hi:SetText(""); self.lo:SetText("")
        self.msg:SetText(headline)
        self.note:SetText(note or "")
        self.msg:Show(); self.note:Show()
    end
    function c:Set(series, money, limit)
        local pts = series and series.points or {}
        local n = math.min(#pts, W.Int(limit, 2, maxDots) or maxDots)
        local first = #pts - n + 1
        self.shown = n
        if n == 0 then
            self.state = "empty"
            Words(self, opt and opt.window and "No observations in this window." or (series and "Only older ranges are kept, so there is no recent day to show." or "No price history for this item yet."),
                opt and opt.window and "Stored history only; missing days stay empty." or "More scans needed to show a price trend.")
            self.shown = 0
            return
        end
        if n == 1 then
            self.state = "single"
            local p = pts[first]
            Words(self, opt and opt.window and "One observation in this window." or "More scans needed to show a price trend.", ("Cheapest seen: %s \194\183 %s"):format(money(p.price), DayWords(p.day)))
            self.shown = 0   -- nothing is drawn: the one observation is in words
            self.observed = 1
            return
        end
        self.state = "series"
        self.msg:Hide(); self.note:Hide()
        for i = 1, maxDots do self.dots[i]:Hide(); self.stems[i]:Hide() end
        local lo, hi, day0, day1
        for i = first, #pts do
            local p = pts[i]
            if not lo or p.price < lo then lo = p.price end
            if not hi or p.price > hi then hi = p.price end
        end
        day0, day1 = pts[first].day, pts[#pts].day
        if opt and opt.window and W.Finite(series.from) and W.Finite(series.to) and series.to > series.from then
            day0, day1 = series.from, series.to
        end
        self.fromDay, self.toDay = day0, day1
        local span = math.max(1, day1 - day0)
        local pw, ph = (self.plot:GetWidth() or 0), (self.plot:GetHeight() or 0)
        if pw < 20 then pw = (w or 260) - 84 end
        if ph < 10 then ph = (h or 70) - 20 end
        local pad = (hi - lo) * 0.12
        local floorV, ceil = math.max(0, lo - pad), hi + pad
        if hi == lo then floorV, ceil = lo * 0.9, lo * 1.1 end
        for i = 0, n - 1 do
            local p = pts[first + i]
            local x = 4 + (pw - 8) * ((p.day - day0) / span)
            local y = 3 + (ph - 8) * ((p.price - floorV) / math.max(1, ceil - floorV))
            local d, st = self.dots[i + 1], self.stems[i + 1]
            d:ClearAllPoints(); d:SetPoint("CENTER", self.plot, "BOTTOMLEFT", x, y)
            st:ClearAllPoints(); st:SetPoint("BOTTOM", self.plot, "BOTTOMLEFT", x, 0); st:SetHeight(math.max(1, y - 3))
            local newest = i == n - 1
            d:SetSize(newest and 9 or 7, newest and 9 or 7)
            d:SetColorTexture((opt and opt.gold and K.bronzeText or newest and K.tealHi or K.bronzeText)[1], (opt and opt.gold and K.bronzeText or newest and K.tealHi or K.bronzeText)[2], (opt and opt.gold and K.bronzeText or newest and K.tealHi or K.bronzeText)[3], 1)
            d:Show(); st:Show()
        end
        for i, g in ipairs(self.guides) do
            g:ClearAllPoints()
            g:SetPoint("LEFT", self.plot, "BOTTOMLEFT", 0, (i) * ph / 4); g:SetPoint("RIGHT", self.plot, "BOTTOMRIGHT", 0, (i) * ph / 4)
            g:Show()
        end
        self.hi:SetText(money(hi)); self.lo:SetText(money(lo))
    end
    return c
end
