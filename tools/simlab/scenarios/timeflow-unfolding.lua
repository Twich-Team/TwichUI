-- Run with DEVLAB_EXTRA=TwichUI_TestLab and this file as DEVLAB_RUN.
-- Only inspect synthetic numeric samples. Never inspect gameplay icon positions.
local R = TwichUI
R.DevLab.Window.Toggle()
R.RunCommand("dev design")
local studio, motion = R.TestLab.DesignStudio, R.Experience.Motion
local cfg, before = R.TimeflowConfig, {}
for k in pairs(cfg.DEFAULTS) do before[k]=cfg.Get(k) end
assert(studio.Page("Timeflow"))
local d = R.TestLab.TimeflowReview.demo
assert(d.linger)
d.controls.linger:Click() -- original isolated unveiling sequence
local view = d.rails[1].view
local p = view.chronomancy
local u = p.unfold
local function Step(t)
    for i=1,math.floor(t*60+.5) do motion.Advance(1/60) end
end
local function Near(a,b)
    assert(math.abs(a-b)<.002, ("%.5f vs %.5f"):format(a,b))
end
local function Icon()
    local e = d.rails[1].entries[1]
    local icon = view.slots[e.key].icon
    assert(icon:IsVisible() and e.preview>0)
    Near(select(4,icon:GetPoint(1)),view:X(R.TimeflowStyle.Fraction(view.points,e.preview)))
end
local function CheckScale()
    for n,span in ipairs({382,443,347}) do
        local path = p.lanes[1].ribbon.paths[n]
        local tex = path[1].body
        local left,_,_,_,right = tex:GetTexCoord()
        assert(tex:IsShown() and path.count>=1)
        Near(tex:GetWidth(),math.abs(right-left)*span)
    end
end

local diameter = p.diameter
for _,mode in ipairs({"short","standard","wide","screen"}) do
    d.controls[mode]:Click()
    d:Action("replay")
    Icon()
    local now = p.now
    Step(.1)
    assert(u.progress>0 and u.progress<.25)
    Step(.15)
    assert(d.rails[1].entries[2].state=="riding" and u.progress>.4)
    Near(p.now,now)
    Near(p.diameter,diameter)
    Near(u.progress,d.rails[2].view.chronomancy.unfold.progress)
    d:Action("pause")
    local elapsed, pose, travel = d.elapsed,u.progress,u.travel
    Step(.3)
    Near(d.elapsed,elapsed); Near(u.progress,pose); Near(u.travel,travel)
    Icon()
    d:Action("play")
    Step(.5)
    Near(u.progress,1); Near(u.travel-travel,13.5*p.speed)
    CheckScale(); Icon()
    -- Exercise every bend of the configured curve including the far endpoint.
    local e = d.rails[1].entries[1]
    local slot, saved = view.slots[e.key], e.preview
    for _,point in ipairs(view.points) do
        e.preview=point[1]
        view:Place(slot)
        Near(select(4,slot.icon:GetPoint(1)),view:X(point[2]))
    end
    e.preview=saved
    view:Place(slot)
    Near(math.abs(view:X(1)-view:X(0)),p.width)
    assert(view.g.width*d.scale<=UIParent:GetWidth()+.001)
    A_Print("DEVLAB "..mode.." width="..d.resolved.." tiles="..p.lanes[1].ribbon.paths[1].count)
end
Near(d.resolved*d.scale,UIParent:GetWidth()-2*d.margin)
d:Action("hide")
Step(.22)
local pose = u.progress
assert(pose>0 and pose<1)
d:Action("show")
Near(u.progress,pose)
Step(.05)
assert(u.progress>pose)
d:Action("hide")
Step(.5)
assert(u.progress==0 and not motion.Running(view.frame,"chronomancy-flow"))
Icon()
d.controls.mode:ReviewChoose(2)
assert(d.mode=="anchors" and not d.fallback,d.fallback)
local sw,sh = UIParent:GetWidth(),UIParent:GetHeight()
local function Inner(frame,sign)
    return (frame:GetCenter()+sign*frame:GetWidth()/2)*frame:GetEffectiveScale()/UIParent:GetEffectiveScale()
end
Near(d.resolved*d.scale,Inner(TargetFrame,-1)-Inner(PlayerFrame,1)-2*d.margin)
d.left,d.right="twichui.markerBar","screen:RIGHT"
d:Refresh()
assert(not d.fallback,d.fallback)
local opts = {mode="screen",width=8100,margin=50,x=-650}
local w,x = R.TimeflowUnfolding.Resolve(opts,sw,sh,1.6)
Near(w*1.6,sw-100); Near(x,0)
opts.mode="custom"
w,x = R.TimeflowUnfolding.Resolve(opts,sw,sh,1.6)
Near(w*1.6,sw); Near(x,0)
d.reverse=true
d.left,d.right="screen:CENTER","screen:LEFT"
d.SetWidth("anchors")
assert(not d.fallback,d.fallback)
Near(d.resolved*d.scale,UIParent:GetWidth()/2-2*d.margin)
Near(d.center,-UIParent:GetWidth()/4)
d:Action("replay")
Step(.6)
assert(view:X(1)<view:X(0))
Icon(); CheckScale()
d.left="nonexistent"
d:Refresh()
assert(d.fallback)
d.reverse=false
d.SetWidth("standard")
d.controls.open:SetValue(740,true); d.controls.close:SetValue(680,true)
d:Action("replay")
Step(.37); Near(u.progress,22/60/.74)
Step(2.3)
assert(motion.Running(view.frame,"chronomancy-ready"))
d:Action("pause")
local age = view.effects[1].t
Step(.45); Near(view.effects[1].t,age)
d:Action("play")
Step(2.6)
assert(u.progress<1 and u.progress>.5 and u.target==0)
Step(.24)
assert(u.target==1 and u.progress>.4 and u.progress<1 and d.rails[1].entries[4].state=="riding")
Step(3.2)
assert(u.progress==0 and not motion.Running(view.frame,"chronomancy-flow"))
d:Action("pause")
local style = R.Timeflow.Style({theme="painted",unfolding={},reducedMotion=true})
view:SetStyle(style)
view:ChronomancyActivity(true)
assert(p.unfold.progress==1 and not motion.Running(view.frame,"chronomancy-flow"))
view:ChronomancyActivity(false)
assert(p.unfold.progress==0)
view:SetStyle(R.Timeflow.Style({theme="painted"}))
assert(not p.unfold and not p.lanes[1].ribbon.active)
d:Refresh()
d.controls.open:SetValue(520,true); d.controls.close:SetValue(420,true)
d.controls.actual:Click()
assert(d.actual)
d.SetWidth("wide")
d:Action("replay")
Step(2.67)
assert(studio.Page("Foundations"))
assert(not motion.Running(d.page,"timeflow-review"))
for _,rail in ipairs(d.rails) do
    assert(not motion.Running(rail.view) and not motion.Running(rail.view.frame))
end
assert(studio.Page("Timeflow"))
d:Action("show")
Step(8.8)
local travel = p.unfold.travel
Step(.6)
assert(p.unfold.progress==1 and p.unfold.travel>travel)
d:Action("replay"); Step(1.8); d:Action("pause")
for k,v in pairs(before) do assert(cfg.Get(k)==v,k) end
A_Print("DEVLAB Timeflow unfolding passed")
