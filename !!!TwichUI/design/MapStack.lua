-- Design Studio parts for map pins that stand on the same spot (approved by the owner, 2027-01-02):
--   C.StackCount  the owner's painted stack marker with its count drawn on the front plate.
--   C.StackList   the floating list of everyone on that spot, one row each: picture, name, what they are.
local R = TwichUI
local C = R.DesignComponents

local ART = R.PATH .. [[media\npcs\map-stack]]
local WIDTH, HEAD, ROW, FOOT, ICON, PAD = 264, 32, 36, 20, 26, 10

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

-- choose(item, row) runs when a row is clicked. items: { { icon, title, detail }, ... }. At most `capacity` rows are
-- shown at a time; the mouse wheel moves through the rest.
function C.StackList(ctx, parent, choose, capacity)
    capacity = capacity or 8
    local f = C.Floating(ctx, parent)
    f:Hide()
    f:SetWidth(WIDTH)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    local head = C.Text(ctx, f, "sectionTitle", "")
    head:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -9)
    local foot = C.Text(ctx, f, "supporting", "", "supportText")
    foot:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, 7)
    local rows, items, offset = {}, {}, 0

    local function Row(i)
        local row = C.Frame(ctx, "Button", f)
        row:SetSize(WIDTH - 8, ROW)
        row:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -(HEAD + (i - 1) * ROW))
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

    local function Paint()
        local shown = math.min(#items, capacity)
        for i = 1, shown do
            local row, item = rows[i] or Row(i), items[offset + i]
            row.item = item
            row.icon:SetTexture(item.icon)
            row.title:SetText(item.title)
            row.detail:SetText(item.detail or "")
            row:Show()
        end
        for i = shown + 1, #rows do rows[i]:Hide(); rows[i].item = nil end
        local more = #items > capacity
        foot:SetText(more and ("%d to %d of %d. Scroll for more."):format(offset + 1, offset + shown, #items) or "")
        f:SetHeight(HEAD + shown * ROW + (more and FOOT or 0) + 6)
    end

    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta)
        local last = math.max(0, #items - capacity)
        offset = math.max(0, math.min(last, offset - (delta > 0 and 1 or -1)))
        Paint()
    end)

    function f:SetItems(title, list)
        items, offset = list, 0
        head:SetText(title)
        Paint()
    end
    function f:Row(i) return rows[i] end
    return f
end
