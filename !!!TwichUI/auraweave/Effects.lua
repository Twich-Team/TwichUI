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
    return style.motion~="static" and not reduced and not style.reducedMotion and (style.motionIntensity or 50)>0
        and (style.opacity or 100)>0 and (style.fillOpacity or 100)>0
end

-- Every layer lives on one frame above the fill, cut to the filled part by two masks rather than by a clipping
-- frame: a soft one anchored to the fill's moving edge, so the bar dissolves there, and one that keeps the drifting
-- art from leaving the left and right ends of the bar.
local SPARKS={ -- x, y: drift in bar heights; size in bar heights; start height; seconds
    { .9, .45, .34, .10, 1.1 }, { 1.5, .10, .22,-.22, 1.5 }, { .6, .80, .24, .22, 1.3 }, { 1.9,-.20, .18,-.34, 1.8 },
    {-.5, .70, .22,-.05, 1.0 }, { 1.2,-.45, .20,-.38, 1.4 }, { .4, .55, .18, .34, .9 }, { 2.3, .35, .16,-.10, 2.1 },
}
local function Wrap(mask,file)
    mask:SetTexture(ROOT..file,"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
end
local function Layer(owner,sub,file,masks,blend)
    local tex=owner:CreateTexture(nil,"ARTWORK",nil,sub)
    if file then tex:SetTexture(ROOT..file) end
    tex:SetBlendMode(blend or "ADD")
    for _,mask in ipairs(masks or {}) do tex:AddMaskTexture(mask) end
    return tex
end
local function Child(bar,offset)
    local frame=CreateFrame("Frame",nil,bar)
    frame:SetAllPoints(bar)
    frame:SetFrameLevel(bar:GetFrameLevel()+offset)
    frame:EnableMouse(false)
    return frame
end
local function Build(regions)
    local bar=regions.bar
    local fill=bar:GetStatusBarTexture()
    local fx={sparks={},fill=fill}
    local frame=Child(bar,1)
    fx.frame=frame
    fx.edgeMask=frame:CreateMaskTexture()
    fx.boundMask=frame:CreateMaskTexture()
    Wrap(fx.boundMask,[[ink\mask_bar.tga]])
    local both={fx.edgeMask,fx.boundMask}
    -- The drifting detail is also thinned away from the moving edge and behind the time text.
    fx.calmMask,fx.leadMask=frame:CreateMaskTexture(),frame:CreateMaskTexture()
    local detail={fx.edgeMask,fx.calmMask,fx.leadMask}
    fx.backing=Layer(frame,-7,[[ink\backing.tga]],both,"BLEND")
    fx.body=Layer(frame,-6,nil,both,"BLEND")
    fx.under=Layer(frame,-4,[[ink\glow.tga]],both)
    fx.filaments=Layer(frame,-3,nil,detail)
    fx.counter=Layer(frame,-2,nil,detail)
    fx.motes=Layer(frame,0,nil,detail)
    fx.deep=Layer(frame,-1,nil,detail)
    fx.flash=Layer(frame,2,[[fill\ink_base.tga]],both)
    fx.flash:SetAlpha(0)
    -- At the moving edge. These are not masked: they spill past the bar and shed sparks into the empty track.
    fx.shimmer=Layer(frame,3,[[fx\edge_shimmer.tga]])
    fx.halo=Layer(frame,4,[[ink\glow.tga]])
    fx.tip=Layer(frame,5,[[ink\tip.tga]])
    for i=1,#SPARKS do
        fx.sparks[i]=Layer(frame,6,[[ink\spark.tga]])
        fx.sparks[i]:SetAlpha(0)
    end
    -- Shown by the game only near the end; the frame is what it shows and hides.
    fx.warm=Child(bar,2)
    fx.warm.glow=Layer(fx.warm,3,[[fill\ink_base.tga]])
    fx.warm.glow:SetPoint("TOPLEFT",fill,"TOPLEFT",0,0)
    fx.warm.glow:SetPoint("BOTTOMRIGHT",fill,"BOTTOMRIGHT",0,0)
    fx.warm.glow:SetAlpha(0)
    -- The finishing flare. The game never says when a live effect ends, and takes the bar away as it does. So the
    -- flare rides the moving edge and a soft mask at the draining end lets it show only as the edge arrives there:
    -- it blooms in the bar's last moments. A dispel or a new target never drains the bar, so never flashes it.
    local finish=Child(bar,2)
    fx.finish=finish
    fx.finishMask=finish:CreateMaskTexture()
    Wrap(fx.finishMask,[[ink\glow.tga]])
    fx.burst=Layer(finish,5,[[ink\glow.tga]],{fx.finishMask})
    fx.streak=Layer(finish,6,[[fx\edge_shimmer.tga]],{fx.finishMask})
    fx.core=Layer(finish,7,[[ink\tip.tga]],{fx.finishMask})
    return fx
end

-- Art keeps its own shape at any bar width: it is repeated along the bar, never stretched. A drifting layer is
-- one tile longer than the bar, starts a tile off the end it drifts from, and travels exactly one tile.
local TILE=8 -- width of the source art in bar heights
-- Layers drawn at different sizes repeat at different distances, so a wide bar never shows one pattern stamped
-- along it. An enlarged layer keeps its shape: the bar shows the middle of its height.
local SPREAD={counter=1.25,motes=1.375}
local function Repeat(tex,file,width,height,flipX,flipY,spread)
    tex:SetTexture(ROOT..file,"REPEAT","CLAMPTOBLACKADDITIVE")
    spread=spread or 1
    local u=width/(height*TILE*spread)
    local v=(1-1/spread)/2
    tex:SetTexCoord(flipX and u or 0,flipX and 0 or u,flipY and 1-v or v,flipY and v or 1-v)
end
local function Scroll(tex,bar,file,w,h,fromRight,flipX,flipY,spread)
    local tile=h*TILE*(spread or 1)
    tex:ClearAllPoints()
    tex:SetSize(w+tile,h)
    tex:SetPoint("TOPLEFT",bar,"TOPLEFT",fromRight and 0 or -tile,0)
    Repeat(tex,file,w+tile,h,flipX,flipY,spread)
end
-- Creates the layers once and styles them. Called before native access restrictions, and by the preview.
-- The pilot strips are finite. An exact mask follows the native fill's anchors; neither
-- Lua nor Living Forge samples those bounds. This path stays on native AnimationGroups.
local function BuildPilot(regions)
    local bar = regions.bar
    local template = not Preview(regions) and "DisableUntrustedLayoutScriptsTemplate" or nil
    local frame = CreateFrame("Frame",nil,bar,template)
    frame:SetFrameLevel(bar:GetFrameLevel()+1)
    frame:EnableMouse(false)
    frame:SetClipsChildren(true)
    local mask = frame:CreateMaskTexture()
    Wrap(mask,[[ink\mask_bar.tga]])
    local pilot = { frame = frame, mask = mask }
    for i, role in ipairs({"body", "flow", "endpoint", "particle", "flash"}) do
        pilot[role] = Layer(frame, i, nil, {mask})
    end
    pilot.warm = Child(bar,2)
    pilot.warm.glow = Layer(pilot.warm,1,nil,{mask})
    pilot.warm:Hide()
    pilot.edgeSprites = {pilot.endpoint,pilot.flash,pilot.warm.glow}
    return pilot
end

local function ApplyPilot(regions, s, material)
    if not regions.pilot then regions.pilot = BuildPilot(regions) end
    local fx, bar = regions.pilot, regions.bar
    local fill = bar:GetStatusBarTexture()
    local g = regions.geometry
    local h, w = g.height, g.barWidth
    local L = R.LivingInterface
    local policy, moving = L.Policy("auraweave", s)
    local strength = (s.motionIntensity or 50)/100
    local still = not moving or not E.Enabled(s,false)
    local r, gr, b, a = Color(s.pilotTint, "FFFFFFFF")
    local gain = a*(s.fillOpacity or 100)/100*(s.brightness or 100)/100
    local reverse = s.fillDirection == "reverse"
    local edge = reverse and "LEFT" or "RIGHT"
    local sign = reverse and 1 or -1
    local roleRoot = "auraweave/" .. material.art .. "/"
    fx.frame:ClearAllPoints()
    fx.frame:SetAllPoints(fill)
    fx.mask:ClearAllPoints()
    fx.mask:SetAllPoints(fill)
    local function Paint(tex, role, width, height, target, point, x, y, alpha, shown)
        local loaded = tex:SetTexture(L.Path(roleRoot .. role, s.pilotTint ~= nil))
        if loaded == false and not tex.missingPilotArt then
            tex.missingPilotArt = true
            if R.Fault then R.Fault("Auraweave artwork", "Could not load " .. roleRoot .. role) end
        end
        tex:SetTexCoord(reverse and 1 or 0, reverse and 0 or 1, 0, 1)
        tex:SetVertexColor(r,gr,b)
        tex:ClearAllPoints()
        tex:SetSize(width,height)
        tex:SetPoint("CENTER",target,point,x,y)
        tex:SetAlpha(alpha)
        tex:SetShown(shown and loaded ~= false)
    end
    local edgeWidth = math.min(10, h*.55)
    local dim = math.min(1.15, policy.illumination)
    local bodyAlpha, flowAlpha = gain*.64*dim, gain*(.24+.14*strength)*dim
    local edgeAlpha = gain*(h<=14 and .45 or .64)*dim
    local particle = not still and s.motes~=false and policy.particles>0 and h>=18 and (Preview(regions) or regions.pilotMote)
    Paint(fx.body,"body",w,h,bar,"CENTER",0,0,bodyAlpha,true)
    fx.body:ClearAllPoints()
    fx.body:SetAllPoints(fill)
    Paint(fx.flow,"flow",w,h,bar,"CENTER",0,0,flowAlpha,s.wisps~=false)
    -- Keep the two brightest layers physically inside the fill even when mask
    -- sampling is unavailable. Trimming the top/bottom leaves room for a lift.
    fx.flow:ClearAllPoints()
    fx.flow:SetPoint("TOPLEFT",fill,"TOPLEFT",0,-2)
    fx.flow:SetPoint("BOTTOMRIGHT",fill,"BOTTOMRIGHT",0,2)
    Paint(fx.endpoint,"endpoint",edgeWidth,h,fill,edge,sign*edgeWidth*.5,0,edgeAlpha,s.edgeGlow~=false)
    Paint(fx.particle,"particle",4,4,fill,edge,sign*8,-h*.15,0,particle)
    Paint(fx.flash,"endpoint",edgeWidth,h,fill,edge,sign*edgeWidth*.5,0,0,s.edgeGlow~=false)
    Paint(fx.warm.glow,"endpoint",edgeWidth,h,fill,edge,sign*edgeWidth*.5,0,edgeAlpha*.45,
        not still and s.endFlash~=false and s.edgeGlow~=false)
    if not moving or s.endFlash==false then fx.warm:Hide() end
    fx.previewWidth = nil
    fx.style = { material=material, still=still, strength=strength, gain=gain, body=bodyAlpha, flow=flowAlpha,
        edge=edgeAlpha, pace=policy.time*(s.motion=="subtle" and 1.35 or 1),
        wisps=s.wisps~=false, particle=particle, assign=s.assignmentFlash~=false and s.edgeGlow~=false }
    fx.frame:SetShown(true)
    return fx
end

-- The painted body is the real StatusBar texture. Keep optional native
-- decoration independent of the duration bar and below the text.
local function ApplyPainted(regions, style)
    local bar, geometry = regions.bar, regions.geometry
    local fx = regions.painted
    if not fx then
        local template = not Preview(regions) and "DisableUntrustedLayoutScriptsTemplate" or nil
        local clip = CreateFrame("Frame", nil, bar, template)
        clip:Hide()
        clip:SetFrameLevel(bar:GetFrameLevel()+1)
        clip:EnableMouse(false)
        clip:SetClipsChildren(true)
        local mask = clip:CreateMaskTexture()
        Wrap(mask, [[ink\mask_bar.tga]])
        mask:SetAllPoints(clip)
        fx = { clip=clip, mask=mask, groups={}, detail=Layer(clip,1,nil,{mask}) }
        regions.painted = fx
    end
    local fill = assert(bar:GetStatusBarTexture(), "Painted fill unavailable")
    local reverse = regions.paint.reverse
    local root = "auraweave/" .. style.painted .. "/"
    local r,g,b,a = Color(style.paintTint, "FFFFFFFF")
    local policy, moving = R.LivingInterface.Policy("auraweave",style)
    local alpha = a*(style.effectOpacity or 100)/100*(style.brightness or 100)/100*math.min(1,policy.illumination)
    local function Accent(tex, role, strength, enabled, light)
        tex:ClearAllPoints()
        local path = role=="mote" and R.LivingInterface.Path("shared/mote")
            or light and R.LivingInterface.Path("shared/glow",true)
            or R.LivingInterface.PaintedPath(root .. role, style.paintTint)
        local loaded = tex:SetTexture(path)
        if light then
            local lr,lg,lb = Color(style.paintTint,light)
            tex:SetVertexColor(lr,lg,lb)
        else tex:SetVertexColor(r,g,b) end
        if tex.SetSnapToPixelGrid then tex:SetSnapToPixelGrid(false); tex:SetTexelSnappingBias(0) end
        tex:SetAlpha(strength * alpha)
        tex:SetTexCoord(reverse and 1 or 0, reverse and 0 or 1, 0, 1)
        tex:SetShown(enabled and loaded ~= false)
        if loaded == false and R.Fault then R.Fault("Auraweave artwork", "Missing " .. root .. role) end
    end
    local visible = style.previewLayers or {}
    Accent(fx.detail,"detail",.26,style.wisps ~= false and visible.detailArt~=false)
    fx.clip:ClearAllPoints()
    if Preview(regions) then
        local start = reverse and "RIGHT" or "LEFT"
        fx.clip:SetPoint(start,bar,start)
        fx.clip:SetSize(geometry.barWidth,geometry.height)
    else
        fx.clip:SetAllPoints(fill)
    end
    -- Overscan the moving detail; the fill clips a single full-size painting.
    fx.detail:SetPoint("CENTER",bar,"CENTER")
    fx.detail:SetSize(geometry.barWidth+24,geometry.height+4)
    -- All painted treatments share a stationary canvas. Only the native
    -- fill (or the unrestricted sample clip) determines the visible slice.
    local occupied = Preview(regions) and fx.clip or fill
    fx.boundary = occupied
    -- Optional existing user backing lives below either body, never on
    -- the empty track. The default is transparent and allocates no texture.
    local backing = (style.fillBackOpacity or 0)/100
    if backing>0 then
        if not fx.backing then
            fx.backing=Layer(bar,1,[[ink\backing.tga]],nil,"BLEND")
            fx.backing:SetDrawLayer("BACKGROUND",1)
            fx.backing:SetAllPoints(occupied)
        end
        local br,bg,bb,ba=Color(style.fillBackColor,"FF000000")
        fx.backing:SetVertexColor(br,bg,bb,ba*backing*.8)
        fx.backing:Show()
    elseif fx.backing then fx.backing:Hide() end
    R.AuraweavePainted.Style(fx,regions,style,root,Accent,alpha,policy,moving)
    fx.clip:Show()
    return fx
end

local function PreviewPainted(regions, fraction)
    local fx = regions.painted
    if not fx or regions.paintFailed then return end
    local width = regions.geometry.barWidth * fraction
    R.AuraweavePainted.Crop(fx,fraction)
    if fx.style.treatment=="living" then width=R.AuraweaveEdges.InspectWidth(fx,width) end
    fx.clip:SetWidth(math.max(.01,width))
    fx.clip:SetShown(width > 0)
    if fx.living then fx.living.frame:SetShown(width > 0) end
end

-- Simulator and preview clocks supply their own plain fraction. Use it to
-- size the sample canvas on clients where StatusBar artwork anchors stay full size.
function E.PreviewFill(regions, fraction)
    if not Preview(regions) then return end
    if regions.usesPainted then return PreviewPainted(regions, fraction) end
    if not regions.usesPilot then return end
    local fx, g, bar = regions.pilot, regions.geometry, regions.bar
    if not fx or not fx.style then return end
    local width = math.floor(g.barWidth*fraction*2+.5)/2
    if width == fx.previewWidth then return end
    fx.previewWidth = width
    local reverse = regions.paint.reverse
    local x = reverse and g.barWidth - width or 0
    fx.frame:SetShown(width > .01)
    fx.frame:ClearAllPoints()
    fx.frame:SetPoint("TOPLEFT",bar,"TOPLEFT",x,0)
    fx.frame:SetSize(math.max(.01,width),g.height)
    fx.mask:ClearAllPoints()
    fx.mask:SetAllPoints(fx.frame)
    fx.body:ClearAllPoints()
    fx.body:SetAllPoints(fx.frame)
    fx.flow:ClearAllPoints()
    fx.flow:SetPoint("TOPLEFT",fx.frame,"TOPLEFT",0,-2)
    fx.flow:SetPoint("BOTTOMRIGHT",fx.frame,"BOTTOMRIGHT",0,2)
    local edge, sign = reverse and "LEFT" or "RIGHT", reverse and 1 or -1
    local size = math.max(.01,math.min(10,g.height*.55,width))
    for _, tex in ipairs(fx.edgeSprites) do
        tex:ClearAllPoints()
        tex:SetSize(size,g.height)
        tex:SetPoint("CENTER",fx.frame,edge,sign*size*.5,0)
    end
    fx.particle:ClearAllPoints()
    fx.particle:SetPoint("CENTER",fx.frame,edge,sign*math.min(8,width*.5),-g.height*.15)
    if width <= .01 then fx.warm:Hide() end
end

function E.Apply(regions,width,style,polarity)
    local s=style or {}
    if s.painted then
        if not regions.usesPainted then
            E.Stop(regions)
            if regions.fx then
                regions.fx.frame:Hide()
                regions.fx.warm:Hide()
                regions.fx.finish:Hide()
            end
            if regions.pilot then regions.pilot.frame:Hide(); regions.pilot.warm:Hide() end
            regions.usesPilot, regions.usesPainted = false, true
        end
        local ok, fx = pcall(ApplyPainted, regions, s)
        if not ok then E.Stop(regions) end
        regions.paintFailed = not ok
        if ok then return fx end
        if regions.painted then
            R.AuraweaveEdges.Detach(regions.painted)
            regions.painted.clip:Hide()
            if regions.painted.living then regions.painted.living.frame:Hide() end
            if regions.painted.backing then regions.painted.backing:Hide() end
        end
        local paint = regions.paint
        regions.bar:SetStatusBarColor(paint.r,paint.g,paint.b,paint.fillAlpha)
        regions.track:ClearAllPoints()
        regions.track:SetAllPoints(regions.bar)
        if R.Fault then pcall(R.Fault,"Auraweave painted accents",fx) end
        return nil
    end
    if regions.usesPainted then
        E.Stop(regions)
        if regions.painted then
            R.AuraweaveEdges.Detach(regions.painted)
            regions.painted.clip:Hide()
            if regions.painted.living then regions.painted.living.frame:Hide() end
            if regions.painted.backing then regions.painted.backing:Hide() end
        end
        regions.usesPainted = false
    end
    local material=R.LivingInterface and R.LivingInterface.AURAS[s.pilotMaterial]
    if material then
        if regions.fx then
            E.Stop(regions)
            regions.fx.frame:Hide(); regions.fx.warm:Hide(); regions.fx.finish:Hide()
        end
        regions.usesPilot = true
        local ok, fx = pcall(ApplyPilot, regions, s, material)
        if ok then return fx end
        if regions.pilot then regions.pilot.frame:Hide(); regions.pilot.warm:Hide() end
        if R.Fault then pcall(R.Fault,"Auraweave pilot layers",fx) end
        return nil
    end
    if regions.usesPilot then
        E.Stop(regions)
        if regions.pilot then regions.pilot.frame:Hide(); regions.pilot.warm:Hide() end
        regions.usesPilot = false
    end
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
    local strength=Clamp(s.motionIntensity or 50,0,100)/100
    -- Half strength is the everyday look. Above it the detail fills in; below it thins out.
    local full,calm=Clamp(strength*2-1,0,1),Clamp(strength*2,0,1)
    local gain=Clamp(s.fillOpacity or 100,0,100)/100*Clamp(s.brightness or 100,20,100)/100*a
    local reverse=s.fillDirection=="reverse"
    local minimal=s.fillTexture=="minimal" or s.preset=="minimal"
    local bar=regions.bar
    local still=not E.Enabled(s,false)
    -- Added light washes out to white over a bright scene. With little backing to hold it, the layers are laid
    -- over the world in their own color instead, and lifted less toward white.
    local kr,kg,kb,ka=Color(s.fillBackColor,"FF000000")
    local back=ka*Clamp(s.fillBackOpacity or 100,0,100)/100
    local open=back<.5
    local white=open and .35 or 1
    local function Tint(tex,amount) tex:SetVertexColor(Lift(r,gr,b,amount*white)) end
    for _,tex in ipairs({fx.under,fx.filaments,fx.counter,fx.motes,fx.deep,fx.shimmer,fx.halo,fx.tip,
        fx.burst,fx.streak,fx.core}) do
        tex:SetBlendMode(open and "BLEND" or "ADD")
    end
    for _,tex in ipairs(fx.sparks) do tex:SetBlendMode(open and "BLEND" or "ADD") end
    -- The built-in ink draws its own soft-edged body; a chosen texture keeps the plain fill.
    fx.frame:SetShown(true)
    local ink=not minimal and (s.fillTexture==nil or s.fillTexture=="auto" or s.fillTexture=="living"
        or THEMES[s.fillTexture]~=nil)
    if ink then bar:SetStatusBarColor(r,gr,b,0) end

    local soft=math.max(14,h*1.8)
    local near=reverse and "LEFT" or "RIGHT"
    local out=reverse and -1 or 1
    Wrap(fx.edgeMask,reverse and [[ink\mask_edge_rev.tga]] or [[ink\mask_edge.tga]])
    fx.edgeMask:ClearAllPoints()
    fx.edgeMask:SetSize(w+soft,h*3)
    fx.edgeMask:SetPoint(near,fx.fill,near,out*soft*.45,0)
    fx.boundMask:ClearAllPoints()
    fx.boundMask:SetPoint("TOPLEFT",bar,"TOPLEFT",0,h)
    fx.boundMask:SetPoint("BOTTOMRIGHT",bar,"BOTTOMRIGHT",0,-h)

    local thinned=full<.5
    Wrap(fx.calmMask,thinned and (reverse and [[ink\mask_calm_rev.tga]] or [[ink\mask_calm.tga]]) or [[ink\mask_bar.tga]])
    fx.calmMask:ClearAllPoints()
    fx.calmMask:SetPoint("TOPLEFT",bar,"TOPLEFT",0,h)
    fx.calmMask:SetPoint("BOTTOMRIGHT",bar,"BOTTOMRIGHT",0,-h)
    Wrap(fx.leadMask,thinned and (reverse and [[ink\mask_lead_rev.tga]] or [[ink\mask_lead.tga]]) or [[ink\mask_bar.tga]])
    fx.leadMask:ClearAllPoints()
    fx.leadMask:SetSize(w+soft,h*3)
    fx.leadMask:SetPoint(near,fx.fill,near,out*soft*.45,0)
    fx.body:ClearAllPoints(); fx.body:SetAllPoints(bar)
    fx.body:SetVertexColor(r,gr,b); fx.body:SetAlpha(gain*.80); fx.body:SetShown(ink)
    if open then fx.body:SetAlpha(gain*.95) end
    fx.backing:ClearAllPoints(); fx.backing:SetAllPoints(bar)
    -- as covering as the single layer it replaces: today's look at 100
    fx.backing:SetVertexColor(kr,kg,kb); fx.backing:SetAlpha(gain*.80*back); fx.backing:SetShown(ink and back>0)
    fx.under:ClearAllPoints()
    fx.under:SetSize(w*(1.1+.2*full),h*(.7+.4*full))
    fx.under:SetPoint("CENTER",bar,"BOTTOM",0,h*.06)
    fx.under:SetVertexColor(r,gr,b); fx.under:SetAlpha(gain*(.60+.15*full))
    fx.under:SetShown(s.edgeGlow~=false and not minimal)

    local second=theme=="arcane" and "shadow" or "arcane"
    Scroll(fx.filaments,bar,[[ink\wisps_]]..theme..".tga",w,h,reverse)
    Scroll(fx.counter,bar,[[ink\wisps_]]..second..".tga",w,h,not reverse,false,true,SPREAD.counter) -- upside down, so the two never line up
    Scroll(fx.motes,bar,[[ink\motes.tga]],w,h,reverse,false,false,SPREAD.motes)
    Scroll(fx.deep,bar,[[ink\motes.tga]],w,h,reverse,true,true)
    Tint(fx.filaments,.22); fx.filaments:SetAlpha(gain*(.55+.45*calm))
    Tint(fx.counter,.05); fx.counter:SetAlpha(gain*.45*full)
    Tint(fx.motes,.50); fx.motes:SetAlpha(gain*(.45+.45*calm))
    Tint(fx.deep,.25); fx.deep:SetAlpha(gain*.35*full)
    fx.filaments:SetShown(s.wisps~=false and not minimal); fx.counter:SetShown(s.wisps~=false and not minimal and full>0)
    fx.motes:SetShown(s.motes~=false and not minimal); fx.deep:SetShown(s.motes~=false and not minimal and full>0)
    Repeat(fx.body,[[ink\light.tga]],w,h)
    Repeat(fx.flash,[[fill\ink_base.tga]],w,h)
    Repeat(fx.warm.glow,[[fill\ink_base.tga]],w,h)
    local edge=s.edgeGlow~=false and not minimal
    fx.shimmer:ClearAllPoints()
    fx.shimmer:SetSize(h*TILE,h) -- the kit art is eight to one
    fx.shimmer:SetPoint("CENTER",fx.fill,"BOTTOM"..near,-out*h*.5,h*.06)
    Tint(fx.shimmer,.45); fx.shimmer:SetAlpha(gain); fx.shimmer:SetShown(edge)
    fx.halo:ClearAllPoints()
    fx.halo:SetSize(h*(1.8+.4*full),h*(1.8+.4*full))
    fx.halo:SetPoint("CENTER",fx.fill,near,-out*h*.15,-h*.12)
    fx.halo:SetVertexColor(r,gr,b); fx.halo:SetAlpha(gain*.55); fx.halo:SetShown(edge)
    fx.tip:ClearAllPoints()
    fx.tip:SetSize(h*1.25,h*1.25)
    fx.tip:SetPoint("CENTER",fx.fill,near,0,0)
    Tint(fx.tip,.50); fx.tip:SetAlpha(gain*.45); fx.tip:SetShown(edge)
    for i,spark in ipairs(fx.sparks) do
        local p=SPARKS[i]
        local size=math.max(3,h*p[3])
        spark:ClearAllPoints()
        spark:SetSize(size,size)
        spark:SetPoint("CENTER",fx.fill,near,-out*h*.1,h*p[4])
        Tint(spark,.55)
        spark:SetShown(s.motes~=false and not minimal and i<=math.floor(#SPARKS*strength+.5))
    end
    fx.finish:SetShown(s.endFlash~=false and not still)
    fx.finishMask:ClearAllPoints()
    fx.finishMask:SetSize(h*3.6,h*3.6)
    fx.finishMask:SetPoint("CENTER",bar,reverse and "RIGHT" or "LEFT",0,0)
    for tex,size in pairs({ [fx.burst]={h*3,h*3,.35}, [fx.streak]={h*TILE,h*1.6,.6}, [fx.core]={h*2.2,h*2.2,.85} }) do
        tex:ClearAllPoints()
        tex:SetSize(size[1],size[2])
        tex:SetPoint("CENTER",fx.fill,near,0,0)
        tex:SetVertexColor(Lift(r,gr,b,size[3])); tex:SetAlpha(gain)
    end
    fx.flash:ClearAllPoints(); fx.flash:SetAllPoints(bar)
    fx.flash:SetVertexColor(Lift(r,gr,b,.60))
    local wr,wg,wb=Color(s.lowTimeColor,"FFFFC078")
    fx.warm.glow:SetVertexColor(wr,wg*.72,wb*.45)
    fx.warm:SetShown(false)
    fx.style={width=w,height=h,full=full,motion=s.motion or "enhanced",strength=strength,reverse=reverse,minimal=minimal,
        still=still,assign=s.assignmentFlash~=false,gain=gain}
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
local function Drift(target,x,y,seconds,looping)
    local group=target:CreateAnimationGroup()
    local move=group:CreateAnimation("Translation")
    move:SetOffset(x,y); move:SetDuration(seconds)
    if looping=="BOUNCE" then move:SetSmoothing("IN_OUT") end
    group:SetLooping(looping or "REPEAT")
    return group
end
-- A spark leaves the edge, travels and fades, over and over.
local function Shed(target,x,y,alpha,seconds,delay)
    local group=target:CreateAnimationGroup()
    local move=group:CreateAnimation("Translation")
    move:SetOffset(x,y); move:SetDuration(seconds); move:SetStartDelay(delay); move:SetSmoothing("OUT")
    local fade=group:CreateAnimation("Alpha")
    fade:SetFromAlpha(alpha); fade:SetToAlpha(0); fade:SetDuration(seconds); fade:SetStartDelay(delay)
    fade:SetSmoothing("IN")
    group:SetLooping("REPEAT")
    return group
end
local function PilotAnimations(fx, out)
    local s = fx.style
    local material = s.material
    local groups = fx.groups
    if not groups then
        groups = {
            body = Alpha(fx.body, 0, 1, 1, true),
            flow = Drift(fx.flow, 0, 0, 1, "BOUNCE"),
            glint = Alpha(fx.flow, 0, 1, 1, true),
            particle = Alpha(fx.particle, 0, 1, 1, true),
            flash = Alpha(fx.flash, 1, 0, .23, false),
        }
        fx.groups = groups
    end
    local function SetAlpha(group, from, to, seconds)
        local animation = group:GetAnimations()
        animation:SetFromAlpha(from); animation:SetToAlpha(to); animation:SetDuration(seconds)
    end
    SetAlpha(groups.body,s.body*.77,s.body,material.body*s.pace)
    out.shown[1]=groups.body
    if s.wisps then
        if material.dy > 0 then
            local move = groups.flow:GetAnimations()
            move:SetOffset(0,material.dy)
            move:SetDuration(material.flow*s.pace)
            out.shown[#out.shown+1]=groups.flow
        end
        SetAlpha(groups.glint,s.flow*material.flowLow,s.flow,material.flow*s.pace)
        out.shown[#out.shown+1]=groups.glint
    end
    if s.particle then
        SetAlpha(groups.particle,0,s.gain*.63,material.mote*s.pace)
        out.shown[#out.shown+1]=groups.particle
    end
    if s.assign then
        SetAlpha(groups.flash,s.edge,0,.23*s.pace)
        out.assigned[1]=groups.flash
    end
    return out
end

function E.Layers(regions)
    if regions.usesPainted then return not regions.paintFailed and regions.painted or nil end
    if regions.usesPilot then return regions.pilot and regions.pilot.style and regions.pilot end
    return regions.fx
end

-- The animation groups for a styled bar: shown (loop while the effect is up), assigned (once, when it lands).
-- Static, reduced and zero strength make none.
function E.Animations(regions)
    local fx=E.Layers(regions)
    local out={shown={},assigned={}}
    if not fx or fx.style.still then return out end
    local s=fx.style
    if s.painted then return R.AuraweavePainted.Animations(fx,out) end
    if s.material then return PilotAnimations(fx,out) end
    local fast=s.motion=="enhanced"
    local pace=(fast and 1 or 1.6)*(1.4-.8*s.strength)
    local direction=s.reverse and -1 or 1
    local w,h,add=s.width,s.height,out.shown
    local function Keep(group) add[#add+1]=group end
    if not s.minimal then
        local tile=h*TILE
        Keep(Drift(fx.filaments,direction*tile,0,3.2*pace))
        Keep(Drift(fx.counter,-direction*tile*SPREAD.counter,0,5*pace*SPREAD.counter))
        Keep(Drift(fx.motes,direction*tile*SPREAD.motes,0,2.4*pace*SPREAD.motes))
        Keep(Drift(fx.deep,direction*tile,0,4.5*pace))
        Keep(Drift(fx.filaments,0,h*.14,1.7*pace,"BOUNCE"))
        Keep(Drift(fx.motes,0,h*.18,1.2*pace,"BOUNCE"))
        local a=s.gain
        Keep(Alpha(fx.tip,a*.55,a*.20,.45*pace,true))
        Keep(Alpha(fx.halo,a*.70,a*.30,.8*pace,true))
        Keep(Alpha(fx.shimmer,a,a*.55,1.1*pace,true))
        Keep(Alpha(fx.under,a*.95,a*.50,1.6*pace,true))
        for i,spark in ipairs(fx.sparks) do
            local p=SPARKS[i]
            Keep(Shed(spark,direction*p[1]*h,p[2]*h*(.55+.45*s.full),a*(.6+.4*s.strength),p[5]*pace,(i*.23)%1*.5))
        end
    end
    Keep(Alpha(fx.warm.glow,.05,s.gain*(.30+.40*s.strength),.55,true))
    -- a quick flicker, so the flare reads as a burst rather than a lamp
    Keep(Alpha(fx.burst,s.gain,s.gain*.55,.16,true))
    Keep(Alpha(fx.core,s.gain,s.gain*.70,.11,true))
    if s.assign then out.assigned[1]=Alpha(fx.flash,s.gain*(.55+.45*s.strength),0,.55,false) end
    return out
end

-- Preview only: plays what the game would play on a live bar.
function E.Play(regions)
    local fx=E.Layers(regions)
    if not Preview(regions) or not fx then return end
    local s=fx.style
    local key
    if s.painted then
        key=fx.key
    elseif s.material then
        key=table.concat({s.material.art,s.pace,s.body,s.flow,s.edge,s.gain,tostring(s.still),
            tostring(s.wisps),tostring(s.particle),tostring(s.assign)},":")
    else
        key=table.concat({s.width,s.motion,s.strength,tostring(s.reverse),tostring(s.still),tostring(s.assign),
            tostring(s.minimal),s.gain},":")
    end
    if not fx.played or fx.key~=key then
        E.Stop(regions)
        fx.key,fx.played=key,E.Animations(regions)
    end
    if s.painted and regions.parent:IsVisible() then R.AuraweavePainted.Start(fx) end
    for _,group in ipairs(fx.played.shown) do
        if not group:IsPlaying() and not (s.painted and group:IsPaused()) then group:Play() end
    end
    if s.painted and fx.ambientPaused then R.Experience.Motion.PauseGroups(fx.played.shown,true) end
end
function E.Flash(regions)
    local fx=E.Layers(regions)
    if not Preview(regions) or not fx or not fx.played then return end
    for _,group in ipairs(fx.played.assigned) do group:Stop(); group:Play() end
end
-- Preview only: the last part of an effect, which the game decides on live bars.
function E.Ending(regions,ending)
    local fx=E.Layers(regions)
    if not Preview(regions) or not fx then return end
    if fx.style.painted then
        R.AuraweavePainted.Window(fx,ending)
        return
    end
    fx.warm:SetShown(ending==true)
    if ending and fx.style.still and not fx.style.material then fx.warm.glow:SetAlpha(fx.style.gain*.3) end
end
function E.Stop(regions)
    -- Never touch anything on native frames, even when called accidentally.
    local fx=E.Layers(regions)
    if not Preview(regions) or not fx or not fx.played then return end
    if regions.usesPainted then
        R.AuraweavePainted.Stop(fx)
        fx.window=nil
    end
    for _,list in pairs(fx.played) do for _,group in ipairs(list) do group:Stop() end end
    if not fx.groups then fx.key,fx.played=nil,nil end
end
