-- Public inbound configuration only. No simulated native aura lifecycle and no
-- claim of current-client combat, engine clipping or actual animation playback.
local Fixture=assert(loadfile(TESTS.."test_auraweave_native.lua"))("fixture")
local checks=0
local function Check(ok,why) checks=checks+1; assert(ok,why) end
local function Near(a,b,why) Check(type(a)=="number" and math.abs(a-b)<1e-8,why) end
local function Setup(style,options)
    local c=Fixture(options)
    local load=assert(loadfile(ROOT.."auraweave/Motion.lua")); setfenv(load,c); load()
    local button=c.Frame("AuraButton")
    local bar=c.CreateFrame("StatusBar",nil,button)
    bar:SetStatusBarTexture("fixture-native-fill")
    button.registrations={}
    function button:AddAuraShownAnimation(group)
        Check(not self.sealed and not group.adopted,"register complete native group once before adoption")
        Check(group.parent.parent==bar and group.parent.parent.parent==self,"only native fill descendants animate")
        group.adopted=true; self.registrations[#self.registrations+1]=group
    end
    return c,c.R.AuraweaveMotion,button,{bar=bar},style or c.C.Snapshot()
end
for _, mode in ipairs({"subtle","enhanced"}) do
    local c,M,b,r,s=Setup(); s.motion=mode; s.motionIntensity=100; s.assignmentFlash=false
    local result=M.BindNative(b,r,s)
    Check(result.mode==mode and result.reason=="native-shown-alpha","truthful source-supported shown alpha "..mode)
    Check(result.clientQualified==false,"fixture cannot qualify client "..mode)
    Check(#c.animationGroups==1 and #c.animations==1 and #b.registrations==1,"one bounded shown group per prepared row")
    Check(c.textureLookups==1,"initializer-only native fill object lookup")
    local group,alpha=c.animationGroups[1],c.animations[1]
    Check(group.looping=="BOUNCE" and group.finalAlpha==false,"native loop has no residual final alpha")
    Near(alpha.FromAlpha,1,"base texture alpha intact")
    Check(alpha.ToAlpha>=.8 and alpha.ToAlpha<1 and alpha.Duration>=1.4,"restrained bounded alpha and cycle")
    Check(alpha.Smoothing=="IN_OUT","smooth native modulation")
    Check(r.bar.value==nil and r.bar.text==nil,"binder never fabricates native duration/text")
    b.sealed=true
    Check(not pcall(r.bar.GetStatusBarTexture,r.bar),"fixture rejects object lookup after initialization")
    Check(not pcall(group.SetLooping,group,"REPEAT"),"adopted native group cannot be reconfigured")
    Check(not pcall(group.CreateAnimation,group,"Alpha"),"adopted native group cannot allocate more animations")
    Check(c.gauges["auraweave.motionGroupsPrepared"].read()==1
        and c.gauges["auraweave.motionAnimationsPrepared"].read()==1,"owned preparation gauges expose bounded counts only")
    local before=M.Counters()
    for _=1,20 do M.Counters() end
    local after=M.Counters()
    Check(before.groupsCreated==after.groupsCreated and before.calls==after.calls,"diagnostic reads allocate no UI or work")
end
for _, choice in ipairs({{motion="static"},{motion="enhanced",reducedMotion=true},
    {motion="subtle",motionIntensity=0},{motion="enhanced",opacity=0},{motion="subtle",fillOpacity=0}}) do
    local c,M,b,r,s=Setup()
    for key,value in pairs(choice) do s[key]=value end
    local result=M.BindNative(b,r,s)
    Check(result.mode=="static" and result.groups==0,"static/reduced/zero intensity is explicit")
    Check(#c.animationGroups==0 and #c.animations==0 and #b.registrations==0 and c.textureLookups==0,
        "static/reduced/zero intensity performs zero decorative preparation")
end
for _, failure in ipairs({"binder","texture","group"}) do
    local c,M,b,r,s=Setup()
    if failure=="binder" then b.AddAuraShownAnimation=nil
    elseif failure=="texture" then r.bar.GetStatusBarTexture=nil
    else r.bar.GetStatusBarTexture=function() return {} end end
    local result=M.BindNative(b,r,s)
    Check(result.mode=="static" and not result.sourceSupported and result.reason=="native-motion-unavailable",
        "optional motion failure preserves truthful static fallback "..failure)
    Check(#c.errors==1 and #b.registrations==0,"failure collected and no partial adoption "..failure)
    Check(r.bar.texture=="fixture-native-fill" and r.bar.value==nil,"failure leaves native base artwork/timing alone")
end
for _, mode in ipairs({"native","twoUnits","seconds","decimal"}) do
    local c,M,_,_,s=Setup()
    s.durationFormat=mode; s.fontColor="80402010"; s.lowTimeColor="C0A06020"; s.warningSeconds=4
    local options,result=M.DurationOptions(s)
    Check(result.format==mode and result.clientQualified==false,"source-supported duration format "..mode)
    if mode=="native" then
        Check(options.textFormatter==nil and #c.formatters==0,"native default formatter left to the engine")
    else
        local f=assert(options.textFormatter)
        Check(f.DesiredUnitCount==(mode=="twoUnits" and 2 or 1),"native desired unit count "..mode)
        Check(f.MinInterval==c.Enum.SecondsFormatterInterval.Seconds,"countdown minimum is seconds")
        Check(f.MaxInterval==(mode=="seconds" and c.Enum.SecondsFormatterInterval.Seconds or c.Enum.SecondsFormatterInterval.Days),
            "native interval choice "..mode)
        Check(f.MillisecondsThreshold==(mode=="decimal" and 10 or 0),"native decimal threshold "..mode)
        Check(f.Rounding==c.Enum.SecondsFormatterRounding.Truncate and f.CanRoundUpLastUnit==true,"native rounding configured")
    end
    local color=assert(options.textColor)
    Check(color.property==c.Enum.DurationTextBindingProperty.RemainingDuration,"native samples remaining-duration color")
    Check(color.curve.kind==c.Enum.LuaCurveType.Linear and #color.curve.points==2,"bounded native color curve")
    local warning,base=color.curve.points[1],color.curve.points[2]
    Check(warning.value==0 and base.value==4,"curve has configured non-secret threshold")
    Near(warning.color.r,160/255,"ARGB warning red"); Near(warning.color.a,192/255,"ARGB warning alpha")
    Near(base.color.r,64/255,"ARGB normal red"); Near(base.color.a,128/255,"ARGB normal alpha")
    s.durationStyle=true; s.durationFontColor="FF123456"
    local independent=M.DurationOptions(s)
    Near(independent.textColor.curve.points[2].color.g,52/255,"independent duration font color used above threshold")
end
for _, choice in ipairs({{lowTimeColorEnabled=false},{warningSeconds=0}}) do
    local c,M,_,_,s=Setup(); for key,value in pairs(choice) do s[key]=value end
    local options,result=M.DurationOptions(s)
    Check(options.textColor==nil and not result.lowTimeColor and #c.colorCurves==0,"disabled/zero warning allocates no curve")
end
do
    local c,M,_,_,s=Setup(); s.durationFormat="decimal"; c.C_StringUtil=nil
    local options,result=M.DurationOptions(s)
    Check(options.textFormatter==nil and result.format=="native" and options.textColor~=nil,
        "formatter failure does not discard supported color/native default")
    Check(result.formatterReason=="native-formatter-unavailable" and #c.errors==1,"formatter fallback reported")
end
do
    local c,M,_,_,s=Setup(); s.durationFormat="seconds"; c.C_CurveUtil=nil
    local options,result=M.DurationOptions(s)
    Check(options.textColor==nil and options.textFormatter~=nil and not result.lowTimeColor,
        "color failure does not discard supported formatter")
    Check(result.warningReason=="native-color-curve-unavailable" and #c.errors==1,"color fallback reported")
end
local file=assert(io.open(ROOT.."auraweave/Motion.lua")); local source=file:read("*a"); file:close()
for _, pattern in ipairs({"C_UnitAuras",":GetAura",":GetValue",":GetText",":GetWidth",":GetHeight",":GetAlpha",
    ":GetTexCoord",":GetProgress",":IsPlaying",":IsShown",":Play%s*%(","OnUpdate","COMBAT_LOG","hooksecurefunc","NewTicker"}) do
    Check(not source:find(pattern),"no aura/geometry/progress/polling operation in native motion: "..pattern)
end
print("PASSED Auraweave native motion/formatter/color configuration: "..checks.." checks (public API fixture only)")
