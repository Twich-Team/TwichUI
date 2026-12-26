-- Exercise the production media catalog, clock, provider and sound policy.
-- Native handles, SFX playback and actual secret values need a client.
local dir = (arg[0]:match("^(.*[/\\])") or "./") .. "../!!!TwichUI/"
local now, calls, stops, reduced, enabled = 50, {}, {}, false, true
local function noop() end
TwichUI, TwichUIDB = { PATH = dir, OnInit = noop, On = noop, Perf = {}, Fault = function(_,msg) error(msg) end }, {}
local R = TwichUI
R.Experience = {
    Resolve = function() return { time=1, sounds=enabled, soundLevel="standard" } end,
    Reduced = function() return reduced end,
}
CreateFrame = function() return { SetScript=noop } end
GetTime = function() return now end
InCombatLockdown = function() return false end
local secret = {}
issecretvalue = function(v) return v == secret end
local handle = true
PlaySoundFile = function(file, channel)
    assert(channel=="SFX")
    calls[#calls+1] = file
    return true, handle and #calls or nil
end
StopSound = function(id) stops[#stops+1]=id end

for _,name in ipairs({"modules/Media","experience/Motion","experience/Audio","timeflow/Config","timeflow/Feedback","timeflow/Provider"}) do
    dofile(dir..name..".lua")
end
local C,F,M,P = R.TimeflowConfig,R.TimeflowFeedback,R.Experience.Motion,R.TimeflowProvider
assert(C.Get("theme")=="painted")
TwichUIDB={ui={timeflow={version=1,width=570,theme="neutral",convergenceParticles=2}}}
assert(C.Set("presentation","restrained") and C.Get("ambientMotion")==false)
assert(C.Get("width")==570 and C.Get("theme")=="neutral" and C.Get("convergenceParticles")==2)
assert(C.Set("presentation","ascendant") and C.Get("currentSpread")==21 and C.Get("ambientMotion"))
TwichUIDB={}
local count=0
for id,spec in pairs(R.MediaTimeflowSounds) do
    for _,level in ipairs({"normal","quiet","subtle"}) do
        local path=R:ResolveSound(id,level):gsub("\\","/")
        assert(not path:find("//"))
        local file=assert(io.open(path,"rb"))
        assert(file:read(4)=="OggS")
        file:close()
        count=count+1
    end
    assert(not R:ResolveSound(id,"off"))
    assert(C.SoundRule(id)==(not spec.ambient))
end
assert(count==72 and #F.Selector("spell").entries()==22 and #F.Selector("ambientSound").entries()==4)
assert(C.SetRule("Test","sound",false) and C.Rule("Test","sound")==false)
assert(C.SetRule("Test","sound","timeflow.ascendant.03") and C.Rule("Test","sound")=="timeflow.ascendant.03")
assert(not C.SetRule("Test","sound","timeflow.conduit.02"))
assert(C.SetRule("Test","sound",nil) and C.Rule("Test","sound")==nil)
local view={frame={IsVisible=function() return true end}, seen=0}
function view:Complete() self.seen=self.seen+1 end
local function step(dt) now=now+dt; M.Advance(dt) end
local function heard(n,file)
    assert(#calls==n and calls[n]:find(file..".ogg",1,true),calls[#calls] or "silent")
end
local a,b={generation=1,ready="pulse"},{generation=1,ready="important"}
F.Complete(view,a); F.Complete(view,a)
step(.10); assert(#calls==0 and view.seen==1)
step(.01); heard(1,"convergence_b02")
step(.2); F.Complete(view,b); step(.12); heard(2,"ascendant_04")
assert(#stops==1)
step(.2); F.Complete(view,{})
step(.065); F.Complete(view,{ready="important"}); step(.05); heard(3,"alignment_02")
step(.2); assert(C.Set("soundLevel","quiet"))
F.Complete(view,{sound=false}); F.Complete(view,{sound="timeflow.ascendant.03"})
step(.12); heard(4,"ascendant_03_quiet")
step(.2); F.Complete(view,{}); F.Cancel(view); step(.2); assert(#calls==4)
reduced=true
F.Complete(view,{}); step(.12); heard(5,"convergence_b02_quiet")
enabled=false
step(.3); F.Complete(view,{}); step(.12); assert(#calls==5)
enabled=true
assert(C.Set("sounds",false)); F.Complete(view,{}); step(.2); assert(#calls==5)
assert(C.Set("sounds",true) and C.Set("soundLevel","off"))
F.Complete(view,{}); step(.2); assert(#calls==5)
assert(C.Set("soundLevel","subtle"))
assert(not F.Approach(view,{}))
assert(C.Set("advanceWarning",true))
local active,left,hidden=true,4,false
local duration={
    HasSecretValues=function() return hidden end,
    GetRemainingDuration=function() assert(not hidden); return left end,
}
C_Spell={
    GetSpellCooldown=function() return {isActive=active,isOnGCD=false,isEnabled=true} end,
    GetSpellCooldownDuration=function() return duration end,
}
P.warningLead=3
P.sink={Complete=function(e) F.Complete(view,e) end,Approach=function(e) F.Approach(view,e) end}
P.SetTracked({{source="spell",name="Test",id=1}})
P.Refresh("SPELL_UPDATE_COOLDOWN")
P.Refresh(); left=secret; P.Refresh(); left=2.9; P.Refresh()
hidden=true; P.Refresh(); hidden=false
assert(#calls==5)
left=3.1; P.Refresh(); left=2.99; P.Refresh()
heard(6,"approaching_now_04_subtle")
step(.4); left=4; P.Refresh(); left=2; P.Refresh(); assert(#calls==6)
active=false; P.Refresh(); P.Refresh(); step(.12); heard(7,"convergence_b02_subtle")
active=true; P.Refresh("SPELL_UPDATE_COOLDOWN"); active=false; P.Refresh("sweep"); step(.4)
assert(#calls==7 and not P.Busy() and P.stats.errors==0)
local override=1
C_Spell.GetOverrideSpell=function() return override end
active=true; P.Refresh("SPELL_UPDATE_COOLDOWN"); assert(P.Busy())
override=2; active=false; P.Refresh("SPELL_UPDATE_COOLDOWN"); step(.4)
assert(#calls==7 and not P.Busy())
handle=false
assert(F.Preview(view,C.Get("ambientSound")))
step(.5); assert(not F.Stop(view) and not F.Preview(view,C.Get("readySound")))
step(15); assert(F.Preview(view,C.Get("readySound")))
heard(9,"convergence_b02_subtle")
print("OK: 72 Timeflow paths, single/important/batch, mute, overrides, warning, hidden reads and handle fallback")
