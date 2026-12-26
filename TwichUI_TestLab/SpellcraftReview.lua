-- Opt-in comparison using the action-bar renderer with fixed, noninteractive fixtures.
local R = TwichUI
local C, D = R.DesignComponents, R.DesignTheme
local Effects, Layouts = R.TestLab.SpellcraftEffectsReview, R.TestLab.SpellcraftLayouts
local Review = {}
R.TestLab.SpellcraftReview = Review

Review.Unavailable = "Spellcraft needs matching TwichUI and Test Lab builds. Deploy both from the Spellcraft branch, then reload."

function Review.Available()
    local look, light, spellcraft = R.ActionBarLook, R.ActionBarLight, R.Spellcraft
    local holy = spellcraft and spellcraft.ByID and spellcraft.ByID.holy
    return not not (Effects and Layouts and look and look.DefaultSocketVariant and light and light.Pose and light.IsNeutral
        and R.ActionBars and R.ActionBars.ArrangementPreview and R.ActionBarCharges and holy and holy.duration and R.TestLab.SpellcraftBefore)
end

local WEIGHTS = { "Slim", "Medium", "Broad" }
local GROUNDS = { "Dark", "Bright", "Busy" }
local VIEWS = { "Materials", "States", "Craftsmanship", "Awakening", "Dense rows", "Dark Iron", "Dark Iron enlarged",
    "Imbuement", "Dense effects", "Embers", "Layouts" }
local VARIANTS = { "spellcraft-refined", "spellcraft-r3" }
local POSE_GROUNDS = { Craftsmanship = { "Dark", "Bright" }, Awakening = { "Dark", "Busy" }, ["Dense rows"] = { "Busy" },
    ["Dark Iron"] = { "Dark", "Bright" }, ["Dark Iron enlarged"] = { "Dark", "Bright" } }
local STATES = {
    { "Neutral", "idle" }, { "Hover", "hover" }, { "Pressed", "pressed" },
    { "Cooling", "cooldown" }, { "Ready", "ready" }, { "Selected", "selected" },
    { "Selected + hover", "hoverSelected" }, { "Selected + cooling", "cooldownSelected" },
    { "Charges", "charges" }, { "Proc + charges", "chargesProc" },
}
local DENSE = { STATES[8], STATES[10] }
local ROW_HEIGHT, LABEL_WIDTH, GRID_TOP = 44, 150, 108

Review.poses = {}
Review.ironPoses = {}
local function IsIron(view) return view == "Dark Iron" or view == "Dark Iron enlarged" end
function Review.PreviousIron(weight)
    return [[Interface\AddOns\TwichUI_TestLab\media\Spellcraft\Before\iron_]] .. weight .. "_neutral.tga"
end
for _, view in ipairs(VIEWS) do
    if view == "Imbuement" then break end
    for _, ground in ipairs(POSE_GROUNDS[view] or GROUNDS) do
        local id = ("spellcraft-" .. view .. "-" .. ground):lower():gsub(" ", "-")
        local pose = { page = "Spellcraft", id = id, spellcraft = view, ground = ground }
        Review.poses[#Review.poses + 1] = pose
        if IsIron(view) then Review.ironPoses[#Review.ironPoses + 1] = pose end
    end
end

local function Pose(view, id, ground, options)
    options.page, options.id, options.spellcraft, options.ground = "Spellcraft", "spellcraft-" .. id, view, ground
    Review.poses[#Review.poses + 1] = options
end
Pose("Imbuement", "imbuement-opening-dark", "Dark", { effectSize = 40, effectPhase = "begin" })
Pose("Imbuement", "imbuement-peak-dark", "Dark", { effectSize = 40, effectPhase = "peak" })
Pose("Imbuement", "imbuement-peak-bright", "Bright", { effectSize = 40, effectPhase = "peak" })
Pose("Imbuement", "imbuement-peak-enlarged", "Dark", { effectSize = 70, effectPhase = "peak" })
Pose("Imbuement", "imbuement-decay-busy", "Busy", { effectSize = 40, effectPhase = "decay" })
Pose("Embers", "embers-states-dark", "Dark", { emberPhase = "static" })
Pose("Embers", "embers-depleted-bright", "Bright", { emberPhase = "depleted" })
Pose("Embers", "embers-rekindle-busy", "Busy", { emberPhase = "rekindle" })
Pose("Embers", "embers-decay-dark", "Dark", { emberPhase = "decay" })
for _, layoutId in ipairs({ "compact", "expanded", "stacked", "hybrid" }) do
    Pose("Layouts", "layouts-" .. layoutId, "Dark", { layoutId = layoutId, layoutContext = "exploration" })
end
Pose("Layouts", "layouts-hybrid-combat", "Dark", { layoutId = "hybrid", layoutContext = "combat" })

-- A focused sweep fits the existing single-case capture budget. Keep the
-- socket, Embers and layout comparison suite independently available.
Review.elementalPoses = {}
local function Elemental(id, ground, size, phase, view, offset)
    table.insert(Review.elementalPoses, { page = "Spellcraft", id = "spellcraft-" .. id, ground = ground,
        spellcraft = view or "Imbuement", effectSize = size, effectPhase = phase, schoolOffset = offset })
end
Elemental("before-40-dark", "Dark", 40, "before")
for _, percent in ipairs({ 0, 16, 32, 46, 60, 76, 91, 100 }) do
    Elemental("release-40-dark-" .. percent, "Dark", 40, percent)
end
for _, size in ipairs({ 28, 32, 40 }) do
    if size ~= 40 then Elemental("release-" .. size .. "-dark", "Dark", size, 46) end
    Elemental("release-" .. size .. "-bright", "Bright", size, 46)
    Elemental("release-" .. size .. "-busy", "Busy", size, 46)
    Elemental("dense-" .. size .. "-busy", "Busy", size, 46, "Dense effects", size == 32 and 4 or 0)
end
for _, percent in ipairs({ 16, 46, 76 }) do
    Elemental("release-70-dark-" .. percent, "Dark", 70, percent)
end
for _, pose in ipairs(Review.poses) do
    if pose.layoutId == "expanded" or pose.layoutContext == "combat" then table.insert(Review.elementalPoses, pose) end
end

-- Complement the original dense poses so all eight schools can be judged
-- at each size without increasing the number of concurrent bursts.
for _, size in ipairs({ 28, 32, 40 }) do
    Elemental("dense-" .. size .. "-alternate", "Busy", size, 46, "Dense effects", size == 32 and 0 or 4)
end

-- Retest the evidence workflow with one approved dense pose. The full
-- Elemental sweep remains the native art reference.
Review.acceptancePoses = {}
for _, pose in ipairs(Review.elementalPoses) do
    if pose.id == "spellcraft-dense-40-busy" then Review.acceptancePoses[1] = pose; break end
end

local function Text(ctx, frame, label, role, x, y, width)
    local t = C.Text(ctx, frame, role, label)
    t:SetPoint("TOPLEFT", x, -y)
    t:SetWidth(width)
    t:SetWordWrap(false)
    return t
end

local function Ground(ctx, parent)
    local dark = C.Fill(ctx, parent, "background")
    local bright = C.Fill(ctx, parent, "warmIvory")
    return function(ground)
        dark:SetShown(ground ~= "Bright")
        bright:SetShown(ground == "Bright")
    end
end

-- Each side repeats the same background at the same position relative to the icon or row.
local function BusyGround(ctx, host)
    local surface = C.Frame(ctx, "Frame", host)
    surface:SetFrameLevel(host:GetFrameLevel())
    surface:SetPoint("TOPLEFT", host, "TOPLEFT", -3, 2)
    surface:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", 3, -2)
    local grain = C.Art(ctx, surface, "Materials/worked_iron", "BACKGROUND")
    grain:SetAllPoints()
    local roles = { "warmIvory", "moonlitSlate", "antiqueGold", "background", "mutedSilver" }
    local step = (host:GetWidth() + 6) / #roles
    for i, role in ipairs(roles) do
        local patch = C.Fill(ctx, surface, role, 1, "ARTWORK")
        patch:ClearAllPoints()
        patch:SetPoint("TOPLEFT", (i - 1) * step, -(i % 2) * 5)
        patch:SetPoint("BOTTOMRIGHT", surface, "BOTTOMLEFT", i * step - 2, (i % 2) * 7)
    end
    return surface
end

local function MaterialRows(byWeight)
    local rows = {}
    for _, material in ipairs(R.ActionBars.STYLES) do
        if byWeight then
            for _, weight in ipairs(WEIGHTS) do
                rows[#rows + 1] = { material.name, "idle", weight, material.id }
            end
        else
            rows[#rows + 1] = { material.name, "idle", nil, material.id }
        end
    end
    return rows
end

local function GridSpecs(view)
    local columns = {}
    if view == "States" then
        for _, material in ipairs(R.ActionBars.STYLES) do
            columns[#columns + 1] = { label = material.name, size = 40, material = material.id }
        end
        return STATES, columns, ROW_HEIGHT, "40 logical px · Medium"
    end
    if view == "Craftsmanship" then
        for _, weight in ipairs(WEIGHTS) do
            columns[#columns + 1] = { label = weight, size = 72, weight = weight }
        end
        return MaterialRows(), columns, 80, "72 logical px · enlarged"
    end
    if view == "Awakening" then
        for _, percent in ipairs({ 0, 25, 50, 75, 100 }) do
            columns[#columns + 1] = { label = percent .. "%", size = 40, percent = percent }
        end
        return MaterialRows(), columns, ROW_HEIGHT, "Paused · 40 logical px"
    end
    if view == "Dense rows" then
        return DENSE, { { size = 32 } }, 92, "32 logical px · 2 × 6 · Dark Iron · Medium"
    end
    local enlarged = view == "Dark Iron enlarged"
    for _, size in ipairs(enlarged and { 72, 104 } or { 28, 32, 40 }) do
        columns[#columns + 1] = { label = size .. " logical px", size = size }
    end
    if IsIron(view) then
        local rows = {}
        for _, weight in ipairs(WEIGHTS) do rows[#rows + 1] = { "Dark Iron", "idle", weight, "iron" } end
        return rows, columns, enlarged and 112 or ROW_HEIGHT
    end
    return MaterialRows(true), columns, ROW_HEIGHT
end

local function SamplePair(ctx, parent, config, scene, iconIndex)
    local pair = { config = config, scene = scene, iconIndex = iconIndex }
    for i = 1, 2 do
        local host = C.Frame(ctx, "Frame", parent)
        host:SetSize(R.ActionBars.Footprint(config))
        pair[i] = { host = host, sample = R.ActionBarLook.Sample(host, "bar1", true) }
    end
    return pair
end

local function BuildGrid(ctx, parent, view)
    local dense, detail = view == "Dense rows", view == "Craftsmanship" or view == "Dark Iron enlarged"
    local iron = IsIron(view)
    local specs, sets, rowHeight, caption = GridSpecs(view)
    local probe = R.TestLab.SpellcraftProbe
    local grid = C.Frame(ctx, "Frame", parent)
    grid:Hide()
    grid:SetPoint("TOPLEFT", 0, -GRID_TOP)
    local header = 25
    local columns, rows = {}, {}
    local left = dense and 0 or LABEL_WIDTH
    if iron then Text(ctx, grid, "Before / adjusted", "supporting", 0, 0, LABEL_WIDTH - 5) end
    if caption then Text(ctx, grid, caption, "supporting", 0, 0, dense and 350 or LABEL_WIDTH - 5) end
    if not dense then
        for i, column in ipairs(sets) do
            columns[i] = Text(ctx, grid, column.label, "supporting", 0, 0, LABEL_WIDTH - 10)
            columns[i]:SetJustifyH("CENTER")
        end
    end
    for i, spec in ipairs(specs) do
        local row = C.Frame(ctx, "Frame", grid)
        row:SetHeight(rowHeight)
        row:SetPoint("TOPLEFT", 0, -header - (i - 1) * rowHeight)
        row:SetPoint("TOPRIGHT", 0, -header - (i - 1) * rowHeight)
        local scene = C.Frame(ctx, "Frame", row)
        scene:SetPoint("TOPLEFT", left, dense and -19 or -2)
        scene:SetPoint("BOTTOMRIGHT", -1, 2)
        local ground = Ground(ctx, scene)
        local labelY = spec[3] and 4 or dense and 0 or math.floor((rowHeight - 18) / 2)
        Text(ctx, row, spec[1], "controlLabel", 0, labelY, LABEL_WIDTH - 5)
        if spec[3] then Text(ctx, row, spec[3], "supporting", 0, 22, LABEL_WIDTH - 5) end
        local specimens = {}
        for j, column in ipairs(sets) do
            local config = {}
            for key, setting in pairs(R.ActionBars.SETTINGS) do config[key] = setting.default end
            config.size, config.frame = column.size, column.material or spec[4] or "iron"
            config.trimWeight = (column.weight or spec[3] or "Medium"):lower()
            config.buttons, config.perLine, config.spacing = dense and 12 or 1, dense and 6 or 1, 2
            config.numbers, config.procMotion = "on", "still"
            if detail then config.keyShow = false end
            -- Align the icon across the different weights, materials or cooldown phases.
            local iconIndex = (i - 1) % 12 + 1
            if view == "Materials" then iconIndex = ((i - 1) * #sets + j - 1) % 12 + 1 end
            if view == "States" then iconIndex = 1 end
            local pair = SamplePair(ctx, scene, config, spec[2], iconIndex)
            pair.percent = column.percent
            specimens[j] = pair
        end
        rows[i] = { ground = ground, pairs = specimens }
    end

    function grid:Layout()
        self:SetWidth(math.min(parent:GetWidth(), 680))
        local step = (self:GetWidth() - left) / #sets
        for i, text in ipairs(columns) do
            text:ClearAllPoints()
            text:SetPoint("TOP", self, "TOPLEFT", left + (i - .5) * step, 0)
        end
        for _, row in ipairs(rows) do
            for j, pair in ipairs(row.pairs) do
                for i, sample in ipairs(pair) do
                    sample.host:ClearAllPoints()
                    local offset = sample.host:GetWidth() / 2 + (dense and 10 or 4)
                    sample.host:SetPoint("TOP", sample.host:GetParent(), "TOPLEFT",
                        (j - .5) * step + (i == 1 and -offset or offset),
                        -(dense and 2 or (rowHeight - 4 - pair.config.size) / 2))
                end
            end
        end
    end
    grid:SetHeight(header + #rows * rowHeight)
    local function Variant(index) return iron and VARIANTS[2] or VARIANTS[index] end
    grid:HookScript("OnShow", function()
        for _, row in ipairs(rows) do
            for _, pair in ipairs(row.pairs) do
                for i, specimen in ipairs(pair) do
                    specimen.sample:Update(pair.config, pair.scene,
                        { isolated = true, variant = Variant(i), iconIndex = pair.iconIndex })
                    if iron and i == 1 then
                        specimen.before = Review.PreviousIron(pair.config.trimWeight)
                        specimen.sample.cells[1].twichSocket:SetTexture(specimen.before)
                    end
                    if pair.percent then
                        specimen.sweep = probe.Pose(specimen.sample.cells[1], Variant(i), pair.config.frame,
                            pair.config.trimWeight, pair.percent)
                    end
                end
            end
        end
    end)
    grid:HookScript("OnHide", function()
        for _, row in ipairs(rows) do
            for _, pair in ipairs(row.pairs) do
                for _, specimen in ipairs(pair) do
                    if pair.percent then probe.ClearPose(specimen.sample.cells[1]) end
                    if specimen.before then
                        specimen.sample.cells[1].twichSocket:SetTexture(C.TrimArt("iron", pair.config.trimWeight, VARIANTS[2]))
                    end
                    specimen.sample:ClearPose()
                end
            end
        end
    end)
    function grid:ShowGround(ground)
        for _, row in ipairs(rows) do
            row.ground(ground)
            for _, pair in ipairs(row.pairs) do
                for _, specimen in ipairs(pair) do
                    if ground == "Busy" and not specimen.busy then specimen.busy = BusyGround(ctx, specimen.host) end
                    if specimen.busy then specimen.busy:SetShown(ground == "Busy") end
                end
            end
        end
        self.ground = ground
    end
    function grid:ReviewDetails()
        return { caption = view .. " · " .. self.ground }
    end
    function grid:CheckFixture(t, prefix)
        local count, matched, nativeIcons, variants, sweep = 0, true, true, true, true
        local sizeDelta, pairDelta, outside = 0, 0, 0
        local pixels = D.PixelsPerUnit(self)
        for _, row in ipairs(rows) do
            for j, pair in ipairs(row.pairs) do
                for i = 1, pair.config.buttons do
                    local before, after = pair[1].sample.cells[i], pair[2].sample.cells[i]
                    local icon = before.icon:GetTexture()
                    count = count + 1
                    nativeIcons = nativeIcons and type(icon) == "number" and icon > 0
                    matched = matched and icon == after.icon:GetTexture()
                    variants = variants and before.twichSocketVariant == Variant(1) and after.twichSocketVariant == Variant(2)
                    local size = pair.config.size
                    local aw, ah, bw, bh = before:GetWidth(), before:GetHeight(), after:GetWidth(), after:GetHeight()
                    sizeDelta = math.max(sizeDelta, math.abs(aw - size), math.abs(ah - size), math.abs(bw - size), math.abs(bh - size))
                    pairDelta = math.max(pairDelta, math.abs(aw - bw), math.abs(ah - bh))
                    if not C.InScrollViewport(before, true) then outside = outside + 1 end
                    if not C.InScrollViewport(after, true) then outside = outside + 1 end
                    if iron and j == #sets then
                        local key = prefix .. "." .. pair.config.trimWeight
                        probe.NoteSocket(t, key .. ".before", before)
                        probe.NoteSocket(t, key .. ".after", after)
                    end
                end
                if pair.percent then sweep = sweep and pair[1].sweep and pair[2].sweep end
            end
        end
        t:Fact(prefix .. ".fixture", self:ReviewDetails().caption)
        t:Fact(prefix .. ".pairs", count)
        local logical, physical, seen = {}, {}, {}
        for _, column in ipairs(sets) do
            if not seen[column.size] then
                seen[column.size] = true
                logical[#logical + 1] = column.size
                physical[#physical + 1] = ("%.2f"):format(column.size * pixels)
            end
        end
        t:Fact(prefix .. ".logical.socket.sizes", table.concat(logical, ","))
        t:Fact(prefix .. ".physical.socket.widths", table.concat(physical, ","))
        t:Fact(prefix .. ".size.delta.max.px", ("%.4f"):format(sizeDelta * pixels))
        t:Fact(prefix .. ".pair.delta.max.px", ("%.4f"):format(pairDelta * pixels))
        t:Fact(prefix .. ".viewport.outside", outside)
        if iron then t:Fact(prefix .. ".palette", "484B4E,2C2F32,222527,151719") end
        t:Check(matched and nativeIcons, "matched pairs use identical native spell icon file IDs")
        t:Check(variants, "each pair used its requested socket variants")
        -- The native frame can report a size rounded to the nearest physical pixel.
        t:Check(sizeDelta * pixels <= .501, "socket size matches the request within half a physical pixel")
        t:Check(pairDelta * pixels <= .01, "paired socket dimensions match at native scale")
        t:Check(outside == 0, "all socket specimens fit the viewport")
        if view == "Awakening" then
            t:Fact(prefix .. ".awakening.phases", "0,25,50,75,100")
            t:Check(sweep, "all Awakening specimens assigned their native swipe fixture or endpoint")
        end
    end
    return grid
end

function Review.Build(ctx, parent)
    local grids, view, ground = {}, VIEWS[1], GROUNDS[1]
    local viewChoice, groundChoice
    Text(ctx, parent, "Spellcraft review", "sectionTitle", 0, 0, 340)
    local rule = C.Divider(ctx, parent)
    rule:SetPoint("TOPLEFT", 0, -31)
    rule:SetPoint("TOPRIGHT", 0, -31)
    local caption = Text(ctx, parent, "", "supporting", 0, 85, 670)
    local captions = {
        ["Dark Iron"] = "Previous Dark Iron on the left · recalibrated steel on the right",
        ["Dark Iron enlarged"] = "Previous Dark Iron on the left · recalibrated steel on the right",
        Imbuement = "Simulated · eight schools · shared gameplay effects",
        ["Dense effects"] = "Simulated · two rows · simultaneous effects",
        Embers = "Same spell at three sizes · Spend and Restore animate the final column",
        Layouts = "Context preview · primary rows stay in place",
    }
    local function Set(nextView, nextGround, pose)
        if grids[view] and view ~= nextView then grids[view]:Hide() end
        view, ground = nextView, nextGround
        local grid = grids[view]
        if not grid then
            if view == "Imbuement" then grid = Effects.Imbuement(ctx, parent)
            elseif view == "Dense effects" then grid = Effects.Dense(ctx, parent)
            elseif view == "Embers" then grid = Effects.Embers(ctx, parent)
            elseif view == "Layouts" then grid = Layouts.Build(ctx, parent)
            else grid = BuildGrid(ctx, parent, view) end
            grid:SetPoint("TOPLEFT", 0, -GRID_TOP)
            grids[view] = grid
        end
        grid:ShowGround(ground)
        grid:Layout()
        grid:Show()
        if pose and pose.effectSize then grid:SetSizePose(pose.effectSize) end
        if pose and pose.emberPhase then grid:StageEmbers(pose.emberPhase) end
        if pose and pose.layoutId then grid:ShowArrangement(pose.layoutId, pose.layoutContext) end
        local detail = captions[view] or "Revision 2 on the left · Revision 3 on the right"
        if pose and pose.effectSize then
            local phase = pose.effectPhase
            local label = phase == "before" and "Previous accents · peak" or
                ("Elemental Release · " .. tostring(phase) .. (type(phase) == "number" and "%" or ""))
            detail = ("Simulated · %s · %d logical px · %s"):format(label, pose.effectSize, ground)
        end
        caption:SetText(detail)
        viewChoice:SetValue(view)
        groundChoice:SetValue(ground)
        parent:SetHeight(GRID_TOP + grid:GetHeight() + 4)
        return grid
    end
    local views = {}
    for i, item in ipairs(VIEWS) do
        views[i] = { value = item, label = item == "Craftsmanship" and "Detail" or item }
    end
    viewChoice = C.Dropdown(ctx, parent, 218, views, view, function(v) Set(v, ground) end)
    viewChoice:SetPoint("TOPLEFT", 0, -42)
    groundChoice = C.Segmented(ctx, parent, 200, GROUNDS, ground, function(v) Set(view, v) end)
    groundChoice:SetPoint("TOPLEFT", viewChoice, "TOPRIGHT", 12, 0)
    parent:HookScript("OnSizeChanged", function() if grids[view] then grids[view]:Layout() end end)
    Set(view, ground)
    return Set
end
