-- Adventure Center faction guidance. Route text is Classic reference unless explicitly labeled as a beta lead.
-- The selected reward IDs and standings below come from the 1.60.1.70338 Forever beta client tables and hotfix cache,
-- independently published at https://wowreputations.com/forever/. These are not live-server confirmations or a full catalog.
local A = TwichUI.Adventure
local REF = A.Reference or { instances = {}, factions = {}, supplies = {} }
A.Reference = REF
REF.factions = REF.factions or {}
local F = REF.factions

local function BetaReward(id, name, standing, kind)
    return { item = id, name = name, standing = standing, kind = kind, provenance = "foreverbeta" }
end

F[749] = {
    name = "Hydraxian Waterlords",
    level = 60, location = "Duke Hydraxis · islands east of Azshara", map = 1447,
    icon = [[Interface\Icons\Spell_Frost_SummonWaterElemental]],
    summary = "Water elementals led by Duke Hydraxis, sworn enemies of Ragnaros. Their quintessence douses the runes in Molten Core.",
    how = {
        "Quests from Duke Hydraxis on a small island off the east coast of Azshara",
        "Killing elementals and bosses inside Molten Core",
        "Hands of the Enemy and later quests once you are Honored",
    },
    instances = { 409 },
    rewards = {
        { item = 17333, name = "Aqual Quintessence", standing = 6, kind = "Item", why = "Douses a Molten Core rune so Majordomo appears" },
        { item = 22754, name = "Eternal Quintessence", standing = 7, kind = "Item", why = "A quintessence that never runs out" },
    },
}

F[529] = {
    name = "Argent Dawn",
    level = 55, location = "Light's Hope Chapel · Eastern Plaguelands", map = 1423,
    early = { level = 12, untilLevel = 20, side = "Horde", location = "Bandarion Keep · Tirisfal Glades", map = 1420,
        text = "The Forever beta quest cache records early Argent Dawn quests in Tirisfal Glades, including A Righteous Cause." },
    summary = "Defenders against the Scourge, based at Light's Hope Chapel. Their favour opens Naxxramas.",
    how = {
        "Killing undead in the Plaguelands, Scholomance and Stratholme (only up to a point for ordinary undead)",
        "Wearing an Argent Dawn Commission to collect scourgestones, then turning them in to Argent Dawn officers",
        "Plaguelands quests and dungeon quests for Scholomance and Stratholme",
        "Bosses and undead inside Naxxramas",
    },
    instances = { 48, 289, 329, 533 },
    rewards = {
        BetaReward(13724, "Enriched Manna Biscuit", 5, "Food"),
        BetaReward(19203, "Plans: Girdle of the Dawn", 6, "Blacksmithing"),
        BetaReward(13810, "Blessed Sunfruit", 7, "Food"),
    },
}

F[59] = {
    name = "Thorium Brotherhood",
    level = 48, location = "Thorium Point · Searing Gorge", map = 1427,
    icon = [[Interface\Icons\Trade_BlackSmithing]],
    summary = "Dark Iron dwarves who broke away from Ragnaros. Lokhtos Darkbargainer in Blackrock Depths sells their best crafting plans.",
    how = {
        "Bring fiery flux supplies to Master Smith Burninate at Thorium Point",
        "Collect Dark Iron Residue in Blackrock Depths for Gaining Acceptance at Thorium Point",
        "Bring Molten Core materials to Lokhtos Darkbargainer at the Grim Guzzler in Blackrock Depths",
    },
    instances = { 230, 409 },
    rewards = {
        BetaReward(17051, "Plans: Dark Iron Bracers", 5, "Blacksmithing"),
        BetaReward(17017, "Pattern: Flarecore Mantle", 6, "Tailoring"),
        BetaReward(19212, "Plans: Nightfall", 8, "Blacksmithing"),
    },
}

F[576] = {
    name = "Timbermaw Hold",
    level = 48, location = "Timbermaw tunnel · northern Felwood", map = 1448,
    icon = [[Interface\Icons\INV_Misc_Horn_01]],
    summary = "Furbolgs who stayed free of corruption. They guard the tunnel between Felwood, Moonglade and Winterspring.",
    how = {
        "Killing Deadwood furbolgs in northern Felwood and Winterfall furbolgs in Winterspring",
        "Turning in Deadwood Headdress Feathers and Winterfall Spirit Beads in sets of five",
        "Quests from the Timbermaw in Felwood and Winterspring",
    },
    instances = {},
    rewards = {
        BetaReward(20253, "Pattern: Warbear Harness", 5, "Leatherworking"),
        BetaReward(19445, "Formula: Enchant Weapon - Agility", 6, "Enchanting"),
        BetaReward(21326, "Defender of the Timbermaw", 8, "Trinket"),
    },
}

F[609] = {
    name = "Cenarion Circle",
    level = 55, location = "Cenarion Hold · Silithus", map = 1451,
    early = { level = 10, untilLevel = 23, class = "DRUID", location = "Nighthaven · Moonglade", map = 1450,
        text = "The Forever beta quest cache records Cenarion Circle reputation for early druid quests, including Heeding the Call and Lessons Anew." },
    icon = [[Interface\Icons\Spell_Nature_HealingTouch]],
    summary = "Druids watching over Silithus from Cenarion Hold. They reward work against the Twilight cult and the Qiraji.",
    how = {
        "Quests at Cenarion Hold, Silithus",
        "Killing Twilight cultists and the Abyssal Council summoned with Twilight Cultist outfits",
        "Bosses and Qiraji in the Ruins of Ahn'Qiraj",
        "Trading Qiraji drops from the Ruins for class rewards at Cenarion Hold",
    },
    instances = { 509 },
    rewards = {
        BetaReward(22310, "Pattern: Cenarion Herb Bag", 5, "Tailoring"),
        BetaReward(275586, "Pattern: Bileblister Claws", 5, "Leatherworking"),
    },
}

F[910] = {
    name = "Brood of Nozdormu",
    level = 60, location = "Caverns of Time · Tanaris", map = 1446,
    icon = [[Interface\Icons\INV_Misc_Head_Dragon_Bronze]],
    summary = "The bronze dragonflight. Their envoys wait inside Ahn'Qiraj Temple and are suspicious of mortals at first.",
    how = {
        "Starts very low: you climb from Hated",
        "Killing bosses and Qiraji inside Ahn'Qiraj Temple",
        "Turning in Ancient Qiraji Artifacts from the temple",
        "Their signet ring grows stronger with each new standing",
    },
    instances = { 531 },
    rewards = { BetaReward(21196, "Signet Ring of the Bronze Dragonflight", 4, "Ring") },
}

F[270] = {
    name = "Zandalar Tribe",
    level = 60, location = "Yojamba Isle · Stranglethorn Vale", map = 1434,
    icon = [[Interface\Icons\INV_Misc_Coin_08]],
    summary = "Troll priests camped on Yojamba Isle in Stranglethorn Vale, fighting the blood god Hakkar.",
    how = {
        "Killing trolls and bosses in Zul'Gurub",
        "Turning in sets of Zul'Gurub coins and bijous on Yojamba Isle",
        "Quests from the Zandalar on Yojamba Isle",
    },
    instances = {},
    rewards = {
        BetaReward(19766, "Pattern: Bloodvine Boots", 5, "Tailoring"),
        BetaReward(19765, "Pattern: Bloodvine Leggings", 6, "Tailoring"),
        BetaReward(19764, "Pattern: Bloodvine Vest", 7, "Tailoring"),
    },
}

-- Names and IDs from the Forever Faction table. Vendor rewards are built from the ATT Forever vendor data.
F[2819] = { name = "The Watchers", level = 60, location = "Nelanna Keeneye · Winterspring", map = 1452,
    summary = "The Watchers guard Barrow Deeps. Their quartermaster offers standing rewards in Winterspring.",
    instances = { 3052 } }
F[2765] = { name = "Guardians of Hyjal", level = 60, location = "Mount Hyjal",
    summary = "Guardians defending Mount Hyjal and the lands around Nordrassil.", instances = { 2981 } }
F[2747] = { name = "Barkskin Burrow", level = 55, location = "Mount Hyjal",
    summary = "Furbolgs in Mount Hyjal with a standing reward catalog." }
