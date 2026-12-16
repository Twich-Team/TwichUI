local Ref = TwichUI.Adventure.Reference

local function Sheet(art, title, detail, large, atlasFloor)
    return { art = art, title = title, detail = detail or "Illustrated interior",
        width = 1002, height = 668, textureWidth = large and 2048 or 1024, textureHeight = 1024,
        pixelsWide = large and 1503 or nil, pixelsHigh = large and 1002 or nil, atlasFloor = atlasFloor }
end

Ref.cartographyBuild = "1.60.1.71427"
Ref.cartography = {
    [43] = {
        [43] = { art = "wailing-caverns", width = 1841, height = 1177, textureWidth = 2048, textureHeight = 2048,
            title = "Wailing Caverns", detail = "Illustrated interior · Levels overlap", routeLandmarks = true },
    },
    [189] = {
        [302] = Sheet("scarlet-graveyard", "Graveyard", "Illustrated interior · Scarlet Graveyard"),
        [303] = Sheet("scarlet-library", "Library", "Illustrated interior · Scarlet Library"),
        [304] = Sheet("scarlet-armory", "Armory", "Illustrated interior · Scarlet Armory"),
        [305] = Sheet("scarlet-cathedral", "Cathedral", "Illustrated interior · Scarlet Cathedral"),
    },
    [229] = {
        [1002295] = Sheet("upper-dragonspire-hall", "Dragonspire Hall", "Illustrated interior · Dragonspire Hall"),
        [1002296] = Sheet("upper-hall-of-binding", "Hall of Binding", "Illustrated interior · Hall of Binding"),
        [1002297] = Sheet("upper-blackrock-stadium", "Blackrock Stadium", "Illustrated interior · Blackrock Stadium"),
    },
    [230] = {
        [242] = Sheet("blackrock-detention-block", "Detention Block", "Illustrated interior · Detention Block"),
        [243] = Sheet("blackrock-shadowforge-city", "Shadowforge City", "Illustrated interior · Shadowforge City"),
    },
    [329] = {
        [317] = Sheet("stratholme-crusaders-square", "Crusader's Square", "Illustrated dungeon grounds · Crusader's Square"),
        [318] = Sheet("stratholme-gauntlet", "The Gauntlet", "Illustrated dungeon grounds · The Gauntlet"),
    },
    [2959] = {
        [1029591] = Sheet("dalaran-streets", "Dalaran streets", "Illustrated city interior", true),
        [1029592] = Sheet("dalaran-underbelly", "The Underbelly", "Illustrated sewer plan · Ritual detour", true),
    },
    [2970] = {
        [1029701] = Sheet("drowned-surface", "Drowned City surface", "Illustrated dungeon grounds"),
        [1029702] = Sheet("drowned-ataal-byzal", "Ataal’Byzal", "Illustrated lower city · Ataal’Byzal"),
    },
    [2974] = {
        [1029741] = Sheet("blackmaw-grove", "Blackmaw Grove", "Illustrated dungeon grounds"),
        [1029742] = Sheet("blackmaw-festering-grotto", "Festering Grotto", "Illustrated interior · Festering Grotto"),
        [1029743] = Sheet("blackmaw-fallen-grove", "Fallen Grove", "Illustrated interior · Fallen Grove"),
        [1029744] = Sheet("blackmaw-depths", "Depths of the Burrow", "Illustrated interior · Depths of the Burrow"),
        [1029745] = Sheet("blackmaw-forbidden-magic", "Forbidden Magic", "Illustrated interior · Forbidden Magic"),
        [1029746] = Sheet("blackmaw-hall-of-the-elders", "Hall of the Elders", "Illustrated interior · Hall of the Elders"),
    },
    [2981] = {
        [1029811] = Sheet("hyjal-summit", "Hyjal Summit", "Illustrated raid grounds", true, true),
        [1029812] = Sheet("hyjal-undergrove", "The Undergrove", "Illustrated raid interior", true, true),
        [1029813] = Sheet("hyjal-emerald-antechamber", "Emerald Antechamber", "Illustrated raid floor · Reviewed chambers", true, true),
        [1029814] = Sheet("hyjal-dreambound-pinnacle", "Dreambound Pinnacle", "Illustrated raid floor", true, true),
    },
    [2994] = {
        [1029941] = Sheet("alcaz-upper-prison", "Alcaz upper prison", "Illustrated interior · Upper prison"),
        [1029942] = Sheet("alcaz-maximum-security", "Maximum Security", "Illustrated interior · Maximum Security"),
    },
    [2998] = {
        [1029981] = Sheet("wetlands-excavation", "Wetlands excavation", "Illustrated dungeon grounds", true),
    },
    [2999] = {
        [1029991] = Sheet("ruins-of-lordaeron", "Ruins of Lordaeron", "Illustrated dungeon grounds", true),
    },
    [3001] = {
        [1030011] = Sheet("shapers-terrace", "The Shaper’s Terrace", "Illustrated dungeon grounds"),
    },
    [3039] = {
        [1030391] = Sheet("kroldok-stronghold", "Krol’dok Stronghold", "Illustrated dungeon grounds"),
    },
    [3052] = {
        [1030521] = Sheet("barrow-deeps", "The Barrow Deeps", "Illustrated raid interior · Levels overlap", true, true),
    },
    [3065] = {
        [1030651] = Sheet("hall-of-thanes", "The Hall of Thanes", "Illustrated interior · Levels overlap", true),
    },
}

-- Insets of the reviewed geometry in logical chart pixels. The artwork, routes,
-- and position calibrations retain their full original coordinate rectangles.
local footprints = {
    [43] = { 12, 12, 1829, 1165 },
    [242] = { 183, 238, 593, 661 }, [243] = { 337, 9, 944, 656 },
    [302] = { 48, 0, 955, 668 }, [303] = { 123, 75, 907, 614 },
    [304] = { 497, 28, 833, 668 }, [305] = { 322, 88, 699, 668 },
    [317] = { 23, 14, 935, 606 }, [318] = { 312, 20, 837, 610 },
    [1002295] = { 292, 74, 422, 221 }, [1002296] = { 270, 145, 398, 345 },
    [1002297] = { 282, 0, 669, 369 },
    [1029591] = { 254, 22, 780, 668 }, [1029592] = { 328, 28, 674, 641 },
    [1029701] = { 129, 145, 914, 577 }, [1029702] = { 279, 68, 730, 574 },
    [1029741] = { 0, 39, 813, 630 }, [1029742] = { 125, 108, 839, 540 },
    [1029743] = { 73, 110, 480, 629 }, [1029744] = { 327, 84, 819, 606 },
    [1029745] = { 327, 130, 693, 668 }, [1029746] = { 321, 111, 786, 512 },
    [1029811] = { 0, 0, 1002, 668 }, [1029812] = { 44, 144, 925, 539 },
    [1029813] = { 121, 66, 881, 601 }, [1029814] = { 262, 67, 740, 602 },
    [1029941] = { 98, 0, 787, 609 }, [1029942] = { 92, 152, 770, 576 },
    [1029981] = { 20, 104, 913, 522 }, [1029991] = { 288, 32, 763, 624 },
    [1030011] = { 0, 25, 1002, 668 }, [1030391] = { 151, 51, 788, 650 },
    [1030521] = { 156, 51, 844, 622 }, [1030651] = { 241, 0, 807, 631 },
}
for _, charts in pairs(Ref.cartography) do
    for id, art in pairs(charts) do art.footprint = footprints[id] end
end
