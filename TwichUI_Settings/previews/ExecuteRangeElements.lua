-- Execute Range's semantic preview parts: which settings each part of the sample health bars configures.
local R = TwichUI
local E = R.SettingsElements

local function Part(id, label, order, settings)
    E.Register("executeRange." .. id, { label = label, page = "executeRange", group = "Sample", order = order, settings = settings })
end
Part("bar", "Health bar and where it shows", 1, { "executeRange", "executeRangeTarget", "executeRangeNameplates" })
Part("threshold", "Threshold and marker", 2, { "executeRangeThreshold", "executeRangeAppearance" })
Part("fill", "Fill", 3, { "executeRangeColor", "executeRangeOpacity", "executeRangeTexture" })
