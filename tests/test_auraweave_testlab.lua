-- Offline cooperative flow evidence. Real Lab/Runner/Live + Config/Studio APIs;
-- native frames, screenshots and gameplay are NOT exercised by this fixture.
local repo = REPO or "../"
local checks = 0
local function Check(ok, why) checks = checks + 1; assert(ok, why) end
local function Load(env, path)
    local chunk = assert(loadfile(repo .. path)); setfenv(chunk, env); return chunk()
end
local function Copy(v)
    if type(v) ~= "table" then return v end
    local out = {}; for k, value in pairs(v) do out[k] = Copy(value) end; return out
end
local function Same(a,b)
    if type(a) ~= type(b) then return false end
    if type(a) ~= "table" then return a == b end
    for k,v in pairs(a) do if not Same(v,b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end
local function Fixture(opts)
    opts = opts or {}
    local e = setmetatable({}, {__index=_G}); e._G=e
    local s = {now=0, made={}, opened={}, captures={}, generation=4, stops=0, viewStops=0, shown=false, errors={}, notes={}}
    local poison = setmetatable({}, {__tostring=function() error("native object serialized") end,
        __index=function() error("native object inspected") end})
    local function Frame()
        local f={scripts={},events={},shown=false,regions={},children={}}
        s.made[#s.made+1]=f
        function f:SetScript(k,v) self.scripts[k]=v end
        function f:GetScript(k) return self.scripts[k] end
        function f:RegisterEvent(k) self.events[k]=true end
        function f:UnregisterEvent(k) self.events[k]=nil end
        function f:IsEventRegistered(k) return self.events[k]==true end
        function f:UnregisterAllEvents() self.events={} end
        function f:Show() self.shown=true end
        function f:Hide() self.shown=false end
        function f:IsVisible() return self.shown end
        function f:SetFrameStrata() end
        function f:SetSize() end
        function f:SetPoint() end
        function f:GetRect() return 50,50,1000,800 end
        function f:GetEffectiveScale() return 1 end
        function f:GetWidth() return 1920 end
        function f:GetHeight() return 1080 end
        function f:GetRegions() return unpack(self.regions) end
        function f:GetChildren() return unpack(self.children) end
        function f:CreateTexture()
            return {SetAllPoints=function() end,SetColorTexture=function() end}
        end
        function f:CreateFontString()
            return {SetPoint=function() end,SetText=function(_,v) s.badge=v end}
        end
        return f
    end
    e.CreateFrame=Frame
    e.InCombatLockdown=function() return s.combat==true end
    e.GetTimePreciseSec=function() return s.now end
    e.GetTime=e.GetTimePreciseSec
    e.time=function() return math.floor(1000+s.now) end
    e.GetRealmName=function() return "Offline" end
    e.UnitName=function() return "Fixture" end
    e.geterrorhandler=function() return function(err) s.errors[#s.errors+1]=err end end
    e.UIParent=Frame(); e.UIParent:Show()
    local window, lab = Frame(), Frame(); lab:Show()
    local fs={IsVisible=function() return true end,IsObjectType=function(_,kind) return kind=="FontString" end,IsTruncated=function() return false end}
    local texture={IsVisible=function() return true end,IsObjectType=function(_,kind) return kind=="Texture" end,GetTexture=function() return "owned-settings-material" end}
    window.regions={fs,texture}
    local timers={}
    e.C_Timer={NewTimer=function(delay,fn)
        local timer={at=s.now+delay,fn=fn}; timers[#timers+1]=timer
        function timer:Cancel() self.cancelled=true end
        return timer
    end}
    local R={Profiles={Generation=function() return s.generation end},SettingsKit={settings={},RefreshOverview=function() end}}
    e.TwichUI=R
    R.Fault=function(_,err) s.errors[#s.errors+1]=err end
    R.Profiles.OnApply=function() end
    -- Unknown data and mutations fail: the sweep must work with a future, held schema.
    e.TwichUIDB={ui={auraweave={version=opts.held and 999 or 2,opaqueFutureField="keep"}},modules={auraweave=false},unrelated={value=17}}
    e.TwichUIWorkshopDB={untouched=true}; e.TwichUIDiagnosticsDB={untouched=true}
    Load(e,"!!!TwichUI/auraweave/Config.lua")
    local C=R.AuraweaveConfig
    for _,key in ipairs({"Set","Reset","Import","ApplyPreset","BeginEdit","EndEdit","Undo","Redo"}) do
        C[key]=function() error("review attempted configuration/history mutation: "..key) end
    end
    R.SetEnabled=function() error("review enabled live tracking") end
    R.Profiles.Switch=function() error("review switched profile") end
    Load(e,"TwichUI_Settings/pages/AuraweaveStudio.lua")
    local S=R.AuraweaveStudio
    S.SetScope("harmful"); S.Select("duration"); S.SetShowAll(false)
    local preview={model={playing=true},updater=true}
    function preview:Stop() s.stops=s.stops+1; self.model.playing=false; self.updater=nil end
    -- Only view construction is replaced: actual transient selectors/refresh cleanup run.
    local host={preview=preview}
    S.Frame=function() return host end
    local stop=S.Stop
    S.Stop=function() s.viewStops=s.viewStops+1; preview:Stop(); stop(); if s.cleanupError then error("cleanup fixture") end end
    R.SettingsUI={
        IsShown=function() return s.shown end,
        IsPageActive=function(key) return s.shown and s.page==key end,
        Frame=function() return window end,
        Close=function() s.shown=false; window:Hide(); s.closed=(s.closed or 0)+1 end,
    }
    function R:OpenSettings(page)
        if opts.openError then error("settings open fixture") end
        if opts.openRefused then return false end
        s.page,s.shown=page,true; window:Show(); s.opened[#s.opened+1]=page
        if page=="auraweave" then S.OnShow() end
        return true
    end
    R.AuraweaveNative={Status=function()
        if opts.statusError then error("status fixture") end
        return {capability="ready",anchor="manual",pending=false,reloadRequired=false,
            privatePayload=poison,active=poison,
            motion={helpful={mode="subtle",requestedMode="enhanced",nativeShownAlpha=true,sourceSupported=true,clientQualified=false,fallback=true,partialFallback=true,fallbackReason="native-motion-unavailable",privateObject=poison},
                harmful={mode="static",reason="reduced-motion",assignmentSupported=false,assignmentReason="unqualified-vertex-color-composition",fallback=false,partialFallback=false}},
            duration={helpful={format="twoUnits",requestedFormat="twoUnits",lowTimeColor=true,warningSeconds=3,clientQualified=false,fallback=true,binderFallback=true,partialFallback=true,textFormatter=poison},
                harmful={format="native",requestedFormat="decimal",formatterReason="native-formatter-unavailable",warningReason="disabled",fallback=true,binderFallback=false,partialFallback=false}}}
    end}
    R.AuraweaveMotion={Counters=function()
        return {calls=20,groupsCreated=10,animationsCreated=10,shownGroups=10,formattersCreated=2,colorCurvesCreated=2,fallbacks=0,
            active=poison,visibleAuras=poison,private=poison}
    end}
    Load(e,"TwichUI_TestLab/Lab.lua"); Load(e,"TwichUI_TestLab/Runner.lua"); Load(e,"TwichUI_TestLab/Live.lua")
    local TL=R.TestLab
    TL.Window={Frame=function() return lab end,Show=function() lab:Show() end,OnDone=function(summary) s.summary=summary end}
    e.Screenshot=function()
        Check(not preview.model.playing and not preview.updater,"each screenshot has stopped simulated playback")
        Check(s.shown and not s.combat,"screenshot only on visible out-of-combat Settings")
        s.captures[#s.captures+1]={page=s.page,part=S.Part(),scope=S.Scope(),badge=s.badge}
        local index=#s.captures
        if opts.timeoutAt~=index then
            e.C_Timer.NewTimer(.05,function()
                for _,f in ipairs(s.made) do
                    local event=opts.failAt==index and "SCREENSHOT_FAILED" or "SCREENSHOT_SUCCEEDED"
                    if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f,event) end
                end
            end)
        end
    end
    Load(e,"TwichUI_TestLab/Catalog.lua")
    s.TL,s.R,s.env,s.preview,s.lab=TL,R,e,preview,lab
    local before={Copy(e.TwichUIDB),Copy(e.TwichUIWorkshopDB),Copy(e.TwichUIDiagnosticsDB)}
    function s.Unchanged()
        Check(Same(before[1],e.TwichUIDB) and Same(before[2],e.TwichUIWorkshopDB) and Same(before[3],e.TwichUIDiagnosticsDB),"all saved roots unchanged")
    end
    function s.Tick()
        s.now=s.now+.05
        for _,timer in ipairs(timers) do
            if not timer.cancelled and timer.at<=s.now then timer.cancelled=true; timer.fn() end
        end
        local inspectorStep = s.page=="auraweave" and #s.captures>=4 and S.Part()=="bars"
        local interruptReady = opts.interrupt~="inspector" and opts.interrupt~="scope" or inspectorStep
        if opts.interrupt and interruptReady and s.now>=1 and not s.interrupted then
            s.interrupted=true
            if opts.interrupt=="combat" then
                s.combat=true
                for _,f in ipairs(s.made) do if f.events.PLAYER_REGEN_DISABLED and f.scripts.OnEvent then f.scripts.OnEvent(f,"PLAYER_REGEN_DISABLED") end end
            elseif opts.interrupt=="profile" then s.generation=s.generation+1
            elseif opts.interrupt=="page" then s.page="unrelated"
            elseif opts.interrupt=="closed" then s.shown=false
            elseif opts.interrupt=="inspector" then S.Select("motion")
            elseif opts.interrupt=="scope" then S.SetScope("helpful")
            elseif opts.interrupt=="stop" then TL.Runner.Stop("user") end
        end
        -- Run only scripts existing at the start of this virtual frame.
        local jobs={}
        for _,f in ipairs(s.made) do if f.scripts.OnUpdate then jobs[#jobs+1]={f,f.scripts.OnUpdate} end end
        for _,job in ipairs(jobs) do job[2](job[1],.05) end
    end
    function s.Drive()
        for _=1,1600 do if not TL.Runner.Active() then break end; s.Tick() end
        Check(not TL.Runner.Active(),"bounded cooperative review finishes")
    end
    function s.Clean()
        local snapshot=TL.Runner.Snapshot()
        Check(not snapshot.active and not snapshot.updating and not snapshot.listening,"runner updater/observer released")
        for _,f in ipairs(s.made) do
            Check(not f.events.SCREENSHOT_SUCCEEDED and not f.events.SCREENSHOT_FAILED and not f.events.ADDON_ACTION_BLOCKED,"Live screenshot/block observers released")
        end
        Check(not s.shown and s.lab.shown,"Settings closes and Lab returns")
        Check(not preview.model.playing and not preview.updater,"completion never resumes playback")
        Check(not TL.Runner.callbackError,"cleanup reports no hidden callback error")
        s.Unchanged()
    end
    return s
end
local expected={"bars","background","fill","icon","name","duration","stacks","border","motion"}
for _,held in ipairs({false,true}) do
    local s=Fixture({held=held}); local TL,R=s.TL,s.R
    Check(TL.categories["auraweave-review"].optin,"native capture is owner opt-in")
    for _,case in ipairs(TL.Select(nil)) do Check(case.cat~="auraweave-review","ordinary runs exclude the capture sweep") end
    Check(TL.AuraweaveReview.Start(),"explicit owner start accepted, including held profile")
    Check(not TL.AuraweaveReview.Start(),"reentrant start cannot replace active review")
    s.Drive()
    Check(s.summary.counts.pass==1 and s.summary.counts.fail==0 and s.summary.counts.error==0,"actual cooperative runner completes read-only sweep")
    Check(#s.captures==13 and #s.opened==5,"four pages plus nine inspectors on one Design revisit")
    Check(s.captures[1].page=="auraweave" and s.captures[2].page=="auraweaveAuras" and s.captures[3].page=="auraweavePosition" and s.captures[4].page=="auraweaveProfiles","page capture order retained")
    for i,part in ipairs(expected) do
        local row=s.captures[i+4]
        Check(row.page=="auraweave" and row.part==part and row.scope=="all","correct inspector/scope in capture "..part)
        Check(row.badge:find("auraweave-inspector-"..part,1,true)~=nil,"native capture badge identifies inspector "..part)
    end
    local facts={}; for _,entry in ipairs(s.summary.results[1].facts) do facts[entry[1]]=entry[2] end
    Check(facts["auraweave.prepared.shownRegistrations"]=="10","shown registration count explicitly cumulative")
    Check(facts["auraweave.motion.helpful.mode"]=="subtle" and facts["auraweave.duration.helpful.format"]=="twoUnits","actual scalar summary allowlists")
    Check(facts["auraweave.motion.helpful.clientQualified"]=="false","source support never becomes client qualification")
    Check(facts["auraweave.motion.helpful.fallback"]=="true" and facts["auraweave.motion.helpful.partialFallback"]=="true" and facts["auraweave.motion.helpful.fallbackReason"]=="native-motion-unavailable","sticky mixed motion fallback survives successful mode summary")
    Check(facts["auraweave.motion.harmful.fallback"]=="false" and facts["auraweave.motion.harmful.partialFallback"]=="false","explicit false fallback preserved")
    Check(facts["auraweave.duration.helpful.binderFallback"]=="true" and facts["auraweave.duration.helpful.partialFallback"]=="true" and facts["auraweave.duration.harmful.binderFallback"]=="false","duration partial/native binder fallbacks reported per scope")
    Check(facts["auraweave.live.acceptance"]=="pending owner gameplay qualification","even complete flow retains pending gameplay qualification")
    Check(not facts["auraweave.active"] and not facts["auraweave.privatePayload"] and not facts["auraweave.duration.helpful.textFormatter"],"native objects/active payloads never serialized")
    Check(R.AuraweaveStudio.Scope()=="harmful" and R.AuraweaveStudio.Part()=="duration" and not R.AuraweaveStudio.ShowAll(),"transient view restored without profile edits")
    s.Clean()
end
for _,interrupt in ipairs({"combat","profile","page","closed","inspector","scope","stop"}) do
    local s=Fixture({interrupt=interrupt}); Check(s.TL.AuraweaveReview.Start(),"interruption starts")
    s.Drive(); Check(#s.captures<13 and s.summary.counts.pass==0,"interrupted review never passes: "..interrupt)
    s.Clean()
end
for _,opts in ipairs({{failAt=1},{timeoutAt=1},{openError=true},{openRefused=true},{statusError=true}}) do
    local s=Fixture(opts); Check(s.TL.AuraweaveReview.Start(),"failure flow starts")
    s.Drive(); Check(s.summary.counts.pass==0,"capture/navigation/status failures never qualify sweep")
    s.Clean()
end
for _,guard in ipairs({"combat","running","shown","beginFail","missingLive","missingConfig"}) do
    local s=Fixture(); local TL=s.TL
    if guard=="running" then TL.Runner.Active=function() return true end
    elseif guard=="beginFail" then TL.Live.Begin=function() return false end
    elseif guard=="missingLive" then TL.Live=nil
    elseif guard=="missingConfig" then s.R.AuraweaveConfig=nil
    else s[guard]=true end
    Check(not TL.AuraweaveReview.Start(),"start refuses "..guard)
    Check(#s.captures==0 and #s.opened==0,"refusal performs no navigation/capture")
    s.Unchanged()
end
do
    local s=Fixture(); s.TL.Runner.Start=function() return false end
    Check(not s.TL.AuraweaveReview.Start(),"runner refusal is returned")
    s.Clean()
end
do
    local s=Fixture(); local TL=s.TL
    TL.Runner.Start({TL.cases["auraweave.review.studio"]},{cats={"auraweave-review"},onDone=function(summary) s.summary=summary end})
    s.Drive()
    Check(s.summary.counts.skipped==1 and #s.captures==0,"selecting category alone does not authorize native capture")
    s.Unchanged()
end
do
    local s=Fixture(); s.cleanupError=true
    Check(s.TL.AuraweaveReview.Start(),"cleanup failure case starts")
    s.Drive()
    Check(s.TL.Runner.callbackError and s.TL.Runner.callbackError:find("cleanup fixture",1,true),"cleanup exception remains visible through existing runner")
    for _,f in ipairs(s.made) do Check(not f.events.SCREENSHOT_SUCCEEDED and not f.events.ADDON_ACTION_BLOCKED,"cleanup exception still releases Live observers") end
    Check(s.lab.shown and not s.shown and not s.preview.model.playing,"remaining cleanup completes after exception")
    s.Unchanged()
end
do
    local s=Fixture(); local TL=s.TL
    TL.Runner.Start({TL.cases["auraweave.integration.facts"]},{cats={"auraweave"},onDone=function(summary) s.summary=summary end})
    s.Drive()
    Check(s.summary.counts.pass==1 and #s.captures==0 and #s.opened==0,"ordinary facts perform no UI capture/navigation")
    Check(s.preview.model.playing,"ordinary facts do not change transient preview playback")
    s.Unchanged()
end
do
    local s=Fixture(); local TL=s.TL; s.R.AuraweaveNative=nil
    TL.Runner.Start({TL.cases["auraweave.integration.facts"]},{cats={"auraweave"},onDone=function(summary) s.summary=summary end})
    s.Drive()
    Check(s.summary.counts.skipped==1 and s.summary.counts.pass==0,"missing native facts remain skipped rather than client-qualified")
    s.Unchanged()
end
print("PASSED Auraweave Test Lab: "..checks.." checks (offline cooperative flow only; native qualification pending)")
