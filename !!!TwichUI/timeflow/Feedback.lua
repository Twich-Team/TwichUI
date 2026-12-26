-- Policy only. The provider owns readiness, Motion owns the short intake
-- window and Experience.Audio owns playback, including explicit auditions.
local R = TwichUI
local C = R.TimeflowConfig
local F = {}
R.TimeflowFeedback = F

local function Level(review)
    if review then return review.audio and review.level or "off" end
    return C.Get("sounds") and C.Get("soundLevel") or "off"
end

local function Play(owner, cue, review, ambient)
    local spec = R.MediaTimeflowSounds[cue]
    if spec and (spec.ambient == true) ~= (ambient == true) then return false end
    local level = Level(review)
    if level == "off" then return false, "off" end
    return R.Experience.Audio.Play("timeflow", cue, "timeflow", level, owner)
end

function F.Stop(owner)
    return R.Experience.Audio.Stop("timeflow", owner)
end

function F.Cancel(view)
    R.Experience.Motion.Cancel(view, "timeflow-intake")
    view.intake = nil
    F.Stop(view)
end

function F.Preview(owner, cue, review)
    local spec = R.MediaTimeflowSounds[cue]
    return Play(owner, cue, review, spec and spec.ambient)
end

-- A single rising glint starts immediately. Select the sound once, near
-- its crest, regardless of how many cooldowns ended in this intake.
local function Flush(view, dt)
    local batch = view.intake
    batch.age = batch.age + dt
    if batch.age + 1e-6 < .11 then return true end
    view.intake = nil
    if view.frame:IsVisible() then
        Play(view, batch.multiple and C.Get("multipleSound") or batch.cue, batch.review)
    end
    return false
end

function F.Complete(view, e, review)
    if e.generation then
        if e.delivered == e.generation then return end
        e.delivered = e.generation
    end
    view:Complete(e)
    if Level(review) == "off" or e.sound == false or not view.frame:IsVisible() then return end
    local cue = type(e.sound) == "string" and e.sound
        or C.Get(e.ready == "important" and "importantSound" or "readySound")
    if cue == "none" or cue == "None" then return end
    if view.intake then
        view.intake.multiple = true
    else
        view.intake = { age = 0, cue = cue, review = review }
        R.Experience.Motion.Clock(view, "timeflow-intake", Flush)
    end
end

function F.Approach(view, e, review)
    if not view.intake and e.sound ~= false and view.frame:IsVisible() and (review or C.Get("advanceWarning")) then
        return Play(view, C.Get("warningSound"), review)
    end
end

-- Supply the common searchable media browser with stable values. Audition
-- buttons use exactly the same mute, level and exclusive voice as completion.
function F.Selector(key, review)
    local spell, ambient = key == "spell", key == "ambientSound"
    return {
        onlyEntries = true, default = spell and "inherit" or C.DEFAULTS[key],
        entries = function()
            local entries = {}
            if spell then entries[1] = { id = "inherit", name = "Use timeline sound" } end
            for _, pair in ipairs(R:SoundChoices(not spell and C.Get(key) or nil, ambient and "conduit" or "timeflow")) do
                local id = pair[1]
                if not spell or id == "None" or R.MediaTimeflowSounds[id] then
                    entries[#entries+1] = { id = id, name = pair[2], path = id ~= "None" and R:ResolveSound(id) or nil }
                end
            end
            return entries
        end,
        playSound = function(id, owner) return F.Preview(owner, id, review) end,
        stopSound = F.Stop,
    }
end
