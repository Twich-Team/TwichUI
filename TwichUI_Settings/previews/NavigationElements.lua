-- Navigation appearance's semantic preview parts: which settings each part of the trail strip configures.
-- Descriptions only; the strip is drawn by pages/Navigation.lua and nothing here writes a setting.

local R = TwichUI
local E = R.SettingsElements

local function Part(id, label, order, settings)
    E.Register("navigationLook." .. id, { label = label, page = "navigationLook", group = "Trail", order = order, settings = settings })
end
Part("trail", "Route trail", 1, { "navigationTrailStyle", "navigationTrailColor", "navigationTrailOpacity", "navigationTrailWidth" })
Part("ants", "Moving ants", 2, { "navigationAnts", "navigationAntSpeed" })
