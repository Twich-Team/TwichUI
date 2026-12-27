-- The gallery uses isolated snapshots. The final scene uses the visible HUD
-- or temporarily subscribes to the same providers without changing ownership.
local R = TwichUI
local TL = R.TestLab
local C, D = R.DesignComponents, R.Databars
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
        text = options.text, width = options.width, format = options.format, style = options.style, display = options.display }
end

local modeRows = {
    { "Continuous Combat Lens", "dark" }, { "Bright contrast", "bright" }, { "Presentation styles", "styles" },
    { "Progress ribbons", "ribbons" }, { "Warning and unavailable", "states" },
}
Review.poses = {}
for _, preset in ipairs({
    { "combat-lens-dark", "dark" }, { "combat-lens-bright", "bright" }, { "combat-lens-compact", "compact" },
    { "instrument-presentations", "styles" }, { "progress-ribbons", "ribbons" }, { "instrument-states", "states" },
    { "instrument-reset", "reset" }, { "instrument-press", "dark", "pressed" },
    { "instrument-hover-tooltip", "dark", "tooltip" }, { "instrument-action-menu", "dark", "menu" },
}) do
    Review.poses[#Review.poses + 1] = { page = "Instruments", id = preset[1], databar = preset[2], overlay = preset[3] }
end

function Review.Build(ctx, parent)
    local stage = C.Frame(ctx, "Frame", parent)
    stage:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -76)
    stage:SetSize(parent:GetWidth(), 278)
    local backdrop = C.Fill(ctx, stage, "warmIvory", 1, "BORDER")
    C.Material(ctx, stage, "charcoal_panel")
    local title = C.Text(ctx, parent, "sectionTitle", "Forged Instruments", "titleText")
    title:SetPoint("TOPLEFT", parent, "TOPLEFT")
    local hint = C.Text(ctx, stage, "supporting", "", "supportText")
    hint:SetPoint("TOPLEFT", 12, -10)
    local views = {}
    local tabs = {}
    local layouts, scene, interact, label, layoutMs
    local function View(index)
        if not views[index] then views[index] = D.CreateView(stage, ctx, { review = true }) end
        return views[index]
    end
    local function Layout()
        if not layouts then return end
        local start = debugprofilestop and debugprofilestop()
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
        if start then layoutMs = debugprofilestop() - start end
    end
    local function Use(mode, overlay)
        ctx:ClosePopovers()
        for _, view in ipairs(views) do
            local gold = view:Find("instrument-8")
            if gold then gold:Review("rest") end
        end
        interact, scene, label = overlay, mode, nil
        local bright = mode == "bright"
        backdrop:SetShown(bright)
        hint:SetTextColor(ctx:Color(bright and "windowBackground" or "supportText"))
        local danger = SampleSet({ bags = Ready({ amount = 79, total = 80, free = 1 }),
            durability = Ready({ lowest = 28, amount = 61, total = 100 }), world_latency = { status = "restricted" } })
        if mode == "styles" then
            label = "Connected segments, floating instruments, unframed text, and a vertical group"
            layouts = {
                { y = 42, bar = Bar({ arrangement = "groups", dividers = true, style = { gradient = "warm" },
                    instances = { Row(10,"local_clock","bare"), Row(11,"world_latency","bare"),
                        Row(12,"zone","bare",{side="center"}), Row(13,"money","bare",{side="right",format="compact"}) } }) },
                { y = 94, x = 18, point = "TOPLEFT", fraction = .68, bar = Bar({ arrangement = "floating",
                    presentation = "instrument", height = 36, spacing = 16,
                    instances = { Row(20,"zone","instrument",{width=148}),
                        Row(21,"money","instrument",{width=164,format="compact"}) } }) },
                { y = 146, x = 18, point = "TOPLEFT", fraction = .68, bar = Bar({ arrangement = "floating",
                    presentation = "instrument", height = 36, spacing = 16,
                    instances = { Row(30,"custom_text","instrument",{width=222,text="Hearthstone  ·  Ready",style={icon="hearth"}}),
                        Row(31,"bags","instrument",{width=154,style={material="worked_iron",trimColor={.58,.78,.91}}}) } }),
                    samples = SampleSet({ custom_text = { cue = "ready" } }) },
                { y = 210, x = 18, point = "TOPLEFT", fraction = .68, bar = Bar({ arrangement = "floating", presentation = "bare",
                    spacing = 7, instances = { Row(40,"local_clock","bare"), Row(41,"fps","bare"), Row(42,"world_latency","bare") } }) },
                { y = 94, x = -18, point = "TOPRIGHT", width = 162, fraction = .28,
                    bar = Bar({ orientation = "vertical", width = 162, height = 34, spacing = 2,
                    instances = { Row(50,"bags"), Row(51,"durability"), Row(52,"money",nil,{format="compact"}) } }) },
            }
        elseif mode == "ribbons" then
            label = "Experience and watched reputation  ·  Current, empty and complete"
            layouts = {}
            for i, provider in ipairs({ "xp", "watched_reputation" }) do
                local function Ribbon(y, width, sample, point, x)
                    layouts[#layouts + 1] = { y = y, width = width, point = point, x = x,
                        fraction = point and .46 or 1, samples = sample,
                        bar = Bar({ arrangement = "floating", height = 52, presentation = "ribbon",
                            instances = { Row(59+i,provider,"ribbon",{side="center",width=width}) } }) }
                end
                Ribbon(32 + (i-1)*59, 490)
                local function Endpoint(amount)
                    return SampleSet({ [provider] = Ready({ name = "Argent Dawn", rank = "Friendly",
                        level = 24, total = 100, amount = amount }) })
                end
                Ribbon(151 + (i-1)*59, 360, Endpoint(0), "TOPLEFT", 14)
                Ribbon(151 + (i-1)*59, 360, Endpoint(100), "TOPRIGHT", -14)
            end
        elseif mode == "states" or mode == "reset" then
            local reset = mode == "reset"
            label = reset and "Recovered  ·  Same instruments after clearing warnings and restrictions"
                or "Resting, attention, critical and restricted"
            layouts = {
                { y = 47, bar = D.CombatLens().bars[1], samples = reset and resting or danger },
                { y = 118, width = 570, bar = Bar({ arrangement = "floating", spacing = 12, height = 38, presentation = "instrument",
                    instances = { Row(70,"durability","instrument",{width=142}), Row(71,"durability","instrument",{width=142}),
                        Row(72,"durability","instrument",{width=142}) } }),
                    samples = reset and resting or SampleSet({ ["instrument-71"] = Ready({ lowest = 28, amount = 85, total = 100 }),
                        ["instrument-72"] = Ready({ lowest = 8, amount = 73, total = 100 }) }) },
            }
        else
            label = mode == "compact" and "Same Combat Lens layout at a constrained width" or "Combat Lens · Continuous top rail"
            layouts = {
                { y = 58, width = mode == "compact" and 655 or nil, bar = D.CombatLens().bars[1],
                    samples = mode ~= "compact" and SampleSet({ dungeon = {
                        name = "Ragefire Chasm", killed = 2, required = 8, time = "04:23" } }) or resting },
                { y = 133, width = mode == "compact" and 655 or nil, bar = D.CombatLens().bars[1],
                    samples = SampleSet({ money = Ready({ copper = 1234567891 }), fps = Ready({ amount = 60 }) }) },
            }
            if mode == "compact" then layouts[3] = { y = 208, width = 655, bar = D.CombatLens().bars[1], samples = danger } end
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
        local button = C.Button(ctx, parent, short, index == 1 and 132 or 88, "nav", function() Use(mode) end)
        button:SetPoint("TOPLEFT", index == 1 and 0 or 136 + 93 * (index - 2), -34)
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
        if layoutMs then t:Fact(prefix .. ".renderer.layout.wall.ms", ("%.2f"):format(layoutMs)) end
        local clips = 0
        for i, spec in ipairs(layouts) do
            for _, node in ipairs(spec.bar.instances) do
                local cell = views[i]:Find(node.id)
                if cell and cell:ReviewDetails().truncated then
                    clips = clips + 1
                    t:Fact(prefix .. ".clip." .. i .. "." .. node.id, cell:ReviewDetails().value)
                end
            end
        end
        t:Check(clips == 0, "no instrument text is truncated")
        t:Fact(prefix .. ".instrument.clips", clips)
        if scene == "dark" or scene == "bright" then
            t:Check(first:Find("instrument-5"):ReviewDetails().dungeon, "dungeon summary in the center")
            if not interact then t:Check(not views[2]:Find("instrument-5"):ReviewDetails().dungeon, "location fallback") end
        elseif scene == "states" or scene == "reset" then
            local critical = views[2]:Find("instrument-72"):ReviewDetails()
            t:Check(critical.marker == (scene == "states"), "critical marker follows the reading")
            t:Check(critical.trim == views[2]:Find("instrument-70"):ReviewDetails().trim, "stable bronze perimeter")
        end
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
            local xp, reputation = views[1]:Find("instrument-60"), views[4]:Find("instrument-61")
            for i, id in ipairs({ "instrument-60", "instrument-61" }) do
                local offset = (i-1)*3
                t:Check(views[offset+2]:Find(id):ReviewDetails().progress == 0
                    and views[offset+3]:Find(id):ReviewDetails().progress == 100, "empty and full " .. id)
            end
            t:Check(xp and xp:ReviewDetails().progress == 68 and reputation and reputation:ReviewDetails().progress == 42,
                "both ribbons use their supplied progress")
        end
        if interact then
            local gold = first:Find("instrument-8")
            local details = gold and gold:ReviewDetails()
            t:Check(details and details[interact], "shared interaction stays active")
            if interact == "tooltip" then t:Check(details.tooltipStrata == "TOOLTIP", "tooltip above the gallery") end
            if interact == "menu" then
                t:Check(details.menuStrata == "FULLSCREEN_DIALOG", "menu above the gallery")
                t:Check(details.menuClips == 0, "action labels fit the menu")
            end
        end
        t:Fact(prefix .. ".specimen.width", first.frame:GetWidth())
    end
    Use("dark")
    return Use, 360
end

function Review.Gameplay(t, index, keep)
    local view = D.VisibleHUD()
    local start = TL.Runner.Now()
    t:Fact("databar.scene.source", view and "existing live HUD" or "temporary live subscriptions")
    if not view then
        gameplayView = gameplayView or D.CreateView(UIParent)
        view = gameplayView
        keep(function() view.frame:Hide() end)
        local bar = D.CombatLens().bars[1]
        local margin = D.DefaultTop()
        view.frame:ClearAllPoints()
        view.frame:SetPoint("TOP", UIParent, "TOP", 0, -margin)
        view.frame:SetSize(D.HUDSize(bar, margin))
        view:SetBar(bar)
        view.frame:Show()
        t:Fact("databar.scene.inset", margin)
    end
    t:Fact("databar.scene.setup.wall.ms", ("%.2f"):format((TL.Runner.Now() - start) * 1000))
    local function Visible() return view.frame:IsVisible() and not InCombatLockdown() end
    local function Check()
        local clips, ready = 0, 0
        for id in pairs(view:Geometry().nodes) do
            local cell = view:Find(id)
            if cell:ReviewDetails().truncated then clips = clips + 1 end
            if cell.sample and cell.sample.status == "ready" then ready = ready + 1 end
            if cell.instance.dungeon then t:Fact("databar.scene.center", cell.dungeon and "tracker" or "area") end
        end
        t:Fact("databar.scene.ready", ready)
        t:Fact("databar.scene.clips", clips)
        t:Check(clips == 0, "no clipped gameplay values")
        t:Check(ready > 0, "gameplay providers have published real readings")
        return true
    end
    return TL.Live.Capture(t, index, "combat-lens-native-scene", nil, Visible, true, Check, "databar.scene",
        { seconds = .7, frames = 3, timeout = 3, report = true, badgeAtBottom = true })
end
