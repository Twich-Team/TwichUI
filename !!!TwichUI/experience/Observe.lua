-- The Living Forge in the Performance Observatory: gauges it reads on its own schedule. Nothing runs until it asks.

local R = TwichUI
local X = R.Experience
local M, F, K, A, V = X.Motion, X.Effects, X.Context, X.Audio, X.Events

local P = R.Perf
local function Gauge(id, label, kind, read, unit)
    P.Gauge("experience." .. id, { label = label, kind = kind, unit = unit or "count", read = read })
end
Gauge("tweens", "Living Forge: running tweens", "state", function() return (M.Count()) end)
Gauge("started", "Living Forge: tweens started", "state", function() return M.stats.started end)
Gauge("cancelled", "Living Forge: tweens cancelled or replaced", "state", function() return M.stats.cancelled end)
Gauge("refused", "Living Forge: tweens refused (rank or budget)", "state", function() return M.stats.refused end)
Gauge("effects", "Living Forge: effect textures in use", "pool", function() return F.Stats().inUse end)
Gauge("pool", "Living Forge: effect textures made", "pool", function() return F.Stats().made end)
Gauge("suppressed", "Living Forge: effects held back by budget", "state", function() return F.stats.budget end)
Gauge("particles", "Living Forge: particles in flight", "state", F.Particles)
Gauge("peak", "Living Forge: most effect textures at once", "pool", function() return F.stats.peak end)
Gauge("exhausted", "Living Forge: sprites refused at the pool's limit", "pool", function() return F.stats.misses end)
Gauge("stopped", "Living Forge: effects cancelled", "state", function() return F.stats.cancelled end)
Gauge("context", "Living Forge: context changes", "state", function() return K.stats.changes end)
Gauge("sounds", "Living Forge: sounds played", "state", function() return A.stats.played end)
Gauge("soundsHeld", "Living Forge: sounds held back", "state", function()
    local s = A.stats
    return s.gap + s.off + s.preset + s.quiet + s.busy
end)
Gauge("events", "Living Forge: presentation events", "state", function()
    local n = 0
    for _, count in pairs(V.counts) do n = n + count end
    return n
end)
P.Describe("experience.motion", { module = "experience", label = "Easing running tweens", kind = "update" })
