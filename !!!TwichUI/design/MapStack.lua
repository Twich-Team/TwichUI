-- Design Studio parts for the map pins (approved by the owner, 2027-01-02):
--   C.StackCount  the owner's painted stack marker with its count drawn on the front plate.
--   C.MapCard     the floating card of a pin: who is there, notes about them and what you can do. It is drawn on the
--                 data bar instruments' bronze and charcoal surface, laid out like their Quick access menu.
local R = TwichUI
local C = R.DesignComponents

local ART = R.PATH .. [[media\npcs\map-stack]]
local WIDTH, ROW, ACTION, RULE, LINE, ICON, GLYPH, PAD = 264, 36, 24, 7, 16, 24, 16, 10

-- Draws itself over `parent` (a marker button), which sets its own size: 28 units on the world map. The number sits a
-- little right of and below centre, on the front plate. Small markers take the 32 px art.
function C.StackCount(ctx, parent)
    local f = C.Frame(ctx, "Frame", parent)
    f:SetAllPoints()
    local art = f:CreateTexture(nil, "ARTWORK")
    art:SetAllPoints()
    local text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    local size, shown
    function f:SetCount(n, width)
        self.count = n
        if width ~= size then
            size = width
            art:SetTexture(ART .. (width < 24 and "-small" or ""))
            text:ClearAllPoints()
            text:SetPoint("CENTER", self, "CENTER", width * 0.02, -width * 0.09)
        end
        local label = n > 99 and "99+" or tostring(n)
        if label ~= shown or self.fontSize ~= width then
            shown, self.fontSize = label, width
            ctx:Font(text, "gameplayName", "bodyText", math.max(8, math.floor(width * (n > 99 and .34 or .45) + .5)))
            text:SetText(label)
        end
        self:Show()
    end
    f.text = text
    return f
end

-- SetCard shows, top to bottom (every part optional):
--   title, icon, detail   the heading: one pin's picture, name and what they are, over a rule
--   items    { icon, title, detail, ... } a place each, for a spot with several; choose(item) runs on a click.
--            `capacity` at a time, the wheel moves through the rest.
--   notes    lines of supporting text
--   footer   one last line under a rule
--   actions  { label, icon, run, enabled, why, tip, danger } a row each, a destructive one after a rule; the card
--            closes before run()
function C.MapCard(ctx, parent, choose, capacity)
    capacity = capacity or 8
    local f = C.Floating(ctx, parent, nil, "instrument")
    f:Hide()
    f:SetWidth(WIDTH)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    local inner = WIDTH - PAD * 2

    local function Text(owner, role, color)
        local t = C.Text(ctx, owner, role, "", color)
        t:SetWordWrap(false)
        return t
    end
    local headIcon = f:CreateTexture(nil, "ARTWORK")
    headIcon:SetSize(ICON, ICON)
    local headTitle = Text(f, "gameplayName", "titleText")
    local headDetail = Text(f, "supporting", "supportText")
    local foot = Text(f, "supporting", "supportText")
    local footer = Text(f, "supporting", "supportText")
    local rows, notes, actions, rules = {}, {}, {}, {}
    local card, items, offset = {}, {}, 0

    -- a row of the card: the instrument menu's quiet hover, a picture, a name and the menu's mark when it can be clicked
    local function Line(height, glyph, role)
        local row = C.Frame(ctx, "Button", f)
        row:SetSize(inner + 8, height)
        C.RowState(ctx, row, { variant = "dropdown" })
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(glyph, glyph)
        row.icon:SetPoint("LEFT", row, "LEFT", 4, 0)
        row.mark = Text(row, "controlLabel", "accentText")
        row.mark:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row.mark:SetText("\226\128\186")
        row.title = Text(row, role)
        return row
    end

    local function Row(i)
        local row = Line(ROW, ICON, "gameplayName")
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row.title:SetPoint("TOPLEFT", row, "TOPLEFT", ICON + 12, -3)
        row.title:SetPoint("RIGHT", row, "RIGHT", -18, 0)
        row.detail = Text(row, "supporting", "supportText")
        row.detail:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -1)
        row.detail:SetPoint("RIGHT", row, "RIGHT", -18, 0)
        row.mark:SetShown(choose ~= nil)
        row:SetScript("OnClick", function(self) if self.item and choose then choose(self.item, self) end end)
        rows[i] = row
        return row
    end

    local function Action(i)
        local b = Line(ACTION, GLYPH, "body")
        b:RegisterForClicks("LeftButtonUp")
        b.text = b.title
        b.text:SetPoint("LEFT", b, "LEFT", GLYPH + 12, 0)
        b:SetScript("OnClick", function(self)
            local a = self.action
            if not (a and a.enabled ~= false) then return end
            f:Hide()
            if a.run then a.run() end
        end)
        b:HookScript("OnEnter", function(self)
            local a = self.action
            local why = a and a.enabled == false and a.why
            if not (a and (a.tip or why)) then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(a.label, 1, 1, 1)
            if a.tip then GameTooltip:AddLine(a.tip, 0.78, 0.74, 0.66, true) end
            if why then GameTooltip:AddLine(why, 0.92, 0.55, 0.44, true) end
            GameTooltip:Show()
        end)
        b:HookScript("OnLeave", function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
        actions[i] = b
        return b
    end

    local function Paint()
        local y, ruled = PAD, 0
        local function Place(region, x, height)
            region:ClearAllPoints()
            region:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
            region:Show()
            y = y + height
        end
        local function Rule(alpha)
            ruled = ruled + 1
            local r = rules[ruled]
            if not r then
                r = C.Divider(ctx, f, "frameAccent", alpha)
                rules[ruled] = r
            end
            r:SetAlpha(alpha)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y - 3)
            r:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -y - 3)
            r:Show()
            y = y + RULE
        end

        headIcon:SetShown(card.title ~= nil)
        headTitle:SetShown(card.title ~= nil)
        headDetail:SetShown(card.title ~= nil and card.detail ~= nil)
        if card.title then
            local left = PAD + ICON + 8
            headIcon:ClearAllPoints()
            headIcon:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y - 2)
            headIcon:SetTexture(card.icon)
            headTitle:SetText(card.title)
            headTitle:SetWidth(WIDTH - left - PAD)
            headTitle:ClearAllPoints()
            headTitle:SetPoint("TOPLEFT", f, "TOPLEFT", left, -y)
            y = y + LINE + 2
            if card.detail then
                headDetail:SetText(card.detail)
                headDetail:SetWidth(WIDTH - left - PAD)
                headDetail:ClearAllPoints()
                headDetail:SetPoint("TOPLEFT", f, "TOPLEFT", left, -y)
                y = y + LINE
            end
            y = math.max(y, PAD + ICON + 2)
            if card.notes or card.actions then Rule(.62) end
        end

        local shown = math.min(#items, capacity)
        for i = 1, shown do
            local row, item = rows[i] or Row(i), items[offset + i]
            row.item = item
            row.icon:SetTexture(item.icon)
            row.title:SetText(item.title)
            row.detail:SetText(item.detail or "")
            Place(row, PAD - 4, ROW)
        end
        for i = shown + 1, #rows do rows[i]:Hide(); rows[i].item = nil end
        local more = #items > capacity
        foot:SetShown(more)
        if more then
            foot:SetText(("%d to %d of %d. Scroll for more."):format(offset + 1, offset + shown, #items))
            Place(foot, PAD, LINE)
        end

        local lines = card.notes or {}
        for i, text in ipairs(lines) do
            local t = notes[i]
            if not t then
                t = C.Text(ctx, f, "supporting", "", "supportText")
                t:SetWidth(inner)
                t:SetWordWrap(true)
                notes[i] = t
            end
            t:SetText(text)
            Place(t, PAD, math.max(LINE, math.ceil(t:GetStringHeight() or 0) + 2))
        end
        for i = #lines + 1, #notes do notes[i]:Hide() end
        footer:SetShown(card.footer ~= nil)
        if card.footer then
            Rule(.41)
            footer:SetText(card.footer)
            Place(footer, PAD, LINE)
        end

        local acts = card.actions or {}
        for i, a in ipairs(acts) do
            local b = actions[i] or Action(i)
            b.action = a
            b.text:SetText(a.label)
            b.text:SetTextColor(ctx:Color(a.enabled == false and "disabledForeground" or a.danger and "error" or "bodyText"))
            b.mark:SetShown(a.enabled ~= false)
            b.icon:SetShown(a.icon ~= nil)
            if a.icon then
                b.icon:SetTexture(a.icon)
                b.icon:SetDesaturated(a.enabled == false)
                b.icon:SetAlpha(a.enabled == false and ctx:Get("opacity.interactionDisabled") or 1)
            end
            if a.danger and i > 1 then Rule(.41) end
            Place(b, PAD - 4, ACTION)
        end
        for i = #acts + 1, #actions do actions[i]:Hide(); actions[i].action = nil end
        for i = ruled + 1, #rules do rules[i]:Hide() end
        f:SetHeight(y + PAD - 2)
    end

    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta)
        local last = math.max(0, #items - capacity)
        offset = math.max(0, math.min(last, offset - (delta > 0 and 1 or -1)))
        Paint()
    end)

    function f:SetCard(shown)
        card, items, offset = shown, shown.items or {}, 0
        Paint()
    end
    function f:Row(i) return rows[i] end
    function f:Action(i) return actions[i] end
    return f
end
