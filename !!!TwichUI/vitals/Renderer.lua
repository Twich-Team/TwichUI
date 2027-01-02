-- The Personal Vitals instrument (the Tempered Bronze housing) and its cast bar (Heart Forge R3.1). Regions are built once and
-- updated in place. SetStyle(style) lays out and paints; Update(state) moves the values. Native status bars own every fill.
-- No live data, events, motion or secure frames are here: Settings, the Test Lab and Live.lua draw through this.
local R = TwichUI
local V = R.PersonalVitals
local C, Theme, Materials = R.DesignComponents, R.DesignTheme, R.StatusBarMaterials
local D = { created = 0, applied = 0 }   -- regions built and layouts applied so far, for the reuse and redraw checks
V.Renderer = D

local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
D.CLASSES = CLASSES
local POWER = { WARRIOR = "rage", ROGUE = "energy" }
function D.PowerRole(class) return POWER[class] or "mana" end

-- Top-left logical units. A wider instrument adds the difference to the center slice and both tracks. The two tracks are
-- plain rectangles that share their left edge and width; the housing's windows round their fixed corners, and a mask
-- rounds the moving end of each fill.
D.geometry = {
    vitals = { width = 344, height = 56, left = 80, right = 48, socket = { 16, 4, 48, 48 }, from = 64, to = 307,
        health = { 64, 11, 243, 16 }, power = { 64, 29, 243, 16 }, rim = { 12, 0, 56, 56 }, mask = { 384, 16 },
        label = 185.5, textLeft = 71, textRight = 44, gem = { 309.5, 20, 16, 16 }, widths = { 300, 344, 410 } },
    cast = { width = 256, height = 26, left = 26, right = 26, rail = { 11, 7, 234, 12 }, widths = { 212, 256, 322 },
        seconds = 219, gap = 5,
        -- with the spell icon on, the left spear gives way to a socket holding it, and the track starts further in
        icon = { 2, 4, 18, 18 }, iconRail = 10 },
}
local geometry = D.geometry

local root = [[Interface\AddOns\!!!TwichUI\media\vitals\]]
local assets = {
    { "tempered/left", 128, 128 }, { "tempered/rail", 512, 128 }, { "tempered/right", 128, 128 },
    { "tempered/well", 512, 32 }, { "tempered/fill-end", 512, 32 }, { "tempered/ward-inlay", 32, 32 },
    { "spearpoint/left", 64, 64 }, { "spearpoint/rail", 512, 64 }, { "spearpoint/right", 64, 64 }, { "spearpoint/socket-left", 64, 64 },
    { "veilglass/healing", 512, 32 }, { "veilglass/wardglass", 512, 32 }, { "veilglass/ward-rim", 512, 32 },
    { "effects/fading-glass", 512, 32 }, { "effects/emberheart", 128, 128 }, { "effects/heated-bronze", 128, 128 },
}
for _, class in ipairs(CLASSES) do
    assets[#assets + 1] = { "sigils/" .. (class == "ROGUE" and "rogue-lift" or class:lower()), 128, 128 }
end
D.assets = assets
function D.Path(name) return root .. name:gsub("/", "\\") .. ".tga" end
function D.SigilPath(class) return D.Path("sigils/" .. (class == "ROGUE" and "rogue-lift" or class:lower())) end

---------------------------------------------------------------------------
-- Region builders
---------------------------------------------------------------------------
local function Count(region) D.created = D.created + 1; return region end

local function Host(view, level)
    local host = Count(CreateFrame("Frame", nil, view))
    host:SetAllPoints(view)
    host:SetFrameLevel(view:GetFrameLevel() + level)
    host:EnableMouse(false)
    return host
end

local function Clip(view, level)
    local clip = Count(CreateFrame("Frame", nil, view))
    clip:SetClipsChildren(true)
    clip:SetFrameLevel(view:GetFrameLevel() + level)
    return clip
end

local function Texture(parent, layer, file, sublevel)
    local texture = Count(parent:CreateTexture(nil, layer, nil, sublevel))
    if file then assert(texture:SetTexture(file) ~= false, file) end
    texture:SetTexCoord(0, 1, 0, 1)
    if texture.SetSnapToPixelGrid then texture:SetSnapToPixelGrid(true) end
    if texture.SetTexelSnappingBias then texture:SetTexelSnappingBias(0) end
    return texture
end

local function Place(region, owner, x, y, width, height)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", owner, "TOPLEFT", x, -y)
    region:SetSize(width, height)
end

local function Bar(parent, view, level, file)
    local bar = Count(CreateFrame("StatusBar", nil, parent))
    bar:SetFrameLevel(view:GetFrameLevel() + level)
    assert(bar:SetStatusBarTexture(file) ~= false, file)
    bar:SetMinMaxValues(0, 100)
    bar:SetValue(0)
    return bar
end

-- A fill that moves must not be rounded to whole pixels as it goes: it would step.
local function Glide(region)
    if region.SetSnapToPixelGrid then region:SetSnapToPixelGrid(false) end
    if region.SetTexelSnappingBias then region:SetTexelSnappingBias(0) end
end

-- The rounded moving end: a fixed-size mask whose right edge is anchored to the fill's own right edge, so the client
-- moves it with the fill (also while it eases, and for a restricted amount) and nothing here reads a width. A client
-- that won't take the mask keeps the square end. D.round = false is the review's comparison without it.
D.round = true
local masks, rounded = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })   -- by bar
function D.MaskOf(bar) return masks[bar], rounded[bar] end
local function Round(bar, fill)
    local attached = D.round and fill or nil
    local mask, had = masks[bar], rounded[bar]
    if had == attached then return end
    if had then pcall(had.RemoveMaskTexture, had, mask) end
    rounded[bar] = nil
    if not attached or not mask then return end
    mask:ClearAllPoints()
    mask:SetPoint("RIGHT", fill, "RIGHT")
    if pcall(fill.AddMaskTexture, fill, mask) then rounded[bar] = fill else D.maskRefused = true end
end

-- height: the fill's own, where it isn't the vitals tracks'
local function Mask(bar, height)
    if not bar.CreateMaskTexture then D.maskRefused = true; return end
    local ok, mask = pcall(bar.CreateMaskTexture, bar)
    if not ok or not mask then D.maskRefused = true; return end
    local size = geometry.vitals.mask
    mask:SetTexture(D.Path("tempered/fill-end"), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetSize(size[1], height or size[2])
    Glide(mask)
    masks[bar] = Count(mask)
end

-- A line of exactly so many screen pixels in the frame's units.
local function Pixels(count)
    local _, height = GetPhysicalScreenSize()
    return count * 768 / height / UIParent:GetEffectiveScale()
end

local function Text(view, role)
    local text = Count(C.Text(view.theme, view.readout, role, "", "bodyText"))
    text:SetWordWrap(false)
    return text
end

-- Where a readout's words are drawn across its region: left edge (from the region's own) and width. A region given a
-- width justifies within it and cuts what doesn't fit; one without is exactly as wide as its words.
function D.TextSpan(regionWidth, stringWidth, justify)
    local width = math.max(0, math.min(regionWidth, stringWidth))
    if justify == "LEFT" then return 0, width end
    if justify == "RIGHT" then return regionWidth - width, width end
    return (regionWidth - width) / 2, width
end

-- A readout's resolved look (style.text[key]) over the shared text role. Without one, the shared choices apply.
local function Dress(view, text, key)
    local style = view.style
    local own = style.text and style.text[key]
    local role = key == "absorb" and "supporting" or "gameplayValue"
    local size, font, outline
    if own then size, font, outline = own.size, own.font, own.outline
    else size, font, outline = key ~= "absorb" and style.fontSize or nil, style.font, style.outline end
    view.theme:Font(text, role, "bodyText", size, font ~= "default" and font or nil)
    local flags = outline == "outline" and "OUTLINE" or outline == "thick" and "THICKOUTLINE" or ""
    local file = text:GetFont()
    if file then text:SetFont(file, size or select(2, text:GetFont()), flags) end
    if outline == "shadow" then C.TextShadow(text, 2) else text:SetShadowOffset(0, 0) end
    if own and own.color then text:SetTextColor(unpack(own.color)) end
end

-- A theme refresh repaints every label with its role; the player's choices go back on after it.
local function KeepDressed(view, texts)
    view.theme:Bind(view.readout, function()
        if view.style then for key, text in pairs(texts) do Dress(view, text, key) end end
    end)
end

local function View(parent, theme, height, width)
    local view = Count(C.Frame(theme, "Frame", parent))
    view.theme, view.grain = theme, {}
    view:SetSize(width, height)
    view:EnableMouse(false)
    return view
end

-- Whether the cast's tip is worth marking: not at empty or full, where the housing's own cap says it. A value the client
-- restricts is never compared; its boundary stays drawn.
local function Between(value, maximum)
    if issecretvalue and (issecretvalue(value) or issecretvalue(maximum)) then return true end
    if type(value) ~= "number" or type(maximum) ~= "number" then return true end
    return value > 0 and value < maximum
end

---------------------------------------------------------------------------
-- The instrument
---------------------------------------------------------------------------
local Vitals = {}
local BRIDGE = 4   -- units: the rounded end's corner and a little over

function D.Vitals(parent, theme)
    local spec = geometry.vitals
    local view = View(parent, theme, spec.height, spec.width)
    view.well, view.window = {}, {}
    for _, key in ipairs({ "health", "power" }) do
        view.well[key] = Texture(view, "BACKGROUND", D.Path("tempered/well"))
        view.window[key] = Clip(view, 1)
        view[key] = Bar(view.window[key], view, key == "health" and 4 or 3, Materials.Path("living_vitals"))
        Mask(view[key])
    end
    -- Vital Echo: the same reading on a second fill under the health, which the client eases more slowly than the
    -- health is placed, so what was just lost shows for a moment. A gain is always covered by the health over it.
    view.echo = Bar(view.window.health, view, 1, D.Path("effects/fading-glass"))
    Mask(view.echo)
    view.echo:Hide()
    -- Layers of the health track, bottom up: well, the echo, the shield's glass (only shows where nothing covers the well), the
    -- heal's bridge, health, the pending heal, and the shield's rim over both, clear in the middle, so a shield reads
    -- over them and their colors stay their own. Draw order does the split, so nothing reads a value.
    view.wardUnder = Bar(view.window.health, view, 2, D.Path("veilglass/wardglass"))
    view.wardOver = Bar(view.window.health, view, 7, D.Path("veilglass/ward-rim"))
    view.wardUnder:SetReverseFill(true)
    view.wardOver:SetReverseFill(true)
    view.healWindow = Clip(view, 6)
    -- its leading end stays square: rounded, it leaves dark wedges where the jade meets a shield
    view.heal = Bar(view.healWindow, view, 6, D.Path("veilglass/healing"))
    -- Under the health fill's rounded end, so a pending heal begins in its corners instead of leaving notches. It
    -- runs from 0 to 1: full for any heal at all and empty for none, without the amount ever being looked at.
    view.healBridge = Bar(view.window.health, view, 3, D.Path("veilglass/healing"))

    local trim = Host(view, 8)
    view.left = Texture(trim, "ARTWORK", D.Path("tempered/left"))
    view.center = Texture(trim, "ARTWORK", D.Path("tempered/rail"))
    view.right = Texture(trim, "ARTWORK", D.Path("tempered/right"))

    local face = Host(view, 9)
    -- Last Stand: light in the socket's recess and a heated rim on its bronze, both under the class emblem
    view.ember = Texture(face, "ARTWORK", D.Path("effects/emberheart"), -2)
    view.ember:Hide()
    view.rim = Texture(face, "ARTWORK", D.Path("effects/heated-bronze"), -1)
    view.rim:Hide()
    view.sigil = Texture(face, "ARTWORK", D.SigilPath("PRIEST"), 1)
    -- the shield diamond's light is a 0 to 1 bar for the same reason: any shield at all fills it
    view.gem = Bar(face, view, 10, D.Path("tempered/ward-inlay"))
    view.gem:SetMinMaxValues(0, 1)
    view.gem:Hide()

    view.readout = Host(view, 11)
    view.healthText = Text(view, "gameplayValue")
    view.powerText = Text(view, "gameplayValue")
    view.absorb = Text(view, "supporting")
    KeepDressed(view, { health = view.healthText, power = view.powerText, absorb = view.absorb })
    view.SetStyle, view.Update = Vitals.SetStyle, Vitals.Update
    view.SetHealth, view.SetPower, view.SetPowerRole = Vitals.SetHealth, Vitals.SetPower, Vitals.SetPowerRole
    view.SetPrediction, view.SetEcho, view.SetCritical = Vitals.SetPrediction, Vitals.SetEcho, Vitals.SetCritical
    return view
end

-- style: V.Style(theme), plus class and powerRole (what the client reports, live) and for review fixtures sigil (a file).
function Vitals:SetStyle(style)
    local spec, view = geometry.vitals, self
    D.applied = D.applied + 1
    local width = style.width or spec.width
    local delta = width - spec.width
    view.style = style
    view:SetSize(width, spec.height)
    view:SetAlpha((style.opacity or 100) / 100)
    local colors = style.colors
    local role = style.powerRole or D.PowerRole(style.class or "PRIEST")
    local bars = width - (spec.width - spec.to) - spec.from   -- the drawn span of a rail
    for _, key in ipairs({ "health", "power" }) do
        local rail = spec[key]
        Place(view.well[key], view, rail[1], rail[2], bars, rail[4])
        Place(view.window[key], view, rail[1], rail[2], bars, rail[4])
        local material = Materials.Path(style[key .. "Material"])
        if view[key].material ~= material then
            assert(view[key]:SetStatusBarTexture(material) ~= false, material)
            view[key].material = material
        end
        view[key]:SetStatusBarColor(unpack(colors[key == "health" and "health" or role]))
        -- the chosen texture and nothing over it, so it reads as it does in the Design Studio
        Place(view[key], view, rail[1], rail[2], bars, rail[4])
        local fill = assert(view[key]:GetStatusBarTexture())
        Glide(fill)
        Round(view[key], fill)
    end
    local health = spec.health
    local fill = assert(view.health:GetStatusBarTexture())
    local function Crystal(bar, alpha)
        Place(bar, view, health[1], health[2], bars, health[4])
        bar:SetAlpha(math.min(1, alpha * (style.wardOpacity or 100) / 100))
        Glide(assert(bar:GetStatusBarTexture()))
        bar:SetShown(style.showWard ~= false)
    end
    Crystal(view.wardUnder, .85)
    Crystal(view.wardOver, .60 * (style.wardFilled or 100) / 100)

    Place(view.echo, view, health[1], health[2], bars, health[4])
    Glide(assert(view.echo:GetStatusBarTexture()))
    Round(view.echo, view.echo:GetStatusBarTexture())
    if style.showEcho == false then view.echo:Hide() end
    if style.showLastStand == false then view.rim:Hide(); view.ember:Hide() end

    Place(view.healWindow, view, health[1], health[2], bars, health[4])
    view.heal:ClearAllPoints()
    view.heal:SetPoint("TOPLEFT", fill, "TOPRIGHT")
    view.heal:SetSize(bars, health[4])
    view.heal:SetStatusBarColor(unpack(colors.heal))
    view.heal:SetAlpha((style.healOpacity or 85) / 100)
    Glide(assert(view.heal:GetStatusBarTexture()))
    view.heal:SetShown(style.showIncoming ~= false)
    view.healBridge:ClearAllPoints()
    view.healBridge:SetPoint("TOPRIGHT", fill, "TOPRIGHT")
    view.healBridge:SetSize(BRIDGE, health[4])
    view.healBridge:SetStatusBarColor(unpack(colors.heal))
    view.healBridge:SetAlpha((style.healOpacity or 85) / 100)
    view.healBridge:SetShown(style.showIncoming ~= false)

    Place(view.left, view, 0, 0, spec.left, spec.height)
    Place(view.right, view, width - spec.right, 0, spec.right, spec.height)
    view.center:ClearAllPoints()
    view.center:SetPoint("TOPLEFT", view.left, "TOPRIGHT")
    view.center:SetPoint("BOTTOMRIGHT", view.right, "BOTTOMLEFT")

    local s, rim = spec.socket, spec.rim
    Place(view.rim, view, rim[1], rim[2], rim[3], rim[4])
    Place(view.ember, view, rim[1], rim[2], rim[3], rim[4])
    local size = (style.emblemSize or 100) / 100
    local inset = s[3] * (1 - size) / 2
    Place(view.sigil, view, s[1] + inset, s[2] + inset, s[3] * size, s[4] * size)
    view.sigil:SetTexture(style.sigil or D.SigilPath(style.class or "PRIEST"))
    view.sigil:SetAlpha((style.emblemOpacity or 100) / 100)
    view.sigil:SetShown(style.showEmblem ~= false)
    local g = spec.gem
    Place(view.gem, view, g[1] + delta, g[2], g[3], g[4])

    for key, text in pairs({ health = view.healthText, power = view.powerText }) do
        local rail = spec[key]
        local own = style.text and style.text[key]
        local align = own and own.align or style.textAlign or "CENTER"
        local x = align == "LEFT" and spec.textLeft or align == "RIGHT" and width - spec.textRight or spec.label + delta / 2
        Dress(view, text, key)
        text:ClearAllPoints()
        text:SetPoint(align, view, "TOPLEFT", x + (own and own.x or 0), -(rail[2] + rail[4] / 2) + (own and own.y or 0))
        text:SetJustifyH(align)
    end
    local total = style.text and style.text.absorb
    Dress(view, view.absorb, "absorb")
    view.absorb:ClearAllPoints()
    view.absorb:SetPoint("BOTTOMRIGHT", view, "TOPRIGHT", -2 + (total and total.x or 0), -3 + (total and total.y or 0))
end

-- smooth: the client eases the fill to the new value itself, which it can do for a restricted amount too.
local function Set(bar, maximum, value, smooth)
    bar:SetMinMaxValues(0, maximum)
    local ease = smooth and rawget(_G, "Enum") and Enum.StatusBarInterpolation
    if ease and ease.ExponentialEaseOut then bar:SetValue(value, ease.ExponentialEaseOut) else bar:SetValue(value) end
end

-- One fill, from amounts that go to the client as given (they may be restricted). Without a reading (nil) the fill is
-- hidden, so nothing old is shown as current. type() is safe on a restricted value.
local function Fill(view, key, value, maximum, smooth)
    local ok = type(value) == "number" and type(maximum) == "number"
    if ok then Set(view[key], maximum, value, smooth) end
    view[key]:SetShown(ok)
    return ok
end

function Vitals:SetHealth(value, maximum, smooth) Fill(self, "health", value, maximum, smooth) end

function Vitals:SetPower(value, maximum, smooth) Fill(self, "power", value, maximum, smooth) end

-- The echo takes a health reading as the health fill does. ease: let the client carry it down from the last one;
-- otherwise it is placed at once. No value, or the design without it, takes it away.
function Vitals:SetEcho(value, maximum, ease)
    local on = self.style.showEcho ~= false and type(value) == "number" and type(maximum) == "number"
    if on then Set(self.echo, maximum, value, ease) end
    self.echo:SetShown(on)
end

-- alpha: how lit the low health warning is, as the client worked it out; it may be restricted. nil puts it out.
function Vitals:SetCritical(alpha)
    local on = self.style.showLastStand ~= false and type(alpha) == "number"
    if on then self.ember:SetAlpha(alpha); self.rim:SetAlpha(alpha) end
    self.ember:SetShown(on)
    self.rim:SetShown(on)
end

-- The power bar's color, for a power type that changed, without laying anything out again.
function Vitals:SetPowerRole(role)
    local color = assert(self.style.colors[role], role)
    self.power:SetStatusBarColor(unpack(color))
end

-- The pending heal and the shield, from amounts that go to the client as given (they may be restricted): maximum
-- health, the incoming heal and shield as the client clamped them, and the shield's whole total for the words. nil
-- clears. Nothing is compared or added here.
function Vitals:SetPrediction(maximum, incoming, absorb, total)
    local view = self
    if not (type(maximum) == "number" and type(incoming) == "number" and type(absorb) == "number") then
        maximum, incoming, absorb, total = 1, 0, 0, nil
    end
    Set(view.heal, maximum, incoming)
    view.healBridge:SetMinMaxValues(0, 1)
    view.healBridge:SetValue(incoming)
    Set(view.wardUnder, maximum, absorb)
    Set(view.wardOver, maximum, absorb)
    view.gem:SetValue(absorb)
    view.gem:SetShown(view.style.showWard ~= false)
    local words = ""
    local truncate = C_StringUtil and C_StringUtil.TruncateWhenZero
    if truncate and type(total) == "number" and view.style.showWard ~= false and view.style.showAbsorbTotal ~= false then
        local ok, made = pcall(truncate, total)
        if ok then words = made end
    end
    view.absorb:SetText(words)
end

-- The whole instrument from plain sample amounts: health, healthMax, power, powerMax, incoming, absorb, healthText,
-- powerText, absorbText, rim. It compares the shield amount, so a live frame never calls it: Live.lua uses SetHealth
-- and SetPower, and writes the words through Unit.lua.
function Vitals:Update(state)
    local view = self
    view:SetHealth(state.health, state.healthMax)
    view:SetPower(state.power, state.powerMax)
    -- as the client clamps them: a heal to the missing health, a shield to maximum health
    local missing = (state.healthMax or 0) - (state.health or 0)
    local absorb = math.min(state.absorb or 0, state.healthMax or 0)
    view:SetPrediction(state.healthMax, math.max(0, math.min(state.incoming or 0, missing)), absorb)
    view.gem:SetShown(absorb > 0 and view.style.showWard ~= false)
    view.healthText:SetText(state.healthText or "")
    view.powerText:SetText(state.powerText or "")
    view.absorb:SetText(state.absorbText or "")
    view:SetEcho(state.echo or state.health, state.healthMax)
    view:SetCritical(state.rim == true and 1 or nil)
end

---------------------------------------------------------------------------
-- The cast bar
---------------------------------------------------------------------------
local Cast = {}
-- { top of the piece below the rail's top, its height, screen pixels wide, alpha }: a short accent on the rail's upper
-- and lower bevel, outside the rail's middle (half a unit at most inside it), so nothing crosses the name, the timer
-- or the interrupted word.
-- the restrained accent sits on the bottom bevel only, clear of the spell name and timer
local TIPS = { { 11.5, 1, 1, .7, 2 } }
D.TIPS = TIPS

function D.Cast(parent, theme)
    local spec = geometry.cast
    local view = View(parent, theme, spec.height, spec.width)
    view.track = Texture(view, "BACKGROUND", Theme.Root .. [[StatusBars\charcoal_track.tga]])
    view.bar = Bar(view, view, 1, Materials.Path("gilded_enamel"))
    Mask(view.bar, geometry.cast.rail[4])
    -- the end of the cast the connection can't reach in time: its range is the cast's whole length and its value the
    -- lag, both handed to the client, which works out the width
    view.lag = Bar(view, view, 2, Materials.Path("gilded_enamel"))
    view.lag:Hide()
    local trim = Host(view, 4)
    view.left = Texture(trim, "ARTWORK", D.Path("spearpoint/left"))
    view.center = Texture(trim, "ARTWORK", D.Path("spearpoint/rail"))
    view.right = Texture(trim, "ARTWORK", D.Path("spearpoint/right"))
    view.edgeHost = Clip(view, 6)
    view.edge = {}
    for i = 1, #TIPS do view.edge[i] = Texture(view.edgeHost, "OVERLAY") end
    view.readout = Host(view, 7)
    -- One name per alignment, each justified before it ever holds words: the client keeps a string's old alignment
    -- for words it has laid out. view.caption is whichever the design uses.
    view.captions = {}
    for _, side in ipairs({ "LEFT", "CENTER", "RIGHT" }) do
        local caption = Text(view, "gameplayValue")
        caption:SetJustifyH(side)
        caption:Hide()
        view.captions[side] = caption
    end
    view.caption = view.captions.CENTER
    view.seconds = Text(view, "gameplayValue")
    -- the well stays dark behind a missing picture; the socket covers the picture's edges
    view.iconWell = Texture(view.readout, "BACKGROUND")
    view.icon = Texture(view.readout, "ARTWORK")
    view.iconRim = Texture(view.readout, "OVERLAY", D.Path("spearpoint/socket-left"))
    view.texts = { spell = view.caption, timer = view.seconds }
    KeepDressed(view, view.texts)
    view.SetStyle, view.Update = Cast.SetStyle, Cast.Update
    view.Tint, view.Begin, view.Finish, view.SetLag = Cast.Tint, Cast.Begin, Cast.Finish, Cast.SetLag
    return view
end

function Cast:SetStyle(style)
    local spec, view = geometry.cast, self
    local width = style.castWidth or spec.width
    local delta = width - spec.width
    view.style = style
    view:SetSize(width, spec.height)
    view:SetAlpha((style.castOwnOpacity and style.castOpacity or style.opacity or 100) / 100)
    local socket = style.showCastIcon == true
    local rail, inset = spec.rail, socket and spec.iconRail or 0
    local railX, railWidth = rail[1] + inset, rail[3] + delta - inset
    Place(view.track, view, railX, rail[2], railWidth, rail[4])
    local material = Materials.Path(style.castMaterial or "gilded_enamel")
    if view.bar.material ~= material then
        assert(view.bar:SetStatusBarTexture(material) ~= false, material)
        view.bar.material = material
    end
    Place(view.bar, view, railX, rail[2], railWidth, rail[4])
    Place(view.lag, view, railX, rail[2], railWidth, rail[4])
    if view.lag.material ~= material then
        assert(view.lag:SetStatusBarTexture(material) ~= false, material)
        view.lag.material = material
    end
    view.lag:SetStatusBarColor(unpack(style.colors.lag))
    view.lag:SetAlpha(.8)
    if style.showLag == false then view.lag:Hide() end
    -- the moving end is rounded as the health and power ends are; the client's timer moves the mask with the fill
    Round(view.bar, view.bar:GetStatusBarTexture())
    Place(view.left, view, 0, 0, spec.left, spec.height)
    Place(view.right, view, width - spec.right, 0, spec.right, spec.height)
    view.center:ClearAllPoints()
    view.center:SetPoint("TOPLEFT", view.left, "TOPRIGHT")
    view.center:SetPoint("BOTTOMRIGHT", view.right, "BOTTOMLEFT")
    view.edgeHost:ClearAllPoints()
    view.edgeHost:SetPoint("TOPLEFT", view.bar, "TOPLEFT", 4, 1)
    view.edgeHost:SetPoint("BOTTOMRIGHT", view.bar, "BOTTOMRIGHT", -4, -1)
    local fill = assert(view.bar:GetStatusBarTexture())
    -- style.tips: another shape for the review's comparison sheets only
    for i, piece in ipairs(style.tips or TIPS) do
        local line = view.edge[i]
        line:SetColorTexture(unpack(style.colors.edge))
        line:SetAlpha(piece[4])
        line:SetSize(Pixels(piece[3]), piece[2])
        line:ClearAllPoints()
        line:SetPoint("TOPRIGHT", fill, "TOPRIGHT", -(piece[5] or 0), -piece[1])
    end
    local name, timer = style.text and style.text.spell, style.text and style.text.timer
    local nameX, nameY = name and name.x or 0, name and name.y or 0
    local align, place = name and name.align or "CENTER", style.spellPlace or "inside"
    local caption = view.captions[align] or view.captions.CENTER
    if caption ~= view.caption then
        caption:SetText(view.caption:GetText() or "")   -- handed on as it is; it may be restricted
        view.caption:Hide()
        view.caption, view.texts.spell = caption, caption
    end
    Dress(view, view.caption, "spell")
    Dress(view, view.seconds, "timer")
    -- The name sits inside the bar, or above or below it, and reads from the left, middle or right. x is the point it
    -- is held by, from the bar's left: its left edge, middle or right edge, moved by the player's own offset. Inside,
    -- it may go anywhere between the icon and the timer, and its room shrinks to what is left on that side.
    -- view.nameBox says where it ended up and view.nameRange how far the offset can go, for the canvas.
    local timed = style.showCastTime ~= false
    local x, wide, low, high, base
    if place == "inside" then
        local lo = railX + 2
        local hi = timed and spec.seconds + delta + math.min(0, timer and timer.x or 0) - 20 or railX + railWidth - 2
        if align == "LEFT" then base, low, high = railX + 6, lo, hi - 40
        elseif align == "RIGHT" then base, low, high = hi - 4, lo + 40, hi
        else base, low, high = width / 2, lo + 30, hi - 30 end
        -- without a timer a centred name has the whole rail
        if align == "CENTER" and not timed then base = (lo + hi) / 2 end
        x = math.max(low, math.min(high, base + nameX))
        if align == "LEFT" then wide = hi - x
        elseif align == "RIGHT" then wide = x - lo
        else wide = 2 * math.min(x - lo, hi - x) end
    else
        local inset = socket and 2 or rail[1]
        wide = width - 2 * rail[1]
        base = align == "LEFT" and inset or align == "RIGHT" and width - rail[1] or width / 2
        low, high = 0, width
        x = base + nameX
    end
    view.caption:ClearAllPoints()
    if place == "above" then
        view.caption:SetPoint(align == "CENTER" and "BOTTOM" or "BOTTOM" .. align, view, "TOPLEFT", x, 1 + nameY)
    elseif place == "below" then
        view.caption:SetPoint(align == "CENTER" and "TOP" or "TOP" .. align, view, "BOTTOMLEFT", x, -1 + nameY)
    else
        view.caption:SetPoint(align, view, "TOPLEFT", x, nameY - spec.height / 2)
    end
    view.caption:SetWidth(wide)
    -- the region's left edge, width and place
    view.nameBox = { x = align == "LEFT" and x or align == "RIGHT" and x - wide or x - wide / 2, w = wide, place = place }
    view.nameRange = { low - base, high - base }
    view.seconds:ClearAllPoints()
    view.seconds:SetPoint("CENTER", view, "LEFT", spec.seconds + delta + (timer and timer.x or 0), timer and timer.y or 0)
    view.caption:SetShown(style.showCastName ~= false)
    view.seconds:SetShown(style.showCastTime ~= false)
    local icon = spec.icon
    Place(view.iconWell, view, icon[1], icon[2], icon[3], icon[4])
    view.iconWell:SetColorTexture(view.theme:Color("inputBackground"))
    Place(view.icon, view, icon[1], icon[2], icon[3], icon[4])
    view.iconRim:ClearAllPoints()
    view.iconRim:SetAllPoints(view.left)
    view.left:SetShown(not socket)
    view.iconWell:SetShown(socket)
    view.icon:SetShown(socket)
    view.iconRim:SetShown(socket)
end

-- state: progress of maximum, name, seconds (text), interrupted, icon.
-- total: the cast's length; lag: the part of it to mark, in the same unit. Either may be restricted and neither is
-- looked at. A cast marks its end on the right, a draining channel on the left. nil takes the mark away.
function Cast:SetLag(total, lag, channel)
    local view = self
    local on = view.style.showLag ~= false and type(total) == "number" and type(lag) == "number"
    if on then
        view.lag:SetReverseFill(not channel)
        view.lag:SetMinMaxValues(0, total)
        view.lag:SetValue(lag)
    end
    view.lag:SetShown(on)
end

function Cast:Update(state)
    local view = self
    local maximum = state.maximum or 100
    view.bar:SetMinMaxValues(0, maximum)
    view.bar:SetValue(state.progress)
    view.bar:SetStatusBarColor(unpack(view.style.colors[state.interrupted and "interrupted" or "cast"]))
    view.caption:SetText(state.name or "")
    view.seconds:SetText(state.interrupted and "" or state.seconds or "")
    view.edgeHost:SetShown(view.style.castTip ~= "off" and not state.interrupted and Between(state.progress, maximum))
    -- a sample's lag, as a part of the whole cast
    view:SetLag(1, not state.interrupted and .12 or nil, state.channel)
    -- set even while hidden, so turning the icon on never shows an earlier spell
    view.icon:SetTexture(state.icon)
end

-- The live bar (LiveCast.lua): the client drives the fill and the time, and the name and icon may be restricted, so
-- they are handed straight on and nothing here is compared or worked out from them.
function Cast:Tint()
    self.bar:SetStatusBarColor(unpack(self.style.colors.cast))
    self.edgeHost:SetShown(self.style.castTip ~= "off")
end

function Cast:Begin(name, icon)
    self:Tint()
    self.caption:SetText(type(name) == "nil" and "" or name)
    self.icon:SetTexture(icon)
end

-- outcome: "success" fills and lifts the color once; "interrupted" and "failed" fill in the interrupted color and
-- say which; "cancelled" and "done" leave the bar as it is to fade.
function Cast:Finish(outcome, label)
    self.edgeHost:SetShown(false)
    self.lag:Hide()
    if outcome == "cancelled" or outcome == "done" then return end
    self.bar:SetMinMaxValues(0, 1)
    self.bar:SetValue(1)
    if outcome == "success" then
        local c = self.style.colors.cast
        self.bar:SetStatusBarColor(c[1] + (1 - c[1]) * .3, c[2] + (1 - c[2]) * .3, c[3] + (1 - c[3]) * .3)
    else
        self.bar:SetStatusBarColor(unpack(self.style.colors.interrupted))
        self.caption:SetText(label or "")
    end
end

