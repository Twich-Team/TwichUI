-- Heart Forge R3 candidate: the kit's geometry.json in one table, and static builders that follow it.
-- Selectable beside the earlier candidates in the Test Lab. No live data, masks, motion or secure frames.
local R = TwichUI
local C, Theme, Materials = R.DesignComponents, R.DesignTheme, R.StatusBarMaterials
local V = R.TestLab.HeartForgeView

-- Top-left logical units. A wider instrument adds the difference to the center slice and its rails.
local geometry = {
    vitals = { width = 344, height = 56, left = 72, right = 24, health = { 59, 9, 272, 18 }, power = { 59, 30, 272, 16 },
        socket = { 11.5, 3.5, 49, 49 },
        -- Fitted candidate: each fill is a parallelogram that starts along the socket diamond's edge. lean is how far
        -- the far side of the rail sits left of the near one; from and to bound what is drawn.
        fitted = { from = 40, to = 332, health = { 59.5, 9, 282.4, 18, lean = 18 }, power = { 58.5, 30, 282.4, 16, lean = 16 } },
        label = 195, gem = { 325.4, 21.4, 13.2, 13.2 }, widths = { 300, 344, 410 } },
    cast = { width = 256, height = 26, left = 26, right = 26, rail = { 11, 7, 234, 12 }, widths = { 212, 256, 322 },
        seconds = 219, gap = 5 },
}
V.r3 = { name = "R3", r3 = true, width = 344, castWidth = 256, geometry = geometry }

local root = [[Interface\AddOns\TwichUI_TestLab\media\HeartForge\r3\]]
local assets = {
    { "housing/vitals-left", 256, 128 }, { "housing/vitals-left-fit", 256, 128 },
    { "housing/vitals-center", 512, 128 }, { "housing/vitals-right", 128, 128 },
    { "housing/vitals-right-fit", 128, 128 },
    { "housing/cast-left", 128, 128 }, { "housing/cast-center", 512, 128 }, { "housing/cast-right", 128, 128 },
    { "housing/socket", 128, 128 }, { "housing/portrait-mask", 128, 128 },
    { "effects/health-grain", 512, 32 }, { "effects/power-grain", 512, 32 }, { "effects/cast-grain", 512, 32 },
    { "effects/healing", 512, 32 }, { "effects/wardglass", 512, 32 }, { "effects/vital-echo", 256, 32 },
    { "effects/ward-gem", 64, 64 }, { "effects/last-stand", 128, 128 }, { "effects/cast-flow", 64, 64 },
    { "sigils/rogue-lift", 128, 128 },
}
for _, class in ipairs(V.classes) do assets[#assets + 1] = { "sigils/" .. class:lower(), 128, 128 } end

local registered
local function Path(name)
    local registry = R.Experience.Assets
    if not registered then
        for _, asset in ipairs(assets) do
            registry.Define("heartforge.r3." .. asset[1], { file = root .. asset[1]:gsub("/", "\\") .. ".tga",
                width = asset[2], height = asset[3], blend = "BLEND", tint = true, status = "candidate" })
        end
        registered = true
    end
    return registry.Path(assert(registry.Get("heartforge.r3." .. name), name))
end

local check
function V.CheckR3Assets()
    check = check or CreateFrame("Frame"):CreateTexture()
    local results = {}
    for _, asset in ipairs(assets) do
        local ok, result = pcall(check.SetTexture, check, Path(asset[1]))
        results[asset[1]] = ok and result ~= false and "assigned" or "rejected"
    end
    check:SetTexture(nil)
    return results
end

local function Host(view, level)
    local host = CreateFrame("Frame", nil, view)
    host:SetAllPoints(view)
    host:SetFrameLevel(view:GetFrameLevel() + level)
    host:EnableMouse(false)
    return host
end

local function Texture(parent, layer, file, x, y, width, height, sublevel)
    local texture = parent:CreateTexture(nil, layer, nil, sublevel)
    assert(texture:SetTexture(file) ~= false, file)
    texture:SetTexCoord(0, 1, 0, 1)
    if texture.SetSnapToPixelGrid then texture:SetSnapToPixelGrid(true) end
    if texture.SetTexelSnappingBias then texture:SetTexelSnappingBias(0) end
    texture:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    texture:SetSize(width, height)
    return texture
end

local function Bar(parent, owner, level, rail, width, file)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetSize(width, rail[4])
    bar:SetPoint("TOPLEFT", owner, "TOPLEFT", rail[1], -rail[2])
    bar:SetFrameLevel(owner:GetFrameLevel() + level)
    assert(bar:SetStatusBarTexture(file) ~= false, file)
    bar:SetMinMaxValues(0, 100)
    bar:SetValue(0)
    return bar
end

-- The trim: fixed end slices and a center stretched between them.
local function Slices(host, spec, kind, width, fit)
    local function Part(name, x, w)
        return Texture(host, "ARTWORK", Path("housing/" .. kind .. "-" .. name), x, 0, w, spec.height)
    end
    local left = Part("left" .. (fit or ""), 0, spec.left)
    local right = Part("right" .. (fit or ""), width - spec.right, spec.right)
    local center = Part("center", spec.left, width - spec.left - spec.right)
    center:ClearAllPoints()
    center:SetPoint("TOPLEFT", left, "TOPRIGHT")
    center:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT")
end

-- One rail: charcoal track, shared material, and the grain as a sibling fed the same value so it ends with the fill.
local function Rail(view, key, rail, delta, material, grain)
    local width = rail[3] + delta
    Texture(view, "BACKGROUND", Theme.Root .. [[StatusBars\charcoal_track.tga]], rail[1], rail[2], width, rail[4])
    view[key] = Bar(view, view, 1, rail, width, Materials.Path(material))
    view.grain[key] = Bar(view, view, 2, rail, width, Path("effects/" .. grain))
end

local function Clip(view, level)
    local clip = CreateFrame("Frame", nil, view)
    clip:SetClipsChildren(true)
    clip:SetFrameLevel(view:GetFrameLevel() + level)
    return clip
end

-- Slant a region's near or far horizontal side left. Health leans at the top and power at the bottom, following the
-- diamond. The client applies it to the drawn quad, so a fill keeps its exact width on every row and empty stays empty.
local function Shear(region, key, lean)
    if not region.SetVertexOffset then return false end
    local left, right = 1, 3
    if key == "power" then left, right = 2, 4 end
    region:SetVertexOffset(left, -lean, 0)
    region:SetVertexOffset(right, -lean, 0)
    return true
end

-- A clear window over the fitted rail, from the socket to the cap, that slanted quads may fill.
local function Window(view, key, level, to)
    local spec = geometry.vitals.fitted
    local clip = Clip(view, level)
    clip:SetPoint("TOPLEFT", view, "TOPLEFT", spec.from, -spec[key][2])
    clip:SetSize((to or spec.to) + view.delta - spec.from, spec[key][4])
    return clip
end

-- The fills, their grain and the crystal of one rail share one clipping window; each bar keeps its own level.
local function Sheared(view, key, level, file)
    local rail = geometry.vitals.fitted[key]
    view.windows[key] = view.windows[key] or Window(view, key, 1)
    local bar = Bar(view.windows[key], view, level, rail, rail[3] + view.delta, file)
    Shear(assert(bar:GetStatusBarTexture()), key, rail.lean)
    return bar
end

local function FittedRail(view, key, material, grain)
    local spec = geometry.vitals.fitted
    local rail = spec[key]
    Texture(view, "BACKGROUND", Theme.Root .. [[StatusBars\charcoal_track.tga]], spec.from, rail[2],
        spec.to + view.delta - spec.from, rail[4])
    view[key] = Sheared(view, key, 2, Materials.Path(material))
    view.grain[key] = Sheared(view, key, 3, Path("effects/" .. grain))
end

local function Number(view, owner, x, alignment)
    local text = C.Text(view.theme, view.readout, "gameplayValue", "", "bodyText")
    text:SetPoint(alignment or "CENTER", owner, alignment or "CENTER", x or 0, 0)
    text:SetJustifyH(alignment or "CENTER")
    text:SetWordWrap(false)
    C.TextShadow(text, 2)
    return text
end

local function View(parent, theme, spec, width)
    local view = C.Frame(theme, "Frame", parent)
    view.theme, view.grain = theme, {}
    view:SetSize(width, spec.height)
    view:EnableMouse(false)
    view:Hide()
    return view
end

function V.R3Vitals(parent, theme, width, fitted)
    local spec = geometry.vitals
    width = width or spec.width
    local delta = width - spec.width
    local view = View(parent, theme, spec, width)
    view.delta, view.fitted, view.windows = delta, fitted, {}
    if fitted then
        FittedRail(view, "health", "living_vitals", "health-grain")
        FittedRail(view, "power", "refined_satin", "power-grain")
    else
        Rail(view, "health", spec.health, delta, "living_vitals", "health-grain")
        Rail(view, "power", spec.power, delta, "refined_satin", "power-grain")
    end
    V.R3Color(view, "health", theme:Color("success"))
    Slices(Host(view, 7), spec, "vitals", width, fitted and "-fit")
    local face = Host(view, 8)
    local s = spec.socket
    Texture(face, "ARTWORK", Path("housing/socket"), s[1], s[2], s[3], s[4])
    view.sigil = Texture(face, "ARTWORK", Path("sigils/priest"), s[1], s[2], s[3], s[4], 1)
    view.rim = Texture(face, "ARTWORK", Path("effects/last-stand"), s[1], s[2], s[3], s[4], 2)
    view.rim:Hide()
    local g = spec.gem
    view.gem = Texture(face, "ARTWORK", Path("effects/ward-gem"), g[1] + delta, g[2], g[3], g[4], 1)
    view.gem:Hide()
    view.readout = Host(view, 10)
    -- Numbers stay where the kit centers them.
    local function Centre(key)
        local rail = fitted and spec.fitted[key]
        return rail and spec.label - rail[1] - rail[3] / 2 or 0
    end
    view.healthText = Number(view, view.health, Centre("health"))
    view.powerText = Number(view, view.power, Centre("power"))
    return view
end

function V.R3Class(view, class, lifted)
    view.sigil:SetTexture(Path("sigils/" .. class:lower() .. (lifted and "-lift" or "")))
end

-- Static percentages. The fill and its grain always take the same value.
function V.R3Set(view, key, value)
    view[key]:SetValue(value)
    view.grain[key]:SetValue(value)
end

function V.R3Color(view, key, r, g, b)
    view[key]:SetStatusBarColor(r, g, b)
end

-- Projected healing: starts where the client ends the health fill and is clipped to the well.
function V.R3Heal(view, value)
    local width, height = view.health:GetWidth(), view.health:GetHeight()
    local clip
    if view.fitted then
        clip = Window(view, "health", 5)
    else
        clip = CreateFrame("Frame", nil, view)
        clip:SetAllPoints(view.health)
        clip:SetClipsChildren(true)
        clip:SetFrameLevel(view:GetFrameLevel() + 3)
    end
    local bar = CreateFrame("StatusBar", nil, clip)
    bar:SetSize(width, height)
    bar:SetPoint("TOPLEFT", assert(view.health:GetStatusBarTexture()), "TOPRIGHT")
    bar:SetFrameLevel(view:GetFrameLevel() + 3)
    assert(bar:SetStatusBarTexture(Path("effects/healing")) ~= false, "healing")
    local r, g, b = view.theme:Color("success")
    local tr, tg, tb = view.theme:Color("bodyText")
    bar:SetStatusBarColor(r + (tr - r) * .44, g + (tg - g) * .44, b + (tb - b) * .44)
    bar:SetAlpha(.9)
    bar:SetMinMaxValues(0, 100)
    bar:SetValue(value)
    if view.fitted then
        bar:SetFrameLevel(view:GetFrameLevel() + 5)
        Shear(assert(bar:GetStatusBarTexture()), "health", geometry.vitals.fitted.health.lean)
    end
    view.heal = bar
    return bar
end

-- Protection covers the full health height from the right, against maximum health. It fills one rail at most.
function V.R3Ward(view, value)
    local spec = geometry.vitals
    local bar = Bar(view, view, 3, spec.health, view.health:GetWidth(), Path("effects/wardglass"))
    bar:SetReverseFill(true)
    bar:SetAlpha(.69)
    bar:SetValue(value)
    view.ward = bar
    view.gem:SetShown(value > 0)
    return bar
end

function V.R3Cast(parent, theme, width)
    local spec = geometry.cast
    width = width or spec.width
    local delta = width - spec.width
    local view = View(parent, theme, spec, width)
    Rail(view, "bar", spec.rail, delta, "gilded_enamel", "cast-grain")
    view.bar:SetStatusBarColor(theme:Color("frameAccent"))
    Slices(Host(view, 4), spec, "cast", width)
    view.readout = Host(view, 7)
    view.caption = Number(view, view)
    -- The spell name stops before the space kept for the seconds.
    view.caption:SetWidth(2 * (spec.seconds - 20) - spec.width + delta)
    view.seconds = C.Text(theme, view.readout, "gameplayValue", "", "bodyText")
    view.seconds:SetPoint("CENTER", view, "LEFT", spec.seconds + delta, 0)
    C.TextShadow(view.seconds, 2)
    return view
end

-- The streak sits just inside the client's fill edge and is clipped at both ends of the rail.
function V.R3CastFlow(view, value)
    local clip = CreateFrame("Frame", nil, view)
    clip:SetAllPoints(view.bar)
    clip:SetClipsChildren(true)
    clip:SetFrameLevel(view:GetFrameLevel() + 3)
    local streak = clip:CreateTexture(nil, "ARTWORK")
    streak:SetTexture(Path("effects/cast-flow"))
    streak:SetSize(10, geometry.cast.rail[4])
    streak:SetPoint("RIGHT", assert(view.bar:GetStatusBarTexture()), "RIGHT")
    streak:SetShown(value > 0 and value < 100)
    view.flow = streak
    return streak
end

-- R3.1 review treatments. R3 above stays as the control.

-- The kit proof's fill tints, asked for by the owner as an isolated comparison preset. Test Lab only: these are not
-- theme tokens and never reach a profile.
local preset = { health = { 88, 139, 53 }, MANA = { 23, 108, 170 }, RAGE = { 191, 68, 51 }, ENERGY = { 236, 194, 59 },
    cast = { 214, 156, 55 }, heal = { 145, 236, 199 }, edge = { 255, 218, 140 } }
V.r3.preset = preset

local function Color(key)
    local c = preset[key]
    return c[1] / 255, c[2] / 255, c[3] / 255
end

function V.R3Preset(view, token)
    if view.bar then return view.bar:SetStatusBarColor(Color("cast")) end
    V.R3Color(view, "health", Color("health"))
    V.R3Color(view, "power", Color(token))
end

-- A line of exactly so many screen pixels in the frame's units.
local function Pixels(count)
    local _, height = GetPhysicalScreenSize()
    return count * 768 / height / UIParent:GetEffectiveScale()
end

local function Line(parent, fill, pixels, x, reach, r, g, b)
    local line = parent:CreateTexture(nil, "OVERLAY")
    line:SetColorTexture(r, g, b)
    line:SetWidth(Pixels(pixels))
    line:SetPoint("TOPRIGHT", fill, "TOPRIGHT", -x, reach)
    line:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", -x, -reach)
    return line
end

-- Protection that leaves health readable: a strong crystal under the fill, which only shows over the empty well, and a
-- light one over it. Draw order does the split, so it follows any fill shape and nothing reads a value.
--
-- The health boundary, by style: "fine" is a one pixel warm highlight; "adaptive" adds the two pixel ivory boundary
-- only inside the crystal's own rectangle, so the client shows it exactly where the crystal meets health; "strong" is
-- the earlier solid line, kept for comparison.
function V.R3ClearWard(view, value, style)
    local function Crystal(level, alpha)
        local bar = Sheared(view, "health", level, Path("effects/wardglass"))
        bar:SetReverseFill(true)
        bar:SetAlpha(alpha)
        bar:SetValue(value)
        Shear(assert(bar:GetStatusBarTexture()), "health", geometry.vitals.fitted.health.lean)
        return bar
    end
    view.wardUnder = Crystal(1, .5)
    view.wardOver = Crystal(4, .34)
    view.gem:SetShown(value > 0)
    style = style or "adaptive"
    local fill = assert(view.health:GetStatusBarTexture())
    local lean = geometry.vitals.fitted.health.lean
    -- At full the line sits just past the cap's cut, so nothing shows beside it.
    local window = Window(view, "health", 6)
    local function Mark(parent, pixels, r, g, b)
        local line = Line(parent, fill, pixels, 0, 0, r, g, b)
        Shear(line, "health", lean)
        return line
    end
    local ivory = { view.theme:Color("bodyText") }
    if style == "strong" then
        view.edge = Mark(window, 2, ivory[1], ivory[2], ivory[3])
        return
    end
    local c = preset.edge
    view.edge = Mark(window, 1, c[1] / 255, c[2] / 255, c[3] / 255)
    -- Partly clear, so the sliver of fill at 1% still shows through it.
    view.edge:SetAlpha(.6)
    if style == "adaptive" then
        local crystal = assert(view.wardOver:GetStatusBarTexture())
        local shown = CreateFrame("Frame", nil, window)
        shown:SetClipsChildren(true)
        shown:SetFrameLevel(view:GetFrameLevel() + 6)
        shown:SetPoint("TOPLEFT", crystal, "TOPLEFT", -lean, 0)
        shown:SetPoint("BOTTOMRIGHT", crystal, "BOTTOMRIGHT")
        view.edgeStrong = Mark(shown, 2, ivory[1], ivory[2], ivory[3])
    end
end

-- Paler and lighter in weight than health.
function V.R3Mint(view)
    view.heal:SetStatusBarColor(Color("heal"))
    view.heal:SetAlpha(.85)
end

-- The total the capped bar cannot show, above the right cap and clear of the health numbers. Fixtures only.
function V.R3Absorb(view, text)
    view.absorb = C.Text(view.theme, view.readout, "supporting", text, "bodyText")
    view.absorb:SetPoint("BOTTOMRIGHT", view, "TOPRIGHT", -2, -3)
    C.TextShadow(view.absorb, 2)
    return view.absorb
end

-- The cast's leading edge: a honey gold tip at the top and at the bottom of the rail, tapering away before the name, so
-- nothing stands between the letters like a text cursor. Static. It sits under the lettering and is held off the pointed ends.
function V.R3CastEdge(view)
    local host = Clip(view, 6)
    host:SetPoint("TOPLEFT", view.bar, "TOPLEFT", 4, 1)
    host:SetPoint("BOTTOMRIGHT", view.bar, "BOTTOMRIGHT", -4, -1)
    local fill = assert(view.bar:GetStatusBarTexture())
    local c = preset.edge
    view.edge = {}
    -- { top of the piece below the rail's top, its height, screen pixels wide, alpha }
    for i, piece in ipairs({ { -1, 3, 2, 1 }, { 2, 1.5, 1, .45 }, { 8.5, 1.5, 1, .45 }, { 10, 3, 2, 1 } }) do
        local line = host:CreateTexture(nil, "OVERLAY")
        line:SetColorTexture(c[1] / 255, c[2] / 255, c[3] / 255)
        line:SetAlpha(piece[4])
        line:SetSize(Pixels(piece[3]), piece[2])
        line:SetPoint("TOPRIGHT", fill, "TOPRIGHT", 0, -piece[1])
        view.edge[i] = line
    end
end

-- What the client actually holds for a fill: texture, vertex tint, alpha, blend and draw layer.
function V.R3Audit(bar)
    local fill = bar:GetStatusBarTexture()
    local r, g, b, a = fill:GetVertexColor()
    return ("texture=%s tint=%.0f,%.0f,%.0f,%.2f alpha=%.2f bar-alpha=%.2f blend=%s layer=%s"):format(
        tostring(fill:GetTexture()):gsub("%s", "_"), r * 255, g * 255, b * 255, a or 1, fill:GetAlpha(), bar:GetAlpha(),
        tostring(fill:GetBlendMode()), tostring((fill:GetDrawLayer())))
end
