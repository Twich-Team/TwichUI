-- The Settings Center's navigation rows and the release indicator, shared by the sidebar and cards.
-- Nothing here animates or polls: a window repaints them when the player moves.
local R = TwichUI
local S, C, D = R.SettingsCenter, R.DesignComponents, R.DesignTheme

---------------------------------------------------------------------------
-- Release indicator: a gold glint for new, a slate circular arrow for updated. Passive, never a button:
-- it takes the pointer for its tooltip only, so a click falls through to what it sits on.
---------------------------------------------------------------------------
function S.ReleaseMark(ctx, parent, size)
    local mark = CreateFrame("Frame", nil, parent); mark:SetSize(size, size)
    mark:SetFrameLevel(parent:GetFrameLevel() + 3)
    if mark.SetMouseClickEnabled then
        mark:SetMouseClickEnabled(false); mark:SetMouseMotionEnabled(true)
    end
    local art = mark:CreateTexture(nil, "OVERLAY"); art:SetAllPoints()
    local kind, summary
    C.Tooltip(ctx, mark, { width = 240, title = function() return kind or "" end, text = function() return summary or "" end })
    -- nextKind: "New", "Updated" or nil (nothing unseen)
    function mark:Set(nextKind, nextSummary)
        kind, summary = nextKind, nextSummary
        if not kind then self:Hide(); return end
        local ppu = D.PixelsPerUnit and D.PixelsPerUnit(self) or 1
        local pixels = size * ppu > 40 and 64 or size * ppu > 20 and 32 or 16
        art:SetTexture(D.Root .. "Indicators\\" .. (kind == "New" and "new_" or "updated_") .. pixels .. ".tga")
        self:Show()
    end
    mark:Hide()
    return mark
end

---------------------------------------------------------------------------
-- A navigation row. kind: "category" (illustration, chevron when it has pages) or "feature".
---------------------------------------------------------------------------
local ROW = { category = 34, feature = 28 }
S.NAV_HEIGHT = ROW

function S.NavRow(ctx, parent, kind, label, icon, click)
    local b = C.Frame(ctx, "Button", parent)
    b:SetHeight(ROW[kind])
    local category = kind == "category"
    local hover = C.Fill(ctx, b, "hoverBackground", .5); hover:Hide()
    local wash = C.Fill(ctx, b, "selectionBackground", .9, "BORDER"); wash:Hide()
    local accent = C.Fill(ctx, b, "accentText", 1, "ARTWORK")
    accent:ClearAllPoints(); accent:SetPoint("TOPLEFT", 0, -3); accent:SetPoint("BOTTOMLEFT", 0, 3); accent:SetWidth(3); accent:Hide()
    local art
    if icon then
        art = b:CreateTexture(nil, "ARTWORK"); art:SetSize(24, 24); art:SetPoint("LEFT", 5, 0); art:SetTexture(icon)
    end
    local text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetJustifyH("LEFT"); text:SetJustifyV("MIDDLE"); text:SetWordWrap(false)
    local left, edge = category and 33 or 10, category and -19 or -4
    text:SetPoint("LEFT", left, 0); text:SetPoint("RIGHT", edge, 0)
    text:SetHeight(22)
    text:SetText(label)
    local selected = false
    local function Paint()
        local role = category and "sidebarCategory" or selected and "sidebarFeatureSelected" or "sidebarFeature"
        ctx:Font(text, role, selected and "titleText" or category and "bodyText" or "supportText")
    end
    ctx:Bind(b, Paint)

    local chevron, toggle
    -- A chevron opens or closes a category's pages without leaving the page being read.
    function b:SetExpander(onToggle)
        toggle = CreateFrame("Button", nil, b); toggle:SetSize(18, ROW[kind]); toggle:SetPoint("RIGHT")
        toggle:SetFrameLevel(b:GetFrameLevel() + 2)
        chevron = C.Art(ctx, toggle, "Controls/dropdown_chevron", "OVERLAY"); chevron:SetSize(11, 8); chevron:SetPoint("CENTER")
        toggle:SetScript("OnClick", onToggle)
        toggle:SetScript("OnEnter", function() hover:Show() end)
        toggle:SetScript("OnLeave", function() hover:Hide() end)
    end
    function b:SetExpanded(on) if chevron then chevron:SetRotation(on and 0 or math.pi / 2) end end

    -- A category's mark sits on the corner of its art, so long names keep the whole row; a page's sits at the end.
    local mark = S.ReleaseMark(ctx, b, category and 12 or 14)
    if category then mark:SetPoint("TOPLEFT", 21, -2) else mark:SetPoint("RIGHT", -3, 0) end
    function b:SetBadge(badge, summary)
        mark:Set(badge, summary)
        -- the label gives up room only while there is something to mark
        text:SetPoint("RIGHT", badge and not category and edge - 16 or edge, 0)
    end
    function b:SetSelected(on)
        selected = on == true
        wash:SetShown(selected); accent:SetShown(selected)
        Paint()
    end
    function b:SetLabel(value) text:SetText(value) end
    b:SetScript("OnEnter", function() hover:Show() end)
    b:SetScript("OnLeave", function() hover:Hide() end)
    b:SetScript("OnHide", function() hover:Hide() end)
    b:SetScript("OnClick", function() if R.UIFeedback then R.UIFeedback.Play("select") end; click() end)
    Paint()
    return b
end
