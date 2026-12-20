-- Auraweave's static skin, shared by native initialization and simulated Studio rows.
-- This module knows config only. No aura data, callbacks, geometry reads or instance registry.
-- Native callers must discard returned regions after binding; Apply is preview-only thereafter.
local R = TwichUI
local A = {}
R.AuraweaveAppearance = A
A.MEDIA = R.PATH .. [[media\auraweave\]]

local FILLS = {
    living = [[fill\living_ink.tga]], minimal = [[fill\minimal.tga]],
    shadow = [[fill\shadow_ink.tga]], holy = [[fill\holy_ink.tga]],
    fire = [[fill\fire_ink.tga]], nature = [[fill\nature_ink.tga]],
    frost = [[fill\frost_ink.tga]], arcane = [[fill\arcane_ink.tga]],
    physical = [[fill\physical_ink.tga]],
}
local TRACKS = {
    charcoal = [[track\charcoal.tga]], graphite = [[track\graphite.tga]],
    warm_leather = [[track\warm_leather.tga]], brushed_metal = [[track\brushed_metal.tga]],
}
-- Authored artistic choices, never derived from spell identity or protected data.
local PALETTES = {
    shadow = {179/255,102/255,232/255}, holy = {228/255,196/255,130/255},
    fire = {234/255,160/255,71/255}, nature = {114/255,200/255,84/255},
    frost = {121/255,205/255,235/255}, arcane = {155/255,140/255,235/255},
    physical = {200/255,148/255,120/255}, neutral = {0.91,0.875,0.816},
}
local function Number(value, default, low, high)
    if type(value) ~= "number" or value ~= value then value = default end
    return math.max(low, math.min(high, value))
end
local function Zone(x, y, w, h, shown)
    return {x=x, y=y, w=w, h=h, shown=shown}
end

function A.Style(scope) return R.AuraweaveConfig.Snapshot(scope) end

-- Pure configuration inputs, suitable for Studio's hit targets. No native object readback.
function A.Layout(width, style)
    local s = style or {}
    local w = Number(width, 240, 100, 700)
    local h = Number(s.height, 18, 14, 32)
    local hasIcon = s.icon ~= false
    local iconSize, iconGap = hasIcon and h or 0, hasIcon and 2 or 0
    local right = s.iconSide == "right"
    local bx = hasIcon and not right and (iconSize+iconGap) or 0
    local bw = w-iconSize-iconGap
    -- A 14px row cannot fit an 18px font. Narrow layouts also need non-overlapping
    -- duration/stack slots and at least a small name zone. Longer names truncate.
    local size = math.min(Number(s.fontSize,11,8,18), h-4)
    local slots = (s.duration ~= false and 3.8 or 0) + (s.stacks ~= false and 2 or 0)
    if slots > 0 then size = math.min(size, math.max(8, math.floor((bw-24)/slots))) end
    local tw = s.duration ~= false and math.ceil(size*3.8) or 0
    local sw = s.stacks ~= false and math.ceil(size*2) or 0
    local pad, gap, cursor = 4, 3, bw-4
    local timeX = cursor-tw
    if tw > 0 then cursor=timeX-gap end
    local stacksX = cursor-sw
    if sw > 0 then cursor=stacksX-gap end
    local nw = math.max(1,cursor-pad)
    local zones = {
        icon=Zone(right and w-iconSize or 0,0,iconSize,h,hasIcon),
        name=Zone(bx+pad,0,nw,h,s.name ~= false),
        time=Zone(bx+timeX,0,tw,h,tw>0),
        stacks=Zone(bx+stacksX,0,sw,h,sw>0),
        fill=Zone(bx,0,bw,h,true), track=Zone(bx,0,bw,h,true),
    }
    return {width=w,height=h,barX=bx,barWidth=bw,fontSize=size,zones=zones}
end

function A.Resolve(style, polarity)
    local s = style or {}
    local palette = s.palette
    if not PALETTES[palette] then palette=polarity == "helpful" and "holy" or "shadow" end
    local rgb = PALETTES[palette]
    local brightness = Number(s.brightness,65,20,100)/100
    local fill = s.preset == "minimal" and FILLS.minimal
        or (s.palette ~= "group" and FILLS[s.palette]) or FILLS.living
    return {
        fill=A.MEDIA..fill, track=A.MEDIA..(TRACKS[s.track] or TRACKS.charcoal),
        r=rgb[1]*brightness, g=rgb[2]*brightness, b=rgb[3]*brightness,
        opacity=Number(s.opacity,100,20,100)/100,
        backgroundOpacity=Number(s.backgroundOpacity,35,0,100)/100,
        border=s.border == true,
        motion="static", -- Every native motion selection uses the verified static path.
    }
end

local function Place(region, parent, zone)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT",parent,"TOPLEFT",zone.x,-zone.y)
    region:SetSize(math.max(1,zone.w),zone.h)
    region:SetShown(zone.shown)
end
local function Font()
    -- Reuse TwichUI's LSM resolver and registered readable body font. Preserve
    -- locale-aware game faces on non-Western clients; never track aura strings.
    local base = rawget(_G,"GameFontHighlightSmall")
    local fallback = base and base.GetFont and base:GetFont() or rawget(_G,"STANDARD_TEXT_FONT")
    local locale = GetLocale and GetLocale()
    local western = locale ~= "koKR" and locale ~= "zhCN" and locale ~= "zhTW" and locale ~= "ruRU"
    local ms = R.MenuStyle
    local face = western and ms and ms.Fonts and ms.Fonts.Resolve("Alegreya Sans Medium",fallback) or fallback
    return face or fallback, fallback
end
local function TextStyle(fs, size, align, face, fallback)
    if face and fs:SetFont(face,size,"OUTLINE") == false and fallback then fs:SetFont(fallback,size,"OUTLINE") end
    fs:SetTextColor(0.96,0.94,0.88,1)
    fs:SetShadowColor(0,0,0,0.9)
    fs:SetShadowOffset(1,-1)
    fs:SetJustifyH(align)
    fs:SetJustifyV("MIDDLE")
    fs:SetWordWrap(false)
    fs:SetNonSpaceWrap(false)
end
local function Edge(edge, bar, a, b, vertical, shown)
    edge:ClearAllPoints()
    edge:SetPoint(a,bar,a,0,0)
    edge:SetPoint(b,bar,b,0,0)
    if vertical then edge:SetWidth(1) else edge:SetHeight(1) end
    -- Same restrained bronze family as Look; no third-party border calls.
    edge:SetColorTexture(0.439,0.278,0.208,0.8)
    edge:SetShown(shown)
end

function A.Apply(regions, width, style, polarity)
    local s = style or {}
    local g, paint = A.Layout(width,s), A.Resolve(s,polarity)
    local p, bar = regions.parent, regions.bar
    p:SetSize(g.width,g.height)
    p:SetAlpha(paint.opacity)
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT",p,"TOPLEFT",g.barX,0)
    bar:SetSize(g.barWidth,g.height)
    bar:SetOrientation("HORIZONTAL")
    bar:SetReverseFill(false)
    bar:SetStatusBarTexture(paint.fill)
    bar:SetStatusBarColor(paint.r,paint.g,paint.b,1)
    regions.track:SetAllPoints(bar)
    regions.track:SetTexture(paint.track)
    regions.track:SetVertexColor(1,1,1,1)
    regions.track:SetAlpha(paint.backgroundOpacity)
    Place(regions.icon,p,g.zones.icon)
    regions.icon:SetTexCoord(0.07,0.93,0.07,0.93)
    -- Text is owned by the StatusBar at OVERLAY, above its fill, and uses absolute
    -- fixed slots. Neither labels nor icon follow the remaining-duration width.
    local face, fallback = Font()
    for _, key in ipairs({"name","time","stacks"}) do
        Place(regions[key],p,g.zones[key])
        TextStyle(regions[key],g.fontSize,key == "name" and "LEFT" or "RIGHT",face,fallback)
    end
    Edge(regions.edges[1],bar,"TOPLEFT","TOPRIGHT",false,paint.border)
    Edge(regions.edges[2],bar,"BOTTOMLEFT","BOTTOMRIGHT",false,paint.border)
    Edge(regions.edges[3],bar,"TOPLEFT","BOTTOMLEFT",true,paint.border)
    Edge(regions.edges[4],bar,"TOPRIGHT","BOTTOMRIGHT",true,paint.border)
    regions.geometry = g
    return regions
end

function A.Create(parent, width, style, polarity)
    local bar=CreateFrame("StatusBar",nil,parent)
    local regions={parent=parent,bar=bar,edges={}}
    regions.track=bar:CreateTexture(nil,"BACKGROUND")
    regions.icon=parent:CreateTexture(nil,"ARTWORK")
    for i=1,4 do regions.edges[i]=bar:CreateTexture(nil,"OVERLAY",nil,0) end
    for _, key in ipairs({"name","time","stacks"}) do
        regions[key]=bar:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    end
    return A.Apply(regions,width,style,polarity)
end
