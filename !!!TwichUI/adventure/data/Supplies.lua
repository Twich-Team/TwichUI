-- TwichUI Adventure Center reference: consumables and class reagents worth carrying into a dungeon or raid, levels 1-60.
-- Original TwichUI data written from general knowledge of the 1.12 game; every fact is shown in game as "Reference" until
-- Forever confirms it (see adventure/Content.lua).
local A = TwichUI.Adventure
local REF = A.Reference or { instances = {}, factions = {}, supplies = {} }
A.Reference = REF

REF.supplies = {
    -- { itemID, "Exact name", category, minLevel, note optional }
    -- minLevel is the level needed to use the item. Bandages have no level requirement; their minLevel is the level by
    -- which a player keeping First Aid up to date usually has the skill named in the note.
    items = {
        -- Healing potions (Alchemy or the auction house)
        { 118, "Minor Healing Potion", "health", 1 },
        { 858, "Lesser Healing Potion", "health", 3 },
        { 929, "Healing Potion", "health", 12 },
        { 1710, "Greater Healing Potion", "health", 21 },
        { 3928, "Superior Healing Potion", "health", 35 },
        { 13446, "Major Healing Potion", "health", 45 },

        -- Mana potions (Alchemy or the auction house)
        { 2455, "Minor Mana Potion", "mana", 5 },
        { 3385, "Lesser Mana Potion", "mana", 14 },
        { 3827, "Mana Potion", "mana", 22 },
        { 6149, "Greater Mana Potion", "mana", 31 },
        { 13443, "Superior Mana Potion", "mana", 41 },
        { 13444, "Major Mana Potion", "mana", 49 },

        -- Bandages (First Aid)
        { 1251, "Linen Bandage", "bandage", 1, "Needs First Aid 1" },
        { 2581, "Heavy Linen Bandage", "bandage", 8, "Needs First Aid 20" },
        { 3530, "Wool Bandage", "bandage", 15, "Needs First Aid 50" },
        { 3531, "Heavy Wool Bandage", "bandage", 20, "Needs First Aid 75" },
        { 6450, "Silk Bandage", "bandage", 25, "Needs First Aid 100" },
        { 6451, "Heavy Silk Bandage", "bandage", 30, "Needs First Aid 125" },
        { 8544, "Mageweave Bandage", "bandage", 35, "Needs First Aid 150" },
        { 8545, "Heavy Mageweave Bandage", "bandage", 40, "Needs First Aid 175" },
        { 14529, "Runecloth Bandage", "bandage", 45, "Needs First Aid 200" },
        { 14530, "Heavy Runecloth Bandage", "bandage", 50, "Needs First Aid 225" },

        -- Vendor food: bread (bakers and innkeepers)
        { 4540, "Tough Hunk of Bread", "food", 1 },
        { 4541, "Freshly Baked Bread", "food", 5 },
        { 4542, "Moist Cornbread", "food", 15 },
        { 4544, "Mulgore Spice Bread", "food", 25 },
        { 4601, "Soft Banana Bread", "food", 35 },
        { 8950, "Homemade Cherry Pie", "food", 45 },
        -- Vendor food: meat (butchers and innkeepers)
        { 117, "Tough Jerky", "food", 1 },
        { 2287, "Haunch of Meat", "food", 5 },
        { 3770, "Mutton Chop", "food", 15 },
        { 3771, "Wild Hog Shank", "food", 25 },
        { 4599, "Cured Ham Steak", "food", 35 },
        { 8952, "Roasted Quail", "food", 45 },
        -- Vendor food: fruit
        { 4536, "Shiny Red Apple", "food", 1 },
        { 4537, "Tel'Abim Banana", "food", 5 },
        { 4538, "Snapvine Watermelon", "food", 15 },
        { 4539, "Goldenbark Apple", "food", 25 },
        { 4602, "Moon Harvest Pumpkin", "food", 35 },
        { 8953, "Deep Fried Plantains", "food", 45 },
        -- Vendor food: cheese
        { 2070, "Darnassian Bleu", "food", 1 },
        { 414, "Dalaran Sharp", "food", 5 },
        { 422, "Dwarven Mild", "food", 15 },
        { 1707, "Stormwind Brie", "food", 25 },
        { 3927, "Fine Aged Cheddar", "food", 35 },
        { 8932, "Alterac Swiss", "food", 45 },
        -- Vendor food: mushrooms (Undercity and other Horde vendors)
        { 4604, "Forest Mushroom Cap", "food", 1 },
        { 4605, "Red-speckled Mushroom", "food", 5 },
        { 4606, "Spongy Morel", "food", 15 },
        { 4607, "Delicious Cave Mold", "food", 25 },
        { 4608, "Raw Black Truffle", "food", 35 },
        { 8948, "Dried King Bolete", "food", 45 },

        -- Vendor drinks (innkeepers and general vendors)
        { 159, "Refreshing Spring Water", "drink", 1 },
        { 1179, "Ice Cold Milk", "drink", 5 },
        { 1205, "Melon Juice", "drink", 15 },
        { 1708, "Sweet Nectar", "drink", 25 },
        { 1645, "Moonberry Juice", "drink", 35 },
        { 8766, "Morning Glory Dew", "drink", 45 },

        -- Ammunition (vendor)
        { 2512, "Rough Arrow", "ammo", 1, "Arrows, for bows and crossbows" },
        { 2515, "Sharp Arrow", "ammo", 10, "Arrows, for bows and crossbows" },
        { 3030, "Razor Arrow", "ammo", 25, "Arrows, for bows and crossbows" },
        { 11285, "Jagged Arrow", "ammo", 40, "Arrows, for bows and crossbows" },
        { 2516, "Light Shot", "ammo", 1, "Bullets, for guns" },
        { 2519, "Heavy Shot", "ammo", 10, "Bullets, for guns" },
        { 3033, "Solid Shot", "ammo", 25, "Bullets, for guns" },
        { 11284, "Accurate Slugs", "ammo", 40, "Bullets, for guns" },
    },

    -- { class, itemID, "Exact name", minLevel (when the spell needing it is learnt), use = "...", count = carry amount }
    reagents = {
        { "DRUID", 17034, "Maple Seed", 20, use = "Rebirth (rank 1)", count = 5 },
        { "DRUID", 17035, "Stranglethorn Seed", 30, use = "Rebirth (rank 2)", count = 5 },
        { "DRUID", 17036, "Ashwood Seed", 40, use = "Rebirth (rank 3)", count = 5 },
        { "DRUID", 17037, "Hornbeam Seed", 50, use = "Rebirth (rank 4)", count = 5 },
        { "DRUID", 17038, "Ironwood Seed", 60, use = "Rebirth (rank 5)", count = 5 },
        { "DRUID", 17021, "Wild Berries", 50, use = "Gift of the Wild (rank 1)", count = 20 },
        { "DRUID", 17026, "Wild Thornroot", 60, use = "Gift of the Wild (rank 2)", count = 20 },

        { "MAGE", 17056, "Light Feather", 12, use = "Slow Fall", count = 20 },
        { "MAGE", 17031, "Rune of Teleportation", 20, use = "Teleport to a capital city", count = 10 },
        { "MAGE", 17032, "Rune of Portals", 40, use = "Portal to a capital city for your group", count = 10 },
        { "MAGE", 17020, "Arcane Powder", 56, use = "Arcane Brilliance", count = 40 },

        { "PRIEST", 17056, "Light Feather", 34, use = "Levitate", count = 20 },
        { "PRIEST", 17028, "Holy Candle", 48, use = "Prayer of Fortitude (rank 1)", count = 20 },
        { "PRIEST", 17029, "Sacred Candle", 56, use = "Prayer of Shadow Protection and Prayer of Fortitude (rank 2)", count = 20 },

        { "PALADIN", 17033, "Symbol of Divinity", 30, use = "Divine Intervention", count = 2 },
        { "PALADIN", 21177, "Symbol of Kings", 52, use = "Greater Blessings", count = 100 },

        { "SHAMAN", 17057, "Shiny Fish Scales", 22, use = "Water Breathing", count = 5 },
        { "SHAMAN", 17058, "Fish Oil", 28, use = "Water Walking", count = 5 },
        { "SHAMAN", 17030, "Ankh", 30, use = "Reincarnation", count = 5 },

        { "WARLOCK", 6265, "Soul Shard", 10, use = "Summoning demons, Soulstones, Healthstones and Ritual of Summoning", count = 10,
            note = "made from kills" },
        { "WARLOCK", 5565, "Infernal Stone", 50, use = "Inferno", count = 2 },
        { "WARLOCK", 16583, "Demonic Figurine", 60, use = "Ritual of Doom", count = 2 },

        { "ROGUE", 5140, "Flash Powder", 22, use = "Vanish", count = 20 },
        { "ROGUE", 5530, "Blinding Powder", 34, use = "Blind", count = 10, note = "made by rogues from Fadeleaf" },
    },
}
