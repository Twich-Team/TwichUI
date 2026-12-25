-- Synthetic provider and mover geometry only. No native anchor/combat claim.
local Fixture=assert(loadfile(TESTS.."test_auraweave_native.lua"))("fixture")
local checks=0
local function Dump(C)
    local out={}
    for _,scope in ipairs({"all","helpful","harmful","player"}) do
        for key in pairs(C.DEFAULTS) do
            if scope=="all" or C.SCOPED[key] then out[#out+1]=scope.."."..key.."="..tostring(C.Get(key,scope)) end
        end
    end
    table.sort(out)
    return table.concat(out,"\n")
end
local function check(v,message) checks=checks+1; assert(v,message) end
local function near(a,b,message) check(math.abs(a-b)<0.001,message) end
local c=Fixture({realAppearance=true})
local C,P=c.C,c.P
local manual=P.Resolve()
check(manual.manual and manual.label=="manual" and manual.width==240,"without providers manual fallback")
check(P.Fallback()=="requested-target-frame-unavailable","fallback reason is readable without native geometry")
local root=c.Frame("holder")
P.Place(root,240,1)
check(root.point[1]=="BOTTOM" and root.point[2]==c.UIParent and root.point[3]=="CENTER","independent manual baseline")

local eui=c.Frame("secure target"); eui.unit="target"; eui.width=280
local reads=0
function eui:GetWidth() assert(not c.combat,"no provider geometry in combat"); reads=reads+1; return self.width end
for _,name in ipairs({"SetSize","SetPoint","ClearAllPoints","SetScale","Show","Hide"}) do
    eui[name]=function() error("provider must never be mutated") end
end
c.R.TargetArtEllesmere={Find=function() return eui end}
local found=P.Resolve()
check(found.frame==eui and found.label=="ellesmere" and found.width==280,"reuse verified EUI adapter for late frame")
P.Place(root,280,1)
check(root.point[2]==eui and root.point[3]=="TOP","only independent root anchors above actual EUI target")
check(c.gauges["auraweave.movers"].read()==0,"mover constructed lazily")
C.Set("matchWidth",false); check(P.Resolve().width==240,"explicit width overrides provider")
C.Set("matchWidth",true); c.UIParent.scale=0.8; eui.scale=1.2; eui.width=200; C.Set("scale",150)
near(P.Resolve().width,200,"physical width matching accounts for all three scales")
C.Set("scale",100); c.UIParent.scale=1; eui.scale=1; eui.width=900
check(P.Resolve().width==240 and P.Fallback()=="provider-width-out-of-range","invalid match uses configured width explicitly")
eui.width={secret=true}
check(P.Resolve().manual,"secret provider geometry never enters width arithmetic")
eui.width=280; eui.forbidden=true
check(P.Resolve().manual,"forbidden provider falls back safely")
eui.forbidden=false
c.R.TargetArtEllesmere.Find=function() error("provider not ready") end
check(P.Resolve().manual,"rebuilding adapter cannot prevent independent fallback")

local blizzard=c.Frame("Blizzard target"); blizzard.unit="target"; blizzard.width=250
c.TargetFrame=blizzard
check(P.Resolve().label=="blizzard" and P.Resolve().frame==blizzard,"verified native target as optional fallback")
blizzard.unit="focus"; check(P.Resolve().manual,"never anchor to an unverified unit")
blizzard.unit={secret=true}; check(P.Resolve().manual,"secret unit attribute rejected")
blizzard.unit="target"; C.Set("anchor","ellesmere")
check(P.Resolve().manual,"explicit missing EUI choice remains manual rather than switching providers")
c.R.TargetArtEllesmere.Find=function() return eui end
C.Set("anchor","auto"); C.Set("scale",100); P.Resolve()
c.R.enabled=true; P.Refresh(); c.Flush()
local previous=root.placements
c.combat=true; local before=reads
C.Set("x",14); C.Set("y",20); P.Place(root,280,1)
P.Resolve(); c.Flush()
check(reads==before and root.placements==previous,"combat neither reads provider geometry nor writes anchors")
c.combat=false; c.Fire("PLAYER_REGEN_ENABLED")
check(root.placements==previous+1 and root.point[4]==14 and root.point[5]==20,"combat placement flushes once")
c.Fire("PLAYER_REGEN_ENABLED"); check(root.placements==previous+1,"no repeated position flush")
check(c.scopes["auraweave.position"]>0,"position uses declared perf scope")

local settings={shown=true,suspended=false,restores=0}
c.R.SettingsUI={ IsShown=function() return settings.shown end,
    SuspendForPlacement=function(on) settings.suspended=on; if not on then settings.restores=settings.restores+1 end end }
check(P.Edit() and settings.suspended,"placement uses existing settings suspend API")
local mover
for _,f in ipairs(c.frames) do if f.scripts.OnKeyDown and f.scripts.OnDragStop then mover=f end end
check(mover and mover.shown,"owned mover shown")
check(c.gauges["auraweave.movers"].read()==1,"one owned mover gauge")
local samples=0
for _,f in ipairs(c.frames) do
    if f.kind=="StatusBar" and f.parent and f.parent.parent==mover then
        samples=samples+1
        check(f.texture:find("media\\auraweave\\fill\\living_ink.tga",1,true) and f.value>0 and f.value<1,"shared original ink on explicit static examples")
    end
end
check(samples==6,"six bounded mock bars, not a plain placeholder")
local initialAnchor,initialX=C.Get("anchor"),C.Get("x")
mover.centerX,mover.centerY=880,600
mover.scripts.OnDragStop(mover)
check(C.Get("anchor")==initialAnchor and C.Get("x")==initialX,"drag stages candidate without persisting")
P.Finish(false)
check(C.Get("anchor")==initialAnchor and not mover.shown and not settings.suspended,"cancel leaves exact config and restores settings")
P.Edit(); mover.centerX,mover.centerY=880,600; mover.scripts.OnDragStop(mover); P.Finish(true); c.Flush()
check(C.Get("anchor")=="manual" and C.Get("x")==80,"finish saves manual placement through config setters")
near(C.Get("y"),90,"upward mover saves baseline rather than its rectangle center")
check(C.CanUndo(),"move participates in existing module history")
C.Undo(); c.Flush(); check(C.Get("anchor")==initialAnchor and C.Get("x")==initialX,"one undo restores whole move transaction")

local frameCount=#c.frames
for _=1,20 do P.Edit(); P.Finish(false) end
check(#c.frames==frameCount,"reopening placement reuses mover and all six samples")
P.Edit(); c.combat=true; c.Fire("PLAYER_REGEN_DISABLED")
check(not mover.shown and not settings.suspended,"combat cancels simulated placement and restores shell")
local ok,reason=P.Edit(); check(not ok and reason:find("combat"),"cannot enter mover in combat")
c.combat=false
check(c.EventRegistry.callbacks["EditMode.Enter"] and c.EventRegistry.callbacks["EditMode.Exit"],"verified native Edit Mode lifecycle registered")
c.EventRegistry.callbacks["EditMode.Enter"].fn(); check(mover.shown,"existing Edit Mode opens same mover")
c.EventRegistry.callbacks["EditMode.Exit"].fn(); check(not mover.shown,"existing Edit Mode closes same mover")
c.R.enabled=false; P.Refresh()
check(not c.EventRegistry.callbacks["EditMode.Enter"] and not c.EventRegistry.callbacks["EditMode.Exit"],"disable unregisters owned edit callbacks")
check(settings.restores>=3,"placement handoff returned to settings")
check(#c.errors==0,"provider fallbacks and mover never fault native integration")
local function Draft()
    local t=Fixture({realAppearance=true})
    local view={suspended=false}
    t.R.SettingsUI={IsShown=function() return true end,SuspendForPlacement=function(on) view.suspended=on end}
    t.P.Edit()
    local move
    for _,f in ipairs(t.frames) do if f.scripts.OnKeyDown and f.scripts.OnDragStop then move=f end end
    move.centerX,move.centerY=900,650; move.scripts.OnDragStop(move)
    return t,move,view
end
for _,kind in ipairs({"switch","duplicate"}) do
    local t,move,view=Draft()
    t.ChangeProfile(kind)
    local before=Dump(t.C)
    check(not move.shown and not view.suspended,kind.." cancels placement and returns to settings")
    t.P.Finish(true); t.Flush()
    check(Dump(t.C)==before,kind.." draft cannot write into new profile")
end
local stale,move,view=Draft()
stale.profileGeneration=stale.profileGeneration+1 -- defend even before notification is delivered
local before=Dump(stale.C)
stale.P.Finish(true); stale.Flush()
check(Dump(stale.C)==before and not move.shown and not view.suspended,"generation mismatch rejects stale save independently of callbacks")
local groups=Fixture({realAppearance=true})
groups.C.Set("height",30,"harmful"); groups.C.Set("spacing",4,"harmful")
groups.C.Set("height",20,"helpful"); groups.C.Set("spacing",1,"helpful"); groups.C.Set("groupSpacing",7,"helpful")
groups.C.Set("harmfulLimit",2); groups.C.Set("helpfulLimit",1)
check(groups.P.Edit(),"configured placement samples open")
local grouped
for _,f in ipairs(groups.frames) do if f.scripts.OnKeyDown and f.scripts.OnDragStop then grouped=f end end
local sampleFrames={}
for _,f in ipairs(groups.frames) do
    if f.kind=="StatusBar" and f.parent and f.parent.parent==grouped then sampleFrames[#sampleFrames+1]=f.parent end
end
check(#sampleFrames==3 and grouped.height==91,"mover footprint uses configured enabled group counts/height/spacing")
check(sampleFrames[3].point[5]==71,"helpful group gap replaces trailing harmful spacing")
check(#groups.animationGroups==0 and not grouped.scripts.OnUpdate,"mover has zero decorative animation/update work")
groups.P.Finish(false); groups.C.Set("helpful",false); groups.P.Edit()
check(grouped.height==64 and not sampleFrames[3].shown,"disabled helpful samples are hidden, cached frames reused")
groups.P.Finish(false); groups.C.Set("harmful",false); groups.P.Edit()
check(grouped.height==18 and not sampleFrames[1].shown and not sampleFrames[2].shown,"both groups disabled leave no fake aura samples")
groups.P.Finish(false); groups.C.Set("harmful",true); groups.C.Set("helpful",true); groups.C.Set("harmfulLimit",12); groups.C.Set("helpfulLimit",12)
groups.P.Edit()
local count=0
for _,f in ipairs(groups.frames) do if f.kind=="StatusBar" and f.parent and f.parent.parent==grouped then count=count+1 end end
check(count==6,"maximum group limits keep schematic bounded to six configured examples")
groups.P.Finish(false)
local nudge=Fixture({realAppearance=true}); nudge.C.Set("anchor","manual")
check(nudge.P.Edit(),"keyboard mover opens")
local keyboard
for _,f in ipairs(nudge.frames) do if f.scripts.OnKeyDown and f.scripts.OnDragStop then keyboard=f end end
keyboard.centerX,keyboard.centerY=880,600; keyboard.scripts.OnDragStop(keyboard)
local original=Dump(nudge.C)
keyboard.scripts.OnKeyDown(keyboard,"RIGHT"); keyboard.scripts.OnKeyDown(keyboard,"UP")
check(Dump(nudge.C)==original,"keyboard nudges stage without persistence")
keyboard.scripts.OnKeyDown(keyboard,"ESCAPE")
check(Dump(nudge.C)==original and not keyboard.shown,"Escape cancels staged nudges")
nudge.P.Edit(); keyboard.centerX,keyboard.centerY=880,600; keyboard.scripts.OnDragStop(keyboard)
keyboard.scripts.OnKeyDown(keyboard,"RIGHT")
nudge.IsShiftKeyDown=function() return true end
keyboard.scripts.OnKeyDown(keyboard,"UP"); keyboard.scripts.OnKeyDown(keyboard,"ENTER"); nudge.Flush()
check(nudge.C.Get("x")==81 and nudge.C.Get("y")==100,"one-pixel and Shift ten-pixel nudges save configured coordinates")
check(nudge.C.Undo() and Dump(nudge.C)==original,"keyboard placement save is one undo action")
nudge.P.Edit(); keyboard.centerX,keyboard.centerY=890,610; keyboard.scripts.OnDragStop(keyboard)
keyboard.scripts.OnMouseUp(keyboard,"RightButton"); nudge.Flush()
check(not keyboard.shown and nudge.C.Get("x")==90,"right-click saves the staged mover")
for _,kind in ipairs({"future","held"}) do
    local readonly=Fixture({realAppearance=true})
    if kind=="future" then readonly.TwichUIDB.ui.auraweave={version=readonly.C.VERSION+1,x=123}
    else readonly.R.Persist={IsHeld=function() return true end} end
    local frames=#readonly.frames
    local ok,reason=readonly.P.Edit()
    check(not ok and reason:find("read%-only") and #readonly.frames==frames,kind.." profile cannot construct or enter placement")
end
print("PASSED: Auraweave position, "..checks.." checks (simulated geometry, not live EUI validation)")
