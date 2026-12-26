-- How present an action bar is: a fight shows it at once, its end waits, and a new fight cancels the wait.
local ROOT = arg and arg[0] and (arg[0]:match("^(.*)[/\\]") or ".") .. "/../!!!TwichUI/" or "../!!!TwichUI/"
local timers, events = {}, {}
C_Timer = {
    After = function(seconds, fn) timers[#timers + 1] = fn end,
    NewTimer = function(seconds, fn)
        local active = true
        timers[#timers + 1] = function() if active then fn() end end
        return { Cancel = function() active = false end }
    end,
}
local function Due() local due = timers timers = {} for _, fn in ipairs(due) do fn() end end
UnitAffectingCombat = function() return false end

local pointerEvents = {}
local button = { HookScript = function(_, event, fn) pointerEvents[event] = fn end }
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

local saved = { fade = "combat", opacity = 100, restOpacity = 20, quietOpacity = 35, livingRole = "standard", fadeSpeed = "soft", fadeWait = "medium" }
local R = {
    ActionBars = { Get = function(_, key) return saved[key] end, IsPrimary = function() return true end },
    ActionButtons = { live = true, Bar = function() return { { button = button } } end, Of = function() return { bar = "bar1" } end },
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
pointerEvents.OnEnter(button)
pointerEvents.OnLeave(button)
pointerEvents.OnEnter(button)
Due()
assert(header.alpha == 1, "re-entering cancels the first fade")
pointerEvents.OnLeave(button)
Due()
assert(Near(header.alpha, 0.2), "leaving again gets a full new linger")
assert(P.Alpha({ mode = "living", full = 1, rest = 0, quiet = 0.3 }, { facts = { resting = true, vehicle = true } }) == 1,
    "a vehicle's bar is never dimmed by where it is")
local policy = { mode = "living", full = 1, quiet = 0.4, rules = P.UTILITY }
local matches = P.Matches
P.Matches = function(_, facts) return facts.combat or facts.place == "dungeon" end
assert(P.Alpha(policy, { facts = { resting = true } }) == 1, "the utility wing stays readable in town")
assert(Near(P.Alpha(policy, { combat = true, facts = { combat = true, target = true } }), 0.7),
    "the utility wing eases back while fighting, even with a target")
assert(P.Alpha(policy, { combat = true, over = true, facts = { combat = true } }) == 1, "hover reveals the wing")
assert(P.Alpha(policy, { combat = true, facts = { combat = true, vehicle = true } }) == 1, "the vehicle takes precedence")
P.Matches = matches
F.Stop()
print("PASSED")
