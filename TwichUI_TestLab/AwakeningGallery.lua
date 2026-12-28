local R = TwichUI
local TL, D, C = R.TestLab, R.Databars, R.DesignComponents
if not (D and D.Adaptive and D.CreateView) then return end
local G = {}
TL.AwakeningGallery = G
local contexts = {
    { value = "world", label = "Exploration" }, { value = "city", label = "City" },
    { value = "dungeon", label = "Dungeon" }, { value = "raid", label = "Raid" },
    { value = "activity", label = "Battleground" }, { value = "encounter", label = "Encounter" },
}
local temperedPhases = { 0, 120, 260, 420, 560, 780, 980, 1100 }
local emberPhases = { 0, 120, 180, 300, 420, 500, 650, 850, 1020, 1200 }
local stageNames = { "Cold", "Kindle", "Warm", "Temper", "Peak", "Cool", "Residual", "Settled" }
local legacyPhases = { 0, 100, 170, 230, 290, 345, 420, 560, 680, 850 }
local materials = { { value = "tempered", label = "Tempered" }, { value = "living-ember", label = "Living Ember" },
    { value = "obsidian", label = "Obsidian Forge" }, { value = "bronze", label = "Forged bronze" } }
local labels = { tempered = "Tempered", ["living-ember"] = "Living Ember", obsidian = "Obsidian Forge", bronze = "Forged bronze" }
local rims = {
    { label = "Both straight rims", top = true, bottom = true },
    { label = "Top rim hidden", top = false, bottom = true },
    { label = "Bottom rim hidden", top = true, bottom = false },
    { label = "Both rims hidden", top = false, bottom = false },
}
G.poses, G.rimPoses = {}, {}
local function Pose(id, pose)
    local entry = { page = "Forged Awakening", id = "awakening-" .. id, awakeningPose = pose }
    G.poses[#G.poses + 1] = entry
    if pose.matrix then G.rimPoses[#G.rimPoses + 1] = entry end
end
for _, ms in ipairs(temperedPhases) do Pose(ms, { ms = ms }) end
for _, option in ipairs(contexts) do
    Pose(option.value .. "-settled", { to = option.value, ms = 1100 })
end
Pose("bottom", { ms = 560, dock = "bottom", to = "raid" })
Pose("living-ember", { ms = 500, material = "living-ember" })
Pose("obsidian", { ms = 345, material = "obsidian" })
Pose("bronze", { ms = 330, material = "bronze" })
Pose("reduced", { ms = 560, reduced = true })
Pose("search", { to = "city", ms = 1100, search = true })
Pose("interrupted", { ms = 420, interrupt = true })
Pose("hidden-rims-awakening", { ms = 560, noRims = true })
for _, material in ipairs(materials) do
    for _, dock in ipairs({ "top", "bottom" }) do
        Pose(material.value .. "-rims-" .. dock, { material = material.value, dock = dock,
            ms = material.value == "tempered" and 1100 or material.value == "living-ember" and 1200 or 850, matrix = true })
    end
end

-- Use a copy of the selected reading at its own resolved size. The two
-- shorter Studio wings leave room for controls without scaling the reading.
local function HUDSample(selected)
    local layout = D.GetLayout()
    for index, bar in ipairs(selected and { selected } or layout and layout.bars or {}) do
        if D.Layout.HasRailTerminals(bar) then
            for _, node in ipairs(bar.instances) do
                if node.provider == "adaptive_centerpiece" and node.group == "center" then
                    local hud = D.HUDView(bar.id)
                    local geometry = not selected and hud and hud:Geometry()
                    if not geometry then
                        local place = D.ResolveHUDPlacement(bar, index)
                        geometry = D.Layout.PlanPlacement(bar, place, C.InstrumentStyle, hud and hud:ContentWidths())
                    end
                    local shell = geometry.shells[1]
                    local width = shell and shell.centerWidth or node.width
                    return bar.height, width or 310, node, bar
                end
            end
        end
    end
    return 24, 374, { provider = "adaptive_centerpiece" }, {}
end

function G.Build(ctx, page)
    local from, to, preset, reduced, strength = "world", "dungeon", "refined", false, 100
    local material, dock, paused, contentOnly, instant = "tempered", "top", false, false, false
    local noRims, emphasizeMatrix, held, stages = false, false, nil, {}
    local function Keys()
        return material == "tempered" and temperedPhases or material == "living-ember" and emberPhases or legacyPhases
    end
    local function Duration() local keys = Keys(); return keys[#keys] end
    local function Put(f, x, y) f:SetPoint("TOPLEFT", x, -y); return f end
    local function Label(text, x, y) return Put(C.Text(ctx, page, "supporting", text, "supportText"), x, y) end
    local function View(y)
        local view = D.CreateView(page, ctx, { review = true, research = true })
        Put(view.frame, 0, y)
        return view
    end
    local detail, hud, comparison = View(192), View(295), View(367)
    local caption, hudLabel, compareLabel = Label("", 0, 169), Label("", 0, 270), Label("", 0, 344)
    local pause, slider, settingSlider
    local hiddenLayers, toggles = {}, {}
    local hudBar, detailBar, alternate, footer, matrix
    local variants = {}
    local function Reflow()
        local extra = math.max(0, D.Layout.Height(hudBar) - 40)
        compareLabel:ClearAllPoints()
        comparison.frame:ClearAllPoints()
        Put(compareLabel, 0, 344 + extra)
        Put(comparison.frame, 0, 367 + extra)
        footer:ClearAllPoints()
        Put(footer, 0, 426 + 2 * extra)
        matrix:ClearAllPoints()
        Put(matrix, 0, emphasizeMatrix and 200 or 548 + 2 * extra)
        page:SetHeight(emphasizeMatrix and 560 or 710 + 2 * extra)
    end
    local function Configure(source)
        local height, width, node, bar = HUDSample(source)
        local function Sample(h, w)
            local sample = D.Config.Normalize({ bars = { {
                height = h, style = bar.style, groups = bar.groups, arrangement = "continuous",
                presentation = "rail", terminalStyle = "flush", instances = { node },
            } } }).bars[1]
            local item = sample.instances[1]
            item.presentation, item.group, item.width = "centerpiece", "center", w
            return sample
        end
        hudBar = Sample(height, width)
        alternate = Sample(height, width)
        for _, variant in ipairs(variants) do
            variant.bar = Sample(20, 232)
            variant.bar.style.topRim = variant.spec.top and "on" or "off"
            variant.bar.style.bottomRim = variant.spec.bottom and "on" or "off"
            variant.bar.style.border = "forged"
        end
        detailBar = Sample(48, 504)
        detailBar.instances[1].style.fontSize = 19
        detailBar.instances[1].style.iconSize = 24
        if footer then Reflow() end
    end
    Configure()
    local function Prepare(view, bar, finish, sample, width)
        bar.railMaterial = finish
        view.frame:SetSize(width or 602, D.Layout.Height(bar))
        view:SetDock(dock, 0, true)
        view:SetReviewBar(bar, { [bar.instances[1].id] = sample })
        view.frame:Show()
        return view:Find(bar.instances[1].id)
    end
    local function Show(ms, search, interrupt)
        local keys = Keys()
        ms = ms and math.min(ms, Duration())
        held, paused = ms, false
        for i, button in ipairs(stages) do
            button:SetShown(keys[i] ~= nil)
            if keys[i] then button:SetLabel(tostring(keys[i])) end
        end
        for _, view in ipairs({ detail, hud, comparison }) do view.frame:SetShown(not emphasizeMatrix) end
        caption:SetShown(not emphasizeMatrix)
        hudLabel:SetShown(not emphasizeMatrix)
        compareLabel:SetShown(not emphasizeMatrix)
        footer:SetShown(not emphasizeMatrix)
        if pause then pause:SetLabel("Pause") end
        if slider then
            settingSlider = true
            slider:SetValue(ms or 0)
            settingSlider = false
        end
        for _, toggle in ipairs(toggles) do toggle:SetShown(material == "bronze") end
        local policy = R.Experience.Compose("databars", preset, reduced or R.Experience.Reduced())
        local start = from ~= to and from or (to == "world" and "city" or "world")
        local function Play(view, bar)
            local node = bar.instances[1]
            local source = D.Adaptive.Preview(node, start)
            local target = D.Adaptive.Preview(node, to)
            -- A first-show layout pass can rebind the fixture after playback
            -- starts. Keep the settled reading when motion is suppressed.
            if noRims then bar.style.topRim, bar.style.bottomRim = "off", "off" end
            local cell = Prepare(view, bar, material, target)
            if not cell then return end
            cell:CloseInteractions()
            cell:ReviewAwakening(source, target, {
                contentOnly = contentOnly, instant = instant or reduced,
                at = ms and ms / 1000, policy = policy, intensity = strength / 100,
                without = material == "bronze" and hiddenLayers or nil,
            })
            if interrupt then
                local latest = D.Adaptive.Preview(node, "raid")
                if cell.awakening then cell:Wake(latest)
                else Prepare(view, bar, material, latest) end
            end
            if ms then cell.reviewSamples[node.id] = cell.sample end
            return cell
        end
        local cell = Play(detail, detailBar)
        Play(hud, hudBar)
        local other = material == "tempered" and "bronze" or "tempered"
        Prepare(comparison, alternate, other, D.Adaptive.Preview(alternate.instances[1], to))
        for _, variant in ipairs(variants) do
            Prepare(variant.view, variant.bar, material, D.Adaptive.Preview(variant.bar.instances[1], "city"), 290)
        end
        if emphasizeMatrix then
            for _, view in ipairs({ detail, hud, comparison }) do view.frame:Hide() end
            matrix.awakeningReview = function()
                local samples = {}
                for i, variant in ipairs(variants) do
                    samples[i] = variant.view:Surface(1)
                end
                return samples
            end
            return matrix
        end
        if not cell then return end
        if search then cell:Review("inlineSearch") end
        detail.frame.awakeningReview = function()
            local reading = cell:AwakeningReading()
            local data = reading and reading.data
            return cell.awakeningPhase, data and data.context, cell.inlineSearch == true, cell.awakening ~= nil,
                cell.centerSurface and cell.centerSurface:Details()
        end
        local stageLabel = ""
        if material == "tempered" and ms then
            for i, at in ipairs(keys) do
                if ms == at then stageLabel = " · " .. stageNames[i]; break end
            end
        end
        local status = interrupt and "Interrupted · raid" or policy.reduced and "Reduced motion"
            or (not policy.decorative or policy.illumination <= 0) and "Decoration off" or ms and (ms .. " ms" .. stageLabel)
            or contentOnly and (instant and "Instant" or "Content crossfade")
            or material == "tempered" and "Tempered Awakening"
            or material == "living-ember" and "Forged Awakening III"
            or material == "obsidian" and "Forged Awakening II" or "Forged Awakening"
        caption:SetText((contentOnly and "Enlarged detail  ·  " or "Deferred study  ·  ") .. status)
        hudLabel:SetText("HUD size  ·  " .. labels[material])
        compareLabel:SetText("At rest  ·  " .. labels[other])
        return detail.frame, cell
    end
    local function Menu(label, options, value, change, x, w)
        Put(C.Text(ctx, page, "controlLabel", label), x, 0)
        return Put(C.Dropdown(ctx, page, w, options, value, function(v) change(v); Show() end), x, 24)
    end
    local finish = Menu("Material", materials,
        material, function(v) material = v end, 0, 160)
    local sources = Menu("From", contexts, from, function(v) from = v end, 168, 144)
    local targets = Menu("To", contexts, to, function(v) to = v end, 320, 144)
    local policies = Menu("Policy", { {value="competitive",label="Competitive"}, {value="refined",label="Refined"},
        {value="cinematic",label="Cinematic"} }, preset, function(v) preset = v end, 472, 130)
    Put(C.Button(ctx, page, "Replay", 100, "primary", function() Show() end), 0, 67)
    pause = Put(C.Button(ctx, page, "Pause", 86, "secondary", function()
        paused = not paused
        pause:SetLabel(paused and "Resume" or "Pause")
        for _, view in ipairs({ detail, hud }) do
            local cell = view.cells[1]
            if cell then cell:PauseAwakening(paused) end
        end
    end), 108, 67)
    local orientation = Put(C.Dropdown(ctx, page, 105, { {value="top",label="Top"}, {value="bottom",label="Bottom"} },
        dock, function(v) dock = v; Show() end), 202, 67)
    local reduce = Put(C.Check(ctx, page, "Reduced motion", false, function(v) reduced = v; Show() end,
        false, { plain = true }), 316, 67)
    reduce:SetWidth(150)
    local fade = Put(C.Check(ctx, page, "Reading only", false, function(v) contentOnly = v; Show() end,
        false, { plain = true }), 472, 67)
    fade:SetWidth(130)
    for i, ms in ipairs(emberPhases) do
        stages[i] = Put(C.Button(ctx, page, tostring(ms), 55, "secondary", function()
            local keys = Keys()
            Show(keys[i])
        end), 61 * (i - 1), 108)
    end
    Label("Time (ms)", 0, 148)
    slider = Put(C.Slider(ctx, page, 288, 0, 1200, 1, 0, function(v) if not settingSlider then Show(v) end end), 80, 144)
    Label("Intensity", 383, 148)
    local settingIntensity
    local intensity = Put(C.Slider(ctx, page, 138, 0, 100, 1, strength, function(v)
        strength = v
        if held and not settingIntensity then Show(held) end
    end), 464, 144)
    footer = C.Frame(ctx, "Frame", page)
    footer:SetSize(602, 120)
    matrix = C.Frame(ctx, "Frame", page)
    matrix:SetSize(602, 160)
    Put(C.Text(ctx, matrix, "controlLabel", "Straight rims and centerpiece ornament"), 0, 0)
    for i, spec in ipairs(rims) do
        local x, y = (i - 1) % 2 * 308, 26 + math.floor((i - 1) / 2) * 64
        Put(C.Text(ctx, matrix, "supporting", spec.label, "supportText"), x, y)
        local view = D.CreateView(matrix, ctx, { review = true, research = true })
        Put(view.frame, x, y + 22)
        variants[i] = { view = view, spec = spec }
    end
    Configure()
    Put(C.Button(ctx, footer, "Open city search", 155, "secondary", function()
        to = "city"; targets:SetValue(to); Show(Duration(), true)
    end), 0, 0)
    Put(C.Button(ctx, footer, "Close search", 135, "secondary", function() Show(Duration()) end), 164, 0)
    local hideRims = Put(C.Check(ctx, footer, "Hide straight rims", false, function(on)
        noRims = on
        for _, bar in ipairs({ detailBar, hudBar }) do
            bar.style.topRim, bar.style.bottomRim = on and "off" or nil, on and "off" or nil
        end
        Show(held)
    end, false, { plain = true }), 316, 0)
    hideRims:SetWidth(174)
    for i, item in ipairs({ { "kindle", "Shoulder light" }, { "sweep", "Rim flow" }, { "veil", "Veil" },
        { "filament", "Filaments" }, { "resolve", "Resolve glint" } }) do
        local toggle = Put(C.Check(ctx, footer, item[2], true, function(on)
            hiddenLayers[item[1]] = not on or nil
            Show(330)
        end, false, { plain = true }), (i - 1) % 3 * 180, 44 + math.floor((i - 1) / 3) * 32)
        toggle:SetWidth(175)
        toggles[i] = toggle
    end
    Show(Duration())
    return function(pose)
        noRims, emphasizeMatrix = pose.noRims == true, pose.matrix == true
        Configure(pose.bar)
        settingIntensity = true
        intensity:SetValue(100)
        strength, settingIntensity = 100, false
        contentOnly, instant = pose.contentOnly == true, pose.instant == true
        material, dock = pose.material or "tempered", pose.dock or "top"
        from, to, preset, reduced = pose.from or "world", pose.to or "dungeon", pose.preset or "refined", pose.reduced or false
        finish:SetValue(material); orientation:SetValue(dock); fade:SetValue(contentOnly); hideRims:SetValue(noRims)
        sources:SetValue(from); targets:SetValue(to); policies:SetValue(preset); reduce:SetValue(reduced)
        return Show(pose.ms, pose.search, pose.interrupt)
    end, page:GetHeight()
end
