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
local ROW = { category = 36, feature = 26 }   -- the longest open category fits without scrolling
S.NAV_HEIGHT = ROW

function S.NavRow(ctx, parent, kind, label, icon, click)
    local b = C.Frame(ctx, "Button", parent)
    b:SetHeight(ROW[kind])
    local category = kind == "category"
    local lift = S.Surface(b, "button", "BACKGROUND", 0, { 0, 1 }); lift:SetShown(false); lift:SetAlpha(.6)
    local hover = { Show = function() lift:SetShown(true) end, Hide = function() lift:SetShown(false) end }
    local wash = S.Surface(b, "selected", "BORDER", 0, { 0, 1 }); wash:SetShown(false)
    -- the gallery's thin brass mark on the chosen row
    local brass = C.Fill(ctx, b, "frameAccent", .9, "OVERLAY")
    brass:ClearAllPoints(); brass:SetSize(2, ROW[kind] - 12); brass:SetPoint("LEFT", category and 1 or 3, 0); brass:Hide()
    local art
    if icon then
        art = b:CreateTexture(nil, "ARTWORK"); art:SetSize(28, 28); art:SetPoint("LEFT", 4, 0); art:SetTexture(icon)
    end
    local text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetJustifyH("LEFT"); text:SetJustifyV("MIDDLE"); text:SetWordWrap(false)
    -- A category always reserves a slot for its mark and one for its chevron, so names never move or crowd them.
    local left, edge = category and 38 or 10, category and -33 or -22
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
        wash:SetShown(selected); brass:SetShown(selected); lift:SetAlpha(selected and 0 or .6)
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
    databars = {
        { route = "databarDesigner", label = "Design", icon = "diagOperations" },
        { route = "databars", label = "Behavior", icon = "appearance" },
        { route = "databarPresets", label = "Presets", icon = "settingsLayout" },
    },
    chatClean = {
        { route = "chatClean", label = "Channels", icon = "chatCleaning" },
        { route = "chatCleanRules", label = "Your Filters", icon = "reviewChanges" },
        { route = "chatCleanLive", label = "Live Test", icon = "troubleshooting" },
    },
    worldMap = {
        { route = "worldMap", label = "Map", icon = "mapsNavigation" },
        { route = "worldMapPlaces", label = "World Places", icon = "mapPins" },
    },
    hazard = {
        { route = "hazard", label = "Sounds", icon = "hazardAlerts" },
        { route = "hazardRules", label = "Aura Rules", icon = "reviewChanges", count = function()
            local list = R.Hazard and R.Hazard.List()
            return list and (#list == 1 and "1 rule" or #list .. " rules")
        end },
    },
    barGlows = {
        { route = "barGlows", label = "General", icon = "barGlows" },
        { route = "barGlowsSpells", label = "Spells", icon = "reviewChanges" },
    },
    pins = {
        { route = "pins", label = "Pins", icon = "mapPins" },
        { route = "pings", label = "Pings", icon = "notifications" },
        { route = "pinsLook", label = "Appearance", icon = "appearance" },
    },
    npcs = {
        { route = "npcs", label = "Map Markers", icon = "mapPins" },
        { route = "npcsKnowledge", label = "Your Knowledge", icon = "reviewChanges" },
        { route = "npcsList", label = "Sharing", icon = "profilesSharing" },
    },
    chronicle = {
        { route = "chronicle", label = "Journal", icon = "journeyChronicle" },
        { route = "chronicleLook", label = "Appearance", icon = "appearance" },
    },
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
    gear = {
        { route = "gear", label = "Upgrade Hints", icon = "gearComparison" },
        { route = "statWeights", label = "Stat Weights", icon = "reviewChanges" },
    },
    markers = {
        { route = "markersTarget", label = "Target Markers", icon = "targetArt" },
        { route = "markersWorld", label = "World Markers", icon = "mapPins" },
        { route = "markersBar", label = "Marker Bar", icon = "markers", shown = function() return R.MarkerBar ~= nil end },
    },
    notifications = {
        { route = "notifications", label = "Cards", icon = "notifications" },
        { route = "notificationsLook", label = "Appearance", icon = "appearance" },
        { route = "notificationCenter", label = "Notification Center", icon = "notifications" },
    },
    navigation = {
        { route = "navigation", label = "Behavior", icon = "navigation" },
        { route = "navigationLook", label = "Appearance", icon = "appearance" },
    },
}

-- The feature whose workspaces include this route, or nil.
S.ROUTE_ALIAS = { adventureTrackerLook = "adventureTracker", chatCleanChannels = "chatClean" }
function S.WorkspaceOf(route)
    route = S.ROUTE_ALIAS[route] or route
    for feature, items in pairs(S.Workspaces) do
        for _, item in ipairs(items) do if item.route == route then return feature end end
    end
end

--- The one selector every feature uses. bar:Set(feature) builds it; bar:Paint(chosen(item)) marks the current one.
--- A workspace is a different editor, not a view of this one, so its selectors are raised plates
--- with no frame around the row, taller than the underlined tabs that switch views inside an editor.
local BAR_HEIGHT, PLATE, PAD, GAP = 56, 44, 6, 10
S.WORKSPACE_HEIGHT = BAR_HEIGHT
function S.WorkspaceBar(ctx, parent, width, click)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetSize(width, BAR_HEIGHT)
    local buttons, items, chosen = {}, {}, nil

    local function Build(i)
        local b = C.Frame(ctx, "Button", bar)
        b:SetHeight(PLATE)
        local plate = C.Nine(ctx, b, "Controls/button_neutral", 8)
        local brass = b:CreateTexture(nil, "OVERLAY")
        brass:SetColorTexture(.76, .60, .32, .95); brass:SetHeight(3)
        brass:SetPoint("BOTTOMLEFT", 9, 1); brass:SetPoint("BOTTOMRIGHT", -9, 1); brass:Hide()
        -- every icon sits in the same square, whatever its own proportions
        local art = b:CreateTexture(nil, "ARTWORK"); art:SetSize(28, 28); art:SetPoint("CENTER", b, "LEFT", 32, 0)
        local text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        text:SetPoint("LEFT", 56, 0); text:SetPoint("RIGHT", -84, 0); text:SetHeight(22)
        text:SetJustifyH("LEFT"); text:SetWordWrap(false)
        local count = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        count:SetPoint("RIGHT", -16, 0); count:SetJustifyH("RIGHT"); count:SetWordWrap(false)
        local on, over, down = false, false, false
        local function Look()
            plate:SetArt(on and "Controls/nav_selected" or "Controls/button_neutral")
            local v = down and .8 or over and 1.18 or 1
            plate:Color(v, v, v, 1)
            brass:SetShown(on)
            art:SetAlpha((on or over) and 1 or .82)
        end
        function b:Paint(value)
            on = value == true
            Look()
            ctx:Font(text, "sectionTitle", on and "titleText" or "bodyText")
            ctx:Font(count, "supporting", "supportText")
        end
        b.art, b.text, b.count = art, text, count
        b.mark = S.ReleaseMark(ctx, b, 14); b.mark:SetPoint("TOPRIGHT", -6, -5)
        ctx:Bind(b, function() b:Paint(b.item ~= nil and chosen ~= nil and chosen(b.item) or false) end)
        b:SetScript("OnEnter", function() over = true; Look() end)
        b:SetScript("OnLeave", function() over, down = false, false; Look() end)
        b:SetScript("OnHide", function() over, down = false, false; Look() end)
        b:SetScript("OnMouseDown", function() down = true; Look() end)
        b:SetScript("OnMouseUp", function() down = false; Look() end)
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
        local room = width - (n - 1) * GAP
        local each = n > 0 and math.min(n > 2 and 290 or 360, math.floor(room / n)) or 0
        for i = 1, math.max(n, #buttons) do
            local b = buttons[i] or Build(i)
            local item = items[i]
            b.item = item; b:SetShown(item ~= nil)
            if item then
                b:SetWidth(each); b:ClearAllPoints(); b:SetPoint("TOPLEFT", (i - 1) * (each + GAP), -PAD)
                R.Icons.Apply(b.art, item.icon, 28)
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
                -- the label keeps the count's room only while there is a count
                b.text:SetPoint("RIGHT", (text and text ~= "") and -84 or -12, 0)
                local D = R.SettingsDiscovery
                local badge = D and D.PageBadge(b.item.route)
                b.mark:Set(badge, badge and D.Summary(b.item.route))
            end
        end
    end
    return bar
end
