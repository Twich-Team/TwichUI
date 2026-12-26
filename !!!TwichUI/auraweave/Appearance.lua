-- Shared native-initializer / Studio skin. Geometry comes exclusively from config.
-- Native callers discard all regions after binding; later Apply is preview-only.
local R = TwichUI
local M = assert(R.AuraweaveMedia, "Auraweave Media must load before Appearance")
local A = { MEDIA = M.MEDIA }
R.AuraweaveAppearance = A
local TEXT_KEYS = {"name","time","stacks"}
local PREFIX = {name="name",time="duration",stacks="stacks"}
local ALIGN = {left="LEFT",center="CENTER",right="RIGHT"}
local OUTLINE = {none="",outline="OUTLINE",thick="THICKOUTLINE"}
local function Number(value, default, low, high)
    if type(value) ~= "number" or value ~= value then value = default end
    return math.max(low, math.min(high, value))
end
local function TextSetting(s, key, suffix, default)
    local prefix = PREFIX[key]
    local value
    if s[prefix .. "Style"] then value = s[prefix .. suffix]
    elseif suffix == "FontAlign" and key ~= "name" then return "right"
    else value = s[suffix:sub(1,1):lower() .. suffix:sub(2)] end
    if value == nil then return default end
    return value
end
local function Zone(x, y, w, h, shown) return {x=x,y=y,w=w,h=h,shown=shown} end
function A.Style(scope) return R.AuraweaveConfig.Snapshot(scope) end

function A.Layout(width, style)
    local s = style or {}
    local w, h = Number(width,240,100,700), Number(s.height,18,s.previewLayers and 12 or 14,48)
    local nameOn, timeOn, stacksOn = s.name ~= false, s.duration ~= false, s.stacks ~= false
    -- A count that reads after the name takes no place of its own.
    local joined = (s.stackPlace == "name" or s.stackPlace == "before") and stacksOn and nameOn and s.stackPlace
    local stacksShown = stacksOn
    if joined then stacksOn = false end
    local count = (nameOn and 1 or 0) + (timeOn and 1 or 0) + (stacksOn and 1 or 0)
    local pad, gap = 4, 3
    -- Reserve readable slots even with a 48px icon requested on a 100px row.
    -- Size limits describe effective geometry; they never change saved preferences.
    local minimumBar = math.max(44, 2*pad + (nameOn and 12 or 0) + (timeOn and 23 or 0)
        + (stacksOn and 12 or 0) + math.max(0,count-1)*gap)
    local iconGap = s.icon ~= false and Number(s.iconGap,2,0,16) or 0
    local requestedIcon = Number(s.iconSize,0,0,48)
    local iconSize = s.icon ~= false and math.min(requestedIcon == 0 and h or requestedIcon,h,w-iconGap-minimumBar) or 0
    local right = s.iconSide == "right"
    local bx = iconSize > 0 and not right and iconSize+iconGap or 0
    local bw = w-iconSize-iconGap
    local sizes = {}
    for _,key in ipairs(TEXT_KEYS) do
        sizes[key] = math.min(Number(TextSetting(s,key,"FontSize",11),11,6,32),h-4)
    end
    local inner = bw-2*pad
    local nameFloor = nameOn and math.min(60,math.max(12,inner*.30)) or 0
    local sideBudget = inner-nameFloor-math.max(0,count-1)*gap
    local sideMinimum = (timeOn and 23 or 0) + (stacksOn and 12 or 0)
    local extra = (timeOn and (sizes.time-6)*3.8 or 0) + (stacksOn and (sizes.stacks-6)*2 or 0)
    local ratio = extra > 0 and math.min(1,math.max(0,sideBudget-sideMinimum)/extra) or 1
    if timeOn then sizes.time = math.floor(6+(sizes.time-6)*ratio) end
    if stacksOn then sizes.stacks = math.floor(6+(sizes.stacks-6)*ratio) end
    local tw, sw = timeOn and math.ceil(sizes.time*3.8) or 0, stacksOn and math.ceil(sizes.stacks*2) or 0
    local cursor = bw-pad
    local tx = cursor-tw
    if timeOn then cursor=tx-gap end
    local sx = cursor-sw
    if stacksOn then cursor=sx-gap end
    local nw = math.max(1,cursor-pad)
    -- A short name slot gets a smaller face rather than overlapping another region.
    if nameOn then sizes.name = math.min(sizes.name,math.max(6,math.floor(nw/1.5))) end
    local zones = {
        icon=Zone(right and w-iconSize or 0,math.floor((h-iconSize)/2),iconSize,iconSize,s.icon ~= false),
        name=Zone(bx+pad,0,nw,h,nameOn), time=Zone(bx+tx,0,tw,h,timeOn),
        stacks=joined and Zone(bx+pad,0,math.ceil(sizes.stacks*2),h,stacksShown) or Zone(bx+sx,0,sw,h,stacksOn), fill=Zone(bx,0,bw,h,true),
        track=Zone(bx,0,bw,h,true), border=Zone(bx,0,bw,h,s.border == true),
    }
    return {joined=joined,width=w,height=h,barX=bx,barWidth=bw,fontSize=sizes.name,fontSizes=sizes,zones=zones}
end

function A.Resolve(style, polarity, context)
    local s = style or {}
    local fill, fillState, fillKey = M.Fill(s.fillTexture,s,polarity,context)
    local track, trackState = M.Track(s.track)
    local r,g,b,a = M.Palette(s,polarity)
    local L = R.LivingInterface
    local material = L and L.AURAS[s.pilotMaterial]
    if s.painted and L then
        fill = L.PaintedPath("auraweave/" .. s.painted .. "/body", s.paintTint)
        fillState, fillKey = "builtin", s.painted
        r,g,b,a = M.Color(s.paintTint,"FFFFFFFF")
    elseif material then
        fill, track = L.Path("underlay/fill_" .. (s.preset == "minimal" and "satin" or material.fill)), L.Path("underlay/track_slate")
        fillState, trackState = "builtin", "builtin"
        r,g,b,a = M.Color(s.pilotTint,material.color)
    end
    -- Ethereal suppresses the frame and track without overwriting their
    -- saved settings. Legacy fills and explicit spell textures stay intact.
    local bare = s.painted and (s.previewTreatment or s.boundaryStyle)=="ethereal"
    local br,bg,bb,ba = M.Color(s.backgroundColor,"FFFFFFFF")
    local brightness = Number(s.brightness,100,20,100)/100
    return {
        fill=fill,fillState=fillState,fillKey=fillKey,track=track,trackState=trackState,
        r=r*brightness,g=g*brightness,b=b*brightness,fillAlpha=a*Number(s.fillOpacity,100,0,100)/100,
        backgroundR=br,backgroundG=bg,backgroundB=bb,backgroundAlpha=ba,
        opacity=Number(s.opacity,100,0,100)/100,
        backgroundOpacity=bare and 0 or Number(s.backgroundOpacity,35,0,100)/100,
        border=not bare and s.border == true,reverse=s.fillDirection == "reverse",
        -- Decorative binding is exclusively Motion.BindNative, after this skin.
        motion="static",
    }
end

-- Also useful to a visual font sample. No native text or layout is consulted.
function A.TextStyle(style, key)
    local s = style or {}
    key = PREFIX[key] and key or (key == "duration" and "time" or "name")
    local face,state,fallback = M.Font(TextSetting(s,key,"FontFamily","readable"))
    local r,g,b,a = M.Color(TextSetting(s,key,"FontColor","FFF5F0E0"),"FFF5F0E0")
    local sr,sg,sb,sa = M.Color(TextSetting(s,key,"FontShadowColor","DD000000"),"DD000000")
    local pr,pg,pb,pa = M.Color(TextSetting(s,key,"FontPlateColor","FF000000"),"FF000000")
    return {face=face,fontState=state,fallback=fallback,
        plate=Number(TextSetting(s,key,"FontPlate",0),0,0,100)/100*pa,pr=pr,pg=pg,pb=pb,
        size=Number(TextSetting(s,key,"FontSize",11),11,6,32),
        outline=OUTLINE[TextSetting(s,key,"FontOutline","outline")] or "OUTLINE",
        align=ALIGN[TextSetting(s,key,"FontAlign",key == "name" and "left" or "right")] or "LEFT",
        r=r,g=g,b=b,a=a,shadow=TextSetting(s,key,"FontShadow",true),sr=sr,sg=sg,sb=sb,sa=sa}
end
local function Place(region, parent, zone)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT",parent,"TOPLEFT",zone.x,-zone.y)
    region:SetSize(math.max(1,zone.w),math.max(1,zone.h))
    region:SetShown(zone.shown)
end
local function TextStyle(fs, paint, size)
    if paint.face and fs:SetFont(paint.face,size,paint.outline) == false and paint.fallback then
        fs:SetFont(paint.fallback,size,paint.outline)
    end
    fs:SetTextColor(paint.r,paint.g,paint.b,paint.a)
    fs:SetShadowColor(paint.sr,paint.sg,paint.sb,paint.shadow and paint.sa or 0)
    fs:SetShadowOffset(paint.shadow and 1 or 0,paint.shadow and -1 or 0)
    fs:SetJustifyH(paint.align)
    fs:SetJustifyV("MIDDLE")
    fs:SetWordWrap(false)
    fs:SetNonSpaceWrap(false)
end
local function Edge(edge, owner, a, b, vertical, shown, s, color, thickness)
    edge:ClearAllPoints()
    edge:SetPoint(a,owner,a,0,0)
    edge:SetPoint(b,owner,b,0,0)
    if vertical then edge:SetWidth(thickness) else edge:SetHeight(thickness) end
    local r,g,blue,alpha = M.Color(color,"FF70513B")
    -- A shallow bronze bevel uses the same four inner rails as a solid line.
    -- The dark track texture would multiply this small edge almost to black.
    local gain = s.borderMaterial == "solid" and 1 or (a == "TOPLEFT" and 1.10 or .78)
    edge:SetColorTexture(math.min(1,r*gain),math.min(1,g*gain),math.min(1,blue*gain),alpha)
    edge:SetVertexColor(1,1,1,1)
    edge:SetShown(shown)
end
local function Edges(edges, owner, shown, style, color, thickness)
    Edge(edges[1],owner,"TOPLEFT","TOPRIGHT",false,shown,style,color,thickness)
    Edge(edges[2],owner,"BOTTOMLEFT","BOTTOMRIGHT",false,shown,style,color,thickness)
    Edge(edges[3],owner,"TOPLEFT","BOTTOMLEFT",true,shown,style,color,thickness)
    Edge(edges[4],owner,"TOPRIGHT","BOTTOMRIGHT",true,shown,style,color,thickness)
end
-- Live text cannot be measured, but a region can be anchored to it: a font string left to size itself carries
-- its plate along. The name then needs a clipping frame, so a long one still stops before the time.
local function Behind(plate, text, pad, height)
    plate:ClearAllPoints()
    plate:SetPoint("LEFT",text,"LEFT",-pad,0)
    plate:SetPoint("RIGHT",text,"RIGHT",pad,0)
    plate:SetHeight(math.max(1,height-2))
end
local function NameClip(regions)
    if regions.nameClip == nil then
        local clip=CreateFrame("Frame",nil,regions.top)
        if clip and clip.SetClipsChildren then
            clip:SetClipsChildren(true)
            regions.nameClip=clip
        else regions.nameClip=false end
    end
    return regions.nameClip
end
local function HugPlates(regions, g, s)
    local plates,p=regions.plates,regions.parent
    if not plates then return end
    local name,plate,zone=regions.name,plates.name,g.zones.name
    local paint=A.TextStyle(s,"name")
    local hug=paint.plate>0 and paint.align=="LEFT" and zone.shown
    local clip=hug and g.joined~="name" and NameClip(regions)
    if clip then
        clip:ClearAllPoints()
        if g.joined=="before" then
            clip:SetPoint("LEFT",regions.stacks,"RIGHT",0,0)
            clip:SetPoint("RIGHT",p,"TOPLEFT",zone.x+zone.w+3,-g.height/2)
            clip:SetHeight(math.max(1,zone.h))
        else
            clip:SetPoint("TOPLEFT",p,"TOPLEFT",zone.x-3,-zone.y)
            clip:SetSize(math.max(1,zone.w+6),math.max(1,zone.h))
        end
        name:SetParent(clip)
        plate:SetParent(clip)
        name:ClearAllPoints()
        name:SetWidth(0)
        name:SetPoint("LEFT",clip,"LEFT",g.joined=="before" and 0 or 3,0)
        regions.clipped=true
    elseif regions.clipped then
        name:SetParent(regions.top)
        plate:SetParent(regions.top)
        regions.clipped=false
    end
    if clip or (hug and g.joined=="name") then Behind(plate,name,g.joined=="before" and 0 or 3,zone.h) end
    -- Time and count sit at one point, so they are as wide as what they say. A count is often empty, so its
    -- plate takes no padding and vanishes with it.
    for key,pad in pairs({time=2,stacks=0}) do
        local text,slot=regions[key],g.zones[key=="time" and "time" or "stacks"]
        paint=A.TextStyle(s,key)
        if paint.plate>0 and slot.shown and not (g.joined and key=="stacks") then
            local shift=paint.align=="RIGHT" and slot.w or (paint.align=="CENTER" and slot.w/2 or 0)
            text:ClearAllPoints()
            text:SetWidth(0)
            text:SetPoint(paint.align,p,"TOPLEFT",slot.x+shift,-(slot.y+slot.h/2))
            Behind(plates[key],text,pad,slot.h)
        end
    end
    if g.joined and A.TextStyle(s,"stacks").plate>0 then Behind(plates.stacks,regions.stacks,0,zone.h) end
end
function A.Apply(regions, width, style, polarity)
    local s = M.BaseStyle(style or {},polarity)
    local g, paint = A.Layout(width,s), A.Resolve(s,polarity,regions.context)
    local p, bar = regions.parent, regions.bar
    p:SetSize(g.width,g.height)
    p:SetAlpha(paint.opacity)
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT",p,"TOPLEFT",g.barX,0)
    bar:SetSize(g.barWidth,g.height)
    bar:SetOrientation("HORIZONTAL")
    bar:SetReverseFill(paint.reverse)
    local loaded = bar:SetStatusBarTexture(paint.fill)
    if s.painted and loaded == false then
        if R.Fault then R.Fault("Auraweave artwork", "Missing painted fill " .. s.painted) end
        bar:SetStatusBarTexture(M.MEDIA .. M.FILLS.living)
    end
    -- The StatusBar owns the crop and value. The art carries its own full color.
    if s.painted and loaded ~= false then
        local body = bar:GetStatusBarTexture()
        if body then body:SetBlendMode("BLEND") end
    end
    -- Vertex alpha leaves the texture's own Alpha untouched for Motion binding.
    bar:SetStatusBarColor(paint.r,paint.g,paint.b,paint.fillAlpha)
    regions.track:ClearAllPoints()
    regions.track:SetAllPoints(bar)
    regions.track:SetTexture(paint.track)
    regions.track:SetVertexColor(paint.backgroundR,paint.backgroundG,paint.backgroundB,paint.backgroundAlpha)
    regions.track:SetAlpha(paint.backgroundOpacity)
    Place(regions.icon,p,g.zones.icon)
    local crop = Number(s.iconInset,7,0,20)/100
    regions.icon:SetTexCoord(crop,1-crop,crop,1-crop)
    -- Fixed independent slots are above fill and remain readable over depleted track.
    for _,key in ipairs(TEXT_KEYS) do
        Place(regions[key],p,g.zones[key])
        local text=A.TextStyle(s,key)
        TextStyle(regions[key],text,g.fontSizes[key])
        -- A plate starts as the text's slot. HugPlates then ties it to the words wherever that is safe.
        local plate,zone=regions.plates and regions.plates[key],g.zones[key]
        if plate then
            plate:ClearAllPoints()
            plate:SetPoint("TOPLEFT",p,"TOPLEFT",zone.x-3,-zone.y-1)
            plate:SetSize(math.max(1,zone.w+6),math.max(1,zone.h-2))
            plate:SetTexture(M.MEDIA .. [[ink\plate.tga]])
            plate:SetVertexColor(text.pr,text.pg,text.pb)
            plate:SetAlpha(text.plate)
            plate:SetShown(zone.shown and text.plate>0)
        end
    end
    if g.joined then
        -- The name takes the width of its own text, which lets the count follow it even when the game keeps both
        -- to itself: nothing here measures them.
        local name, count, zone = regions.name, regions.stacks, g.zones.name
        name:ClearAllPoints()
        count:ClearAllPoints()
        count:SetWidth(0)
        count:SetJustifyH("LEFT")
        if g.joined == "before" then
            -- The count leads, and the name keeps a right edge, so it shortens before the time left.
            count:SetPoint("LEFT",p,"TOPLEFT",zone.x,-g.height/2)
            name:SetPoint("LEFT",count,"RIGHT",0,0)
            name:SetPoint("RIGHT",p,"TOPLEFT",zone.x+zone.w,-g.height/2)
            name:SetJustifyH("LEFT")
        else
            name:SetPoint("LEFT",p,"TOPLEFT",zone.x,-g.height/2)
            name:SetWidth(0)
            count:SetPoint("LEFT",name,"RIGHT",3,0)
        end
    end
    HugPlates(regions,g,s)
    Edges(regions.edges,bar,paint.border,s,s.borderColor,Number(s.borderThickness,1,1,3))
    Edges(regions.iconEdges,regions.icon,s.icon ~= false and s.iconBorder == true,s,s.iconBorderColor,math.min(Number(s.iconBorderThickness,1,1,3),math.max(1,g.zones.icon.w)))
    regions.geometry, regions.paint = g, paint
    local effects = R.AuraweaveEffects
    if regions.context == "preview" and effects then effects.Apply(regions,width,s,polarity) end
    return regions
end
function A.RestylePreview(regions, width, style, polarity)
    if regions.context == "preview" then
        return A.Apply(regions, width, style, polarity)
    end
end

function A.SetPreviewValue(regions, fraction)
    if regions.context ~= "preview" then return end
    regions.bar:SetValue(fraction)
    local effects = R.AuraweaveEffects
    if effects then effects.PreviewFill(regions,fraction) end
end

function A.Create(parent, width, style, polarity, context, pilotMote)
    local bar = CreateFrame("StatusBar",nil,parent)
    local regions = {parent=parent,bar=bar,edges={},iconEdges={},
        context=context == "native" and "native" or "preview",preview=context ~= "native",pilotMote=pilotMote}
    regions.track=bar:CreateTexture(nil,"BACKGROUND")
    regions.icon=parent:CreateTexture(nil,"ARTWORK")
    -- Text and borders sit on their own frame so the ink layers can never cover them.
    local top=CreateFrame("Frame",nil,bar)
    top:SetAllPoints(bar)
    if top.SetFrameLevel and bar.GetFrameLevel then top:SetFrameLevel(bar:GetFrameLevel()+3) end
    regions.top,regions.plates=top,{}
    for _,key in ipairs(TEXT_KEYS) do regions.plates[key]=top:CreateTexture(nil,"ARTWORK") end
    for i=1,4 do
        regions.edges[i]=top:CreateTexture(nil,"OVERLAY",nil,0)
        regions.iconEdges[i]=parent:CreateTexture(nil,"OVERLAY",nil,0)
    end
    for _,key in ipairs(TEXT_KEYS) do
        regions[key]=top:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    end
    A.Apply(regions,width,style,polarity)
    -- A live bar's layers are built now too, while its button still accepts setup.
    local effects = R.AuraweaveEffects
    if regions.context == "native" and effects then effects.Apply(regions,width,style,polarity) end
    return regions
end
