-- Paint at each lane's immutable X(0). Both the HUD and Studio drive
-- these local textures from the existing flow and ready channels.
local R = TwichUI
local N = {}
R.TimeflowConvergence = N
local chrono = "timeflow/chronomancy/"
local sin, cos, min, max = math.sin, math.cos, math.min, math.max

-- Different radii, inclinations and lifetimes keep the paths from forming
-- a rotating necklace. The source is the kit's tiny, soft white mote.
local paths = {
    {3.9,.09, .63, .19, .79, 6.4},
    {5.3,.71,-.45,-.34, .66, 5.2},
    {4.7,.36, .32,-.51,-.72, 6.0},
    {6.1,.82,-.68, .13,-.64, 4.8},
    {4.3,.55,-.20, .51, .89, 5.5},
}

function N.Configure(p,g,style)
    -- The vertical ray occupies about 60% of the convergence texture.
    -- Clamp crowded lanes without changing any timeline geometry.
    local scale=(style.convergenceSize or 100)/100
    p.diameter=min(max(18,2*p.spread)*scale,g.count>1 and g.laneHeight*.94 or 72)
    p.light=(style.convergenceIntensity or 100)/100
    p.orbital=(style.orbitalMotion or 100)/100
    p.releaseGain=(style.convergenceRelease or 100)/100
    p.focusOn=p.visible.focus~=false and p.light>0 and p.alpha>0
    p.infall=style.particles and p.flowing and p.strength>0 and p.visible.infall~=false
        and min(#paths,style.convergenceParticles or 3) or 0
    -- The two existing ribbon motes per lane have first claim.
    p.spare=max(0,p.style.particles-2*g.count)
    p.artTime,p.orbitTime=p.artTime or 0,p.orbitTime or 0
end

function N.Hide(lane)
    local well=lane.well
    if not well then return end
    for _,tex in pairs(well.art) do tex:Hide() end
    well.active=false
end

function N.Setup(p,lane,i,f,g,make,art)
    N.Hide(lane)
    if not p.focusOn then return true end
    local well=lane.well or {art={}}
    lane.well=well
    well.active,well.y,well.surge=true,-g.railY[i],0
    well.incoming=0
    local function Layer(key,role,depth,neutral)
        local tex=well.art[key]
        if not tex then tex=make(p,depth); well.art[key]=tex end
        tex:ClearAllPoints()
        tex:SetPoint("CENTER",f,"TOPLEFT",p.now,well.y)
        local left=p.direction>0 and 1 or 0
        tex:SetTexCoord(left,1-left,0,1)
        if art(tex,role,p.color,1,neutral) then return tex end
    end
    local h=p.diameter
    local show=p.visible
    well.core,well.pin,well.arc,well.inner,well.haze,well.veil=nil,nil,nil,nil,nil,nil
    if show.core~=false then
        well.core=Layer("core",chrono.."convergence",4)
        well.pin=Layer("pin","shared/mote",5,true)
        if well.core then well.core:SetSize(h*1.34,h*1.76) end
        if well.pin then well.pin:SetSize(h*.35,h*.39) end
    end
    if show.arcs~=false then
        well.arc=Layer("arc",chrono.."orbit",1)
        -- A shallower, counter-inclined arc crosses the outer orbit.
        well.inner=Layer("inner",chrono.."orbit",2)
        if well.inner then
            local left=p.direction>0 and 1 or 0
            well.inner:SetTexCoord(left,1-left,1,0)
        end
    end
    if show.haze~=false then
        well.haze=Layer("haze","shared/glow",0)
        if well.haze then well.haze:SetSize(h*2.14,h*1.88) end
    end
    -- The veil is anchored on the past side only. Keep the existing
    -- history art, track, icon anchors and the future ribbon untouched.
    if show.wake~=false and g.nowX>g.gutter+6 then
        well.veil=Layer("veil",chrono.."veil",-1)
        if well.veil then
            local width=min(g.nowX-g.gutter,h*2.8)
            well.veil:SetSize(width,h*.94)
            well.veil:SetPoint("CENTER",f,"TOPLEFT",p.now+p.direction*width*.46,well.y)
        end
    end
    well.count=min(p.infall,math.floor(p.spare/g.count)+(i<=p.spare%g.count and 1 or 0))
    for k=1,well.count do
        local spark=Layer(k,"shared/mote",3,true)
        if spark then
            local size=paths[k][6]*min(1.4,h/36)
            spark:SetSize(size,size)
        end
    end
    return show.core==false or well.core~=nil
end

-- Contract the lens just before a release. The arc paintings already have
-- sweeping highlights, so moving their axes is enough. No spinning disc.
function N.Draw(p,lane,i,f)
    local well=lane.well
    if not well or not well.active then return end
    local h=p.diameter
    local power=p.flowing and p.strength or 0
    local gain=p.alpha*p.light
    local draw=well.incoming*power
    local energy=well.surge
    local time=p.artTime+i*.71
    local calm=p.unfold and p.unfold.calm or 0
    -- A quiet breath in the core and haze, with no change to NOW's anchor.
    local breath=calm*power*sin(time*2.85)
    local bent=p.orbital>0 and power or 0
    local a=p.orbitTime+i*1.47
    local lean=sin(a*.83)*bent
    local tide=cos(a*.52+.4)*bent
    local lens=1-.085*draw*bent+.24*energy
    if well.core then well.core:SetAlpha(min(1,gain*(.88+.08*draw+.13*energy+.067*breath))) end
    if well.pin then well.pin:SetAlpha(min(1,gain*(.69+.16*draw+.2*energy))) end
    if well.haze then
        -- Breathe out from the same fixed centre as the intake. Avoid
        -- any extra idle geometry writes or changes to the idle painting.
        if energy~=0 or well.expanded then
            well.haze:SetSize(h*2.14*(1+.32*energy),h*1.88*(1+.25*energy))
            well.expanded=energy~=0
        end
        well.haze:SetAlpha(min(.48,gain*(.225+.028*power*sin(time*.79)+.07*draw+.12*energy+.046*breath)))
    end
    if well.arc then
        well.arc:SetSize(h*(1.83+.14*lean)*lens,h*(1.54+.11*tide)*lens)
        well.arc:SetAlpha(min(.72,gain*(.53+.066*tide+.09*draw+.12*energy)))
    end
    if well.inner then
        well.inner:SetSize(h*(1.45-.09*tide)*lens,h*(1.04+.12*lean)*lens)
        well.inner:SetAlpha(min(.54,gain*(.31-.045*lean+.065*draw+.09*energy)))
    end
    if well.veil then
        well.veil:SetAlpha(min(.48,gain*(.19+.04*power*cos(time*.66)+.06*draw+.15*energy)))
    end
    for k=1,well.count do
        local path,tex=paths[k],well.art[k]
        local t=(time/path[1]+path[2])%1
        local x,y=R.Experience.Motion.Converge(path[3],path[4],t,path[5])
        tex:SetPoint("CENTER",f,"TOPLEFT",p.now-p.direction*h*x,well.y+h*y*.81)
        local edge=min(1,t*5,(1-t)*5)
        tex:SetAlpha(min(1,gain*(.48+.49*power)*(1-.64*calm))*edge*edge*(3-2*edge))
    end
end

function N.Release(p,lane,i,f,t)
    local well=lane.well
    if not well or not well.active then return end
    local energy
    if t<.14 then energy=-.65*R.Experience.Motion.EASE.there(t/.28)
    elseif t<.32 then energy=-.65+1.65*R.Experience.Motion.EASE.inout((t-.14)/.18)
    else energy=1-R.Experience.Motion.EASE.inout((t-.32)/.68) end
    well.surge=energy*p.strength*p.style.flash*p.releaseGain
    N.Draw(p,lane,i,f)
end
