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

local tabs = { {"Dark", "dark"}, {"Bright", "bright"}, {"Compact", "compact"},
    {"Progress", "ribbons"}, {"Glyphs", "glyphs"} }
local glyphs = { "clock", "latency", "fps", "coins", "bags", "durability", "location", "dungeon",
    "reputation", "hearth", "xp", "currency", "mail", "social", "micromenu", "launcher" }
local sizes = { 14, 16, 20, 24 }
Review.poses = {}
for _, mode in ipairs(tabs) do
    Review.poses[#Review.poses + 1] = { page = "Instruments", id = "material-lab-" .. mode[2], databar = mode[2] }
end

local function GlyphFact(t, key, provider, info)
    t:Fact(key .. ".provider", provider)
    t:Fact(key .. ".asset", info.key or "none")
    t:Fact(key .. ".texture", tostring(info.path):sub(-60))
    t:Fact(key .. ".draw", ("%s %.2fpx %s %s"):format(info.variant or "none", info.pixels, info.reason or "none", info.tint))
end

local function SurfaceFacts(t, key, frame, info)
    if not info or not info.material then return end
    local w = (frame.w - 2 * info.inset) * info.ppu
    local h = (frame.h - 2 * info.inset) * info.ppu
    t:Fact(key .. ".material", info.material)
    t:Fact(key .. ".materialPath", tostring(info.materialPath):sub(-60))
    t:Fact(key .. ".rim", info.trim)
    t:Fact(key .. ".rimPath", tostring(info.path):sub(-60))
    t:Fact(key .. ".tint", info.tint)
    if info.shadePath then t:Fact(key .. ".shadePath", tostring(info.shadePath):sub(-60)) end
    t:Fact(key .. ".uv.source", info.uvSource)
    t:Fact(key .. ".px.uv", ("%.2fx%.2f %.5fx%.5f"):format(w,h,info.repeatsX,info.repeatsY))
    t:Fact(key .. ".cap.lip.px", ("%.2f %.2f"):format(info.cap * info.ppu, (info.lip or 0) * info.ppu))
    t:Check(math.abs(info.repeatsX * 128 - w) < .1 and math.abs(info.repeatsY * 128 - h) < .1,
        "constant material density across both axes")
    if not info.trim then return end
    if info.lip then
        t:Check(info.cap == 0 and info.lip * info.ppu <= 3.01, "flat rail with thin lower lip")
    else
        t:Check(info.cap * info.ppu >= 5.99 and info.cap * info.ppu <= 9.01
            and math.abs(info.cap - info.rightCap) * info.ppu < .05 and info.center > 0, "fixed nine-slice corners")
    end
end

local function Sheet(ctx, stage)
    local sheet = C.Frame(ctx, "Frame", stage)
    sheet:SetAllPoints(stage)
    local cells = {}
    for i, name in ipairs(glyphs) do
        local label = C.Text(ctx, sheet, "supporting", name, "bodyText")
        local row = { label = label }
        cells[i] = row
        for j in ipairs(sizes) do row[j] = sheet:CreateTexture(nil, "ARTWORK") end
    end
    function sheet:Layout()
        local ppu, width = R.DesignTheme.PixelsPerUnit(stage), stage:GetWidth() / 4
        for i, row in ipairs(cells) do
            local x, y = ((i-1)%4 + .5) * width, 44 + math.floor((i-1)/4)*59
            row.label:ClearAllPoints()
            row.label:SetPoint("CENTER", stage, "TOPLEFT", x, -y)
            for j, px in ipairs(sizes) do
                local icon = row[j]
                icon:ClearAllPoints()
                icon:SetPoint("CENTER", stage, "TOPLEFT", x + (j-2.5)*math.min(width/4, 33/ppu), -y-24)
                icon.key, icon.variant = C.PaintInstrumentIcon(ctx, sheet, icon, glyphs[i], px/ppu)
            end
        end
    end
    function sheet:Check(t, prefix)
        for i, row in ipairs(cells) do
            for j, px in ipairs(sizes) do
                local icon = row[j]
                local info = C.InstrumentIconDetails(self, icon, icon.key, icon.variant)
                t:Check(info.variant == "brass" and info.reason == "shown" and math.abs(info.pixels - px) < .1,
                    "brass glyph at target physical size")
                GlyphFact(t, prefix .. "." .. i .. "." .. px, glyphs[i], info)
            end
        end
    end
    return sheet
end

local function Ribbon(provider, amount, y, width)
    local data = { name = "Argent Dawn", rank = "Friendly", level = 24, total = 100, amount = amount }
    return { y = y, width = width, samples = SampleSet({ [provider] = Ready(data) }),
        bar = Bar({ arrangement = "floating", height = 42, presentation = "ribbon",
            instances = { Row(60, provider, "ribbon", {side="center", width=width}) } }) }
end

local function States(y)
    return { y = y, samples = SampleSet({
        ["instrument-71"] = Ready({ lowest = 28, amount = 85, total = 100 }),
        ["instrument-72"] = Ready({ lowest = 8, amount = 73, total = 100 }),
        custom_text = { cue = "ready" },
    }), bar = Bar({ arrangement = "floating", spacing = 14, height = 30, presentation = "instrument",
        instances = {
            Row(70,"durability","instrument",{side="center",width=128}),
            Row(71,"durability","instrument",{side="center",width=128}),
            Row(72,"durability","instrument",{side="center",width=128}),
            Row(73,"custom_text","instrument",{side="center",width=205,text="Hearthstone ready",style={icon="hearth"}}),
        } }) }
end

function Review.Build(ctx, parent)
    local stage = C.Frame(ctx, "Frame", parent)
    stage:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -76)
    stage:SetSize(parent:GetWidth(), 278)
    local backdrop = C.Fill(ctx, stage, "warmIvory", 1, "BORDER")
    C.Material(ctx, stage, "charcoal_panel")
    local title = C.Text(ctx, parent, "sectionTitle", "Forged Instruments  ·  Material Lab", "titleText")
    title:SetPoint("TOPLEFT", parent, "TOPLEFT")
    local hint = C.Text(ctx, stage, "supporting", "", "supportText")
    hint:SetPoint("TOPLEFT", 12, -9)
    local views, buttons = {}, {}
    local layouts, scene, sheet, layoutMs
    local function Layout()
        if not layouts then return end
        local start = debugprofilestop and debugprofilestop()
        if sheet then sheet:SetShown(scene == "glyphs"); if sheet:IsShown() then sheet:Layout() end end
        for i, spec in ipairs(layouts) do
            local view = views[i] or D.CreateView(stage, ctx, { review = true })
            views[i] = view
            view.frame:ClearAllPoints()
            view.frame:SetPoint("TOP", stage, "TOP", 0, -spec.y)
            view.frame:SetSize(math.min(stage:GetWidth(), spec.width or stage:GetWidth()), D.Layout.Height(spec.bar))
            view:SetBar(spec.bar)
            view:SetSamples(spec.samples or resting)
            view.frame:Show()
        end
        for i = #layouts + 1, #views do views[i].frame:Hide() end
        if start then layoutMs = debugprofilestop() - start end
    end
    local function Use(mode)
        ctx:ClosePopovers()
        scene = mode
        local bright = mode == "bright"
        backdrop:SetShown(bright)
        hint:SetTextColor(ctx:Color(bright and "windowBackground" or "supportText"))
        if mode == "glyphs" then
            hint:SetText("Brass glyphs  ·  14, 16, 20 and 24 physical pixels")
            sheet = sheet or Sheet(ctx, stage)
            layouts = {}
        elseif mode == "ribbons" then
            hint:SetText("Inlaid track  ·  Empty, partial and complete")
            layouts = { Ribbon("xp",0,40,420), Ribbon("xp",68,96,554),
                Ribbon("watched_reputation",42,152,554), Ribbon("watched_reputation",100,208,420) }
        elseif mode == "compact" then
            hint:SetText("Combat Lens  ·  Constrained width, changing values and restricted readings")
            layouts = {
                { y = 43, width = 655, bar = D.CombatLens().bars[1] },
                { y = 109, width = 655, bar = D.CombatLens().bars[1], samples = SampleSet({
                    money = Ready({copper=1234567891}), fps = Ready({amount=60}) }) },
                { y = 175, width = 655, bar = D.CombatLens().bars[1], samples = SampleSet({
                    world_latency = {status="restricted"}, durability = Ready({lowest=8,amount=73,total=100}) }) },
            }
        else
            hint:SetText("Combat Lens  ·  Floating instruments  ·  Progress ribbon")
            local dungeon = { name="Ragefire Chasm", killed=2, required=8, time="04:23" }
            layouts = {
                { y = 45, bar = D.CombatLens().bars[1], samples = not bright and SampleSet({dungeon=dungeon}) or resting },
                States(121), Ribbon(bright and "watched_reputation" or "xp", bright and 42 or 68, 194, 540),
            }
        end
        Layout()
        for i, tab in ipairs(tabs) do buttons[i]:SetSelected(mode == tab[2]) end
        return stage
    end
    for i, tab in ipairs(tabs) do
        local mode = tab[2]
        local button = C.Button(ctx, parent, tab[1], 100, "nav", function() Use(mode) end)
        button:SetPoint("TOPLEFT", (i-1)*106, -34)
        buttons[i] = button
    end
    parent:HookScript("OnSizeChanged", function(_, width) stage:SetWidth(width); Layout() end)
    function stage:CheckFixture(t, prefix)
        t:Fact(prefix .. ".effective.scale", stage:GetEffectiveScale())
        t:Fact(prefix .. ".ppu", R.DesignTheme.PixelsPerUnit(stage))
        if layoutMs then t:Fact(prefix .. ".renderer.layout.wall.ms", ("%.2f"):format(layoutMs)) end
        if scene == "glyphs" then sheet:Check(t, prefix); return end
        local clips = 0
        for i, spec in ipairs(layouts) do
            local view, key = views[i], prefix .. "." .. i
            local plan = view:Geometry()
            t:Check(plan and next(plan.nodes) ~= nil, "production instruments visible")
            if plan.shells[1] then SurfaceFacts(t, key, plan.shells[1], view:Surface(1)) end
            for _, node in ipairs(spec.bar.instances) do
                local cell, rect = view:Find(node.id), plan.nodes[node.id]
                t:Check(cell ~= nil, "specimen retained " .. node.provider)
                if cell then
                    local detail = cell:ReviewDetails()
                    local id = key .. "." .. node.id
                    GlyphFact(t, id, detail.dungeon and "dungeon" or node.provider, detail.glyph)
                    SurfaceFacts(t, id, rect, detail.surface)
                    if scene == "dark" or scene == "bright" then
                        t:Check(detail.icon and detail.glyph.variant == "brass", "default brass glyph visible " .. node.provider)
                    end
                    if detail.truncated then clips = clips + 1 end
                    if node.presentation == "centerpiece" then
                        t:Check(math.abs(rect.x + rect.w/2 - view.frame:GetWidth()/2) < .5, "raised chamber centered")
                        t:Check(detail.dungeon == (scene == "dark"), "dungeon or location follows the supplied data")
                    elseif node.presentation == "ribbon" then
                        local amount = spec.samples[node.provider].data.amount
                        t:Check(detail.progress == amount and detail.filled == (amount > 0), "authoritative progress fraction")
                        t:Fact(id .. ".progress", detail.progress)
                        t:Fact(id .. ".fillPath", tostring(detail.fillPath):sub(-60))
                    elseif node.provider == "durability" then
                        t:Check(detail.marker == (node.id == "instrument-71" or node.id == "instrument-72"
                            or scene == "compact" and i == 3), "warning marker follows condition")
                    end
                end
            end
        end
        t:Check(clips == 0, "no clipped values")
        t:Fact(prefix .. ".instrument.clips", clips)
        t:Fact(prefix .. ".specimen.width", views[1].frame:GetWidth())
    end
    Use("dark")
    return Use, 360
end

function Review.Gameplay(t, index, keep)
    local view = D.VisibleHUD()
    local start = TL.Runner.Now()
    t:Fact("databar.scene.source", view and "existing live HUD" or "temporary live subscriptions")
    if not view then
        gameplayView = gameplayView or D.CreateView(UIParent, nil, { hud = true })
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
    t:Fact("databar.scene.readouts.width", view.frame:GetWidth())
    t:Fact("databar.scene.setup.wall.ms", ("%.2f"):format((TL.Runner.Now() - start) * 1000))
    local function Visible() return view.frame:IsVisible() and not InCombatLockdown() end
    local function Check()
        local clips, ready = 0, 0
        local plan = view:Geometry()
        t:Fact("databar.scene.effective.scale", view.frame:GetEffectiveScale())
        t:Fact("databar.scene.ppu", R.DesignTheme.PixelsPerUnit(view.frame))
        if plan.shells[1] then
            t:Fact("databar.scene.rail.width", plan.shells[1].w)
            SurfaceFacts(t, "databar.scene", plan.shells[1], view:Surface(1))
        end
        for id in pairs(plan.nodes) do
            local cell = view:Find(id)
            local details = cell:ReviewDetails()
            GlyphFact(t, "databar." .. id, cell.dungeon and "dungeon" or cell.instance.provider, details.glyph)
            SurfaceFacts(t, "databar." .. id, plan.nodes[id], details.surface)
            if details.truncated then clips = clips + 1 end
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
