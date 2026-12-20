-- Unit evidence only. Real settings primitives and binder, synthetic native frame stand-ins.
dofile(TESTS.."harness.lua")
local c=MakeClient("Preview",{"!!!TwichUI"})
c.TwichUIDB={ui={},modules={}}
local made,objects=0,{}
local function Fake(kind,parent,template)
    made=made+1
    local f={kind=kind,parent=parent,scripts={},hooks={},shown=true,w=0,h=0,value=0,min=0,max=1,text="",alpha=1,points={},enabled=true}
    objects[#objects+1]=f
    function f:Fire(name,...)
        if self.scripts[name] then self.scripts[name](self,...) end
        for _,fn in ipairs(self.hooks[name] or {}) do fn(self,...) end
    end
    local methods={
        SetScript=function(s,n,fn) s.scripts[n]=fn; s.hooks[n]=nil end,
        GetScript=function(s,n) return s.scripts[n] end,
        HookScript=function(s,n,fn) s.hooks[n]=s.hooks[n] or {}; table.insert(s.hooks[n],fn) end,
        SetSize=function(s,w,h) s.w,s.h=w,h end,
        SetWidth=function(s,w) s.w=w end,SetHeight=function(s,h) s.h=h end,
        GetWidth=function(s) return s.w>0 and s.w or (s.parent and s.parent:GetWidth() or 640) end,
        GetHeight=function(s) return s.h end,
        SetPoint=function(s,...) s.points[#s.points+1]={...} end,ClearAllPoints=function(s) s.points={} end,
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
        if key:find("^Set") or key:find("^Enable") or key:find("^Register") or key:find("^Unregister") or key=="HighlightText" then return function() end end
    end})
end
c.CreateFrame=function(kind,_,parent,template) return Fake(kind,parent,template) end
c.UIParent=Fake("Frame"); c.UIParent:SetSize(1920,1080)
c.GameTooltip=Fake("Tooltip")
c.STANDARD_TEXT_FONT="Fonts\\FRIZQT__.TTF"
local function Load(path) local fn=assert(loadfile(path)); setfenv(fn,c); fn() end
for _,path in ipairs({"chronicle/Style.lua","Look.lua","FrameLook.lua","CraftLook.lua","auraweave/Config.lua","auraweave/Appearance.lua"}) do Load(ROOT..path) end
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
local before=C.Export()
local selected
local preview=P.Create(c.UIParent,function(part) selected=part end)
local function Tick() local fn=preview:GetScript("OnUpdate"); if fn then fn(preview,.06) end end
Tick()
Check(#preview.rows==6 and P.PooledRows()==6,"fixed pool uses actual appearance binder")
Check(preview:GetScript("OnUpdate")==nil,"idle sample has no update handler")
preview.rows[1].hits.icon:Fire("OnClick"); Tick(); Check(selected=="icon","icon selects inspector")
preview.rows[1].hits.time:Fire("OnClick"); Tick(); Check(selected=="text","duration selects text inspector")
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
local steady=made
for _=1,30 do preview:Invalidate(); Tick() end
Check(made==steady,"repeated redraw creates no frames")
preview:Hide(); Check(not preview:GetScript("OnUpdate") and not preview.model.playing,"hide cancels work")
preview:Invalidate(); Check(not preview:GetScript("OnUpdate"),"hidden invalidation cannot restart updater")
-- Actual Studio and Profiles construction: backdrop and real control contracts, not no-op widget stubs.
local host=S.Frame(); host:Show(); host.preview:Invalidate()
if host.preview:GetScript("OnUpdate") then host.preview:GetScript("OnUpdate")(host.preview,.06) end
local profiles=S.ProfilesFrame(); profiles:Show()
Check(profiles.apply and not profiles.apply.enabled,"profile build starts with no armed import")
local export=C.Export()
Check(S.ReviewImport(export) and profiles.importSample.shown,"validated import has a visual dry preview")
Check(C.Export()==export,"dry preview never writes configuration")
profiles.input:SetText("bad import"); Check(not profiles.apply.enabled and not profiles.importSample.shown,"editing text invalidates prepared preview")
S.ReviewImport(export); profiles:Hide(); Check(not S.ApplyImport(),"hiding clears staged import")
host:Hide(); S.Stop()
Check(not host.preview:GetScript("OnUpdate"),"Studio hide stops owned preview")
local position=S.PositionFrame(); position:Show()
Check(not position:GetScript("OnUpdate") and position.caption.text:find("Schematic",1,true),"position schematic is static and labeled")
C.Set("grow","down"); C.Set("x",4096); C.Set("y",-4096); FlushTimers()
Check(position.caption.text:find("4096",1,true) and position.caption.text:find("down",1,true),"schematic labels precise values while fitting extreme offsets")
position:Hide()
local beforeReplay=C.Export()
preview:Show(); preview.model:Replay(true); preview:Invalidate(); for _=1,100 do Tick() end
preview:Hide(); Check(C.Export()==beforeReplay,"all sample playback remains isolated from persistence")
Check(before~=C.Export(),"fixture settings changes actually exercised binder invalidation")
print("PASSED Auraweave preview: "..checks.." checks")
