-- Interaction audio uses the central registry and account preferences without
-- creating frames, altering game audio, or touching gameplay alert playback.
local now, nextHandle, calls, stops, init, quiet, listener = 100, 0, {}, {}, {}, false, nil
local active, handles, refuseStop, refusePlay = {}, true, false, false
local R = { PATH="Interface\\AddOns\\!!!TwichUI\\", Persist={ PROFILE_NAME_MAX=40 } }
function R:OnInit(fn) init[#init+1]=fn end
function R:On() end
function R:Enabled() return true end
R.QuietScreen = { On=function() return quiet end, OnChange=function(fn) listener=fn end }
local lib = { MediaType={FONT="font",SOUND="sound",BORDER="border"}, LOCALE_BIT_western=1, data={sound={}} }
function lib:Register(kind,name,path) self.data[kind]=self.data[kind] or {}; self.data[kind][name]=path end
function lib:Fetch(kind,name) return self.data[kind] and self.data[kind][name] end
function lib:List(kind) local keys={}; for name in pairs(self.data[kind] or {}) do keys[#keys+1]=name end; return keys end
local env=setmetatable({
    TwichUI=R,TwichUIDB={ui={}},LibStub=function() return lib end,GetTime=function() return now end,
    PlaySoundFile=function(path,channel)
        calls[#calls+1]={path,channel}
        if refusePlay then return false end
        nextHandle=nextHandle+1
        active[nextHandle]=now+.6
        return true,handles and nextHandle or nil
    end,
    StopSound=function(handle)
        stops[#stops+1]=handle
        if refuseStop then return false end
        active[handle]=nil
    end,
    C_Sound={ IsPlaying=function(handle) return active[handle]~=nil and active[handle]>now end },
},{__index=_G})
local function Load(file) local chunk=assert(loadfile(ROOT..file)); setfenv(chunk,env); chunk() end
local function Contains(choices,key)
    for _, choice in ipairs(choices) do if choice[1]==key then return true end end
    return false
end
local function LastPath() return calls[#calls][1] end
Load("modules/Media.lua"); Load("design/Sound.lua"); Load("Profiles.lua")
local F=R.UIFeedback
assert(next(env.TwichUIDB.ui)==nil,"load does not write account defaults")
assert(F.GetEnabled() and F.GetVolume()=="normal" and F.GetSound("click")=="Forged Click 1")
assert(F.GetSound("confirm")=="Gilded Confirmation 3" and F.GetSound("error")=="None")
assert(next(env.TwichUIDB.ui)==nil,"reading defaults does not mutate SavedVariables")
for _, fn in ipairs(init) do fn() end
local total=0
for name,info in pairs(R.MediaFeedbackSounds) do
    total=total+1
    assert(Contains(R:SoundChoices(nil,"ui"),name))
    assert(not Contains(R:SoundChoices(),name),"interface sound excluded from gameplay choices")
    assert(lib:Fetch("sound",name)==R:ResolveSound(name),"one LibSharedMedia path for each supplied variation")
    for _, file in ipairs({R.MediaSounds[name],info.soft}) do
        local f=assert(io.open(ROOT.."media/sounds/"..file:gsub("\\","/"),"rb")); assert(f:read(4)=="OggS"); f:close()
    end
end
assert(total==12 and #F.Choices()==13 and R.MediaSounds["TwichUI Notification"]=="TwichUI_Notification.mp3")
for _, spec in ipairs(F.GROUPS) do assert(R.Profiles.ACCOUNT.ui[spec.key]) end
assert(R.Profiles.ACCOUNT.ui[F.ENABLED_KEY] and R.Profiles.ACCOUNT.ui[F.VOLUME_KEY])

assert(F.Play("select") and LastPath():find("forged-click-1.ogg",1,true) and calls[#calls][2]=="SFX")
assert(not R:PlayMenuSound() and #calls==1,"legacy and new selection hooks share one feedback")
now=now+.05
assert(F.Play("confirm") and #calls==2 and #stops==1,"explicit confirmation can replace lesser interaction")
assert(LastPath():find("gilded-confirmation-3.ogg",1,true))
now=now+.2; assert(not F.Play("click") and #calls==2,"no overlap during confirmation")
now=now+.7; assert(F.Play("select") and #calls==3)

quiet=true; listener(true)
assert(#stops==2 and not F.Play("select") and not F.Preview("confirm"),"Quiet Screen stops and suppresses interaction audio")
quiet=false; listener(false); now=now+.7
env.TwichUIDB.ui.reduceSettingsMotion=true
assert(not F.Play("open") and not F.Play("close"),"reduced motion suppresses optional window sounds")
assert(F.Play("select"),"reduced motion does not silence deliberate committed actions")
assert(not F.Play("hover"),"no passive hover sound")
assert(F.SetEnabled(false) and not F.Play("select"),"global UI feedback disables interaction playback")
assert(R:ResolveSound("TwichUI Notification"):find("TwichUI_Notification.mp3",1,true),"gameplay media remains available")
now=now+.7; assert(F.SetVolume("soft"))
assert(F.Preview("select","Artisan Latch 2") and LastPath():find("artisan-latch-2-soft.ogg",1,true),"explicit softer audition works while automatic sounds are disabled")
assert(F.GetSound("select")=="Forged Click 1","audition does not modify semantic choice")
assert(not F.SetSound("click","missing asset") and not F.SetVolume("loud") and not F.SetEnabled("bad"),"invalid choices refused")
assert(F.GetVolume()=="soft" and not F.GetEnabled())
assert(F.SetSound("select","Forged Click 2") and F.GetSound("click")=="Forged Click 2")
assert(F.SetSound("error","None") and F.GetSound("warning")=="None")
assert(F.SetEnabled(true) and F.Stop())

-- On clients without a controllable native handle, respect file duration and
-- avoid layering another interaction even if it has a higher priority.
handles=false; now=now+1
assert(F.Play("select"))
local noHandleStart=#calls
now=now+.2; assert(not F.Play("confirm") and #calls==noHandleStart)
assert(not F.Stop(),"no invented ability to interrupt an untracked native file")
now=now+1; handles=true; assert(F.Play("select"))
refuseStop=true; now=now+.2
local failedStopStart=#calls
assert(not F.Play("confirm") and #calls==failedStopStart,"failed native stop never overlaps")
refuseStop=false; assert(F.Stop())
now=now+1; refusePlay=true
assert(not F.Play("select"),"native audio refusal falls back to silent UI")
local counts=F.Stats()
assert(counts.played>0 and counts.rateLimited>0 and counts.quiet>0 and counts.reduced>0 and counts.previewed==1)
assert(counts.disabled>0 and counts.refused>0 and counts.busy>0)
refusePlay=false;now=now+1
R.TestLab={Runner={Active=function() return true end}}
local beforeLab=#calls
assert(not F.Play('select') and #calls==beforeLab,'automated Lab clicks stay silent')
assert(F.Preview('select'),'explicit sound audition remains available in Lab')
R.TestLab=nil
print("PASSED: Quiet Forged feedback assets, registry, preferences, priority, playback guards and audition")
