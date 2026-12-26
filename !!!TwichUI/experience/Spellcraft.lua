-- Elemental Release. All distances are in button widths, positive Y up.
local R = TwichUI
local X = R.Experience
local W = { Recipes = {}, ByID = {} }
R.Spellcraft = W

local function Art(file, pixels, blend, description)
    local id = "spellcraft.effects." .. file:sub(1, -5)
    X.Assets.Define(id, { file = [[media\Spellcraft\Imbuement\]] .. file, width = pixels, height = pixels,
        blend = blend, tint = true, status = "candidate", size = pixels .. " x " .. pixels, want = description })
end

Art("corner_bloom.tga", 64, "ADD", "broad feathered neutral socket illumination")
Art("light_core.tga", 32, "ADD", "short hot point and halo")
Art("micro_glint.tga", 64, "ADD", "fine transient star highlight")
Art("light_dust.tga", 32, "ADD", "small round luminous motes")
Art("ember_head.tga", 32, "ADD", "hot irregular ember and short tail")
Art("ember_streak.tga", 64, "ADD", "directional individual spark with tapered tail")
Art("flame_plume.tga", 128, "ADD", "soft irregular heat plume")
Art("smoke_wisp_a.tga", 128, "BLEND", "feathered translucent advected smoke")
Art("smoke_wisp_b.tga", 128, "BLEND", "different density silhouette for organic motion")
Art("vapor_cloud.tga", 128, "BLEND", "diffuse broken vapor cloud")
Art("mist_cloud.tga", 128, "ADD", "soft scattered magical illumination")
Art("frost_fleck.tga", 64, "ADD", "tiny faceted translucent ice shard")
Art("pollen_mote.tga", 32, "ADD", "organic softly elliptical dust mote")
Art("venom_droplet.tga", 64, "BLEND", "tiny translucent specular magical droplet")

local function School(id, name, color, description, layers)
    local recipe = "spellcraft." .. id
    X.Effects.Define(recipe, { name = name, description = description, status = "candidate", layers = layers })
    local _, _, duration = X.Effects.Cost(recipe)
    local choice = { id = id, school = id, name = name, recipe = recipe, color = color, peak = duration * .46,
        duration = duration }
    W.Recipes[#W.Recipes + 1], W.ByID[id] = choice, choice
end

-- Each school lights two stretches of the physical lip. Only these fixed
-- lights survive reduced motion. The right corners stay clear for text.
local function Edge(x, y, width, height, delay, life, alpha, color)
    return { art = "spellcraft.effects.corner_bloom", path = "stay", delay = delay, life = life,
        size = { 1, 1 }, stretch = { width, height }, move = { x, y, x, y },
        color = color, alpha = alpha, fade = "there", blend = "BLEND" }
end

School("holy", "Holy Filament", { 1, .859, .576 }, "An ivory glint releases rising gold dust", {
    Edge(-.08, .46, 1.18, .31, .0186, .496, .98, { .969, .69, .275 }),
    Edge(-.46, .16, .26, .78, .062, .37, .65),
    { art = "spellcraft.effects.micro_glint", path = "stay", delay = .0806, life = .3286, size = { .203, .419 },
        move = { -.07, .46, -.07, .51 }, rotate = { 0, .419 },
        color = { 1, .957, .82 }, alpha = .87, fade = "there", moves = true },
    { art = "spellcraft.effects.mist_cloud", path = "stay", delay = .062, life = .527, size = { .317, .739 },
        move = { -.28, .45, -.26, .63 }, stretch = { .82, 1.2 },
        color = { 1, .859, .576 }, alpha = .68, fade = "there", blend = "BLEND", moves = true },
    { art = "spellcraft.effects.light_dust", path = "stay", delay = .0868, life = .5208, size = { .162, .095 },
        move = { -.32, .46, -.38, .68 },
        color = { 1, .957, .82 }, alpha = 1, fade = "there", particle = true, moves = true },
    { art = "spellcraft.effects.light_dust", path = "stay", delay = .1178, life = .4898, size = { .162, .101 },
        move = { .13, .46, .2, .65 },
        color = { 1, .859, .576 }, alpha = .98, fade = "there", blend = "BLEND", particle = true, moves = true },
    { art = "spellcraft.effects.light_dust", path = "stay", delay = .1798, life = .4402, size = { .121, .068 },
        move = { -.46, .13, -.48, .48 },
        color = { .969, .69, .275 }, alpha = .9, fade = "there", particle = true, moves = true },
})

School("shadow", "Shadow Wisp", { .616, .365, .886 }, "Two violet wisps drift apart at different speeds", {
    Edge(-.46, .02, .33, 1.12, .0234, .624, .83),
    Edge(-.1, .46, .91, .27, .11, .48, .66),
    { art = "spellcraft.effects.smoke_wisp_a", path = "stay", delay = .0234, life = .7176, size = { .46, .84 },
        move = { -.45, -.16, -.55, .27 }, stretch = { .78, 1.17 }, rotate = { .559, .908 },
        color = { .361, .2, .6 }, alpha = 1, fade = "there", moves = true },
    { art = "spellcraft.effects.smoke_wisp_b", path = "stay", delay = .1248, life = .6552, size = { .37, .818 },
        move = { .09, .45, -.23, .61 }, stretch = { .83, 1.05 }, rotate = { -.349, -.663 },
        color = { .749, .533, 1 }, alpha = .85, fade = "there", moves = true },
    { art = "spellcraft.effects.mist_cloud", path = "stay", delay = .0546, life = .5148, size = { .238, .581 },
        move = { -.38, .45, -.48, .54 }, stretch = { .86, 1 },
        color = { .616, .365, .886 }, alpha = .57, fade = "there", blend = "BLEND", moves = true },
    { art = "spellcraft.effects.light_dust", path = "stay", delay = .195, life = .585, size = { .135, .074 },
        move = { -.46, .18, -.48, .54 },
        color = { .749, .533, 1 }, alpha = .67, fade = "there", blend = "BLEND", particle = true, moves = true },
    { art = "spellcraft.effects.light_dust", path = "stay", delay = .1248, life = .53, size = { .135, .074 },
        move = { .07, .46, -.22, .59 },
        color = { .749, .533, 1 }, alpha = .74, fade = "there", blend = "BLEND", particle = true, moves = true },
})

School("fire", "Ember Burst", { 1, .439, .122 }, "A hot jet scatters embers above a cooling orange plume", {
    Edge(-.21, .46, .96, .31, .015, .4, 1),
    Edge(-.46, .07, .29, .79, .04, .28, .8),
    { art = "spellcraft.effects.flame_plume", path = "stay", delay = .02, life = .405, size = { .422, .792 },
        move = { -.28, .46, -.49, .64 }, stretch = { .76, 1.18 }, rotate = { .611, .96 },
        color = { 1, .439, .122 }, alpha = 1, fade = "there", blend = "BLEND", moves = true },
    { art = "spellcraft.effects.light_core", path = "stay", delay = .04, life = .295, size = { .243, .378 },
        move = { -.28, .46, -.32, .52 },
        color = { 1, .776, .357 }, alpha = 1, fade = "out", moves = true },
    { art = "spellcraft.effects.ember_streak", path = "stay", delay = .075, life = .38, size = { .216, .149 },
        move = { -.31, .46, -.54, .67 }, stretch = { .45, 1.5 }, rotate = { .925, 1.047 },
        color = { 1, .776, .357 }, alpha = 1, fade = "there", particle = true, moves = true },
    { art = "spellcraft.effects.ember_head", path = "stay", delay = .075, life = .405, size = { .23, .108 },
        move = { .05, .46, .18, .66 }, stretch = { .75, 1 }, rotate = { .454, .925 },
        color = { 1, .439, .122 }, alpha = 1, fade = "there", particle = true, moves = true },
    { art = "spellcraft.effects.ember_head", path = "stay", delay = .11, life = .39, size = { .176, .095 },
        move = { -.46, .02, -.55, .29 }, stretch = { .8, 1.1 }, rotate = { 1.257, 1.501 },
        color = { 1, .776, .357 }, alpha = .92, fade = "there", particle = true, moves = true },
})

School("frost", "Frost Glint", { .475, .78, 1 }, "A split flash scatters ice above and below the rim", {
    Edge(-.03, .46, 1.14, .27, .0156, .416, 1),
    Edge(-.06, -.46, 1, .23, .046, .32, .74),
    { art = "spellcraft.effects.micro_glint", path = "stay", delay = .0676, life = .2756, size = { .203, .419 },
        move = { .07, .46, .07, .46 }, rotate = { 0, -.419 },
        color = { .784, .933, 1 }, alpha = 1, fade = "out", moves = true },
    { art = "spellcraft.effects.frost_fleck", path = "stay", delay = .0624, life = .3952, size = { .23, .149 },
        move = { -.25, .46, -.49, .64 }, stretch = { .7, 1.15 }, rotate = { .698, 1.134 },
        color = { .784, .933, 1 }, alpha = 1, fade = "there", blend = "BLEND", particle = true, moves = true },
    { art = "spellcraft.effects.frost_fleck", path = "stay", delay = .0884, life = .3848, size = { .176, .095 },
        move = { .13, .46, .27, .62 }, stretch = { .75, 1.1 }, rotate = { -.454, -.96 },
        color = { .475, .78, 1 }, alpha = .97, fade = "there", blend = "BLEND", particle = true, moves = true },
    { art = "spellcraft.effects.light_dust", path = "stay", delay = .1196, life = .4004, size = { .121, .068 },
        move = { -.09, -.46, -.31, -.59 },
        color = { .784, .933, 1 }, alpha = .98, fade = "there", blend = "BLEND", particle = true, moves = true },
    { art = "spellcraft.effects.mist_cloud", path = "stay", delay = .0676, life = .4004, size = { .264, .66 },
        move = { -.08, -.46, -.14, -.54 },
        color = { .475, .78, 1 }, alpha = .5, fade = "there", blend = "BLEND", moves = true },
})

School("nature", "Verdant Curl", { .6, .855, .306 }, "Pollen floats up through green mist", {
    Edge(-.46, -.08, .31, .96, .0216, .576, .81),
    Edge(-.13, .46, 1, .29, .105, .5, .68),
    { art = "spellcraft.effects.smoke_wisp_a", path = "stay", delay = .0576, life = .6048, size = { .343, .766 },
        move = { -.45, -.22, -.49, .19 }, stretch = { .9, 1.2 }, rotate = { -.436, -.96 },
        color = { .325, .667, .369 }, alpha = .82, fade = "there", moves = true },
    { art = "spellcraft.effects.pollen_mote", path = "arc", delay = .1008, life = .6192, size = { .162, .101 },
        move = { -.09, .43, .16, .62 }, arc = { .22, .32, .042, .035 }, stretch = { .82, 1.1 }, rotate = { -.262, -1.222 },
        color = { .933, .867, .408 }, alpha = .95, fade = "there", blend = "BLEND", particle = true, moves = true },
    { art = "spellcraft.effects.pollen_mote", path = "arc", delay = .1368, life = .576, size = { .203, .121 },
        move = { -.46, .09, -.47, .47 }, arc = { .72, .32, .042, .035 }, stretch = { .82, 1.15 }, rotate = { .454, 1.134 },
        color = { .6, .855, .306 }, alpha = 1, fade = "there", blend = "BLEND", particle = true, moves = true },
    { art = "spellcraft.effects.light_dust", path = "stay", delay = .1944, life = .5256, size = { .108, .068 },
        move = { -.3, .46, -.24, .66 },
        color = { .933, .867, .408 }, alpha = .87, fade = "there", blend = "BLEND", particle = true, moves = true },
    { art = "spellcraft.effects.mist_cloud", path = "stay", delay = .0432, life = .5688, size = { .238, .554 },
        move = { -.2, .46, -.03, .55 },
        color = { .6, .855, .306 }, alpha = .48, fade = "there", blend = "BLEND", moves = true },
})

School("arcane", "Arcane Trace", { .6, .459, 1 }, "Staggered violet glints arc along the top and side", {
    Edge(-.09, .46, 1.06, .29, .018, .48, .88),
    Edge(-.46, -.04, .28, .98, .08, .4, .71),
    { art = "spellcraft.effects.micro_glint", path = "stay", delay = .078, life = .318, size = { .203, .419 },
        move = { -.46, -.11, -.46, -.11 }, rotate = { 0, .419 },
        color = { .863, .827, 1 }, alpha = .93, fade = "there", moves = true },
    { art = "spellcraft.effects.micro_glint", path = "arc", delay = .066, life = .426, size = { .162, .135 },
        move = { -.13, .46, .01, .48 }, arc = { .49, -.46, .185, .095 }, rotate = { .262, 1.222 },
        color = { .6, .459, 1 }, alpha = .98, fade = "there", particle = true, moves = true },
    { art = "spellcraft.effects.micro_glint", path = "arc", delay = .108, life = .438, size = { .162, .128 },
        move = { -.46, .1, -.46, .21 }, arc = { .16, .43, .09, .18 }, rotate = { .436, 1.134 },
        color = { .863, .827, 1 }, alpha = 1, fade = "there", particle = true, moves = true },
    { art = "spellcraft.effects.light_dust", path = "stay", delay = .138, life = .462, size = { .135, .095 },
        move = { -.15, -.46, .11, -.52 },
        color = { .863, .827, 1 }, alpha = 1, fade = "there", blend = "BLEND", particle = true, moves = true },
    { art = "spellcraft.effects.mist_cloud", path = "stay", delay = .072, life = .492, size = { .29, .594 },
        move = { -.22, .46, .08, .53 }, stretch = { 1, .85 },
        color = { .6, .459, 1 }, alpha = .54, fade = "there", moves = true },
})

School("blood", "Crimson Pulse", { .867, .208, .302 }, "Opposing ruby pulses shed red mist and motes", {
    Edge(-.08, -.46, 1.04, .34, .0162, .432, 1),
    Edge(-.09, .46, 1.08, .27, .056, .36, .78),
    { art = "spellcraft.effects.light_core", path = "stay", delay = .0324, life = .2916, size = { .18, .5 },
        move = { -.08, -.46, -.08, -.46 },
        color = { 1, .439, .467 }, alpha = 1, fade = "out", moves = true },
    { art = "spellcraft.effects.vapor_cloud", path = "stay", delay = .0378, life = .4212, size = { .343, .739 },
        move = { -.09, .46, -.09, .56 }, stretch = { 1.1, .75 }, rotate = { .419, .733 },
        color = { .592, .133, .235 }, alpha = .82, fade = "there", moves = true },
    { art = "spellcraft.effects.light_dust", path = "stay", delay = .0756, life = .4536, size = { .162, .101 },
        move = { -.24, -.46, -.43, -.56 },
        color = { 1, .439, .467 }, alpha = 1, fade = "there", particle = true, moves = true },
    { art = "spellcraft.effects.light_dust", path = "stay", delay = .1134, life = .4266, size = { .149, .081 },
        move = { .07, .46, .23, .58 },
        color = { .867, .208, .302 }, alpha = .93, fade = "there", blend = "BLEND", particle = true, moves = true },
})

School("poison", "Venom Dissolve", { .663, .82, .184 }, "Heavy yellow-green vapor sheds two descending drops", {
    Edge(-.46, .01, .33, 1.09, .0234, .624, .87),
    Edge(-.14, -.46, .94, .3, .135, .51, .72),
    { art = "spellcraft.effects.vapor_cloud", path = "stay", delay = .0468, life = .7176, size = { .422, .871 },
        move = { -.46, .18, -.5, -.18 }, stretch = { 1.03, .82 }, rotate = { .175, .785 },
        color = { .459, .639, .184 }, alpha = 1, fade = "there", moves = true },
    { art = "spellcraft.effects.smoke_wisp_b", path = "stay", delay = .078, life = .6162, size = { .304, .686 },
        move = { -.2, -.46, -.08, -.55 }, stretch = { 1, .85 }, rotate = { .663, 1.309 },
        color = { .663, .82, .184 }, alpha = .77, fade = "there", moves = true },
    { art = "spellcraft.effects.venom_droplet", path = "stay", delay = .156, life = .624, size = { .243, .149 },
        move = { -.46, .24, -.53, -.25 }, stretch = { .75, 1.08 }, rotate = { 0, .14 },
        color = { .82, .937, .294 }, alpha = 1, fade = "there", particle = true, moves = true },
    { art = "spellcraft.effects.venom_droplet", path = "stay", delay = .2106, life = .5694, size = { .189, .121 },
        move = { -.12, -.46, -.09, -.65 }, stretch = { .7, 1.14 }, rotate = { -.07, .105 },
        color = { .663, .82, .184 }, alpha = .9, fade = "there", particle = true, moves = true },
    { art = "spellcraft.effects.light_dust", path = "stay", delay = .156, life = .5772, size = { .135, .074 },
        move = { -.46, -.09, -.51, -.38 },
        color = { .82, .937, .294 }, alpha = .77, fade = "there", particle = true, moves = true },
})
