-- Painted Chronomancy. Everything here is in normalized artwork space.
-- Neither the paths nor their clock refer to a cooldown or an icon.
local R = TwichUI
local C = {}
R.TimeflowCurrent = C

-- Luminance-weighted ridges of the supplied 1024x64 paintings, sampled at
-- 32-texel intervals. Warp the packet's tail to the same local slope as
-- the paint, with its bright head (not the quad's centre) on the path.
local ridges = {
    {0,-.1,.7,1.4,5,5.8,5.9,5.5,4.2,1.9,-.3,-1.8,-2.6,-1.8,-.4,1.3,2.7,3.4,3.1,2.1,-.2,-2.5,-4.1,-4.8,-4,-3.1,-1.9,-.3,.9,1.4,1.1,-.1,0},
    {0,.7,-.2,9.8,9.3,6.3,.8,-4.5,-4.6,-3.9,1.1,6.7,7.9,7.1,2.4,-2,-4.2,-5.9,-6,2.1,8,10.1,4.2,.9,-4.5,-8.1,-9.5,-5.8,-.5,3.2,-1,1.5,0},
    {0,-.5,-.1,1.4,2,1.3,.1,-1.2,.2,2,2.9,1.9,.7,-.7,-.5,.2,1.7,2.9,3,1.8,1.1,-.6,-2,-2,-1.7,-.1,.9,1.4,.9,.5,0,.1,0},
}
-- Turns are integral over the long shared cycle, so every layer wraps cleanly.
C.layers = {
    {role="woven_current", key="woven", height=3.7, alpha=.89, turns=5, phase=0},
    {role="silk", key="silk", height=-3.35, alpha=.58, turns=7, phase=.36, legacy=true},
    {role="secondary_current", key="secondary", height=3.1, alpha=.56, turns=3, phase=.66},
    {role="packet", key="packets", width=59, height=20, alpha=1, path=1, turns=4, phase=.34},
    {role="packet_soft", key="packets", width=46, height=17, alpha=.94, path=2, turns=3, phase=.68},
    {role="packet", key="packets", width=37, height=15, alpha=.84, path=3, turns=5, phase=.93},
    {role="packet_soft", key="wake", width=78, height=18, alpha=.48, path=1, turns=4, phase=.34, lag=22},
    {role="shared/mote", key="dust", width=6, height=6, alpha=.89, path=2, turns=6, phase=.46, lift=1},
    {role="shared/mote", key="dust", width=5, height=5, alpha=.78, path=1, turns=5, phase=.84, lift=-1},
    {role="packet", key="focus", width=81, height=26, alpha=.87, path=1},
    {role="packet_soft", key="focus", width=112, height=23, alpha=.73, path=2},
    {role="packet_soft", key="wake", width=80, height=18, alpha=.35, past=true},
}

function C.Height(path, x)
    local a = ridges[path]
    local u = math.max(0,math.min(31.999,x*32))
    local j = math.floor(u)+1
    return a[j]+(u-j+1)*(a[j+1]-a[j])
end

local function Ridge(lane, path, at)
    if lane.ribbon and lane.ribbon.active then return R.TimeflowUnfolding.Ridge(lane.ribbon,path,at) end
    local h = C.Height(path,at-lane.shift[path])
    -- The first few transparent texels terminate together at the light.
    return h*lane.scale[path]*math.min(1,at*14)
end

local function Packet(tex, p, f, lane, y, row, at, alpha, lift, size)
    local x = p.now-p.direction*p.width*at
    local head = Ridge(lane,row.path,at)
    if row.lift then
        local distance=at*p.width
        local capture=math.min(19,p.spread*.87,p.width*.12)
        if distance<capture then
            local t=1-distance/capture
            local dx,dy=R.Experience.Motion.Converge(-p.direction*capture,0,t,row.lift*p.direction*.78)
            x=p.now+dx
            head=(head+lift)*(1-t)+dy*.64
            lift=0
        end
        tex:SetPoint("CENTER",f,"TOPLEFT",x,y+head+lift)
    else
        local width = size or row.width
        local u = row.role=="packet" and .15 or .18
        local tail = Ridge(lane,row.path,at+width*.52/p.width)
        -- Keep all four corners inside the texture. The packet has black
        -- margins; a sampler can discard the entire quad for out-of-range UVs.
        local slope = math.max(-.18,math.min(.18,(tail-head)/(.52*row.height)))
        local near, far = .16-u*slope, .16+(1-u)*slope
        if p.direction<0 then
            tex:SetTexCoord(0,near,0,.68+near,1,far,1,.68+far)
        else
            tex:SetTexCoord(1,far,1,.68+far,0,near,0,.68+near)
        end
        tex:SetPoint("CENTER",f,"TOPLEFT",x-p.direction*width*(.5-u),y+head)
    end
    tex:SetAlpha(alpha)
end

C.Packet = Packet

function C.Draw(p, f, g, phase)
    if p.unfold then return R.TimeflowUnfolding.Draw(p,f,g) end
    local beat = R.Experience.Motion.EASE.there
    local power = p.flowing and p.strength or 0
    for i=1,g.count do
        local lane, y = p.lanes[i], -g.railY[i]
        local clock = phase+(i-1)*.073
        for n=1,3 do
            local row, tex = C.layers[n], lane[n]
            local wave = clock*row.turns+row.phase
            local shift = (beat(wave)-.5)*.066*power
            local h = p.spread*row.height*(1+(beat(wave+.27)-.5)*.43*power)
            lane.shift[n], lane.scale[n] = shift,h/64
            if lane.enabled[n] then
                tex:SetHeight(math.abs(h))
                tex:SetPoint("CENTER",f,"TOPLEFT",p.center-p.direction*shift*p.width,y)
                tex:SetAlpha(p.alpha*row.alpha*(.91+.18*beat(wave+.55)*power))
            end
        end
        local incoming = 0
        for n=4,#C.layers do
            if lane.enabled[n] then
                local row = C.layers[n]
                local at, fade, lift = 0, 1, 0
                if row.turns then
                    at = (row.phase-clock*row.turns+(row.lag or 0)/p.width)%1
                    fade = math.min(1,at*p.width/12,(1-at)*p.width/52)
                    if row.key=="packets" then
                        -- Pass the light into NOW over the last few pixels.
                        -- This only modulates the ambient focus. The actual
                        -- ready ripple always belongs to Methods:Complete.
                        local distance=at*p.width
                        local weight=math.max(0,1-math.abs(distance-8)/22)
                        incoming=math.max(incoming,weight*math.min(1,distance/8))
                    end
                    if row.lift then
                        lift = row.lift*p.spread*at*(.3+.42*beat(at*2))
                        fade = fade*(.35+.65*beat(at*5))
                    end
                else
                    fade = .81+power*(.18*beat(phase*8+n*.4)+.21*incoming)
                end
                if row.key=="focus" then fade=fade*p.light end
                if row.key=="wake" then fade=fade*p.wake end
                if row.past then
                    local width=math.min(row.width,math.max(1,g.nowX-g.gutter)*1.15)
                    local trail=lane[n]
                    trail:SetPoint("CENTER",f,"TOPLEFT",p.now+p.direction*width*.32,y)
                    trail:SetAlpha(p.wake*p.alpha*row.alpha*(.58+power*(.36*beat(clock*4)+.6*incoming)))
                else
                    Packet(lane[n],p,f,lane,y,row,at,p.alpha*row.alpha*fade*(.68+.32*power),lift)
                end
            end
        end
        if lane.well then lane.well.incoming=incoming end
        R.TimeflowConvergence.Draw(p,lane,i,f)
    end
end

function C.Arrival(tex,p,f,lane,y,size,t)
    tex:SetSize(size,20*.68)
    Packet(tex,p,f,lane,y,C.layers[4],math.min(.28,56/p.width)*(1-t)^2,1,0,size)
end
