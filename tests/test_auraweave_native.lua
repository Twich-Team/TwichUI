-- Public native boundary fixture, NOT a Forever client or a combat/taint proof.
-- It makes every aura/button getter and post-initializer write fail. The fixture
-- alone supplies synthetic native updates; addon code receives no aura values.
local fixtureOnly = ... == "fixture"
local function Fixture(options)
    options = options or {}
    local c = { events = {}, timers = {}, scopes = {}, gauges = {}, frames = {}, buttons = {}, errors = {}, creates = 0,
        combat = false, animations = {}, animationGroups = {}, formatters = {}, colorCurves = {}, textureLookups = 0, durationOptionCalls = 0, durationBareCalls = 0 }
    setmetatable(c, { __index = _G }); c._G = c
    local function noop() end
    local function Sealed(object)
        while object do
            if rawget(object,"sealed") then return true end
            object=rawget(object,"parent")
        end
        return false
    end
    local function Mutable(object) assert(not Sealed(object),"forbidden post-initializer region/animation mutation") end
    local function frame(kind)
        local f = { kind = kind, scripts = {}, width = 240, height = 18, scale = 1, centerX = 800, centerY = 450 }
        function f:SetSize(w,h) self.width,self.height=w,h end
        function f:GetWidth() return self.width end
        function f:GetEffectiveScale() return self.scale end
        function f:GetCenter() return self.centerX,self.centerY end
        function f:GetAttribute() return self.unit end
        function f:IsForbidden() return self.forbidden end
        function f:SetScale(s) self.scale=s end
        function f:SetAlpha(v) self.alpha=v end
        function f:SetShown(v) self.shown=v end
        function f:SetWidth(v) self.width=v end
        function f:SetHeight(v) self.height=v end
        function f:SetOrientation(v) self.orientation=v end
        function f:SetReverseFill(v) self.reverse=v end
        function f:SetStatusBarTexture(v) self.texture=v end
        function f:SetStatusBarColor(...) self.color={...} end
        function f:SetVertexColor(...) self.color={...} end
        function f:SetTexCoord(...) self.texcoord={...} end
        function f:SetFont(...) self.font={...}; return true end
        f.SetTextColor,f.SetShadowColor,f.SetShadowOffset,f.SetJustifyH,f.SetJustifyV=noop,noop,noop,noop,noop
        f.SetWordWrap,f.SetNonSpaceWrap=noop,noop
        function f:ClearAllPoints() self.point=nil end
        function f:SetPoint(...) self.point={...}; self.placements=(self.placements or 0)+1 end
        function f:SetScript(k,fn) assert(k~="OnUpdate","addon OnUpdate forbidden"); self.scripts[k]=fn end
        function f:Show() self.shown=true end
        function f:Hide() self.shown=false end
        function f:IsShown() return self.shown end
        function f:SetText(t) self.text=t end
        function f:SetAllPoints() end
        function f:SetColorTexture() end
        function f:SetTexture(t) self.texture=t end
        function f:SetDrawLayer() end
        function f:SetBlendMode(mode) self.blend=mode end
        function f:GetStatusBarTexture()
            Mutable(self) -- initializer-only object lookup, never a size/value read
            c.textureLookups=c.textureLookups+1
            if not self.fillTexture then self.fillTexture=frame("Texture"); self.fillTexture.parent=self end
            return self.fillTexture
        end
        function f:CreateAnimationGroup()
            Mutable(self)
            local group={parent=self,animations={}}
            c.animationGroups[#c.animationGroups+1]=group
            function group:CreateAnimation(kind)
                Mutable(self); assert(not self.adopted,"native group adoption forbids new animations")
                assert(kind=="Alpha" or kind=="Translation","only source-supported animation fixtures")
                local animation={parent=self,kind=kind,target=self.parent}
                self.animations[#self.animations+1]=animation; c.animations[#c.animations+1]=animation
                for _, key in ipairs({"FromAlpha","ToAlpha","Duration","Smoothing","Offset","StartDelay"}) do
                    animation["Set"..key]=function(a,value) Mutable(a); assert(not self.adopted); a[key]=value end
                end
                return animation
            end
            function group:SetLooping(value) Mutable(self); assert(not self.adopted); self.looping=value end
            function group:SetToFinalAlpha(value) Mutable(self); assert(not self.adopted); self.finalAlpha=value end
            -- No Play, progress query, scripts or hooks: the addon only registers
            -- configuration. This fixture does not simulate native aura lifetime.
            return group
        end
        function f:SetMinMaxValues(a,b) self.minimum,self.maximum=a,b end
        function f:SetValue(v) self.value=v end
        function f:SetFrameStrata() end
        function f:EnableMouse(v) self.mouse=v end
        f.SetMovable,f.EnableKeyboard,f.SetClampedToScreen,f.RegisterForDrag=noop,noop,noop,noop
        f.SetDontSavePosition,f.StartMoving,f.StopMovingOrSizing,f.SetPropagateKeyboardInput=noop,noop,noop,noop
        function f:CreateTexture() local child=frame("Texture"); child.parent=self; return child end
        function f:CreateFontString() local child=frame("FontString"); child.parent=self; return child end
        for key,fn in pairs(f) do
            if type(fn)=="function" and (key:find("^Set") or key:find("^Create") or key:find("^Clear")
                or key=="Show" or key=="Hide" or key=="EnableMouse" or key=="GetWidth" or key=="GetHeight"
                or key=="IsShown" or key=="GetEffectiveScale" or key=="GetCenter" or key=="GetAttribute") then
                f[key]=function(self,...) Mutable(self); return fn(self,...) end
            end
        end
        c.frames[#c.frames+1]=f
        f.SetClipsChildren,f.SetBlendMode,f.SetFrameLevel,f.AddMaskTexture,f.SetTexCoord,f.SetStatusBarColor=noop,noop,noop,noop,noop,noop
        f.GetFrameLevel=function() return 1 end
        function f:SetWidth(v) self.width=v end; function f:CreateMaskTexture() local child=frame("Texture"); child.parent=self; return child end
        return f
    end
    c.Frame=frame; c.UIParent=frame("root"); c.UIParent.width=1600
    c.InCombatLockdown=function() return c.combat end
    c.issecretvalue=function(v) return type(v)=="table" and rawget(v,"secret")==true end
    c.C_Timer={ After=function(delay,fn) assert(delay==0 or delay==0.4,"only event-turn and edit-settle callbacks"); c.timers[#c.timers+1]=fn end }
    c.Flush=function() local queue=c.timers; c.timers={}; for _,fn in ipairs(queue) do fn() end end
    c.Fire=function(event,...) for _,fn in ipairs(c.events[event] or {}) do fn(...) end end
    c.EventRegistry={ callbacks={} }
    function c.EventRegistry:RegisterCallback(key,fn,owner)
        assert(not (self.callbacks[key] and self.callbacks[key].owner==owner),"duplicate Edit Mode callback"); self.callbacks[key]={fn=fn,owner=owner}
    end
    function c.EventRegistry:UnregisterCallback(key) self.callbacks[key]=nil end
    c.Enum={ StatusBarTimerDirection={RemainingTime=0}, SecondsFormatterInterval={Seconds=0,Minutes=1,Hours=2,Days=3},
        SecondsFormatterAbbreviation={None=0,Truncate=1,OneLetter=2}, SecondsFormatterRounding={RoundUp=0,Truncate=1},
        DurationTextBindingProperty={RemainingDuration=0}, LuaCurveType={Linear=0,Step=1} }
    c.CreateColor=function(r,g,b,a)
        return {r=r,g=g,b=b,a=a,GetRGBA=function() return r,g,b,a end}
    end
    c.C_StringUtil={CreateNumericRuleFormatter=function() return {SetBreakpoints=function(self,b) self.breakpoints=b end} end,CreateSecondsFormatter=function()
        local formatter={}
        for _,key in ipairs({"DefaultAbbreviation","DesiredUnitCount","MinInterval","MaxInterval","Rounding",
            "CanRoundUpIntervals","CanRoundUpLastUnit","MillisecondsThreshold"}) do
            formatter["Set"..key]=function(self,value) self[key]=value end
        end
        c.formatters[#c.formatters+1]=formatter
        return formatter
    end}
    c.C_CurveUtil={CreateColorCurve=function()
        local curve={points={}}
        function curve:SetType(kind) self.kind=kind end
        function curve:AddPoint(value,color)
            assert(type(value)=="number" and type(color)=="table" and type(color.GetRGBA)=="function")
            self.points[#self.points+1]={value=value,color=color}
        end
        c.colorCurves[#c.colorCurves+1]=curve
        return curve
    end}
    c.AuraContainerSortMethod={Default=0,Expiration=4,Name=6}
    c.AuraContainerSortDirection={Normal=0,Reverse=1}
    c.CustomAuraContainerAuraProcessingPolicy={None=0}
    c.AnchorUtil={FlowLayoutAxis={Vertical=1},FlowDirection={Right=1,Up=1,Down=-1}}
    c.CreateFrame=function(kind,name,parent,template)
        local f=frame(kind); f.parent=parent
        if kind~="AuraContainer" then return f end
        c.creates=c.creates+1
        assert(not c.combat,"native construction must wait for combat")
        assert(template=="CustomAuraContainerTemplate")
        if options.noTemplate then error("fixture missing template") end
        c.container=f; f.groups={}; f.refreshes=0; f.configurations=0
        function f:SetEnabled(v) self.enabled=v end
        function f:SetEditModePreviewEnabled(v) self.editPreview=v end
        function f:SetUnit(unit) assert(unit=="target" or unit=="player"); self.unit=unit end
        function f:SetAuraProcessingPolicy(policy) assert(policy==0); self.policy=policy end
        function f:UpdateAllAuras() if c.failRefresh then error("fixture rejected refresh") end; self.refreshes=self.refreshes+1 end
        function f:AddAuraGroup(scope,filter,opts)
            assert(not self.groups[scope],"pool recreated"); assert(not c.combat)
            assert(opts.templateNames==nil,"CustomAuraButtonTemplate already inherited by native provider")
            local g={filter=filter,options=opts,buttons={}}
            self.groups[scope]=g
            function g.Prepare(limit)
                -- Public source allocates batches of ten, not one frame per
                -- visible aura. This is fixture preparation, never active count.
                local prepared=math.ceil(limit/10)*10
                assert(prepared<=20,"configured per-group cap bounds preparation")
                for _=#g.buttons+1,prepared do
                local frozen=false
                local b=frame("AuraButton"); b.bindings={}; b.parent=self
                function b:SetSize(w,h) assert(not frozen); self.width,self.height=w,h end
                function b:SetCancelAuraButtons(v) assert(not frozen and v==nil); self.cancelConfigured=true end
                function b:EnableMouse(v) assert(not frozen and v==false); self.mouse=false end
                function b:AddAuraShownAnimation(group)
                    assert(not frozen and not group.adopted,"native shown binder is initializer-only")
                    local parent=group.parent
                    while parent and parent~=self do parent=parent.parent end
                    assert(parent==self,"animation target must descend from native button")
                    assert(#group.animations>0,"complete animation before adoption")
                    self.shownAnimations=self.shownAnimations or {}
                    self.shownAnimations[#self.shownAnimations+1]=group; group.adopted=true
                end
                if options.missingShownBinder then b.AddAuraShownAnimation=nil end
                for _,key in ipairs({"Icon","SpellName","DurationText","ApplicationCount","DurationBar"}) do
                    b["Set"..key]=function(self,region,settings)
                        assert(not frozen,"forbidden post-init write")
                        if key=="DurationBar" then assert(settings.direction==0,"must drain remaining time") end
                        if key=="DurationText" then
                            if settings~=nil then
                                c.durationOptionCalls=c.durationOptionCalls+1
                                if options.rejectDurationOptions then error("fixture rejected optional duration options") end
                            else
                                c.durationBareCalls=c.durationBareCalls+1
                                if options.rejectBareDuration then error("fixture rejected baseline duration binding") end
                            end
                        end
                        self.bindings[key]={region=region,options=settings}
                    end
                end
                if options.missingBinder then b.SetDurationBar=nil end
                opts.initializeFrame(b)
                frozen=true
                b.sealed=true
                setmetatable(b,{__index=function(_,k) error("forbidden native button access: "..k) end})
                g.buttons[#g.buttons+1]=b; c.buttons[#c.buttons+1]=b
                end
            end
            g.Prepare(opts.maxFrameCount or 3)
        end
        local setterFields={SetAuraGroupFilterString="filter",SetAuraGroupCandidateFilters="candidates",
            SetAuraGroupMaxFrameCount="limit",SetAuraGroupEnabled="enabled",SetAuraGroupLayout="layout"}
        for name,key in pairs(setterFields) do
            f[name]=function(self,scope,value) assert(not c.combat,"structural native setter in combat"); self.groups[scope][key]=value; if key=="limit" then self.groups[scope].Prepare(value) end end
        end
        function f:SetAuraGroupSortMethod(scope,method,direction)
            assert(not c.combat); self.groups[scope].sort={method,direction}
        end
        function f:SetFlowLayoutAxis(v) assert(not c.combat); self.axis=v end
        function f:SetFlowLayoutAnchorPoint(v) assert(not c.combat); self.anchor=v end
        function f:SetFlowLayoutGrowthDirection(h,v) assert(not c.combat); self.growth={h,v} end
        function f:SetFlowLayoutMaximumLineSize(v) assert(v==nil); self.configurations=self.configurations+1 end
        if options.missingMethod then f.SetAuraGroupLayout=nil end
        return f
    end
    local R={ initHooks={}, PATH="Interface\\AddOns\\!!!TwichUI\\", enabled=false }
    c.TwichUI=R; c.TwichUIDB={modules={auraweave=false},ui={}}
    function R:On(event,fn) c.events[event]=c.events[event] or {}; table.insert(c.events[event],fn) end
    function R:Off(event,fn)
        local list=c.events[event]
        if not list then return end
        for i=#list,1,-1 do if list[i]==fn then table.remove(list,i) end end
        if #list==0 then c.events[event]=nil end
    end
    function R:OnInit(fn) table.insert(self.initHooks,fn) end
    function R:Enabled() return self.enabled end
    function R:OpenSettings(key) c.opened=key end
    function R.Print(...) c.printed={...} end
    function R.Fault(where,err) c.errors[#c.errors+1]={where,err} end
    R.Perf={ Call=function(id,fn,...) c.scopes[id]=(c.scopes[id] or 0)+1; return fn(...) end,
        Gauge=function(id,spec) assert(type(spec)=="table" and type(spec.read)=="function"); c.gauges[id]=spec end }
    c.profileGeneration=0
    R.Profiles={appliers={},changes={},Generation=function() return c.profileGeneration end}
    function R.Profiles.OnApply(phase,name,fn)
        R.Profiles.appliers[#R.Profiles.appliers+1]={phase=phase,name=name,fn=fn}
    end
    function R.Profiles.OnChange(fn) R.Profiles.changes[#R.Profiles.changes+1]=fn end
    function c.ChangeProfile(kind)
        c.profileGeneration=c.profileGeneration+1
        if kind~="duplicate" then
            c.TwichUIDB.ui.auraweave={version=1,anchor="manual",x=315,y=77}
            for _,entry in ipairs(R.Profiles.appliers) do entry.fn() end
        end
        for _,fn in ipairs(R.Profiles.changes) do fn(kind) end
    end
    -- The placement mover is drawn with Design Studio parts, which this harness does not load.
    local function Part() return frame("Frame") end
    R.QuietForged={Context=function() return {} end}
    R.DesignComponents={Fill=Part,Floating=Part,Text=Part}
    R.AuraweaveAppearance={ Create=function(button,w,style,scope)
        assert(w>=100 and w<=700 and type(style)=="table")
        if options.appearanceFailure then error("fixture appearance rejected") end
        local regions={bar=frame("StatusBar"),icon=frame("Texture"),name=frame("FontString"),time=frame("FontString"),stacks=frame("FontString")}
        for _, region in pairs(regions) do region.parent=button end
        return regions
    end, Apply=function(regions) return regions end }
    local function load(name)
        local fn=assert(loadfile(ROOT.."auraweave/"..name..".lua")); setfenv(fn,c); fn()
    end
    c.STANDARD_TEXT_FONT="Fonts\\FRIZQT__.TTF"
    load("Config")
    load("Ignores")
    if options.realEffects then load("Effects") end
    if options.realAppearance then load("Media"); load("Appearance") end
    if options.realMotion then load("Motion") end
    load("Position"); load("Native")
    c.R,c.C,c.N,c.P=R,R.AuraweaveConfig,R.AuraweaveNative,R.AuraweavePosition
    function c.Enable(on) R.enabled=on; c.N.Refresh() end
    if not options.beforeLogin then c.Fire("PLAYER_LOGIN"); c.Flush() end
    return c
end
if fixtureOnly then return Fixture end

local checks=0
local function check(value,message) checks=checks+1; assert(value,message) end
local c=Fixture()
check(c.creates==0,"off must not construct native frames")
c.N.Refresh(); check(c.creates==0,"disabled refresh remains lazy")
c.Enable(true)
check(#c.errors==0,"core native smoke must not fault")
check(c.creates==1 and #c.buttons==20,"one native container, two preallocated pools")
check(c.container.unit=="target" and c.container.enabled,"native current target enabled")
check(c.container.editPreview==false,"native edit samples disabled")
local harmful,helpful=c.container.groups.harmful,c.container.groups.helpful
check(harmful.filter=="HARMFUL|PLAYER|INCLUDE_NAME_PLATE_ONLY" and helpful.filter=="HELPFUL|PLAYER","automatic own auras, including native target nameplate-only debuffs")
check(harmful.candidates.maxDuration==3600 and helpful.limit==3,"native original-duration cap and independent caps")
check(harmful.layout.layoutIndex==1 and helpful.layout.layoutIndex==2,"harmful then helpful")
check(harmful.layout.elementHeight==18 and harmful.layout.elementSpacing==2,"one line compact native layout")
check(c.container.axis==1 and c.container.anchor=="BOTTOMLEFT" and c.container.growth[2]==1,"native vertical up flow")
for _,button in ipairs(c.buttons) do
    check(button.cancelConfigured and button.mouse==false,"native instances must be input inert")
    for _,key in ipairs({"Icon","SpellName","DurationText","ApplicationCount","DurationBar"}) do
        check(button.bindings[key]~=nil,"native binder "..key)
    end
end
check(c.gauges["auraweave.nativeContainers"].read()==1 and c.gauges["auraweave.nativeGroups"].read()==2,"safe owned gauges")
check(c.scopes["auraweave.configure"] and c.scopes["auraweave.position"],"perf scopes execute")

local refreshes=c.container.refreshes
c.combat=true; c.Fire("PLAYER_TARGET_CHANGED",setmetatable({},{__index=function() error("payload inspected") end}))
check(c.container.refreshes==refreshes+1,"public target refresh runs in combat")
c.Fire("PLAYER_TARGET_CHANGED") -- the no-target event has no aura payload either
check(c.container.refreshes==refreshes+2,"every target change requests the public full refresh")
c.Fire("PLAYER_REGEN_DISABLED")
check(c.container.refreshes==refreshes+3,"combat transition explicitly refreshes native source policy")

c.C.Set("onlyMine",false); c.C.Set("harmfulLimit",7); c.C.Set("grow","down")
check(c.N.Status().pending and harmful.filter=="HARMFUL|PLAYER|INCLUDE_NAME_PLATE_ONLY","combat structural changes defer")
local configurations=c.container.configurations
local placements=c.container.parent.placements
c.combat=false; c.Fire("PLAYER_REGEN_ENABLED")
check(c.container.configurations==configurations+1 and not c.N.Status().pending,"combat flush exactly once")
check(c.container.parent.placements==placements+1,"joint position/native combat flush writes root once")
check(harmful.filter=="HARMFUL|INCLUDE_NAME_PLATE_ONLY" and harmful.limit==7 and c.container.growth[2]==-1,"queued settings applied")
c.Fire("PLAYER_REGEN_ENABLED"); check(c.container.configurations==configurations+1,"no duplicate flush")
configurations=c.container.configurations
for i=1,60 do c.C.Set("maxDuration",i*10) end
check(c.container.configurations==configurations,"slider notification does not synchronously configure")
c.Flush(); check(c.container.configurations==configurations+1,"one coalesced native configuration callback")
check(harmful.candidates.maxDuration==600,"latest slider value applied")
c.C.Set("timedOnly",false); c.C.Set("sort","name"); c.C.Set("descending",true); c.C.Set("helpful",false); c.Flush()
check(harmful.candidates.maxDuration==nil and helpful.enabled==false,"permanent policy and group toggle")
check(harmful.sort[1]==6 and harmful.sort[2]==1,"native name/reverse sort constants")
local function settle(fixture) for _=1,3 do fixture.Flush() end end
c.C.Set("width",300); c.C.Set("icon",false); settle(c)
check(c.creates==2 and #c.buttons==40,"a changed look builds one replacement once the edit settles")
check(c.container.groups.harmful.layout.elementWidth==300,"replacement uses the new width")
c.C.Set("width",240); c.C.Set("icon",true); settle(c)
check(c.creates==2 and #c.errors==0,"restoring the look brings its container back")
for _=1,20 do c.Enable(false); c.Enable(true) end
check(c.creates==2 and #c.buttons==40,"toggling never adds native pools")
c.C.Set("helpful",false); c.C.Set("icon",false,"helpful"); settle(c)
helpful=c.container.groups.helpful
check(c.creates==3 and helpful.enabled==false,"a rebuilt disabled group stays disabled")
c.C.Set("icon",true,"helpful"); settle(c)
helpful=c.container.groups.helpful
check(helpful.enabled==false,"scoped style restoration preserves group state")
c.combat=true; c.C.Set("x",12); c.Enable(false)
check(not c.container.enabled and not c.N.Status().pending,"disable in combat clears pending and disables native engine")
c.combat=false; configurations=c.container.configurations; c.Fire("PLAYER_REGEN_ENABLED"); c.Flush()
check(c.container.configurations==configurations,"stale deferred work cannot reenable")
c.N.Command("preview"); check(c.opened=="auraweave","command uses existing Studio shell")

local late=Fixture(); late.Enum=nil; late.Enable(true)
check(late.creates==0 and late.N.Status().capability=="unavailable","missing constants fail safely before construction")
late.Enum={StatusBarTimerDirection={RemainingTime=0}}; late.Fire("ADDON_LOADED","Blizzard_AuraContainer"); late.Flush()
check(late.creates==1 and late.N.Status().available,"late native source becomes available")
local combat=Fixture(); combat.combat=true; combat.Enable(true)
check(combat.creates==0 and combat.N.Status().pending,"first enable in combat defers allocation")
combat.combat=false; combat.Fire("PLAYER_REGEN_ENABLED"); check(combat.creates==1,"first setup after combat")
for _,options in ipairs({{noTemplate=true},{missingMethod=true},{missingBinder=true},{appearanceFailure=true}}) do
    local bad=Fixture(options); bad.Enable(true)
    check(bad.N.Status().capability=="unavailable" and #bad.errors>0,"real template/binder failure is reported")
    check(not bad.N.Status().active,"failed native setup never claims active")
    bad.N.Refresh(); bad.Enable(false); bad.Enable(true)
    check(bad.creates==1,"failure cannot leak repeated replacement pools")
end
local rejected=Fixture(); rejected.Enable(true); rejected.failRefresh=true; rejected.Fire("PLAYER_TARGET_CHANGED")
check(rejected.N.Status().lastError=="target-refresh-failed" and not rejected.container.enabled,"refresh failure disables truthfully")
local disappearing=Fixture(); disappearing.Enable(true); disappearing.Enum=nil; disappearing.N.Refresh()
check(not disappearing.container.enabled and not disappearing.N.Status().active,"capability loss disables existing native output")
local zoning=Fixture(); zoning.Enable(true); zoning.C.Set("x",15)
configurations=zoning.container.configurations
zoning.Fire("PLAYER_LEAVING_WORLD"); zoning.Flush()
check(zoning.container.configurations==configurations,"world exit invalidates queued setup")
zoning.Fire("PLAYER_ENTERING_WORLD")
check(zoning.container.configurations==configurations+1 and zoning.creates==1,"world entry reconfigures existing native pools")

local source=assert(io.open(ROOT.."auraweave/Native.lua")):read("*a")
for _,pattern in ipairs({"C_UnitAuras",":GetAura",":GetValue",":GetText",":GetWidth",":GetHeight",
    "COMBAT_LOG", "SetScript%s*%(%s*[\"']OnUpdate", "NewTicker", "ClearAuraGroups", "PrivateMixin", "hooksecurefunc"}) do
    check(not source:find(pattern),"restricted native operation: "..pattern)
end
local integrated=Fixture({realAppearance=true}); integrated.Enable(true)
check(#integrated.errors==0 and integrated.N.Status().available,"real shared appearance binds to native boundary")
check(integrated.buttons[1].bindings.DurationBar.region.texture:find("living_ink",1,true),"native bar consumes original static runtime media")
check(#integrated.events.PLAYER_TARGET_CHANGED==1,"enabled module owns one target listener")
integrated.C.Set("brightness",66); settle(integrated)
check(integrated.creates==2 and #integrated.errors==0 and integrated.N.Status().available,"an edited look rebuilds the real appearance cleanly")
local startup=Fixture({beforeLogin=true})
startup.Enable(true)
for _,fn in ipairs(startup.R.initHooks) do fn() end
check(startup.creates==0 and startup.N.Status().capability=="waiting-login","saved enable never bakes a fallback width before login")
startup.Fire("PLAYER_LOGIN")
check(startup.creates==0,"initial allocation waits until all login handlers finish")
local target=startup.Frame("provider"); target.width=181; target.unit="target"
startup.R.TargetArtEllesmere={Find=function() return target end}
startup.Fire("PLAYER_ENTERING_WORLD"); startup.Flush()
check(startup.creates==1 and startup.container.groups.harmful.layout.elementWidth==181,"first native initializer uses the provider created later in login")
check(not startup.N.Status().reloadRequired,"a reload does not repeatedly bake the manual width")
local idle=Fixture()
check(idle.events.PLAYER_TARGET_CHANGED==nil,"default-off module leaves target lifecycle unregistered")
for _=1,20 do idle.Enable(true); idle.Enable(false) end
check(idle.events.PLAYER_TARGET_CHANGED==nil and idle.gauges["auraweave.targetListener"].read()==0,"disable releases its target listener without touching other modules")

-- Future/held configuration must never render seemingly valid native defaults.
for _, heldKind in ipairs({"future","persist"}) do
    local t=Fixture()
    local saved={version=t.C.VERSION+1,height=31,helpful=false,foreign={keep=true}}
    if heldKind=="future" then t.TwichUIDB.ui.auraweave=saved
    else t.R.Persist={IsHeld=function() return true end} end
    t.Enable(true); t.Flush()
    check(t.creates==0 and not t.N.Status().active and t.N.Status().capability=="configuration-held",
        heldKind.." data cannot construct/show default native rows")
    check(t.events.PLAYER_TARGET_CHANGED==nil and t.gauges["auraweave.targetListener"].read()==0,
        heldKind.." configuration releases target listener")
    if heldKind=="future" then check(t.TwichUIDB.ui.auraweave==saved and saved.height==31 and saved.foreign.keep,
        "future native refusal preserves saved data") end
end
local heldActive=Fixture(); heldActive.Enable(true)
heldActive.TwichUIDB.ui.auraweave={version=heldActive.C.VERSION+1,height=31}
heldActive.N.Refresh(); heldActive.Flush()
check(not heldActive.container.enabled and not heldActive.N.Status().active and heldActive.events.PLAYER_TARGET_CHANGED==nil,
    "becoming held disables existing output and unregisters target listener")
local bounded=Fixture(); bounded.C.Set("helpfulLimit",12); bounded.C.Set("harmfulLimit",12); bounded.Enable(true)
check(#bounded.buttons==40 and #bounded.container.groups.helpful.buttons==20 and #bounded.container.groups.harmful.buttons==20,
    "cap twelve each prepares forty batch-granular native frames, never an aura count")
for _=1,20 do bounded.Enable(false); bounded.Enable(true) end
check(#bounded.buttons==40 and bounded.creates==1,"maximum-cap toggles reuse bounded native preparation")
local exclusions=Fixture()
exclusions.C.Set("helpfulHiddenSpells","17,139"); exclusions.C.Set("harmfulHiddenSpells","589")
exclusions.Enable(true)
local ec=exclusions.container.groups
check(ec.helpful.candidates.excludeSpellIDs[17] and ec.helpful.candidates.excludeSpellIDs[139],
    "helpful group receives configured exact exclusion map")
check(ec.harmful.candidates.excludeSpellIDs[589] and not ec.harmful.candidates.excludeSpellIDs[17],
    "harmful exclusion map is independent")
check(ec.helpful.filter=="HELPFUL|PLAYER" and ec.harmful.candidates.maxDuration==3600,
    "conditional exclusion preserves automatic polarity/ownership/duration discovery")
exclusions.combat=true; exclusions.C.Set("harmfulHiddenSpells","none")
check(exclusions.N.Status().pending and ec.harmful.candidates.excludeSpellIDs[589],"combat exclusion edit defers inbound configuration")
exclusions.combat=false; exclusions.Fire("PLAYER_REGEN_ENABLED")
check(ec.harmful.candidates.excludeSpellIDs==nil,"empty exclusion list omits native map after combat")
local live=Fixture({realAppearance=true,realEffects=true,realMotion=true}); live.Enable(true)
check(live.N.Status().active and #live.errors==0 and #live.animationGroups>=20,
    "actual Motion integrates before native region adoption")
check(live.buttons[1].bindings.DurationText.options.textColor.property==live.Enum.DurationTextBindingProperty.RemainingDuration,
    "native duration text receives the public remaining-duration curve options")
check(live.N.Status().duration.helpful.format=="native" and live.N.Status().duration.helpful.lowTimeColor
    and live.N.Status().duration.helpful.clientQualified==false,"duration status exposes truthful plain configuration capability")
check(live.N.Status().duration.helpful.textFormatter==nil and live.N.Status().duration.helpful.textColor==nil,
    "duration capability status never retains adopted formatter/curve objects")
local noDuration=Fixture({realMotion=true}); noDuration.C.Set("duration",false); noDuration.C.Set("durationFormat","decimal")
noDuration.Enable(true)
check(#noDuration.colorCurves==0 and #noDuration.formatters==0 and noDuration.buttons[1].bindings.DurationText==nil,
    "hidden duration text allocates no unused formatter/curve bindings")
local rejectedOptions=Fixture({realAppearance=true,realEffects=true,realMotion=true,rejectDurationOptions=true}); rejectedOptions.Enable(true)
check(rejectedOptions.N.Status().active and rejectedOptions.container.enabled,"rejected optional duration binder preserves core tracking")
check(rejectedOptions.durationOptionCalls==#rejectedOptions.buttons and rejectedOptions.durationBareCalls==#rejectedOptions.buttons,"one bare duration retry per rejected optional row")
check(rejectedOptions.N.Status().duration.helpful.binderFallback and rejectedOptions.N.Status().duration.helpful.format=="native"
    and not rejectedOptions.N.Status().duration.helpful.lowTimeColor,"duration fallback capability is truthful")
check(rejectedOptions.buttons[1].bindings.DurationText.options==nil and rejectedOptions.buttons[1].bindings.DurationBar~=nil,
    "bare duration and native remaining-time bar still bind")
check(#rejectedOptions.errors==#rejectedOptions.buttons and rejectedOptions.N.Status().effectFallback~=nil,"optional binder failures reach existing collector/status")
local rejectedBaseline=Fixture({realMotion=true,rejectDurationOptions=true,rejectBareDuration=true}); rejectedBaseline.Enable(true)
check(not rejectedBaseline.N.Status().active and rejectedBaseline.durationOptionCalls==1 and rejectedBaseline.durationBareCalls==1,
    "baseline duration failure remains fatal after exactly one fallback retry")
rejectedBaseline.N.Refresh(); rejectedBaseline.Enable(false); rejectedBaseline.Enable(true)
check(rejectedBaseline.creates==1 and rejectedBaseline.durationBareCalls==1,"fatal baseline cannot leak pools or retry adopted rows")
local partial=Fixture()
local called=0
partial.R.AuraweaveMotion={BindNative=function()
    called=called+1
    if called==1 then return {mode="static",sourceSupported=false,reason="synthetic-first-row-failure",clientQualified=false} end
    return {mode="subtle",sourceSupported=true,nativeShownAlpha=true,reason="native-shown-alpha",clientQualified=false,
        privateObject=setmetatable({},{__tostring=function() error("private object leaked") end})}
end}
partial.Enable(true)
local summary=partial.N.Status()
check(summary.active and summary.motion.harmful.fallback and summary.motion.harmful.partialFallback,
    "motion fallback stays sticky when later prepared rows succeed")
check(summary.motion.harmful.fallbackReason=="synthetic-first-row-failure" and not summary.motion.helpful.fallback,
    "first failure reason retained per group without contaminating other group")
check(summary.motion.harmful.privateObject==nil,"native status emits only allowlisted scalar motion capability")
summary.motion.harmful.fallback=false; summary.motion.harmful.mode="tampered"
check(partial.N.Status().motion.harmful.fallback and partial.N.Status().motion.harmful.mode=="subtle",
    "caller cannot mutate internal motion status")
local ds=rejectedOptions.N.Status(); ds.duration.helpful.format="tampered"; ds.duration.helpful.binderFallback=false
check(rejectedOptions.N.Status().duration.helpful.format=="native" and rejectedOptions.N.Status().duration.helpful.binderFallback,
    "caller cannot mutate internal duration status")
local failedFactory=Fixture({realMotion=true})
failedFactory.C.Set("durationFormat","seconds"); failedFactory.C_StringUtil=nil; failedFactory.Enable(true)
check(failedFactory.N.Status().active and failedFactory.N.Status().duration.helpful.fallback
    and failedFactory.N.Status().effectFallback~=nil,"optional formatter factory fallback is reported without disabling tracking")
local made=live.creates
live.C.Set("durationFormat","twoUnits","helpful"); live.C.Set("fontColor","80402010","harmful"); settle(live)
check(live.creates==made+1 and #live.errors==0,"new formatter and color settings arrive on one rebuilt container")
live.C.Set("groupSpacing",12,"helpful"); settle(live)
check(live.container.groups.helpful.layout.groupSpacing==12 and live.creates==made+1,
    "group spacing applies at runtime without a rebuild")
for _, phase in ipairs({"BindNative","DurationOptions"}) do
    local optional=Fixture()
    optional.R.AuraweaveMotion={[phase]=function() error("synthetic optional failure") end}
    optional.Enable(true)
    check(optional.N.Status().active and optional.container.enabled and #optional.errors>0,
        "optional "..phase.." exception preserves working native tracking")
    check(optional.buttons[1].bindings.DurationBar~=nil,"optional failure still binds native remaining-time bar")
end

local both=Fixture({realAppearance=true,realEffects=true,realMotion=true}); both.Enable(true)
local target=both.container
both.C.Set("playerEnabled",true); for _=1,4 do both.Flush() end
check(both.creates==2 and both.container.unit=="player" and both.container.enabled and #both.errors==0,
    "player bars build their own container for the player")
check(both.container.groups.helpful.filter=="HELPFUL" and both.container.groups.harmful.enabled==false
    and both.container.groups.helpful.limit==4,"player bars use their own filters and limits")
check(both.container.groups.helpful.candidates.excludeSpellIDs[1243],"default ignores apply to player bars")
do  -- the player bar's own add and remove lists
    local groups=both.container.groups
    check(groups["helpful-added"] and groups["helpful-added"].enabled==false,"nothing added yet")
    check(both.C.PlayerEffect(1243,"add") and both.C.PlayerEffect(139,"remove"),"add one effect and remove another")
    for _=1,4 do both.Flush() end
    local added,plain=groups["helpful-added"],groups.helpful
    check(added.enabled and added.candidates.includeSpellIDs[1243] and added.candidates.maxDuration==nil,
        "an added effect has its own group and no length limit, even where it was ignored")
    check(plain.candidates.excludeSpellIDs[139] and plain.candidates.excludeSpellIDs[1243],
        "removed effects never show, and added ones are not listed twice")
    check(not (target.groups.helpful.candidates.excludeSpellIDs or {})[139],"the target bars keep their own lists")
    check(both.C.PlayerEffect(139,"restore") and both.C.PlayerEffect(1243,"restore"),"both can be put back")
    for _=1,4 do both.Flush() end
    check(not groups["helpful-added"].enabled and not groups.helpful.candidates.excludeSpellIDs[139],"back to the filters")
end
both.C.Set("playerEnabled",false); for _=1,4 do both.Flush() end
check(not both.container.enabled and target.enabled,"switching player bars off leaves the target bars alone")

print("PASSED: Auraweave native, "..checks.." checks (public API fixture; no client combat validation)")
