-- Visual Tempering profiles. Live vitals and review fixtures use the same renderer.
local R = TwichUI
local C, Theme, Materials = R.DesignComponents, R.DesignTheme, R.StatusBarMaterials
local Assets
local previousSignature = { name = "Previous Signature", width = 352, diamond = 55, chassis = 48, health = 18, mana = 6,
    castWidth = 272, castHeight = 24, healthMaterial = "refined_satin", shade = .39 }
local reconstructedSignature = { name = "Reconstructed Signature", width = 352, diamond = 49, chassis = 60, health = 14, mana = 6,
    castWidth = 272, castHeight = 26, healthMaterial = "living_vitals", shade = .58, reconstructed = true }
local V = { bottom = 230, castBottom = 196, default = "signature",
    previousSignature = previousSignature,
    reconstructedSignature = reconstructedSignature,
    order = { "compact", "signature", "expanded" },
    profiles = {
        compact = { name = "Compact", width = 326, diamond = 53, chassis = 42, health = 16, mana = 5,
            castWidth = 246, castHeight = 22, healthMaterial = "living_vitals", shade = .48 },
        signature = { name = "Signature", width = 344, diamond = 49, chassis = 54, health = 20, mana = 8,
            castWidth = 256, castHeight = 26, healthMaterial = "living_vitals", shade = .60, reconstructed = true, second = true },
        expanded = { name = "Expanded", width = 374, diamond = 57, chassis = 52, health = 20, mana = 7,
            castWidth = 294, castHeight = 26, healthMaterial = "quiet_ink", shade = .34 },
    },
}
R.TestLab.HeartForgeView = V

local root = [[Interface\AddOns\TwichUI_TestLab\media\HeartForge\]]
local classes = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local names = { "Warrior", "Paladin", "Hunter", "Rogue", "Priest", "Shaman", "Mage", "Warlock", "Druid" }
V.classes, V.classNames = classes, names
local classAssets, assetOrder = {}, {}
local layeredAssets = {}
local emblemLift = { WARRIOR = .23, ROGUE = .27, HUNTER = .18, SHAMAN = .2 }
local materialNames = {}
for _, material in ipairs(Materials and Materials.materials or {}) do materialNames[material[1]] = material[2] end

function V.Geometry(profile)
    profile = profile or V.profiles[V.default]
    local cap = profile.chassis / 2
    if profile.second then
        local y = 1
        local row = profile.chassis / 64
        return {
            width = profile.width, height = profile.chassis + 2,
            chassisLeft = 13, chassisTop = y, chassisWidth = profile.width - 13, cap = cap,
            diamondTop = 2, fillLeft = 47, fillWidth = profile.width - 47 - 16, healthTop = y + 14 * row,
            powerLeft = 43, powerWidth = profile.width - 43 - 23, powerTop = y + 43.6 * row,
            resourceTop = profile.chassis + 2,
        }
    end
    if profile.reconstructed then
        local top, x = 1, 15
        local row = profile.chassis / 64
        -- The main cavity is source rows 14–38. The lower cavity spans 45–52.
        return {
            width = profile.width, height = profile.chassis + 2,
            chassisLeft = x, chassisTop = top, chassisWidth = profile.width - x, cap = cap,
            diamondTop = 5, fillLeft = 47, fillWidth = profile.width - 47 - 17, healthTop = top + 14 * row,
            powerLeft = x + cap, powerWidth = profile.width - x - cap - 22, powerTop = top + 45 * row,
            forecastTop = top + 29.5 * row, forecastHeight = 8.5 * row, resourceTop = top + profile.chassis + 2,
        }
    end
    local top = math.floor((profile.diamond - profile.chassis) / 2)
    local inset = profile.diamond + 4
    return {
        width = profile.width, height = profile.diamond + 3,
        chassisLeft = 22, chassisTop = top, chassisWidth = profile.width - 22, cap = cap,
        fillLeft = inset, fillWidth = profile.width - inset - math.ceil(.75 * cap),
        -- Insets follow the interior bands of the 64-pixel source housing.
        healthTop = top + 13 / 64 * profile.chassis,
        powerTop = top + 44 / 64 * profile.chassis,
        resourceTop = top + profile.chassis + 2,
    }
end
local function Define(name, width, height, tint)
    local id = "heartforge." .. name
    Assets.Define(id, { file = root .. name:gsub("/", "\\") .. ".tga", width = width, height = height,
        blend = "BLEND", tint = tint == true, status = "candidate" })
    assetOrder[#assetOrder + 1] = name
end
local function RegisterAssets()
    if Assets then return end
    Assets = R.Experience.Assets
    for _, part in ipairs({ "left", "center", "right" }) do
        local width = part == "center" and 64 or 32
        Define("housing/vitals-" .. part, width, 64)
        Define("housing/cast-" .. part, width, 32)
    end
    Define("housing/diamond-socket", 128, 128)
    for _, class in ipairs(classes) do
        classAssets[class] = "sigils/" .. class:lower()
        Define(classAssets[class], 128, 128)
    end
    Define("effects/diamond-rim-mask", 128, 128, true)
    Define("effects/wardglass", 256, 64, true)
    Define("effects/healing-prediction", 256, 64, true)
    Define("effects/cast-leading-edge", 128, 32, true)
end

local function Path(name)
    RegisterAssets()
    return Assets.Path(assert(Assets.Get("heartforge." .. name), name))
end

local function RegisterLayeredAssets()
    RegisterAssets()
    if #layeredAssets > 0 then return end
    local function Add(name, width, height, tint)
        local id = "heartforge.v2." .. name
        Assets.Define(id, { file = root .. [[v2\]] .. name:gsub("/", "\\") .. ".tga", width = width, height = height,
            blend = "BLEND", tint = tint == true, status = "candidate" })
        layeredAssets[#layeredAssets + 1] = name
    end
    for _, part in ipairs({ "left", "center", "right" }) do
        local width = part == "center" and 128 or 64
        Add("housing/vitals-v2-" .. part, width, 128)
        Add("housing/vitals-v2-trim-" .. part, width, 128)
        Add("housing/cast-v2-" .. part, width, 64)
        Add("housing/cast-v2-trim-" .. part, width, 64)
        Add("masks/vitals-v2-health-window-" .. part, width, 128)
        Add("masks/vitals-v2-power-window-" .. part, width, 128)
        Add("masks/cast-v2-window-" .. part, width, 64)
    end
    Add("housing/diamond-socket-v2", 128, 128)
    Add("effects/wardglass-v2", 256, 64, true)
    Add("effects/healing-prediction-v2", 256, 64, true)
    Add("masks/vitals-v2-health-window", 512, 32)
    Add("masks/vitals-v2-power-window", 512, 32)
    Add("masks/cast-v2-window", 512, 32)
end

local function LayeredPath(name)
    RegisterLayeredAssets()
    return Assets.Path(assert(Assets.Get("heartforge.v2." .. name), name))
end

local function Art(parent, layer, part, sublevel)
    local texture = parent:CreateTexture(nil, layer, nil, sublevel)
    assert(texture:SetTexture(Path(part)) ~= false, part)
    return texture
end

local function Snap(texture)
    if texture.SetSnapToPixelGrid then texture:SetSnapToPixelGrid(true) end
    if texture.SetTexelSnappingBias then texture:SetTexelSnappingBias(0) end
end

local function Housing(parent, kind, x, y, w, h, cap, muted)
    local left = Art(parent, "BACKGROUND", "housing/" .. kind .. "-left")
    local right = Art(parent, "BACKGROUND", "housing/" .. kind .. "-right")
    local center = Art(parent, "BACKGROUND", "housing/" .. kind .. "-center")
    left:SetSize(cap, h)
    right:SetSize(cap, h)
    left:SetPoint("TOPLEFT", x, -y)
    right:SetPoint("TOPLEFT", x + w - cap, -y)
    center:SetHeight(h)
    center:SetPoint("LEFT", left, "RIGHT")
    center:SetPoint("RIGHT", right, "LEFT")
    if parent.second then Snap(left); Snap(center); Snap(right) end
    if muted then
        local r, g, b = parent.theme:Color("supportText")
        -- A light attenuation leaves the existing bronze and cavity detail intact.
        r, g, b = .55 + .45 * r, .55 + .45 * g, .55 + .45 * b
        left:SetVertexColor(r, g, b)
        center:SetVertexColor(r, g, b)
        right:SetVertexColor(r, g, b)
    end
end

local function Bar(parent, w, h, path, role, alpha)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetSize(w, h)
    -- The shared finish helper reads widget values in Lua. Use its material paths directly.
    assert(bar:SetStatusBarTexture(path) ~= false, "Heart Forge material")
    bar:SetStatusBarColor(parent.theme:Color(role))
    if alpha then bar:SetAlpha(alpha) end
    return bar
end

local function Lane(parent, x, y, w, h, path, role, alpha)
    local bar = Bar(parent, w, h, path, role, alpha)
    bar:SetPoint("TOPLEFT", x, -y)
    return bar
end

local function DiagnosticRow(parent, index, role, name)
    local y = 7 + 15 * (index - 1)
    local bar = Lane(parent, 132, y, 153, 5, Materials.Path("living_vitals"), role)
    local label = C.Text(parent.theme, bar, "supporting", name)
    label:SetPoint("RIGHT", bar, "LEFT", -8, 0)
    local limit = C.Text(parent.theme, bar, "supporting", "+")
    limit:SetPoint("LEFT", bar, "RIGHT", 4, 0)
    limit:SetAlpha(0)
    return bar, limit
end

function V.SetClass(view, class)
    local asset = classAssets[class]
    local shown = asset ~= nil and view.sigil:SetTexture(Path(asset)) ~= false
    view.sigil:SetShown(shown)
    local lift = emblemLift[class]
    local lit = shown and lift ~= nil and view.sigilLift:SetTexture(Path(asset)) ~= false
    if lit then view.sigilLift:SetAlpha(lift) end
    view.sigilLift:SetShown(lit)
end

local function Mix(theme, r, g, b, role, weight)
    local targetR, targetG, targetB = theme:Color(role)
    return r + (targetR - r) * weight, g + (targetG - g) * weight, b + (targetB - b) * weight
end

function V.SetPowerColor(view, r, g, b)
    if view.reconstructed then r, g, b = Mix(view.theme, r, g, b, "selectionBackground", .28) end
    view.power:SetStatusBarColor(r, g, b)
end

local function Track(bar)
    local texture = bar:CreateTexture(nil, "BACKGROUND")
    texture:SetAllPoints()
    texture:SetTexture(Theme.Root .. [[StatusBars\charcoal_track.tga]])
end

local function Recess(bar)
    local shade = bar:CreateTexture(nil, "ARTWORK", nil, 1)
    shade:SetTexture(Theme.Root .. [[StatusBars\bottom_shade.tga]])
    shade:SetAllPoints()
    shade:SetAlpha(.42)
    Snap(shade)
end

local function HealthTint(theme, shade)
    local r, g, b = theme:Color("success")
    return Mix(theme, r, g, b, "selectionBackground", shade)
end

local function Socket(view, profile)
    local layer = view
    if profile.reconstructed then
        layer = CreateFrame("Frame", nil, view)
        layer:SetAllPoints(view)
        layer:SetFrameLevel(view:GetFrameLevel() + 3)
    end
    local socket = Art(layer, "ARTWORK", "housing/diamond-socket")
    socket:SetPoint("TOPLEFT", 0, -(view.layout.diamondTop or 0))
    socket:SetSize(profile.diamond, profile.diamond)
    view.sigil = layer:CreateTexture(nil, "ARTWORK", nil, 1)
    view.sigil:SetAllPoints(socket)
    view.sigilLift = layer:CreateTexture(nil, "ARTWORK", nil, 2)
    view.sigilLift:SetAllPoints(socket)
    view.sigilLift:SetBlendMode("ADD")
    view.sigilLift:Hide()
    return layer, socket
end

local function Shell(parent, theme, profile, raw)
    local layout = V.Geometry(profile)
    local view = C.Frame(theme, "Frame", parent)
    view.theme, view.layout, view.reconstructed, view.second = theme, layout, profile.reconstructed, profile.second
    view:SetSize(layout.width, layout.height)
    view:Hide()
    Housing(view, "vitals", layout.chassisLeft, layout.chassisTop, layout.chassisWidth, profile.chassis, layout.cap,
        profile.reconstructed and not raw)
    return view
end

local function ForecastTexture(bar, r, g, b)
    bar:SetStatusBarColor(r, g, b)
    -- The native fill owns U. This authored V crop keeps more material detail.
    local texture = bar:GetStatusBarTexture()
    if texture then texture:SetTexCoord(0, 1, .29, .71) end
end

local function WardTint(theme)
    local r, g, b = R.ClassBarResources.Color("MANA")
    return Mix(theme, r, g, b, "bodyText", .56)
end

local function Forecast(view, profile)
    local layout = view.layout
    local left, w = layout.fillLeft, layout.fillWidth
    if profile.second then
        view.shield = Lane(view, left, layout.healthTop, w, 7, Path("effects/wardglass"), "supportText", .69)
        view.incoming = Lane(view, left, layout.healthTop + profile.health - 3.5, w, 3.5,
            Path("effects/healing-prediction"), "success", .68)
        view.incoming:SetFrameLevel(view.health:GetFrameLevel() + 1)
        view.shield:SetFrameLevel(view.health:GetFrameLevel() + 2)
        local r, g, b = view.theme:Color("success")
        ForecastTexture(view.incoming, Mix(view.theme, r, g, b, "bodyText", .44))
        ForecastTexture(view.shield, WardTint(view.theme))
        view.wardAlpha = .69
        return
    elseif not profile.reconstructed then
        view.shield = Lane(view, left, layout.healthTop, w, 2, Path("effects/wardglass"), "supportText", .65)
        view.incoming = Lane(view, left, layout.healthTop + profile.health - 2, w, 2, Path("effects/healing-prediction"), "success", .7)
        view.shield:SetFrameLevel(view.health:GetFrameLevel() + 1)
        view.incoming:SetFrameLevel(view.health:GetFrameLevel() + 1)
        return
    end

    -- Both quantities keep independent native ranges. Empty slots reveal the original cavity.
    local gap, h = 7, layout.forecastHeight
    local width = (w - gap) / 2
    view.incoming = Lane(view, left, layout.forecastTop, width, h, Path("effects/healing-prediction"), "success", .78)
    view.shield = Lane(view, left + width + gap, layout.forecastTop, width, h, Path("effects/wardglass"), "supportText", .76)
    Track(view.incoming)
    Track(view.shield)
    local r, g, b = view.theme:Color("success")
    ForecastTexture(view.incoming, Mix(view.theme, r, g, b, "supportText", .30))
    ForecastTexture(view.shield, WardTint(view.theme))
    view.wardAlpha = .76
end

local function Readout(view, bar, role, alignment)
    local text = C.Text(view.theme, view.readout or bar, role, "", "bodyText")
    text:SetPoint(alignment, bar, alignment, alignment == "RIGHT" and -7 or 0, 0)
    text:SetWidth(120)
    text:SetJustifyH(alignment)
    text:SetWordWrap(false)
    C.TextShadow(text, 2)
    return text
end

-- Fixed Signature contract from the V2 kit's geometry.json. This prototype has
-- no live entry point and does not attach masks, move endpoints or sample fills.
local vitalsV2 = { width = 344, height = 56, x = 21, y = 1, cap = 27, shellHeight = 54,
    health = { 44, 12, 293, 20 }, power = { 42, 36, 287, 10 }, socket = { 0, 3.5, 49, 49 } }
local castV2 = { width = 256, height = 26, x = 0, y = 0, cap = 26, shellHeight = 26, rail = { 11, 7, 234, 12 } }
V.layered = { name = "V2 Layered", width = vitalsV2.width, castWidth = castV2.width, layered = true }

local function LayeredHost(view, level)
    local host = CreateFrame("Frame", nil, view)
    host:SetAllPoints(view)
    host:SetFrameLevel(view:GetFrameLevel() + level)
    host:EnableMouse(false)
    return host
end

local function LayeredTexture(host, name, layer, sublevel)
    local texture = host:CreateTexture(nil, layer, nil, sublevel)
    assert(texture:SetTexture(LayeredPath("housing/" .. name)) ~= false, name)
    texture:SetTexCoord(0, 1, 0, 1)
    Snap(texture)
    return texture
end

local function LayeredSlices(host, geometry, prefix)
    local left = LayeredTexture(host, prefix .. "-left", "BACKGROUND")
    local center = LayeredTexture(host, prefix .. "-center", "BACKGROUND")
    local right = LayeredTexture(host, prefix .. "-right", "BACKGROUND")
    left:SetSize(geometry.cap, geometry.shellHeight)
    right:SetSize(geometry.cap, geometry.shellHeight)
    left:SetPoint("TOPLEFT", host, "TOPLEFT", geometry.x, -geometry.y)
    right:SetPoint("TOPRIGHT", host, "TOPRIGHT", 0, -geometry.y)
    center:SetPoint("TOPLEFT", left, "TOPRIGHT")
    center:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT")
end

local function LayeredView(parent, theme, geometry, kind)
    local view = C.Frame(theme, "Frame", parent)
    view.theme = theme
    view:SetSize(geometry.width, geometry.height)
    view:EnableMouse(false)
    view:Hide()
    LayeredSlices(view, geometry, kind .. "-v2")
    LayeredSlices(LayeredHost(view, 3), geometry, kind .. "-v2-trim")
    return view
end

local function LayeredBar(view, geometry, material, role)
    local x, y, w, h = unpack(geometry)
    local bar = Lane(view, x, y, w, h, Materials.Path(material), role)
    bar:SetFrameLevel(view:GetFrameLevel() + 1)
    local fill = bar:GetStatusBarTexture()
    if fill then Snap(fill) end
    return bar
end

function V.LayeredVitals(parent, theme)
    local view = LayeredView(parent, theme, vitalsV2, "vitals")
    view.reconstructed = true
    view.health = LayeredBar(view, vitalsV2.health, "living_vitals", "success")
    view.health:SetStatusBarColor(HealthTint(theme, .60))
    view.power = LayeredBar(view, vitalsV2.power, "refined_satin", "bodyText")
    local face = LayeredHost(view, 5)
    local socket = LayeredTexture(face, "diamond-socket-v2", "ARTWORK")
    local x, y, w, h = unpack(vitalsV2.socket)
    socket:SetPoint("TOPLEFT", face, "TOPLEFT", x, -y)
    socket:SetSize(w, h)
    view.sigil = face:CreateTexture(nil, "ARTWORK", nil, 1)
    view.sigil:SetAllPoints(socket)
    view.sigilLift = face:CreateTexture(nil, "ARTWORK", nil, 2)
    view.sigilLift:SetAllPoints(socket)
    view.sigilLift:SetBlendMode("ADD")
    view.sigilLift:Hide()
    view.readout = LayeredHost(view, 7)
    view.healthText = Readout(view, view.health, "gameplayValue", "CENTER")
    view.powerText = Readout(view, view.power, "gameplayValue", "CENTER")
    view.critical = C.Text(theme, view.readout, "supporting", "Low health", "warning")
    view.critical:SetPoint("LEFT", view.health, "LEFT", 8, 0)
    C.TextShadow(view.critical, 1)
    view.critical:SetAlpha(0)
    return view
end

function V.LayeredCast(parent, theme)
    local view = LayeredView(parent, theme, castV2, "cast")
    view.bar = LayeredBar(view, castV2.rail, "gilded_enamel", "frameAccent")
    view.readout = LayeredHost(view, 7)
    view.caption = Readout(view, view.bar, "gameplayValue", "CENTER")
    view.caption:SetWidth(castV2.rail[3] - 24)
    return view
end

function V.Vitals(parent, theme, live, profile)
    profile = profile or V.profiles[V.default]
    local view = Shell(parent, theme, profile)
    local layout = view.layout
    local layer, socket = Socket(view, profile)
    view.rim = Art(layer, "ARTWORK", "effects/diamond-rim-mask", 3)
    view.rim:SetAllPoints(socket)
    view.rim:SetVertexColor(theme:Color("error"))
    view.rim:SetAlpha(0)
    view.awake = Art(layer, "ARTWORK", "effects/diamond-rim-mask", 4)
    view.awake:SetAllPoints(socket)
    view.awake:SetAlpha(0)

    local left, w = layout.fillLeft, layout.fillWidth
    view.health = Lane(view, left, layout.healthTop, w, profile.health, Materials.Path(profile.healthMaterial), "success")
    view.health:SetStatusBarColor(HealthTint(theme, profile.shade))
    if not profile.reconstructed then
        Track(view.health)
        local readout = C.Fill(theme, view.health, "inputBackground", .63, "ARTWORK")
        readout:ClearAllPoints()
        readout:SetPoint("TOPRIGHT")
        readout:SetSize(108, profile.health)
    end
    if profile.second then
        view.readout = CreateFrame("Frame", nil, view)
        view.readout:SetAllPoints(view)
        view.readout:SetFrameLevel(view:GetFrameLevel() + 6)
        Recess(view.health)
    end
    view.healthText = Readout(view, view.health, profile.second and "gameplayValue" or "body", profile.second and "CENTER" or "RIGHT")
    view.critical = C.Text(theme, view.readout or view.health, "supporting", "Low health", "warning")
    view.critical:SetPoint("LEFT", view.health, "LEFT", 5, 0)
    C.TextShadow(view.critical, 1)
    view.critical:SetAlpha(0)
    view.power = Lane(view, layout.powerLeft or left, layout.powerTop, layout.powerWidth or w,
        profile.mana, Materials.Path(profile.reconstructed and "refined_satin" or "forged_satin"), "bodyText")
    if profile.second then
        Recess(view.power)
        view.powerText = Readout(view, view.power, "gameplayValue", "CENTER")
    elseif not profile.reconstructed then
        Track(view.power)
    end
    local secondaryWidth = (w - 6) / 2
    view.resource = Lane(view, left, layout.resourceTop, secondaryWidth, 3, Materials.Path("quiet_ink"), "warning")
    view.mana = Lane(view, left + secondaryWidth + 6, layout.resourceTop, secondaryWidth, 3, Materials.Path("quiet_ink"), "supportText")
    view.resource:Hide()
    view.mana:Hide()

    Forecast(view, profile)
    if live then
        view.fallback = C.Text(theme, view, "body", "Native vitals", "bodyText")
        view.fallback:SetPoint("CENTER", view, "CENTER", 18, 0)
        view.fallback:Hide()
        local diagnostics = C.Panel(theme, view, true)
        diagnostics:SetPoint("TOP", view, "BOTTOM", 4, -6)
        diagnostics:SetSize(308, 48)
        diagnostics.theme = theme
        diagnostics:Hide()
        view.diagnostics = diagnostics
        view.debugIncoming, view.overheal = DiagnosticRow(diagnostics, 1, "success", "Incoming heals")
        view.debugShield, view.overshield = DiagnosticRow(diagnostics, 2, "supportText", "Damage absorbs")
        view.healAbsorb, view.overhealAbsorb = DiagnosticRow(diagnostics, 3, "warning", "Healing absorbs")
    end
    return view
end

-- The client positions this bar against the native health texture. Lua never reads the fill's geometry.
-- Diagnostic only until geometry, zero values and clipping pass in Forever combat.
function V.Edge(view)
    if view.edge then return view.edge end
    local clip = CreateFrame("Frame", nil, view)
    clip.theme = view.theme
    clip:SetAllPoints(view.health)
    clip:SetClipsChildren(true)
    clip:SetFrameLevel(view.health:GetFrameLevel() + 1)
    local height = view.second and view.health:GetHeight() or 5
    local incoming = Bar(clip, view.layout.fillWidth, height, Path("effects/healing-prediction"), "success", view.second and .50 or .72)
    incoming:Hide()
    incoming:SetPoint("LEFT", assert(view.health:GetStatusBarTexture()), "RIGHT", 0, view.second and 0 or -3)
    if view.second then
        local r, g, b = view.theme:Color("success")
        ForecastTexture(incoming, Mix(view.theme, r, g, b, "bodyText", .44))
    end
    view.edge = incoming
    return incoming
end

function V.ReviewWard(view, mode)
    local l = view.layout
    local overlay
    if mode == "extension" then
        local clip = CreateFrame("Frame", nil, view)
        clip.theme = view.theme
        clip:SetAllPoints(view.health)
        clip:SetClipsChildren(true)
        clip:SetFrameLevel(view.health:GetFrameLevel() + 2)
        overlay = Bar(clip, l.fillWidth, 7, Path("effects/wardglass"), "supportText", .80)
        overlay:SetPoint("TOPLEFT", assert(view.health:GetStatusBarTexture()), "TOPRIGHT")
    else
        overlay = Lane(view, l.fillLeft, l.resourceTop - 1, l.fillWidth, 9, Path("effects/wardglass"), "supportText", .80)
        Track(overlay)
    end
    ForecastTexture(overlay, WardTint(view.theme))
    return overlay
end

function V.Cast(parent, theme, profile)
    profile = profile or V.profiles[V.default]
    local view = C.Frame(theme, "Frame", parent)
    view.theme, view.reconstructed, view.second = theme, profile.reconstructed, profile.second
    local w, h = profile.castWidth, profile.castHeight
    local inset = h + 1
    local trackW, trackH = w - inset * 2, math.floor(h * .5)
    local trackTop = (h - trackH) / 2
    if profile.reconstructed then
        -- Back off the taper by its measured inset at the upper and lower fill rows.
        inset, trackTop, trackH = 24 / 32 * h, 11.5 / 32 * h, 9 / 32 * h
        trackW = w - inset * 2
    end
    if profile.second then
        inset, trackTop, trackH = 23 / 32 * h, 11 / 32 * h, 10 / 32 * h
        trackW = w - inset * 2
    end
    view:SetSize(w, h)
    view:Hide()
    Housing(view, "cast", 0, 0, w, h, h, profile.reconstructed)
    view.bar = Lane(view, inset, trackTop, trackW, trackH,
        Materials.Path(profile.reconstructed and "gilded_enamel" or "forged_satin"), "frameAccent")
    view.caption = C.Text(theme, view.bar, "supporting", "", "bodyText")
    view.caption:SetPoint("CENTER")
    view.caption:SetWidth(trackW - 12)
    view.caption:SetJustifyH("CENTER")
    view.caption:SetWordWrap(false)
    C.TextShadow(view.caption, 1)
    if profile.second then
        Recess(view.bar)
        view.castTime = Readout(view, view.bar, "gameplayValue", "RIGHT")
        view.castTime:Hide()
    end
    view.flow = Art(view, "OVERLAY", "effects/cast-leading-edge")
    view.flow:SetPoint("TOP", view.bar, "TOP")
    view.flow:SetSize(trackW, trackH)
    view.flow:SetVertexColor(theme:Color("accentText"))
    view.flow:Hide()
    view.trackWidth, view.trackHeight = trackW, trackH
    return view
end

-- Diagnostic candidate. Only the client resolves the animated fill anchor.
function V.CastEdge(view, synthetic)
    if view.flowEdge then return end
    local clip = CreateFrame("Frame", nil, view.bar)
    clip:Hide()
    clip:SetAllPoints(view.bar)
    clip:SetClipsChildren(true)
    local edge = Art(clip, "ARTWORK", "effects/cast-leading-edge")
    -- The source streak is 4:1. Keep it broad and feathered inside the cast track.
    edge:SetSize(view.trackHeight * 4, view.trackHeight)
    if synthetic then
        view.syntheticEdge = edge
    else
        edge:SetPoint("RIGHT", assert(view.bar:GetStatusBarTexture()), "RIGHT")
    end
    edge:SetVertexColor(view.theme:Color("accentText"))
    edge:SetAlpha(.5)
    view.flowEdge = clip
end

function V.SetSyntheticCastEdge(view, fraction)
    local edge = view.syntheticEdge
    if not edge then return end
    edge:ClearAllPoints()
    edge:SetPoint("RIGHT", view.bar, "LEFT", view.trackWidth * fraction, 0)
end

local windows = {
    health = { "health", 290 }, power = { "power", 286 }, cast = { "bar", 234, "cast-window-v2" },
}

-- One mask on the fill, fixed to the whole bar. The moving fill is never read.
local function AttachMask(bar, path)
    local fill = bar:GetStatusBarTexture()
    if not (fill and fill.AddMaskTexture and bar.CreateMaskTexture) then return false end
    local clamp = "CLAMPTOBLACKADDITIVE"
    local mask = bar:CreateMaskTexture()
    if not mask or mask:SetTexture(path, clamp, clamp) == false then return false end
    mask:SetAllPoints(bar)
    fill:AddMaskTexture(mask)
    if fill.GetNumMaskTextures and fill:GetNumMaskTextures() < 1 then return false end
    Snap(fill)
    return true
end

-- V2 Phase B: the supplied full-window mask at the unchanged rail. Static review only.
local layeredWindows = {
    health = { "health", "vitals-v2-health-window" }, power = { "power", "vitals-v2-power-window" },
    cast = { "bar", "cast-v2-window" },
}
function V.LayeredMask(view, kind)
    local spec = layeredWindows[kind]
    return AttachMask(view[spec[1]], LayeredPath("masks/" .. spec[2]))
end

-- V2 Phase C material candidates. Static fixtures only: they sit above the fills and below the trim, and the
-- client resolves every fill anchor. Anchoring to a live restricted value is not qualified.
local function LayeredEffect(view, parent, name, width, height)
    local bar = Bar(parent, width, height, LayeredPath("effects/" .. name), "supportText")
    bar:SetFrameLevel(view:GetFrameLevel() + 2)
    local theme = view.theme
    if name == "wardglass-v2" then
        bar:SetStatusBarColor(WardTint(theme))
        bar:SetAlpha(.75)
    else
        local r, g, b = theme:Color("success")
        bar:SetStatusBarColor(Mix(theme, r, g, b, "bodyText", .44))
        bar:SetAlpha(.52)
    end
    return bar
end

local function Clip(view)
    local clip = CreateFrame("Frame", nil, view)
    clip.theme = view.theme
    clip:SetAllPoints(view.health)
    clip:SetClipsChildren(true)
    clip:SetFrameLevel(view:GetFrameLevel() + 2)
    return clip
end

-- A segment starting at another bar's fill edge, clipped to the health rail.
function V.LayeredProjection(view, name, after)
    local width, height = vitalsV2.health[3], vitalsV2.health[4]
    local bar = LayeredEffect(view, Clip(view), name, width, height)
    bar:SetPoint("TOPLEFT", assert((after or view.health):GetStatusBarTexture()), "TOPRIGHT")
    return bar
end

function V.LayeredSheath(view)
    local bar = LayeredEffect(view, view, "wardglass-v2", vitalsV2.health[3], 7)
    bar:SetPoint("TOPLEFT", view.health, "TOPLEFT")
    -- A short rail crops the art instead of flattening all 64 rows into it.
    local fill = bar:GetStatusBarTexture()
    if fill then fill:SetTexCoord(0, 1, .29, .71) end
    return bar
end

-- The native-safe fallback: total coverage on its own track, outside the instrument.
function V.LayeredInset(view)
    local bar = LayeredEffect(view, view, "wardglass-v2", vitalsV2.health[3], 9)
    bar:SetPoint("TOPLEFT", view, "TOPLEFT", vitalsV2.health[1], -(vitalsV2.height + 2))
    Track(bar)
    local fill = bar:GetStatusBarTexture()
    if fill then fill:SetTexCoord(0, 1, .29, .71) end
    return bar
end

-- The neutral source beside the tint the renderer gives it.
function V.LayeredSwatch(parent, theme, name, tinted)
    local view = C.Frame(theme, "Frame", parent)
    view.theme = theme
    view:SetSize(160, 40)
    local bar = LayeredEffect(view, view, name, 160, 40)
    if not tinted then
        bar:SetStatusBarColor(1, 1, 1)
        bar:SetAlpha(1)
    end
    bar:SetPoint("TOPLEFT")
    bar:SetMinMaxValues(0, 100)
    bar:SetValue(100)
    return view
end

-- Asset windows are fixed to the full bar and never read its moving fill.
-- The widened rail is used only in static evidence poses.
function V.FitProbe(view, kind)
    local spec = windows[kind]
    local bar = view[spec[1]]
    local key = "heartforge.review." .. kind
    if not Assets.Get(key) then
        local filename = spec[3] or kind .. "-window"
        Assets.Define(key, { file = root .. "review\\" .. filename .. ".tga", width = 512, height = 32, status = "candidate" })
    end
    if not AttachMask(bar, Assets.Path(Assets.Get(key))) then return false end
    if kind == "cast" then
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT", view, "TOPLEFT", 11, -11 / 32 * 26)
        view.trackWidth = spec[2]
    end
    bar:SetWidth(spec[2])
    return true
end

-- Constructed only by synthetic playback, so it can never read a live fill.
function V.MakeEcho(view)
    local echo = view.health:CreateTexture(nil, "ARTWORK", nil, -1)
    echo:SetTexture(Materials.Path("living_vitals"))
    echo:SetVertexColor(view.theme:Color("warning"))
    echo:SetHeight(view.health:GetHeight())
    echo:Hide()
    view.echo = echo
end

function V.HideVitals(view)
    for _, field in ipairs({ "health", "power", "resource", "mana", "incoming", "shield", "edge" }) do
        if view[field] then view[field]:Hide() end
    end
    view.rim:SetAlpha(0)
    view.awake:SetAlpha(0)
    if view.readout then view.readout:Hide() end
    view.diagnostics:Hide()
end

function V.SourceArtwork(parent, theme)
    local profile = V.reconstructedSignature
    local view = Shell(parent, theme, profile, true)
    Socket(view, profile)
    -- The reference uses the unlit sigil, straight from the approved kit.
    V.SetClass(view, "PRIEST")
    view.sigilLift:Hide()
    view:Show()
    local cast = C.Frame(theme, "Frame", parent)
    cast:SetSize(profile.castWidth, profile.castHeight)
    Housing(cast, "cast", 0, 0, profile.castWidth, profile.castHeight, profile.castHeight)
    return view, cast
end

function V.SourceForecast(parent, x, y, part)
    local texture = Art(parent, "ARTWORK", "effects/" .. part)
    texture:SetPoint("TOPLEFT", x, -y)
    texture:SetSize(144, 36)
end

local check
local function CheckTextures(order, pathFor)
    check = check or CreateFrame("Frame"):CreateTexture()
    local results = {}
    for _, name in ipairs(order) do
        local ok, result = pcall(check.SetTexture, check, pathFor(name))
        results[name] = ok and result ~= false and "assigned" or "rejected"
    end
    check:SetTexture(nil)
    return results
end

function V.CheckAssets()
    RegisterAssets()
    return CheckTextures(assetOrder, Path)
end

function V.CheckLayeredAssets()
    RegisterLayeredAssets()
    return CheckTextures(layeredAssets, LayeredPath)
end

local gallery, comparison
local galleries, headings, comparisonCasts = {}, {}, {}

local function PreviewBar(bar, value)
    bar:SetMinMaxValues(0, 100)
    bar:SetValue(value)
end

local function Sample(parent, theme, profile, class, health, power, shield, incoming)
    local tile = V.Vitals(parent, theme, false, profile)
    V.SetClass(tile, class)
    PreviewBar(tile.health, health)
    tile.healthText:SetFormattedText("%d / %d", health * 50, 5000)
    local token = class == "WARRIOR" and "RAGE" or class == "ROGUE" and "ENERGY" or "MANA"
    V.SetPowerColor(tile, R.ClassBarResources.Color(token))
    PreviewBar(tile.power, power)
    if incoming then PreviewBar(tile.incoming, incoming) else tile.incoming:Hide() end
    PreviewBar(tile.shield, shield or 0)
    tile:Show()
    return tile
end

function V.Preview(profile)
    profile = profile or V.profiles[V.default]
    if gallery and gallery == galleries[profile] and gallery:IsShown() then
        gallery:Hide()
        return false
    end
    if gallery then gallery:Hide() end
    if comparison then comparison:Hide() end
    gallery = galleries[profile]
    if gallery then gallery:Show(); return true end
    local theme = Theme.New()
    gallery = C.Panel(theme, UIParent, true)
    galleries[profile] = gallery
    gallery:SetFrameStrata("HIGH")
    local colWidth, rowHeight = profile.width + 14, profile.diamond + 20
    gallery:SetSize(18 + 3 * colWidth, 49 + 3 * rowHeight)
    gallery:SetPoint("CENTER")
    local title = C.Text(theme, gallery, "sectionTitle", "Heart Forge · " .. profile.name)
    title:SetPoint("TOPLEFT", 16, -12)
    for i, class in ipairs(classes) do
        local column, row = (i - 1) % 3, math.floor((i - 1) / 3)
        local x, y = 16 + column * colWidth, 49 + row * rowHeight
        local tile = Sample(gallery, theme, profile, class, 74, 81)
        tile:SetPoint("TOPLEFT", x, -y)
        local label = C.Text(theme, tile, "supporting", names[i])
        label:SetPoint("BOTTOMLEFT", tile, "TOPLEFT", tile.layout.fillLeft, 0)
    end
    local panel = gallery
    local close = C.Button(theme, panel, "Close", 80, "secondary", function() panel:Hide() end, 24)
    close:SetPoint("TOPRIGHT", -12, -9)
    return true
end

-- All columns show identical plain fixtures. Only geometry, materials and the
-- resulting native-screen pixel size differ; this preview creates no secure frames.
local samples = {
    { "PRIEST", "Priest", 68, 81, 31, 13 },
    { "WARRIOR", "Warrior", 59, 48, 19 },
    { "ROGUE", "Rogue", 53, 64, 0 },
    { "HUNTER", "Hunter", 74, 56, 17 },
    { "SHAMAN", "Shaman", 42, 68, 0 },
}

function V.SetComparisonCastProgress(progress)
    for _, cast in ipairs(comparisonCasts) do cast.bar:SetValue(progress) end
end

function V.Compare(select, active)
    if comparison and comparison:IsShown() then comparison:Hide(); return false end
    if gallery then gallery:Hide() end
    if comparison then
        for key, heading in pairs(headings) do heading:SetSelected(key == active) end
        comparison:Show()
        return true
    end
    local theme = Theme.New()
    local motion = R.Experience.Motion
    comparison = C.Panel(theme, UIParent, true)
    comparison:SetFrameStrata("HIGH")
    local gap, inset = 14, 16
    local width = inset * 2 - gap
    for _, key in ipairs(V.order) do width = width + V.profiles[key].width + gap end
    comparison:SetSize(width, 480)
    comparison:SetPoint("CENTER")
    local title = C.Text(theme, comparison, "sectionTitle", "Heart Forge · Visual Tempering")
    title:SetPoint("TOPLEFT", inset, -12)
    local fixture = C.Text(theme, comparison, "supporting", "Review samples at gameplay scale")
    fixture:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)

    local x = inset
    for _, key in ipairs(V.order) do
        local profile = V.profiles[key]
        local profileKey = key
        local header = C.Button(theme, comparison, profile.name, 112, "secondary", function()
            select(profileKey)
            for id, heading in pairs(headings) do heading:SetSelected(id == profileKey) end
        end, 24)
        header:SetPoint("TOPLEFT", x, -51)
        header:SetSelected(key == active)
        headings[key] = header
        local material = C.Text(theme, comparison, "supporting", materialNames[profile.healthMaterial] or profile.healthMaterial)
        material:SetPoint("LEFT", header, "RIGHT", 8, 0)
        for i, sample in ipairs(samples) do
            local y = i == 1 and 101 or 211 + (i - 2) * 64
            local tile = Sample(comparison, theme, profile, sample[1], sample[3], sample[4], sample[5], sample[6])
            tile:SetPoint("TOPLEFT", x, -y)
            local label = C.Text(theme, comparison, "supporting", sample[2])
            label:SetPoint("BOTTOMLEFT", tile, "TOPLEFT", tile.layout.fillLeft, 0)
        end
        local cast = V.Cast(comparison, theme, profile)
        cast:SetPoint("TOPLEFT", x + (profile.width - profile.castWidth) / 2, -164)
        cast.caption:SetText("Greater Heal")
        PreviewBar(cast.bar, 57)
        cast:Show()
        comparisonCasts[#comparisonCasts + 1] = cast
        x = x + profile.width + gap
    end

    local close = C.Button(theme, comparison, "Close", 76, "secondary", function() comparison:Hide() end, 24)
    close:SetPoint("TOPRIGHT", -inset, -10)
    local replay = C.Button(theme, comparison, "Replay cast", 106, "secondary", function()
        motion.Cancel(comparison, "heart-forge-review-cast")
        motion.Play(comparison, "heart-forge-review-cast", { duration = 3, from = 0, to = 100, ease = "linear",
            moves = true, apply = function(_, value) V.SetComparisonCastProgress(value) end })
    end, 24)
    replay:SetPoint("RIGHT", close, "LEFT", -8, 0)
    comparison:HookScript("OnHide", function() motion.Cancel(comparison, "heart-forge-review-cast") end)
    return true
end
