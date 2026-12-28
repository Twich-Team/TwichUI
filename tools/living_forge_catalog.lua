-- Writes docs/living-forge-effects.md (the recipes) and docs/living-forge-assets.md (their art) from the code itself.
--   lua5.1 tools/living_forge_catalog.lua          from the repository root; test_living_forge checks they are current
local ROOT = LIVING_FORGE_ROOT or "!!!TwichUI/"

local function Build()
    local saved = TwichUI
    local quiet = function() end
    local R = { PATH = "", Look = { Motion = { Enabled = function() return true end } }, Perf = { on = false },
        On = quiet, Off = quiet }
    TwichUI = R
    for _, file in ipairs({ "Config", "Events", "Motion", "Anchors", "Assets", "Effects", "Recipes", "Spellcraft" }) do
        assert(loadfile(ROOT .. "experience/" .. file .. ".lua"))()
    end
    local F, S = R.Experience.Effects, R.Experience.Assets
    TwichUI = saved

    local users = {}
    local out = { "# Living Forge effects", "",
        "Written by `lua5.1 tools/living_forge_catalog.lua`; do not edit by hand.", "",
        "Play one with `R.Experience.Effects.Play(id, opts)`; chain them with `F.Sequence`. Never draw a copy of one.",
        "`candidate` = offered to players, waiting on the owner's approval of its look; `experimental` = Design Studio only.",
        "Nothing is `approved` while its art is provisional.", "",
        "Every recipe takes `color, scale, intensity, duration, alpha, unit, key, owner, module, without, art, silent`;",
        "a travelling one takes `from, to, fallback, chain, follow` too, the others `at`.", "",
        "Accessibility and presets, for every recipe: reduced motion leaves out layers that move and all particles;",
        "Competitive and \"decorative effects off\" play none (a travelling one still lights its destination where the",
        "preset lights anything, and calls `onArrive`); the preset caps effects, particles and travellers at once.", "",
        "| Id | Name | Status | What it is | Sprites (particles) | Seconds | Art | Sound cues |",
        "| --- | --- | --- | --- | --- | --- | --- | --- |" }
    for _, id in ipairs(F.ORDER) do
        local recipe = F.RECIPES[id]
        local sprites, particles, seconds = F.Cost(id)
        local art, seen, cues = {}, {}, {}
        for _, l in ipairs(recipe.layers) do
            for _, asset in ipairs(l.maps or { l.art }) do
                if not seen[asset] then
                    seen[asset] = true
                    art[#art + 1] = asset
                    users[asset] = users[asset] or {}
                    table.insert(users[asset], id)
                end
            end
        end
        for _, cue in ipairs(recipe.cues or {}) do cues[#cues + 1] = cue.category .. " at " .. cue.at end
        out[#out + 1] = ("| `%s` | %s | %s | %s | %d (%d) | %.2f | %s | %s |"):format(id, recipe.name, recipe.status,
            recipe.description, sprites, particles, seconds, table.concat(art, ", "), cues[1] and table.concat(cues, ", ") or "none")
    end
    local names = {}
    for name in pairs(F.PARTICLES) do names[#names + 1] = name end
    table.sort(names)
    out[#out + 1] = ""
    out[#out + 1] = "Particle emitters a layer can take with `use`: `" .. table.concat(names, "`, `") .. "`."
    local effects = table.concat(out, "\n") .. "\n"

    out = { "# Living Forge art", "",
        "Written by `lua5.1 tools/living_forge_catalog.lua` from `experience/Assets.lua`; do not edit by hand.", "",
        "## What to draw", "",
        "PNG or TGA with a real alpha channel (transparent background), square unless it is a sheet, power-of-two sides.",
        "For a tinted asset draw it white to grey: the effect supplies the color. `ADD` pictures glow (black is",
        "invisible); `BLEND` pictures cover what is behind them.", "",
        "| Asset | State | Draw | Size | Colored by | Blend | Sheet | Used by |",
        "| --- | --- | --- | --- | --- | --- | --- | --- |" }
    for _, id in ipairs(S.ORDER) do
        local a = S.LIST[id]
        local state = a.status == "missing" and ("missing, draws `" .. tostring(a.fallback) .. "`")
            or a.status .. (a.file and (" (`" .. a.file .. "`)") or "")
        local sheet = a.sheet and ("%d x %d, %d frames"):format(a.sheet.columns, a.sheet.rows,
            a.sheet.frames or a.sheet.columns * a.sheet.rows) or "none"
        out[#out + 1] = ("| `%s` | %s | %s | %s | %s | %s | %s | %s |"):format(id, state, a.want or "", a.size or "",
            a.tint == false and "its own colors" or "the effect", a.blend or "ADD", sheet,
            users[id] and table.concat(users[id], ", ") or "nothing yet")
    end
    for _, line in ipairs({ "", "Already final and not on this list: the button trims and their lit versions (approved).", "",
        "## Putting new art in", "",
        "1. Keep the original outside the addon; export a TGA (32-bit) at the size above into",
        "   `!!!TwichUI/media/living-forge/<asset>.tga` ([asset rules](asset-rules.md)).",
        "2. In `!!!TwichUI/experience/Assets.lua` change that one entry: `file`, `width`, `height`, `status`, and for a",
        "   sheet `sheet = { columns = 8, rows = 1, fps = 16 }` (`once = true` to stop on the last frame). `mask = file`",
        "   holds an alpha mask over it. No recipe changes.",
        "3. `lua5.1 tools/living_forge_catalog.lua`, deploy, `/reload`.",
        "4. Look at it in Design Studio > Living Forge > Layers: each layer's art can be swapped there to compare.",
        "",
        "To compare two versions side by side, define the second under its own id (`coin_b`) and pick it on the Layers tab." }) do
        out[#out + 1] = line
    end
    return { ["docs/living-forge-effects.md"] = effects, ["docs/living-forge-assets.md"] = table.concat(out, "\n") .. "\n" }
end

if LIVING_FORGE_CHECK then return Build() end
for path, text in pairs(Build()) do
    local file = assert(io.open(path, "wb"))
    file:write(text)
    file:close()
    print("wrote " .. path)
end
