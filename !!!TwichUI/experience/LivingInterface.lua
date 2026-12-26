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
local function Register(path, width, height, blend, tint, namespace)
    local id = (namespace or prefix) .. path
    Assets.Define(id, {
        file = [[media\]] .. id:gsub("/", "\\") .. ".tga",
        width = width, height = height, blend = blend, tint = tint, status = "candidate",
        alphaMode = namespace and blend=="BLEND" and "straight-variable" or nil,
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

-- The straight-alpha body and its guarded animation are mutually exclusive.
-- The StatusBar owns the crop. Tinted sheets use identical coverage.
-- Motion in the artwork's own space. Positive x travels toward the tip.
-- Offsets are authored at 18px and mirrored with the material. Light colors
-- sample the painted highlights, or inherit the player's tint.
-- The manifest provides a rough tip. Each crest uses the last bright
-- stroke of its own 128x64 painting, in texels from the upper left.
L.PAINTED = {
    holy = {cycle=5.2, light="FFFFDA91", drift={5,1}, beat=2.4, crest={beat=1.68, x=108, y=43},
        mote={life=2.24, delay=.18, inset=44, size=10, x=8, y=7, turn=47, arc=3, seed=.32, grow=1.09, peak=.34},
        glint={life=1.27, delay=.73, inset=64, x=6, y=5, size=6},
        release={life=.49, x=8, y=6, turn=26, grow=1.36}},
    shadow = {cycle=4.8, light="FFC08AFF", drift={-11,2}, beat=2.1, crest={beat=1.45, x=110, y=43},
        mote={life=3.16, delay=.43, inset=36, size=16, x=-18, y=1, turn=-143, arc=3, seed=1.12, grow=.32, peak=.32},
        release={life=.53, x=-9, y=1, turn=-138, grow=.24}},
    fire = {cycle=2.8, light="FFFF882E", drift={9,2}, beat=.92, crest={beat=.41, x=111, y=42},
        mote={life=.86, delay=.29, inset=34, size=10, x=8, y=12, turn=-32, arc=-2, seed=.88, grow=.23, peak=.18},
        glint={life=.51, delay=1.17, inset=26, x=6, y=9, size=6},
        release={life=.32, x=6, y=11, turn=-36, grow=.28}},
    frost = {cycle=4.5, light="FF83DFFF", drift={-3,0}, beat=2, crest={beat=.92, x=110, y=42},
        mote={life=2.64, delay=.72, inset=58, size=11, x=-12, y=-4, turn=62, arc=2, seed=.55, grow=.94, peak=.62},
        glint={life=.58, delay=2.08, inset=51, x=-2, y=0, size=6},
        release={life=.4, x=4, y=-6, turn=74, grow=.47}},
    nature = {cycle=5.7, light="FFC4F96D", drift={-7,-2}, beat=2.8, crest={beat=1.78, x=110, y=38},
        mote={life=3.05, delay=.26, inset=55, size=12, x=20, y=-5, turn=86, arc=4, seed=.34, grow=1.08, peak=.55},
        glint={life=1.73, delay=.91, inset=36, x=-10, y=7, size=5},
        release={life=.56, x=12, y=-3, turn=82, grow=.65}},
    arcane = {cycle=4.2, light="FFB59AFF", drift={10,-1}, beat=1.4, crest={beat=.68, x=110, y=38},
        mote={life=1.96, delay=.53, inset=62, size=12, x=46, y=2, turn=165, arc=-3, seed=.42, grow=1.19, peak=.69},
        release={life=.37, x=-8, y=0, turn=120, grow=.12}},
    blood = {cycle=4, light="FFFF4545", drift={4,-2}, beat=1.6, crest={beat=.96, x=111, y=34},
        mote={life=1.41, delay=.64, inset=31, size=11, x=-2, y=-12, turn=6, arc=0, seed=.38, grow=1.13, peak=.64, ease="IN"},
        release={life=.36, x=-2, y=-10, turn=8, grow=.63}},
    poison = {cycle=5, light="FFC3F548", drift={-4,2}, beat=2.3, crest={beat=1.25, x=110, y=34},
        mote={life=2.19, delay=.34, inset=51, size=11, x=-4, y=9, turn=19, arc=3, seed=.31, grow=1.48, peak=.81},
        release={life=.45, x=2, y=5, turn=12, grow=1.84}},
}
local painted = "living-interface-v2/"
local function PaintedPair(path, width, height, blend)
    Register(path, width, height, blend, false, painted)
    Register(path .. "_tint", width, height, blend, true, painted)
end
for name, recipe in pairs(L.PAINTED) do
    local root = "auraweave/" .. name .. "/"
    PaintedPair(root .. "micro_edge",256,128,"BLEND")
    PaintedPair(root .. "micro_dissolve",256,128,"BLEND")
    PaintedPair(root .. "micro_mote_a",64,64,"BLEND")
    PaintedPair(root .. "micro_mote_b",64,64,"BLEND")
    PaintedPair(root .. "body", 512, 64, "BLEND")
    PaintedPair(root .. "detail", 512, 64, "ADD")
    PaintedPair(root .. "endpoint", 128, 64, "ADD")
    PaintedPair(root .. "particle", 64, 64, "ADD")
    for _, suffix in ipairs({"", "_tint"}) do
        local id = painted .. root .. "body_loop" .. suffix
        Assets.Define(id, {
            file = [[media\]] .. id:gsub("/", "\\") .. ".tga", width=1024, height=512,
            blend="BLEND", alphaMode="straight-variable", tint=suffix~="", status="candidate",
            sheet={columns=4, rows=16, frames=64, fps=64/recipe.cycle, guard=2,
                insetX=2.5/1024, insetY=2.5/512, spanX=251/1024, spanY=27/512},
        })
    end
end
for _,name in ipairs({"apply_sweep","refresh_wave","silk_filament","stack_flare",
    "core_glow","energy_ripple","particle_burst","dust_cloud"}) do
    local square=name=="stack_flare" or name=="core_glow"
    local strip=name=="apply_sweep" or name=="refresh_wave" or name=="silk_filament"
    Register("shared/micro_"..name,square and 128 or 256,strip and 64 or 128,"BLEND",true,painted)
end
PaintedPair(time .. "woven_current", 1024, 64, "ADD")
PaintedPair(time .. "secondary_current", 1024, 64, "ADD")
PaintedPair(time .. "packet", 128, 32, "ADD")
PaintedPair(time .. "packet_soft", 128, 32, "ADD")

function L.PaintedPath(role, tint)
    return Assets.Path(Assets.Get(painted .. role .. (tint and "_tint" or "")))
end

function L.Policy(module, style)
    local options = style.forgePreset and X.Compose(module, style.forgePreset, style.reducedMotion or X.Reduced())
        or X.Resolve(module)
    return options, options.decorative and not options.reduced and not style.reducedMotion
end

-- Local strips and sprites stay beneath the cooldown icons. The shared global
-- effects pool draws above gameplay, so the rail reuses its own local sprites.
L.RAIL = {
    { "veil", 24, .35 }, { "dust", 17, .40 }, { "silk", 20, .76 }, { "core", 7, .72 },
}
L.READY = {
    { "timeflow/chronomancy/convergence", 32, 32, .24, .72 },
    { "timeflow/chronomancy/ripple", 13, 38, .42, .76 },
    { "shared/dust_burst", 24, 38, .52, .52 },
    { "shared/mote", 6, 3, .29, .58 },
}

-- A short inward streak meets the fixed star, then the ring and dust open.
-- Only a qualified completion (or an explicit Studio sample) requests this.
L.PAINTED_READY = {
    { "timeflow/chronomancy/convergence", 35, 87, .37, .84, delay=.045 },
    { "timeflow/chronomancy/ripple", 23, 105, .51, 1, delay=.09 },
    { "shared/dust_burst", 31, 96, .48, .98, delay=.12 },
    { "shared/mote", 7, 3, .29, .65, delay=.09 },
    { "timeflow/chronomancy/packet", 44, 16, .18, 1, inward=true },
}
