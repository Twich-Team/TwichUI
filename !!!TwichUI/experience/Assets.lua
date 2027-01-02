-- The Living Forge: the art effects are made of. A recipe names an asset id and never a file, so new artwork is dropped in
-- by changing one entry here (or registering over it) and no recipe changes. docs/living-forge-assets.md is made from this
-- list by tools/living_forge_catalog.lua.
--
--   S.Define(id, {
--     file = "media\\..." (ours, under the addon) or "Interface\\..." (the game's),
--     width, height            the picture's pixels
--     blend = "ADD" | "BLEND"  how it is drawn unless a layer says otherwise
--     tint = true              a neutral picture the recipe colors; false keeps the picture's own colors
--     sheet = { columns, rows, frames, fps, once }   frames left to right, top to bottom; fps paces them unless the layer
--                              sets cycles; once = stop on the last frame rather than begin again
--     mask = file              an alpha mask held over the sprite (the client's own texture mask)
--     status = "provisional" | "candidate" | "missing" | "approved" | "game"  (candidate: final art, not yet approved in game)
--     want = "what the final art should be", size = "128 x 128", fallback = assetId })
--   S.Get(id) -> the spec that will draw: the entry, or its fallback while it has no file

local R = TwichUI
local X = R.Experience
local S = {}
X.Assets = S

S.LIST, S.ORDER = {}, {}
S.STATUS = { provisional = true, candidate = true, missing = true, approved = true, game = true }

function S.Define(id, spec)
    if type(id) ~= "string" or type(spec) ~= "table" or not S.STATUS[spec.status or ""] then return false end
    local sheet = spec.sheet
    if sheet and not ((sheet.columns or 0) >= 1 and (sheet.rows or 0) >= 1) then return false end
    if not S.LIST[id] then S.ORDER[#S.ORDER + 1] = id end
    spec.id = id
    S.LIST[id] = spec
    return true
end

function S.Get(id)
    local spec, hops = S.LIST[id], 0
    while spec and not spec.file and spec.fallback and hops < 4 do
        spec, hops = S.LIST[spec.fallback], hops + 1
    end
    return spec and spec.file and spec or nil
end

function S.Path(spec)
    local file = spec.file
    return file:find("^Interface") and file or R.PATH .. file
end

-- The part of a sheet one frame is, as texture coordinates. frame counts from 0.
function S.Coords(sheet, frame)
    local columns, rows = sheet.columns, sheet.rows
    local column, row = frame % columns, math.floor(frame / columns) % rows
    return column / columns, (column + 1) / columns, row / rows, (row + 1) / rows
end

-- Which frame shows `age` seconds into a sprite's `life`; cycles (turns of the whole sheet in that life) beats fps.
function S.Frame(sheet, age, life, cycles)
    local frames = sheet.frames or sheet.columns * sheet.rows
    local at = cycles and age / life * cycles * frames or age * (sheet.fps or 24)
    at = math.floor(at)
    if sheet.once then return math.min(frames - 1, at) end
    return at % frames
end

local ART = [[media\living-forge\]]
S.Define("ember", { file = ART .. "ember.tga", width = 64, height = 64, blend = "ADD", tint = true,
    status = "candidate", size = "64 x 64", want = "one spark or ember: a hot core with a short soft falloff" })
S.Define("glow", { file = ART .. "glow.tga", width = 128, height = 128, blend = "ADD", tint = true,
    status = "candidate", size = "128 x 128", want = "a soft round light, brightest at the middle, fading to nothing" })
S.Define("ring", { file = ART .. "ring.tga", width = 128, height = 128, blend = "ADD", tint = true,
    status = "candidate", size = "128 x 128", want = "a thin ring with a soft outer edge and an empty middle" })
S.Define("smoke", { file = ART .. "smoke.tga", width = 128, height = 128, blend = "BLEND", tint = true,
    status = "candidate", size = "128 x 128", want = "a soft puff of steam or smoke, no hard edges" })
S.Define("coin", { file = ART .. "coin.tga", width = 512, height = 64, blend = "BLEND", tint = false,
    sheet = { columns = 8, rows = 1, fps = 16 },
    status = "candidate", size = "8 frames of 64 x 64 (512 x 64)", want = "a gold coin making one full turn" })
S.Define("undermineRealStill", { file = ART .. "UndermineReal_Static.tga", width = 64, height = 64, blend = "BLEND",
    tint = false, status = "candidate" })
S.Define("undermineRealTurn", { file = ART .. "UndermineReal_Spin.tga", width = 512, height = 256, blend = "BLEND",
    tint = false, status = "candidate", sheet = { columns = 8, rows = 4, frames = 32, fps = 24 } })
S.Define("orb", { file = ART .. "orb.tga", width = 128, height = 128, blend = "ADD", tint = true,
    status = "candidate", size = "128 x 128", want = "a bright orb with structure inside, for travelling energy" })

-- Selected Awakening textures from the reviewed attachment; the remaining kit stays out of the addon.
for _, name in ipairs({ "kindle_point", "rim_sweep_gradient", "filament_long", "reveal_veil", "micro_glint" }) do
    local height = name == "rim_sweep_gradient" and 32 or 128
    S.Define("databars.awakening." .. name, {
        file = [[media\design-v1\Gameplay\Databars\Supplemental\Awakening\]] .. name .. ".tga",
        width = 128, height = height, blend = "ADD", tint = true, status = "candidate",
    })
end

-- The kit's authored frame times. Empty segments have no map at that time.
S.ObsidianFrames = {}
local function ForgeFrame(ms, shoulders, center)
    local frame = { time = ms / 1000 }
    S.ObsidianFrames[#S.ObsidianFrames + 1] = frame
    local function Map(part, width)
        local name = part .. "_pulse_" .. ms
        frame[part] = "databars.obsidian." .. name
        S.Define(frame[part], {
            file = [[media\design-v1\Gameplay\Databars\ObsidianForge\]] .. name .. ".tga",
            width = width, height = 64, blend = "ADD", tint = true, status = "candidate",
        })
    end
    if shoulders then Map("shoulder_left", 128); Map("shoulder_right", 128) end
    if center then Map("center", 512) end
end
ForgeFrame(0, false, false)
ForgeFrame(100, true, false)
ForgeFrame(170, true, true)
ForgeFrame(230, true, true)
ForgeFrame(290, true, true)
ForgeFrame(345, true, true)
ForgeFrame(420, false, true)
ForgeFrame(560, true, true)
ForgeFrame(680, true, true)
ForgeFrame(850, false, false)

-- Living Ember's colored heat and current maps use the body's coordinates.
S.LivingEmberParts = { "shoulder_left", "center", "shoulder_right" }
S.LivingEmberFrames = {}
local function EmberArt(name, width, height)
    local id = "databars.living-ember." .. name
    S.Define(id, { file = [[media\design-v1\Gameplay\Databars\LivingEmber\]] .. name .. ".tga",
        width = width, height = height, blend = "ADD", tint = false, status = "candidate" })
    return id
end
local function EmberFrame(ms, heat, magic, shoulder, core, wisp)
    local frame = { time = ms / 1000, heat = {}, magic = {}, shoulder = shoulder, core = core, wisp = wisp }
    S.LivingEmberFrames[#S.LivingEmberFrames + 1] = frame
    for _, part in ipairs(S.LivingEmberParts) do
        local width = part == "center" and 512 or 128
        if heat then frame.heat[part] = EmberArt(part .. "_heat_" .. ms, width, 64) end
        if magic == "all" or magic == "center" and part == "center" then
            frame.magic[part] = EmberArt(part .. "_magic_" .. ms, width, 64)
        end
    end
end
EmberFrame(0, false, nil, 0, 0, 0)
EmberFrame(120, true, nil, 0, 0, 0)
EmberFrame(180, true, "all", 0.04, 0, 0)
EmberFrame(300, true, "all", 0.72, 0, 0.45)
EmberFrame(420, true, "all", 0.86, 0.36, 0.83)
EmberFrame(500, true, "all", 0.68, 1, 0.96)
EmberFrame(650, true, "all", 0.136, 0.28, 0.33)
EmberFrame(850, true, "center", 0, 0, 0)
EmberFrame(1020, true, nil, 0, 0, 0)
EmberFrame(1200, false, nil, 0, 0, 0)
EmberArt("ember_mote_01", 32, 32)
EmberArt("ember_mote_02", 32, 32)
EmberArt("ember_mote_03", 32, 32)
EmberArt("ember_mote_04", 32, 32)
EmberArt("forge_core_glint", 128, 128)
EmberArt("forge_shoulder_glint", 64, 64)
EmberArt("forge_wisp_left", 256, 128)
EmberArt("forge_wisp_right", 256, 128)

-- Colorized bronze captured at different temperatures. Null poses show only
-- the unchanged ornament below the pooled normal-blended textures.
S.TemperedFrames = {}
for _, ms in ipairs({ 0, 120, 260, 420, 560, 780, 980, 1100 }) do
    local frame = { time = ms / 1000 }
    S.TemperedFrames[#S.TemperedFrames + 1] = frame
    if ms > 0 and ms < 1100 then
        for _, part in ipairs(S.LivingEmberParts) do
            local name = part .. "_heat_" .. ms
            local id = "databars.tempered-awakening." .. name
            frame[part] = id
            S.Define(id, { file = [[media\design-v1\Gameplay\Databars\TemperedAwakening\]] .. name .. ".tga",
                width = part == "center" and 512 or 128, height = 64, blend = "BLEND", tint = false, status = "candidate" })
        end
    end
end

local HIGHLIGHTS = [[media\Spellcraft\Highlights\]]
S.Define("spellcraft.highlights.rim", { file = HIGHLIGHTS .. "rim_halo.tga", width = 128, height = 128,
    tint = true, blend = "ADD", status = "candidate", size = "128 x 128", want = "restrained outer light for a square Spellcraft rim" })
S.Define("spellcraft.highlights.signal", { file = HIGHLIGHTS .. "reminder_diamond.tga", width = 32, height = 32,
    tint = true, blend = "BLEND", status = "candidate", size = "32 x 32", want = "clear-corner marker for Forged Signal" })
S.Define("spellcraft.highlights.metal_reflection", { file = HIGHLIGHTS .. "metal_reflection.tga", width = 64, height = 64,
    tint = false, blend = "ADD", status = "candidate", size = "64 x 64", want = "asymmetric traveling specular mask clipped to the authored metal bevel" })
local metalSheet = { columns = 8, rows = 8, frames = 64 }
S.Define("spellcraft.highlights.metal_ribbon", { file = HIGHLIGHTS .. "metal_ribbon.blp", width = 512, height = 512,
    sheet = metalSheet, tint = true, blend = "ADD", status = "approved", want = "traveling light along the metal bevel" })
S.Define("spellcraft.highlights.metal_wake", { file = HIGHLIGHTS .. "metal_wake.blp", width = 512, height = 512,
    sheet = metalSheet, tint = true, blend = "ADD", status = "approved", want = "soft trail following the metal ribbon" })
