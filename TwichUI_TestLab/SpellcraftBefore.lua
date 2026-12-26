-- Frozen 2b6dab761811 comparison data. Only loaded by Test Lab, never selectable in Workshop.
local R = TwichUI
local X = R.Experience
if not (X and X.Assets and X.Effects and X.Effects.Define) then return end
local before = {}
R.TestLab.SpellcraftBefore = before

local function School(id, name, file, color, peak, description, layers)
    local art = "review.accent." .. id
    local recipe = "review.before." .. id
    X.Assets.Define(art, { file = [[Interface\AddOns\TwichUI_TestLab\media\Spellcraft\Before\]] .. file, width = 128, height = 128,
        blend = "BLEND", tint = true, status = "candidate", size = "128 x 128", want = name .. " socket accent" })
    local choice = { id = id, school = id, name = name, recipe = recipe, color = color, peak = peak }
    before[id] = choice
    for _, layer in ipairs(layers) do if not layer.art then layer.art = art end end
    X.Effects.Define(recipe, { name = "Before · " .. name, description = description, status = "experimental", layers = layers })
end

-- The first layer in each recipe is a stationary, short accent that also
-- reads with reduced motion. Moving layers break away from the same mark.
School("holy", "Holy Filament", "holy_accent.tga", { 1, .87, .54 }, .18, "Golden threads gather and lift into radiant motes", {
    { path = "stay", life = .52, size = { 1.36, 1.36 }, move = { -.05, .08, -.05, .08 }, alpha = .94, fade = "there" },
    { path = "stay", delay = .065, life = .32, size = { .68, 1.08 }, move = { .17, .22, .17, .48 }, rotate = { -.12, .13 },
        alpha = .61, fade = "hold", moves = true },
    { art = "ember", path = "rise", count = 2, delay = .095, stagger = .055, life = .34, size = { .36, .16 },
        color = { 1, .95, .72 }, lift = .50, spread = .58, alpha = .99, fade = "hold", particle = true, moves = true },
})

School("shadow", "Shadow Wisp", "shadow_accent.tga", { .70, .48, .98 }, .22, "A violet curl drifts into dissolving shadow", {
    { path = "stay", life = .58, size = { 1.32, 1.32 }, move = { -.14, .13, -.14, .13 }, alpha = .90, fade = "there" },
    { art = "smoke", path = "arc", arc = { .31, -.36, .60, .42 }, delay = .055, life = .49, size = { .64, .95 },
        color = { .36, .18, .56 }, move = { -.09, .17, .12, .22 }, alpha = .69, fade = "hold", moves = true },
    { path = "stay", delay = .12, life = .32, size = { .84, 1.08 }, move = { -.30, .23, -.46, .54 },
        rotate = { -.27, -.72 }, alpha = .75, fade = "out", moves = true },
})

School("fire", "Ember Burst", "fire_accent.tga", { 1, .66, .28 }, .145, "Orange-gold rays break upward and outward from one corner", {
    { path = "stay", life = .43, size = { 1.38, 1.38 }, move = { .10, .09, .10, .09 }, alpha = .97, fade = "hold" },
    { art = "ember", path = "stay", delay = .02, life = .31, size = { .42, .16 }, stretch = { 1.16, .58 }, rotate = { .64, .40 },
        move = { .30, .35, .83, .68 }, color = { 1, .81, .43 }, alpha = 1, fade = "out", particle = true, moves = true },
    { art = "ember", path = "stay", delay = .065, life = .35, size = { .32, .13 }, stretch = { .85, 1.30 }, rotate = { -.26, .29 },
        move = { .36, .39, .57, .76 }, alpha = 1, fade = "hold", particle = true, moves = true },
})

School("frost", "Frost Glint", "frost_accent.tga", { .62, .88, 1 }, .17, "A blue-white crystalline branch splits into angular ice glints", {
    { path = "stay", life = .46, size = { 1.44, 1.44 }, move = { -.08, .05, -.08, .05 }, alpha = .98, fade = "hold" },
    { path = "stay", delay = .065, life = .23, size = { .42, .55 }, move = { -.42, .34, -.63, .55 },
        rotate = { .39, .68 }, color = { .86, .97, 1 }, alpha = .94, fade = "there", particle = true, moves = true },
    { path = "stay", delay = .105, life = .26, size = { .37, .45 }, move = { .35, .40, .63, .57 },
        rotate = { -.36, -.67 }, color = { .46, .76, 1 }, alpha = .84, fade = "out", particle = true, moves = true },
})

School("nature", "Verdant Curl", "nature_accent.tga", { .65, 1, .42 }, .23, "A green tendril unfurls into softly curving leaves", {
    { path = "stay", life = .60, size = { 1.34, 1.34 }, move = { -.06, .12, -.06, .12 }, alpha = .95, fade = "there" },
    { path = "arc", arc = { .47, -.29, .52, .50 }, delay = .08, life = .46, size = { .57, .93 }, move = { 0, .04, .10, .18 },
        rotate = { -.40, .45 }, color = { .52, .86, .28 }, alpha = .85, fade = "hold", moves = true },
    { art = "ember", path = "arc", arc = { .47, -.47, .70, .57 }, delay = .13, life = .42, size = { .38, .21 },
        stretch = { 1.40, .58 }, rotate = { -.42, .70 }, color = { .74, 1, .43 },
        alpha = .89, fade = "there", particle = true, moves = true },
})

School("arcane", "Arcane Trace", "arcane_accent.tga", { .74, .69, 1 }, .20, "Violet-blue geometry turns around the socket in two deliberate traces", {
    { path = "stay", life = .48, size = { 1.33, 1.33 }, alpha = .96, fade = "hold" },
    { path = "arc", arc = { .13, .72, .62, .57 }, count = 2, delay = .035, life = .41, size = { .45, .48 },
        rotate = { -.15, .84 }, color = { .56, .67, 1 }, alpha = .87, fade = "hold", particle = true, moves = true },
})

School("blood", "Crimson Pulse", "blood_accent.tga", { 1, .37, .46 }, .13, "A concentrated crimson slash releases one fast outward pressure wave", {
    { path = "stay", life = .37, size = { 1.40, 1.40 }, move = { .03, .11, .03, .11 }, alpha = .96, fade = "hold" },
    { path = "stay", delay = .028, life = .29, size = { 1.05, 1.71 }, move = { .06, .12, .10, .21 },
        rotate = { -.05, -.22 }, color = { .95, .26, .37 }, alpha = .72, fade = "out", moves = true },
})

School("poison", "Venom Dissolve", "poison_accent.tga", { .44, 1, .63 }, .23, "Emerald beads separate and dissolve into rising green vapor", {
    { path = "stay", life = .59, size = { 1.34, 1.34 }, move = { .06, .14, .06, .14 }, alpha = .91, fade = "there" },
    { art = "smoke", path = "stay", delay = .11, life = .48, size = { .51, .94 }, move = { .36, .35, .57, .61 },
        color = { .18, .64, .39 }, alpha = .63, fade = "hold", moves = true },
    { art = "ember", path = "rise", count = 2, delay = .13, stagger = .075, life = .31, size = { .34, .16 },
        move = { .28, -.02, .44, .07 }, color = { .49, .95, .57 }, lift = .30, spread = .39,
        alpha = .96, fade = "there", particle = true, moves = true },
})
