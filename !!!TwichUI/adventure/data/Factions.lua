-- TwichUI Adventure Center reference: reputations earned around level 60 raids and dungeons. Original TwichUI data written
-- from general knowledge of the 1.12 game; every fact is shown in game as "Reference" until Forever confirms it (see
-- adventure/Content.lua). Rewards list only items whose IDs are certain; the rest are described in words.
local A = TwichUI.Adventure
local REF = A.Reference or { instances = {}, factions = {}, supplies = {} }
A.Reference = REF
REF.factions = REF.factions or {}
local F = REF.factions

F[749] = {
    name = "Hydraxian Waterlords",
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
    summary = "Defenders against the Scourge, based at Light's Hope Chapel. Their favour opens Naxxramas.",
    how = {
        "Killing undead in the Plaguelands, Scholomance and Stratholme (only up to a point for ordinary undead)",
        "Wearing an Argent Dawn Commission to collect scourgestones, then turning them in to Argent Dawn officers",
        "Plaguelands quests and dungeon quests for Scholomance and Stratholme",
        "Bosses and undead inside Naxxramas",
    },
    instances = { 289, 329, 533 },
    rewards = {},
}

F[59] = {
    name = "Thorium Brotherhood",
    summary = "Dark Iron dwarves who broke away from Ragnaros. Lokhtos Darkbargainer in Blackrock Depths sells their best crafting plans.",
    how = {
        "Early turn-ins such as Dark Iron Ore to the Brotherhood at Thorium Point, Searing Gorge",
        "Gaining Acceptance in Blackrock Depths with Dark Iron Residue to reach Lokhtos",
        "Turning in Fiery Cores, Lava Cores and Core Leather from Molten Core",
    },
    instances = { 230, 409 },
    rewards = {},
}

F[576] = {
    name = "Timbermaw Hold",
    summary = "Furbolgs who stayed free of corruption. They guard the tunnel between Felwood, Moonglade and Winterspring.",
    how = {
        "Killing Deadwood furbolgs in northern Felwood and Winterfall furbolgs in Winterspring",
        "Turning in Deadwood Headdress Feathers and Winterfall Spirit Beads in sets of five",
        "Quests from the Timbermaw in Felwood and Winterspring",
    },
    instances = {},
    rewards = {},
}

F[609] = {
    name = "Cenarion Circle",
    summary = "Druids watching over Silithus from Cenarion Hold. They reward work against the Twilight cult and the Qiraji.",
    how = {
        "Quests at Cenarion Hold, Silithus",
        "Killing Twilight cultists and the Abyssal Council summoned with Twilight Cultist outfits",
        "Bosses and Qiraji in the Ruins of Ahn'Qiraj",
        "Trading Qiraji drops from the Ruins for class rewards at Cenarion Hold",
    },
    instances = { 509 },
    rewards = {},
}

F[910] = {
    name = "Brood of Nozdormu",
    summary = "The bronze dragonflight. Their envoys wait inside Ahn'Qiraj Temple and are suspicious of mortals at first.",
    how = {
        "Starts very low: you climb from Hated",
        "Killing bosses and Qiraji inside Ahn'Qiraj Temple",
        "Turning in Ancient Qiraji Artifacts from the temple",
        "Their signet ring grows stronger with each new standing",
    },
    instances = { 531 },
    rewards = {},
}

F[270] = {
    name = "Zandalar Tribe",
    summary = "Troll priests camped on Yojamba Isle in Stranglethorn Vale, fighting the blood god Hakkar.",
    how = {
        "Killing trolls and bosses in Zul'Gurub",
        "Turning in sets of Zul'Gurub coins and bijous on Yojamba Isle",
        "Quests from the Zandalar on Yojamba Isle",
    },
    instances = {},
    rewards = {},
}
