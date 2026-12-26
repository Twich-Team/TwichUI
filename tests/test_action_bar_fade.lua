-- How present an action bar is: a fight shows it at once, its end waits, and a new fight cancels the wait.
local ROOT = arg and arg[0] and (arg[0]:match("^(.*)[/\\]") or ".") .. "/../!!!TwichUI/" or "../!!!TwichUI/"
local timers, events = {}, {}
C_Timer = { After = function(seconds, fn) timers[#timers + 1] = fn end }
local function Due() local due = timers timers = {} for _, fn in ipairs(due) do fn() end end
UnitAffectingCombat = function() return false end

local header = { alpha = 1 }
function header:GetAlpha() return self.alpha end
function header:SetAlpha(a) self.alpha = a end
function header:IsVisible() return true end
function header:IsMouseOver() return false end
function header:CreateAnimationGroup()
    local group = { Stop = function() end, Play = function() end }
    function group:CreateAnimation() return setmetatable({}, { __index = function() return function() end end }) end
    return group
end

local saved = { fade = "combat", opacity = 100, restOpacity = 20, quietOpacity = 35, fadeSpeed = "soft", fadeWait = "medium" }
local R = {
    ActionBars = { Get = function(_, key) return saved[key] end },
    ActionButtons = { live = true, Bar = function() return {} end, Of = function() end },
    ActionBarFrames = { headers = { bar1 = header } },
    Experience = { Reduced = function() return false end },
}
TwichUI = R
function R:On(event, fn) events[event] = fn end
function R:Off(event) events[event] = nil end
assert(loadfile(ROOT .. "experience/Presence.lua"))()
assert(loadfile(ROOT .. "actionbars/Fade.lua"))()
local F, P = R.ActionBarFade, R.Experience.Presence

local function Near(a, b) return math.abs(a - b) < 0.001 end
F.Apply("bar1")
assert(Near(header.alpha, 0.2), "out of a fight it rests")
events.PLAYER_REGEN_DISABLED("PLAYER_REGEN_DISABLED")
assert(header.alpha == 1, "a fight shows it at once")
events.PLAYER_REGEN_ENABLED("PLAYER_REGEN_ENABLED")
assert(header.alpha == 1, "its end waits")
events.PLAYER_REGEN_DISABLED("PLAYER_REGEN_DISABLED")
Due()
assert(header.alpha == 1, "and a new fight cancels the wait")
events.PLAYER_REGEN_ENABLED("PLAYER_REGEN_ENABLED")
Due()
assert(Near(header.alpha, 0.2), "then it rests")
assert(P.Alpha({ mode = "living", full = 1, rest = 0, quiet = 0.3 }, { facts = { resting = true, vehicle = true } }) == 1,
    "a vehicle's bar is never dimmed by where it is")
F.Stop()
print("PASSED")
