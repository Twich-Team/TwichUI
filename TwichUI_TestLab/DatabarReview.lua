-- The gallery uses isolated snapshots. The final scene uses the visible HUD
-- or temporarily subscribes to the same providers without changing ownership.
local R = TwichUI
local TL = R.TestLab
local C, D = R.DesignComponents, R.Databars
local Review = {}
TL.DatabarReview = Review
local gameplayView, layoutView, floatingView
local referenceAnchor, referenceTooltip, referenceMenu

function Review.Available() return D and D.CreateView ~= nil end

local function PersistenceState()
    local hud = D.ReviewHUDState()
    if not hud.profile or not hud.layout or not hud.enabled or not D.VisibleHUD() then return end
    local serialize, checksum = LibStub("LibSerialize"), LibStub("LibDeflate")
    local function Digest(value)
        local bytes = serialize:SerializeEx({ stable = true }, value)
        -- Adler-32 can exceed the client's signed integer format range.
        return ("%d:%.0f"):format(#bytes, checksum:Adler32(bytes))
    end
    return { profile = Digest(hud.profile), layout = Digest(hud.layout), positions = Digest(hud.positions) }
end

local markedThisSession
local function PersistenceResult()
    local before = TwichUITestLabDatabarPersistence
    if type(before) ~= "table" then return false, "Run /tuilab databars mark with your saved HUD visible first." end
    if markedThisSession then return false, "Reload the UI or log in again before checking." end
    local current = PersistenceState()
    if not current then return false, "The saved and enabled HUD is not visible after startup." end
    if current.profile ~= before.profile then return false, "The active profile changed." end
    if current.layout ~= before.layout then return false, "The authored layout changed." end
    if current.positions ~= before.positions then return false, "The saved bar positions changed." end
    return true, "The enabled HUD is visible with its original profile, layout and positions after startup."
end

function Review.Persistence(command)
    if command == "mark" then
        local state = PersistenceState()
        if not state then R.Print("Databars persistence: show an enabled, saved HUD before marking it."); return end
        local settings = R.SettingsCenter
        local workspace = settings and settings.Workspace()
        state.converted = workspace and workspace.DatabarConversion and workspace.DatabarConversion()
        TwichUITestLabDatabarPersistence, markedThisSession = state, true
        R.Print("Databars persistence marked. Run /reload, then /tuilab databars check.")
    else
        local passed, message = PersistenceResult()
        R.Print((passed and "Databars persistence passed: " or "Databars persistence: ") .. message)
    end
end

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
    {"Progress", "ribbons"}, {"Glyphs", "glyphs"}, {"Fonts", "fonts"}, {"Readings", "readings"} }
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
    local ppu, sum = info.ppu, 0
    t:Fact(key .. ".material", info.material)
    t:Fact(key .. ".materialPath", tostring(info.materialPath):sub(-60))
    t:Fact(key .. ".shape", info.kind)
    if info.kind == "connected" then
        t:Fact(key .. ".orientation", info.flat and "flush" or info.flipped and "downward" or "upward")
        t:Fact(key .. ".terminals", info.terminals)
    end
    t:Fact(key .. ".tint", info.tint)
    for i, piece in ipairs(info.pieces) do
        local id = key .. ".part" .. i
        local w, h = piece.width * ppu, piece.height * ppu
        sum = sum + w
        t:Fact(id .. ".rim", piece.rim:match("([^/]+)$"))
        t:Fact(id .. ".tint", piece.tint)
        t:Fact(id .. ".texture", tostring(piece.path):sub(-60))
        t:Fact(id .. ".mask", piece.masked and ("attached " .. tostring(piece.maskCount or "unreported")) or "body fallback")
        t:Fact(id .. ".px", ("%.2fx%.2f"):format(w,h))
        if piece.masked and piece.maskCount then t:Check(piece.maskCount == 1, "one material mask per part") end
        if piece.u then
            t:Fact(id .. ".uv", ("%.5fx%.5f %s"):format(piece.u,piece.v,piece.readback and "readback" or "requested"))
            t:Check(math.abs(piece.u * 128 - w) < .1 and math.abs(piece.v * 128 - piece.grainHeight * ppu) < .1,
                "constant material density across both axes")
        end
        if not info.flipped and piece.tint ~= "unavailable" and not piece.rim:find("neutral") then
            t:Check(piece.tint == "1.00,1.00,1.00", "authored metal receives white")
        end
        t:Check(math.abs(piece.height - frame.h) * ppu < .1, "common baseline height")
    end
    t:Check(math.abs(sum - frame.w * ppu) < .1, "complete housing width")
    if info.kind == "rail" then return end
    local straight = info.kind == "connected" and info.terminals ~= "decorative"
    if straight then
        t:Check(info.cap == 0 and info.rightCap == 0 and info.pieces[1].name == "connected_wing"
            and info.pieces[#info.pieces].name == "connected_wing", "straight wing artwork reaches both ends")
    else
        local ratio = info.kind == "connected" and .75 or info.kind == "ribbon" and .82 or .72
        t:Check(math.abs(info.cap * ppu - frame.h * ppu * ratio) <= .51
            and math.abs(info.cap - info.rightCap) * ppu < .1 and info.center > 0, "fixed authored terminals")
    end
    if info.kind == "connected" and not info.flat then
        local left, right = info.pieces[straight and 2 or 3], info.pieces[straight and 4 or 5]
        t:Check(#info.pieces == (straight and 5 or 7) and math.abs((left.width - frame.h * 187/140) * ppu) <= .51
            and math.abs((right.width - frame.h * 184/140) * ppu) <= .51, "integrated shoulders")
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
                t:Check(info.variant == "gold" and info.reason == "shown" and math.abs(info.pixels - px) < .1,
                    "gold glyph at target physical size")
                GlyphFact(t, prefix .. "." .. i .. "." .. px, glyphs[i], info)
            end
        end
    end
    return sheet
end

local function Ribbon(provider, amount, y, width)
    local data = { name = "Argent Dawn", rank = "Friendly", level = 24, total = 100, amount = amount }
    return { y = y, width = width, samples = SampleSet({ [provider] = Ready(data) }),
        bar = Bar({ arrangement = "floating", height = 46, presentation = "ribbon",
            instances = { Row(60, provider, "ribbon", {side="center", width=width}) } }) }
end

local function States(y)
    return { y = y, samples = SampleSet({
        ["instrument-71"] = Ready({ lowest = 28, amount = 85, total = 100 }),
        ["instrument-72"] = Ready({ lowest = 8, amount = 73, total = 100 }),
        custom_text = { cue = "ready" },
    }), bar = Bar({ arrangement = "floating", spacing = 14, height = 34, presentation = "instrument",
        instances = {
            Row(70,"durability","instrument",{side="center",width=128}),
            Row(71,"durability","instrument",{side="center",width=128}),
            Row(72,"durability","instrument",{side="center",width=128}),
            Row(73,"custom_text","instrument",{side="center",width=205,text="Ready preview",style={icon="hearth"}}),
        } }) }
end

local function CompareFont(id, font, y)
    local items = {}
    for i, provider in ipairs({ "money", "zone", "durability" }) do
        items[i] = Row(id+i, provider, "instrument", {side="center", width=174})
    end
    return { y=y, samples=resting, bar=Bar({arrangement="floating", height=34, spacing=14,
        style={font=font, fontSize=15}, instances=items}) }
end

local cooldowns = { learned = { { id = 171, name = "Alchemy", icon = 136240, skill = 300, maximum = 300, cooldowns = {
    { id = 17187, name = "Transmute: Arcanite", status = "Cooling", value = "3d 19h", progress = 26,
        availableAt = (GetServerTime and D.Number(GetServerTime()) or 1798473600) + 329580 },
    { id = 11479, name = "Transmute: Iron to Gold", status = "Ready", value = "Ready", progress = 100 },
    { id = 17559, name = "Transmute: Air to Fire", status = "Unknown", value = "Unknown" },
} } } }

local function RefinementRow(y, instances, samples)
    return { y = y, bar = Bar({ presentation = "bare", height = 26, spacing = 16, instances = instances }), samples = samples }
end
local function RefinementLayouts()
    local rep = { name = "Argent Dawn", rank = "Revered", amount = 12000, total = 21000 }
    local profession = D.Professions and D.Professions()[1]
    return {
        RefinementRow(54, {
            { provider = "profession", professionID = 171, recipeID = 17187, progressBar = "on", group = "center" },
            { provider = "profession", professionID = 171, recipeID = 11479, recipeStatus = "off",
                recipeName = "off", recipeReady = "on", group = "center" },
        }, { profession = Ready(cooldowns) }),
        RefinementRow(108, {
            { provider = "watched_reputation", reputationDisplay = "text", group = "center" },
            { provider = "watched_reputation", reputationDisplay = "bar", progressWidth = 94, group = "center" },
            { provider = "watched_reputation", reputationDisplay = "combined", reputationName = "off",
                reputationRank = "off", reputationIcon = "off", progressText = "inside", group = "center" },
        }, { watched_reputation = Ready(rep) }),
        RefinementRow(180, {
            { provider = "profession", professionID = profession and profession.id, group = "center" },
            { provider = "watched_reputation", reputationDisplay = "combined", group = "center" },
        }, false),
    }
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
    local states = C.Text(ctx, stage, "supporting", "Gold interaction  ·  Hover, pressed and reset", "supportText")
    states:SetPoint("TOPLEFT", 12, -155)
    local liveLabel = C.Text(ctx, stage, "supporting", "Live profession and watched faction", "supportText")
    liveLabel:SetPoint("TOPLEFT", 12, -151)
    local views, buttons = {}, {}
    local layouts, scene, sheet, layoutMs
    local function Layout()
        if not layouts then return end
        local start = debugprofilestop and debugprofilestop()
        if sheet then sheet:SetShown(scene == "glyphs"); if sheet:IsShown() then sheet:Layout() end end
        for i, spec in ipairs(layouts) do
            local view = views[i] or D.CreateView(stage, ctx, { review = true, livePreview = true })
            views[i] = view
            view.frame:ClearAllPoints()
            view.frame:SetPoint("TOP", stage, "TOP", 0, -spec.y)
            view.frame:SetSize(math.min(stage:GetWidth(), spec.width or stage:GetWidth()), D.Layout.Height(spec.bar))
            view:SetBar(spec.bar)
            if spec.samples == false then view:SetSamples(nil)
            else view:SetSamples(spec.samples or resting, true) end
            view.frame:Show()
        end
        for i = #layouts + 1, #views do views[i].frame:Hide() end
        if start then layoutMs = debugprofilestop() - start end
    end
    local function Use(mode)
        ctx:ClosePopovers()
        scene = mode
        states:SetShown(mode == "fonts")
        liveLabel:SetShown(mode == "readings")
        local bright = mode == "bright"
        backdrop:SetShown(bright)
        hint:SetTextColor(ctx:Color(bright and "windowBackground" or "supportText"))
        if mode == "glyphs" then
            hint:SetText("Gold glyphs  ·  14, 16, 20 and 24 physical pixels")
            sheet = sheet or Sheet(ctx, stage)
            layouts = {}
        elseif mode == "fonts" then
            hint:SetText("Source Sans 3 Semibold above  ·  Alegreya Semibold below  ·  Both at 15")
            local interactions = {}
            for i, state in ipairs({ "hover", "pressed", "rest" }) do
                interactions["instrument-" .. (100+i)] = {status="ready", data=resting.money.data, interaction=state}
            end
            layouts = { CompareFont(80, "bodySemibold", 48), CompareFont(90, "headingSemibold", 104),
                { y=186, samples=interactions, bar=Bar({arrangement="floating", height=34, spacing=14,
                    instances={Row(101,"money","instrument",{side="center",width=174}),
                        Row(102,"money","instrument",{side="center",width=174}),
                        Row(103,"money","instrument",{side="center",width=174})}}) } }
        elseif mode == "readings" then
            hint:SetText("Sample cooldowns and reputation at gameplay scale")
            layouts = RefinementLayouts()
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
    local tabWidths, tabX = { 62, 74, 102, 104, 76, 66, 104 }, 0
    for i, tab in ipairs(tabs) do
        local mode, width = tab[2], tabWidths[i]
        local button = C.Button(ctx, parent, tab[1], width, "nav", function() Use(mode) end)
        button:SetPoint("TOPLEFT", tabX, -34)
        tabX = tabX + width + 6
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
                    t:Fact(id .. ".light", ("%.2fpx %.3f"):format(detail.glowPixels, detail.glow))
                    t:Fact(id .. ".font", tostring(detail.font):sub(-60))
                    t:Fact(id .. ".font.px", ("%.2f"):format(detail.fontSize * R.DesignTheme.PixelsPerUnit(stage)))
                    if scene == "fonts" and i == 3 then
                        t:Check(detail.hover == (node.id == "instrument-101") and detail.pressed == (node.id == "instrument-102"),
                            "hover, press and reset follow the production interaction")
                    end
                    if scene == "dark" or scene == "bright" then
                        t:Check(detail.icon and detail.glyph.variant == "gold", "default gold glyph visible " .. node.provider)
                    end
                    if detail.truncated then clips = clips + 1 end
                    if node.presentation == "centerpiece" then
                        t:Check(math.abs(rect.x + rect.w/2 - view.frame:GetWidth()/2) < .5, "raised chamber centered")
                        t:Check(detail.dungeon == (scene == "dark"), "dungeon or location follows the supplied data")
                    elseif node.presentation == "ribbon" then
                        local amount = spec.samples[node.provider].data.amount
                        t:Check(detail.progress == amount and detail.filled == (amount > 0), "authoritative progress fraction")
                        if detail.track then
                            local track = detail.track
                            t:Fact(id .. ".fill", ("%.3f of %.3f"):format(track.fillEndpoint, track.interiorWidth))
                            t:Check(math.abs(track.fillEndpoint - track.interiorWidth * amount / 100) < .1,
                                "satin fill follows the native value")
                        end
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

local gameplayPoses = {
    { dock = "top" }, { dock = "bottom" }, {}, { dock = "top", interaction = "tooltip", id = "instrument-6" },
}
local interactionPoses = {
    { dock = "top", interaction = "tooltip", id = "instrument-8", name = "gold-tooltip" },
    { dock = "bottom", interaction = "menu", id = "instrument-8", name = "gold-popover" },
    { dock = "top", interaction = "tooltip", id = "instrument-7", name = "durability-tooltip" },
    { dock = "bottom", interaction = "menu", id = "instrument-7", name = "durability-popover" },
    { dock = "top", interaction = "tooltip", id = "instrument-2", name = "performance-clock-tooltip" },
    { dock = "bottom", interaction = "menu", id = "instrument-3", name = "performance-clock-popover" },
    { interaction = "menu", id = "instrument-10", name = "quick-access", quickAccess = true, actionHover = "adventure" },
}

local providerPoses = {
    { dock = "bottom", interaction = "menu", id = "instrument-6", name = "bags-popover", actionHover = "bags" },
    { dock = "top", interaction = "tooltip", id = "instrument-8", name = "experience-tooltip", provider = "xp" },
    { interaction = "tooltip", id = "instrument-8", name = "reputation-tooltip", provider = "watched_reputation" },
    { dock = "top", interaction = "menu", id = "instrument-5", name = "location-popover", plainLocation = true },
    { interaction = "menu", id = "instrument-8", name = "item-popover", provider = "item_quantity", itemID = 6948 },
    { interaction = "tooltip", id = "instrument-8", name = "travel-tooltip", provider = "hearthstone" },
    { interaction = "menu", id = "instrument-8", name = "friends-popover", provider = "friends" },
    { interaction = "tooltip", id = "instrument-8", name = "mail-tooltip", provider = "mail" },
    { interaction = "menu", id = "instrument-8", name = "launcher-popover", provider = "module_launcher", destination = "designer" },
}

local instrumentPoses = {
    interactionPoses[1], interactionPoses[3], providerPoses[1], interactionPoses[5],
    { dock = "bottom", interaction = "menu", id = "instrument-2", name = "performance-memory", provider = "fps" },
    { dock = "top", interaction = "tooltip", id = "instrument-9", name = "clock" },
    providerPoses[2], providerPoses[3], providerPoses[4], providerPoses[5], providerPoses[6], providerPoses[7],
    { interaction = "tooltip", id = "instrument-8", name = "profession", provider = "profession" },
    { interaction = "tooltip", id = "instrument-8", name = "currency", provider = "currency" },
    { interaction = "tooltip", id = "instrument-8", name = "external-broker", provider = "external_broker" },
    providerPoses[8],
    { interaction = "tooltip", id = "instrument-8", name = "mail-present-example", provider = "mail",
        example = Ready({ pending = true, senders = { "Sample sender" } }) },
    { interaction = "tooltip", id = "instrument-8", name = "mail-empty-example", provider = "mail",
        example = Ready({ pending = false }) },
    providerPoses[9], interactionPoses[7],
    { dock = "top", interaction = "menu", id = "instrument-10", name = "micro-menu-customized",
        quickAccess = true, customizedMenu = true, actionHover = "unlock" },
}

local statePoses = {}
local function SamplePose(name, provider, sample, fields, interaction)
    statePoses[#statePoses + 1] = { interaction = interaction or "tooltip", id = "instrument-8",
        name = name, provider = provider, example = Ready(sample), fields = fields }
    return statePoses[#statePoses]
end
for _, pair in ipairs({ { 71, "below" }, { 150, "near" }, { 165, "at" } }) do
    local count, label = pair[1], pair[2]
    SamplePose("currency-" .. label .. "-cap", "currency",
        { name = "Tarnished Undermine Real", amount = count, cap = 165, capAmount = count, icon = 133799 },
        { format = "compact" }).cue = count == 165 and "critical" or count >= 150 and "warning" or "none"
end
local faction = { name = "Durotar Supply and Logistics", rank = "Honored", amount = 900, total = 12000 }
SamplePose("reputation-percent-only", "watched_reputation", faction,
    { width = false, display = "text", reputationName = "off", reputationRank = "off" }).expectedText = "7%"
SamplePose("reputation-progress-and-standing", "watched_reputation", faction,
    { width = 238, reputationAmount = "on" })
SamplePose("reputation-bar-only", "watched_reputation", faction,
    { width = false, reputationDisplay = "bar", progressWidth = 94 })
SamplePose("reputation-combined-inside", "watched_reputation",
    { name = "Argent Dawn", rank = "Revered", amount = 12000, total = 21000 },
    { width = false, reputationDisplay = "combined", reputationName = "off", reputationRank = "off",
        progressText = "inside", progressWidth = 108, reputationIcon = "off", progressTrack = "off",
        style = { fill = "gilded_enamel" } })
local learned = { learned = { { id = 197, name = "Tailoring", icon = 136249, skill = 251, maximum = 300 } } }
SamplePose("profession-forged", "profession", learned, { professionID = 197 })
SamplePose("profession-native", "profession", learned, { professionID = 197, professionIconMode = "native" })
SamplePose("profession-cooldown-progress", "profession", cooldowns,
    { width = false, professionID = 171, recipeID = 17187, progressBar = "on",
        professionName = "off", professionSkill = "off", professionMaximum = "off", recipeName = "off" })
SamplePose("profession-ready-indicator", "profession", cooldowns,
    { width = false, professionID = 171, recipeID = 11479, recipeName = "off", recipeStatus = "off", recipeReady = "on" })
SamplePose("profession-cooldown-tooltip-only", "profession", cooldowns,
    { width = false, professionID = 171, recipeID = 17187, professionCooldown = "off" })
SamplePose("profession-exact-availability", "profession", cooldowns,
    { width = false, professionID = 171, recipeID = 17187, recipeName = "off", recipeAvailability = "on",
        professionName = "off", professionSkill = "off", professionMaximum = "off", professionIcon = "off" })
statePoses[#statePoses + 1] = { interaction = "tooltip", id = "instrument-8", name = "profession-live",
    provider = "profession", fields = { width = false } }
statePoses[#statePoses + 1] = { interaction = "tooltip", id = "instrument-8", name = "reputation-live",
    provider = "watched_reputation", fields = { width = false, reputationDisplay = "combined" } }
SamplePose("hearthstone-cooldown", "hearthstone", { name = "Hearthstone", destination = "Undercity", remaining = 127, icon = 134414 })
SamplePose("hearthstone-ready", "hearthstone", { name = "Hearthstone", destination = "Undercity", remaining = 0, icon = 134414 })
SamplePose("item-click-options", "item_quantity", { name = "Review consumable", amount = 5, icon = 134829 },
    { leftClick = "item", rightClick = "use_item", itemID = 118 }, "menu")
SamplePose("full-bag-candidate", "bags", { amount = 80, total = 80, free = 0 }, { freeSlot = "on" }, "menu").proposal = {
    item = { count = 5, facts = { name = "Review grey junk" } }, estimated = 125,
}
local function KnownCurrency()
    local api = C_CurrencyInfo
    if not (api and api.GetCurrencyListSize and api.GetCurrencyListInfo) then return end
    local preferred = { ["Tarnished Undermine Real"] = true, ["Honor Points"] = true, ["Merchant's Favor"] = true }
    local fallback
    for index = 1, D.Whole(api.GetCurrencyListSize(), 0, 10000) or 0 do
        local info = api.GetCurrencyListInfo(index)
        if D.PlainTable(info) and D.Readable(info.isHeader) and not info.isHeader then
            local id = D.Whole(info.currencyID, 1, 2147483647)
            if not id and api.GetCurrencyListLink and api.GetCurrencyIDFromLink then
                local link = api.GetCurrencyListLink(index)
                if D.Readable(link) and type(link) == "string" then id = D.Whole(api.GetCurrencyIDFromLink(link), 1, 2147483647) end
            end
            if id then
                if D.Readable(info.name) and preferred[info.name] then return id end
                fallback = fallback or id
            end
        end
    end
    return fallback
end

local function LayoutNode(id, provider, width, anchor, cluster, group, presentation)
    return { id = "instrument-" .. id, provider = provider, width = width, anchor = anchor, cluster = cluster,
        group = group, presentation = presentation, display = "text" }
end

local function LayoutBar(placement, instances, options)
    local bar = { id = "bar-90", name = "Layout review", arrangement = "continuous", height = 26,
        placement = placement, fullWidth = true, safeArea = "full", instances = instances, spacing = 6 }
    for key, value in pairs(options or {}) do bar[key] = value end
    return Bar(bar)
end

function Review.LayoutFixtures()
    local edge = LayoutBar("anchored", {
        LayoutNode(90, "local_clock", 116, 0), LayoutNode(91, "zone", 290, 50, nil, "center", "centerpiece"),
        LayoutNode(92, "money", 154, 100),
    })
    local flex = LayoutNode(96, "spacer", 16)
    flex.flexible = true
    local flow = LayoutBar("flow", {
        LayoutNode(93, "local_clock", 100), LayoutNode(94, "spacer", 44), LayoutNode(95, "fps", 100), flex,
        LayoutNode(97, "bags", 112), LayoutNode(98, "durability", 94), LayoutNode(99, "money", 150),
    }, { presentation = "bare" })
    local asymmetric = LayoutBar("anchored", {
        LayoutNode(90, "local_clock", 110, nil, 1), LayoutNode(91, "world_latency", 92, nil, 1),
        LayoutNode(92, "separator", 7, nil, 1), LayoutNode(93, "fps", 96, nil, 1),
        LayoutNode(94, "zone", 245, nil, nil, "center", "centerpiece"), LayoutNode(95, "server_clock", 94, nil, nil, "center"),
        LayoutNode(96, "bags", 100, nil, 2), LayoutNode(97, "durability", 94, nil, 2),
        LayoutNode(98, "money", 134, 100),
    }, { centerAnchor = 53, clusters = { [1] = { anchor = 4, alignment = "start" },
        [2] = { anchor = 83, alignment = "finish" } } })
    local vertical = LayoutBar("anchored", {
        LayoutNode(90, "bags", nil, 0), LayoutNode(91, "durability", nil, 100),
    }, { fullWidth = false, arrangement = "floating", orientation = "vertical", presentation = "instrument", width = 184 })
    return {
        { "rail-edge-to-edge", edge },
        { "fixed-and-flexible-spacers", flow },
        { "asymmetric-clusters-current-width", asymmetric },
        { "asymmetric-clusters-1080-layout", asymmetric, 1920 },
        { "floating-and-vertical", vertical, nil, true },
        { "flush-top-dock", edge, nil, nil, "top" },
        { "flush-bottom-dock", edge, nil, nil, "bottom" },
    }
end

local function LayoutPose(t, index, view, pose)
    local label, bar, physicalWidth, companion, dock = unpack(pose, 1, 5)
    local screen = UIParent:GetWidth()
    local actual = GetPhysicalScreenSize and GetPhysicalScreenSize() or screen
    local target = physicalWidth and math.min(screen, screen * physicalWidth / actual) or screen
    local width = bar.fullWidth and target or bar.width
    if dock then
        bar = Bar(bar)
        bar.dock, bar.dockOffset = dock, 0
        D.PlaceHUDView(view, bar, 1)
    else
        view.frame:ClearAllPoints()
        view.frame:SetPoint("TOP", UIParent, "TOP", companion and -130 or 0, -UIParent:GetHeight() * .23)
        view.frame:SetSize(width, D.Layout.Height(bar))
        view:SetDock(nil)
    end
    view:SetBar(bar)
    view.frame:Show()
    local other
    if companion then
        floatingView = floatingView or D.CreateView(UIParent, nil, { capture = true })
        other = floatingView
        other.frame:ClearAllPoints()
        other.frame:SetPoint("TOP", UIParent, "TOP", 145, -UIParent:GetHeight() * .29)
        other.frame:SetSize(225, 32)
        local float = LayoutBar("anchored", { LayoutNode(92, "money", 155, 60) },
            { fullWidth = false, arrangement = "floating", presentation = "instrument" })
        other:SetBar(float)
        other.frame:Show()
    end
    local function Check()
        local plan, endOfPrevious = view:Geometry(), 0
        local count = 0
        for _, entry in ipairs(plan.ordered) do
            local start = companion and entry.y or entry.x
            local length = companion and entry.h or entry.w
            t:Check(start >= endOfPrevious - .01, "instrument clearance")
            endOfPrevious, count = start + length, count + 1
        end
        t:Check(count == #bar.instances, "all authored instruments fit")
        if index then
            local key = "db.layout." .. label
            t:Fact(key .. ".logical-width", width)
            t:Fact(key .. ".placement", bar.placement)
            t:Fact(key .. ".instrument-count", count)
            t:Fact(key .. ".physical-preview-width", physicalWidth and math.min(actual, physicalWidth) or actual)
            if dock then
                local point, relative, relativePoint, _, y = view.frame:GetPoint(1)
                local expected = dock == "top" and "TOP" or "BOTTOM"
                local surface = view:Surface(1)
                t:Check(point == expected and relative == UIParent and relativePoint == expected and y == 0,
                    "HUD is physically anchored at zero offset")
                t:Check(surface and surface.edge == dock, "connected artwork is trimmed to meet the screen edge")
                t:Fact(key .. ".screen-edge", dock)
                t:Fact(key .. ".dock-offset", y)
            end
            if label == "rail-edge-to-edge" then
                t:Check(math.abs(plan.ordered[1].x) < .01 and math.abs(endOfPrevious - width) < .01, "both edges are occupied")
            elseif label == "fixed-and-flexible-spacers" then
                t:Check(math.abs(plan.nodes["instrument-94"].w - 44) < .01
                    and plan.nodes["instrument-96"].w > 100, "fixed and flexible widths")
            end
        end
        return true
    end
    local ok = TL.Live.Capture(t, index, label, nil, function() return view.frame:IsVisible() end, true, Check,
        "db.layout." .. label, { seconds = .55, frames = 2, timeout = 5, report = true, badgeAtBottom = true })
    if other then other.frame:Hide() end
    return ok
end

local function OwnerShot(t, index, label)
    return TL.Live.Capture(t, index, label, nil, function() return D.VisibleHUD() ~= nil end,
        true, nil, "db.layout." .. label, { seconds = .5, frames = 2, timeout = 5, report = true, badgeAtBottom = true })
end

local function LiveAdaptive()
    local layout = D.GetLayout()
    for _, bar in ipairs(layout and layout.bars or {}) do
        local hud = D.HUDView(bar.id)
        for _, node in ipairs(hud and bar.instances or {}) do
            if node.provider == "adaptive_centerpiece" then
                local cell = hud:Find(node.id)
                if cell and cell.sample and cell.sample.status == "ready" then return cell end
            end
        end
    end
end

local adaptiveScenes = { "world", "city", "dungeon", "encounter", "raid", "activity", "fallback" }
function Review.GameplayCount(selection)
    if selection == "adaptive" then return #adaptiveScenes + (LiveAdaptive() and 1 or 0) end
    if selection == "parity" then return 2 end
    if selection == "edge" then return 4 end
    if selection == "emberhud" or selection == "temperedhud" then return 11 end
    if selection == "bronzehud" then return 13 end
    if selection == "providers" then return #providerPoses end
    if selection == "instruments" then return #instrumentPoses end
    if selection == "instrumentstates" then return #statePoses end
    if selection == "layouts" then return #Review.LayoutFixtures() + (D.VisibleHUD() and 2 or 0) end
    if selection == "style" then return 2 end
    return #interactionPoses + (selection == "interactions" and 0 or #gameplayPoses)
end

local function CaptureAdaptive(t, index, keep)
    local cell = LiveAdaptive()
    if cell then
        local function Visible() return LiveAdaptive() == cell end
        local function Facts()
            local data = cell.sample.data
            t:Fact("db.adaptive.live.context", data.context)
            t:Fact("db.adaptive.live.reading", data.text)
            return true
        end
        if TL.Live.Capture(t, index, "adaptive-observed-live-hud", nil, Visible, true, Facts,
            "db.adaptive.live", { report = true, badgeAtBottom = true }) == false then return false end
        index = index + 1
    end
    local before = D.ReviewHUDState()
    if not R:OpenSettings("databarDesigner") then return false end
    local settings, privacy = R.SettingsCenter, R.SettingsCenter.reviewPrivacy
    settings.reviewPrivacy = true
    keep(function() settings.Close(); settings.reviewPrivacy = privacy end)
    local function Visible() return settings.IsShown() and settings.Selected() == "databarDesigner" end
    for _, mode in ipairs(adaptiveScenes) do
        if not settings.ReviewState("adaptiveContext", mode) then return false end
        local key = "db.adaptive.example." .. mode
        t:Fact(key .. ".origin", "simulated context in native Designer")
        if TL.Live.Capture(t, index, "adaptive-simulated-" .. mode, nil, Visible, true, nil, key,
            { report = true, badgeAtBottom = true }) == false then return false end
        index = index + 1
    end
    local after = D.ReviewHUDState()
    t:Check(before.layout == after.layout and before.positions == after.positions and before.profile == after.profile,
        "the adaptive previews preserve the owner's data bars")
    return true
end

local function OwnerRail()
    local layout = D.GetLayout()
    for index, bar in ipairs(layout and layout.bars or {}) do
        local place = D.ResolveHUDPlacement(bar, index)
        if place.edge and D.Layout.HasRailTerminals(bar) and D.HUDView(bar.id) then return bar, place end
    end
end

function Review.CanCaptureEdge()
    if R.SettingsCenter and R.SettingsCenter.IsShown() then return false, "Close Settings before capturing the rail edge." end
    if not OwnerRail() then return false, "Save a visible Combat Lens at the top or bottom edge with zero offset first." end
    return true
end

local function CaptureEdge(t, index, keep)
    local bar, placement = OwnerRail()
    if not bar then t:Check(false, "the owner's zero-offset rail is visible"); return false end
    local before = D.ReviewHUDState()
    local hud = D.HUDView(bar.id)
    local function Visible() return D.HUDView(bar.id) == hud end
    local function Shot(number, label, shown, edge)
        return TL.Live.Capture(t, number, label, nil, shown, true, nil, "db.edge." .. label,
            { report = true, badgeAtBottom = edge ~= "bottom" })
    end
    local persisted = PersistenceResult()
    t:Fact("db.edge.reload-verified", persisted)
    t:Fact("db.edge.owner-dock", placement.dock)
    t:Fact("db.edge.owner-placement", placement.docking)
    t:Fact("db.edge.owner-offset", placement.offset)
    if Shot(index, "owner-edge-" .. placement.dock, Visible, placement.dock) == false then return false end
    local release = D.BeginHUDReview(function() TL.DesignStudio.StopCapture("databars") end)
    if not release then return false end
    local function Cleanup()
        if layoutView then layoutView.frame:Hide() end
        release()
    end
    keep(Cleanup)
    if Shot(index + 1, "edge-background", function() return D.ReviewHUDState().alpha == 0 end, placement.dock) == false then return false end
    layoutView = layoutView or D.CreateView(UIParent, nil, { hud = true, capture = true })
    local copy = Bar(bar)
    for i, dock in ipairs({ "top", "bottom" }) do
        copy.dock, copy.dockOffset = dock, 0
        D.PlaceHUDView(layoutView, copy, 1)
        layoutView.frame:Show()
        if Shot(index + 1 + i, "designer-dock-" .. dock, function() return layoutView.frame:IsVisible() end, dock) == false then return false end
    end
    Cleanup()
    local after = D.ReviewHUDState()
    t:Check(before.layout == after.layout and before.positions == after.positions and before.profile == after.profile,
        "the native edge capture preserved the owner's layout, positions and profile")
    return true
end

local function OwnerAdaptiveRail()
    local layout = D.GetLayout()
    for index, bar in ipairs(layout and layout.bars or {}) do
        if D.Layout.HasRailTerminals(bar) and D.HUDView(bar.id) then
            for _, node in ipairs(bar.instances) do
                if node.provider == "adaptive_centerpiece" and node.group == "center" then return bar, node.id, index end
            end
        end
    end
end

function Review.CanCaptureCenterpiece()
    if R.SettingsCenter and R.SettingsCenter.IsShown() then return false, "Close Settings before reviewing the HUD." end
    if not OwnerAdaptiveRail() then return false, "Show a horizontal Data Bar with an adaptive centerpiece first." end
    return true
end

local researchView
local function AwakeningHUD(material, interrupt)
    local authored, id, index = OwnerAdaptiveRail()
    if not authored then return end
    local view, release
    local function Close()
        if view then view.frame:Hide(); view = nil end
        if release then release(); release = nil end
    end
    release = D.BeginHUDReview(function() Close(); if interrupt then interrupt() end end)
    if not release then return end
    if material == "bronze" then
        layoutView = layoutView or D.CreateView(UIParent, nil, { hud = true, capture = true })
        view = layoutView
    else
        researchView = researchView or D.CreateView(UIParent, nil, { hud = true, capture = true, research = true })
        view = researchView
    end
    local copy = Bar(authored)
    copy.railMaterial, copy.dockOffset, copy.centerpieceOrientation = material, 0, "automatic"
    local function Pose(dock, top, bottom, context)
        copy.dock = dock
        copy.style.topRim, copy.style.bottomRim = top and "on" or "off", bottom and "on" or "off"
        D.PlaceHUDView(view, copy, index)
        view.frame:Show()
        local cell = view:Find(id)
        if not cell then return end
        local start = material == "bronze" and "world" or "city"
        local from = D.Adaptive.Preview(cell.instance, start)
        local to = D.Adaptive.Preview(cell.instance, context or (material == "bronze" and "dungeon" or "raid"))
        view:SetReviewBar(copy, { [id] = material == "bronze" and from or to })
        return cell, from, to
    end
    return view, Pose, Close, D.ResolveHUDPlacement(authored, index).dock or "top",
        function() return view ~= nil end
end

function Review.ReplayCenterpiece(material, context)
    local ready, reason = Review.CanCaptureCenterpiece()
    if not ready then R.Print("%s", reason); return end
    local _, pose, close, dock, active = AwakeningHUD(material or "living-ember")
    if not pose then return end
    local cell, from, to = pose(dock, true, true, context)
    if not cell then close(); return end
    C_Timer.After(.45, function()
        if active() and cell.frame:IsVisible() and not InCombatLockdown() then
            cell:ReviewAwakening(from, to, { policy = R.Experience.Resolve("databars"), contentOnly = material == "bronze" })
        end
    end)
    C_Timer.After(2.6, close)
end

local function CaptureAwakeningHUD(t, index, keep, material)
    local bronze = material == "bronze"
    local prefix = bronze and "bronze" or material == "tempered" and "tempered" or "ember"
    local before = D.ReviewHUDState()
    local view, pose, close = AwakeningHUD(material, function() TL.DesignStudio.StopCapture("databars") end)
    if not view then return false end
    keep(close)
    local function Visible() return view.frame:IsVisible() end
    local policy = R.Experience.Resolve("databars")
    local function Shot(label, dock, check)
        local ok = TL.Live.Capture(t, index, label, nil, dock and Visible or function() return D.ReviewHUDState().alpha == 0 end,
            true, check, "db." .. label, { report = true, badgeAtBottom = dock ~= "bottom" })
        index = index + 1
        return ok ~= false
    end
    if not Shot(prefix .. "-background") then return false end
    t:Fact("db." .. prefix .. ".origin", "native gameplay renderer; copied saved rail; staged adaptive readings")
    if bronze then
        local passed, reason = PersistenceResult()
        t:Fact("db.bronze.reload-verified", passed)
        t:Fact("db.bronze.reload-detail", reason)
    end
    for _, dock in ipairs({ "top", "bottom" }) do
        local flip = dock == "top"
        local reference
        local rims = { { true, true }, { false, true }, { true, false }, { false, false } }
        if not bronze then rims[#rims + 1] = { false, false } end
        for i, pair in ipairs(rims) do
            local cell, from, to = pose(dock, pair[1], pair[2])
            if not cell then return false end
            if i == 5 then
                cell:ReviewAwakening(from, to, { policy = policy, at = material == "tempered" and .56 or .5 })
            else
                cell:CancelAwakening()
            end
            local label = prefix .. "-" .. dock .. "-" .. ({ "both", "no-top", "no-bottom", "no-rims", "peak" })[i]
            if not Shot(label, dock, function()
                local surface = view:Surface(1)
                t:Check(surface and surface.edge == dock and surface.flipped == flip, "rail uses the required dock and orientation")
                local ornaments = 0
                if i == 1 then reference = surface end
                for n, piece in ipairs(surface and surface.pieces or {}) do
                    if piece.ornament then
                        ornaments = ornaments + 1
                        local original = reference and reference.pieces[n]
                        t:Check(original and piece.ornamentPath == original.ornamentPath
                            and table.concat(piece.ornamentBounds, ",") == table.concat(original.ornamentBounds, ",")
                            and table.concat(piece.ornamentUV, ",") == table.concat(original.ornamentUV, ",")
                            and piece.ornamentTint == original.ornamentTint and piece.ornamentOpacity == original.ornamentOpacity,
                            "straight rims preserve the ornament artwork, bounds, UVs and color")
                    end
                    if piece.screenRim ~= nil then
                        t:Check(piece.screenRim == (flip and pair[1] or not flip and pair[2]), "physical screen rim visibility")
                    end
                    if piece.worldRim ~= nil then
                        t:Check(piece.worldRim == (flip and pair[2] or not flip and pair[1]), "physical world rim visibility")
                    end
                end
                t:Check(ornaments == 3, "all three ornament segments remain")
                local lit = i == 5 and not policy.reduced and policy.decorative and policy.illumination > 0
                local light = surface and (material == "tempered" and surface.temperedHeat or surface.emberLight)
                t:Check(light and (light > 0) == lit, "expected resting or peak brightness")
                if bronze then
                    t:Check(surface and surface.temperedHeat == 0 and surface.emberLight == 0,
                        "no experimental surface animation in the production view")
                    t:Check(surface and surface.material ~= "Tempered" and surface.material ~= "Living Ember"
                        and surface.material ~= "Obsidian Forge", "production view uses Forged Bronze")
                end
                for _, row in ipairs(view:AnchorMeasurements() or {}) do
                    t:Fact(label .. ".anchor." .. row.key, ("%.2f,%.2f,%s"):format(row.requested, row.resolved, row.actual or "unavailable"))
                    t:Check(row.actual and math.abs(row.actual - row.resolved) <= 1.01, "instrument anchor remains within one physical pixel")
                end
                return true
            end) then return false end
            cell:CancelAwakening()
        end
    end
    if bronze then
        local effects = R.Experience.Effects
        for _, context in ipairs({ "city", "dungeon" }) do
            local cell, from, to = pose("top", true, true, context)
            if not cell then return false end
            local running = effects.Running()
            cell:ReviewAwakening(from, to, { contentOnly = true, at = .075 })
            if not Shot("bronze-crossfade-" .. context, "top", function()
                local reading = cell:ReviewDetails()
                t:Check(cell.sample.data.context == context, "incoming context is already available to actions")
                if R.Experience.Reduced() then
                    t:Check(not reading.readingFade and reading.incomingAlpha == 1, "global reduced motion snaps")
                else
                    t:Check(reading.readingFade and reading.outgoingAlpha > 0 and reading.incomingAlpha > 0
                        and reading.incomingAlpha < 1, "outgoing and incoming readings overlap")
                end
                t:Check(effects.Running() == running, "content fade starts no decorative recipe")
                return true
            end) then return false end
            cell:CancelAwakening()
        end
        local cell, from, city = pose("top", true, true, "city")
        if not cell then return false end
        cell:ReviewAwakening(from, city, { contentOnly = true, policy = { reduced = true } })
        if not Shot("bronze-reduced-motion", "top", function()
            local reading = cell:ReviewDetails()
            t:Check(cell.sample.data.context == "city" and not reading.readingFade and reading.incomingAlpha == 1,
                "reduced motion settles to the new reading")
            return true
        end) then return false end
        if not cell:Review("inlineSearch") then return false end
        if not Shot("bronze-city-search", "top", function()
            t:Check(cell.inlineSearch == true, "the production city search field opens inside the plaque")
            return true
        end) then return false end
        cell:CloseInteractions()
    end
    close()
    local after = D.ReviewHUDState()
    t:Check(before.layout == after.layout and before.positions == after.positions and before.profile == after.profile,
        "centerpiece review preserves the saved layout and profile")
    return true
end

local function OwnerFreeBar()
    local layout = D.GetLayout()
    for index, bar in ipairs(layout and layout.bars or {}) do
        if bar.placement == "anchored" and D.Layout.HasHorizontalCenterpiece(bar) and D.HUDView(bar.id) then return bar, index end
    end
end

function Review.CanCaptureParity()
    if R.SettingsCenter and R.SettingsCenter.IsShown() then
        return false, "Close Settings before capturing the applied Data Bars layout."
    end
    if not OwnerFreeBar() then return false, "Show an applied Free positioning bar with a centerpiece before capturing parity." end
    return true
end

local function AnchorFacts(t, view, readings)
    t:Check(readings and #readings > 0, view .. " has measured anchors")
    local byKey = {}
    for _, reading in ipairs(readings or {}) do
        byKey[reading.key] = reading
        t:Fact("db.parity." .. view .. "." .. reading.key,
            ("%d,%d,%.2f,%.2f,%s"):format(reading.percent, reading.offset, reading.requested, reading.resolved,
                reading.actual and ("%.2f"):format(reading.actual) or "unavailable"))
        t:Check(reading.actual and math.abs(reading.actual - reading.resolved) <= 1.01,
            view .. " " .. reading.key .. " is within one pixel of its resolved anchor")
    end
    return byKey
end

local function CaptureParity(t, index, keep)
    local bar, barIndex = OwnerFreeBar()
    if not bar then t:Check(false, "an applied Free positioning bar is visible"); return false end
    local hud = D.HUDView(bar.id)
    local before = D.ReviewHUDState()
    t:Fact("db.parity.fields", "percent,offset,requested-pixels,resolved-pixels,rendered-pixels")
    local passed = PersistenceResult()
    t:Fact("db.parity.reload-verified", passed)
    local mark = TwichUITestLabDatabarPersistence
    t:Fact("db.parity.classic-draft-applied", passed and mark.converted == bar.id or false)
    local function Visible() return D.HUDView(bar.id) == hud end
    local live
    local placement = D.ResolveHUDPlacement(bar, barIndex)
    local badge = { report = true, badgeAtBottom = placement.dock ~= "bottom" }
    if TL.Live.Capture(t, index, "owner-live-applied-data-bar", nil, Visible, true, function()
        live = AnchorFacts(t, "hud", hud:AnchorMeasurements())
        -- Checking against the resolved point alone used to bless an
        -- endpoint displaced by automatic avoidance. Inspect the outermost
        -- independent pin on each side against the authored bar bounds too.
        if bar.orientation ~= "vertical" then
            local pins = {}
            for _, node in ipairs(bar.instances) do
                if not node.cluster and node.group ~= "center" and (node.offset or 0) == 0 then
                    if node.anchor == 0 and node.positionAlign == "start" then pins.left = pins.left or node end
                    if node.anchor == 100 and node.positionAlign == "finish" then pins.right = node end
                end
            end
            for side, node in pairs(pins) do
                local inset = bar.safeArea == "full" and 0 or bar[side .. "Inset"] or 0
                local expected = (placement.left + (side == "left" and inset or placement.width - inset)) * placement.ppu
                local actual = live[node.id] and live[node.id].actual
                t:Fact("db.parity." .. side .. ".pin", ("%s,%s,%.2f,%s"):format(node.provider, node.id, expected,
                    actual and ("%.2f"):format(actual) or "absent"))
                t:Check(actual and math.abs(actual - expected) <= 1.01, side .. " pin meets its authored edge")
            end
        end
        local center = live.centerpiece
        if center and center.percent == 50 and center.offset == 0 and bar.fullWidth and placement.dock then
            local width = GetPhysicalScreenSize()
            t:Check(center.actual and math.abs(center.actual - width / 2) <= 1.01, "live centerpiece is at the screen midpoint")
        end
        return true
    end, "db.parity.hud", badge) == false then return false end
    if not R:OpenSettings("databarDesigner") then return false end
    local settings, privacy = R.SettingsCenter, R.SettingsCenter.reviewPrivacy
    settings.reviewPrivacy = true
    keep(function() settings.Close(); settings.reviewPrivacy = privacy end)
    if not settings.ReviewState("livePlacement", bar.id) then return false end
    return TL.Live.Capture(t, index + 1, "owner-designer-with-live-data-bar", nil,
        function() return Visible() and settings.IsShown() and settings.Selected() == "databarDesigner" end, true, function()
            local canvas = AnchorFacts(t, "canvas", settings.Workspace().DatabarPlacementMeasurements())
            for key, reading in pairs(live) do
                local other = canvas[key]
                t:Check(other and math.abs(other.resolved - reading.resolved) <= .01
                    and other.actual and reading.actual and math.abs(other.actual - reading.actual) <= 1.01,
                    "Designer and live placement agree for " .. key)
            end
            local after = D.ReviewHUDState()
            t:Check(before.layout == after.layout and before.positions == after.positions and before.profile == after.profile,
                "the comparison preserves the owner's saved layout and positions")
            return true
        end, "db.parity.canvas", badge)
end

local function CloseReference()
    if referenceTooltip then referenceTooltip:Close() end
    if referenceMenu then referenceMenu:CloseMenu() end
    if referenceAnchor then referenceAnchor:Hide() end
end

local function ShowReference(kind)
    local C = R.DesignComponents
    if not referenceAnchor then
        referenceAnchor = CreateFrame("Frame", nil, UIParent)
        referenceAnchor:SetSize(220, 28)
        referenceAnchor:SetPoint("TOPLEFT", UIParent, "TOPLEFT", UIParent:GetWidth() * .14, -UIParent:GetHeight() * .22)
        local ctx = R.QuietForged.Context(referenceAnchor)
        local label = C.Text(ctx, referenceAnchor, "controlLabel", "Design Studio reference", "titleText")
        label:SetPoint("CENTER")
        referenceTooltip = C.Tooltip(ctx, referenceAnchor, {
            width = 220, title = "Tooltip", text = "Shared tooltip surface", secondary = "Supporting text",
        })
        referenceMenu = C.ContextMenu(ctx, referenceAnchor, 220, function()
            return { { label = "Open settings", action = function() end }, { label = "Layout Studio", action = function() end } }
        end)
    end
    referenceAnchor:Show()
    if kind == "tooltip" then referenceTooltip:Open() else referenceMenu:OpenMenu() end
end

local function GameplayPose(t, index, view, pose, parity)
    CloseReference()
    if parity then ShowReference(pose.interaction) end
    local dock = pose.dock
    local position = (dock or "floating") .. (pose.name and "-" .. pose.name or pose.interaction and "-" .. pose.interaction or "")
    local key = pose.name and ("db." .. pose.name) or "databar.scene." .. position
    local bar = D.CombatLens().bars[1]
    for _, item in ipairs(bar.instances) do
        if item.id == pose.id and pose.provider then
            item.provider, item.itemID, item.destination = pose.provider, pose.itemID, pose.destination
            item.format, item.width = nil, 154
            if pose.provider == "profession" then
                local first = D.Professions()[1]
                item.professionID = first and first.id
            elseif pose.provider == "currency" then
                item.currencyID = KnownCurrency()
            elseif pose.provider == "external_broker" then
                local first = D.BrokerOptions()[1]
                item.brokerName = first and first.value
            end
            for key, value in pairs(pose.fields or {}) do item[key] = value or nil end
        elseif item.id == pose.id and pose.plainLocation then
            item.dungeon = nil
        end
    end
    D.Config.PlaceInstrument(bar, { id = "instrument-9", provider = "server_clock", style = {}, display = "text" }, "center")
    if pose.quickAccess then
        -- Keep the subject present when automatic avoidance compresses the dock.
        local menu = { id = "instrument-10", provider = "micro_menu", style = {}, display = "icon", priority = 100 }
        if pose.customizedMenu then
            menu.menuEntries = { { id = "settings", group = 1 }, { id = "map", group = 1, hidden = true },
                { id = "unlock", group = 1 }, { id = "reload_ui", group = 2 } }
        end
        D.Config.PlaceInstrument(bar, menu, "right")
    end
    view:CloseInteractions()
    local screenHeight = UIParent:GetHeight()
    local inset = dock and D.DockInset(dock, D.Layout.Height(bar)) or 0
    local top = dock == "top" and inset or dock == "bottom" and screenHeight - D.Layout.Height(bar) - inset or screenHeight * .24
    bar.fullWidth = dock ~= nil
    if not dock then bar.width = math.floor(UIParent:GetWidth() * .68) end
    view.frame:ClearAllPoints()
    view.frame:SetPoint("TOP", UIParent, "TOP", 0, -top)
    view.frame:SetSize(D.HUDSize(bar, top, dock))
    view:SetDock(dock)
    view:SetReviewBar(bar, pose.example and { [pose.id] = pose.example } or nil)
    view.frame:Show()

    local function Visible()
        return view.frame:IsVisible() and not InCombatLockdown()
    end
    local hovered
    local function Ready()
        if not pose.interaction then return true end
        local cell = view:Find(pose.id)
        if not cell then return false, "instrument anchor unavailable" end
        local provider = D.providers[cell.instance.provider]
        if pose.example and (not cell.samplePreview or cell.sample ~= pose.example) then
            return false, "waiting for expected fixture"
        end
        if provider and provider.source and D.SourceKey(provider, cell.instance)
            and (not cell.sample or cell.sample.status == "loading") then
            return false, "waiting for live instrument reading"
        end
        if not cell:ReviewDetails()[pose.interaction] then
            if pose.proposal then cell:Review("bagProposal", pose.proposal) end
            cell:Review(pose.interaction)
        end
        if cell:ReviewDetails()[pose.interaction] then
            if pose.actionHover and not hovered then hovered = cell:Review("actionHover", pose.actionHover) end
            if not pose.actionHover or hovered then return true end
        end
        return false, "waiting for instrument panel"
    end
    local function Check()
        if not Ready() then return false end
        local clips, ready = 0, 0
        local plan = view:Geometry()
        local shell, surface = plan.shells[1], view:Surface(1)
        t:Fact(key .. ".readouts.width", view.frame:GetWidth())
        t:Check(shell ~= nil and surface ~= nil and shell.kind == "connected", "connected gameplay rail is present")
        if not (shell and surface) then return false end
        t:Check(plan.nodes["instrument-5"].housed and plan.nodes["instrument-9"].housed,
            "both center instruments share the connected housing")
        if pose.interaction then
            local cell = view:Find(pose.id)
            t:Fact(key .. ".interaction", pose.example and "staged popup with labeled sample" or "staged popup with live readings")
            t:Fact(key .. ".reading.status", cell.sample and cell.sample.status or "static or unconfigured")
            if pose.cue then
                local actual = D.Attention(cell.instance, cell.sample.data) or "none"
                t:Check(actual == pose.cue, "expected cap state is active")
                t:Fact(key .. ".cap.cue", actual)
            end
            if pose.expectedText then t:Check(cell.fullValue == pose.expectedText, "expected inline text is rendered") end
            if pose.proposal then t:Check(cell.bagProposal == pose.proposal, "synthetic junk confirmation is displayed") end
            if pose.example and pose.example.data.pending ~= nil then
                local pending = pose.example.data.pending
                t:Check(cell.fullValue == (pending and "New mail" or "No new mail"), "mail state rendered from the fixture")
                t:Fact(key .. ".mail.present", pending)
            end
        end
        if pose.name then
            local readout = view:Find(pose.id):ReviewDetails()
            t:Fact(key .. ".readouts", readout.panelReadouts or 0)
            t:Fact(key .. ".actions", readout.panelActions or 0)
            if readout.panelBounds then t:Fact(key .. ".bounds", readout.panelBounds) end
            t:Fact(key .. ".shell", readout.panelShell or "unavailable")
            t:Fact(key .. ".material", readout.panelMaterial or "unavailable")
            if pose.actionHover then t:Fact(key .. ".action.hover", hovered or "unavailable") end
            t:Fact(key .. ".panel.clips", readout.panelClips or "unavailable")
            local detail = readout.panelClipDetails
            if detail then t:Fact(key .. ".panel.clip.detail", detail) end
            t:Check(readout.panelClips == 0, pose.name .. " panel rows fit their columns" .. (detail and " (" .. detail .. ")" or ""))
            if pose.interaction == "menu" then
                t:Check(readout.menuStrata == "FULLSCREEN_DIALOG" and (readout.panelActions or 0) > 0,
                    "interactive panel has its own stratum and action rows")
            else
                t:Check(readout.tooltipStrata == "TOOLTIP" and not readout.panelActions, "passive panel contains readings only")
            end
        end
        t:Fact(key .. ".rail.width", shell.w)
        SurfaceFacts(t, key, shell, surface)
        t:Check(surface.flipped == (dock == "top") and surface.terminals == (dock and "flush" or "decorative"),
            "automatic orientation and terminals follow the gameplay placement")
        if dock then
            t:Fact(key .. ".dock.inset", inset)
            local tolerance = 1 / surface.ppu
            local left = view.frame:GetLeft() + shell.x
            local upper = view.frame:GetTop() - shell.y
            t:Check(math.abs(left - UIParent:GetLeft()) < tolerance and math.abs(left + shell.w - UIParent:GetRight()) < tolerance,
                "docked wing material reaches both viewport boundaries")
            t:Check(dock == "top" and math.abs(upper - (UIParent:GetTop() - inset)) < tolerance
                or dock == "bottom" and math.abs(upper - shell.h - (UIParent:GetBottom() + inset)) < tolerance,
                "connected rail meets its available docked edge")
        end
        for id, bounds in pairs(plan.nodes) do
            local cell = view:Find(id)
            local details = cell:ReviewDetails()
            GlyphFact(t, key .. "." .. id, cell.dungeon and "dungeon" or cell.instance.provider, details.glyph)
            t:Check(bounds.x >= 0 and bounds.x + bounds.w <= view.frame:GetWidth() + .001, "readout remains inside the safe span")
            if details.truncated then clips = clips + 1 end
            if cell.sample and cell.sample.status == "ready" then ready = ready + 1 end
        end
        t:Fact(key .. ".ready", ready)
        t:Fact(key .. ".clips", clips)
        t:Check(clips == 0, "no clipped gameplay values")
        t:Check(ready > 0, "gameplay providers have published real readings")
        return true
    end
    return TL.Live.Capture(t, index, "combat-lens-native-" .. position, nil, Visible, true, Check, key,
        { seconds = .7, frames = 3, timeout = 5, ready = Ready, report = true, badgeAtBottom = true })
end

function Review.Gameplay(t, index, keep, selection)
    if selection == "adaptive" then return CaptureAdaptive(t, index, keep) end
    if selection == "parity" then return CaptureParity(t, index, keep) end
    if selection == "edge" then return CaptureEdge(t, index, keep) end
    if selection == "emberhud" then return CaptureAwakeningHUD(t, index, keep, "living-ember") end
    if selection == "temperedhud" then return CaptureAwakeningHUD(t, index, keep, "tempered") end
    if selection == "bronzehud" then return CaptureAwakeningHUD(t, index, keep, "bronze") end
    local before = D.ReviewHUDState()
    local release
    local function Cleanup()
        if release then release(); release = nil end
        if gameplayView then gameplayView.frame:Hide() end
        if layoutView then layoutView.frame:Hide() end
        if floatingView then floatingView.frame:Hide() end
        CloseReference()
    end
    keep(Cleanup)
    local captureOwner = selection == "layouts" and D.VisibleHUD() ~= nil
    if captureOwner then
        if OwnerShot(t, index, "owner-databars-before") == false then return false end
        index = index + 1
    end
    release = D.BeginHUDReview(function() TL.DesignStudio.StopCapture("databars") end)
    if not release then return false end
    local function Capture(poses)
        gameplayView = gameplayView or D.CreateView(UIParent, nil, { hud = true, capture = true })
        for _, position in ipairs(poses) do
            if GameplayPose(t, index, gameplayView, position, selection == "style") == false then return false end
            index = index + 1
        end
        return true
    end
    local completed
    if selection == "providers" then
        completed = Capture(providerPoses)
    elseif selection == "instruments" then
        completed = Capture(instrumentPoses)
    elseif selection == "instrumentstates" then
        completed = Capture(statePoses)
    elseif selection == "style" then
        completed = Capture({ interactionPoses[1], interactionPoses[7] })
    elseif selection == "layouts" then
        layoutView = layoutView or D.CreateView(UIParent, nil, { capture = true })
        if type(TwichUITestLabDatabarPersistence) == "table" then
            local passed, message = PersistenceResult()
            t:Fact("db.layout.reload-verified", passed)
            t:Fact("db.layout.reload-result", message)
        end
        completed = true
        for _, pose in ipairs(Review.LayoutFixtures()) do
            if LayoutPose(t, index, layoutView, pose) == false then completed = false; break end
            index = index + 1
        end
    else
        completed = Capture(interactionPoses) and (selection == "interactions" or Capture(gameplayPoses))
    end
    Cleanup()
    if not completed then return false end
    local after = D.ReviewHUDState()
    local unchanged = before.layout == after.layout and before.positions == after.positions
        and before.enabled == after.enabled and before.profile == after.profile
    local visible = before.shown == after.shown and before.alpha == after.alpha
    t:Fact("capture.hud.configuration-preserved", unchanged)
    t:Fact("capture.hud.visibility-restored", visible)
    t:Check(unchanged and visible, "the owner's Databar configuration and visibility were restored")
    if captureOwner then return OwnerShot(t, index, "owner-databars-after") end
    return true
end
