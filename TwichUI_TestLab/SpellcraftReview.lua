-- Opt-in comparison using the action-bar renderer with fixed, noninteractive fixtures.
local R = TwichUI
local C, D = R.DesignComponents, R.DesignTheme
local Review = {}
R.TestLab.SpellcraftReview = Review

local SIZES = { 28, 32, 40 }
local WEIGHTS = { "Slim", "Medium", "Broad" }
local GROUNDS = { "Dark", "Bright", "Busy" }
local VIEWS = { "Materials", "States", "Dense rows" }
local STATES = {
    { "Neutral", "idle" }, { "Hover", "hover" }, { "Pressed", "pressed" },
    { "Cooling", "cooldown" }, { "Ready", "ready" }, { "Selected", "selected" },
    { "Selected + hover", "hoverSelected" }, { "Selected + cooling", "cooldownSelected" },
    { "Charges", "charges" }, { "Proc + charges", "chargesProc" },
}
local DENSE = { STATES[8], STATES[10] }
local ROW_HEIGHT, LABEL_WIDTH, GRID_TOP = 44, 150, 108

Review.poses = {}
for _, view in ipairs(VIEWS) do
    for _, ground in ipairs(GROUNDS) do
        if view ~= "Dense rows" or ground == "Busy" then
            local id = ("spellcraft-" .. view .. "-" .. ground):lower():gsub(" ", "-")
            Review.poses[#Review.poses + 1] = { page = "Spellcraft", id = id, spellcraft = view, ground = ground }
        end
    end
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
    local busy = C.Frame(ctx, "Frame", parent)
    busy:SetAllPoints()
    busy:SetFrameLevel(parent:GetFrameLevel())
    local grain = C.Art(ctx, busy, "Materials/worked_iron", "BACKGROUND")
    grain:SetAllPoints()
    -- Repeat light and dark patches around all specimens, independently of the game scene.
    local roles, patches = { "warmIvory", "moonlitSlate", "antiqueGold", "background", "mutedSilver" }, {}
    for i = 1, 12 do patches[i] = C.Fill(ctx, busy, roles[(i - 1) % #roles + 1], 1, "ARTWORK") end
    local function LayoutPatches()
        local step = parent:GetWidth() / #patches
        for i, patch in ipairs(patches) do
            patch:ClearAllPoints()
            patch:SetPoint("TOPLEFT", (i - 1) * step, -(i % 2) * 5)
            patch:SetPoint("BOTTOMRIGHT", busy, "BOTTOMLEFT", i * step - 4, (i % 2) * 8)
        end
    end
    parent:HookScript("OnSizeChanged", LayoutPatches)
    LayoutPatches()
    return function(ground)
        dark:SetShown(ground == "Dark")
        bright:SetShown(ground == "Bright")
        busy:SetShown(ground == "Busy")
    end
end

local function RowSpecs(view)
    if view == "States" then return STATES end
    if view == "Dense rows" then return DENSE end
    local rows = {}
    for _, material in ipairs(R.ActionBars.STYLES) do
        for _, weight in ipairs(WEIGHTS) do
            rows[#rows + 1] = { material.name, "idle", weight, material.id }
        end
    end
    return rows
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
    local dense = view == "Dense rows"
    local grid = C.Frame(ctx, "Frame", parent)
    grid:Hide()
    grid:SetPoint("TOPLEFT", 0, -GRID_TOP)
    local header, rowHeight = dense and 24 or 25, dense and 92 or ROW_HEIGHT
    local sets = dense and { 32 } or SIZES
    local columns, rows = {}, {}
    local left = dense and 0 or LABEL_WIDTH
    if dense then
        columns[1] = Text(ctx, grid, "32 logical px · 2 × 6 · Dark Iron · Medium", "supporting", 0, 0, 350)
    else
        if view == "States" then Text(ctx, grid, "Dark Iron · Medium", "supporting", 0, 0, LABEL_WIDTH - 5) end
        for i, size in ipairs(sets) do
            columns[i] = Text(ctx, grid, size .. " logical px", "supporting", 0, 0, 100)
            columns[i]:SetJustifyH("CENTER")
        end
    end
    for i, spec in ipairs(RowSpecs(view)) do
        local row = C.Frame(ctx, "Frame", grid)
        row:SetHeight(rowHeight)
        row:SetPoint("TOPLEFT", 0, -header - (i - 1) * rowHeight)
        row:SetPoint("TOPRIGHT", 0, -header - (i - 1) * rowHeight)
        local scene = C.Frame(ctx, "Frame", row)
        scene:SetPoint("TOPLEFT", left, dense and -19 or -2)
        scene:SetPoint("BOTTOMRIGHT", -1, 2)
        local ground = Ground(ctx, scene)
        Text(ctx, row, spec[1], "controlLabel", 0, spec[3] and 4 or dense and 0 or 13, LABEL_WIDTH - 5)
        if spec[3] then Text(ctx, row, spec[3], "supporting", 0, 22, LABEL_WIDTH - 5) end
        local specimens = {}
        for j, size in ipairs(sets) do
            local config = {}
            for key, setting in pairs(R.ActionBars.SETTINGS) do config[key] = setting.default end
            config.size, config.frame, config.trimWeight = size, spec[4] or "iron", (spec[3] or "Medium"):lower()
            config.buttons, config.perLine, config.spacing = dense and 12 or 1, dense and 6 or 1, 2
            config.numbers, config.procMotion = "on", "still"
            specimens[j] = SamplePair(ctx, scene, config, spec[2], ((i - 1) * #sets + j - 1) % 12 + 1)
        end
        rows[i] = { ground = ground, pairs = specimens }
    end

    function grid:Layout()
        self:SetWidth(math.min(parent:GetWidth(), 680))
        local step = (self:GetWidth() - left) / #sets
        for i, text in ipairs(columns) do
            if not dense then
                text:ClearAllPoints()
                text:SetPoint("TOP", self, "TOPLEFT", left + (i - .5) * step, 0)
            end
        end
        for _, row in ipairs(rows) do
            for j, pair in ipairs(row.pairs) do
                for i, sample in ipairs(pair) do
                    sample.host:ClearAllPoints()
                    local offset = dense and (sample.host:GetWidth() / 2 + 10) or 23
                    sample.host:SetPoint("TOP", sample.host:GetParent(), "TOPLEFT",
                        (j - .5) * step + (i == 1 and -offset or offset),
                        -(dense and 2 or (rowHeight - 4 - pair.config.size) / 2))
                end
            end
        end
    end
    grid:SetHeight(header + #rows * rowHeight)
    grid:HookScript("OnShow", function()
        for _, row in ipairs(rows) do
            for _, pair in ipairs(row.pairs) do
                for i, specimen in ipairs(pair) do
                    specimen.sample:Update(pair.config, pair.scene,
                        { isolated = true, variant = i == 2 and "spellcraft" or nil, iconIndex = pair.iconIndex })
                end
            end
        end
    end)
    grid:HookScript("OnHide", function()
        for _, row in ipairs(rows) do
            for _, pair in ipairs(row.pairs) do
                for _, specimen in ipairs(pair) do specimen.sample:ClearPose() end
            end
        end
    end)
    function grid:ShowGround(ground)
        for _, row in ipairs(rows) do row.ground(ground) end
        self.ground = ground
    end
    function grid:ReviewDetails()
        return { caption = view .. " · " .. self.ground }
    end
    function grid:CheckFixture(t, prefix)
        local count, matched, nativeIcons, variants, geometry = 0, true, true, true, true
        for _, row in ipairs(rows) do
            for _, pair in ipairs(row.pairs) do
                for i = 1, pair.config.buttons do
                    local before, after = pair[1].sample.cells[i], pair[2].sample.cells[i]
                    local icon = before.icon:GetTexture()
                    count = count + 1
                    nativeIcons = nativeIcons and type(icon) == "number" and icon > 0
                    matched = matched and icon == after.icon:GetTexture()
                    variants = variants and before.twichSocketVariant == nil and after.twichSocketVariant == "spellcraft"
                    geometry = geometry and before:GetWidth() == pair.config.size and before:GetHeight() == pair.config.size
                        and after:GetWidth() == before:GetWidth() and after:GetHeight() == before:GetHeight()
                        and C.InScrollViewport(before, true) and C.InScrollViewport(after, true)
                end
            end
        end
        t:Fact(prefix .. ".fixture", self:ReviewDetails().caption)
        t:Fact(prefix .. ".pairs", count)
        t:Fact(prefix .. ".logical.socket.sizes", dense and "32" or "28,32,40")
        local pixels = D.PixelsPerUnit(self)
        t:Fact(prefix .. ".physical.socket.widths", dense and ("%.2f"):format(32 * pixels)
            or ("%.2f,%.2f,%.2f"):format(28 * pixels, 32 * pixels, 40 * pixels))
        t:Check(matched and nativeIcons, "matched pairs use identical native spell icon file IDs")
        t:Check(variants, "each pair used approved and Spellcraft renderer variants")
        t:Check(geometry, "all socket pairs match their requested logical size and fit the viewport")
    end
    return grid
end

function Review.Build(ctx, parent)
    local grids, view, ground = {}, VIEWS[1], GROUNDS[1]
    local viewChoice, groundChoice
    Text(ctx, parent, "Spellcraft socket comparison", "sectionTitle", 0, 0, 340)
    local rule = C.Divider(ctx, parent)
    rule:SetPoint("TOPLEFT", 0, -31)
    rule:SetPoint("TOPRIGHT", 0, -31)
    Text(ctx, parent, "2.8 trim on the left · Spellcraft candidate on the right", "supporting", 0, 85, 410)
    local function Set(nextView, nextGround)
        if grids[view] and view ~= nextView then grids[view]:Hide() end
        view, ground = nextView, nextGround
        local grid = grids[view]
        if not grid then
            grid = BuildGrid(ctx, parent, view)
            grids[view] = grid
        end
        grid:ShowGround(ground)
        grid:Layout()
        grid:Show()
        viewChoice:SetValue(view)
        groundChoice:SetValue(ground)
        parent:SetHeight(GRID_TOP + grid:GetHeight() + 4)
        return grid
    end
    viewChoice = C.Segmented(ctx, parent, 294, VIEWS, view, function(v) Set(v, ground) end)
    viewChoice:SetPoint("TOPLEFT", 0, -42)
    groundChoice = C.Segmented(ctx, parent, 200, GROUNDS, ground, function(v) Set(view, v) end)
    groundChoice:SetPoint("TOPLEFT", viewChoice, "TOPRIGHT", 12, 0)
    parent:HookScript("OnSizeChanged", function() if grids[view] then grids[view]:Layout() end end)
    Set(view, ground)
    return Set
end
