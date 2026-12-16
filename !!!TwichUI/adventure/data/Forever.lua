-- Blizzard's Forever dungeon and raid briefings supply locations, recommended levels and access.
-- Map IDs and dungeon encounter names come from the Forever Map / DungeonEncounter tables.
-- Client encounter lists do not establish which kills a live clear requires. Do not infer clears from them.
-- Sources and build notes: docs/adventure-center-premium.md.
local I = TwichUI.Adventure.Reference.instances

I[3065] = {
    name = "The Hall of Thanes", aliases = { "Hall of Thanes" }, kind = "dungeon", levels = { 13, 18 },
    zone = "Dun Morogh", entrance = "Beneath Ironforge", side = "Alliance",
    art = "hall-of-thanes",
    summary = "Intruders have disturbed the burial halls of Ironforge's dwarven kings. Descend beneath the city to learn what woke among the tombs.",
    order = { "Faldrim Anvilmar", "Infurnus", "Plunder", "Durgen Dirgehammer" },
}
I[2999] = {
    name = "Ruins of Lordaeron", kind = "dungeon", levels = { 15, 20 },
    zone = "Tirisfal Glades", entrance = "In the surface ruins above the Undercity", side = "Horde",
    art = "ruins-of-lordaeron",
    summary = "The Forsaken are reclaiming the old capital. Search its haunted ruins and face the necromancer threatening the city's recovery.",
    order = { "Witherfang", "The Abandoned", "The Butcher", "Lordaeron Captain", "Viktor the Vile", "Bjork", "Rath'mael" },
}
I[2998] = {
    name = "Excavation Site: Wetlands", aliases = { "Excavation Site" }, kind = "dungeon", levels = { 24, 29 },
    zone = "Wetlands", entrance = "The hills near Thelgen Rock and Dun Algaz, above Whelgar's Excavation",
    art = "excavation-site-wetlands",
    summary = "Climb past Whelgar's dig site into strange mist. Malfunctioning titan constructs and wildlife guard the discovery.",
    order = { "Saltspine", "Shadetooth", "Highland Horror", "Relic Guardian" },
}
I[2959] = {
    name = "City of Dalaran", kind = "dungeon", levels = { 28, 33 },
    zone = "Alterac Mountains", entrance = "Enter through the sewers after the attunement questline",
    art = "city-of-dalaran",
    access = {
        Alliance = "Start the attunement with An Alarming Request from Emissary Jacques in Southshore.",
        Horde = "Begin with Key to the City and Prison Break-In from Magus Wordeen Voidglare in Tarren Mill.",
    },
    summary = "Arcane constructs run wild in Dalaran after its barrier falls. Travel from the sewers to the city streets to investigate the disturbance.",
    order = { "Arcane Anomaly", "Fel Ancient", "Mana Devourer", "Mana Elemental", "Unstable Sentinel", "Lyn the Ignored",
        "Atrexis the Grave Knight", "Mana Wraith", "Shade of the Archmage" },
}
I[2970] = {
    name = "The Drowned City", aliases = { "Drowned City" }, kind = "dungeon", levels = { 35, 40 },
    zone = "Stranglethorn Vale", entrance = "Dive off the coast west of Grom'gol",
    art = "drowned-city",
    summary = "Troll ruins have risen from the sea. Search the exposed streets and a nearby wreck as a storm builds over the city.",
    order = { "Zul'Alai", "Var'Taka", "Captain Dreadrise", "Deathless Guardians", "Primeval Elemental", "Min'loth the Serpent" },
}
I[3039] = {
    name = "Krol'dok Stronghold", kind = "dungeon", levels = { 40, 45 },
    zone = "Riverglades", entrance = "At the ogre fortress in the Riverglades",
    art = "kroldok-stronghold",
    summary = "Follow the ogre raiders back to their stronghold. Explore workshops, encampments and guarded halls to learn who is directing the raids.",
    order = { "Slavecrusher Grox", "Twilight Commander Zarmok", "Handler Ashka", "Nar'gurk", "Overseer Mugg" },
}
I[2994] = {
    name = "Alcaz Prison", kind = "dungeon", levels = { 48, 53 },
    zone = "Dustwallow Marsh", entrance = "On Alcaz Island off the Dustwallow coast",
    art = "alcaz-prison",
    summary = "Explore a prison caught between the naga and the Defias Brotherhood, and investigate the island's missing prisoners.",
    order = { "Overseer Wrex", "Tidemistress Ca'zass", "Katerina the Cleaner", "The Questioner", "Blazeroar" },
}
I[2974] = {
    name = "Blackmaw Hold", kind = "dungeon", levels = { 55, 60 },
    zone = "Azshara", entrance = "Beyond Blackmaw's sealed gate in Azshara",
    art = "blackmaw-hold",
    summary = "Explore the Blackmaw furbolgs' city and paths beneath the mountains to confront a corruption spreading through their homes.",
    order = { "Withermaw", "Impaan the Imprisoner", "Elder Shaman Bloodmane", "Bonesnout the Unbroken", "Varrox Bleakhoof",
        "Blackmaw Behemoth", "Unbound Spirit" },
}
I[3001] = {
    name = "The Shaper's Terrace", aliases = { "Shaper's Terrace" }, kind = "dungeon", levels = { 58, 60 },
    zone = "Un'Goro Crater", entrance = "High in the northern hills",
    art = "shapers-terrace",
    access = "Gather power crystals in Un'Goro to use at the terrace's consoles.",
    summary = "A titan facility overlooks the crater. Explore the terrace with its dinosaurs, stone machinery and crystal-powered consoles.",
    order = { "Titanosaur", "Ravasaur Hunters", "Thunderhoof", "Venomridge", "Direhorn Matriarch", "Cinder", "King Op",
        "Snowtalon", "Bolt", "Vitrix", "Nanaya" },
}
I[3052] = {
    name = "The Barrow Deeps", aliases = { "Barrow Deeps" }, kind = "raid", levels = { 60, 60 }, size = 10,
    zone = "Mount Hyjal", entrance = "Several routes lead in from Mount Hyjal, Winterspring and Blackmaw Hold",
    summary = "Enter the ancient prison below Hyjal. Separate entrances lead your party into different parts of the underground raid.",
    order = { "Chillhowl", "Khalith the Dreadspinner", "Amethrax", "Elder Tangleclaw", "Well of Sorrow" },
    progression = { "Chillhowl", "Well of Sorrow", "Amethrax", "Khalith the Dreadspinner", "Elder Tangleclaw",
        "Torment of the Sayaad", "Del'lynar Songwood", "Sonya Darkhallow" },
    encounterStatus = { Umbrinoth = "Optional challenge" },
    bosses = {
        ["Torment of the Sayaad"] = { note = "Ravus and Darlissa share one encounter behind the Vord'anaar Prison door." },
        ["Sonya Darkhallow"] = { note = "The Iron Raven is the final encounter in the standard raid roster." },
        Umbrinoth = { note = "After defeating Sonya Darkhallow, resurrect her to open the passage to Umbrinoth. This challenge is separate from the standard raid clear." },
    },
}
I[2981] = {
    name = "Hyjal Summit", kind = "raid", levels = { 60, 60 }, size = 20,
    zone = "Mount Hyjal", entrance = "Near Nordrassil at the summit",
    summary = "Travel to the heights of Mount Hyjal and defend the region around the World Tree with a twenty-player raid.",
    order = { "Ancient of Decay", "Vaelorian", "Sylvestris Dusksong", "Tracker Stillwind", "Council of Thorns" },
    -- Display one observed clear order. The paths between Bandalar and the final encounters can vary.
    progression = { "Bandalar, Summit Guardian", "Ancient of Decay", "Time-Lost Battalion", "Sylvestris and Stormwraith",
        "Old Gloomlurker", "Gharalis the Abyssal", "Kathris the Haunted", "Priestess of the Eclipse",
        "The Restoration of Ala'ro", "Tracker Stillwind", "Council of Thorns", "Nythus the Dreambound", "The Wild King" },
    encounterAliases = { Vaelorian = "Time-Lost Battalion", ["Sylvestris Dusksong"] = "Sylvestris and Stormwraith" },
    bosses = {
        ["Bandalar, Summit Guardian"] = { note = "The guardian opens the raid. Groups can choose among several paths afterward." },
        ["The Wild King"] = { note = "The final fight follows Nythus at the summit." },
    },
}
I[90].encounterStatus = { ["Mechanical Menagerie"] = "Client variant · Live availability unverified" }
I[109].encounterStatus = { ["Festering Rotslime"] = "Client variant · Live availability unverified" }
I[329].encounterStatus = { Atiesh = "Legacy summon · Unavailable in current phase" }

for _, id in ipairs({ 3065, 2999, 2998, 2959, 2970, 3039, 2994, 2974, 3001, 3052, 2981 }) do
    local ref = I[id]
    ref.factsVerified = true
    ref.completionUnknown = true
end
