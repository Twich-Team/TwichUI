-- Heart Forge R3 candidate: the kit's geometry.json in one table, and static builders that follow it.
-- Selectable beside the earlier candidates in the Test Lab. No live data, masks, motion or secure frames.
local R = TwichUI
local C, Theme, Materials = R.DesignComponents, R.DesignTheme, R.StatusBarMaterials
local V = R.TestLab.HeartForgeView

-- Top-left logical units. A wider instrument adds the difference to the center slice and its rails.
local geometry = {
    vitals = { width = 344, height = 56, left = 72, right = 24, health = { 59, 9, 272, 18 }, power = { 59, 30, 272, 16 },
        socket = { 11.5, 3.5, 49, 49 }, gem = { 325.4, 21.4, 13.2, 13.2 }, widths = { 300, 344, 410 } },
    cast = { width = 256, height = 26, left = 26, right = 26, rail = { 11, 7, 234, 12 }, widths = { 212, 256, 322 },
        seconds = 219, gap = 5 },
}
V.r3 = { name = "R3", r3 = true, width = 344, castWidth = 256, geometry = geometry }

local root = [[Interface\AddOns\TwichUI_TestLab\media\HeartForge\r3\]]
local assets = {
    { "housing/vitals-left", 256, 128 }, { "housing/vitals-center", 512, 128 }, { "housing/vitals-right", 128, 128 },
    { "housing/cast-left", 128, 128 }, { "housing/cast-center", 512, 128 }, { "housing/cast-right", 128, 128 },
    { "housing/socket", 128, 128 }, { "housing/portrait-mask", 128, 128 },
    { "effects/health-grain", 512, 32 }, { "effects/power-grain", 512, 32 }, { "effects/cast-grain", 512, 32 },
    { "effects/healing", 512, 32 }, { "effects/wardglass", 512, 32 }, { "effects/vital-echo", 256, 32 },
    { "effects/ward-gem", 64, 64 }, { "effects/last-stand", 128, 128 }, { "effects/cast-flow", 64, 64 },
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
local function Slices(host, spec, kind, width)
    local function Part(name, x, w)
        return Texture(host, "ARTWORK", Path("housing/" .. kind .. "-" .. name), x, 0, w, spec.height)
    end
    local left = Part("left", 0, spec.left)
    local right = Part("right", width - spec.right, spec.right)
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

local function Number(view, owner, alignment)
    local text = C.Text(view.theme, view.readout, "gameplayValue", "", "bodyText")
    text:SetPoint(alignment or "CENTER", owner, alignment or "CENTER")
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

function V.R3Vitals(parent, theme, width)
    local spec = geometry.vitals
    width = width or spec.width
    local delta = width - spec.width
    local view = View(parent, theme, spec, width)
    Rail(view, "health", spec.health, delta, "living_vitals", "health-grain")
    Rail(view, "power", spec.power, delta, "refined_satin", "power-grain")
    view.health:SetStatusBarColor(theme:Color("success"))
    Slices(Host(view, 4), spec, "vitals", width)
    local face = Host(view, 5)
    local s = spec.socket
    Texture(face, "ARTWORK", Path("housing/socket"), s[1], s[2], s[3], s[4])
    view.sigil = Texture(face, "ARTWORK", Path("sigils/priest"), s[1], s[2], s[3], s[4], 1)
    view.rim = Texture(face, "ARTWORK", Path("effects/last-stand"), s[1], s[2], s[3], s[4], 2)
    view.rim:Hide()
    local g = spec.gem
    view.gem = Texture(face, "ARTWORK", Path("effects/ward-gem"), g[1] + delta, g[2], g[3], g[4], 1)
    view.gem:Hide()
    view.readout = Host(view, 7)
    view.healthText = Number(view, view.health)
    view.powerText = Number(view, view.power)
    return view
end

function V.R3Class(view, class)
    view.sigil:SetTexture(Path("sigils/" .. class:lower()))
end

-- Static percentages. The fill and its grain always take the same value.
function V.R3Set(view, key, value)
    view[key]:SetValue(value)
    view.grain[key]:SetValue(value)
end

-- Projected healing: starts where the client ends the health fill and is clipped to the well.
function V.R3Heal(view, value)
    local width, height = view.health:GetWidth(), view.health:GetHeight()
    local clip = CreateFrame("Frame", nil, view)
    clip:SetAllPoints(view.health)
    clip:SetClipsChildren(true)
    clip:SetFrameLevel(view:GetFrameLevel() + 3)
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
