-- Review-only data. These are the production databar frames with isolated
-- snapshots, no live subscriptions, profile writes, anchors or click actions.
local R = TwichUI
local TL = R.TestLab
local C, Theme, D = R.DesignComponents, R.DesignTheme, R.Databars
local Review = {}
TL.DatabarReview = Review
local gameplayView

function Review.Available() return D and D.CreateView ~= nil end
local function Ready(data) return { status = "ready", data = data } end
local resting = {
    local_clock = Ready({ hour = 8, minute = 55 }),
    world_latency = Ready({ home = 38, world = 46 }),
    fps = Ready({ amount = 162 }), zone = Ready({ zone = "Durotar" }),
    coordinates = Ready({ mapID = 1, x = .425, y = .382 }),
    bags = Ready({ amount = 64, total = 80, free = 16 }),
    durability = Ready({ lowest = 82, amount = 82, total = 100 }),
    money = Ready({ copper = 2483612 }),
    xp = Ready({ amount = 6800, total = 10000, rested = 2400, level = 24 }),
    watched_reputation = Ready({ name = "Argent Dawn", rank = "Friendly", amount = 2520, total = 6000 }),
}

local function SampleSet(overrides)
    local sample = {}
    for key, snapshot in pairs(resting) do sample[key] = snapshot end
    for key, snapshot in pairs(overrides or {}) do sample[key] = snapshot end
    return sample
end

local function Bar(raw)
    return D.Config.Normalize({ bars = { raw } }).bars[1]
end

local function Row(position, provider, kind, options)
    options = options or {}
    return { id = "instrument-" .. position, provider = provider, group = options.side, presentation = kind,
        width = options.width, format = options.format, style = options.style, display = options.display }
end

local modeRows = {
    { "Continuous Combat Lens", "dark" }, { "Bright contrast", "bright" }, { "Presentation styles", "styles" },
    { "Progress ribbons", "ribbons" }, { "Warning and unavailable", "states" },
}
Review.poses = {}
for _, preset in ipairs({
    { "combat-lens-dark", "dark" }, { "combat-lens-bright", "bright" }, { "combat-lens-compact", "compact" },
    { "instrument-presentations", "styles" }, { "progress-ribbons", "ribbons" }, { "instrument-states", "states" },
    { "instrument-hover-tooltip", "dark", "tooltip" }, { "instrument-action-menu", "dark", "menu" },
}) do
    Review.poses[#Review.poses + 1] = { page = "Instruments", id = preset[1], databar = preset[2], overlay = preset[3] }
end

function Review.Build(ctx, parent)
    local stage = C.Frame(ctx, "Frame", parent)
    stage:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -76)
    stage:SetSize(parent:GetWidth(), 278)
    local backdrop = C.Fill(ctx, stage, "windowBackground")
    local finish = C.Art(ctx, stage, "Materials/worked_iron", "BACKGROUND", 1)
    finish:SetAllPoints(); finish:SetAlpha(.14)
    local title = C.Text(ctx, parent, "sectionTitle", "Forged Instruments", "titleText")
    title:SetPoint("TOPLEFT", parent, "TOPLEFT")
    local hint = C.Text(ctx, stage, "supporting", "", "supportText")
    hint:SetPoint("TOPLEFT", 12, -10)
    local views = {}
    local tabs = {}
    local layouts, scene, interact, label
    local function View(index)
        if not views[index] then views[index] = D.CreateView(stage, ctx, { review = true }) end
        return views[index]
    end
    local function Layout()
        if not layouts then return end
        local available = math.max(1, stage:GetWidth() - 24)
        for index, spec in ipairs(layouts) do
            local view = View(index)
            view.frame:ClearAllPoints()
            view.frame:SetPoint(spec.point or "TOP", stage, spec.point or "TOP", spec.x or 0, -spec.y)
            view.frame:SetSize(math.min(available * (spec.fraction or 1), spec.width or available), D.Layout.Height(spec.bar))
            view:SetBar(spec.bar)
            view:SetSamples(spec.samples or resting)
            view.frame:Show()
        end
        for index = #layouts + 1, #views do views[index].frame:Hide() end
    end
    local function Use(mode, overlay)
        ctx:ClosePopovers()
        interact, scene, label = overlay, mode, nil
        local bright = mode == "bright"
        backdrop:SetColorTexture(ctx:Color(bright and "warmIvory" or "windowBackground"))
        hint:SetTextColor(ctx:Color(bright and "windowBackground" or "supportText"))
        local danger = SampleSet({ bags = Ready({ amount = 79, total = 80, free = 1 }),
            durability = Ready({ lowest = 28, amount = 61, total = 100 }), world_latency = { status = "restricted" } })
        if mode == "styles" then
            label = "Connected segments, floating instruments, unframed text, and a vertical group"
            layouts = {
                { y = 42, bar = Bar({ arrangement = "groups", dividers = true, style = { gradient = "warm" },
                    instances = { Row(10,"local_clock","bare"), Row(11,"world_latency","bare"),
                        Row(12,"zone","bare",{side="center"}), Row(13,"money","bare",{side="right",format="compact"}) } }) },
                { y = 94, x = 18, point = "TOPLEFT", width = 210, bar = Bar({ arrangement = "floating",
                    presentation = "instrument", style = { material = "worked_iron", font = "bodyRegular" },
                    instances = { Row(20,"bags","instrument",{side="center",width=143}) } }) },
                { y = 104, x = -16, point = "TOPRIGHT", width = 240, bar = Bar({ arrangement = "floating",
                    presentation = "instrument", style = { border = "quiet", gradient = "cool" },
                    instances = { Row(30,"money","instrument",{side="center",width=154,format="compact"}) } }) },
                { y = 160, x = 18, point = "TOPLEFT", fraction = .69, bar = Bar({ arrangement = "floating", presentation = "bare",
                    spacing = 7, instances = { Row(40,"local_clock","bare"), Row(41,"fps","bare"), Row(42,"world_latency","bare") } }) },
                { y = 76, x = -16, point = "TOPRIGHT", width = 110, bar = Bar({ orientation = "vertical", width = 110,
                    instances = { Row(50,"local_clock","bare"), Row(51,"bags","bare"), Row(52,"durability","bare") } }) },
            }
        elseif mode == "ribbons" then
            label = "Experience and watched reputation"
            layouts = {
                { y = 56, width = 440, bar = Bar({ arrangement = "floating", height = 32, presentation = "ribbon",
                    instances = { Row(60,"xp","ribbon",{ side="center",width=320 }) } }) },
                { y = 119, width = 484, bar = Bar({ arrangement = "floating", height = 32, presentation = "ribbon",
                    style = { fill = "Blizzard", border = "quiet" },
                    instances = { Row(61,"watched_reputation","ribbon",{side="center",width=365}) } }) },
            }
        elseif mode == "states" then
            label = "Resting, attention, critical and restricted"
            layouts = {
                { y = 47, bar = D.CombatLens().bars[1], samples = danger },
                { y = 118, width = 570, bar = Bar({ arrangement = "floating", spacing = 8, presentation = "instrument",
                    instances = { Row(70,"durability","instrument",{width=142}), Row(71,"durability","instrument",{width=142}),
                        Row(72,"durability","instrument",{width=142}) } }),
                    samples = SampleSet({ ["instrument-71"] = Ready({ lowest = 28, amount = 85, total = 100 }),
                        ["instrument-72"] = Ready({ lowest = 8, amount = 73, total = 100 }) }) },
            }
        else
            label = mode == "compact" and "Same Combat Lens layout at a constrained width" or "Combat Lens · Continuous top rail"
            layouts = {
                { y = 58, width = mode == "compact" and 655 or nil, bar = D.CombatLens().bars[1] },
                { y = 133, width = mode == "compact" and 655 or nil, bar = D.CombatLens().bars[1],
                    samples = SampleSet({ money = Ready({ copper = 1234567891 }), fps = Ready({ amount = 60 }) }) },
            }
            if overlay then layouts[2] = nil end
        end
        hint:SetText(label)
        Layout()
        for index, tab in ipairs(tabs) do
            tab:SetSelected(mode == modeRows[index][2] or (mode == "compact" and index == 1))
        end
        return stage
    end
    for index, row in ipairs(modeRows) do
        local mode = row[2]
        local short = ({ "Combat Lens", "Bright", "Styles", "Ribbons", "States" })[index]
        local button = C.Button(ctx, parent, short, 105, "nav", function() Use(mode) end)
        button:SetPoint("TOPLEFT", 109 * (index - 1), -34)
        tabs[index] = button
    end
    parent:HookScript("OnSizeChanged", function(_, width) stage:SetWidth(width); Layout() end)
    function stage:ShowOverlay()
        local cell = views[1] and views[1]:Find("instrument-8")
        return cell and interact and cell:Review(interact)
    end
    function stage:CheckFixture(t, prefix)
        local first = views[1]
        local geometry = first and first:Geometry()
        t:Check(geometry and next(geometry.nodes) ~= nil, "production renderer laid out instruments")
        if not geometry then return end
        if scene == "dark" or scene == "bright" or scene == "compact" or scene == "states" then
            local center = geometry.nodes["instrument-5"]
            t:Check(center and math.abs(center.x + center.w / 2 - first.frame:GetWidth() / 2) < .5,
                "raised center stays centered")
            local cell = first:Find("instrument-5")
            local detail = cell and cell:ReviewDetails()
            t:Check(detail and detail.center and detail.center > 0 and math.abs(detail.cap - detail.rightCap) < .01,
                "raised center has equal non-stretched caps and a positive center")
            if detail and detail.cap and detail.center and detail.rightCap then
                t:Fact(prefix .. ".center.widths", ("%g,%g,%g"):format(detail.cap, detail.center, detail.rightCap))
            end
        end
        if scene == "ribbons" then
            local xp, reputation = views[1]:Find("instrument-60"), views[2]:Find("instrument-61")
            t:Check(xp and xp:ReviewDetails().progress == 68 and reputation and reputation:ReviewDetails().progress == 42,
                "both ribbons use their supplied progress")
        end
        if interact then
            local gold = first:Find("instrument-8")
            local details = gold and gold:ReviewDetails()
            t:Check(details and details[interact], "shared anchored overlay stays open")
        end
        t:Fact(prefix .. ".specimen.width", first.frame:GetWidth())
    end
    Use("dark")
    return Use, 360
end

function Review.Gameplay(t, index, keep)
    gameplayView = gameplayView or D.CreateView(UIParent, Theme.New(), { review = true })
    local view = gameplayView
    keep(function() view.frame:Hide() end)
    local bar = D.CombatLens().bars[1]
    local margin = Theme.Tokens.spacing.sm
    view.frame:ClearAllPoints()
    view.frame:SetPoint("TOP", UIParent, "TOP", 0, -margin)
    view.frame:SetSize(UIParent:GetWidth() - 2 * margin, D.Layout.Height(bar))
    view.frame:SetFrameStrata("DIALOG")
    view:SetBar(bar)
    view:SetSamples(resting)
    view.frame:Show()
    local function Visible() return view.frame:IsVisible() end
    return TL.Live.Capture(t, index, "combat-lens-native-scene", nil, Visible, true, nil, "databar.scene",
        { seconds = .5, frames = 3, timeout = 3, report = true, badgeAtBottom = true })
end
