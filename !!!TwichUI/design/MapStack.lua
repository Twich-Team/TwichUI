-- Design Studio parts for the map pins (approved by the owner, 2027-01-02):
--   C.StackCount  the owner's painted stack marker with its count drawn on the front plate.
--   C.MapCard     the floating card of a pin: who is there, notes about them and what you can do.
local R = TwichUI
local C = R.DesignComponents

local ART = R.PATH .. [[media\npcs\map-stack]]
local WIDTH, ROW, ACTION, LINE, ICON, PAD = 264, 36, 26, 16, 26, 10
local GLYPH = 14                  -- an action's icon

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

-- The map pins' card, one look for hovering a pin, a spot with several places and a pin's actions. SetCard shows
--   items    { icon, title, detail, ... } a place each; choose(item) runs on a click. `capacity` at a time, the wheel
--            moves through the rest.
--   notes    lines of supporting text under them
--   actions  { label, icon, run, enabled, why, tip, danger } one button row each; the card closes before run()
function C.MapCard(ctx, parent, choose, capacity)
    capacity = capacity or 8
    local f = C.Floating(ctx, parent)
    f:Hide()
    f:SetWidth(WIDTH)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    local foot = C.Text(ctx, f, "supporting", "", "supportText")
    local rows, notes, actions = {}, {}, {}
    local items, offset, extra, acts = {}, 0, {}, {}

    local function Row(i)
        local row = C.Frame(ctx, "Button", f)
        row:SetSize(WIDTH - 8, ROW)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        C.RowState(ctx, row, { variant = "dropdown" })
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(ICON, ICON)
        row.icon:SetPoint("LEFT", row, "LEFT", 6, 0)
        row.title = C.Text(ctx, row, "gameplayName", "")
        row.title:SetPoint("TOPLEFT", row, "TOPLEFT", ICON + 14, -3)
        row.title:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row.title:SetWordWrap(false)
        row.detail = C.Text(ctx, row, "supporting", "", "supportText")
        row.detail:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -1)
        row.detail:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row.detail:SetWordWrap(false)
        row:SetScript("OnClick", function(self) if self.item and choose then choose(self.item, self) end end)
        rows[i] = row
        return row
    end

    local function Action(i)
        local b = C.Frame(ctx, "Button", f)
        b:SetSize(WIDTH - 8, ACTION)
        b:RegisterForClicks("LeftButtonUp")
        C.RowState(ctx, b, { variant = "dropdown" })
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(GLYPH, GLYPH)
        b.icon:SetPoint("LEFT", b, "LEFT", 8, 0)
        b.text = C.Text(ctx, b, "body", "")
        b.text:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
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
        local shown = math.min(#items, capacity)
        local y = 4
        for i = 1, shown do
            local row, item = rows[i] or Row(i), items[offset + i]
            row.item = item
            row.icon:SetTexture(item.icon)
            row.title:SetText(item.title)
            row.detail:SetText(item.detail or "")
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -y)
            row:Show()
            y = y + ROW
        end
        for i = shown + 1, #rows do rows[i]:Hide(); rows[i].item = nil end
        local more = #items > capacity
        foot:SetShown(more)
        if more then
            foot:SetText(("%d to %d of %d. Scroll for more."):format(offset + 1, offset + shown, #items))
            foot:ClearAllPoints()
            foot:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y - 2)
            y = y + LINE
        end
        for i, text in ipairs(extra) do
            local t = notes[i]
            if not t then
                t = C.Text(ctx, f, "supporting", "", "supportText")
                t:SetWidth(WIDTH - PAD * 2)
                t:SetWordWrap(true)
                notes[i] = t
            end
            t:SetText(text)
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y - 2)
            t:Show()
            y = y + math.max(LINE, math.ceil(t:GetStringHeight() or 0) + 2)
        end
        for i = #extra + 1, #notes do notes[i]:Hide() end
        if #acts > 0 then y = y + 4 end
        for i, a in ipairs(acts) do
            local b = actions[i] or Action(i)
            b.action = a
            b.text:SetText(a.label)
            b.icon:SetShown(a.icon ~= nil)
            if a.icon then
                b.icon:SetTexture(a.icon)
                b.icon:SetDesaturated(a.enabled == false)
                b.icon:SetAlpha(a.enabled == false and ctx:Get("opacity.interactionDisabled") or 1)
            end
            b.text:SetTextColor(ctx:Color(a.enabled == false and "disabledForeground" or a.danger and "error" or "bodyText"))
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -y)
            b:Show()
            y = y + ACTION
        end
        for i = #acts + 1, #actions do actions[i]:Hide(); actions[i].action = nil end
        f:SetHeight(y + 5)
    end

    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta)
        local last = math.max(0, #items - capacity)
        offset = math.max(0, math.min(last, offset - (delta > 0 and 1 or -1)))
        Paint()
    end)

    function f:SetCard(card)
        items, extra, acts, offset = card.items or {}, card.notes or {}, card.actions or {}, 0
        Paint()
    end
    function f:Row(i) return rows[i] end
    function f:Action(i) return actions[i] end
    return f
end
