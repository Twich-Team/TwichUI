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
local C = { SOURCE = "TwichUI Adventure Center reference 3 (December 2026)" }
A.Content = C
-- adventure/data/*.lua add descriptions, boss notes, loot, quests, factions and supplies to A.Reference (see Merge below).
A.Reference = A.Reference or { instances = {}, factions = {}, supplies = {} }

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
        loot = { { 11815, "Hand of Justice" }, { 11684, "Ironfoe", 12 } } },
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
        keys = { { item = 16309, name = "Drakefire Amulet", why = "Carry this amulet to enter Onyxia's Lair", provenance = "forever" } },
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

-- The data files' detail, folded into C.INSTANCES and C.REPUTATION once. A reference instance that names itself (Blackwing
-- Lair, Naxxramas) is added; everything else enriches an instance listed above. Reference loot rows carry the slot, quality
-- and armour type so filters work before the client has loaded an item; the client's own answer wins once it arrives.
local merged
local function BossIndex(inst, name)
    if not name then return nil end
    for i, boss in ipairs(inst.bosses) do if boss[1] == name then return i end end
end

-- Match exact Forever encounter IDs to the named creatures already in this instance.
local SCHOLOMANCE_ALIASES = {
    Kirtonos = { name = "Kirtonos the Herald", encounter = 2805, npc = 10506 },
    ["Ras Frostwhisperer"] = { name = "Ras Frostwhisper", encounter = 2810, npc = 10508 },
}
local DROP_EVIDENCE = { historicalobserved = 1, foreverreference = 2, communityobserved = 3 }

-- Preserve positional keys used by saved runs. New sources are appended and stay optional
-- until we have evidence about which kills count toward a full clear.
local function MergeCatalog(have, catalog)
    local function Owner(inst, name)
        local upper = inst.id == 229 and have[1229]
        return upper and BossIndex(upper, name) and upper or inst
    end
    for id, data in pairs(catalog or {}) do
        local inst = have[id]
        if inst then
            inst.journalMap = data.journalMap
            local indexes = {}
            for _, raw in ipairs(data.encounters or {}) do
                local owner = have[raw.wing] or Owner(inst, raw.name)
                if raw.clientName then owner = Owner(owner, raw.clientName) end
                local index = BossIndex(owner, raw.clientName or raw.name) or BossIndex(owner, raw.name)
                if not index then
                    index = #owner.bosses + 1
                    owner.bosses[index] = { raw.clientName or raw.name, optional = true, catalogOnly = true }
                end
                local boss = owner.bosses[index]
                boss.referenceEncounter, boss.npc = raw.encounter, raw.npc
                boss.clientName = raw.clientName or boss.clientName
                local alias = owner.id == 289 and SCHOLOMANCE_ALIASES[raw.clientName]
                if alias and alias.encounter == raw.encounter and (not raw.npc or raw.npc == alias.npc) then
                    local target = BossIndex(owner, alias.name)
                    local canonical = owner.bosses[target]
                    if canonical and canonical.npc == alias.npc then
                        boss.aliasOf = canonical
                        canonical.referenceEncounter, canonical.clientName = raw.encounter, raw.clientName
                        canonical.legacyIndex = index
                        index = target
                    end
                end
                indexes[raw.name] = { owner = owner, index = index }
            end
            local covered, existingByOwner = {}, {}
            for _, raw in ipairs(data.drops or {}) do
                local source = indexes[raw[3]]
                local owner = source and source.owner or have[raw[8]] or inst
                owner.loot = owner.loot or {}
                local boss = source and source.index or nil
                local label = raw[6] ~= "" and raw[6] or nil
                local provenance = raw[7] or "foreverreference"
                local observationBuild = raw[9]
                local details = raw[10] or (data.lootDetails and data.lootDetails[raw[1]])
                local key = raw[1] .. ":" .. (boss or 0) .. ":" .. (label or "")
                local used, existingRows = covered[owner], existingByOwner[owner]
                if not used then
                    used, existingRows = {}, {}
                    covered[owner], existingByOwner[owner] = used, existingRows
                    for _, existing in ipairs(owner.loot) do
                        local existingKey = existing[1] .. ":" .. (existing[3] or 0) .. ":" .. (existing.sourceLabel or "")
                        existingRows[existingKey] = existingRows[existingKey] or existing
                    end
                end
                local encounter = owner.bosses[boss]
                local previous = used[key]
                if not previous or encounter and encounter.legacyIndex
                    and (DROP_EVIDENCE[provenance] or 0) > (DROP_EVIDENCE[previous] or 0) then
                    local match = existingRows[key]
                    if match then
                        match[2] = raw[2]
                        if (DROP_EVIDENCE[provenance] or 0) >= (DROP_EVIDENCE[match.provenance] or 0) then
                            match.provenance, match.dropType = provenance, raw[4]
                            match.observationBuild, match.sourceDetails = observationBuild, details
                        end
                        match.quality = raw[5] >= 0 and raw[5] or match.quality
                    else
                        match = { raw[1], raw[2], boss, provenance = provenance,
                            dropType = raw[4], sourceLabel = label, observationBuild = observationBuild, sourceDetails = details,
                            quality = raw[5] >= 0 and raw[5] or nil }
                        owner.loot[#owner.loot + 1] = match
                        existingRows[key] = match
                    end
                    used[key] = provenance
                end
            end
            for _, raw in ipairs(data.quests or {}) do
                local owner = have[raw.wing] or inst
                owner.quests = owner.quests or {}
                local entry
                for _, old in ipairs(owner.quests) do
                    if old.id == raw.id or not old.id and raw.side and old.side == raw.side and old.name == raw.name then
                        entry = old
                        entry.id = raw.id
                        break
                    end
                end
                if entry then
                    entry.start = entry.start or raw.start
                    entry.goal = entry.goal or raw.goal
                    entry.requires, entry.giver, entry.startPoint = raw.requires, raw.giver, raw.startPoint
                    if entry.turnIn and entry.turnIn == entry.start then entry.endPoint = raw.startPoint end
                    if raw.rewards then entry.rewards = raw.rewards end
                    entry.observedRewards = raw.observedRewards
                    entry.min, entry.side = raw.min or entry.min, raw.side or entry.side
                    entry.provenance = "foreverreference"
                else
                    raw.min = raw.min or raw.level
                    raw.provenance = "foreverreference"
                    owner.quests[#owner.quests + 1] = raw
                end
            end
        end
    end
end

local function ApplyEncounterPlan(inst, ref)
    for name, notes in pairs(ref.bosses or {}) do
        local index = BossIndex(inst, name)
        if index and type(notes) == "table" then
            local boss = inst.bosses[index]
            boss.note, boss.tank, boss.healer, boss.dps = notes.note, notes.tank, notes.healer, notes.dps
        end
    end
    for alias, encounter in pairs(ref.encounterAliases or {}) do
        local oldIndex, index = BossIndex(inst, alias), BossIndex(inst, encounter)
        if oldIndex and index then inst.bosses[oldIndex].aliasOf = inst.bosses[index] end
    end
    for position, name in ipairs(ref.progression or {}) do
        local index = BossIndex(inst, name)
        if index then
            local boss = inst.bosses[index]
            boss.optional = nil
            boss.progressionOrder = position
        end
    end
    for name, status in pairs(ref.encounterStatus or {}) do
        local index = BossIndex(inst, name)
        if index then inst.bosses[index].status = status end
    end
end

local function MergeDropObservations(have, rows, observer)
    for _, row in ipairs(rows or {}) do
        local instance, npc, encounter, item, name, quality = unpack(row)
        local inst = have[instance]
        local index = inst and BossIndex(inst, encounter)
        if index and inst.bosses[index].npc == npc then
            inst.loot = inst.loot or {}
            local match
            for _, drop in ipairs(inst.loot) do
                if drop[1] == item and drop[3] == index then match = drop; break end
            end
            if not match then
                match = { item, name, index }
                inst.loot[#inst.loot + 1] = match
            end
            if (DROP_EVIDENCE[match.provenance] or 0) < DROP_EVIDENCE.communityobserved then
                match[2], match.quality, match.slot = name, quality, "Recipe"
                match.provenance, match.dropType = "communityobserved", "boss"
                match.sourceDetails = { observer = observer }
            end
        end
    end
end

-- ForeverDB.net (TwichUI_Places/Loot.lua, GPL-3.0) is the source of truth for what bosses and trash drop. Its rows replace
-- the reference's. Where ForeverDB has loot for a boss (or for an instance's trash), a reference item it does not list there
-- is left out (the owner's choice). Where it has none, the reference stays. What is left out is remembered, so a wishlisted
-- item can still be shown in the wishlist (C.Unlisted).
local function DropID(d) if type(d) == "table" then return d[1], d[2], d[3] end return d end
local function MergeForever(have, data)
    for _, entry in ipairs(data and data.instances or {}) do
        local inst = have[entry.id]
        if inst then
            local owners = { inst, entry.id == 229 and have[1229] or nil }
            local function Find(name, encounter)
                for _, owner in ipairs(owners) do
                    for i, boss in ipairs(owner.bosses) do
                        if not boss.aliasOf and encounter > 0 and boss.referenceEncounter == encounter then return owner, i end
                    end
                end
                local want = C.Normalize(name)
                for _, owner in ipairs(owners) do
                    for i, boss in ipairs(owner.bosses) do
                        if C.Normalize(boss[1]) == want or C.Normalize(boss.clientName) == want then return owner, i end
                    end
                end
            end
            local function Canonical(owner, index)
                local boss = index and owner.bosses[index]
                return boss and (boss.aliasOf or boss)
            end
            local places, trash, rows = {}, {}, {}   -- [boss] = { [id] = drop }, [id] = trash drop, new rows
            for _, raw in ipairs(entry.bosses) do
                local owner, index = Find(raw[1], raw[2])
                if #raw[3] > 0 or #raw[4] > 0 then
                    if not index then
                        owner, index = inst, #inst.bosses + 1
                        inst.bosses[index] = { raw[1], optional = true, catalogOnly = true }
                    end
                    local boss = Canonical(owner, index)
                    places[boss] = places[boss] or {}
                    for _, list in ipairs({ raw[3], raw[4] }) do
                        for _, d in ipairs(list) do
                            local id = DropID(d)
                            places[boss][id] = d
                        end
                    end
                    for _, d in ipairs(raw[3]) do rows[#rows + 1] = { owner, index, d } end
                end
            end
            for _, list in ipairs({ entry.trash, entry.trashAlso }) do
                for _, d in ipairs(list or {}) do trash[DropID(d)] = d end
            end
            for _, d in ipairs(entry.trash or {}) do rows[#rows + 1] = { inst, nil, d } end
            local function Apply(row, d, dropType)
                local _, chance, kills = DropID(d)
                row.provenance, row.dropType = kills == 0 and "foreverdbclassic" or "foreverdb", dropType
                if chance then row.chance, row.kills = chance, kills end
                -- assigning nil to a key a row never had would still make room for it
                if row.sourceLabel then row.sourceLabel = nil end
                if row.observationBuild then row.observationBuild = nil end
            end
            local hasTrash, hasBoss = next(trash) ~= nil, next(places) ~= nil
            local kept = {}   -- [boss or "trash"] = { [id] = row }
            for _, owner in ipairs(owners) do
                local loot = {}
                for _, row in ipairs(owner.loot or {}) do
                    local id, boss = row[1], Canonical(owner, row[3])
                    local here
                    if boss then here = places[boss] and places[boss][id] else here = trash[id] end
                    local key = boss or "trash"
                    kept[key] = kept[key] or {}
                    local covered
                    if boss then covered = places[boss] ~= nil
                    elseif row.dropType == "trash" then covered = hasTrash
                    else covered = hasBoss end   -- shared, treasure and the like: ForeverDB places them on a boss or trash
                    if here then
                        if not kept[key][id] then
                            Apply(row, here, boss and "boss" or "trash")
                            kept[key][id], loot[#loot + 1] = row, row
                        end
                    elseif not covered then
                        loot[#loot + 1] = row
                    else
                        owner.unlisted = owner.unlisted or {}
                        owner.unlisted[#owner.unlisted + 1] = row
                    end
                end
                owner.loot = loot
            end
            for _, new in ipairs(rows) do
                local owner, index, d = new[1], new[2], new[3]
                local id = DropID(d)
                local key = Canonical(owner, index) or "trash"
                local info = data.items[id]
                kept[key] = kept[key] or {}
                if info then
                    local row = kept[key][id]
                    if not row then
                        row = { id, info[1], index }
                        Apply(row, d, index and "boss" or "trash")
                        kept[key][id] = row
                        owner.loot = owner.loot or {}
                        owner.loot[#owner.loot + 1] = row
                    end
                    row[2], row.quality = info[1], info[2]
                end
            end
        end
    end
end

local function Merge()
    if merged then return end
    merged = true
    local REF = A.Reference
    local have = {}
    for _, inst in ipairs(C.INSTANCES) do have[inst.id] = inst end
    local added = {}
    for id, ref in pairs(REF.instances or {}) do
        if not have[id] and type(ref.name) == "string" and type(ref.order) == "table" then
            local bosses = {}
            for _, name in ipairs(ref.order) do bosses[#bosses + 1] = { name, optional = ref.optional and ref.optional[name] or nil } end
            local inst = { id = id, name = ref.name, kind = ref.kind or "raid", levels = ref.levels, size = ref.size,
                instance = ref.mapID or id, bosses = bosses }
            added[#added + 1] = inst
            have[id] = inst
        end
    end
    table.sort(added, function(a, b) return a.id < b.id end)
    for _, inst in ipairs(added) do C.INSTANCES[#C.INSTANCES + 1] = inst end
    for id, ref in pairs(REF.instances or {}) do
        local inst = have[id]
        if inst then
            inst.zone, inst.entrance, inst.side, inst.summary = ref.zone, ref.entrance, ref.side, ref.summary
            inst.objectives, inst.wings, inst.quests = ref.objectives, ref.wings, ref.quests
            inst.factsVerified, inst.completionUnknown, inst.access = ref.factsVerified, ref.completionUnknown, ref.access
            inst.art, inst.aliases = inst.art or ref.art, ref.aliases
            inst.size = inst.size or ref.size or (inst.kind == "dungeon" and 5 or nil)
            inst.loot = inst.loot or {}
            local listed = {}
            for _, drop in ipairs(inst.loot) do listed[drop[1]] = drop end
            for _, row in ipairs(ref.loot or {}) do
                local id = row[1]
                if type(id) == "number" then
                    local drop = listed[id]
                    if not drop then
                        drop = { id, row[2], BossIndex(inst, row[3] or nil) }
                        inst.loot[#inst.loot + 1] = drop
                        listed[id] = drop
                    end
                    drop.slot, drop.quality, drop.armor, drop.weapon = row[4], row[5], row[6], row[7]
                    if row.provenance then
                        drop.provenance, drop.dropType, drop.sourceDetails = row.provenance, row.dropType, row.sourceDetails
                    end
                end
            end
        end
    end
    MergeCatalog(have, REF.foreverCatalog)
    MergeDropObservations(have, REF.dropRateObservations, "Forever Drop Rate")
    MergeDropObservations(have, REF.dropTableObservations, "Forever Drop Tables")
    MergeForever(have, R.ForeverLootData)
    -- The loot now lives in the reference rows: let the file's copy go. Entrances stay for the maps.
    if R.ForeverLootData then R.ForeverLootData.items, R.ForeverLootData.instances = nil, nil end
    for id, data in pairs(REF.foreverReputation or {}) do
        local ref = REF.factions[id] or { name = data.name, rewards = {} }
        REF.factions[id] = ref
        ref.rewards = ref.rewards or {}
        local seen = {}
        for _, reward in ipairs(ref.rewards) do seen[reward.item] = reward end
        for _, reward in ipairs(data.rewards or {}) do
            if not seen[reward.item] then ref.rewards[#ref.rewards + 1] = reward end
        end
    end
    for factionID, ref in pairs(REF.factions or {}) do
        local rep
        for _, r in ipairs(C.REPUTATION) do if r.faction == factionID then rep = r end end
        if not rep then
            rep = { faction = factionID, name = ref.name, instances = {}, rewards = {} }
            C.REPUTATION[#C.REPUTATION + 1] = rep
        end
        rep.summary, rep.how, rep.side = ref.summary, ref.how, ref.side
        if ref.instances and #ref.instances > 0 then rep.instances = ref.instances end
        local known = {}
        for _, reward in ipairs(rep.rewards) do known[reward.item] = reward end
        for _, reward in ipairs(ref.rewards or {}) do
            if type(reward.item) == "number" and not known[reward.item] then
                rep.rewards[#rep.rewards + 1] = reward
                known[reward.item] = reward
            elseif known[reward.item] then
                known[reward.item].kind = known[reward.item].kind or reward.kind
            end
        end
    end
end
C.Merge = Merge

-- Built once, on first use.
local byID, byName, items, current, unlisted, built
local AVAILABILITY_LABEL = {
    available = "Available on Forever", announced = "Announced · unreleased",
    unconfirmed = "Availability unconfirmed", unsupported = "Unsupported on Forever",
}
local function AvailabilityIndex()
    local index = {}
    for state, ids in pairs(A.Reference.availability or {}) do
        for _, id in ipairs(ids) do index[id] = state end
    end
    return index
end
local function Normalize(text)
    if type(text) ~= "string" then return nil end
    return (text:lower():gsub("’", "'"):gsub("^the ", ""):gsub("[^%w']", ""))
end
C.Normalize = Normalize

local function IndexQuestReward(inst, quest, id, name, provenance)
    items[id] = items[id] or { id = id, name = name, sources = {} }
    local item = items[id]
    item.name = item.name or name
    table.insert(item.sources, { kind = "quest", instance = inst.id, quest = quest.name, questID = quest.id,
        provenance = provenance, expected = name })
end

local SOURCE_FIELDS = { "dropType", "sourceLabel", "observationBuild", "sourceDetails", "chance", "kills" }
local function Build()
    if built then return end
    built = true
    if not R.ForeverLootData and C_AddOns and C_AddOns.LoadAddOn then pcall(C_AddOns.LoadAddOn, "TwichUI_Places") end
    Merge()
    byID, byName, items, current, unlisted = {}, {}, {}, {}, {}
    local availability = AvailabilityIndex()
    for _, inst in ipairs(C.INSTANCES) do
        inst.instance = inst.instance or inst.id
        inst.provenance = (FOREVER[inst.instance] or inst.factsVerified) and "forever" or "inherited"
        inst.availability = availability[inst.id] or "unconfirmed"
        if inst.availability == "available" then current[#current + 1] = inst end
        inst.raidReference = inst.kind == "raid" and inst.availability ~= "available"
        byID[inst.id] = inst
        byName[Normalize(inst.name)] = inst
        for _, alias in ipairs(inst.aliases or {}) do byName[Normalize(alias)] = inst end
        local ref = A.Reference.instances[inst.id] or {}
        ApplyEncounterPlan(inst, ref)
        local slots, roster = inst.bosses, {}
        inst.bossIndex, inst.bossByKey, inst.bossByEncounter = {}, {}, {}
        for i, boss in ipairs(slots) do
            local key = inst.id .. ":" .. i
            local canonical = boss.aliasOf or boss
            inst.bossIndex[Normalize(boss[1])] = canonical
            inst.bossByKey[key] = canonical
            if boss.aliasOf then
                canonical.legacyKey = key
            else
                boss.name, boss.index, boss.key = boss[1], i, key
                boss.provenance = ((boss.clientName or inst.factsVerified) and "forever") or boss.catalogOnly and "foreverreference" or "inherited"
                roster[#roster + 1] = boss
            end
            if boss.referenceEncounter and boss.clientName then
                inst.bossByEncounter[boss.referenceEncounter] = canonical
            end
        end
        if ref.progression then
            table.sort(roster, function(a, b)
                local first, second = a.progressionOrder or math.huge, b.progressionOrder or math.huge
                if first == second then return a.index < b.index end
                return first < second
            end)
        end
        for i, boss in ipairs(roster) do boss.index = i end
        inst.bosses = roster
        for _, drop in ipairs(inst.loot or {}) do
            local id = drop[1]
            local boss = slots[drop[3]]
            if boss and boss.aliasOf then boss = boss.aliasOf end
            items[id] = items[id] or { id = id, name = drop[2], sources = {} }
            local item = items[id]
            if drop.provenance == "foreverreference" or drop.provenance == "communityobserved" or drop.provenance == "historicalobserved"
                or drop.provenance == "foreverdb" or drop.provenance == "foreverdbclassic" then
                item.name = drop[2]
            end
            item.slot, item.quality, item.armor = item.slot or drop.slot, item.quality or drop.quality, item.armor or drop.armor
            item.weapon = item.weapon or drop.weapon
            -- only the fields a source has: a table built with nil ones keeps room for them, thousands of times over
            local source = { kind = inst.kind, instance = inst.id, provenance = drop.provenance or "inherited" }
            if boss then source.boss, source.bossName = boss.key, boss.name end
            if drop[2] ~= item.name then source.expected = drop[2] end
            for _, field in ipairs(SOURCE_FIELDS) do
                if drop[field] then source[field] = drop[field] end
            end
            table.insert(item.sources, source)
        end
        for _, drop in ipairs(inst.unlisted or {}) do
            local boss = slots[drop[3]]
            if boss and boss.aliasOf then boss = boss.aliasOf end
            unlisted[drop[1]] = unlisted[drop[1]] or { id = drop[1], name = drop[2], slot = drop.slot, quality = drop.quality,
                armor = drop.armor, source = { kind = inst.kind, instance = inst.id, boss = boss and boss.key,
                    bossName = boss and boss.name, provenance = drop.provenance or "inherited", dropType = drop.dropType,
                    expected = drop[2] } }
        end
        for _, key in ipairs(inst.keys or {}) do
            if key.item then
                items[key.item] = items[key.item] or { id = key.item, name = key.name, sources = {} }
                table.insert(items[key.item].sources, { kind = "key", instance = inst.id, provenance = "inherited" })
            end
        end
    end
    for _, inst in ipairs(C.INSTANCES) do
        for _, q in ipairs(inst.quests or {}) do
            q.instance, q.provenance = inst.id, q.provenance or "inherited"
            local known = {}
            for i, reward in ipairs(q.rewards or {}) do
                local id, name = reward, nil
                if type(reward) == "table" then id, name = reward[1], reward[2] end
                if type(id) == "number" then
                    q.rewards[i] = id
                    known[id] = true
                    IndexQuestReward(inst, q, id, name, q.provenance)
                end
            end
            for _, reward in ipairs(q.observedRewards or {}) do
                if not known[reward[1]] then IndexQuestReward(inst, q, reward[1], reward[2], "communityobserved") end
            end
        end
    end
    for _, rep in ipairs(C.REPUTATION) do
        for _, reward in ipairs(rep.rewards) do
            items[reward.item] = items[reward.item] or { id = reward.item, name = reward.name, sources = {} }
            table.insert(items[reward.item].sources, { kind = "reputation", faction = rep.faction, factionName = rep.name,
                standing = reward.standing, provenance = reward.provenance or "inherited" })
        end
    end
end

-- An item the journal no longer lists because ForeverDB does not: { id, name, ..., source }, or nil.
function C.Unlisted(id) Build(); return not items[id] and unlisted[id] or nil end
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
function C.BossByKey(inst, key)
    if not inst or not key then return nil end
    Build()
    return inst.bossByKey and inst.bossByKey[key]
end
function C.BossByEncounter(inst, id)
    if not inst or not id then return nil end
    Build()
    return inst.bossByEncounter and inst.bossByEncounter[id]
end
function C.EncounterStatus(boss)
    if not boss then return nil end
    return boss.status or (boss.progressionOrder and "Raid encounter") or
        (boss.rare and "Rare encounter") or (boss.optional and "Optional encounter") or "Encounter"
end
function C.Item(id) Build(); return items[id] end
function C.Items() Build(); return items end
function C.All() Build(); return C.INSTANCES end
function C.Available() Build(); return current end
function C.IsAvailable(inst) return inst ~= nil and inst.availability == "available" end
function C.AvailabilityLabel(inst) return AVAILABILITY_LABEL[inst and inst.availability or "unconfirmed"] end
function C.IsForever(instanceID)
    local inst = C.ForInstance(instanceID)
    return FOREVER[instanceID] == true or (inst and inst.factsVerified == true) or false
end
function C.Reputation() Build(); return C.REPUTATION end
function C.Supplies() return A.Reference.supplies or {} end
-- Every reference quest, with its instance: { quest, instance }.
local quests, questsByID
function C.Quests()
    Build()
    if quests then return quests end
    quests, questsByID = {}, {}
    for _, inst in ipairs(C.INSTANCES) do
        for _, q in ipairs(inst.quests or {}) do
            local entry = { quest = q, instance = inst }
            quests[#quests + 1] = entry
            if q.id and not questsByID[q.id] then questsByID[q.id] = entry end
        end
    end
    return quests
end
function C.QuestByID(id)
    C.Quests()
    return questsByID[id]
end
