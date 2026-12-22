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
local ROW = { category = 36, feature = 30 }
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
        art = b:CreateTexture(nil, "ARTWORK"); art:SetSize(26, 26); art:SetPoint("LEFT", 4, 0); art:SetTexture(icon)
    end
    local text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetJustifyH("LEFT"); text:SetJustifyV("MIDDLE"); text:SetWordWrap(false)
    -- A category always reserves a slot for its mark and one for its chevron, so names never move or crowd them.
    local left, edge = category and 36 or 10, category and -33 or -22
    text:SetPoint("LEFT", left, 0); text:SetPoint("RIGHT", edge, 0)
    text:SetHeight(22)
    text:SetText(label)
    local selected = false
    local function Paint()
        local role = category and "sidebarCategory" or selected and "sidebarFeatureSelected" or "sidebarFeature"
        ctx:Font(text, role, (selected or category) and "titleText" or "bodyText")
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

    local mark = S.ReleaseMark(ctx, b, 14)
    mark:SetPoint("RIGHT", category and -18 or -4, 0)
    function b:SetBadge(badge, summary) mark:Set(badge, summary) end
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

---------------------------------------------------------------------------
-- Feature workspaces: Category, Feature, Workspace. A workspace is a distinct task or editable surface of one
-- feature. Each item opens a real route (so search and deep links already land there); `state` picks a surface
-- inside one route. A feature with one task has no entry here and shows no selector.
---------------------------------------------------------------------------
S.Workspaces = {
    lootRolls = {
        { route = "lootRolls", label = "Rolls & Notifications", icon = "notifications" },
        { route = "lootRules", label = "Automatic Rolling", icon = "reviewChanges", count = function()
            local n = R.LootRolls and R.LootRolls.Count and R.LootRolls.Count()
            return n and (n == 1 and "1 rule" or n .. " rules")
        end },
    },
    adventureTracker = {
        { route = "adventureTracker", state = "floating", label = "On-screen Tracker", icon = "reminderPlacement" },
        { route = "adventureTracker", state = "broker", label = "Data Bar Tracker", icon = "classResources" },
    },
    markers = {
        { route = "markersTarget", label = "Target Markers", icon = "targetArt" },
        { route = "markersWorld", label = "World Markers", icon = "mapPins" },
        { route = "markersBar", label = "Marker Bar", icon = "markers", shown = function() return R.MarkerBar ~= nil end },
    },
    navigation = {
        { route = "navigation", label = "Behavior", icon = "navigation" },
        { route = "navigationLook", label = "Appearance", icon = "appearance" },
    },
}

-- The feature whose workspaces include this route, or nil.
function S.WorkspaceOf(route)
    if route == "adventureTrackerLook" then return "adventureTracker" end
    for feature, items in pairs(S.Workspaces) do
        for _, item in ipairs(items) do if item.route == route then return feature end end
    end
end

-- The one selector every feature uses. bar:Set(feature) builds it; bar:Paint(chosen(item)) marks the current one.
function S.WorkspaceBar(ctx, parent, width, click)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetSize(width, 40)
    local buttons, items, chosen = {}, {}, nil

    local function Build(i)
        local b = C.Frame(ctx, "Button", bar)
        b:SetHeight(40)
        C.Fill(ctx, b, "panelBackground", 1)
        local wash = C.Fill(ctx, b, "selectionBackground", 1, "BORDER"); wash:Hide()
        local hover = C.Fill(ctx, b, "hoverBackground", .45, "BORDER"); hover:Hide()
        local rim = {}
        for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
            local line = C.Fill(ctx, b, "separator", 1, "ARTWORK")
            line:ClearAllPoints(); line:SetPoint(side[1]); line:SetPoint(side[2])
            if side[3] then line:SetHeight(1) else line:SetWidth(1) end
            rim[#rim + 1] = line
        end
        local accent = C.Fill(ctx, b, "accentText", 1, "OVERLAY")
        accent:ClearAllPoints(); accent:SetPoint("BOTTOMLEFT", 1, 0); accent:SetPoint("BOTTOMRIGHT", -1, 0); accent:SetHeight(2); accent:Hide()
        local art = b:CreateTexture(nil, "ARTWORK"); art:SetSize(26, 26); art:SetPoint("LEFT", 14, 0)
        local text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        text:SetPoint("LEFT", 50, 0); text:SetPoint("RIGHT", -84, 0); text:SetHeight(22)
        text:SetJustifyH("LEFT"); text:SetWordWrap(false)
        local count = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        count:SetPoint("RIGHT", -14, 0); count:SetJustifyH("RIGHT"); count:SetWordWrap(false)
        function b:Paint(on)
            wash:SetShown(on); accent:SetShown(on)
            ctx:Font(text, "sectionTitle", on and "titleText" or "bodyText")
            ctx:Font(count, "supporting", "supportText")
        end
        b.art, b.text, b.count = art, text, count
        ctx:Bind(b, function() b:Paint(b.item ~= nil and chosen ~= nil and chosen(b.item) or false) end)
        b:SetScript("OnEnter", function() hover:Show() end)
        b:SetScript("OnLeave", function() hover:Hide() end)
        b:SetScript("OnHide", function() hover:Hide() end)
        b:SetScript("OnClick", function(self)
            if R.UIFeedback then R.UIFeedback.Play("select") end
            click(self.item)
        end)
        buttons[i] = b
        return b
    end

    function bar:Set(feature)
        items = {}
        for _, item in ipairs(S.Workspaces[feature] or {}) do
            if not item.shown or item.shown() then items[#items + 1] = item end
        end
        local n = #items
        local each = n > 0 and math.min(n > 2 and 290 or 360, math.floor((width - (n - 1) * 10) / n)) or 0
        for i = 1, math.max(n, #buttons) do
            local b = buttons[i] or Build(i)
            local item = items[i]
            b.item = item; b:SetShown(item ~= nil)
            if item then
                b:SetWidth(each); b:ClearAllPoints(); b:SetPoint("TOPLEFT", (i - 1) * (each + 10), 0)
                R.Icons.Apply(b.art, item.icon, 26)
                b.text:SetText(item.label)
            end
        end
    end
    function bar:Paint(isChosen)
        chosen = isChosen or chosen
        for _, b in ipairs(buttons) do
            if b.item then
                b:Paint(chosen ~= nil and chosen(b.item))
                local text = b.item.count and not S.reviewPrivacy and b.item.count()
                b.count:SetText(text or "")
            end
        end
    end
    return bar
end
