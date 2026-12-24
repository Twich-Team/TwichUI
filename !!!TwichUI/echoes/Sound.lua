-- TwichUI: Echoes of Faith, sound cues
-- One optional sound for a jump, the last charge, running out unused and losing the recipient. All off by default.
-- What counts is Model.lua's Cue (never a guess); the sounds are TwichUI's sound list (modules/Media.lua). The simulated
-- preview plays them too, so a choice can be heard without a fight.

local R = TwichUI
local E, M, C = R.Echoes, R.EchoesModel, R.EchoesConfig
local S = {}
R.EchoesSound = S

function S.Play(name)
    if not name or name == C.NO_SOUND or not PlaySoundFile or not R.ResolveSound then return false end
    local file = R:ResolveSound(name)
    if not file then return false end
    return PlaySoundFile(file, "SFX") and true or false
end

E.Subscribe(function(view, events)
    local cue = M.Cue(events, view)
    if cue and (E.IsPreview() or E.Enabled()) then S.Play(C.Get(C.CUES[cue])) end
end)
