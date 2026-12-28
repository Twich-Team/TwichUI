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
local phases = { 0, 100, 170, 230, 290, 345, 420, 560, 680, 850 }
G.poses = {}
local function Pose(id, pose)
    G.poses[#G.poses + 1] = { page = "Forged Awakening", id = "awakening-" .. id, awakeningPose = pose }
end
for _, ms in ipairs(phases) do Pose(ms, { ms = ms }) end
for _, option in ipairs(contexts) do
    Pose(option.value .. "-settled", { to = option.value, ms = 850 })
end
Pose("bottom", { ms = 345, dock = "bottom", to = "raid" })
Pose("bronze", { ms = 330, material = "bronze" })
Pose("reduced", { ms = 345, reduced = true })
Pose("search", { to = "city", ms = 850, search = true })
Pose("interrupted", { ms = 295, interrupt = true })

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
    local material, dock, paused, contentOnly, instant = "obsidian", "top", false, false, false
    local function Put(f, x, y) f:SetPoint("TOPLEFT", x, -y); return f end
    local function Label(text, x, y) return Put(C.Text(ctx, page, "supporting", text, "supportText"), x, y) end
    local function View(y)
        local view = D.CreateView(page, ctx, { review = true })
        Put(view.frame, 0, y)
        return view
    end
    local detail, hud, comparison = View(192), View(295), View(367)
    local caption, hudLabel, compareLabel = Label("", 0, 169), Label("", 0, 270), Label("", 0, 344)
    local pause, slider, settingSlider
    local hiddenLayers, toggles = {}, {}
    local hudBar, detailBar, alternate, footer
    local function Reflow()
        local extra = math.max(0, D.Layout.Height(hudBar) - 40)
        compareLabel:ClearAllPoints()
        comparison.frame:ClearAllPoints()
        Put(compareLabel, 0, 344 + extra)
        Put(comparison.frame, 0, 367 + extra)
        footer:ClearAllPoints()
        Put(footer, 0, 426 + 2 * extra)
        page:SetHeight(546 + 2 * extra)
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
        detailBar = Sample(48, 504)
        detailBar.instances[1].style.fontSize = 19
        detailBar.instances[1].style.iconSize = 24
        if footer then Reflow() end
    end
    Configure()
    local function Prepare(view, bar, finish, sample)
        bar.railMaterial = finish
        view.frame:SetSize(602, D.Layout.Height(bar))
        view:SetDock(dock, 0, true)
        view:SetReviewBar(bar, { [bar.instances[1].id] = sample })
        view.frame:Show()
        return view:Find(bar.instances[1].id)
    end
    local function Show(ms, search, interrupt)
        paused = false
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
            local cell = Prepare(view, bar, material, target)
            if not cell then return end
            cell:CloseInteractions()
            cell:ReviewAwakening(source, target, {
                contentOnly = contentOnly and not ms, instant = instant or reduced,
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
        local other = material == "obsidian" and "bronze" or "obsidian"
        Prepare(comparison, alternate, other, D.Adaptive.Preview(alternate.instances[1], to))
        if not cell then return end
        if search then cell:Review("inlineSearch") end
        detail.frame.awakeningReview = function()
            local data = cell.sample and cell.sample.data
            return cell.awakeningPhase, data and data.context, cell.inlineSearch == true, cell.awakening ~= nil,
                cell.centerSurface and cell.centerSurface:Details()
        end
        local status = interrupt and "Interrupted · raid" or policy.reduced and "Reduced motion"
            or (not policy.decorative or policy.illumination <= 0) and "Decoration off" or ms and (ms .. " ms")
            or contentOnly and (instant and "Instant" or "Reading fade")
            or material == "obsidian" and "Forged Awakening II" or "Forged Awakening"
        caption:SetText("Enlarged detail  ·  " .. status)
        hudLabel:SetText("HUD size  ·  " .. (material == "obsidian" and "Obsidian Forge" or "Forged bronze"))
        compareLabel:SetText("At rest  ·  " .. (other == "obsidian" and "Obsidian Forge" or "Forged bronze"))
        return detail.frame, cell
    end
    local function Menu(label, options, value, change, x, w)
        Put(C.Text(ctx, page, "controlLabel", label), x, 0)
        return Put(C.Dropdown(ctx, page, w, options, value, function(v) change(v); Show() end), x, 24)
    end
    local finish = Menu("Material", { {value="obsidian",label="Obsidian Forge"}, {value="bronze",label="Forged bronze"} },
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
    for i, ms in ipairs(phases) do
        Put(C.Button(ctx, page, tostring(ms), 55, "secondary", function() Show(ms) end), 61 * (i - 1), 108)
    end
    Label("Time (ms)", 0, 148)
    slider = Put(C.Slider(ctx, page, 288, 0, 850, 5, 0, function(v) if not settingSlider then Show(v) end end), 80, 144)
    Label("Intensity", 383, 148)
    local intensity = Put(C.Slider(ctx, page, 138, 0, 100, 1, strength, function(v) strength = v end), 464, 144)
    footer = C.Frame(ctx, "Frame", page)
    footer:SetSize(602, 120)
    Reflow()
    Put(C.Button(ctx, footer, "Open city search", 155, "secondary", function()
        to = "city"; targets:SetValue(to); Show(850, true)
    end), 0, 0)
    Put(C.Button(ctx, footer, "Close search", 135, "secondary", function() Show(850) end), 164, 0)
    for i, item in ipairs({ { "kindle", "Shoulder light" }, { "sweep", "Rim flow" }, { "veil", "Veil" },
        { "filament", "Filaments" }, { "resolve", "Resolve glint" } }) do
        local toggle = Put(C.Check(ctx, footer, item[2], true, function(on)
            hiddenLayers[item[1]] = not on or nil
            Show(330)
        end, false, { plain = true }), (i - 1) % 3 * 180, 44 + math.floor((i - 1) / 3) * 32)
        toggle:SetWidth(175)
        toggles[i] = toggle
    end
    Show(850)
    return function(pose)
        Configure(pose.bar)
        strength = 100
        intensity:SetValue(strength)
        contentOnly, instant = pose.contentOnly == true, pose.instant == true
        material, dock = pose.material or "obsidian", pose.dock or "top"
        from, to, preset, reduced = pose.from or "world", pose.to or "dungeon", pose.preset or "refined", pose.reduced or false
        finish:SetValue(material); orientation:SetValue(dock); fade:SetValue(contentOnly)
        sources:SetValue(from); targets:SetValue(to); policies:SetValue(preset); reduce:SetValue(reduced)
        return Show(pose.ms, pose.search, pose.interrupt)
    end, page:GetHeight()
end
