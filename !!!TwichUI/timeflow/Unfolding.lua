-- Painted rail for gameplay, Canvas and Design Studio. No timeline,
-- duration, slot or saved value is ever derived from the reveal distance.
local R = TwichUI
local T, Current = {}, R.TimeflowCurrent
R.TimeflowUnfolding = T
local min, max, abs, floor = math.min, math.max, math.abs, math.floor
local function Smooth(v)
    v = min(1, max(0, v))
    return v*v*(3-2*v)
end

-- The kit's strips fade over roughly their outer sixth. Overlap those
-- shoulders at unequal pitches. Alternating inclinations and independent
-- phases prevent all three paintings from joining at the same point.
local streams = {
    { span=382, pitch=259, delay=.125, settle=.735, feather=37 },
    { span=443, pitch=298, delay=.204, settle=.830, feather=53 },
    { span=347, pitch=238, delay=.164, settle=.773, feather=44 },
}

local function Texture(p, depth)
    local tex = p.parent:CreateTexture(nil, "BACKGROUND", nil, depth)
    tex:SetBlendMode("ADD")
    if tex.SetSnapToPixelGrid then tex:SetSnapToPixelGrid(false); tex:SetTexelSnappingBias(0) end
    return tex
end

local function SetupLane(p, lane, art)
    local rail = lane.ribbon or { paths={}, sparks={} }
    lane.ribbon = rail
    lane.shade:Hide()
    for n, spec in ipairs(streams) do
        lane[n]:Hide()
        local path = rail.paths[n] or {}
        rail.paths[n] = path
        local row = Current.layers[n]
        -- At most two overlapping paintings can intersect the feather.
        -- Only those short slices need a mask, regardless of rail length.
        local mask = path.mask or p.parent:CreateMaskTexture()
        path.mask = mask
        local file = p.direction>0 and "mask_edge_rev.tga" or "mask_edge.tga"
        mask:SetTexture(R.PATH .. [[media\auraweave\ink\]] .. file,"CLAMP","CLAMP")
        mask:SetSize(spec.feather*4,math.max(180,p.spread*5))
        if mask.SetSnapToPixelGrid then mask:SetSnapToPixelGrid(false); mask:SetTexelSnappingBias(0) end
        path.tips = path.tips or {}
        for k=1,2 do
            local tip = path.tips[k]
            if not tip then
                tip = Texture(p,n)
                tip:AddMaskTexture(mask)
                path.tips[k] = tip
            end
            art(tip,"timeflow/chronomancy/"..row.role,p.color,1,false,not row.legacy)
            tip:Hide()
        end
        local count = math.ceil((p.width+16)/spec.pitch)
        for j=1,max(count,#path) do
            local tile = path[j]
            if j <= count then
                if not tile then
                    tile = { body=Texture(p,n) }
                    path[j] = tile
                end
                art(tile.body,"timeflow/chronomancy/"..row.role,p.color,1,false,not row.legacy)
                tile.body:Hide()
                tile.start = (j-1)*spec.pitch
                tile.sign = (j%4==2 or j%4==3) and -1 or 1
                tile.flip = j%3==0
            else
                tile.body:Hide()
            end
        end
        path.count = count
    end
    rail.head = rail.head or Texture(p,5)
    art(rail.head,"timeflow/chronomancy/packet_soft",p.color,1,false,true)
    rail.head:Hide()
    rail.head:SetSize(48,14)
    rail.head:SetTexCoord(p.direction<0 and 1 or 0,p.direction<0 and 0 or 1,0,1)
    -- Reuse the two budgeted dust textures for the settling sparks.
    rail.count = lane.enabled[9] and 2 or lane.enabled[8] and 1 or 0
    for k=1,rail.count do rail.sparks[k]=lane[7+k] end
end

function T.Configure(view, art)
    local p, style = view.chronomancy, view.style
    local enabled = p.painted and style.unfolding
    if not enabled and not p.unfold then return end
    R.Experience.Motion.Cancel(view.frame,"chronomancy-flow")
    if enabled then
        p.unfold = p.unfold or { progress=0, travel=0 }
        local u = p.unfold
        u.open, u.close = max(.1,enabled.open or .52), max(.1,enabled.close or .42)
        -- Studio can switch to isolated unveiling midway through a hold.
        if not style.temporal then u.quiet, u.dim, u.calm, u.idle = false, false, 0, 0 end
        u.guides = style.temporal and view or nil
        u.history = view.history
        u.idleGain = 1 - (style.idleIntensity or 100)/100
        u.animate = p.moving and p.strength>0
    else
        p.unfold = nil
        view.history:SetAlpha(1)
    end
    for i,lane in ipairs(p.lanes) do
        if enabled and i<=view.g.count then
            SetupLane(p,lane,art)
        elseif lane.ribbon then
            local rail = lane.ribbon
            for _, path in ipairs(rail.paths) do
                for _, tile in ipairs(path) do tile.body:Hide() end
                for _, tip in ipairs(path.tips) do tip:Hide() end
            end
            rail.head:Hide()
            rail.active = nil
        end
    end
end

-- Blend the measured ridges through the overlap, including the vertical
-- reflection of each painting. The packet head and tail use the same path.
function T.Ridge(rail, n, at)
    local spec, path = streams[n], rail.paths[n]
    local distance = at*rail.width
    local first = max(1,floor((distance-16)/spec.pitch))
    local total, weight = 0, 0
    for j=first,min(first+2,path.count) do
        local tile = path[j]
        local x = (distance-tile.x)/spec.span
        if x>=0 and x<=1 then
            local w = Smooth(min(x,1-x)/.32)
            total = total+Current.Height(n,tile.flip and 1-x or x)*tile.h*w
            weight = weight+w
        end
    end
    return total/max(.001,weight)*min(1,distance/25)
end

-- Reveal by cropping UVs one-for-one. Only the last few pixels of a
-- filament receive a gradient. A short rail simply sees less of the art.
local function Slice(tex, tile, spec, p, f, y, a, b, alpha)
    if b-a<.01 then tex:Hide(); return end
    local l,r = (a-tile.x)/spec.span,(b-tile.x)/spec.span
    if tile.flip then l,r=1-l,1-r end
    if p.direction>0 then l,r=r,l end
    local flip = tile.h<0
    tex:SetTexCoord(l,r,flip and 1 or 0,flip and 0 or 1)
    tex:SetSize(b-a,abs(tile.h)*64)
    tex:SetPoint("CENTER",f,"TOPLEFT",p.now-p.direction*(a+b)/2,y)
    tex:SetAlpha(alpha)
    tex:Show()
end

local function Paint(path, spec, row, p, f, y, front, power)
    local beat = R.Experience.Motion.EASE.there
    local edge, used = front-spec.feather, 0
    path.mask:SetPoint("CENTER",f,"TOPLEFT",p.now-p.direction*(front-2*spec.feather),y)
    for j=1,path.count do
        local tile = path[j]
        local wave = path.clock*row.turns+row.phase+(j-1)*.381966
        local shift = (beat(wave)-.5)*.066*power
        tile.x = tile.start+shift*spec.span
        tile.h = tile.sign*p.spread*row.height*(1+(beat(wave+.27)-.5)*.43*power)/64
        local a,b = max(0,tile.x),min(front,tile.x+spec.span)
        local alpha = p.alpha*row.alpha*(.91+.18*beat(wave+.55)*power)
        Slice(tile.body,tile,spec,p,f,y,a,min(b,edge),alpha)
        if b>max(a,edge) then
            used = used+1
            Slice(path.tips[used],tile,spec,p,f,y,max(a,edge),b,alpha)
        end
    end
    for j=used+1,2 do path.tips[j]:Hide() end
end

local function Front(rail,p,f,y,t,power)
    local front = rail.paths[1].front
    local h = T.Ridge(rail,1,front/p.width)
    local x = p.now-p.direction*front
    local advance = Smooth((t-.12)/.15)*(1-Smooth((t-.70)/.23))
    local head = rail.head
    head:SetShown(t>.12 and p.visible.woven~=false)
    head:SetPoint("CENTER",f,"TOPLEFT",x+p.direction*16,y+h)
    head:SetAlpha(p.alpha*Smooth(front/25)*(.13+.56*advance*power))
    if t>=.94 then return end
    for k=1,rail.count do
        local tex = rail.sparks[k]
        local age = (t-.64-(k-1)*.047)/.25
        local release = age>0 and age<1
        tex:SetShown(release)
        if release then
            local side = k==1 and 1 or -1
            tex:SetPoint("CENTER",f,"TOPLEFT",x+p.direction*(6+age*16),y+h+side*age*11)
            tex:SetAlpha(p.alpha*power*.65*R.Experience.Motion.EASE.there(age))
        end
    end
end

function T.Draw(p,f,g)
    local u = p.unfold
    local t = u.progress
    local power = p.flowing and p.strength or 0
    local calm = Smooth(u.calm or 0)
    local core = Smooth(t/.18) * (1 - Smooth(u.idle or 0)*u.idleGain) * (1-.09*calm)
    -- Fade empty scale marks with the closing rail. Keep every live
    -- icon, time label and ready exit independent of the reveal mask.
    if u.guides then u.guides:Guides(u.target==0 and u.forced==nil and Smooth(t/.65) or 1) end
    p.parent:SetAlpha(core)
    u.history:SetAlpha(.35*p.alpha*Smooth(t/.45))
    if t<=0 then return end
    for i=1,g.count do
        local lane, y = p.lanes[i], -g.railY[i]
        local rail = lane.ribbon
        rail.active, rail.width = true, p.width
        for n,spec in ipairs(streams) do
            local path = rail.paths[n]
            path.clock = u.travel/(4*346)+(i-1)*.073
            path.front = p.width*Smooth((t-spec.delay)/(spec.settle-spec.delay))
            Paint(path,spec,Current.layers[n],p,f,y,lane.enabled[n] and path.front or 0,power)
        end
        -- Keep the soft contrast underlay behind the revealed paint.
        local shade = rail.paths[1].front-streams[1].feather*.74
        lane.shade:SetShown(lane.enabled[1] and shade>0)
        if shade>0 then
            lane.shade:SetWidth(shade)
            lane.shade:SetTexCoord(0,shade/512,0,1)
        end
        Front(rail,p,f,y,t,p.strength)
        local incoming = 0
        for n=4,#Current.layers do
            local row, tex = Current.layers[n],lane[n]
            if lane.enabled[n] and (not row.lift or t>=.94) then
                if row.lift then tex:Show() end
                local fade, at, lift = 1,0,0
                if row.turns then
                    local distance = ((row.phase-(i-1)*.073*row.turns)*p.width-u.travel*row.turns/4+(row.lag or 0))%p.width
                    at = distance/p.width
                    fade = Smooth(distance/12)*Smooth((rail.paths[row.path].front-distance)/52)
                    if row.lift then
                        lift = row.lift*p.spread*min(1,distance/150)*(.3+.42*R.Experience.Motion.EASE.there(distance/173))
                        fade = fade*Smooth((t-.94)/.06)*(1-.72*calm)
                    elseif row.key=="packets" then
                        fade = fade*(1-.34*calm)
                        incoming = max(incoming,fade*max(0,1-abs(distance-8)/22))
                    end
                else
                    fade = .81+power*(.18*R.Experience.Motion.EASE.there(u.travel/173+n*.4)+.21*incoming)
                end
                if row.key=="focus" then fade=fade*p.light*Smooth((t-.04)/.24) end
                if row.key=="wake" then fade=fade*p.wake end
                if row.past then
                    local width = min(row.width,max(1,g.nowX-g.gutter)*1.15)
                    tex:SetPoint("CENTER",f,"TOPLEFT",p.now+p.direction*width*.32,y)
                    tex:SetAlpha(p.alpha*row.alpha*fade*Smooth(t/.4))
                else
                    Current.Packet(tex,p,f,lane,y,row,at,p.alpha*row.alpha*fade*(.68+.32*power),lift)
                end
            end
        end
        if lane.well then lane.well.incoming = incoming end
        R.TimeflowConvergence.Draw(p,lane,i,f)
    end
end

-- Reuse the same channel through the hold and any reversal. Integrate
-- speed changes so that neither phase nor packet positions jump.
function T.Advance(p, dt)
    local u = p.unfold
    if u.target==1 then u.progress=min(1,u.progress+dt/u.open)
    else u.progress=max(0,u.progress-dt/u.close) end
    if p.flowing then
        local calm, idle = u.calm or 0, u.idle or 0
        u.calm = u.quiet and min(1,calm+dt/.46) or max(0,calm-dt/.28)
        u.idle = u.dim and min(1,idle+dt/.45) or max(0,idle-dt/.32)
        local flow = dt*(1-.46*Smooth(u.calm))
        p.artTime = p.artTime+flow
        p.orbitTime = p.orbitTime+flow*p.orbital
        u.travel = u.travel+flow*27*p.speed
    end
end

-- A reversible playhead. A new arrival during dismissal changes direction
-- at its current pose. Further arrivals while open leave the clock alone.
function T.Activity(view, busy)
    local p, f, g = view.chronomancy, view.frame, view.g
    local u, motion = p.unfold, R.Experience.Motion
    local previousDim = u.dim
    if view.style.temporal then
        local lingering = view.lingerLeft ~= nil
        -- Carry the quieter pose into dismissal, without a flash at expiry.
        if busy or lingering or view.pinned then
            u.quiet = not busy and view.style.calmEnergy
            u.dim = not busy and not lingering and view.pinned
        end
        busy = busy or lingering or view.pinned or false
    end
    if u.forced~=nil then busy=u.forced end
    local target = busy and 1 or 0
    if not u.animate or not p.flowing then
        u.calm, u.idle = 0, u.dim and 1 or 0
        if previousDim~=u.dim and p.busy==busy then T.Draw(p,f,g) end
    end
    if p.busy==busy then return end
    p.busy, u.target = busy, target
    if busy and u.guides then view:Guides(1) end
    if not u.animate then
        u.progress = target
        T.Draw(p,f,g)
        return
    end
    if motion.Running(f,"chronomancy-flow") or u.progress==0 and target==0 then return end
    local last, motionTime = 0, R.Experience.Resolve().time
    local started = motion.Play(f,"chronomancy-flow",{
        duration=60/motionTime, ease="linear", loop=true, moves=true, rank=motion.RANK.decorative,
        apply=function(_,value)
            local dt = ((value-last)%1)*60
            last = value
            T.Advance(p, dt)
            T.Draw(p,f,g)
            if u.progress==0 and u.target==0 or u.progress==1 and u.target==1 and not p.flowing then
                motion.Cancel(f,"chronomancy-flow")
            end
        end,
    })
    if not started then
        u.progress, u.idle = target, u.dim and 1 or 0
        T.Draw(p,f,g)
    end
end

-- The layout registry uses UIParent units measured from screen centre.
-- Width is in local rail units, margins in screen units. Never move an
-- anchor or inspect a native cooldown frame. Only resolve on layout changes.
local function Number(value)
    return not (issecretvalue and issecretvalue(value)) and type(value)=="number"
        and value==value and abs(value)<math.huge
end

local function UnitRect(frame,sw)
    if not frame or frame.IsForbidden and frame:IsForbidden() then return end
    local x = frame:GetCenter()
    local w, scale = frame:GetWidth(),frame:GetEffectiveScale()
    if not Number(x) or not Number(w) or not Number(scale) or w<=0 or scale<=0 then return end
    local ratio = scale/UIParent:GetEffectiveScale()
    return {x=x*ratio-sw/2,y=0,w=w*ratio,h=0}
end

local function Rectangles(left,right,sw,sh)
    local U = R.Unlock
    local anchors, rects, resolving = U.SavedAnchors(), {}, {}
    local function Read(id)
        if rects[id] then return true end
        if resolving[id] or id=="twichui.timeflow" then return false end
        resolving[id] = true
        local screen = U.ScreenTarget(id,sw,sh)
        if screen then rects[id]=screen; return true end
        if id=="PlayerFrame" or id=="TargetFrame" then
            rects[id]=UnitRect(_G[id],sw)
            return rects[id]~=nil
        end
        local spec = U.Get(id)
        if not spec or spec.available and not spec.available() then return false end
        local a = anchors[id]
        if a and not Read(a.to) then return false end
        local v = {}
        for _,field in ipairs(spec.fields) do v[field.key]=field.get() end
        v.x,v.y = spec.position()
        v.w,v.h = spec.size(v)
        if not Number(v.x) or not Number(v.y) or not Number(v.w) or not Number(v.h) then return false end
        v.x,v.y = U.Keep(v.x,v.y,v.w,v.h,sw,sh)
        rects[id]=v
        return true
    end
    if not Read(left) or not Read(right) then return end
    local missing = U.Resolve(anchors,rects,sw,sh)
    if not (missing[left] or missing[right]) then return rects end
end

function T.Resolve(options, sw, sh, scale)
    local U = R.Unlock
    local gap = min(max(0,options.margin or 0),max(0,(sw-220*scale)/2))
    local width, x, reason = options.width*scale, options.x or 0
    if options.mode=="screen" then
        width,x = sw-2*gap,0
    elseif options.mode=="anchors" then
        if InCombatLockdown() then
            reason = "Anchor measurements resume after combat"
        else
            local ok, rects = pcall(Rectangles,options.left,options.right,sw,sh)
            if ok and rects then
                local a,b = rects[options.left],rects[options.right]
                if a.x>b.x then a,b=b,a end
                local l = max(-sw/2,(U.PointOf(a.x,a.y,a.w,a.h,"RIGHT")))+gap
                local r = min(sw/2,(U.PointOf(b.x,b.y,b.w,b.h,"LEFT")))-gap
                if r-l>=220*scale then width,x=r-l,(l+r)/2
                else reason = "Too little space between anchors" end
            else reason = "Anchor unavailable" end
        end
    end
    width = min(sw,max(220*scale,width))
    x = U.Clamp(x,0,width,1,sw,sh)
    return width/scale,x,reason
end
