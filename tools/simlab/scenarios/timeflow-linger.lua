-- Run only under devlab.sh --no-saved-vars. Feed synthetic entries at the
-- provider boundary and step the HUD driver and Animation Core separately.
local R=TwichUI
local T,C,P,M=R.Timeflow,R.TimeflowConfig,R.TimeflowProvider,R.Experience.Motion
R.DevLab.Window.Toggle()
local function Near(a,b) assert(math.abs(a-b)<.002,("%.4f vs %.4f"):format(a,b)) end
local function Frames(seconds,driver)
    for _=1,math.floor(seconds*60+.5) do
        local fn=driver and driver:GetScript("OnUpdate")
        if fn then fn(driver,1/60) end
        M.Advance(1/60)
    end
end
local enabled,supported,create,refresh,play=R.Enabled,T.Supported,CreateFrame,P.Refresh,R.Experience.Audio.Play
local combat,mounted=InCombatLockdown,IsMounted
local on,locked,riding=true,false,false
InCombatLockdown=function() return locked end
IsMounted=function() return riding end
R.Enabled=function(self,name) if name=="timeflow" then return on end; return enabled(self,name) end
T.Supported=function() return true end
P.Refresh=function() end
local cues=0
R.Experience.Audio.Play=function() cues=cues+1; return true end
C.Set("visibility","busy")
C.Set("hideMounted",true)
local frames={}
CreateFrame=function(...)
    local frame=create(...)
    frames[#frames+1]=frame
    return frame
end
T.Refresh()
CreateFrame=create
local driver,events
for i,frame in ipairs(frames) do
    if frame:IsEventRegistered("SPELL_UPDATE_COOLDOWN") and frame:GetScript("OnEvent") then
        driver,events=frames[i-1],frame
        break
    end
end
assert(driver and events,"HUD driver")
local function Event(event)
    events:GetScript("OnEvent")(events,event)
end
local v=T.view
local u=v.chronomancy.unfold
assert(u and not T.holder:IsShown())
local sample=R.TimeflowSample.New(v)
local a,b=sample:Entry(1,{6,10}),sample:Entry(2,{5,9})
a.state,b.state="idle","idle"
P.entries={a,b}
local function Start(e)
    e.state="riding"
    e.generation=(e.generation or 0)+1
    P.sink.Ride(e)
end
local function End(e)
    e.state,e.completing="idle",true
    P.sink.Idle(e)
    e.completing=nil
    P.sink.Complete(e)
end
Start(a); assert(driver:GetScript("OnUpdate"),"inactive driver"); Frames(.6,driver)
Near(u.progress,1)
Start(b); End(a); Frames(.25,driver)
assert(not v.lingerLeft and cues==1)
End(b); Frames(.65,driver)
Near(v.lingerLeft,1.35)
assert(u.progress==1 and u.calm==1 and cues==2)
local travel=u.travel
Frames(.2,driver)
Near(u.travel-travel,.2*27*.54)
Start(a)
assert(u.progress==1 and not v.lingerLeft)
Frames(.45,driver)
assert(u.calm==0 and cues==2 and u.travel>travel)
End(a); Frames(1.95,driver)
assert(u.target==1 and u.progress==1 and T.holder:IsVisible())
Frames(.25,driver)
local pose=u.progress
assert(pose>0 and pose<1 and u.target==0)
Start(b)
Near(u.progress,pose)
Frames(.1,driver)
assert(u.progress>pose and cues==3)
End(b); Frames(2.55,driver)
assert(not T.holder:IsShown() and not driver:GetScript("OnUpdate") and cues==4)
assert(not M.Running(v.frame) and not M.Running(v))
-- A hold must never resurrect itself after a blocked completion.
Start(a); Frames(.6,driver); End(a); Frames(.05,driver)
riding=true; Event("PLAYER_MOUNT_DISPLAY_CHANGED")
assert(not T.holder:IsShown() and not v.intake and #v.effects==0 and not M.Running(v.frame))
riding=false; Event("PLAYER_MOUNT_DISPLAY_CHANGED")
Frames(.35,driver)
assert(not T.holder:IsShown() and cues==4 and not driver:GetScript("OnUpdate"))
C.Set("calmEnergy",false)
Start(a); Frames(.65,driver); End(a); Frames(1,driver)
assert(u.progress==1 and u.calm==0)
riding=true; Event("PLAYER_MOUNT_DISPLAY_CHANGED")
assert(not T.holder:IsShown() and not v.lingerLeft and not M.Running(v.frame))
riding=false; Event("PLAYER_MOUNT_DISPLAY_CHANGED")
assert(not T.holder:IsShown())
C.Set("lingerDuration",0)
Start(b); Frames(.7,driver); End(b); Frames(.1,driver)
assert(not v.lingerLeft and u.target==0 and u.progress<1)
Frames(1,driver)
C.Set("lingerDuration",10); C.Set("reducedMotion",true)
Start(a); End(a); Frames(9.8,driver)
assert(u.progress==1 and not M.Running(v.frame,"chronomancy-flow"))
Frames(.25,driver)
assert(not T.holder:IsShown())
-- Change duration while a hold is running. The elapsed second still counts.
Start(a); End(a); Frames(1,driver)
C.Set("lingerDuration",2)
Near(v.lingerLeft,1)
Frames(1.1,driver)
assert(not T.holder:IsShown())
-- A docked ability remains useful even after the last hold.
a.ready="dock"
Start(a); End(a); Frames(2.6,driver)
assert(T.holder:IsShown() and v.dockShown==1 and not v.lingerLeft)
a.ready="pulse"
Start(a); End(a); Frames(2.1,driver)
assert(not T.holder:IsShown() and v.dockShown==0)
C.Set("theme","neutral")
Start(b); End(b); Frames(1.6,driver)
assert(T.holder:IsShown() and not v.chronomancyActive)
Frames(.5,driver)
assert(not T.holder:IsShown())
C.Set("theme","painted")
locked=true; Event("PLAYER_REGEN_DISABLED")
assert(T.holder:IsShown() and u.progress==1)
-- The opt-in mode applies the approved hold inside combat as well.
C.Set("visibility","linger")
C.Set("reducedMotion",false)
Frames(.6,driver)
assert(not T.holder:IsShown())
Start(a); Frames(.65,driver); End(a); Frames(1.9,driver)
assert(T.holder:IsShown() and u.progress==1 and v.lingerLeft)
Frames(.32,driver)
local middle=u.progress
assert(middle>0 and middle<1 and u.target==0)
Start(b); Near(u.progress,middle); Frames(.5,driver)
assert(u.progress==1 and not v.lingerLeft)
End(b); Frames(2.6,driver)
assert(not T.holder:IsShown() and not driver:GetScript("OnUpdate") and not M.Running(v.frame))
C.Set("reducedMotion",true)
C.Set("visibility","busy")
assert(T.holder:IsShown() and u.progress==1)
C.Set("visibility","combat"); Start(b); End(b); Frames(.2,driver)
locked=false; Event("PLAYER_REGEN_ENABLED")
assert(not T.holder:IsShown() and not v.lingerLeft)
C.Set("visibility","always"); Frames(.3,driver)
assert(T.holder:IsShown() and u.progress==1)
on=false; T.Refresh()
assert(not M.Running(v) and not M.Running(v.frame))
R.Enabled,T.Supported,P.Refresh,R.Experience.Audio.Play=enabled,supported,refresh,play
InCombatLockdown,IsMounted=combat,mounted
C.Reset()
A_Print("DEVLAB Temporal Linger HUD passed")

assert(R:OpenSettings("timeflow"))
local w=R.SettingsCenter.Workspace()
assert(w:FocusSetting("timeflowLingerDuration") and w.combatActiveTab=="visibility")
assert(w:FocusSetting("timeflowCalmEnergy"))
local show=w.focus.timeflowVisibility.control
show:OpenMenu(); show:ReviewChoose(4)
assert(C.Get("visibility")=="linger")
local opts=R.Unlock.Copy(TwichUIDB.ui.timeflow)
local motion=w.review.timeflowMotion
w.review.timeflowPlacement.linger:Click()
assert(w.combatActiveTab=="behavior" and motion.stage.sample.scenario=="linger")
Frames(2.4)
assert(motion.stage.view.lingerLeft and motion.stage.view.chronomancy.unfold.progress==1)
motion.settings:Click()
assert(w.combatActiveTab=="visibility" and not M.Running(motion.stage.holder))
assert(w:SelectCombatTab("behavior"))
motion.dismiss:Click()
motion.linger:Click()
Frames(2.4)
assert(motion.stage.view.lingerLeft and motion.stage.view.chronomancy.unfold.progress==1)
motion.ready:Click()
assert(motion.stage.sample.scenario=="several")
assert(R.Unlock.Same(opts,TwichUIDB.ui.timeflow))
assert(w.review.timeflowScene("linger:2.55"))
local stage=w.review.timeflowCanvas
local cu=stage.view.chronomancy.unfold
assert(stage.view.lingerLeft and cu.progress==1 and cu.calm>.8)
local remaining=stage.view.lingerLeft
Frames(.25); Near(stage.view.lingerLeft,remaining)
stage:Play(true); Frames(.4)
assert(not stage.view.lingerLeft and cu.progress==1)
assert(w.review.timeflowScene("linger:6.5"))
assert(cu.progress>0 and cu.progress<1 and cu.target==0)
assert(stage.sample.cycle==12)
stage:Play(true); Frames(5.25)
assert(cu.progress==0 and stage.view.guideAlpha==0)
Frames(.5)
assert(stage.sample.time<.3 and cu.progress>0 and cu.progress<1 and stage.view.guideAlpha==1)
R.SettingsCenter.Close()
assert(not M.Running(stage.view.frame))
A_Print("DEVLAB Temporal Linger Canvas passed")

R.RunCommand("dev design")
local studio=R.TestLab.DesignStudio
assert(studio.Page("Timeflow"))
local d=R.TestLab.TimeflowReview.demo
d:Action("replay")
local rail=d.rails[1].view
local su=rail.chronomancy.unfold
Frames(2.55)
assert(d.state=="Lingering" and su.calm>.8 and su.progress==1,d.state)
Frames(.35)
assert(d.state=="Flowing" and su.progress==1,d.state)
Frames(3.6)
assert(d.state=="Retracting" and su.progress>0 and su.progress<1,d.state)
Frames(.15)
assert(d.state=="Reactivating" and su.target==1,d.state)
Frames(4.4)
assert(d.state=="Inactive" and not M.Running(rail.frame,"chronomancy-flow"),d.state)
d:Action("replay"); Frames(2.54); d:Action("pause")
d.controls.linger:Click()
Frames(.65)
assert(not d.linger and su.progress==1 and (su.calm or 0)==0,"Original unveiling inherited linger")
d.controls.linger:Click()
Frames(2.54); d:Action("pause")
A_Print("DEVLAB Temporal Linger Studio passed")
