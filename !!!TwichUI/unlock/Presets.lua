-- TwichUI Layout Studio: the feature presets TwichUI ships. Each only says which features are on; where things sit is a
-- layout's job (unlock/Shipped.lua). Features that act for you or talk to other players stay out of new presets.
local function On(...)
    local switches = {}
    for _, key in ipairs({ ... }) do switches[key] = true end
    return switches
end

local curated = On("arrival", "arrivalDungeons", "arrivalSubzones", "attuneSkin", "auctionPosting", "chatClean", "chronicle",
    "chronicleBosses", "chronicleDeaths", "chronicleGold", "chronicleLevels", "chronicleProfessions", "chronicleRiding",
    "chronicleSound", "chronicleZones", "foodDrink", "foodDrinkDrink", "foodDrinkFood", "foreverDungeonJournalSkin",
    "friendLogin", "friendLoginSound", "gearBagIcons", "gearHints", "gearRollIcons", "hazardAlerts", "healerWatch",
    "mageConjure", "mageRefreshments", "mageRefreshmentsTrade", "mageTravel", "markersBar", "markersTarget",
    "markersWorld", "media", "navigation", "qolQuickKeybind", "quietLogin", "targetArt", "trainingNotice", "welcomeBack",
    "whatsTrainingSkin")
for _, key in ipairs({ "arrivalReducedMotion", "chronicleChat", "classBars", "mailGoldSummary", "mapExplore" }) do
    curated[key] = false
end

local function Preset(name, hint, switches) return { name = name, hint = hint, switches = switches, bundled = true } end

TwichUI.ShippedPresets = {
    Preset("On-screen helpers", "Turns on the class resource bars, the marker bar and the food and drink buttons.",
        On("classBars", "foodDrink", "markersBar")),
    Preset("Helpers and navigation", "The same, and Navigation: a walking arrow to a place you pick.",
        On("classBars", "foodDrink", "markersBar", "navigation")),
    Preset("Curated", "A curated selection of settings designed for the new player.", curated),
}
