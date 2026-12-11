-- Adventure Center: the bundled dungeon and raid reference. Original TwichUI data, written for this addon; nothing here
-- is copied from another addon's tables, routes or artwork. Provenance is part of every fact:
--   "forever"   instance ID and name confirmed from Forever's own client files (map/Data.lua, generated from build 1.60.1.70450)
--   "inherited" a long-standing vanilla fact (boss order, level range, key, drop) not yet confirmed on Forever; shown with
--               an "Unverified" mark and checked at runtime: an item whose client name differs from the expected name is
--               reported as a mismatch and never used for recommendations
--   "observed"  learnt in play by this account (A.Observed: encounter IDs from ENCOUNTER_END, drops seen after a kill)
-- Item IDs are the stable reference; names are only for the mismatch check. Encounter IDs are left out: bosses are
-- matched by the client's encounter ID once observed, otherwise by name (see Runs.lua). Gaps: docs/adventure-center.md.
local R = TwichUI
local A = R.Adventure or {}
R.Adventure = A
local C = { SOURCE = "TwichUI Adventure Center reference 1 (December 2026)" }
A.Content = C

-- Map IDs present in map/Data.lua's Forever-generated inventory.
local FOREVER = { [33]=true, [34]=true, [36]=true, [43]=true, [47]=true, [48]=true, [70]=true, [90]=true, [129]=true, [249]=true,
    [289]=true, [309]=true, [349]=true, [389]=true, [409]=true, [429]=true, [509]=true, [531]=true }

-- kind: "dungeon" | "raid"; levels: suggested range; bosses: in the usual order, optional = true for side bosses,
-- rare = true for bosses that do not always appear; keys: items or quests the instance or a wing asks for;
-- art: groupfinder media name (nil: the neutral entrance or raid door).
C.INSTANCES = {
    { id = 389, name = "Ragefire Chasm", kind = "dungeon", levels = { 13, 18 }, art = "ragefire-chasm",
        bosses = { { "Oggleflint" }, { "Taragaman the Hungerer" }, { "Jergosh the Invoker" }, { "Bazzalan" } } },
    { id = 36, name = "Deadmines", kind = "dungeon", levels = { 17, 26 }, art = "deadmines",
        bosses = { { "Rhahk'Zor" }, { "Miner Johnson", rare = true }, { "Sneed's Shredder" }, { "Gilnid" }, { "Mr. Smite" },
            { "Captain Greenskin", optional = true }, { "Edwin VanCleef" }, { "Cookie", optional = true } } },
    { id = 43, name = "Wailing Caverns", kind = "dungeon", levels = { 17, 24 }, art = "wailing-caverns",
        bosses = { { "Lady Anacondra" }, { "Lord Cobrahn" }, { "Kresh", optional = true }, { "Lord Pythas" }, { "Skum", optional = true },
            { "Lord Serpentis" }, { "Verdan the Everliving" }, { "Mutanus the Devourer" } } },
    { id = 33, name = "Shadowfang Keep", kind = "dungeon", levels = { 22, 30 }, art = "shadowfang-keep",
        bosses = { { "Rethilgore" }, { "Razorclaw the Butcher" }, { "Baron Silverlaine" }, { "Commander Springvale" },
            { "Odo the Blindwatcher" }, { "Fenrus the Devourer" }, { "Wolf Master Nandos" }, { "Archmage Arugal" } } },
    { id = 48, name = "Blackfathom Deeps", kind = "dungeon", levels = { 24, 32 }, art = "blackfathom-deeps",
        bosses = { { "Ghamoo-ra" }, { "Lady Sarevess" }, { "Gelihast" }, { "Lorgus Jett", rare = true }, { "Baron Aquanis" },
            { "Twilight Lord Kelris" }, { "Old Serra'kis" }, { "Aku'mai" } } },
    { id = 34, name = "Stormwind Stockade", kind = "dungeon", levels = { 24, 32 }, art = "stockade",
        bosses = { { "Targorr the Dread" }, { "Kam Deepfury" }, { "Hamhock" }, { "Bazil Thredd" }, { "Dextren Ward" } } },
    { id = 90, name = "Gnomeregan", kind = "dungeon", levels = { 29, 38 }, art = "gnomeregan",
        bosses = { { "Grubbis" }, { "Viscous Fallout" }, { "Electrocutioner 6000" }, { "Crowd Pummeler 9-60" },
            { "Mekgineer Thermaplugg" } } },
    { id = 47, name = "Razorfen Kraul", kind = "dungeon", levels = { 29, 38 }, art = "razorfen-kraul",
        bosses = { { "Roogug" }, { "Aggem Thorncurse" }, { "Death Speaker Jargba" }, { "Overlord Ramtusk" },
            { "Agathelos the Raging" }, { "Charlga Razorflank" } } },
    { id = 189, name = "Scarlet Monastery", kind = "dungeon", levels = { 28, 45 }, art = "scarlet-monastery",
        bosses = { { "Interrogator Vishas" }, { "Bloodmage Thalnos" }, { "Houndmaster Loksey" }, { "Arcanist Doan" },
            { "Herod" }, { "High Inquisitor Fairbanks", optional = true }, { "Scarlet Commander Mograine" }, { "High Inquisitor Whitemane" } },
        loot = { { 7717, "Ravager", 5 }, { 7718, "Herod's Shoulder", 5 }, { 7723, "Mograine's Might", 7 }, { 7720, "Whitemane's Chapeau", 8 } } },
    { id = 129, name = "Razorfen Downs", kind = "dungeon", levels = { 37, 46 }, art = "razorfen-downs",
        bosses = { { "Tuten'kash" }, { "Mordresh Fire Eye" }, { "Glutton" }, { "Amnennar the Coldbringer" } } },
    { id = 70, name = "Uldaman", kind = "dungeon", levels = { 41, 51 }, art = "uldaman",
        bosses = { { "Revelosh" }, { "The Lost Dwarves" }, { "Ironaya" }, { "Obsidian Sentinel" }, { "Ancient Stone Keeper" },
            { "Galgann Firehammer" }, { "Grimlok" }, { "Archaedas" } } },
    { id = 209, name = "Zul'Farrak", kind = "dungeon", levels = { 42, 50 }, art = "zul-farrak",
        bosses = { { "Antu'sul" }, { "Theka the Martyr" }, { "Witch Doctor Zum'rah" }, { "Nekrum Gutchewer" },
            { "Shadowpriest Sezz'ziz" }, { "Sergeant Bly" }, { "Hydromancer Velratha" }, { "Gahz'rilla", optional = true },
            { "Chief Ukorz Sandscalp" } },
        keys = { { item = 9240, name = "Mallet of Zul'Farrak", why = "Summons Gahz'rilla (optional boss)", optional = true } } },
    { id = 349, name = "Maraudon", kind = "dungeon", levels = { 46, 55 }, art = "maraudon",
        bosses = { { "Noxxion" }, { "Razorlash" }, { "Lord Vyletongue" }, { "Celebras the Cursed" }, { "Landslide" },
            { "Tinkerer Gizlock" }, { "Rotgrip" }, { "Princess Theradras" } } },
    { id = 109, name = "Sunken Temple", kind = "dungeon", levels = { 47, 55 }, art = "sunken-temple",
        bosses = { { "Atal'alarion" }, { "Dreamscythe" }, { "Weaver" }, { "Jammal'an the Prophet" }, { "Ogom the Wretched" },
            { "Morphaz" }, { "Hazzas" }, { "Shade of Eranikus" } } },
    { id = 230, name = "Blackrock Depths", kind = "dungeon", levels = { 52, 60 }, art = "blackrock-depths",
        bosses = { { "Lord Roccor" }, { "High Interrogator Gerstahn" }, { "Bael'Gar" }, { "Houndmaster Grebmar" },
            { "Lord Incendius" }, { "Fineous Darkvire" }, { "General Angerforge" }, { "Golem Lord Argelmach" },
            { "Ambassador Flamelash" }, { "Magmus" }, { "Princess Moira Bronzebeard", optional = true }, { "Emperor Dagran Thaurissan" } },
        keys = { { item = 11000, name = "Shadowforge Key", why = "Opens the Shadowforge gates (later wings)" } },
        loot = { { 11815, "Hand of Justice", 7 }, { 11684, "Ironfoe", 12 } } },
    { id = 229, name = "Lower Blackrock Spire", kind = "dungeon", levels = { 55, 60 }, art = "lower-blackrock-spire",
        bosses = { { "Highlord Omokk" }, { "Shadow Hunter Vosh'gajin" }, { "War Master Voone" }, { "Mother Smolderweb" },
            { "Quartermaster Zigris" }, { "Halycon" }, { "Gizrul the Slavener" }, { "Overlord Wyrmthalak" } } },
    { id = 1229, name = "Upper Blackrock Spire", kind = "dungeon", levels = { 55, 60 }, art = "upper-blackrock-spire", instance = 229,
        bosses = { { "Pyroguard Emberseer" }, { "Solakar Flamewreath" }, { "Goraluk Anvilcrack", optional = true }, { "Warchief Rend Blackhand" },
            { "The Beast" }, { "General Drakkisath" } },
        keys = { { item = 12344, name = "Seal of Ascension", why = "Opens Upper Blackrock Spire" } },
        loot = { { 12940, "Dal'Rend's Sacred Charge", 4 }, { 12939, "Dal'Rend's Tribal Guardian", 4 } } },
    { id = 429, name = "Dire Maul", kind = "dungeon", levels = { 55, 60 }, art = "dire-maul",
        bosses = { { "Pusillin" }, { "Zevrim Thornhoof" }, { "Hydrospawn" }, { "Lethtendris" }, { "Alzzin the Wildshaper" },
            { "Tendris Warpwood" }, { "Illyanna Ravenoak" }, { "Magister Kalendris" }, { "Immol'thar" }, { "Prince Tortheldrin" },
            { "Guard Mol'dar" }, { "Stomper Kreeg" }, { "Guard Fengus" }, { "Guard Slip'kik" }, { "Captain Kromcrush" }, { "King Gordok" } },
        keys = { { item = 18249, name = "Crescent Key", why = "Opens the inner doors of Dire Maul West and North" } } },
    { id = 289, name = "Scholomance", kind = "dungeon", levels = { 58, 60 }, art = "scholomance",
        bosses = { { "Kirtonos the Herald" }, { "Jandice Barov" }, { "Rattlegore" }, { "Ras Frostwhisper" },
            { "Instructor Malicia" }, { "Doctor Theolen Krastinov" }, { "Lorekeeper Polkelt" }, { "The Ravenian" },
            { "Lord Alexei Barov" }, { "Lady Illucia Barov" }, { "Darkmaster Gandling" } },
        keys = { { item = 13704, name = "Skeleton Key", why = "Opens Scholomance" } },
        loot = { { 13937, "Headmaster's Charge", 11 } } },
    { id = 329, name = "Stratholme", kind = "dungeon", levels = { 58, 60 }, art = "stratholme",
        bosses = { { "Hearthsinger Forresten", rare = true }, { "Timmy the Cruel" }, { "Cannon Master Willey" },
            { "Archivist Galford" }, { "Balnazzar" }, { "Magistrate Barthilas" }, { "Nerub'enkan" }, { "Baroness Anastari" },
            { "Maleki the Pallid" }, { "Ramstein the Gorger" }, { "Baron Rivendare" } },
        keys = { { item = 12382, name = "Key to the City", why = "Opens the service entrance gate" , optional = true } },
        loot = { { 13505, "Runeblade of Baron Rivendare", 11 }, { 13335, "Deathcharger's Reins", 11 } } },
    { id = 309, name = "Ancient Zul'Gurub", kind = "dungeon", levels = { 58, 60 }, art = "ancient-zul-gurub", bosses = {} },
    { id = 249, name = "Onyxia's Lair", kind = "raid", levels = { 60, 60 }, size = 40,
        bosses = { { "Onyxia" } },
        keys = { { item = 16309, name = "Drakefire Amulet", why = "Attunement: enter Onyxia's Lair" } },
        loot = { { 18813, "Ring of Binding", 1 }, { 17068, "Deathbringer", 1 }, { 17075, "Vis'kag the Bloodletter", 1 },
            { 17064, "Shard of the Scale", 1 }, { 17966, "Onyxia Hide Backpack", 1 }, { 18705, "Mature Black Dragon Sinew", 1 } } },
    { id = 409, name = "Molten Core", kind = "raid", levels = { 60, 60 }, size = 40,
        bosses = { { "Lucifron" }, { "Magmadar" }, { "Gehennas" }, { "Garr" }, { "Shazzrah" }, { "Baron Geddon" },
            { "Sulfuron Harbinger" }, { "Golemagg the Incinerator" }, { "Majordomo Executus" }, { "Ragnaros" } },
        keys = { { quest = 7848, name = "Attunement to the Core", why = "Enter Molten Core from Blackrock Depths' Molten Bridge", optional = true } },
        loot = { { 17109, "Choker of Enlightenment", 1 }, { 17069, "Striker's Mark", 2 }, { 17073, "Earthshaker", 2 },
            { 17065, "Medallion of Steadfast Might", 2 }, { 18815, "Essence of the Pure Flame", 6 }, { 17203, "Sulfuron Ingot", 8 },
            { 17103, "Azuresong Mageblade", 8 }, { 18842, "Staff of Dominance", 8 }, { 17072, "Blastershot Launcher", 8 },
            { 17063, "Band of Accuria", 10 }, { 17204, "Eye of Sulfuras", 10 }, { 19137, "Onslaught Girdle", 10 },
            { 18816, "Perdition's Blade", 10 }, { 17076, "Bonereaver's Edge", 10 }, { 17104, "Spinal Reaper", 10 },
            { 18814, "Choker of the Fire Lord", 10 }, { 18817, "Crown of Destruction", 10 } } },
    { id = 509, name = "Ruins of Ahn'Qiraj", kind = "raid", levels = { 60, 60 }, size = 20,
        bosses = { { "Kurinnaxx" }, { "General Rajaxx" }, { "Moam" }, { "Buru the Gorger" }, { "Ayamiss the Hunter" }, { "Ossirian the Unscarred" } } },
    { id = 531, name = "Ahn'Qiraj Temple", kind = "raid", levels = { 60, 60 }, size = 40,
        bosses = { { "The Prophet Skeram" }, { "Silithid Royalty", optional = true }, { "Battleguard Sartura" }, { "Fankriss the Unyielding" },
            { "Viscidus", optional = true }, { "Princess Huhuran" }, { "Twin Emperors" }, { "Ouro", optional = true }, { "C'Thun" } } },
}

-- Reputation rewards worth planning a run around. faction: the client's faction ID; standing: 5 Friendly, 6 Honored,
-- 7 Revered, 8 Exalted. instances: where the reputation is earned.
C.REPUTATION = {
    { faction = 749, name = "Hydraxian Waterlords", instances = { 409 }, rewards = {
        { item = 17333, name = "Aqual Quintessence", standing = 6, why = "Douses Molten Core's runes" },
        { item = 22754, name = "Eternal Quintessence", standing = 7, why = "A reusable Aqual Quintessence" } } },
    { faction = 529, name = "Argent Dawn", instances = { 289, 329 }, rewards = {} },
    { faction = 59, name = "Thorium Brotherhood", instances = { 230, 409 }, rewards = {} },
    { faction = 576, name = "Timbermaw Hold", instances = {}, rewards = {} },
    { faction = 609, name = "Cenarion Circle", instances = { 509 }, rewards = {} },
    { faction = 910, name = "Brood of Nozdormu", instances = { 531 }, rewards = {} },
}

-- Built once, on first use.
local byID, byName, items, built
local function Normalize(text)
    if type(text) ~= "string" then return nil end
    return (text:lower():gsub("’", "'"):gsub("^the ", ""):gsub("[^%w']", ""))
end
C.Normalize = Normalize

local function Build()
    if built then return end
    built = true
    byID, byName, items = {}, {}, {}
    for _, inst in ipairs(C.INSTANCES) do
        inst.instance = inst.instance or inst.id
        inst.provenance = FOREVER[inst.instance] and "forever" or "inherited"
        byID[inst.id] = inst
        byName[Normalize(inst.name)] = inst
        inst.bossIndex = {}
        for i, boss in ipairs(inst.bosses) do
            boss.name, boss.index, boss.key = boss[1], i, inst.id .. ":" .. i
            boss.provenance = "inherited"
            inst.bossIndex[Normalize(boss.name)] = boss
        end
        for _, drop in ipairs(inst.loot or {}) do
            local id = drop[1]
            local boss = inst.bosses[drop[3]]
            items[id] = items[id] or { id = id, name = drop[2], sources = {} }
            table.insert(items[id].sources, { kind = inst.kind, instance = inst.id, boss = boss and boss.key, bossName = boss and boss.name,
                provenance = "inherited" })
        end
        for _, key in ipairs(inst.keys or {}) do
            if key.item then
                items[key.item] = items[key.item] or { id = key.item, name = key.name, sources = {} }
                table.insert(items[key.item].sources, { kind = "key", instance = inst.id, provenance = "inherited" })
            end
        end
    end
    for _, rep in ipairs(C.REPUTATION) do
        for _, reward in ipairs(rep.rewards) do
            items[reward.item] = items[reward.item] or { id = reward.item, name = reward.name, sources = {} }
            table.insert(items[reward.item].sources, { kind = "reputation", faction = rep.faction, factionName = rep.name,
                standing = reward.standing, provenance = "inherited" })
        end
    end
end

function C.Instance(id) Build(); return byID[id] end
-- The instance the client is in, by ID first; a name only fills in for an ID this reference does not hold.
-- Upper Blackrock Spire shares Lower's instance ID: the tracker decides between them by the bosses it sees.
function C.ForInstance(instanceID, name)
    Build()
    local inst = byID[instanceID]
    if inst then return inst end
    for _, i in ipairs(C.INSTANCES) do if i.instance == instanceID then return i end end
    return byName[Normalize(name)]
end
function C.ForName(name) Build(); return byName[Normalize(name)] end
function C.Boss(inst, name)
    if not inst then return nil end
    Build()
    return inst.bossIndex[Normalize(name)]
end
function C.Item(id) Build(); return items[id] end
function C.Items() Build(); return items end
function C.All() Build(); return C.INSTANCES end
function C.IsForever(instanceID) return FOREVER[instanceID] == true end
