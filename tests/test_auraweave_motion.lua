-- Public inbound configuration only. No simulated native aura lifecycle and no
-- claim of current-client combat, engine clipping or actual animation playback.
local Fixture=assert(loadfile(TESTS.."test_auraweave_native.lua"))("fixture")
local checks=0
local function Check(ok,why) checks=checks+1; assert(ok,why) end
local function Near(a,b,why) Check(type(a)=="number" and math.abs(a-b)<1e-8,why) end
-- Effects.lua supplies the groups (covered by its own test); the binder only hands them to the button.
local function Setup(style,options)
    local c=Fixture(options)
    local load=assert(loadfile(ROOT.."auraweave/Motion.lua")); setfenv(load,c); load()
    local button=c.Frame("AuraButton")
    button.shown,button.assigned={},{}
    function button:AddAuraShownAnimation(group) self.shown[#self.shown+1]=group end
    function button:AddAuraAssignedAnimation(group) self.assigned[#self.assigned+1]=group end
    local made={ shown={ {}, {} }, assigned={ {} } }
    c.R.AuraweaveEffects={ Animations=function() return made end }
    return c,c.R.AuraweaveMotion,button,{ fx={} },style or c.C.Snapshot(),made
end
for _, mode in ipairs({"subtle","enhanced"}) do
    local c,M,b,r,s,made=Setup(); s.motion=mode
    local result=M.BindNative(b,r,s)
    Check(result.mode==mode and result.reason=="native-shown-animation","shown animations bound "..mode)
    Check(result.clientQualified==false,"fixture cannot qualify client "..mode)
    Check(b.shown[1]==made.shown[1] and b.shown[2]==made.shown[2] and #b.shown==2,"each shown group registered once")
    Check(b.assigned[1]==made.assigned[1] and result.assignmentSupported,"assignment flash registered")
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
    Check(#b.shown==0 and #b.assigned==0,"static/reduced/zero intensity registers nothing")
end
for _, failure in ipairs({"binder","layers"}) do
    local c,M,b,r,s=Setup()
    if failure=="binder" then b.AddAuraShownAnimation=nil else r.fx=nil end
    local result=M.BindNative(b,r,s)
    Check(result.mode=="static" and not result.sourceSupported and result.reason=="native-motion-unavailable",
        "optional motion failure preserves truthful static fallback "..failure)
    Check(#c.errors==1 and #b.shown==0,"failure collected and no partial adoption "..failure)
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
