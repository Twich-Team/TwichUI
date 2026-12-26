-- Isolated arrangements use the production positions, socket renderer and presence rules.
local R = TwichUI
local C = R.DesignComponents
local Gallery = {}
R.TestLab.SpellcraftLayouts = Gallery

local WIDTH, HEIGHT, BUTTON_SIZE = 816, 426, 28
local GUTTER, LEGEND, CHANNEL_GAP = 14, 28, 8
local GROUP_NAMES = { bar1 = "Primary core", bar4 = "Utility wing", bar5 = "Combat wing" }
local CONTEXTS = {
    exploration = { combat = false, facts = { combat = false, place = "none", resting = false } },
    sanctuary = { combat = false, facts = { combat = false, place = "none", resting = true } },
    combat = { combat = true, facts = { combat = true, place = "none", resting = false } },
}
local CONTEXT_CHOICES = {
    { value = "exploration", label = "Exploring" }, { value = "sanctuary", label = "Resting" },
    { value = "combat", label = "Combat" },
}

local function Fixture(plan)
    local A = R.ActionBars
    local bars = {}
    for id, spec in pairs(plan.bars) do
        local values = {}
        for key, option in pairs(A.SETTINGS) do values[key] = option.default end
        for key, value in pairs(spec) do values[key] = value end
        values.size, values.spacing = BUTTON_SIZE, 3
        values.procMotion, values.numbers, values.nameShow = "still", "on", false
        bars[id] = values
    end
    return { rows = plan.rows, bars = bars, left = plan.left, right = plan.right }
end

local function Position(plans, screenWidth, screenHeight)
    local views, halfWidth, height = {}, 0, 0
    for id, plan in pairs(plans) do
        local bars = R.ActionBars.ArrangementPreview(plan, screenWidth, screenHeight)
        local baseline = bars[1].y - bars[1].height / 2
        for _, bar in ipairs(bars) do
            bar.y = bar.y - baseline
            halfWidth = math.max(halfWidth, math.abs(bar.x) + bar.width / 2)
            height = math.max(height, bar.y + bar.height / 2)
        end
        views[id] = bars
    end
    return views, halfWidth * 2, height
end

local function Opacity(bar, state)
    local values, presence = bar.values, R.Experience.Presence
    local contextual = bar.id == "bar4" or bar.id == "bar5"
    local quiet = values.quietOpacity / 100
    return presence.Alpha({ mode = values.fade, full = values.opacity / 100, rest = values.restOpacity / 100,
        quiet = contextual and math.max(.20, quiet) or quiet, primary = bar.id == "bar1" or bar.id == "bar2",
        rules = values.livingRole == "utility" and presence.UTILITY or nil }, state)
end

function Gallery.Build(ctx, parent)
    local A, K = R.ActionBars, R.ActionBarLook
    local grid = C.Frame(ctx, "Frame", parent)
    grid:Hide()
    local stage = C.Panel(ctx, grid, true, "charcoal_panel")
    local ground = C.Frame(ctx, "Frame", stage)
    ground:SetPoint("TOPLEFT", 2, -2)
    ground:SetPoint("BOTTOMRIGHT", -2, LEGEND)
    local bright = C.Fill(ctx, ground, "warmIvory")
    local busy = C.Art(ctx, ground, "Materials/worked_iron", "ARTWORK")
    busy:SetAllPoints(ground)
    local legendRule = C.Divider(ctx, stage)
    legendRule:SetPoint("BOTTOMLEFT", 10, LEGEND)
    legendRule:SetPoint("BOTTOMRIGHT", -10, LEGEND)

    local fixtures, choices, slots = {}, {}, {}
    for _, plan in ipairs(A.ARRANGEMENTS) do
        if plan.rows then
            fixtures[plan.id] = Fixture(plan)
            choices[#choices + 1] = { value = plan.id, label = plan.name, tooltip = plan.note }
        end
    end
    local plan, context, previews, viewport, scale = "compact", "exploration", nil, nil, 1
    local planChoice, contextChoice
    local function Slot(id)
        local slot = slots[id]
        if slot then return slot end
        local host = C.Frame(ctx, "Frame", stage)
        host:Hide()
        local label
        if GROUP_NAMES[id] then
            label = C.Text(ctx, stage, "supporting", GROUP_NAMES[id])
            label:SetJustifyH("CENTER")
            label:SetWordWrap(false)
        end
        slot = { frame = host, label = label, sample = K.Sample(host, id, true),
            fade = ctx:Fader(host, function(alpha) host:SetAlpha(alpha) end, 1) }
        slots[id] = slot
        return slot
    end
    local function Render(animateContext)
        if not previews then return end
        local visible = {}
        for _, bar in ipairs(previews[plan]) do
            local slot = Slot(bar.id)
            local host, alpha = slot.frame, Opacity(bar, CONTEXTS[context])
            visible[bar.id] = true
            if slot.width ~= bar.width or slot.height ~= bar.height or slot.scale ~= scale then
                local values = {}
                for key, value in pairs(bar.values) do values[key] = value end
                values.size, values.spacing = values.size * scale, values.spacing * scale
                host:SetSize(bar.width * scale, bar.height * scale)
                slot.sample:Update(values, "idle", { isolated = true, variant = K.DefaultSocketVariant,
                    iconIndex = (tonumber(bar.id:sub(4)) - 1) * 3 + 1 })
                slot.width, slot.height, slot.scale = bar.width, bar.height, scale
            end
            local x, y = bar.x * scale, bar.y * scale
            if slot.x ~= x or slot.y ~= y then
                host:ClearAllPoints()
                host:SetPoint("CENTER", stage, "BOTTOM", x, LEGEND + GUTTER + y)
                if slot.label then
                    slot.label:ClearAllPoints()
                    slot.label:SetPoint("TOP", stage, "BOTTOM", x, LEGEND - 6)
                end
                slot.x, slot.y = x, y
            end
            if animateContext and host:IsVisible() and not R.Experience.Reduced() then
                ctx:Motion(slot.fade, alpha, "toggle")
            else
                slot.fade:Set(alpha)
            end
            host:Show()
            if slot.label then
                slot.label:SetText(bar.id == "bar1" and GROUP_NAMES[bar.id]
                    or ("%s · %d%%"):format(GROUP_NAMES[bar.id], math.floor(alpha * 100 + .5)))
                slot.label:Show()
            end
        end
        for id, slot in pairs(slots) do
            if not visible[id] and slot.frame:IsShown() then
                slot.sample:ClearPose()
                slot.frame:Hide()
                if slot.label then slot.label:Hide() end
            end
        end
    end

    function grid:ShowArrangement(id, state)
        if fixtures[id] then plan = id end
        if CONTEXTS[state] then context = state end
        planChoice:SetValue(plan)
        contextChoice:SetValue(context)
        Render(false)
    end
    planChoice = C.Segmented(ctx, grid, 440, choices, plan, function(id) grid:ShowArrangement(id, context) end)
    contextChoice = C.Segmented(ctx, grid, 288, CONTEXT_CHOICES, context, function(state)
        context = state
        Render(true)
    end)

    function grid:Layout()
        local width = math.min(parent:GetWidth(), WIDTH)
        if width <= 0 then return end
        local screenWidth, screenHeight = UIParent:GetWidth(), UIParent:GetHeight()
        if not viewport or viewport.width ~= screenWidth or viewport.height ~= screenHeight then
            local bars, widthNeeded, heightNeeded = Position(fixtures, screenWidth, screenHeight)
            previews = bars
            viewport = { width = screenWidth, height = screenHeight, sceneWidth = widthNeeded, sceneHeight = heightNeeded }
        end
        scale = math.max(.1, math.min(1, (width - GUTTER * 2) / viewport.sceneWidth,
            (HEIGHT - LEGEND - GUTTER * 2) / viewport.sceneHeight))
        local stacked = width < 560
        planChoice:SetWidth(stacked and width or width * .55)
        contextChoice:SetWidth(stacked and width or width * .45 - CHANNEL_GAP)
        planChoice:ClearAllPoints()
        planChoice:SetPoint("TOPLEFT")
        contextChoice:ClearAllPoints()
        if stacked then contextChoice:SetPoint("TOPLEFT", planChoice, "BOTTOMLEFT", 0, -CHANNEL_GAP)
        else contextChoice:SetPoint("TOPRIGHT") end
        local controlsHeight = stacked and planChoice:GetHeight() + contextChoice:GetHeight() + CHANNEL_GAP
            or math.max(planChoice:GetHeight(), contextChoice:GetHeight())
        stage:ClearAllPoints()
        stage:SetPoint("TOPLEFT", 0, -controlsHeight - CHANNEL_GAP)
        stage:SetSize(width, HEIGHT)
        self:SetSize(width, HEIGHT + controlsHeight + CHANNEL_GAP)
        Render(false)
    end

    function grid:ShowGround(value)
        bright:SetShown(value == "Bright")
        busy:SetShown(value == "Busy")
    end
    function grid:ReviewDetails()
        return { caption = "Living Action Bars · " .. plan .. " · " .. context }
    end
    function grid:CheckFixture(t, key)
        local bars = previews[plan]
        local count, expected, outside = 0, 0, 0
        for _, bar in ipairs(bars) do
            local slot = slots[bar.id]
            local alpha = Opacity(bar, CONTEXTS[context])
            expected = expected + bar.values.buttons
            for _, cell in ipairs(slot.sample.cells) do
                if cell:IsVisible() then
                    count = count + 1
                    if not C.InScrollViewport(cell, true) or cell:GetLeft() < stage:GetLeft()
                        or cell:GetRight() > stage:GetRight() or cell:GetBottom() < stage:GetBottom() + LEGEND
                        or cell:GetTop() > stage:GetTop() then outside = outside + 1 end
                end
            end
            t:Fact(key .. "." .. bar.id, ("%.0f,%.0f %.0fx%.0f %.0f%%"):format(bar.x, bar.y, bar.width, bar.height, alpha * 100))
        end
        t:Fact(key .. ".fixture", self:ReviewDetails().caption)
        t:Fact(key .. ".button.logical", ("%.1f"):format(BUTTON_SIZE * scale))
        t:Fact(key .. ".specimens", count)
        t:Fact(key .. ".viewport.outside", outside)
        t:Check(outside == 0, "every core and wing button fits the capture")
        t:Check(count == expected, "shared renderer's full action button groups are visible")
    end
    return grid
end
