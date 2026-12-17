local Ref = TwichUI.Adventure.Reference

local function Encounter(id, name, x, y, note)
    return { kind = "boss", encounter = id, name = name, pin = { x, y },
        note = note or "Observed encounter area. The fight can move." }
end

-- Positions are independently registered to the 71427 chart canvases.
Ref.cartographyLandmarks = {
    [242] = {
        Encounter(227, "High Interrogator Gerstahn", 0.475168, 0.933990),
        Encounter(228, "Lord Roccor", 0.560673, 0.664929),
        Encounter(229, "Houndmaster Grebmar", 0.506190, 0.613929),
        Encounter(230, "Ring of Law", 0.499865, 0.609686),
        Encounter(235, "Bael'Gar", 0.254026, 0.489745),
    },
    [243] = {
        Encounter(231, "Pyromancer Loregrain", 0.541631, 0.965293),
        Encounter(237, "Golem Lord Argelmach", 0.366011, 0.655950),
        Encounter(238, "Hurley Blackbreath", 0.477493, 0.600104),
        Encounter(239, "Phalanx", 0.528605, 0.641628),
        Encounter(240, "Ribbly Screwspigot", 0.491069, 0.618626),
        Encounter(241, "Plugger Spazzring", 0.498925, 0.618567),
        Encounter(242, "Ambassador Flamelash", 0.529335, 0.501398),
        Encounter(243, "The Seven", 0.537404, 0.241174),
        Encounter(244, "Magmus", 0.809225, 0.114849),
        Encounter(2790, "Emperor Dagran Thaurissan", 0.928762, 0.110310),
        Encounter(2791, "The Vault", 0.608788, 0.680375),
    },
    [302] = {
        Encounter(444, "Interrogator Vishas", 0.705087, 0.592688),
        Encounter(2779, "Bloodmage Thalnos", 0.243976, 0.507694),
    },
    [303] = {
        Encounter(446, "Houndmaster Loksey", 0.307942, 0.878057),
    },
    [304] = {
        Encounter(448, "Herod", 0.786156, 0.120624),
    },
    [305] = {
        Encounter(449, "High Inquisitor Fairbanks", 0.554131, 0.261117),
        Encounter(450, "High Inquisitor Whitemane", 0.470368, 0.323053),
    },
    [317] = {
        Encounter(472, "The Unforgiven", 0.728320, 0.202984),
        Encounter(474, "Timmy the Cruel", 0.407612, 0.345945),
        Encounter(475, "Cannon Master Willey", 0.035921, 0.501360),
        Encounter(476, "Malor the Zealous", 0.285014, 0.417935),
        Encounter(477, "Archivist Galford", 0.258176, 0.763476),
        Encounter(478, "Balnazzar", 0.200065, 0.834254),
        Encounter(2796, "Crimson Hammersmith", 0.125234, 0.495877),
    },
    [318] = {
        Encounter(479, "Baroness Anastari", 0.749503, 0.468485),
        Encounter(480, "Nerub'enkan", 0.571073, 0.466815),
        Encounter(481, "Maleki the Pallid", 0.680875, 0.200737),
        Encounter(482, "Magistrate Barthilas", 0.564551, 0.167388),
        Encounter(483, "Ramstein the Gorger", 0.414927, 0.203809),
        Encounter(484, "Baron Rivendare", 0.377202, 0.206926),
        Encounter(2795, "Black Guard Swordsmith", 0.732351, 0.519225),
    },
    [1002296] = {
        Encounter(3062, "Pyroguard Emberseer", 0.312221, 0.269946),
    },
    [1002297] = {
        Encounter(3063, "Warchief Rend Blackhand", 0.477764, 0.207736),
        Encounter(3068, "The Beast", 0.628512, 0.381205),
        Encounter(3069, "General Drakkisath", 0.343365, 0.459500),
        Encounter(3070, "Lord Valthalak", 0.612670, 0.433926),
    },
    [1029591] = {
        Encounter(3298, "Arcane Anomaly", 0.523857, 0.856214),
        Encounter(3299, "Fel Ancient", 0.511047, 0.558916),
        Encounter(3300, "Mana Devourer", 0.415184, 0.730741),
        Encounter(3301, "Mana Elemental", 0.666992, 0.541681),
        Encounter(3302, "Unstable Sentinel", 0.614931, 0.416162),
        Encounter(3303, "Shade of the Archmage", 0.565521, 0.226784),
    },
    [1029592] = {
        Encounter(3310, "Lyn the Ignored", 0.590138, 0.870334),
        Encounter(3311, "Atrexis the Grave Knight", 0.514274, 0.610757),
    },
    [1029701] = {
        Encounter(3474, "Zul'Alai", 0.708268, 0.557793),
        Encounter(3475, "Var'Taka", 0.521581, 0.676532),
        Encounter(3476, "Captain Dreadrise", 0.544749, 0.361777),
        Encounter(3478, "Deathless Guardians", 0.346383, 0.515883),
        Encounter(3479, "Min'loth the Serpent", 0.190913, 0.499284),
    },
    [1029702] = {
        Encounter(3511, "Primeval Elemental", 0.703542, 0.593814),
    },
    [1029741] = {
        Encounter(3316, "Impaan the Imprisoner", 0.417071, 0.736125),
        Encounter(3322, "Bonesnout the Unbroken", 0.646714, 0.648027),
    },
    [1029742] = {
        Encounter(3315, "Withermaw", 0.747254, 0.241604),
    },
    [1029744] = {
        Encounter(3327, "Elder Shaman Bloodmane", 0.434622, 0.315038),
    },
    [1029745] = {
        Encounter(3323, "Blackmaw Behemoth", 0.602583, 0.347333),
    },
    [1029746] = {
        Encounter(3334, "Varrox Bleakhoof", 0.599381, 0.559881),
    },
    [1029811] = {
        Encounter(3337, "Bandalar", 402 / 1002, 342 / 668),
        Encounter(3338, "Old Gloomlurker", 477 / 1002, 209 / 668, "Observed fight area in the northern swamp."),
        Encounter(3344, "Ancient of Decay", 551 / 1002, 340 / 668),
        Encounter(3339, "Time-Lost Battalion", 674 / 1002, 340 / 668),
        Encounter(3340, "Sylvestris Dusksong", 785 / 1002, 338 / 668),
        Encounter(3341, "Anara Chillwind", 350 / 1002, 440 / 668),
        Encounter(3342, "Elder Minderel", 303 / 1002, 550 / 668),
        Encounter(3343, "Tracker Stillwind", 226 / 1002, 519 / 668),
        { kind = "landmark", name = "Old Gloomlurker door", pin = { 505.1 / 1002, 218.1 / 668 },
            note = "The client places the named door sound here." },
        { kind = "landmark", name = "Undergrove descent", pin = { 526 / 1002, 241 / 668 },
            note = "The client geometry and jump sounds identify this shaft. The exact descent and landing are unverified." },
    },
    [1029812] = {
        Encounter(3345, "Gharalis the Abyssal", 299 / 1002, 313 / 668, "Observed on the Sunken Monolith platform."),
        Encounter(3346, "Kathris the Haunted", 854 / 1002, 322 / 668, "Observed in the Burial Chamber rotunda."),
    },
    [1029813] = {
        { kind = "landmark", name = "Portal to the Emerald Dream", pin = { 454.895 / 1002, 319.973 / 668 },
            note = "The client places the portal sound here. Activation and destination are unverified." },
    },
    [1029814] = {
        Encounter(3349, "The Wild King", 501 / 1002, 364 / 668, "Observed fight area in the circular arena."),
        { kind = "landmark", name = "North approach", pin = { 500 / 1002, 126 / 668 },
            note = "The narrow walkway opens into the arena here." },
    },
    [1029941] = {
        Encounter(3403, "Overseer Wrex", 0.643223, 0.332542),
        Encounter(3410, "Tidemistress Ca'zass", 0.346513, 0.683093),
    },
    [1029942] = {
        Encounter(3409, "Blazeroar", 0.684762, 0.728472),
        Encounter(3418, "Katerina the Cleaner", 0.382825, 0.722300),
    },
    [1029981] = {
        Encounter(3480, "Saltspine", 0.451084, 0.422467),
        Encounter(3481, "Shadetooth", 0.262272, 0.387674),
        Encounter(3482, "Relic Guardian", 0.340828, 0.656114),
    },
    [1029991] = {
        Encounter(3353, "Witherfang", 0.702947, 0.498181),
        Encounter(3354, "Rath'mael", 0.451207, 0.630945),
        Encounter(3355, "The Butcher", 0.587569, 0.726883),
        Encounter(3357, "The Abandoned", 0.409950, 0.529655),
        Encounter(3411, "Viktor the Vile", 0.382155, 0.664133),
        Encounter(3412, "Bjork", 0.422870, 0.315120),
    },
    [1030391] = {
        Encounter(3449, "Nar'gurk", 0.380274, 0.565772),
        Encounter(3450, "Slavecrusher Grox", 0.279982, 0.741316),
        Encounter(3451, "Overseer Mugg", 0.685512, 0.165322),
        Encounter(3452, "Twilight Commander Zarmok", 0.408649, 0.728495),
        Encounter(3453, "Handler Ashka", 0.647828, 0.532794),
    },
    [1030521] = {
        Encounter(3489, "Khalith the Dreadspinner", 0.387200, 0.199100),
        Encounter(3484, "Amethrax", 0.508000, 0.473100),
        Encounter(3491, "Chillhowl", 0.404200, 0.489500),
        Encounter(3486, "Elder Tangleclaw", 0.531900, 0.745500),
        Encounter(3483, "Well of Sorrow", 0.250500, 0.344300),
    },
    [1030651] = {
        Encounter(3493, "Faldrim Anvilmar", 0.502900, 0.666200, "Encounter area from a recorded route."),
        Encounter(3495, "Infurnus", 0.720700, 0.472900, "Encounter area from a recorded route."),
        Encounter(3494, "Plunder", 0.508800, 0.518300, "Encounter area from a recorded route."),
        Encounter(3496, "Durgen Dirgehammer", 0.507800, 0.164000, "Encounter area from a recorded route."),
    },
}
