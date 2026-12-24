-- Quiet Forged interaction audio. The shared Media module owns the asset names
-- and paths; this service owns only semantic feedback and its account preferences.
local R = TwichUI
local F = {}
R.UIFeedback = F

F.ENABLED_KEY = "uiFeedbackEnabled"
F.VOLUME_KEY = "uiFeedbackVolume"
F.DEFAULT_VOLUME = "normal"
F.VOLUME_CHOICES = { {"normal", "Standard"}, {"soft", "Extra quiet"} }
F.GROUPS = {
    { event="select", key="uiFeedbackSelect", label="Click and selection", default="Forged Click 1" },
    { event="window", key="uiFeedbackWindow", label="Window open and close", default="Artisan Latch 1" },
    { event="confirm", key="uiFeedbackConfirm", label="Confirmation", default="Gilded Confirmation 3" },
    { event="cancel", key="uiFeedbackCancel", label="Cancel", default="Artisan Latch 1" },
    { event="warning", key="uiFeedbackWarning", label="Warning and error", default="None" },
}
local aliases = { click="select", selection="select", open="window", close="window", success="confirm", error="warning" }
local groups = {}
for _, spec in ipairs(F.GROUPS) do groups[spec.event]=spec end
local priority = { select=1, window=1, cancel=2, confirm=3, warning=3 }

local function UI()
    local db = TwichUIDB
    return type(db)=="table" and type(db.ui)=="table" and db.ui or nil
end

local function Save(key,value)
    local db = TwichUIDB
    if type(db)~="table" then return false end
    if db.ui==nil then db.ui={} end -- only an explicit settings change writes a default
    if type(db.ui)~="table" then return false end
    db.ui[key]=value
    return true
end

local function Event(event)
    local key=aliases[event] or event
    return key,groups[key]
end

local function Approved(name)
    return name=="None" or type(name)=="string" and R.MediaFeedbackSounds and R.MediaFeedbackSounds[name]~=nil
end

function F.GetEnabled()
    local ui=UI()
    return not ui or ui[F.ENABLED_KEY]~=false
end

function F.GetVolume()
    local ui=UI()
    return ui and ui[F.VOLUME_KEY]=="soft" and "soft" or F.DEFAULT_VOLUME
end

function F.SetVolume(value)
    if value~="normal" and value~="soft" then return false end
    return Save(F.VOLUME_KEY,value)
end

function F.GetSound(event)
    local _,spec=Event(event)
    if not spec then return "None" end
    local ui=UI()
    local chosen=ui and ui[spec.key]
    return Approved(chosen) and chosen or spec.default
end

function F.SetSound(event,name)
    local _,spec=Event(event)
    if not spec or not Approved(name) then return false end
    return Save(spec.key,name)
end

function F.Choices()
    return R:SoundChoices(nil,"ui")
end

-- There is one interaction voice at a time. Explicit confirmations may
-- replace a lesser click, but a busy client without a stoppable handle is
-- left alone for the known duration of the short supplied file. Neither
-- a timer nor an OnUpdate is needed, even when a client has no sound handle.
local handle, busyUntil, activePriority, lastAttempt = nil, 0, 0, -100
local stats = { played=0, previewed=0, stopped=0, rateLimited=0, busy=0, disabled=0, quiet=0, reduced=0, silent=0, refused=0 }
local lastEvent
local function Clear()
    handle,busyUntil,activePriority=nil,0,0
end
local function Now()
    return GetTime and GetTime() or nil
end

local function Busy(now)
    -- The supplied files have known lengths. A client that still reports a
    -- finished handle as playing must not silence every later interaction.
    if now>=busyUntil then Clear(); return false end
    if handle and C_Sound and C_Sound.IsPlaying then
        local ok,playing=pcall(C_Sound.IsPlaying,handle)
        if ok and not (issecretvalue and issecretvalue(playing)) and type(playing)=="boolean" then
            if playing then return true end
            Clear(); return false
        end
    end
    return true
end

function F.Stop()
    local now=Now()
    if now and not Busy(now) then return true end
    if handle and StopSound then
        local ok,result=pcall(StopSound,handle)
        if ok and not (issecretvalue and issecretvalue(result)) and result~=false then stats.stopped=stats.stopped+1; Clear(); return true end
    end
    -- A native client that gave us no stoppable handle may finish this
    -- sub-second sound naturally; retain the guard against overlap.
    return not handle and busyUntil==0
end

function F.SetEnabled(value)
    if type(value)~="boolean" or not Save(F.ENABLED_KEY,value) then return false end
    if not value then F.Stop() end
    return true
end

local function Refuse(reason)
    stats[reason]=stats[reason]+1
    return false,reason
end

local function Emit(event,name,preview)
    local key,spec=Event(event)
    if not spec or not Approved(name) then return Refuse("refused") end
    if name=="None" then return Refuse("silent") end
    local lab=R.TestLab
    if not preview and lab and lab.Runner and lab.Runner.Active and lab.Runner.Active() then return Refuse("quiet") end
    if not preview and not F.GetEnabled() then return Refuse("disabled") end
    if R.QuietScreen and R.QuietScreen.On and R.QuietScreen.On() then return Refuse("quiet") end
    local ui=UI()
    if not preview and key=="window" and ui and ui.reduceSettingsMotion==true then return Refuse("reduced") end
    local now=Now()
    if not now or not PlaySoundFile then return Refuse("refused") end
    local rank=preview and 4 or priority[key]
    local busy=Busy(now)
    -- Dedupe overlapping legacy OnMouseDown and shared committed-action hooks.
    -- A confirmation can interrupt a prior lower-ranked interaction, whereas
    -- repeated clicks cannot retrigger the sound in the same action/window.
    -- A deliberate Play is never swallowed by the click that requested it.
    if preview then
        if busy then F.Stop() end
    else
        if now-lastAttempt<.16 and (not busy or rank<=activePriority) then return Refuse("rateLimited") end
        if busy and (rank<=activePriority or not F.Stop()) then return Refuse("busy") end
    end
    lastAttempt=now
    local path=R:ResolveSound(name,F.GetVolume())
    local info=R.MediaFeedbackSounds[name]
    if not path or not info then return Refuse("refused") end
    local okay,played,soundHandle=pcall(PlaySoundFile,path,"SFX")
    if not okay or (issecretvalue and issecretvalue(played)) or not played then return Refuse("refused") end
    handle=type(soundHandle)=="number" and not (issecretvalue and issecretvalue(soundHandle)) and soundHandle or nil
    busyUntil=now+info.duration+.04
    activePriority=rank
    lastEvent=event
    stats.played=stats.played+1
    if preview then stats.previewed=stats.previewed+1 end
    return true
end

function F.Play(event)
    return Emit(event,F.GetSound(event),false)
end

-- The settings' deliberate "Play" action auditions even if automatic feedback
-- is disabled, respects Quiet Screen and the game's current effects volume,
-- and does not change the selected setting.
function F.Preview(event,name)
    return Emit(event,name or F.GetSound(event),true)
end

function F.Stats()
    local out={ enabled=F.GetEnabled(), volume=F.GetVolume(), lastEvent=lastEvent or "" }
    for key,value in pairs(stats) do out[key]=value end
    return out
end

if R.QuietScreen and R.QuietScreen.OnChange then
    R.QuietScreen.OnChange(function(on) if on then F.Stop() end end)
end
