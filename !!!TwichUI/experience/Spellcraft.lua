-- The eight Imbuement patterns use the Living Forge pool and motion policy.
local R = TwichUI
local X = R.Experience
local W = { Recipes = {}, ByID = {} }
R.Spellcraft = W

local function Accent(id, name, file, tint, life, shape, accentAlpha, detail)
    local art = "spellcraft.accent." .. id
    local recipe = "spellcraft." .. id
    X.Assets.Define(art, { file = [[media\Spellcraft\Imbuement\]] .. file, width = 128, height = 128,
        blend = "ADD", tint = true, status = "candidate", size = "128 x 128", want = name .. " socket accent" })
    local color = { tonumber(tint:sub(1, 2), 16) / 255, tonumber(tint:sub(3, 4), 16) / 255, tonumber(tint:sub(5, 6), 16) / 255 }
    local choice = { id = id, school = id, name = name, recipe = recipe, color = color }
    W.Recipes[#W.Recipes + 1], W.ByID[id] = choice, choice
    X.Effects.Define(recipe, { name = name, description = "One localized " .. id .. " action socket cue", status = "candidate", layers = {
        { art = art, path = "stay", life = life, size = shape, alpha = accentAlpha, fade = "there" }, detail,
    } })
end

Accent("holy", "Holy Filament", "holy_accent.tga", "F5D7A2", .42, { .95, 1.08 }, .66,
    { art = "ember", path = "rise", count = 2, delay = .04, stagger = .07, life = .31, size = { .13, .06 },
        alpha = .55, fade = "out", lift = .26, spread = .18, particle = true, moves = true })
Accent("shadow", "Shadow Wisp", "shadow_accent.tga", "AA88D5", .48, { 1.1, .92 }, .64,
    { art = "smoke", path = "stay", life = .43, size = { .30, .16 }, alpha = .20, fade = "there",
        move = { .34, .29, .12, .11 }, particle = true, moves = true })
Accent("fire", "Ember Burst", "fire_accent.tga", "E99A53", .35, { .90, 1.08 }, .66,
    { art = "ember", path = "burst", count = 2, life = .29, size = { .14, .05 }, alpha = .73,
        fade = "out", spread = .49, fall = .2, particle = true, moves = true })
Accent("frost", "Frost Glint", "frost_accent.tga", "9ACBD9", .40, { .98, 1.02 }, .62,
    { art = "ember", path = "stay", delay = .08, life = .22, size = { .16, .04 }, alpha = .68, fade = "out",
        move = { .30, .30, .47, .39 }, particle = true, moves = true })
Accent("nature", "Verdant Curl", "nature_accent.tga", "9FBD76", .50, { 1.04, .98 }, .61,
    { art = "ember", path = "rise", count = 2, delay = .10, stagger = .08, life = .30, size = { .12, .08 },
        alpha = .52, fade = "there", lift = .23, spread = .30, particle = true, moves = true })
Accent("arcane", "Arcane Trace", "arcane_accent.tga", "B5A0DA", .42, { .89, 1.05 }, .63,
    { art = "glow", path = "stay", life = .37, size = { .34, .54 }, alpha = .16, fade = "out",
        move = { .29, -.28, .36, -.14 }, rotate = { -.25, .21 }, moves = true })
Accent("blood", "Crimson Pulse", "blood_accent.tga", "BC6267", .38, { .90, 1.07 }, .66,
    { art = "glow", path = "stay", life = .34, size = { .42, .60 }, alpha = .19, fade = "there", moves = true })
Accent("poison", "Venom Dissolve", "poison_accent.tga", "A8B96B", .45, { .97, 1.02 }, .59,
    { art = "ember", path = "stay", count = 2, delay = .06, stagger = .10, life = .27, size = { .13, .06 },
        alpha = .58, fade = "out", move = { .31, -.02, .42, -.39 }, particle = true, moves = true })
