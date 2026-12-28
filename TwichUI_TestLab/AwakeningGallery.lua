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
local phases = { {0, "Rest"}, {120, "Kindle"}, {330, "Reveal"}, {560, "Resolve"}, {850, "Settled"} }
G.poses = {}
for _, phase in ipairs(phases) do
    G.poses[#G.poses + 1] = { page = "Forged Awakening", id = "awakening-" .. phase[1], awakeningPose = { ms = phase[1] } }
end
for _, mode in ipairs({ "world", "city", "dungeon", "raid", "activity" }) do
    G.poses[#G.poses + 1] = { page = "Forged Awakening", id = "awakening-" .. mode .. "-settled", awakeningPose = { to = mode, ms = 850 } }
end
G.poses[#G.poses + 1] = { page = "Forged Awakening", id = "awakening-reduced", awakeningPose = { ms = 330, reduced = true } }
G.poses[#G.poses + 1] = { page = "Forged Awakening", id = "awakening-search", awakeningPose = { to = "city", ms = 850, search = true } }
G.poses[#G.poses + 1] = { page = "Forged Awakening", id = "awakening-interrupted", awakeningPose = { ms = 295, interrupt = true } }

function G.Build(ctx, page)
    local from, to, preset, reduced, strength = "world", "dungeon", "refined", false, 100
    local mask, contentOnly, instant = {}, false, false
    local bar = D.Config.Normalize({ bars = { {
        arrangement = "continuous", presentation = "rail", height = 32, instances = {
            { provider = "adaptive_centerpiece", group = "center", presentation = "centerpiece", width = 510 },
        },
    } } }).bars[1]
    local id = bar.instances[1].id
    local node = bar.instances[1]
    local function Put(f, x, y) f:SetPoint("TOPLEFT", x, -y); return f end
    local specimen = D.CreateView(page, ctx, { review = true })
    local frame = specimen.frame
    Put(frame, 0, 183); frame:SetSize(622, D.Layout.Height(bar))
    specimen:SetDock("top")
    specimen:SetSamples({ [id] = D.Adaptive.Preview(node, from) })
    specimen:SetBar(bar); frame:Show()
    local caption = Put(C.Text(ctx, page, "supporting", "Simulated context · production centerpiece", "supportText"), 0, 245)
    local function Show(ms, search, interrupt)
        local cell = specimen:Find(id)
        if not cell then return end
        local source = D.Adaptive.Preview(node, from)
        local target = D.Adaptive.Preview(node, to)
        if from == to then source = D.Adaptive.Preview(node, to == "world" and "city" or "world") end
        local policy = R.Experience.Compose("databars", preset, reduced or R.Experience.Reduced())
        cell:CloseInteractions()
        cell:ReviewAwakening(source, target, { contentOnly = contentOnly and not ms, instant = instant or reduced, at = ms and ms / 1000, policy = policy, without = mask, intensity = strength / 100 })
        if interrupt then cell:Wake(D.Adaptive.Preview(node, "raid")) end
        if search then cell:Review("inlineSearch") end
        frame.awakeningReview = function()
            local data = cell.sample and cell.sample.data
            return cell.awakeningPhase, data and data.context, cell.inlineSearch == true, cell.awakening ~= nil
        end
        caption:SetText(interrupt and "Interrupted preview · raid reading takes over"
            or ms and ("Simulated contexts · %d ms%s"):format(ms, reduced and " · reduced motion" or "")
            or contentOnly and (instant and "HUD · instant" or "HUD · reading transition")
            or "Experimental Awakening · simulated contexts")
        return frame, cell
    end
    local function Menu(label, options, value, change, x)
        Put(C.Text(ctx, page, "controlLabel", label), x, 0)
        return Put(C.Dropdown(ctx, page, 160, options, value, function(v) change(v); Show() end), x, 24)
    end
    local sources = Menu("From", contexts, from, function(v) from = v end, 0)
    local targets = Menu("To", contexts, to, function(v) to = v end, 174)
    local policies = Menu("Policy", { {value="competitive",label="Competitive"}, {value="refined",label="Refined"},
        {value="cinematic",label="Cinematic"} }, preset, function(v) preset = v end, 348)
    Put(C.Text(ctx, page, "supporting", "Intensity"), 0, 73)
    Put(C.Slider(ctx, page, 108, 0, 100, 1, strength, function(v) strength = v end), 63, 71)
    local reduce = Put(C.Check(ctx, page, "Reduced motion", false, function(v) reduced = v; Show() end,
        false, { plain = true }), 190, 65)
    reduce:SetWidth(148)
    local paused = false
    local pause = Put(C.Button(ctx, page, "Pause", 76, "secondary", function()
        paused = not paused
        local cell = specimen:Find(id)
        if cell then cell:PauseAwakening(paused) end
    end), 454, 65)
    Put(C.Button(ctx, page, "Replay", 100, "secondary", function()
        paused = false
        pause:SetLabel("Pause")
        Show()
    end), 348, 65)
    pause:HookScript("OnClick", function(self) self:SetLabel(paused and "Resume" or "Pause") end)
    for i, phase in ipairs(phases) do
        Put(C.Button(ctx, page, phase[2], 92, "secondary", function() Show(phase[1]) end), 102 * (i - 1), 111)
    end
    Put(C.Text(ctx, page, "controlLabel", "Effect layers"), 0, 281)
    for i, item in ipairs({ { "kindle", "Shoulder light" }, { "sweep", "Rim flow" }, { "veil", "Veil" },
        { "filament", "Filaments" }, { "resolve", "Resolve glint" } }) do
        local toggle = Put(C.Check(ctx, page, item[2], true, function(on) mask[item[1]] = not on or nil; Show(330) end,
            false, { plain = true }), ((i - 1) % 3) * 170, 306 + math.floor((i - 1) / 3) * 32)
        toggle:SetWidth(162)
    end
    Put(C.Button(ctx, page, "Open city search", 148, "secondary", function() to = "city"; targets:SetValue(to); Show(850, true) end), 0, 379)
    Put(C.Button(ctx, page, "Close city search", 148, "secondary", function() Show(850) end), 160, 379)
    local hud = Put(C.Check(ctx, page, "Use HUD transition on replay", false, function(on)
        contentOnly = on
        Show()
    end, false, { plain = true }), 320, 379)
    hud:SetWidth(260)
    return function(pose)
        contentOnly, instant = pose.contentOnly == true, pose.instant == true
        hud:SetValue(contentOnly)
        from, to, preset, reduced = pose.from or "world", pose.to or "dungeon", pose.preset or "refined", pose.reduced or false
        sources:SetValue(from); targets:SetValue(to); policies:SetValue(preset); reduce:SetValue(reduced)
        return Show(pose.ms, pose.search, pose.interrupt)
    end, 432
end
