-- Workshop-origin faults must appear in the shared native review evidence.
-- All addon events and BugGrabber records here are synthetic recording inputs.
dofile(TESTS.."mi_mock.lua")
local n=0
local function Same(a,b,why) n=n+1;assert(a==b,(why or "value")..": "..tostring(a).." ~= "..tostring(b)) end
local frames={}
local records={
    {session=42,message="[!!!TwichUI/Core.lua]: baseline",counter=1},
    {session=42,message="[TwichUI_Workshop/auction/Actions.lua]: baseline",counter=2},
    {session=41,message="[TwichUI_Workshop/auction/Actions.lua]: previous session",counter=100},
    {session=42,message="[OtherAddon/other.lua]: unrelated",counter=40},
}
local TL={Runner={Now=function()return 0 end}}
local env=setmetatable({TwichUI={TestLab=TL},UIParent=MIFake("Frame"),
    InCombatLockdown=function()return false end,Screenshot=function()error("this test never requests a native screenshot")end,
    BugGrabber={GetSessionId=function()return 42 end,GetDB=function()return records end},
    CreateFrame=function(kind,_,parent)
        local f=MIFake(kind,parent)
        f.CreateTexture=function(self)return MIFake("Texture",self)end
        f.CreateFontString=function(self)return MIFake("FontString",self)end
        f.UnregisterAllEvents=function(self)self.events={}end
        frames[#frames+1]=f;return f
    end},{__index=_G})
local function Load(path,context)
    local chunk=assert(loadfile(REPO.."TwichUI_TestLab/"..path));setfenv(chunk,context);chunk()
end
Load("Live.lua",env)
local L=TL.Live
Same(L.Begin("ATTRIBUTION"),true)
local observer=frames[1]
Same(observer.events.ADDON_ACTION_BLOCKED,true);Same(observer.events.ADDON_ACTION_FORBIDDEN,true)
local function Observe(event,addon)observer:GetScript("OnEvent")(observer,event,addon)end
local function Diagnostic()
    local facts,checks={},{}
    L.Diagnostics({Fact=function(_,k,v)facts[k]=v end,Check=function(_,ok,why)checks[why]=ok end,Skip=function(_,why)error(why)end})
    return facts,checks
end
Observe("ADDON_ACTION_BLOCKED","OtherAddon")
Observe("ADDON_ACTION_FORBIDDEN","TwichUI_Workshop_Other")
local facts,checks=Diagnostic()
Same(facts["blocked.twichui"],0,"unrelated addon attribution is excluded")
Same(facts["buggrabber.new.twichui"],0,"baseline and older-session Workshop faults are not new errors")
Same(checks["no blocked or forbidden TwichUI action"],true)
Observe("ADDON_ACTION_BLOCKED","TwichUI_Workshop")
facts,checks=Diagnostic()
Same(facts["blocked.twichui"],1,"Workshop purchase block is attributed")
Same(checks["no blocked or forbidden TwichUI action"],false,"Workshop block fails native safety evidence")
Observe("ADDON_ACTION_FORBIDDEN","TwichUI_Workshop")
Observe("ADDON_ACTION_BLOCKED","!!!TwichUI")
Observe("ADDON_ACTION_FORBIDDEN","TwichUI_TestLab")
records[2].counter=5
records[3].counter=200
records[4].counter=99
records[#records+1]={session=42,message="[TwichUI_Workshop/auction/Debug.lua]: new fault",counter=3}
facts,checks=Diagnostic()
Same(facts["blocked.twichui"],4,"all three TwichUI addons share blocked-action evidence")
Same(facts["buggrabber.new.twichui"],6,"Workshop repeated-counter delta plus new Workshop faults")
Same(checks["no new TwichUI error recorded by BugGrabber"],false,"Workshop Lua errors fail error-free evidence")
L.End();Same(next(observer.events),nil,"native observer listeners released")
Same(L.Begin("NEXT"),true)
facts,checks=Diagnostic()
Same(facts["blocked.twichui"],0,"a new run resets blocked-action evidence")
Same(facts["buggrabber.new.twichui"],0,"a new run takes a fresh Workshop fault baseline")
Same(checks["no new TwichUI error recorded by BugGrabber"],true)
L.End()
-- The native hover case remains developer opt-in, and the normal capture route
-- can select exactly its own case beside that guided case in the same suite.
local context=setmetatable({TwichUI={}},{__index=_G})
Load("Lab.lua",context);Load("Modernization.lua",context);Load("NativeHover.lua",context)
local lab=context.TwichUI.TestLab
local current=lab.SelectCase("visual-modernization.current",{["visual-modernization"]=true})
Same(#current,1);Same(current[1].id,"visual-modernization.current")
local pointer=lab.SelectCase("visual-modernization.native-pointer",{["visual-modernization"]=true})
Same(#pointer,1);Same(pointer[1].class,"guided");Same(pointer[1].budget,120)
Same(lab.SelectCase("visual-modernization.native-pointer"),nil,"native pointer case requires explicit opt-in")
Same(#lab.Select(nil),0,"neither screenshot nor guided pointer run starts by default")
print("PASSED: Test Lab Workshop attribution and guided registry "..n.." checks (synthetic only)")
