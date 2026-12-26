-- The Living Forge: one door for feedback sounds. Interface clicks stay R.UIFeedback's (design/Sound.lua); this adds
-- the gameplay categories, their gaps and ranks, and the preset's say. The client can play a file and nothing more:
-- there is no per-sound volume and no mixing, so a category is only on or off.
--
--   A.Play(category, sound)      sound: a LibSharedMedia or TwichUI sound name; nil or "none" is silence

local R = TwichUI
local X = R.Experience
local A = {}
X.Audio = A

-- ui: the interface feedback event it is. rank: what may follow what inside the shared gap. essential: kept by the
-- Competitive preset.
A.CATEGORIES = {
    click = { ui = "select" }, selection = { ui = "select" }, confirm = { ui = "confirm" }, cancel = { ui = "cancel" },
    error = { ui = "warning" },
    ready = { rank = 2, gap = 1.0 },
    proc = { rank = 3, gap = 1.5, essential = true },
    warning = { rank = 5, gap = 1.0, essential = true },
    reward = { rank = 2, gap = 0.8 }, currency = { rank = 1, gap = 0.8 }, item = { rank = 2, gap = 0.8 },
    progress = { rank = 2, gap = 2.0 }, notification = { rank = 3, gap = 2.0, essential = true },
}
A.SHARED_GAP = 0.15
local last, lastAny, lastRank = {}, -100, 0
A.stats = { played = 0, gap = 0, off = 0, preset = 0, quiet = 0, silent = 0, busy = 0 }

local function No(why) A.stats[why] = A.stats[why] + 1 return false, why end

function A.Play(category, sound, module)
    local spec = A.CATEGORIES[category]
    if not spec then return false, "category" end
    if spec.ui then return R.UIFeedback.Play(spec.ui) end
    if not sound or sound == "none" or sound == "None" then return No("silent") end
    local view = X.Resolve(module)
    if not view.sounds then return No("off") end
    if view.soundLevel == "essential" and not spec.essential then return No("preset") end
    if R.QuietScreen and R.QuietScreen.On and R.QuietScreen.On() then return No("quiet") end
    local now = GetTime()
    if last[category] and now - last[category] < spec.gap then return No("gap") end
    if now - lastAny < A.SHARED_GAP and spec.rank <= lastRank then return No("busy") end
    local path = R:ResolveSound(sound)
    if not path then return No("silent") end
    last[category], lastAny, lastRank = now, now, spec.rank
    PlaySoundFile(path, "SFX")
    A.stats.played = A.stats.played + 1
    return true
end
function A.Reset() wipe(last) lastAny, lastRank = -100, 0 end
