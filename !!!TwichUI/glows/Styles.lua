-- Shared presentation choices for procs, Action Bar Glows and Reminders.
local R = TwichUI
local S = { ByID = {}, METAL = "living-metal-v2", QUIET = "living-metal", METAL_COLOR = "ffffcf87",
    SPEED = { 25, 300 }, HALO = { 0, 150 }, TRAIL = { 0, 150 } }
R.GlowStyles = S

S.LIVING = {
    { S.METAL, "Illuminated Metal", tone = "bright", tint = { 1, .81, .53 }, colorable = true },
    { S.QUIET, "Quiet / Competitive", tone = "bright", tint = { 1, .81, .53 } },
    { "living-signal", "Forged Signal", tone = "forged", tint = { .45, .69, 1 }, marker = true },
    { "living-class", "Class Imbuement", class = true },
    { "living-holy", "Holy Radiance", school = "holy" },
    { "living-arcane", "Arcane Trace", school = "arcane" },
    { "living-fire", "Ember", school = "fire" },
    { "living-frost", "Frost", school = "frost" },
    { "living-nature", "Verdant", school = "nature" },
    { "living-shadow", "Shadow", school = "shadow" },
    { "living-blood", "Crimson", school = "blood" },
    { "living-poison", "Venom", school = "poison" },
    { "living-custom", "Custom Illumination", custom = true },
}
for _, choice in ipairs(S.LIVING) do
    choice[3] = choice.custom and "An illuminated metal rim in your chosen color."
        or "Illuminates the button's metal rim for as long as the condition holds."
    S.ByID[choice[1]] = choice
end

function S.Append(list, idsOnly)
    for _, choice in ipairs(S.LIVING) do list[#list + 1] = idsOnly and choice[1] or choice end
    return list
end

function S.UsesColor(look)
    local recipe = S.ByID[look]
    return not recipe or recipe.custom == true or recipe.colorable == true
end

-- The approved material has its own tint. The default swatch represents it
-- without desaturating the underlying bevel as a custom tint would.
function S.MetalTint(look, color)
    if look == S.METAL and color and color:lower() ~= S.METAL_COLOR then return color end
end

local CLASS_SCHOOL = {
    DEATHKNIGHT = "blood", DEMONHUNTER = "shadow", DRUID = "nature", EVOKER = "fire", HUNTER = "nature",
    MAGE = "arcane", MONK = "nature", PALADIN = "holy", PRIEST = "holy", ROGUE = "poison",
    SHAMAN = "frost", WARLOCK = "shadow", WARRIOR = "fire",
}

function S.Material(recipe)
    local school = recipe.school
    if recipe.class then
        local _, class = UnitClass("player")
        if not (issecretvalue and issecretvalue(class)) then school = CLASS_SCHOOL[class] end
        school = school or "holy"
    end
    local palette = school and R.Spellcraft.ByID[school]
    return recipe.tone or "bright", palette and palette.color or recipe.tint, school
end

local ACCENTS = { fire = "ember_head", frost = "frost_fleck", nature = "pollen_mote", blood = "light_core",
    shadow = "smoke_wisp_a", poison = "venom_droplet" }

function S.Accent(school)
    return "spellcraft.effects." .. (ACCENTS[school] or "micro_glint")
end

function S.Scratch(style)
    local result = { look = S.METAL, color = S.METAL_COLOR, opacity = 100,
        size = 100, speed = 100, motion = "moving", thickness = 2, halo = 100, trail = 100 }
    for key, value in pairs(style or {}) do result[key] = value end
    return result
end
