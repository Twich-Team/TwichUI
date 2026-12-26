-- Run through devlab.sh with DEVLAB_EXTRA=TwichUI_TestLab and
-- DEVLAB_RUN="$(cat tools/simlab/scenarios/living-interface.lua)".
-- This exercises unrestricted renderers only, never live combat data.
local R=TwichUI
R.DevLab.Window.Toggle()
R.RunCommand("dev design")
local studio=R.TestLab.DesignStudio
assert(studio.Page("Living Interface"))
local gallery=R.TestLab.LivingInterface
local demo, motion=gallery.Simulation, R.Experience.Motion
local view=demo.rails[1].view
local function step(seconds) motion.Advance(seconds) end
local function near(value,want)
    assert(math.abs(value-want)<.001,("expected %.3f, got %.3f"):format(want,value))
end

-- The light follows the inner edge of the clip. Track and paint stay fixed.
local function CheckEdges(reverse)
    for i=1,8 do
        local q=demo.rows[i].regions
        local fx=q.painted
        local point,anchor,side,x,y=fx.rim:GetPoint()
        assert(point=="CENTER" and anchor==fx.clip and side==(reverse and "LEFT" or "RIGHT"))
        near(x,(reverse and 1 or -1)*.25*q.geometry.height)
        near(y,0)
        near(fx.rim:GetAlpha(),fx.style.accent*.32)
        near(q.track:GetWidth(),q.geometry.barWidth)
        assert(fx.rim:IsShown() and fx.bloom:IsShown() and fx.reserve:IsShown())
        assert(fx.maskedBody and not fx.maskedTrack and not fx.crest and not fx.groups.micro_crest)
    end
end
gallery.StaticPose({moving=false})
for _,reverse in ipairs({false,true}) do
    gallery.StaticPose({reverse=reverse})
    CheckEdges(reverse)
end
gallery.StaticPose({moving=true,reverse=false})
for _,preset in ipairs({{"compact",180,14,22},{"showcase",420,32,36},{"balanced",240,18,28}}) do
    gallery.Preset(preset[1])
    local row=demo.rows[1].regions
    near(row.geometry.height,preset[3])
    near(row.parent:GetWidth(),preset[2])
    near(view.style.iconSize,preset[4])
    for _,reverse in ipairs({true,false}) do
        gallery.StaticPose({reverse=reverse})
        for i=1,8 do
            local fx=demo.rows[i].regions.painted
            assert(fx.style.reverse==reverse and fx.rim:IsShown())
        end
    end
end
-- Step the simulator's animation engine, not just the Lua preview clock.
-- A delayed fade at the same order used to start at full intensity.
local fire=demo.rows[3].regions.painted
local mote=fire.living.art.a
local previous,peak=0,0
for frame=1,120 do
    A_Admin.AdvanceTime(1/60)
    local alpha=mote:GetAlpha()
    assert(math.abs(alpha-previous)<.08,"untriggered particle flash")
    previous,peak=alpha,math.max(peak,alpha)
end
assert(peak>.5 and not fire.played.assigned[1]:IsPlaying())
for _,height in ipairs({12,16,24}) do
    gallery.StaticPose({height=height,edgeParticles=2,edgePreset="ascendant"})
    for i=1,8 do
        local fx=demo.rows[i].regions.painted
        near(demo.rows[i].regions.geometry.height,height)
        assert(fx.rim:GetBlendMode()=="ADD" and fx.fallback==nil)
        near(fx.rim:GetWidth(),height*.86)
        near(fx.rim:GetHeight(),height*1.65)
        assert(fx.style.count==(height<16 and 1 or 2))
    end
end
assert(demo.rows[10].regions.painted.reserve:GetTexture():find("body_tint"))
gallery.StaticPose({edgePreset="restrained",loop=false})
assert(not fire.style.previewSheet and not fire.living.art.a:IsShown() and not fire.living.art.b:IsShown())
gallery.StaticPose({loop=true,edgePreset="living",height=18,edgeParticles=1,events=false})
assert(fire.style.previewSheet and not fire.played.expire and not fire.played.assigned[1])
gallery.StaticPose({events=true})
-- NOW can be inspected without a running cooldown or moving the rail.
gallery.StaticPose({cooldowns="now",spread=18,convergenceSize=100,convergenceParticles=3,
    convergenceIntensity=100,orbitalMotion=100,convergenceRelease=100})
local p=view.chronomancy
local lane=p.lanes[1]
local well=lane.well
local origin,finish=view:X(0),view:X(1)
assert(well.active and well.count==3 and well.core:IsShown() and well.arc:IsShown())
assert(not lane[1]:IsShown() and not lane[4]:IsShown() and lane[10]:IsShown())
near(p.diameter,36)
local function stationary()
    local _,_,_,x,y=well.core:GetPoint()
    near(x,origin)
    near(y,-view.g.railY[1])
    near(view:X(1),finish)
end
local arc,particle=well.arc:GetWidth(),select(4,well.art[1]:GetPoint())
step(.5)
assert(well.arc:GetWidth()~=arc and select(4,well.art[1]:GetPoint())~=particle)
stationary()
gallery.StaticPose({orbitalMotion=0,convergenceParticles=0,convergenceSize=125,convergenceRelease=0})
near(p.diameter,45)
assert(well.count==0 and not well.art[1]:IsShown())
arc=well.arc:GetWidth()
gallery.Converge()
step(.25)
near(well.arc:GetWidth(),arc)
assert(not motion.Running(view.frame,"chronomancy-ready"))
stationary()
gallery.StaticPose({arcs=false,convergenceRelease=100})
assert(not well.art.arc:IsShown() and not well.art.inner:IsShown())
gallery.Converge()
step(.20)
assert(well.surge>0 and p.ready[2]:IsShown() and not p.ready[3]:IsShown())
stationary()
step(.41)
near(well.surge,0)
assert(not p.ready[2]:IsShown())
gallery.StaticPose({cooldowns=true,arcs=true,orbitalMotion=100,convergenceSize=100,convergenceParticles=3})
demo.selection=5
local row=demo.rows[5]
local fx=row.regions.painted
demo:Action("stack")
assert(demo.auras[5].count==2 and demo.auras[4].count==1 and fx.played.stack[1]:IsPlaying())
demo:Action("refresh")
assert(demo.auras[5].left==demo.auras[5].duration and fx.played.leave[1]:IsPlaying())
demo:Action("expire")
assert(fx.played.expire[1]:IsPlaying())
step(.8)
assert(not row.host:IsShown())
demo:Action("apply")
assert(row.host:IsShown() and fx.played.assigned[1]:IsPlaying())
demo:Action("target")
assert(demo.target==2 and not fx.played.expire[1]:IsPlaying())
for i=1,8 do assert(not demo.rows[i].regions.painted.played.assigned[1]:IsPlaying()) end
demo.spell=2
demo:Action("complete")
assert(demo.entries[2].state=="idle" and demo.entries[1].state=="riding" and view.chronomancy.emphasis>1)
step(1.4)
assert(#view.effects==0 and not motion.Running(demo.page))
demo:Action("start")
assert(demo.entries[2].state=="riding")
for i=1,8 do
    demo:Action("multiple")
    assert(#view.effects==3)
    local lastX
    for _,exit in ipairs(view.effects) do
        local x=select(4,exit.icon:GetPoint())
        assert(not lastX or math.abs(x-lastX)>exit.exitSize)
        lastX=x
    end
    step(.27)
end
demo:Action("reset")
assert(#view.effects==0)
demo.spell,demo.selection=1,0
demo:Action("play")
step(1.37)
CheckEdges(false)
local remaining, cd, phase=demo.auras[3].left,demo.entries[1].preview,fx.phase
demo:Action("play")
step(2)
assert(demo.auras[3].left==remaining and demo.auras[3].count==1 and demo.entries[1].preview==cd)
assert(fx.phase~=phase)
gallery.Converge()
step(.2)
assert(well.surge>0 and demo.entries[1].preview==cd)
step(.41)
near(well.surge,0)
demo:Action("freeze")
local flow=view.chronomancy.phase
phase=fx.phase
step(.7)
assert(fx.phase==phase and view.chronomancy.phase==flow and fx.groups.detail.group:IsPaused())
demo:Action("freeze")
demo:Action("play")
step(.14)
near(demo.elapsed,1.51)
assert(demo.auras[3].count==2)
demo:Action("ambient")
flow,phase=view.chronomancy.phase,fx.phase
step(.6)
near(demo.elapsed,2.11)
assert(fx.phase==phase and flow==view.chronomancy.phase)
demo:Action("ambient")
step(.91)
assert(demo.entries[1].state=="idle" and motion.Running(view.frame,"chronomancy-ready"))
demo:Action("freeze")
local age=view.effects[1].t
step(.8)
assert(view.effects[1].t==age and motion.Running(view.frame,"chronomancy-ready"))
demo:Action("freeze")
step(.61)
assert(not motion.Running(view.frame,"chronomancy-ready"))
for _,rate in ipairs({.25,.5,1,2}) do
    local before=demo.elapsed
    demo.rate=rate
    step(1)
    near(demo.elapsed,before+rate)
end
demo.rate=1
demo:Action("reset")
step(22.31)
near(demo.elapsed,.31)
for i=1,8 do assert(not demo.rows[i].regions.painted.played.assigned[1]:IsPlaying()) end
demo.loop=false
step(22)
assert(demo.finished and not demo.playing and not motion.Running(demo.page))
demo.loop=true
demo:Action("play")
step(.5)
assert(studio.Page("Foundations"))
assert(not motion.Running(demo.page) and not motion.Running(view.frame))
assert(not motion.Running(R.AuraweavePainted,"painted-preview"))
step(.7)
assert(studio.Page("Living Interface"))
step(.2)
near(demo.elapsed,.7)
step(3.4)
demo:Action("play")
-- Drive Studio through the same clock and audio service. Only the native
-- audio boundary and wall clock are substituted for this synchronous check.
local play,stop,clock=PlaySoundFile,StopSound,GetTime
local heard,stopped,now={},0,clock()+100
GetTime=function() return now end
PlaySoundFile=function(path,channel)
    assert(channel=="SFX")
    heard[#heard+1]=path
    return true,#heard
end
StopSound=function() stopped=stopped+1 end
demo.live=false
demo:Action("reset")
demo.spell=1
demo:Action("complete")
step(1)
assert(#heard==0)
demo.audio=true
demo.level="quiet"
demo:Action("complete")
step(.10)
assert(#heard==0)
step(.02)
assert(#heard==1 and heard[1]:find("convergence_b02_quiet",1,true))
for i,kind in ipairs({"complete","multiple","approach"}) do
    now=now+.35
    demo.spell=2
    demo:Action(kind)
    step(.12)
    assert(#heard==i+1 and heard[i+1]:find(({"ascendant_04","alignment_02","approaching_now_04"})[i],1,true))
end
now=now+.3
assert(R.TimeflowFeedback.Preview(view,"timeflow.conduit.01",demo))
assert(stopped==4)
demo:Action("reset")
assert(stopped==5)
gallery.StaticPose({cooldowns="empty",idleIntensity=40})
step(.6)
near(view.chronomancy.parent:GetAlpha(),.4)
assert(#heard==5)
PlaySoundFile,StopSound,GetTime=play,stop,clock
R.Experience.Audio.Reset()
demo.audio=false
gallery.StaticPose({cooldowns=true,idleIntensity=100})
A_Print("DEVLAB Living Interface playback and lifecycle passed")
