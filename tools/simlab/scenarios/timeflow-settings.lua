-- DEVLAB_RUN, isolated simulator with --no-saved-vars only.
local R=TwichUI
local C,M=R.TimeflowConfig,R.Experience.Motion
R.DevLab.Window.Toggle()
assert(R:OpenSettings("timeflow"))
local S=R.SettingsCenter
local w=S.Workspace()
local test=w.review
local function Tab(key,expected)
    assert(w:SelectCombatTab(key) and w.combatActiveTab==(expected or key),key)
end
local function Step(t)
    for _=1,math.floor(t*60+.5) do M.Advance(1/60) end
end
local function Stopped(stage)
    assert(not M.Running(stage.holder) and not M.Running(stage.view) and not M.Running(stage.view.frame),"hidden sample")
end
local detail,list=test.timeflowAbility,test.timeflowList
local review=w:CombatReviewDetails()
assert(review.tabs==4 and review.unmapped=="",review.unmapped)
Tab("overview","abilities")
local spell="Fade"
C.SetRule(spell,"id",586)
C.SetRule(spell,"track",true)
C.SetRule(spell,"sound",false)
C.SetRule(spell,"shadow",false)
w:Refresh()
local row=list.rows[1]
assert(row.entry.name==spell)
row.track:Click()
assert(C.Rule(spell,"track")==false and not C.Rule(spell,"removed"))
list.filter:OpenMenu(); list.filter:ReviewChoose(3)
assert(row.frame:IsVisible())
detail.remove:Click()
assert(C.Rule(spell,"removed") and not row.frame:IsVisible())
list.filter:OpenMenu(); list.filter:ReviewChoose(4)
assert(row.restore:IsVisible())
row.restore:Click()
assert(not C.Rule(spell,"removed") and C.Rule(spell,"id")==586)
list.filter:OpenMenu(); list.filter:ReviewChoose(1)
assert(detail.stage.holder:IsVisible())
detail.shadow:OpenMenu(); detail.shadow:ReviewChoose(1)
assert(C.Rule(spell,"shadow")==nil and C.Rule(spell,"sound")==false)
detail.lane:OpenMenu(); detail.lane:ReviewChoose(2)
assert(C.Rule(spell,"lane")=="defensive")
detail.complete:Click()
Step(.05)
assert(detail.stage.sample.entries[1].state=="idle")
Tab("simulation","appearance")
Stopped(detail.stage)
local a=test.timeflowCanvas
for _,scenario in ipairs(R.TimeflowSample.SCENARIOS) do
    assert(test.timeflowScene(scenario[1]..":2.5"))
    assert(a.sample.scenario==scenario[1] and math.abs(a.sample.time-2.5)<.01)
end
local phase=a.view.chronomancy.phase
Step(.4)
assert(a.view.chronomancy.phase==phase and math.abs(a.sample.time-2.5)<.01)
a:Play(true); Step(.2)
assert(a.sample.time>2.6)
C.Set("intensity",39); C.Set("particles",false); C.Set("width",484); w:Refresh()
test.timeflowLayouts.command.tile:Click()
assert(C.Get("preset")=="command" and C.Get("intensity")==39 and not C.Get("particles"))
test.timeflowUndo()
assert(C.Get("preset")=="precision" and C.Get("width")==484)
assert(C.Rule(spell,"sound")==false and C.Rule(spell,"lane")=="defensive")
Tab("effects","behavior")
Stopped(a)
local motion=test.timeflowMotion
local b=motion.stage
test.timeflowPresentations.ascendant.tile:Click()
assert(C.Get("presentation")=="ascendant" and C.Get("width")==484 and not C.Get("particles"))
local saved=R.Unlock.Copy(TwichUIDB.ui.timeflow)
motion.appear:Click(); Step(.65)
local p=b.view.chronomancy
assert(p.unfold.progress==1)
motion.dismiss:Click(); Step(.22)
assert(p.unfold.progress>0 and p.unfold.progress<1)
b:Play(false)
local pose=p.unfold.progress
Step(.15)
assert(p.unfold.progress==pose)
motion.appear:Click(); Step(.08)
assert(p.unfold.progress>pose)
motion.ready:Click(); motion.ready:Click()
Step(.15)
b:Replay()
assert(b.sample.time==0 and p.unfold.progress==0)
assert(R.Unlock.Same(saved,TwichUIDB.ui.timeflow))
Tab("placement","visibility")
Stopped(b)
local place=test.timeflowPlacement
place.zoom:Click()
assert(place.reset:IsEnabled())
local ui=TwichUIDB.ui
local anchors=ui.unlockAnchors
ui.unlockAnchors={["twichui.timeflow"]={point="CENTER",to="missing",rel="CENTER",x=0,y=0}}
w:Refresh()
assert(not place.reset:IsEnabled() and place.status:GetText():find("unavailable"))
ui.unlockAnchors=anchors
w:Refresh()
Tab("layout","appearance")
C.Set("reducedMotion",true); w:Refresh()
a:Replay(); Step(.5)
assert(a.sample.time>.4 and not M.Running(a.view.frame,"chronomancy-flow"))
for id,tab in pairs({timeflowWidth="visibility",timeflowFrameScale="visibility",timeflowAutoTrack="abilities",
    timeflowPreset="appearance",timeflowNowPosition="appearance",timeflowIconBorder="appearance",
    timeflowSoundLevel="behavior",timeflowOrbitalMotion="behavior",timeflowHideDead="visibility"}) do
    assert(w:FocusSetting(id) and w.combatActiveTab==tab,id)
end
Tab("abilities")
S.reviewPrivacy=true; w:Refresh()
assert(not row.frame:IsVisible() and not list.add:IsEnabled())
local guarded=R.Unlock.Copy(TwichUIDB.ui.timeflow)
Tab("behavior")
test.timeflowPresentations.restrained.tile:Click()
assert(R.Unlock.Same(guarded,TwichUIDB.ui.timeflow))
S.reviewPrivacy=false
Tab("abilities")
local old=R.Profiles.Current()
assert(R.Profiles.Create("Timeflow UX Check"))
w:Refresh()
assert(C.Rule(spell,"id")==nil and C.Get("width")==440)
assert(R.Profiles.Switch(old))
w:Refresh()
assert(C.Rule(spell,"id")==586 and C.Get("width")==484)
S.Close()
Stopped(a); Stopped(b); Stopped(detail.stage)
A_Print("DEVLAB Timeflow settings passed")
