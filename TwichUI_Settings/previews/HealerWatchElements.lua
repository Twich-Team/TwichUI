-- Healer Watch's semantic preview parts: which settings each part of the sample panel configures.
-- Labels are what the accessible component list shows; a part hidden in the sample is still listed.

local R = TwichUI
local E = R.SettingsElements

local function Part(id, label, order, settings)
    E.Register("healerWatch." .. id, { label = label, page = "healerWatch", group = "Panel", order = order, settings = settings })
end
Part("panel", "Panel and background", 1, { "healerWatchPanelBg", "healerWatchPanelBorder", "healerWatchWidth", "healerWatchScale", "healerWatchOpacity" })
Part("name", "Healer name", 2, { "healerWatchShowName", "healerWatchFont", "healerWatchTextSize", "healerWatchColorText", "healerWatchOutline" })
Part("bar", "Mana bar", 3, { "healerWatchShowBar", "healerWatchBarTexture", "healerWatchBarHeight", "healerWatchColorMana", "healerWatchBarBorder" })
Part("value", "Mana reading", 4, { "healerWatchManaFormat", "healerWatchColorLow", "healerWatchColorCritical", "healerWatchLowAt", "healerWatchCriticalAt" })
Part("status", "Status line", 5, { "healerWatchShowManaState", "healerWatchStatusPlace", "healerWatchColorDim", "healerWatchShowDrinking" })
