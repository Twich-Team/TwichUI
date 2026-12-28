local D = TwichUI.Databars

-- Each call returns an editable copy. Neither live values nor the position at
-- a particular monitor size are part of the authored preset.
function D.CombatLens()
    return D.Config.Normalize({
        bars = { {
            id = "bar-1", name = "Combat Lens", arrangement = "continuous", fullWidth = true,
            height = 24, dividers = true, spacing = 8,
            style = { padding = 2, spacing = 4 }, groups = { center = { font = "headingSemibold", fontSize = 15 } },
            instances = {
                { id = "instrument-2", provider = "local_clock", width = 100 },
                { id = "instrument-3", provider = "world_latency", width = 94, priority = 70 },
                { id = "instrument-4", provider = "fps", width = 94, priority = 35 },
                { id = "instrument-5", provider = "zone", group = "center", presentation = "centerpiece",
                    width = 374, priority = 90, coordinates = true, dungeon = true },
                { id = "instrument-6", provider = "bags", group = "right", width = 96, priority = 80 },
                { id = "instrument-7", provider = "durability", group = "right", width = 88, priority = 100 },
                { id = "instrument-8", provider = "money", group = "right", format = "compact", width = 120, priority = 70 },
            },
        } },
    })
end

local curated = {
    { id = "combat", name = "Combat Lens", layout = D.CombatLens },
    { id = "utility", name = "Compact Utility", bar = {
        width = 570, height = 30, spacing = 6, arrangement = "floating", presentation = "instrument", placement = "anchored",
        instances = { { provider = "bags" }, { provider = "durability" }, { provider = "money", format = "compact" },
            { provider = "micro_menu", display = "icon" } },
    } },
    { id = "minimal", name = "Minimal Datatexts", bar = {
        width = 560, height = 24, spacing = 10, arrangement = "floating", presentation = "bare", placement = "anchored",
        instances = { { provider = "local_clock", display = "text" }, { provider = "fps", display = "text" },
            { provider = "world_latency", display = "text" }, { provider = "zone", display = "text" } },
    } },
    { id = "progression", name = "Progression Ribbons", bar = {
        width = 540, height = 46, spacing = 10, arrangement = "floating", presentation = "ribbon", placement = "anchored",
        instances = { { provider = "xp", group = "left" }, { provider = "watched_reputation", group = "right" } },
    } },
}
D.Presets = curated

function D.PresetBar(entry)
    if entry.layout then return entry.layout().bars[1] end
    return D.Config.Normalize({ bars = { entry.bar } }).bars[1]
end

function D.Config.CopyBar(layout, source, replace)
    local bar = D.Config.Normalize({ bars = { source } }).bars[1]
    if not bar then return end
    bar.id = replace or D.Config.NextID(layout, "bar")
    local owned = {}
    if replace and source.id == replace then
        for _, current in ipairs(layout.bars) do
            if current.id == replace then
                for _, instance in ipairs(current.instances) do owned[instance.id] = instance.provider end
                break
            end
        end
    end
    for _, instance in ipairs(bar.instances) do
        if owned[instance.id] ~= instance.provider then instance.id = D.Config.NextID(layout, "instrument") end
    end
    return bar
end
