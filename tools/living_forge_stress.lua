-- Offline stress of the shared effect engine: what it keeps, gives back and refuses under load. Lua time and Lua memory
-- only, on this machine with stand-in textures: not frame times. In game, use /tui dev obs.
--   lua5.1 tools/living_forge_stress.lua          from the repository root
local ROOT = "!!!TwichUI/"
local quiet = function() end
local function Region()
    local r = { x = 100, y = 100, w = 40, h = 40, shown = true }
    function r:IsVisible() return self.shown end
    function r:GetCenter() return self.x, self.y end
    function r:GetWidth() return self.w end
    function r:GetHeight() return self.h end
    function r:GetEffectiveScale() return 1 end
    function r:CreateTexture() return Region() end
    return setmetatable(r, { __index = function() return quiet end })
end
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
GetTime = function() return 0 end
CreateFrame, UIParent = Region, Region()
C_Timer = { After = quiet }
local R = { PATH = "", Look = { Motion = { Enabled = function() return true end } }, Perf = { on = false }, On = quiet, Off = quiet }
TwichUI = R
R.UIFeedback = { Play = function() return true end }
assert(loadfile(ROOT .. "design/Tokens.lua"))()
R.DesignTheme = { Tokens = R.DesignTokens }
TwichUIDB = { ui = {} }
for _, file in ipairs({ "Config", "Events", "Motion", "Audio", "Anchors", "Assets", "Effects", "Recipes" }) do
    assert(loadfile(ROOT .. "experience/" .. file .. ".lua"))()
end
local X = R.Experience
local M, F, N = X.Motion, X.Effects, X.Anchors
local a, b = Region(), Region()
b.x, b.y = 800, 400
N.Register("a", { frame = a })
N.Register("b", { frame = b })

local IDS = { "ready.flare", "ready.sparks", "ready.mist", "ability", "coins", "orb", "progress", "spark" }
local function Ask(i)
    local id = IDS[(i - 1) % #IDS + 1]
    return F.Play(id, F.RECIPES[id].travel and { from = "a", to = "b", silent = true } or { at = "a" })
end
local function Run(seconds, each)
    local frames, total, worst, particles, textures = 0, 0, 0, 0, 0
    while frames < seconds * 60 do
        frames = frames + 1
        if each then each(frames) end
        b.x = 800 + frames % 120   -- a destination that moves
        local start = os.clock()
        M.Advance(1 / 60)
        local ms = (os.clock() - start) * 1000
        total, worst = total + ms, math.max(worst, ms)
        particles = math.max(particles, F.Particles())
        textures = math.max(textures, F.Stats().inUse)
    end
    return total / frames, worst, particles, textures
end
local function Memory() collectgarbage() collectgarbage() return collectgarbage("count") end

print("| Load | Preset | Asked | Held back | Most particles | Most textures | Mean ms | Worst ms | Left in use |")
print("| --- | --- | --- | --- | --- | --- | --- | --- | --- |")
for _, preset in ipairs({ "refined", "cinematic" }) do
    X.Set("preset", preset)
    for _, count in ipairs({ 1, 5, 20, 50 }) do
        local before = F.stats.budget
        for i = 1, count do Ask(i) end
        local mean, worst, particles, textures = Run(2)
        print(("| %d at once | %s | %d | %d | %d | %d | %.3f | %.3f | %d |"):format(count, preset, count,
            F.stats.budget - before, particles, textures, mean, worst, F.Stats().inUse))
    end
    local asked, before = 0, F.stats.budget
    local mean, worst, particles, textures = Run(60, function(frame)
        if frame % 6 == 0 then asked = asked + 1 Ask(asked) end
        if frame % 90 == 0 then F.CancelAll() end
    end)
    F.CancelAll()
    print(("| 10 a second for 60 s, cancelled every 1.5 s | %s | %d | %d | %d | %d | %.3f | %.3f | %d |"):format(preset, asked,
        F.stats.budget - before, particles, textures, mean, worst, F.Stats().inUse))
end
X.Set("preset", "cinematic")
local first = Memory()
local marks = {}
for round = 1, 5 do
    for i = 1, 2000 do
        Ask(i)
        M.Advance(0.05)
        if i % 37 == 0 then F.CancelAll() end
        if i % 101 == 0 then X.Set("preset", i % 202 == 0 and "cinematic" or "refined") end
    end
    F.CancelAll()
    marks[round] = ("%.0f"):format(Memory())
end
print(("\nLua memory after each 2,000 plays with cancels and preset changes: %.0f KB at the start, then %s KB."):format(first,
    table.concat(marks, ", ")))
local s = F.Stats()
print(("Pool: %d textures made (limit %d), %d in use, %d refused at the limit; %d tweens left."):format(s.made, X.HARD_LIMIT,
    s.inUse, s.misses, (M.Count())))
