-- Pilot materials. Runtime names mirror the supplied asset manifest.
local R = TwichUI
local X = R.Experience
local Assets = X.Assets
local L = {}
R.LivingInterface = L

L.AURAS = {
    livingholy = { art = "holy", fill = "pearl", color = "FF827153", body = 1.9, flow = 1.2, flowLow = .68, dy = 0, mote = .7 },
    livingblood = { art = "blood", fill = "liquid", color = "FF782D38", body = 1.35, flow = .88, flowLow = .40, dy = 0, mote = .85 },
    livingpoison = { art = "poison", fill = "liquid", color = "FF4D601F", body = 2.3, flow = 1.5, flowLow = .58, dy = 1.6, mote = 1.1 },
}

local prefix = "living-interface/"
local function Register(path, width, height, blend, tint)
    Assets.Define(prefix .. path, {
        file = [[media\living-interface\]] .. path:gsub("/", "\\") .. ".tga",
        width = width, height = height, blend = blend, tint = tint, status = "candidate",
    })
end
local function Pair(path, width, height)
    Register(path, width, height, "ADD", false)
    Register(path .. "_tint", width, height, "ADD", true)
end
for _, name in ipairs({ "holy", "blood", "poison" }) do
    local root = "auraweave/" .. name .. "/"
    Pair(root .. "body", 512, 64)
    Pair(root .. "flow", 512, 64)
    Pair(root .. "endpoint", 64, 128)
    Pair(root .. "particle", 64, 64)
end
local time = "timeflow/chronomancy/"
Pair(time .. "core", 1024, 32)
for _, role in ipairs({ "silk", "veil", "dust" }) do Pair(time .. role, 1024, 64) end
for _, role in ipairs({ "convergence", "orbit", "ripple" }) do Pair(time .. role, 128, 128) end
Pair("shared/glow", 128, 128)
Pair("shared/dust_burst", 128, 128)
Register("shared/mote", 64, 64, "ADD", true)
for _, file in ipairs({ "track_slate", "fill_pearl", "fill_liquid", "fill_satin" }) do
    Register("underlay/" .. file, 512, 32, "BLEND", true)
end

function L.Path(role, tinted)
    return Assets.Path(Assets.Get(prefix .. role .. (tinted and "_tint" or "")))
end

function L.Policy(module, style)
    local options = style.forgePreset and X.Compose(module, style.forgePreset, style.reducedMotion or X.Reduced())
        or X.Resolve(module)
    return options, options.decorative and not options.reduced and not style.reducedMotion
end

-- Local strips and sprites stay beneath the cooldown icons. The shared global
-- effects pool draws above gameplay, so these three sprites are reused by the rail.
L.RAIL = {
    { "veil", 24, .35 }, { "dust", 17, .40 }, { "silk", 20, .76 }, { "core", 7, .72 },
}
L.READY = {
    { "timeflow/chronomancy/convergence", 32, 32, .24, .72 },
    { "timeflow/chronomancy/ripple", 13, 38, .42, .76 },
    { "shared/dust_burst", 24, 38, .52, .52 },
    { "shared/mote", 6, 3, .29, .58 },
}
