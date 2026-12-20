-- Public native boundary fixture, NOT a Forever client or a combat/taint proof.
-- It makes every aura/button getter and post-initializer write fail. The fixture
-- alone supplies synthetic native updates; addon code receives no aura values.
local fixtureOnly = ... == "fixture"
local function Fixture(options)
    options = options or {}
    local c = { events = {}, timers = {}, scopes = {}, gauges = {}, frames = {}, buttons = {}, errors = {}, creates = 0, combat = false }
    setmetatable(c, { __index = _G }); c._G = c
    local function noop() end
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
        function f:SetMinMaxValues(a,b) self.minimum,self.maximum=a,b end
        function f:SetValue(v) self.value=v end
        function f:SetFrameStrata() end
        function f:EnableMouse(v) self.mouse=v end
        f.SetMovable,f.EnableKeyboard,f.SetClampedToScreen,f.RegisterForDrag=noop,noop,noop,noop
        f.SetDontSavePosition,f.StartMoving,f.StopMovingOrSizing,f.SetPropagateKeyboardInput=noop,noop,noop,noop
        function f:CreateTexture() local child=frame("Texture"); child.parent=self; return child end
        function f:CreateFontString() local child=frame("FontString"); child.parent=self; return child end
        c.frames[#c.frames+1]=f
        return f
    end
    c.Frame=frame; c.UIParent=frame("root"); c.UIParent.width=1600
    c.InCombatLockdown=function() return c.combat end
    c.issecretvalue=function(v) return type(v)=="table" and rawget(v,"secret")==true end
    c.C_Timer={ After=function(delay,fn) assert(delay==0,"only event-turn configuration callbacks"); c.timers[#c.timers+1]=fn end }
    c.Flush=function() local queue=c.timers; c.timers={}; for _,fn in ipairs(queue) do fn() end end
    c.Fire=function(event,...) for _,fn in ipairs(c.events[event] or {}) do fn(...) end end
    c.EventRegistry={ callbacks={} }
    function c.EventRegistry:RegisterCallback(key,fn,owner)
        assert(not self.callbacks[key],"duplicate Edit Mode callback"); self.callbacks[key]={fn=fn,owner=owner}
    end
    function c.EventRegistry:UnregisterCallback(key) self.callbacks[key]=nil end
    c.Enum={ StatusBarTimerDirection={RemainingTime=0} }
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
        function f:SetUnit(unit) assert(unit=="target"); self.unit=unit end
        function f:SetAuraProcessingPolicy(policy) assert(policy==0); self.policy=policy end
        function f:UpdateAllAuras() if c.failRefresh then error("fixture rejected refresh") end; self.refreshes=self.refreshes+1 end
        function f:AddAuraGroup(scope,filter,opts)
            assert(not self.groups[scope],"pool recreated"); assert(not c.combat)
            assert(opts.templateNames==nil,"CustomAuraButtonTemplate already inherited by native provider")
            local g={filter=filter,options=opts,buttons={}}
            self.groups[scope]=g
            for _=1,10 do
                local frozen=false
                local b=frame("AuraButton"); b.bindings={}; b.parent=self
                function b:SetSize(w,h) assert(not frozen); self.width,self.height=w,h end
                function b:SetCancelAuraButtons(v) assert(not frozen and v==nil); self.cancelConfigured=true end
                function b:EnableMouse(v) assert(not frozen and v==false); self.mouse=false end
                for _,key in ipairs({"Icon","SpellName","DurationText","ApplicationCount","DurationBar"}) do
                    b["Set"..key]=function(self,region,settings)
                        assert(not frozen,"forbidden post-init write")
                        if key=="DurationBar" then assert(settings.direction==0,"must drain remaining time") end
                        self.bindings[key]={region=region,options=settings}
                    end
                end
                if options.missingBinder then b.SetDurationBar=nil end
                opts.initializeFrame(b)
                frozen=true
                setmetatable(b,{__index=function(_,k) error("forbidden native button access: "..k) end})
                g.buttons[#g.buttons+1]=b; c.buttons[#c.buttons+1]=b
            end
        end
        local setterFields={SetAuraGroupFilterString="filter",SetAuraGroupCandidateFilters="candidates",
            SetAuraGroupMaxFrameCount="limit",SetAuraGroupEnabled="enabled",SetAuraGroupLayout="layout"}
        for name,key in pairs(setterFields) do
            f[name]=function(self,scope,value) assert(not c.combat,"structural native setter in combat"); self.groups[scope][key]=value end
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
    R.AuraweaveAppearance={ Create=function(button,w,style,scope)
        assert(w>=100 and w<=700 and type(style)=="table")
        if options.appearanceFailure then error("fixture appearance rejected") end
        local regions={bar=frame("StatusBar"),icon=frame("Texture"),name=frame("FontString"),time=frame("FontString"),stacks=frame("FontString")}
        return regions
    end, Apply=function(regions) return regions end }
    local function load(name)
        local fn=assert(loadfile(ROOT.."auraweave/"..name..".lua")); setfenv(fn,c); fn()
    end
    c.STANDARD_TEXT_FONT="Fonts\\FRIZQT__.TTF"
    load("Config"); if options.realAppearance then load("Appearance") end; load("Position"); load("Native")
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
c.C.Set("width",300); c.C.Set("icon",false); c.Flush()
check(c.N.Status().reloadRequired and #c.buttons==20,"immutable style requires reload, no new generations")
check(harmful.layout.elementWidth==240,"existing initialized width remains truthful")
c.C.Set("width",240); c.C.Set("icon",true); c.Flush()
check(not c.N.Status().reloadRequired,"restoring active style clears reload requirement")
for _=1,100 do c.Enable(false); c.Enable(true); c.C.Set("border",true); c.Flush(); c.C.Set("border",false); c.Flush() end
check(c.creates==1 and #c.buttons==20 and #c.errors==0,"reconfiguration/toggling never leaks native pools")
c.C.Set("helpful",false); c.C.Set("icon",false,"helpful"); c.Flush()
check(helpful.enabled==false and c.N.Status().reloadRequired,"scoped appearance leaves disabled native group disabled")
c.C.Set("icon",true,"helpful"); c.Flush()
check(not c.N.Status().reloadRequired and helpful.enabled==false,"scoped style restoration preserves group state")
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
for _,pattern in ipairs({"C_UnitAuras",":GetAura",":GetValue",":GetText",":GetWidth",":GetHeight",":GetStatusBarTexture",
    "COMBAT_LOG", "SetScript%s*%(%s*[\"']OnUpdate", "NewTicker", "ClearAuraGroups", "PrivateMixin", "hooksecurefunc"}) do
    check(not source:find(pattern),"restricted native operation: "..pattern)
end
local integrated=Fixture({realAppearance=true}); integrated.Enable(true)
check(#integrated.errors==0 and integrated.N.Status().available,"real shared appearance binds to native boundary")
check(integrated.buttons[1].bindings.DurationBar.region.texture:find("living_ink",1,true),"native bar consumes original static runtime media")
check(#integrated.events.PLAYER_TARGET_CHANGED==1,"enabled module owns one target listener")
local parses=integrated.container.configurations
integrated.C.Set("brightness",66); integrated.Flush()
check(integrated.N.Status().reloadRequired and integrated.container.configurations==parses,"baked style editing updates the notice without reparsing native groups")
integrated.C.Set("brightness",65); integrated.Flush()
check(not integrated.N.Status().reloadRequired and integrated.container.configurations==parses,"restoring baked appearance needs no native reconfiguration")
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
print("PASSED: Auraweave native, "..checks.." checks (public API fixture; no client combat validation)")
