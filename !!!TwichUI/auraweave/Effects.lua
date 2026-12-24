-- Living Ink: the layers over an Auraweave bar, shared by the live native bars and the settings preview.
-- Layers are anchored to the bar's own fill texture when they are built, so the game moves them with the fill;
-- nothing here reads a value, size or position back. Motion is ordinary animation groups: the live bars hand them
-- to the native button once, and the preview plays them itself.
local R = TwichUI
local E = {}
R.AuraweaveEffects = E
local ROOT = R.PATH .. [[media\auraweave\]]
local THEMES = {
    shadow="shadow_threads", holy="holy_rays", fire="fire_embers", nature="nature_veins",
    frost="frost_crystals", arcane="arcane_threads", physical="physical_sheen",
}
local COLORS = {shadow="FFB11CF2", holy="FFFFC23C", fire="FFFF9408", nature="FF3CDB1C",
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
    return polarity=="helpful" and "nature" or "shadow"
end
local function Preview(regions)
    return regions.context=="preview" or (regions.context==nil and regions.preview==true)
end
local function Lift(r,g,b,amount) return r+(1-r)*amount, g+(1-g)*amount, b+(1-b)*amount end

-- The gradient under the layers. Minimal, a chosen theme fill and shared textures keep their own art.
function E.NativeTexture(style,polarity,baseKey)
    local choice=(style or {}).fillTexture
    if baseKey=="minimal" then return ROOT .. [[fill\minimal.tga]] end
    if baseKey~="living" and not THEMES[baseKey] then return nil end
    if choice and choice~="auto" and choice~="living" then return nil end
    return ROOT .. [[fill\ink_base.tga]]
end
function E.Enabled(style,reduced)
    return style.motion~="static" and not reduced and not style.reducedMotion and (style.motionIntensity or 60)>0
        and (style.opacity or 100)>0 and (style.fillOpacity or 100)>0
end

local function Additive(owner,layer,sub,file)
    local tex=owner:CreateTexture(nil,layer,nil,sub)
    if file then tex:SetTexture(ROOT..file) end
    tex:SetBlendMode("ADD")
    return tex
end
-- A frame exactly over the filled part of the bar, which cuts off whatever is drawn in it.
local function Clip(bar,fill)
    local clip=CreateFrame("Frame",nil,bar)
    clip:SetPoint("TOPLEFT",fill,"TOPLEFT",0,0)
    clip:SetPoint("BOTTOMRIGHT",fill,"BOTTOMRIGHT",0,0)
    clip:SetClipsChildren(true)
    clip:SetFrameLevel(bar:GetFrameLevel())
    clip:EnableMouse(false)
    return clip
end
local function Build(regions)
    local bar=regions.bar
    local fill=bar:GetStatusBarTexture()
    local fx={wisps={},motes={},groups={}}
    fx.clip=Clip(bar,fill)
    for i=1,2 do
        fx.wisps[i]=Additive(fx.clip,"ARTWORK",1)
        fx.motes[i]=Additive(fx.clip,"ARTWORK",2,[[ink\motes.tga]])
    end
    fx.flash=Additive(fx.clip,"ARTWORK",4,[[fill\ink_base.tga]])
    fx.flash:SetAllPoints(fx.clip); fx.flash:SetAlpha(0)
    -- Shown by the game only near the end; the frame is what it shows and hides.
    fx.warm=CreateFrame("Frame",nil,fx.clip)
    fx.warm:SetAllPoints(fx.clip)
    fx.warm.glow=Additive(fx.warm,"ARTWORK",3,[[fill\ink_base.tga]])
    fx.warm.glow:SetAllPoints(); fx.warm.glow:SetAlpha(0)
    -- The glow on the moving edge of the fill, above the fill and below the text.
    fx.tip=Additive(bar,"ARTWORK",5,[[ink\tip.tga]])
    fx.fill=fill
    return fx
end

-- Creates the layers once and styles them. Called before native access restrictions, and by the preview.
function E.Apply(regions,width,style,polarity)
    local s=style or {}
    if not regions.fx then
        local ok,fx=pcall(Build,regions)
        if not ok then
            if R.Fault then pcall(R.Fault,"Auraweave ink layers",fx) end
            regions.fx=false
            return nil
        end
        regions.fx=fx
    end
    local fx=regions.fx
    if not fx then return nil end
    local g=regions.geometry
    if not g then return nil end
    local w,h=g.barWidth,g.height
    local base=THEMES[s.fillTexture] and s.fillTexture or s.palette
    local theme=Theme(s,polarity,base)
    local color=COLORS[s.palette] or (polarity=="helpful" and s.helpfulColor or s.harmfulColor)
    if s.palette=="custom" then color=s.fillColor end
    local r,gr,b,a=Color(color,polarity=="helpful" and "FF3CDB1C" or "FFB11CF2")
    local strength=Clamp(s.motionIntensity or 60,0,100)/100
    local gain=Clamp(s.fillOpacity or 100,0,100)/100*Clamp(s.brightness or 100,20,100)/100*a
    local reverse=s.fillDirection=="reverse"
    local minimal=s.fillTexture=="minimal" or s.preset=="minimal"
    local bar=regions.bar
    for i=1,2 do
        local wisp,mote=fx.wisps[i],fx.motes[i]
        wisp:SetTexture(ROOT..[[ink\wisps_]]..theme..".tga")
        for _,tex in ipairs({wisp,mote}) do
            -- held against the bar, not the fill, so the art stays put while the fill drains past it
            tex:ClearAllPoints()
            tex:SetSize(w,h)
            tex:SetPoint("TOPLEFT",bar,"TOPLEFT",(i-1)*w-(reverse and 0 or w),0)
        end
        wisp:SetVertexColor(Lift(r,gr,b,.10)); wisp:SetAlpha(gain*(.55+.45*strength))
        wisp:SetShown(s.wisps~=false and not minimal)
        mote:SetVertexColor(Lift(r,gr,b,.35)); mote:SetAlpha(gain*(.55+.45*strength))
        mote:SetShown(s.motes~=false and not minimal)
    end
    fx.tip:ClearAllPoints()
    fx.tip:SetSize(math.max(10,h*1.7),h)
    fx.tip:SetPoint("CENTER",fx.fill,reverse and "LEFT" or "RIGHT",0,0)
    fx.tip:SetVertexColor(Lift(r,gr,b,.30))
    fx.tip:SetAlpha(gain*(.65+.35*strength))
    fx.tip:SetShown(s.edgeGlow~=false and not minimal)
    fx.flash:SetVertexColor(Lift(r,gr,b,.60))
    local wr,wg,wb=Color(s.lowTimeColor,"FFFFC078")
    fx.warm.glow:SetVertexColor(wr,wg*.72,wb*.45)
    fx.warm:SetShown(false)
    fx.style={width=w,motion=s.motion or "enhanced",strength=strength,reverse=reverse,minimal=minimal,
        still=not E.Enabled(s,false),assign=s.assignmentFlash~=false,gain=gain}
    return fx
end

local function Alpha(target,from,to,seconds,looping)
    local group=target:CreateAnimationGroup()
    local alpha=group:CreateAnimation("Alpha")
    alpha:SetFromAlpha(from); alpha:SetToAlpha(to); alpha:SetDuration(seconds); alpha:SetSmoothing("IN_OUT")
    if looping then group:SetLooping("BOUNCE") end
    group:SetToFinalAlpha(false)
    return group
end
local function Drift(target,distance,seconds)
    local group=target:CreateAnimationGroup()
    local move=group:CreateAnimation("Translation")
    move:SetOffset(distance,0); move:SetDuration(seconds)
    group:SetLooping("REPEAT")
    return group
end
-- The animation groups for a styled bar: shown (loop while the effect is up), assigned (once, when it lands).
-- Static, reduced and zero strength make none.
function E.Animations(regions)
    local fx=regions.fx
    local out={shown={},assigned={}}
    if not fx or fx.style.still then return out end
    local s=fx.style
    local fast=s.motion=="enhanced"
    local pace=(fast and 1 or 1.6)*(1.4-.8*s.strength)
    local direction=s.reverse and -1 or 1
    if not s.minimal then
        for i=1,2 do
            fx.wisps[i]:ClearAllPoints(); fx.motes[i]:ClearAllPoints()
            local offset=(i-1)*s.width-(s.reverse and 0 or s.width)
            fx.wisps[i]:SetPoint("TOPLEFT",regions.bar,"TOPLEFT",offset,0)
            fx.motes[i]:SetPoint("TOPLEFT",regions.bar,"TOPLEFT",offset,0)
            out.shown[#out.shown+1]=Drift(fx.wisps[i],direction*s.width,6*pace)
            out.shown[#out.shown+1]=Drift(fx.motes[i],direction*s.width,10*pace)
        end
        local a=s.gain*(.65+.35*s.strength)
        out.shown[#out.shown+1]=Alpha(fx.tip,a,a*(fast and .55 or .7),.9*pace,true)
    end
    out.shown[#out.shown+1]=Alpha(fx.warm.glow,.05,s.gain*(.30+.40*s.strength),.55,true)
    if s.assign then out.assigned[1]=Alpha(fx.flash,s.gain*(.45+.45*s.strength),0,.55,false) end
    return out
end

-- Preview only: plays what the game would play on a live bar.
function E.Play(regions)
    local fx=regions.fx
    if not Preview(regions) or not fx then return end
    local s=fx.style
    local key=table.concat({s.width,s.motion,s.strength,tostring(s.reverse),tostring(s.still),tostring(s.assign),
        tostring(s.minimal),s.gain},":")
    if fx.key~=key then
        E.Stop(regions)
        fx.key,fx.played=key,E.Animations(regions)
    end
    for _,group in ipairs(fx.played.shown) do if not group:IsPlaying() then group:Play() end end
end
function E.Flash(regions)
    local fx=regions.fx
    if not Preview(regions) or not fx or not fx.played then return end
    for _,group in ipairs(fx.played.assigned) do group:Stop(); group:Play() end
end
-- Preview only: the last part of an effect, which the game decides on live bars.
function E.Ending(regions,ending)
    local fx=regions.fx
    if not Preview(regions) or not fx then return end
    fx.warm:SetShown(ending==true)
    if ending and fx.style.still then fx.warm.glow:SetAlpha(fx.style.gain*.3) end
end
function E.Stop(regions)
    -- Never touch anything on native frames, even when called accidentally.
    local fx=regions.fx
    if not Preview(regions) or not fx or not fx.played then return end
    for _,list in pairs(fx.played) do for _,group in ipairs(list) do group:Stop() end end
    fx.key,fx.played=nil,nil
end
