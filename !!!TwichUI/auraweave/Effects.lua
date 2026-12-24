-- Living Ink media and simulated decoration. Native callers use NativeTexture only.
-- Never retain native objects, add scripts, inspect aura values or guess fill anchors.
local R = TwichUI
local E = {}
R.AuraweaveEffects = E
local ROOT = R.PATH .. [[media\auraweave\]]
local THEMES = {
    shadow="shadow_threads", holy="holy_rays", fire="fire_embers", nature="nature_veins",
    frost="frost_crystals", arcane="arcane_threads", physical="physical_sheen",
}
local COLORS = {shadow="FFB366E8", holy="FFE4C482", fire="FFEAA047", nature="FF72C854",
    frost="FF79CDEB", arcane="FF9B8CEB", physical="FFC89478", neutral="FFE8DFD0"}
local function Clamp(n,lo,hi) return math.max(lo,math.min(hi,n)) end
local function Color(hex, fallback)
    if type(hex)~="string" or #hex~=8 or not hex:match("^%x+$") then hex=fallback end
    return tonumber(hex:sub(3,4),16)/255, tonumber(hex:sub(5,6),16)/255,
        tonumber(hex:sub(7,8),16)/255, tonumber(hex:sub(1,2),16)/255
end
local function Theme(s,polarity,base)
    if THEMES[s.fxTheme] then return s.fxTheme end
    if THEMES[base] then return base end
    return polarity=="helpful" and "holy" or "shadow"
end
local function Preview(regions)
    return regions.context=="preview" or (regions.context==nil and regions.preview==true)
end
function E.NativeTexture(style,polarity,baseKey)
    local s=style or {}
    if baseKey=="minimal" then
        return ROOT .. [[fill\minimal.tga]]
    end
    -- A resolved registered/LSM path must stay selected; don't replace external artwork.
    if baseKey~="living" and not THEMES[baseKey] then return nil end
    local theme=Theme(s,polarity,baseKey)
    local bits=(s.edgeGlow~=false and 1 or 0)+(s.wisps~=false and 2 or 0)+(s.motes==true and 4 or 0)
    -- Without flowing ink (bit 2) the theme draws nothing, so one file serves every theme.
    if math.floor(bits / 2) % 2 == 0 then theme = "shadow" end
    return ROOT .. "derived\\" .. theme .. "_" .. bits .. ".tga"
end
function E.Enabled(style,reduced)
    return style.motion~="static" and not reduced and not style.reducedMotion and (style.motionIntensity or 35)>0
        and (style.opacity or 100)>0 and (style.fillOpacity or 100)>0
end
function E.Create(regions,width,style,polarity)
    if not Preview(regions) then return nil end
    if not regions.fx then
        local fx={layers={},active=false}
        for i=1,3 do
            local tex=regions.bar:CreateTexture(nil,"ARTWORK",nil,i)
            tex:SetBlendMode("BLEND"); tex:Hide(); fx.layers[i]=tex
        end
        regions.fx=fx
    end
    return E.Apply(regions,width,style,polarity)
end
function E.Apply(regions,width,style,polarity)
    if not Preview(regions) or not regions.fx then return nil end
    local fx,s=regions.fx,style or {}
    fx.style=s; fx.geometry=regions.geometry
    fx.theme=Theme(s,polarity,THEMES[s.fillTexture] and s.fillTexture or s.palette)
    local color=COLORS[s.palette] or (polarity=="helpful" and s.helpfulColor or s.harmfulColor)
    if s.palette=="custom" then color=s.fillColor end
    fx.r,fx.g,fx.b,fx.a=Color(color,COLORS[polarity=="helpful" and "holy" or "shadow"])
    fx.intensity=Clamp(s.motionIntensity or 35,0,100)/100
    fx.opacity=Clamp(s.fillOpacity or 100,0,100)/100 * Clamp(s.brightness or 65,20,100)/100 * fx.a
    fx.layers[1]:SetTexture(ROOT.."fx\\"..THEMES[fx.theme]..".tga")
    fx.layers[2]:SetTexture(ROOT..[[flipbook\sparse_motes_breath_8f.tga]])
    fx.layers[3]:SetTexture(ROOT..[[flipbook\edge_shimmer_breath_8f.tga]])
    for i=1,3 do fx.layers[i]:SetVertexColor(fx.r,fx.g,fx.b,1); fx.layers[i]:Hide() end
    fx.cueTexture=false
    fx.active=E.Enabled(s,false)
    return fx
end
-- A preview rectangle is computed exclusively from the known sample's fraction.
-- UV cropping cuts rather than squeezes the source; no wrapping/non-seamless loops.
local function Crop(tex,bar,x,y,width,height,left,right,top,bottom)
    tex:ClearAllPoints(); tex:SetPoint("TOPLEFT",bar,"TOPLEFT",x,-y)
    tex:SetSize(width,height); tex:SetTexCoord(left,right,top,bottom)
end
function E.Update(regions,sample,elapsed)
    if not Preview(regions) then return end
    local fx=regions.fx
    if not fx or not fx.active then return end
    local s,g=fx.style,fx.geometry
    local fraction=Clamp(sample.fraction,0,1)
    if fraction<=0 or sample.expired then
        for i=1,3 do fx.layers[i]:Hide() end
        return
    end
    local reverse=s.fillDirection=="reverse"
    local w,h=g.barWidth,g.height
    local left=reverse and 1-fraction or 0
    local right=reverse and 1 or fraction
    local phase=elapsed+(sample.slot or 1)*.71
    local gain=fx.opacity*fx.intensity*(s.motion=="enhanced" and 1.5 or 1)
    local breath=.70+.30*math.sin(phase*1.55)
    local wisp,mote,edge=fx.layers[1],fx.layers[2],fx.layers[3]
    if s.wisps~=false then
        local drift=.018*(1+math.sin(phase*.67)) -- 0..0.036: crop, never repeat seams
        Crop(wisp,regions.bar,left*w,0,fraction*w,h,left*.94+drift,right*.94+drift,0,1)
        wisp:SetAlpha(.18*gain*breath); wisp:Show()
    else wisp:Hide() end
    local cell=math.floor((phase%4.2)/4.2*8)
    local col,row=cell%4,math.floor(cell/4)
    if s.motes==true then
        Crop(mote,regions.bar,left*w,0,fraction*w,h,(col+left)/4,(col+right)/4,row/2,(row+1)/2)
        mote:SetAlpha(.21*gain); mote:Show()
    else mote:Hide() end
    local cue=sample.cue
    local age=sample.cueAge or math.huge
    local flare=s.motion=="enhanced" and (cue=="apply" or cue=="refresh" or cue=="stacks")
        and (cue~="apply" or s.assignmentFlash~=false) and age<.65
    local expiring=sample.remaining>0 and sample.remaining<=3
    local glint=s.edgeGlow~=false and (flare or expiring)
    if s.edgeGlow~=false then
        if glint then
            if not fx.cueTexture then edge:SetTexture(ROOT..[[fx\tip_glint.tga]]); fx.cueTexture=true end
            -- Tip glints remain wholly inside active fill, including reverse and near-zero.
            local gw=math.min(fraction*w,math.max(5,h*1.8))
            local x=reverse and left*w or right*w-gw
            Crop(edge,regions.bar,x,0,gw,h,0,1,0,1)
            local pulse=flare and math.max(0,1-age/.65) or (.35+.15*math.sin(phase*3.4))
            edge:SetAlpha(Clamp(.22*gain+pulse*.35*gain,0,.48))
            if expiring then edge:SetVertexColor(1,.79,.53,1) else edge:SetVertexColor(fx.r,fx.g,fx.b,1) end
        else
            if fx.cueTexture then edge:SetTexture(ROOT..[[flipbook\edge_shimmer_breath_8f.tga]]); fx.cueTexture=false end
            Crop(edge,regions.bar,left*w,0,fraction*w,h,(col+left)/4,(col+right)/4,row/2,(row+1)/2)
            edge:SetAlpha(.20*gain*breath); edge:SetVertexColor(fx.r,fx.g,fx.b,1)
        end
        edge:Show()
    else edge:Hide() end
end
function E.Stop(regions)
    -- Never touch anything on native frames, even when called accidentally.
    if not Preview(regions) or not regions.fx then return end
    for i=1,3 do regions.fx.layers[i]:Hide() end
end
