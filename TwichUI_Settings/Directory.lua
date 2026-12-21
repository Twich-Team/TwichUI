-- TwichUI settings: the V2.5 feature directory (docs/settings-v25/parity-matrix.md).
-- One primary category per top-level page. Descriptions only: no frames, no saved data. A page under another
-- (a tab) follows its parent. Pages that are not available this session are never in K.pages, so they are never listed.

local R = TwichUI
local K = R.SettingsKit

K.CATEGORIES = {
    { key = "interface", label = "Interface" },
    { key = "combat", label = "Combat" },
    { key = "adventure", label = "Adventure" },
    { key = "economy", label = "Inventory & Economy" },
    { key = "qol", label = "Quality of Life" },
    { key = "appearance", label = "Appearance" },
    { key = "profiles", label = "Profiles" },
    { key = "system", label = "System" },
}

K.CATEGORY_OF = {
    overview = "home",
    -- Interface
    notifications = "interface", pins = "interface", mapToolbar = "interface", navigation = "interface",
    worldMap = "interface", guildLocations = "interface",
    -- Combat
    healerWatch = "combat", classBars = "combat", barGlows = "combat", markers = "combat", hazard = "combat",
    gear = "combat", echoesOfFaith = "combat", executeRange = "combat",
    -- Adventure
    adventure = "adventure", chronicle = "adventure", camping = "adventure", cozyBag = "adventure",
    fishing = "adventure",
    -- Inventory & Economy
    magicInventory = "economy", workshop = "economy", auction = "economy", restock = "economy",
    npcs = "economy", junkMarking = "economy",
    -- Quality of Life
    reminders = "qol", qol = "qol", chatClean = "qol", food = "qol", lootRolls = "qol", buffBack = "qol",
    mage = "qol", restedxp = "qol",
    -- Appearance
    skins = "appearance", targetArt = "appearance", classPortrait = "appearance",
    -- Profiles
    profiles = "profiles", sharing = "profiles",
    -- System
    troubleshooting = "system",
}

-- Where an unmapped page lands: by the group it already names.
local BY_GROUP = { class = "combat", map = "interface", addons = "appearance", config = "system", journey = "adventure" }

function K.CategoryOf(page)
    local root = page
    while root and root.parent and K.pages[root.parent] do root = K.pages[root.parent] end
    if not root then return "qol" end
    return K.CATEGORY_OF[root.key] or BY_GROUP[root.group] or "qol"
end
