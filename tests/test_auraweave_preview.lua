-- Unit evidence only. Real settings primitives and binder, synthetic native frame stand-ins.
dofile(TESTS.."harness.lua")
local c=MakeClient("Preview",{"!!!TwichUI"})
c.TwichUIDB={ui={},modules={}}
local made,objects=0,{}
local function Noop() end
local function Fake(kind,parent,template)
    made=made+1
    local f={kind=kind,parent=parent,scripts={},hooks={},shown=true,w=0,h=0,value=0,min=0,max=1,text="",alpha=1,points={},enabled=true}
    objects[#objects+1]=f
    function f:Fire(name,...)
        if self.scripts[name] then self.scripts[name](self,...) end
        local hooks=self.hooks[name]
        if hooks then for _,fn in ipairs(hooks) do fn(self,...) end end
    end
    local methods={
        SetScript=function(s,n,fn) s.scripts[n]=fn; s.hooks[n]=nil end,
        GetScript=function(s,n) return s.scripts[n] end,
        HookScript=function(s,n,fn) s.hooks[n]=s.hooks[n] or {}; table.insert(s.hooks[n],fn) end,
        SetSize=function(s,w,h) s.w,s.h=w,h end,
        SetWidth=function(s,w) s.w=w end,SetHeight=function(s,h) s.h=h end,
        GetWidth=function(s) return s.w>0 and s.w or (s.parent and s.parent:GetWidth() or 640) end,
        GetHeight=function(s) return s.h end,
        SetPoint=function(s,...)
            s.pointPool=s.pointPool or {}; local i=#s.points+1
            local point=s.pointPool[i] or {}; s.pointPool[i]=point
            for k=1,select("#",...) do point[k]=select(k,...) end
            for k=select("#",...)+1,#point do point[k]=nil end
            s.points[i]=point
        end,
        ClearAllPoints=function(s) for i=#s.points,1,-1 do s.points[i]=nil end end,
        GetPoint=function(s,i) local point=s.points[i or 1]; if point then return unpack(point) end end,
        SetParent=function(s,p) s.parent=p end,GetParent=function(s) return s.parent end,
        Show=function(s) if not s.shown then s.shown=true; s:Fire("OnShow") end end,
        Hide=function(s) if s.shown then s.shown=false; s:Fire("OnHide") end end,
        SetShown=function(s,v) if v then s:Show() else s:Hide() end end,
        IsShown=function(s) return s.shown end,
        IsVisible=function(s) if not s.shown then return false end return not s.parent or s.parent:IsVisible() end,
        SetText=function(s,v) s.text=tostring(v or ""); if s.kind=="EditBox" then s:Fire("OnTextChanged") end end,
        GetText=function(s) return s.text end,
        GetStringWidth=function(s) return #s.text*6 end,
        GetStringHeight=function(s) return math.max(12,math.ceil(#s.text/80)*12) end,
        GetFont=function() return "Fonts\\FRIZQT__.TTF",12,"" end,SetFont=function() return true end,
        GetFrameLevel=function(s) return s.level or 1 end,SetFrameLevel=function(s,v) s.level=v end,
        GetEffectiveScale=function() return 1 end,GetScale=function(s) return s.scale or 1 end,SetScale=function(s,v) s.scale=v end,
        SetTextColor=function(s,r,g,b,a) s.colorR,s.colorG,s.colorB,s.colorA=r,g,b,a end,
        SetAlpha=function(s,v) s.alpha=v end,GetAlpha=function(s) return s.alpha end,
        SetEnabled=function(s,v) s.enabled=v end,IsEnabled=function(s) return s.enabled end,
        IsMouseOver=function() return false end,HasFocus=function(s) return s.focus==true end,
        SetFocus=function(s) s.focus=true end,ClearFocus=function(s) s.focus=false end,
        SetMinMaxValues=function(s,a,b) s.min,s.max=a,b end,
        SetValue=function(s,v) local value=math.max(s.min,math.min(s.max,v)); if value~=s.value then s.value=value; s:Fire("OnValueChanged",value) end end,
        GetValue=function(s) return s.value end,
        GetThumbTexture=function(s) s.thumb=s.thumb or Fake("Texture",s); return s.thumb end,
        CreateTexture=function(s) return Fake("Texture",s) end,CreateFontString=function(s) return Fake("FontString",s) end,
        CreateLine=function(s) return Fake("Line",s) end,
        SetTexture=function(s,v) s.texture=v; return true end,
        SetStatusBarTexture=function(s,v) s.fill=v end,
        SetScrollChild=function(s,v) s.child=v end,SetVerticalScroll=function(s,v) s.scroll=v end,GetVerticalScroll=function(s) return s.scroll or 0 end,
    }
    local backdrop=template and template:find("BackdropTemplate",1,true)
    return setmetatable(f,{__index=function(_,key)
        if methods[key] then return methods[key] end
        if key:find("^SetBackdrop") and not backdrop then return nil end
        if key:find("^Set") or key:find("^Enable") or key:find("^Register") or key:find("^Unregister") or key=="HighlightText" then return Noop end
    end})
end
c.CreateFrame=function(kind,_,parent,template) return Fake(kind,parent,template) end
c.UIParent=Fake("Frame"); c.UIParent:SetSize(1920,1080)
c.GameTooltip=Fake("Tooltip")
c.STANDARD_TEXT_FONT="Fonts\\FRIZQT__.TTF"
local function Load(path) local fn=assert(loadfile(path)); setfenv(fn,c); fn() end
for _,path in ipairs({"chronicle/Style.lua","Look.lua","FrameLook.lua","CraftLook.lua","auraweave/Config.lua","auraweave/Media.lua","auraweave/Effects.lua","auraweave/Appearance.lua"}) do Load(ROOT..path) end
for _,path in ipairs({"Kit.lua","Widgets.lua","Material.lua","Craft.lua","Design.lua"}) do Load(REPO.."TwichUI_Settings/"..path) end
local R=c.TwichUI
local gauge=R.Perf.Gauge
R.Perf.Gauge=function(id,spec)
    assert(type(spec)=="table" and type(spec.read)=="function" and spec.kind=="pool","actual Perf.Gauge spec signature")
    return gauge(id,spec)
end
Load(REPO.."TwichUI_Settings/pages/AuraweavePreview.lua")
Load(REPO.."TwichUI_Settings/pages/AuraweaveStudio.lua")
local P,C,S=R.AuraweavePreview,R.AuraweaveConfig,R.AuraweaveStudio
local checks=0
local function Check(value,message) checks=checks+1; assert(value,message) end
local m=P.New()
Check(m.count==3 and m.elapsed==0 and not m.playing,"opening preview never starts background work")
Check(not m:Scenario("bad") and not m:Scrub(0/0) and not m:Count(math.huge),"bounded synthetic inputs")
for _,scenario in ipairs({"enemy","friendly","demo"}) do
    Check(m:Scenario(scenario),"valid scenario")
    for _,row in ipairs(m:Rows()) do
        Check(scenario=="demo" or row.polarity==(scenario=="enemy" and "harmful" or "helpful"),"plausible scenario polarity")
        Check(row.fraction>=0 and row.fraction<=1,"safe synthetic remaining fill")
    end
end
m:Scenario("enemy"); local first=m:Rows()[1].name
m:Scrub(19); local current=m:Rows()[1].name
Check(current~=first,"expiry replaces/reorders sample effects")
m:Event("refresh"); Check(m:Rows()[1].fraction==1 and m:Rows()[1].name==current,"refresh restores current simulated effect's duration")
m:Event("stacks"); Check(m:Rows()[1].stacks==2,"stack event")
m:Count(99); Check(#m:Rows()==6,"six-row hard pool limit")
m:Replay(true); m:Advance(100); Check(not m.playing and m.elapsed==P.LENGTH,"replay is bounded and stops")
-- The synthetic model owns exactly six reusable sample records. Allocation
-- sampling controls GC only in this unit test; no production instrumentation.
local buffer=m:Rows(); local slots={}
for i,row in ipairs(buffer) do slots[i]=row end
m:Replay(true); m:Count(6); m:Rows()
for i,row in ipairs(m:Rows()) do slots[i]=row end
collectgarbage("collect"); collectgarbage("stop")
local modelBefore=collectgarbage("count")
for _=1,1000 do m:Advance(.001); m:Rows() end
local modelBytes=(collectgarbage("count")-modelBefore)*1024
collectgarbage("restart")
Check(m:Rows()==buffer,"sample model reuses list identity")
for i,row in ipairs(m:Rows()) do Check(row==slots[i],"sample model reuses slot "..i) end
Check(modelBytes<1024,"steady synthetic rows must not allocate recurring tables")
local before=C.Export()
local selected
local preview=P.Create(c.UIParent,function(part) selected=part end)
local function Tick() local fn=preview:GetScript("OnUpdate"); if fn then fn(preview,.06) end end
Tick()
Check(#preview.rows==6 and P.PooledRows()==6,"fixed pool uses actual appearance binder")
Check(preview:GetScript("OnUpdate")==nil,"idle sample has no update handler")
preview.rows[1].hits.icon:Fire("OnClick"); Tick(); Check(selected=="icon","icon selects inspector")
preview.rows[1].hits.time:Fire("OnClick"); Tick(); Check(selected=="duration","duration selects its independent inspector")
preview.rows[1].hits.fill:Fire("OnClick"); Tick(); Check(selected=="fill","fill selects inspector")
preview.play:Fire("OnClick"); for _=1,10 do Tick() end
Check(preview.model.elapsed>0 and preview:GetScript("OnUpdate"),"explicit play runs synthetic drain")
preview.play:Fire("OnClick"); Tick(); Check(preview:GetScript("OnUpdate")==nil,"pause removes update handler")
local row=preview.rows[1]
C.Set("width",100); C.Set("matchWidth",false); C.Set("height",14); C.Set("fontSize",18); C.Set("iconSide","right")
preview:Invalidate(); Tick()
local geometry=R.AuraweaveAppearance.Layout(100,C.Snapshot("harmful"))
Check(row.hits.icon.points[1][2]==geometry.zones.icon.x,"right icon hit target uses shared layout")
Check(row.hits.time.w==geometry.zones.time.w,"duration hit target uses fitted native text slot")
C.Set("icon",false); preview:Invalidate(); Tick(); Check(not row.hits.icon.shown,"hidden elements have no stale hit targets")
C.Set("reducedMotion",true); preview:Invalidate(); Tick(); Check(row.regions.bar.alpha==1,"module reduced motion stops decorative pulse")
C.Set("reducedMotion",false); c.TwichUIDB.ui.reduceSettingsMotion=true
preview:Invalidate(); Tick(); Check(row.regions.bar.alpha==1,"global settings reduced motion also stops decorative pulse")
-- Preview low-time interpolation mirrors the configured native color-curve
-- endpoints, using known synthetic seconds only. Saved colors are ARGB.
C.Set("fontColor","FF204060"); C.Set("durationStyle",true); C.Set("durationFontColor","80402010")
C.Set("lowTimeColor","FFC08040"); C.Set("warningSeconds",4); C.Set("lowTimeColorEnabled",true)
preview.model:Scenario("enemy"); preview.model:Count(1); preview.model:Scrub(16); preview:Invalidate(); Tick()
local timeRegion=preview.rows[1].regions.time
Check(math.abs(timeRegion.colorR-128/255)<1e-8 and math.abs(timeRegion.colorA-191.5/255)<1e-8,
    "half-threshold preview interpolates independent duration ARGB and alpha")
C.Set("warningSeconds",0); preview:Invalidate(); Tick()
Check(math.abs(timeRegion.colorR-64/255)<1e-8 and math.abs(timeRegion.colorA-128/255)<1e-8,
    "zero threshold restores independent base duration color")
C.Set("warningSeconds",4); C.Set("durationStyle",false); preview.model:Scrub(14); preview:Invalidate(); Tick()
Check(math.abs(timeRegion.colorR-32/255)<1e-8 and timeRegion.colorA==1,
    "threshold endpoint inherits shared typography when independent style is off")
for _,key in ipairs({"fontColor","durationStyle","durationFontColor","lowTimeColor","warningSeconds","lowTimeColorEnabled"}) do C.Set(key,C.DEFAULTS[key]) end
-- Measure the real preview hot path with the existing local frame stand-ins.
-- Stand-ins reuse point records and no-op methods so their bookkeeping does not
-- manufacture per-tick allocation. Timing strings may allocate; style/layout and
-- sample table allocations may not recur after warm-up.
local E=R.AuraweaveEffects
local updates,stops,applies,snapshots,layouts=0,0,0,0,0
local originalUpdate,originalStop,originalApply=E.Update,E.Stop,E.Apply
local originalSnapshot,originalLayout=C.Snapshot,R.AuraweaveAppearance.Layout
E.Update=function(...) updates=updates+1; return originalUpdate(...) end
E.Stop=function(...) stops=stops+1; return originalStop(...) end
E.Apply=function(...) applies=applies+1; return originalApply(...) end
C.Snapshot=function(...) snapshots=snapshots+1; return originalSnapshot(...) end
R.AuraweaveAppearance.Layout=function(...) layouts=layouts+1; return originalLayout(...) end
local function Begin(mode,localReduced,globalReduced,count)
    c.TwichUIDB.ui.reduceSettingsMotion=globalReduced
    C.Set("motion",mode); C.Set("reducedMotion",localReduced); C.Set("motionIntensity",35)
    preview.model:Scenario("enemy"); preview.model:Count(count or 6); preview.model:Replay(true)
    preview:Invalidate(); Tick()
end
for _,choice in ipairs({{"static",false,false},{"enhanced",true,false},{"enhanced",false,true}}) do
    Begin(choice[1],choice[2],choice[3],3)
    local u,st,a=updates,stops,applies
    for _=1,25 do Tick() end
    Check(updates==u and stops==st and applies==a,("steady %s/local=%s/global=%s has zero decorative work (update=%d stop=%d apply=%d)"):format(choice[1],tostring(choice[2]),tostring(choice[3]),updates-u,stops-st,applies-a))
    Check(preview.model.elapsed>0,"static sample countdown can still play independently")
end
Begin("enhanced",false,false)
local allocated,ss,ll,aa=made,snapshots,layouts,applies
collectgarbage("collect"); collectgarbage("stop")
local playBefore=collectgarbage("count")
for _=1,60 do Tick() end
local playBytes=(collectgarbage("count")-playBefore)*1024
collectgarbage("restart")
Check(updates>0,"Enhanced preview actually updates supplied effects")
Check(made==allocated,"steady playback allocates no frames/textures/fontstrings")
Check(snapshots==ss and layouts==ll and applies==aa,"steady playback reuses styles/layout without whole-binder redraw")
Check(playBytes<32768,("warmed playback allocation stays within bounded timing-string budget: %.0f B"):format(playBytes))
local layerCount=0
for _,sample in ipairs(preview.rows) do
    Check(sample.regions.fx and #sample.regions.fx.layers<=3,"at most three decorative textures per sample")
    layerCount=layerCount+#sample.regions.fx.layers
end
Check(layerCount<=18,"six-row decorative region cap")
preview:Hide()
local stopped=updates+stops+applies
for _=1,10 do Tick() end
preview:Invalidate()
Check(updates+stops+applies==stopped and not preview:GetScript("OnUpdate"),"hidden invalidation/ticks cannot restart effect work")
E.Update,E.Stop,E.Apply=originalUpdate,originalStop,originalApply
C.Snapshot,R.AuraweaveAppearance.Layout=originalSnapshot,originalLayout
preview:Show(); preview.model:Replay(false); preview:Invalidate()
print(("Auraweave allocation (unit stand-ins): model=%.0f B/1000 steps; playback=%.0f B/60 ticks"):format(modelBytes,playBytes))
local steady=made
for _=1,30 do preview:Invalidate(); Tick() end
Check(made==steady,"repeated redraw creates no frames")
preview:Hide(); Check(not preview:GetScript("OnUpdate") and not preview.model.playing,"hide cancels work")
preview:Invalidate(); Check(not preview:GetScript("OnUpdate"),"hidden invalidation cannot restart updater")
-- Actual Studio and Profiles construction: backdrop and real control contracts, not no-op widget stubs.
local host=S.Frame(); host:Show(); host.preview:Invalidate()
if host.preview:GetScript("OnUpdate") then host.preview:GetScript("OnUpdate")(host.preview,.06) end
local selectionConfig=C.Export()
for _,part in ipairs({"bars","background","fill","icon","name","duration","stacks","border","motion"}) do
    host.parts[part]:Fire("OnClick")
    Check(S.Part()==part,"visible selector reaches "..part)
end
Check(C.Export()==selectionConfig,"all selectors preserve saved appearance")
host.keyboard:SetText("duration"); host.keyboard:Fire("OnEnterPressed")
Check(S.Part()=="duration","typed keyboard alternative selects independent duration")
host.keyboard:Fire("OnTabPressed"); Check(S.Part()=="stacks","Tab moves to next inspector")
host.keyboard:Fire("OnKeyDown","UP"); Check(S.Part()=="duration","arrow keys cycle inspector selection")
local control=S.RevealSetting("auraweaveDurationFontFamily")
Check(control and control.shown and S.Part()=="duration","registered search target reveals real hosted control")
C.Set("icon",false); host.preview:Invalidate()
host.parts.icon:Fire("OnClick")
Check(S.Part()=="icon" and not host.preview.rows[1].hits.icon.shown,"keyboard-friendly selector recovers a hidden icon")
C.Set("icon",true); host.preview:Invalidate()
host:SetWidth(940); host:Fire("OnSizeChanged")
Check(host.inspector.points[1][4]>0 and host.inspector.points[1][5]==0,"wide inspector is beside preview")
host:SetWidth(700); host:Fire("OnSizeChanged")
Check(host.inspector.points[1][4]==0 and host.inspector.points[1][5]<0,"narrow inspector is below preview")
Check(S.Frame()==host,"Studio reuses its existing editor and callbacks")
local profiles=S.ProfilesFrame(); profiles:Show()
Check(profiles.apply and not profiles.apply.enabled,"profile build starts with no armed import")
local export=C.Export()
Check(S.ReviewImport(export) and profiles.importSample.shown,"validated import has a visual dry preview")
Check(C.Export()==export,"dry preview never writes configuration")
local heldStore=c.TwichUIDB.ui.auraweave
local heldVersion=heldStore.version
heldStore.version=C.VERSION+1; S.RefreshProfiles()
Check(not profiles.export.enabled and not profiles.review.enabled and not profiles.apply.enabled,"held schema disables export/review/apply")
Check(profiles.summary.text:find("Read%-only") and not S.ApplyImport(),"held profile clears armed import and explains refusal")
heldStore.version=heldVersion; S.RefreshProfiles()
Check(profiles.export.enabled,"export returns after schema hold is lifted")
profiles.input:SetText("bad import"); Check(not profiles.apply.enabled and not profiles.importSample.shown,"editing text invalidates prepared preview")
S.ReviewImport(export); profiles:Hide(); Check(not S.ApplyImport(),"hiding clears staged import")
host:Hide(); S.Stop()
Check(not host.preview:GetScript("OnUpdate"),"Studio hide stops owned preview")
local position=S.PositionFrame(); position:Show()
Check(not position:GetScript("OnUpdate") and position.caption.text:lower():find("schematic",1,true),"position schematic is static and labeled")
C.Set("grow","down"); C.Set("x",4096); C.Set("y",-4096); FlushTimers()
Check(position.caption.text:find("4096",1,true) and position.caption.text:find("down",1,true),"schematic labels precise values while fitting extreme offsets")
position:Hide()
local beforeReplay=C.Export()
preview:Show(); preview.model:Replay(true); preview:Invalidate(); for _=1,100 do Tick() end
preview:Hide(); Check(C.Export()==beforeReplay,"all sample playback remains isolated from persistence")
Check(before~=C.Export(),"fixture settings changes actually exercised binder invalidation")
-- Every page's master switch must honor semantic read-only protection, even
-- if a stale callback is invoked after a profile becomes held.
local auras=S.AurasFrame()
local masterPages={host,auras,position,profiles}
local enabledBefore=R:Enabled("auraweave")
host.master:Refresh(); host.master.enable:Fire("OnClick"); host.master:Refresh()
Check(R:Enabled("auraweave")~=enabledBefore,"editable master uses the existing module switch")
host.master.enable:Fire("OnClick"); host.master:Refresh()
Check(R:Enabled("auraweave")==enabledBefore,"editable master toggle restores original module state")
local versionBefore=c.TwichUIDB.ui.auraweave.version
local persistBefore=R.Persist
for _,hold in ipairs({"future","persist"}) do
    if hold=="future" then c.TwichUIDB.ui.auraweave.version=C.VERSION+1
    else R.Persist={IsHeld=function() return true end} end
    for _,page in ipairs(masterPages) do
        page.master:Refresh()
        Check(not page.master.enable.enabled,"all four masters visibly disabled for "..hold)
        page.master.enable:SetActive(true); page.master.enable:SetEnabled(true) -- stale presentation cannot bypass policy
        page.master.enable:Fire("OnClick")
        Check(R:Enabled("auraweave")==enabledBefore,"stale master callback cannot change module for "..hold)
    end
    c.TwichUIDB.ui.auraweave.version=versionBefore; R.Persist=persistBefore
end
for _,page in ipairs(masterPages) do page.master:Refresh(); Check(page.master.enable.enabled,"master recovers after hold") end
-- Explicit zoom is never silently rescaled. A compact view discloses when
-- its known sample extents exceed Fit, while Fit shows the complete sample.
local compact=P.Create(c.UIParent,nil,{canvasOnly=true})
compact:SetSize(644,150)
-- This stand-in does not solve anchors; give the owned canvas its anchored size.
compact.canvas:SetSize(644,150)
compact.model:Scenario("demo"); compact.model:Count(6); compact.model:Replay(false)
compact:SetZoom(1); compact:Invalidate()
Check(compact.scene:GetScale()==1,"compact actual-size preview remains exactly one")
Check(compact.caption:GetText():find("cropped view; choose Fit",1,true)~=nil,
    "six-row compact zoom discloses its cropped view")
Check(compact.caption:GetText():find("SIMULATED",1,true)~=nil,"zoom hint preserves simulated label")
local cropRegions=made
compact:SetZoom("fit")
Check(not compact.caption:GetText():find("cropped view",1,true),"Fit clears cropped-view hint")
Check(compact.scene:GetScale()<1,"Fit actually fits a compact six-row scene")
compact.canvas:SetSize(1000,900); compact:SetZoom(1); compact:Invalidate()
Check(compact.scene:GetScale()==1 and not compact.caption:GetText():find("cropped view",1,true),
    "roomy actual-size scene needs no crop hint")
Check(made==cropRegions,"zoom/resize disclosure allocates no regions")
compact:Hide()
print("PASSED Auraweave preview: "..checks.." checks")
