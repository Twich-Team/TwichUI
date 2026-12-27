local D = TwichUI.Databars

-- Each call returns an editable copy. Neither live values nor the position at
-- a particular monitor size are part of the authored preset.
function D.CombatLens()
    return D.Config.Normalize({
        bars = { {
            id = "bar-1", name = "Combat Lens", arrangement = "continuous", fullWidth = true,
            height = 26, dividers = true, spacing = 12,
            style = { padding = 4, spacing = 4 }, groups = { center = { font = "bodySemibold" } },
            instances = {
                { id = "instrument-2", provider = "local_clock", width = 90 },
                { id = "instrument-3", provider = "world_latency", width = 86, priority = 70 },
                { id = "instrument-4", provider = "fps", width = 86, priority = 35 },
                { id = "instrument-5", provider = "zone", group = "center", presentation = "centerpiece",
                    width = 314, priority = 90, coordinates = true, dungeon = true },
                { id = "instrument-6", provider = "bags", group = "right", width = 96, priority = 80 },
                { id = "instrument-7", provider = "durability", group = "right", width = 88, priority = 100 },
                { id = "instrument-8", provider = "money", group = "right", format = "compact", width = 120, priority = 70 },
            },
        } },
    })
end
