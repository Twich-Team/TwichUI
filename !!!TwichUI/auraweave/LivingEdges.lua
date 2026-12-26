-- Fixed-size paint at the client-owned fill anchor. All live work ends at
-- initialization. The client moves the anchor and runs the native tracks.
local R = TwichUI
local Edges = {}
R.AuraweaveEdges = Edges
local min,max = math.min,math.max
local ink = R.PATH .. [[media\auraweave\ink\]]

-- B uses a single short-lived piece of school artwork, never an attached
-- ornament. "sample" locates a bright vein in the supplied body for low
-- fill. Poses return displacement in row heights, scale and light.
local sin,pi=math.sin,math.pi
local schools={
    holy={sample=0.74,art="micro_mote_a",size=.73,life=1.15,period=2.58,pose=function(t,bell)
        return .08*t,.23*t,.80+.24*bell,.81*bell^3
    end},
    shadow={sample=0.7,art="micro_dissolve",size=1.75,life=2.14,period=3.52,inside=true,pose=function(t,bell)
        return -.58*t,.12*bell,.77+.30*t,.34*bell^2
    end},
    fire={sample=0.15,art="micro_mote_b",size=.42,life=.76,period=1.84,pose=function(t,bell)
        return .16*bell,.43*t,.98-.38*t,.94*bell^2
    end},
    frost={sample=0.19,art="micro_mote_a",size=.71,life=.96,period=2.72,pose=function(t,bell)
        return 0,.05,.72+.28*bell,.90*bell^4
    end},
    nature={sample=0.34,art="micro_mote_b",size=.54,life=1.66,period=3.11,pose=function(t,bell)
        return .20*bell-.09*t,.28*t,.88+.12*bell,.76*bell^2
    end},
    arcane={sample=0.49,art="particle",size=.96,life=1.12,period=2.93,pose=function(t,bell)
        return -.09*t,.03*bell,.56+.53*bell,.78*bell^3
    end},
    blood={sample=0.68,art="body",size=1,life=1.84,period=3.36,inside=true,pose=function(t,bell)
        -- A second, shallower beat in the painted veins.
        return 0,0,1,.43*bell^2*(.57+.43*sin(4*pi*t))
    end},
    poison={sample=0.7,art="micro_mote_a",size=.53,life=1.27,period=2.66,pose=function(t,bell)
        return .06*bell,-.28*t*t,.64+.40*bell,.84*bell^2
    end},
}

function Edges.Detach(fx)
    if fx.maskedBody then
        fx.maskedBody:RemoveMaskTexture(fx.mask)
        fx.maskedBody=nil
    end
end

local function FeatherMask(fx,q,s,feather)
    local g=q.geometry
    local side=s.reverse and "LEFT" or "RIGHT"
    fx.mask:SetSize(g.barWidth,g.height)
    fx.mask:SetPoint(side,fx.boundary,side)
    local span=max(1,g.barWidth/(5*feather))
    fx.mask:SetTexture(ink..(s.reverse and "mask_edge_rev.tga" or "mask_edge.tga"),"CLAMP","CLAMPTOBLACKADDITIVE")
    fx.mask:SetTexCoord(s.reverse and 0 or 1-span,s.reverse and span or 1,0,1)
    return side,span
end

-- A fixed falloff at the depleted end attenuates passing illumination
-- without ever inspecting the position of a live fill.
local function Fade(mask,bar,reverse,height,width)
    local start=reverse and "RIGHT" or "LEFT"
    mask:ClearAllPoints()
    mask:SetSize(width,height)
    mask:SetPoint(start,bar,start)
    mask:SetTexture(ink..(reverse and "mask_edge.tga" or "mask_edge_rev.tga"),"CLAMP","CLAMPTOBLACKADDITIVE")
    local span=min(5.8,width/(height*7))
    mask:SetTexCoord(reverse and 1-span or 0,reverse and 1 or span,0,1)
end

local function Create(q)
    local frame=CreateFrame("Frame",nil,q.bar,not q.preview and "DisableUntrustedLayoutScriptsTemplate" or nil)
    frame:EnableMouse(false)
    frame:SetFrameLevel(q.bar:GetFrameLevel()+2)
    frame:SetClipsChildren(true)
    local mask=frame:CreateMaskTexture()
    mask:SetAllPoints(frame)
    local calm=frame:CreateMaskTexture()
    calm:SetAllPoints(frame)
    return {frame=frame,mask=mask,calm=calm,art={},paths={}}
end

-- Stable row offsets for repeated materials, including rows in a native pool.
local serial=0
function Edges.Style(fx,q,style,s,path,visible)
    local e=fx.living
    if not e then
        e=Create(q)
        serial=serial+1
        e.phase=(serial*.381966)%1
        fx.living=e
    end
    e.frame:Hide()
    for _,tex in pairs(e.art) do tex:Hide() end
    local school=schools[s.painted]
    local h=q.geometry.height
    local border=min(h*.15,(style.spacing or 2)*.5)
    e.frame:ClearAllPoints()
    e.frame:SetPoint("TOPLEFT",q.bar,"TOPLEFT",0,border)
    e.frame:SetPoint("BOTTOMRIGHT",q.bar,"BOTTOMRIGHT",0,-border)
    Fade(e.mask,q.bar,s.reverse,h,q.geometry.barWidth)
    local clamp="CLAMPTOBLACKADDITIVE"
    e.calm:SetTexture(ink..(style.duration~=false and "mask_calm.tga" or "mask_bar.tga"),clamp,clamp)
    local sign,side=s.reverse and -1 or 1,s.reverse and "LEFT" or "RIGHT"
    local color=R.AuraweaveMedia.Color
    local function Art(key,role,depth,width,height,x,y,alpha,shared,drained)
        local tex=e.art[key]
        if not tex then
            local owner=drained and q.bar or e.frame
            tex=owner:CreateTexture(nil,"ARTWORK",nil,depth)
            tex:SetBlendMode("BLEND")
            if not drained then tex:AddMaskTexture(e.mask); tex:AddMaskTexture(e.calm) end
            if tex.SetSnapToPixelGrid then tex:SetSnapToPixelGrid(false); tex:SetTexelSnappingBias(0) end
            e.art[key]=tex
        end
        local file=R.LivingInterface.PaintedPath((shared and "shared/" or path).."micro_"..role,
            not shared and style.paintTint)
        if e.paths[key]~=file then
            if tex:SetTexture(file)==false then
                e.paths[key]=nil
                if R.Fault then R.Fault("Auraweave Living Edges","Missing "..role) end
                return false
            end
            e.paths[key]=file
        end
        local red,green,blue=color(style.paintTint or (shared and s.recipe.light or "FFFFFFFF"))
        tex:SetVertexColor(red,green,blue)
        tex:SetTexCoord(s.reverse and 1 or 0,s.reverse and 0 or 1,0,1)
        tex:SetSize(width,height)
        tex:ClearAllPoints()
        tex:SetPoint("CENTER",drained and q.bar or fx.boundary,drained and (s.reverse and "RIGHT" or "LEFT") or side,sign*x,y)
        tex:SetAlpha(alpha)
        tex:Show()
        return true
    end
    local rich=style.edgePreset=="ascendant"
    local quiet=style.edgePreset=="restrained"
    s.size=(style.crestSize or 100)/100
    s.accent=(s.edge or s.light) and min(1,s.gain*(style.crestIntensity or 100)/100*
        (quiet and .72 or rich and 1.12 or 1)) or 0
    s.height=h
    local living=s.treatment=="living"
    local count=quiet and 0 or (style.edgeParticles or 1)
    s.count=s.particle and min(count,s.budget,h<16 and 1 or 2) or 0
    -- The school paintings share the Studio recipes. Native tracks use
    -- their lifetime and pose extrema, never a synthetic duration or a
    -- read of the current fill. Interior light stays inside the clip.
    local function Mote(i)
        local key=i==1 and "a" or "b"
        local blood=living and s.painted=="blood"
        local inside=living and school.inside
        local name=blood and "vein_"..key or inside and "inner_"..key or key
        local tex=e.art[name]
        if not tex then
            tex=(inside and fx.clip or e.frame):CreateTexture(nil,"ARTWORK",nil,3)
            tex:SetBlendMode("ADD")
            if inside then tex:AddMaskTexture(fx.mask) end
            tex:AddMaskTexture(e.mask)
            tex:AddMaskTexture(e.calm)
            if tex.SetSnapToPixelGrid then tex:SetSnapToPixelGrid(false); tex:SetTexelSnappingBias(0) end
            e.art[name]=tex
        end
        local role=living and school.art or "particle"
        if tex:SetTexture(R.LivingInterface.PaintedPath(path..role,style.paintTint))==false then return end
        local red,green,blue=color(style.paintTint or "FFFFFFFF")
        tex:SetVertexColor(red,green,blue)
        tex:SetTexCoord(s.reverse and 1 or 0,s.reverse and 0 or 1,0,1)
        tex:SetAlpha(0)
        tex:ClearAllPoints()
        if blood then
            tex:SetAllPoints(q.bar)
        else
            local size=h*(living and school.size or .47)*(i==1 and 1 or .76)
            local inset=inside and .88 or living and .37 or 1.6
            tex:SetSize(size,inside and size*.5 or size)
            tex:SetPoint("CENTER",fx.boundary,side,-sign*h*(inset+(i-1)*.77),h*(s.painted=="fire" and -.18 or 0))
        end
        tex:Show()
        s[key]=name
    end
    for i=1,s.count do
        if visible["mote"..i]~=false and (s.painted~="blood" or s.wisps) then Mote(i) end
    end
    s.eventGain=(style.eventIntensity or 75)/100
    s.dissolve=(style.dissolveOpacity or 70)/100
    s.assign=s.assign and s.eventGain>0 and visible.apply~=false and
        Art("apply","apply_sweep",4,h*3.6,h*.9,-h*.98,0,0,true)
    s.stack=s.previewEvents and s.eventGain>0 and visible.stack~=false and
        Art("stack","stack_flare",5,h*1.32,h*1.32,-h*.22,0,0,true)
    s.refresh=s.ending and s.eventGain>0 and visible.refresh~=false and
        Art("renew",rich and "energy_ripple" or "refresh_wave",4,h*3,h*(rich and 1.5 or .75),-h*.54,0,0,true)
    s.window=s.ending and s.eventGain>0 and visible.window~=false and
        Art("warm","core_glow",0,h*1.66,h*1.66,-h*.15,0,.2*s.gain*s.eventGain,true)
    fx.warm=s.window and e.art.warm or nil
    if fx.warm then fx.warm:Hide() end
    -- A native refresh window is a safe time for a small shedding wisp.
    -- The client removes the row on expiration. Only a preview can retain
    -- detached paint after that instant.
    local shed=s.ending and s.dissolve>0 and visible.dissolve~=false
    s.shed=shed and Art("shed","dissolve",3,h*2.3,h*1.15,-h*.28,0,0)
    s.expire=q.preview and shed and
        Art("release","dissolve",3,h*2.6,h*1.3,h*1.05,0,0,false,true)
    if s.expire and rich and s.count>0 then
        local mist=s.painted=="poison" or s.painted=="shadow" or s.painted=="nature"
        s.dust=Art("dust",mist and "dust_cloud" or "particle_burst",4,h*2,h,h*.84,0,0,true,true)
    end
    e.frame:Show()
    return true
end

function Edges.Animations(fx,out)
    local s,e=fx.style,fx.living
    local school=schools[s.painted]
    local power,pace=s.strength,s.pace
    local x=(s.reverse and -1 or 1)*power*s.unit
    local y=power*s.unit
    local function Track(key,spec)
        return R.Experience.Motion.NativeTrack(fx.groups,"micro_"..key,e.art[key],spec)
    end
    local function Ambient(key,spec)
        out.shown[#out.shown+1]=Track(key,spec)
    end
    if s.light and s.accent>0 and s.treatment~="ethereal" and s.edgePreset~="restrained" then
        local function Breathe(key,alpha,depth,rate)
            out.shown[#out.shown+1]=R.Experience.Motion.NativeTrack(fx.groups,key,fx[key],{
                loop="BOUNCE",duration=s.recipe.beat*pace*rate,
                from=s.accent*(alpha-depth*power),to=s.accent*(alpha+depth*power)})
        end
        Breathe("rim",.32,.035,1)
        if s.treatment=="living" then Breathe("bloom",.25,.08,1.14) end
    end
    local function Mote(name,second)
        if not name then return end
        local life,period=school.life,school.period
        local dx,dy,grow=school.pose(1,0)
        local mx,my,_,peak=school.pose(.5,1)
        local _,_,seed=school.pose(0,0)
        if s.treatment~="living" then
            local m=s.recipe.mote
            life,period=m.life,m.life+m.delay
            dx,dy,peak,seed,grow=m.x/18,m.y/18,.74,.78,1
        else
            if math.abs(mx)>math.abs(dx) then dx=mx end
            if math.abs(my)>math.abs(dy) then dy=my end
        end
        local sign=s.reverse and -1 or 1
        local travel=s.height*power
        local spec={duration=life*pace,delay=(period-life)*pace*(second and 1.32 or .94+.12*e.phase),
            from=0,peak=s.gain*power*peak*(second and .56 or 1),to=0,rise=.43}
        if s.painted~="blood" or s.treatment~="living" then
            spec.dx,spec.dy=sign*dx*travel,dy*travel
            spec.seed,spec.grow=seed,grow
        end
        Ambient(name,spec)
    end
    Mote(s.a,false)
    Mote(s.b,true)
    local gain=s.gain*s.flash*(.35+.65*power)
    local flash=gain*s.eventGain
    -- Cosmetic speed never changes the duration of a lifecycle cue.
    local function Cue(key,life,alpha,dx,dy,grow)
        return Track(key,{loop="NONE",duration=life,dx=dx*x,dy=dy*y,
            seed=.83,grow=grow,from=0,peak=alpha,to=0,rise=.30,smoothing="OUT"})
    end
    if s.assign then out.assigned[1]=Cue("apply",.25,flash*.85,13,0,1) end
    if s.stack then out.stack={Cue("stack",.21,flash,2,2,1.12)} end
    if s.refresh then out.leave={Cue("renew",.31,flash*.76,-9,0,1.14)} end
    if s.window then
        out.active={Track("warm",{loop="BOUNCE",duration=2.2,from=flash*.22,to=flash*.31})}
    end
    if s.shed then
        local a=s.recipe.release
        out.active=out.active or {}
        out.active[#out.active+1]=Cue("shed",.35,gain*s.dissolve*.52,a.x*.45,a.y*.5,a.grow)
    end
    if s.expire then
        local a=s.recipe.release
        out.expire={Cue("release",.36,gain*s.dissolve,a.x*.58,a.y*.55,a.grow)}
        if s.dust then out.expire[2]=Cue("dust",.32,gain*s.dissolve*.54,5,3,1.13) end
    end
    return out
end

local function Smooth(x)
    x=min(1,max(0,x))
    return x*x*(3-2*x)
end

local function ShortFalloff(fx,width,reverse)
    local span=max(1,min(5.8,width/16))
    if fx.span~=span then
        fx.span=span
        fx.mask:SetTexCoord(reverse and 0 or 1-span,reverse and span or 1,0,1)
    end
end

-- Only the inspection clip has a sub-pixel guard.
function Edges.InspectWidth(fx,width)
    if width<=0 then return 0 end
    if width<6 then width=3+width*width/12 end
    ShortFalloff(fx,width,fx.style.reverse)
    return width
end

-- A stationary, short slice of a bright vein keeps the last sliver
-- legible. Two opposing gradients intersect only near the drained end.
-- Their overlap replaces the inspection clock's low-fill crossfade.
local function Reserve(fx,q,s,school)
    local h,w=q.geometry.height,q.geometry.barWidth
    local reach=min(h*2.1,w*(1-school.sample))
    if not fx.reserveEnd then
        fx.reserveEnd=fx.clip:CreateMaskTexture()
        fx.reserveFront=fx.clip:CreateMaskTexture()
        fx.reserve:AddMaskTexture(fx.reserveEnd)
        fx.reserve:AddMaskTexture(fx.reserveFront)
    end
    local side=s.reverse and "LEFT" or "RIGHT"
    local start=s.reverse and "RIGHT" or "LEFT"
    local function Window(mask,anchor,point,reversed)
        mask:ClearAllPoints()
        mask:SetSize(reach,h)
        mask:SetPoint(point,anchor,point)
        mask:SetTexture(ink..(reversed and "mask_edge_rev.tga" or "mask_edge.tga"),"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
        mask:SetTexCoord(reversed and 0 or .8,reversed and .2 or 1,0,1)
    end
    Window(fx.reserveEnd,q.bar,start,s.reverse)
    Window(fx.reserveFront,fx.boundary,side,not s.reverse)
    fx.reserve:SetVertexColor(q.paint.r,q.paint.g,q.paint.b)
    fx.reserve:SetAlpha(q.paint.fillAlpha*.94)
end

-- The live bar, Settings Center and Studio use identical artwork, rim
-- proportions and clipping anchors. Only Studio samples the pose by hand.
function Edges.Boundary(fx,q,s,accent)
    local h,w=q.geometry.height,q.geometry.barWidth
    local living=s.treatment=="living"
    local soft=s.treatment=="ethereal"
    fx.mask:ClearAllPoints()
    if living then
        fx.mask:SetAllPoints(fx.clip)
        fx.mask:SetTexture(ink..(s.reverse and "mask_edge_rev.tga" or "mask_edge.tga"),"CLAMP","CLAMPTOBLACKADDITIVE")
        fx.span=nil
        ShortFalloff(fx,w,s.reverse)
        if fx.mask.SetSnapToPixelGrid then fx.mask:SetSnapToPixelGrid(false); fx.mask:SetTexelSnappingBias(0) end
    else
        FeatherMask(fx,q,s,max(w/30,h*(soft and 1.9 or .42)))
    end
    local body=q.bar:GetStatusBarTexture()
    if fx.maskedBody~=body then
        Edges.Detach(fx)
        body:AddMaskTexture(fx.mask)
        fx.maskedBody=body
    end
    if fx.backing and not fx.backingMasked then
        fx.backing:AddMaskTexture(fx.mask)
        fx.backingMasked=true
    end
    if fx.rim then fx.rim:Hide() end
    if fx.reserve then fx.reserve:Hide(); fx.bloom:Hide() end
    local function Art(key,role,depth,w,t,enabled,light,outside)
        local tex=fx[key]
        if not tex then
            local owner=outside and q.bar or fx.clip
            tex=owner:CreateTexture(nil,"ARTWORK",nil,depth)
            tex:SetBlendMode("ADD")
            if not outside then tex:AddMaskTexture(fx.mask) end
            if not s.comparison and light then tex:AddMaskTexture(fx.living.mask) end
            fx[key]=tex
        end
        accent(tex,role,0,enabled,light)
        tex:SetSize(w,t)
        return tex
    end
    local side,sign=s.reverse and "LEFT" or "RIGHT",s.reverse and -1 or 1
    if not soft then
        local light=Art("rim","light",2,h*.86*(s.size or 1),h*1.65,s.edge,s.recipe.light)
        light:SetPoint("CENTER",fx.clip,side,-sign*h*.25,0)
        if not s.comparison then light:SetAlpha(s.accent*.32) end
    end
    if living then
        -- First texels in the authored body intentionally fade to transparent.
        -- Crossfade a brighter section of that painting underneath at low fill.
        -- Both samples keep their original scale and fixed material coordinates.
        local w=q.geometry.barWidth
        local school=schools[s.painted]
        local u=school.sample
        local reserve=Art("reserve","body",-1,w*(1-u),h,true)
        reserve:SetBlendMode("BLEND")
        local start=s.reverse and "RIGHT" or "LEFT"
        reserve:SetPoint(start,q.bar,start)
        reserve:SetTexCoord(s.reverse and 1 or u,s.reverse and u or 1,0,1)
        local halo=Art("bloom","light",2,h*1.32*(s.size or 1),h*1.55,s.light,s.recipe.light)
        halo:SetPoint("CENTER",fx.clip,side,-sign*h*.30,0)
        if not s.comparison then
            halo:SetAlpha(.25*s.accent)
            Reserve(fx,q,s,school)
            return
        end
        local blood=s.painted=="blood"
        local size=school.size*h
        local grain=Art("grain",school.art,3,blood and w or size,blood and h or size,
            blood and s.wisps and not s.still or s.particle,nil,not school.inside)
        if blood then grain:SetAllPoints(q.bar) end
        fx.resting=nil
    elseif s.comparison then
        Art("spark","particle",2,h*.47,h*.47,s.particle)
    end
    if s.comparison then Art("wash","light",1,h*4,h*1.55,s.previewEvents,s.recipe.light) end
end

local function SchoolDetail(fx,q,time,age,refresh,drain,width,gain)
    local s,h,w=fx.style,q.geometry.height,q.geometry.barWidth
    local school=schools[s.painted]
    local elapsed=(time+s.recipe.mote.seed)%school.period
    local grain=fx.grain
    local beforeEvent=elapsed*s.pace>age
    if s.still or elapsed>=school.life or (beforeEvent and not refresh) or gain<=0 then
        -- Reset invisible sprites too. Replaying or seeking the same pose
        -- must not inherit the preceding cycle's scale or release point.
        if not fx.resting then
            grain:SetAlpha(0)
            if s.painted~="blood" then
                grain:SetPoint("CENTER",q.bar,"CENTER",0,0)
                grain:SetSize(h*school.size,h*school.size*(s.painted=="shadow" and .5 or 1))
            end
            fx.resting=true
        end
        return
    end
    fx.resting=false
    local t=elapsed/school.life
    local x,y,scale,alpha=school.pose(t,sin(pi*t))
    if s.painted~="blood" then
        -- Resolve the release point once in material space. Its position
        -- stays fixed as the edge passes it. Fade gently at the row limits.
        -- A refresh restores a fraction of the bar. A mote born before
        -- that instant keeps its original position through the refill.
        local birth=width+w*(drain*elapsed*s.pace-(beforeEvent and refresh or 0))
        local inset=school.inside and .88 or .37
        local px=birth+h*(x-inset)
        local py=h*(y+(s.painted=="fire" and -.18 or 0))
        local size=h*scale*school.size
        local half=size*.5
        if not school.inside then
            alpha=alpha*Smooth(min(px,w-px)/half)
            px=max(half,min(w-half,px))
        end
        grain:SetSize(size,s.painted=="shadow" and half or size)
        grain:SetPoint("CENTER",q.bar,s.reverse and "RIGHT" or "LEFT",s.reverse and -px or px,py)
    end
    grain:SetAlpha(alpha*gain*s.strength)
end

-- seconds is an independent animation time. Neither the UVs nor the
-- locations of interior highlights depend on the countdown or a refresh.
function Edges.Inspect(fx,q,seconds,age,refresh,drain)
    local s,g=fx.style,q.geometry
    local r,h,w=s.recipe,g.height,g.barWidth
    local width=w*fx.fraction
    local sign,start=s.reverse and -1 or 1,s.reverse and "RIGHT" or "LEFT"
    local time=s.still and 0 or seconds/s.pace
    local wave=math.sin(time*math.pi/r.beat)
    local strength=s.still and 0 or s.strength
    local fade=Smooth(width/(h*1.4))
    local gain=s.gain*fade
    fx.detail:SetPoint("CENTER",q.bar,"CENTER",sign*r.drift[1]*wave*strength,
        r.drift[2]*math.cos(time*2.1/r.beat)*strength)
    fx.detail:SetAlpha(gain*(.23+.09*strength*wave))
    if fx.rim then fx.rim:SetAlpha(gain*(.32+.035*strength*wave)) end
    if fx.grain then
        local reach=min(h*2.1,w*(1-schools[s.painted].sample))
        fx.reserve:SetAlpha(q.paint.fillAlpha*.94*Smooth((reach-width)/(.74*reach)))
        fx.bloom:SetAlpha(gain*(.25+.08*strength*wave))
        SchoolDetail(fx,q,time,age,refresh,drain,width,gain)
    end
    if s.previewEvents then
        local p=min(1,age/(refresh and .52 or .36))
        local a=math.sin(math.pi*p)
        fx.wash:SetAlpha(gain*s.flash*a*a*(refresh and .32 or .42))
        if p<1 then
            local u=refresh and .9-.65*p or .12+.78*p
            fx.wash:SetPoint("CENTER",q.bar,start,sign*w*u,0)
        end
    end
    if not fx.spark or not s.particle then return end
    local m=r.mote
    local cycle=time/(m.life+m.delay)
    local p=min(1,(cycle%1)*(m.life+m.delay)/m.life)
    local envelope=math.sin(math.pi*p)
    -- Spawn in material space. The fill can overtake and clip a mote.
    local x=w*(.16+.66*((math.floor(cycle)*.618+m.seed)%1))
    fx.spark:SetPoint("CENTER",q.bar,start,sign*(x+m.x*(p-.5)*strength),
        m.y*(p-.5)*strength+m.arc*envelope)
    fx.spark:SetAlpha(gain*strength*.74*envelope*envelope)
end
