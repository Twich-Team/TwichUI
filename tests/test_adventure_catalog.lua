-- Availability, licensed edition merge, stable encounter keys and native presentation boundaries.
dofile(TESTS .. "harness.lua")
local c = MakeClient("Moofasa", { "!!!TwichUI" })
c.C_Item = { GetItemInfo = function() end, GetItemInfoInstant = function() end,
    RequestLoadItemDataByID = function() error("a catalog-only browse never asks for item data") end }
local function Load(name)
    local chunk = assert(loadfile(ROOT .. "adventure/" .. name .. ".lua")); setfenv(chunk, c); chunk()
end
for _, name in ipairs({ "Store", "Ids", "Content", "data/Dungeons1", "data/Dungeons2", "data/Raids",
    "data/Forever", "data/Availability", "data/ForeverCatalog", "data/DropTableObservations", "data/EncounterPortraits", "data/QuestPlanning",
    "data/Factions", "Items", "Loot", "Runs", "Readiness", "Recommend", "UI" }) do Load(name) end
local A = c.TwichUI.Adventure
A.Store.Load()
local C, L, UI, REF = A.Content, A.Loot, A.UI, A.Reference
local liveRaids = {}
for _, instance in ipairs(C.All()) do
    if instance.kind == "raid" and C.IsAvailable(instance) then liveRaids[instance.id] = true end
    local path = UI.Art(instance):gsub("\\", "/"):gsub("^Interface/AddOns/!!!TwichUI/", ROOT)
    local tga = assert(io.open(path, "rb"), instance.name .. " thumbnail exists")
    local header = tga:read(18); tga:close()
    assert(header:byte(13) == 64 and header:byte(15) == 64, instance.name .. " has a square 64px thumbnail")
end
assert(liveRaids[249] and liveRaids[2981] and liveRaids[3052])
for id in pairs(liveRaids) do assert(id == 249 or id == 2981 or id == 3052) end
local hyjal, barrow = C.Instance(2981), C.Instance(3052)
assert(hyjal.completionUnknown and #hyjal.bosses == 13 and hyjal.bosses[13].name == "The Wild King")
assert(barrow.completionUnknown and #barrow.bosses == 9 and barrow.bosses[8].name == "Sonya Darkhallow")
assert(C.EncounterStatus(C.BossByEncounter(hyjal, 3349)) == "Raid encounter")
local umbrinoth = C.BossByEncounter(barrow, 3488)
assert(C.EncounterStatus(umbrinoth) == "Optional challenge" and umbrinoth.npc == 259913
    and umbrinoth.note:find("Sonya Darkhallow", 1, true))
for _, id in ipairs({ 278913, 278946, 278988 }) do
    local item = C.Item(id)
    local source = item and item.sources[1]
    assert(source and source.instance == barrow.id and source.boss == umbrinoth.key and source.provenance == "communityobserved")
end
local battalion = C.BossByEncounter(hyjal, 3339)
assert(C.Boss(hyjal, "Vaelorian") == battalion and C.BossByKey(hyjal, "2981:2") == battalion)
assert(C.Boss(hyjal, "Sylvestris Dusksong") == C.BossByEncounter(hyjal, 3340))
local raidRun = { instance = 2981, kills = { ["2981:2"] = {t = 1}, [battalion.key] = {t = 2} } }
local raidKilled, raidRequired, raidTotal, raidExtra = A.Runs.Progress(raidRun)
assert(raidKilled == 0 and raidRequired == 0 and raidTotal == 13 and raidExtra == 1)
assert(raidRun.kills["2981:2"].t == 1, "alias reconciliation preserves recorded data")
for _, id in ipairs({ 409, 469, 509, 531, 533, 309 }) do
    assert(not C.IsAvailable(C.Instance(id)) and C.Instance(id).name)
end
assert(C.Instance(309).availability == "unsupported" and C.Instance(533).availability == "unconfirmed")
assert(A.Readiness.Suggest(C.Instance(533), 60, "DRUID").instance == nil)
local brd = C.Instance(230)
assert(C.Boss(brd, "Emperor Dagran Thaurissan").key == "230:12")
local hall = C.Instance(3065)
assert(C.Boss(hall, "Infurnus").referenceEncounter == 3495 and not C.Boss(hall, "Magmatus"))
local scholomance = C.Instance(289)
local herald, lich = C.Boss(scholomance, "Kirtonos the Herald"), C.Boss(scholomance, "Ras Frostwhisper")
assert(#scholomance.bosses == 16 and herald.key == "289:1" and lich.key == "289:4")
assert(C.Boss(scholomance, "Kirtonos") == herald and C.Boss(scholomance, "Ras Frostwhisperer") == lich)
assert(C.BossByKey(scholomance, "289:17") == herald and C.BossByKey(scholomance, "289:18") == lich)
assert(C.BossByKey(scholomance, "289:16").name == "Kormok")
assert(herald.npc == 10506 and herald.referenceEncounter == 2805 and lich.npc == 10508 and lich.referenceEncounter == 2810)
local saved = { instance = 289, kills = { ["289:17"] = { t = 1 }, ["289:18"] = { t = 2 }, ["289:4"] = { t = 3 } } }
local killed, required, total, extra = A.Runs.Progress(saved)
assert(killed == 2 and required == 11 and total == 16 and extra == 0, "legacy keys count once for each encounter")
assert(A.Runs.BossKill(saved, herald) == saved.kills["289:17"] and saved.kills["289:1"] == nil,
    "reading a former alias key preserves the saved run")
assert(A.Runs.MatchBoss(saved, 2805, nil) == herald and A.Runs.MatchBoss(saved, 2810, "Ras Frostwhisperer") == lich)
local db, character = A.Store.DB(), A.Store.CharKey()
local live = { id = 123, instance = 289, content = 289, started = c.time(), kills = {}, flags = {} }
db.runs[1], db.active[character], A.Runs.inside = live, live.id, true
local first = A.Runs.Kill(2805, "Kirtonos", "boss")
local same, outcome = A.Runs.Kill(2805, "Kirtonos the Herald", "encounter")
assert(first and first == same and outcome == "duplicate" and live.kills["289:1"] == first and not live.kills["289:17"])
assert(A.Runs.Kill(2810, nil, "encounter") and live.kills["289:4"] and A.Runs.Progress(live) == 2)
db.runs[1], db.active[character], A.Runs.inside = nil, nil, false
local armbraces = L.Search({ item = 13969, instance = 289, boss = herald.key, browse = true })
assert(#armbraces == 1 and armbraces[1].provenance == "communityobserved" and armbraces[1].bossName == herald.name)
local shivery = L.Search({ item = 18693, instance = 289, boss = lich.key, browse = true })
assert(#shivery == 1 and shivery[1].provenance == "foreverreference", "a confirmed reference survives an older recorded match")
L.ObserveDrop(289, 987654, "289:17")
local oldDrop = L.Search({ item = 987654, instance = 289, boss = herald.key, browse = true })
assert(#oldDrop == 1 and oldDrop[1].bossName == herald.name and oldDrop[1].provenance == "observed")
assert(A.Store.DB().observed.drops[289][987654].boss == "289:17", "old observations are never rewritten")
local gnomeregan = A.Reference.portraits[90]
assert(gnomeregan.grubbis[1] == 144378 and gnomeregan.viscousfallout[1] == 5497)
assert(gnomeregan.electrocutioner6000[1] == 6915 and gnomeregan.crowdpummeler960[1] == 6774,
    "the Gnomeregan preview has four independently corroborated creature models")
local itemCatalog = C.Items
C.Items = function() error("empty wishlist should not enumerate the loot catalog") end
assert(next(L.WishedByInstance()) == nil)
C.Items = itemCatalog
local rowCount = #L.Search({ browse = true })
assert(rowCount > 2100, "the full default catalog includes new sources")
for _, record in ipairs({
    { 253908, 389, "Taragaman the Hungerer" }, { 253908, 36, "Gilnid" }, { 253908, 33, "Rethilgore" },
    { 253910, 36, "Gilnid" }, { 253910, 33, "Rethilgore" }, { 253938, 36, "Edwin VanCleef" },
    { 253938, 43, "Skum" }, { 253938, 33, "Baron Silverlaine" }, { 253938, 48, "Ghamoo-ra" },
    { 253938, 34, "Targorr the Dread" },
}) do
    local boss = assert(C.Boss(C.Instance(record[2]), record[3]))
    local drops = L.Search({ item = record[1], instance = record[2], boss = boss.key, browse = true })
    assert(#drops == 1 and drops[1].provenance == "communityobserved" and drops[1].sourceDetails.observer == "ForeverDB")
end
local enchantment = L.Search({ item = 22309, instance = 429, browse = true })
assert(#enchantment == 1 and enchantment[1].bossName == "Magister Kalendris"
    and enchantment[1].provenance == "communityobserved" and enchantment[1].sourceDetails.observer == "Booty Bay Broker")
for _, record in ipairs({ { 253940, 33, "Razorclaw the Butcher" }, { 253984, 47, "Overlord Ramtusk" } }) do
    local boss = assert(C.Boss(C.Instance(record[2]), record[3]))
    local drops = L.Search({ item = record[1], instance = record[2], boss = boss.key, browse = true })
    assert(#drops == 1 and drops[1].provenance == "communityobserved"
        and drops[1].sourceDetails.observer == "Forever Drop Rate")
end
for _, source in ipairs({ { "Forever Drop Rate", REF.dropRateObservations },
    { "Forever Drop Tables", REF.dropTableObservations } }) do
    for _, record in ipairs(source[2]) do
        local instance, npc, name, item = unpack(record)
        local boss = assert(C.Boss(C.Instance(instance), name))
        local drops = L.Search({ item = item, instance = instance, boss = boss.key, browse = true })
        assert(boss.npc == npc and #drops == 1 and drops[1].bossName == name and drops[1].dropType == "boss")
        assert(drops[1].provenance == "communityobserved" and drops[1].sourceDetails.observer == source[1])
    end
end
assert(#L.Search({ item = 253978, instance = 48, browse = true }) == 2, "two different encounters retain their sources")
local circlet = L.Search({ item = 253980, instance = 48, browse = true })
assert(#circlet == 1 and circlet[1].bossName == "Baron Aquanis" and circlet[1].provenance == "communityobserved"
    and circlet[1].sourceDetails.observer == "Forever Drop Tables", "the new observation stays scoped to Aquanis")
local vanCleef = C.Boss(C.Instance(36), "Edwin VanCleef")
local recipe = L.Search({ instance = 36, item = 253948, boss = vanCleef.key, browse = true })
assert(#recipe == 1 and recipe[1].sourceDetails.observer == "Wowhead Forever" and recipe[1].bossName == vanCleef.name)
for _, item in ipairs({ 287037, 287040 }) do
    local terrace = L.Search({ instance = 3001, item = item, browse = true })
    assert(#terrace == 1 and terrace[1].dropType == "trash" and not terrace[1].boss and
        terrace[1].sourceDetails.observer == "Wowhead Forever")
end
for _, pair in ipairs({ { 286990, 2959 }, { 286998, 2970 }, { 287026, 2994 }, { 287042, 3001 } }) do
    local sources = L.Search({ item = pair[1], instance = pair[2], browse = true })
    assert(#sources == 1 and sources[1].dropType == "trash" and sources[1].provenance == "foreverreference",
        "current reference restores the correct instance trash claim for " .. pair[1])
end
local tribute = L.Search({ item = 18655, instance = 429, browse = true })
assert(#tribute == 1 and tribute[1].dropType == "treasure" and tribute[1].sourceLabel == "Gordok Tribute Chest")
for _, itemID in ipairs({ 8766, 8952, 13446 }) do
    local yields = L.Search({ item = itemID, instance = 429, browse = true })
    assert(#yields == 1 and yields[1].dropType == "treasure" and not yields[1].boss and
        yields[1].sourceLabel == "Gordok Tribute Chest" and yields[1].provenance == "communityobserved" and
        yields[1].sourceDetails.observer == "Forever Drop Rate", "recorded yields retain the exact Tribute source")
end
local mana = L.Search({ item = 13444, instance = 429, browse = true })
assert(#mana == 1 and mana[1].dropType == "treasure" and mana[1].sourceLabel == "Gordok Tribute Chest"
    and mana[1].sourceDetails.observer == "Wowhead Forever", "Mana Potion keeps its observed chest and publisher")
for _, record in ipairs({
    {33, 253904, "Rethilgore"}, {34, 253982, "Dextren Ward"},
    {36, 253902, "Captain Greenskin"}, {36, 253946, "Edwin VanCleef"},
    {90, 7091, "Viscous Fallout"}, {429, 7091, "Hydrospawn"},
}) do
    local found
    for _, source in ipairs(L.Search({ instance = record[1], item = record[2], browse = true })) do
        if source.bossName == record[3] and source.sourceDetails and source.sourceDetails.observer == "Wowhead Forever" then found = true end
    end
    assert(found, "verified recipe shows its exact Forever encounter: " .. record[3])
end
local pool = L.Search({ item = 251353, instance = 90, browse = true })
assert(#pool == 1 and pool[1].dropType == "recipepool" and pool[1].provenance == "foreverreference")
assert(pool[1].sourceLabel == "Shared recipe pool" and not pool[1].boss and not pool[1].bossName)
assert(#L.Search({ item = 251353, instance = 429, browse = true }) == 0)
local mara = C.Instance(349)
local maraIDs = { ["Noxxion"] = { 422, 13282 }, ["Razorlash"] = { 423, 12258 },
    ["Lord Vyletongue"] = { 424, 12236 }, ["Celebras the Cursed"] = { 425, 12225 },
    ["Landslide"] = { 426, 12203 }, ["Tinkerer Gizlock"] = { 427, 13601 },
    ["Rotgrip"] = { 428, 13596 }, ["Princess Theradras"] = { 429, 12201 } }
for name, expected in pairs(maraIDs) do
    local boss = assert(C.Boss(mara, name), name)
    assert(boss.referenceEncounter == expected[1] and boss.npc == expected[2], name .. " native encounter and creature match")
end
assert(A.Items.requests == 0)
local cuffs = L.Search({ item = 14148, instance = 389, browse = true })
assert(#cuffs == 1 and cuffs[1].expected == "Crystalline Cuffs" and cuffs[1].provenance == "foreverreference")
local bracers = L.Search({ item = 14147, instance = 389, browse = true })
assert(#bracers == 1 and bracers[1].bossName == "Jergosh the Invoker")
local rolls = L.Search({ item = 252814, instance = 34, browse = true })
assert(#rolls == 2 and (rolls[1].dropType == "recipepool" or rolls[2].dropType == "recipepool"),
    "a shared recipe pool coexists with the specific player record")
local bazil = L.Search({ item = 252814, instance = 34, boss = C.Boss(C.Instance(34), "Bazil Thredd").key, browse = true })
assert(#bazil == 1 and bazil[1].bossName == "Bazil Thredd" and bazil[1].provenance == "communityobserved")
assert(not bazil[1].observed and UI.PROVENANCE_SHORT[bazil[1].provenance] == "Player records")
local rockslicer = L.Search({ item = 872, instance = 36, browse = true })
assert(#rockslicer == 1 and rockslicer[1].bossName == "Rhahk'Zor" and rockslicer[1].provenance == "historicalobserved")
assert(rockslicer[1].observationBuild == 71139 and UI.PROVENANCE_SHORT[rockslicer[1].provenance] == "Earlier records")
local anvil = L.Search({ item = 273086, instance = 36, browse = true })
assert(#anvil == 1 and anvil[1].bossName == "Gilnid" and anvil[1].provenance == "historicalobserved")
assert(not anvil[1].observationBuild and anvil[1].sourceDetails.polestarThrough == "2026-11-20"
    and anvil[1].sourceDetails.polestarVoters == 6)
assert(#L.Search({ item = 273086, instance = 43, browse = true }) == 0)
L.SetWished(872, true)
assert(L.IsWished(872) and L.WishedCount(36) == 0, "earlier-only records stay out of the automatic dungeon wishlist")
L.SetWished(872, false)
local infusion = L.Search({ item = 279297, browse = true })
assert(#infusion == 2 and infusion[1].instance ~= infusion[2].instance and infusion[1].dropType == "trash" and infusion[2].dropType == "trash")
local rootsilk = L.Search({ item = 279511, instance = 3052, browse = true })
assert(#rootsilk == 1 and rootsilk[1].expected == "Rootsilk Cuffs" and rootsilk[1].dropType == "trash" and not rootsilk[1].boss)
assert(#L.Search({ item = 279511, instance = 2981, browse = true }) == 0)
local pearlyGown = L.Search({ item = 253910, instance = 389, browse = true })
assert(#pearlyGown == 1 and pearlyGown[1].bossName == "Bazzalan" and pearlyGown[1].provenance == "communityobserved")
local relic = L.Search({ item = 270866, instance = 2998, browse = true })
assert(#relic == 1 and relic[1].expected == "Titan Relic" and relic[1].bossName == "Relic Guardian")
assert(relic[1].sourceDetails.startsQuest == 95664 and C.QuestByID(95664).quest.name == "Elder Knowledge")
local questReward = L.Search({ item = 270119, instance = 230, kind = "quest", browse = true })
assert(#questReward == 1 and questReward[1].questID == 7201 and questReward[1].provenance == "communityobserved")
assert(questReward[1].expected == "Dark Iron Signet" and not questReward[1].boss)
local durgenQuest = L.Search({ item = 274286, instance = 3065, browse = true })
assert(#durgenQuest == 1 and durgenQuest[1].dropType == "questobjective" and durgenQuest[1].bossName == "Durgen Dirgehammer")
assert(durgenQuest[1].observationBuild == 71309 and durgenQuest[1].sourceDetails.questObjectives[1][1] == 96393)
L.SetWished(274286, true)
assert(L.IsWished(274286) and L.WishedCount(3065) == 0, "quest-conditioned drops stay out of automatic dungeon matches")
L.SetWished(274286, false)
local morphaz = L.Search({ item = 20019, instance = 109, browse = true })
assert(#morphaz == 1 and morphaz[1].bossName == "Morphaz" and morphaz[1].sourceDetails.questObjectives[1][2] == "The Green Drake")
local note = L.Search({ item = 274463, instance = 47, browse = true })
assert(#note == 1 and note[1].dropType == "questobjective" and note[1].bossName == "Charlga Razorflank")
assert(note[1].observationBuild == 71346)
local fires = L.Search({ item = 277129, instance = 230, browse = true })
assert(#fires == 1 and fires[1].bossName == "Magmus" and fires[1].sourceDetails.questObjectives[1][2] == "Fragment of the Firelands")
local assembly = L.Search({ item = 9372, instance = 209, browse = true })
assert(#assembly == 1 and assembly[1].dropType == "assembly" and assembly[1].sourceLabel == "Assemble from drops" and not assembly[1].boss)
local components = assembly[1].sourceDetails.components
assert(#components == 2 and components[1][1] == 11086 and components[2][1] == 9379)
for _, part in ipairs(components) do
    assert(#L.Search({ item = part[1], instance = 209, browse = true }) > 0)
end
local tannin = {}
for _, row in ipairs(L.Search({ item = 18240, instance = 429, browse = true })) do
    if row.dropType == "treasure" then tannin[row.sourceLabel] = row.provenance end
end
assert(tannin["Knot Thimblejack's Cache"] == "foreverreference" and tannin["Ogre Tannin Basket"] == "foreverreference")
local treasures = L.Search({ instance = 429, text = "Knot Thimblejack's Cache", browse = true })
assert(#treasures > 1 and treasures[1].sourceLabel == "Knot Thimblejack's Cache", "container names are searchable")
local defenders = L.Search({ item = 10783, instance = 109, browse = true })
assert(#defenders == 1 and defenders[1].dropType == "shared" and defenders[1].sourceLabel == "Atal'ai Defenders")
local upper = L.Search({ item = 16247, instance = 1229, browse = true })
assert(#upper == 1 and upper[1].dropType == "trash")
assert(#L.Search({ item = 16247, instance = 229, browse = true }) == 0)
assert(C.Boss(C.Instance(1229), "Jed Runewatcher") and not C.Boss(C.Instance(229), "Jed Runewatcher"))
assert(C.QuestByID(5160).instance.id == 1229, "the Matron Protectorate opens in Upper Blackrock Spire")
local vyletongue = C.QuestByID(7041).quest
local hordeVyletongue = C.QuestByID(7029).quest
assert(vyletongue.side == "Alliance" and vyletongue.start == "Talendria" and #vyletongue.rewards == 3)
assert(hordeVyletongue.side == "Horde" and hordeVyletongue.start == "Vark Battlescar" and #hordeVyletongue.rewards == 3)
assert(REF.questPlanning[7041].endPoint[1] == 1443 and not REF.questPlanning[7041].startItem)
assert(REF.questPlanning[7029].endPoint[2] == 0.232 and not REF.questPlanning[7029].startItem)
assert(#C.QuestByID(7067).quest.rewards == 1, "quest objective materials never appear as rewards")
local attunement = C.QuestByID(7761)
assert(attunement and attunement.instance.id == 469 and not C.IsAvailable(attunement.instance),
    "Blackwing Lair attunement belongs to the archived raid")
local foundTrash = false
for _, row in ipairs(L.Search({ instance = hall.id, browse = true })) do
    foundTrash = foundTrash or row.dropType == "trash"
end
assert(foundTrash, "forever trash sources distinct from boss drops")
assert(#L.Search({ faction = 2819, kind = "reputation", browse = true }) >= 5)
local q = C.QuestByID(96393)
assert(q.instance == hall and q.quest.requires[1] == 96391 and q.quest.startPoint[1] == 1426)
assert(#q.quest.rewards > 0)
assert(C.QuestByID(5723).quest.endPoint[1] == 1456)
assert(UI.BannerPath(C.Instance(389)):find("ragefire%-chasm"))
assert(UI.BannerPath(C.Instance(349)):find("maraudon"))
for _, inst in ipairs({ C.Instance(90), C.Instance(70), C.Instance(349), C.Instance(2959) }) do
    -- shipped as the game's compressed format (BLP2: width and height as 32-bit numbers from byte 13)
    local path = UI.BannerPath(inst):gsub("\\", "/"):gsub("^Interface/AddOns/!!!TwichUI/", ROOT) .. ".blp"
    local asset = assert(io.open(path, "rb"), inst.name .. " dedicated banner exists")
    local header = asset:read(20); asset:close()
    assert(header:sub(1, 4) == "BLP2" and header:byte(14) == 4 and header:byte(18) == 2,
        inst.name .. " has a 1024 × 512 runtime landscape")
end
local texture = { SetTexCoord = function() end, SetTexture = function() end }
c.SetPortraitTexture = function(t, unit, square) assert(t == texture and unit == "player" and square) end
UI.CharacterPortrait(texture, { raceKey = "Tauren", class = "DRUID", sex = 2 })
assert(texture.portraitSource == "player")
assert(UI.EncounterPortrait(texture, C.Boss(hall, "Infurnus"), hall) == "placeholder", "clients without the API use neutral art")
local hallDisplays = { ["Faldrim Anvilmar"] = 142826, Infurnus = 1070, Plunder = 142840, ["Durgen Dirgehammer"] = 142837 }
for _, boss in ipairs(hall.bosses) do
    c.SetPortraitTextureFromCreatureDisplayID = function(t, display)
        assert(t == texture and display == hallDisplays[boss.name], "the observed display matches this Hall encounter")
    end
    assert(UI.EncounterPortrait(texture, boss, hall) == "client")
end
assert(UI.EncounterPortrait(texture, { name = "Infurnus", npc = 999 }, hall) == "placeholder", "mismatched NPC can't inherit a portrait")
local uldaman = C.Instance(70)
local dwarves = C.Boss(uldaman, "The Lost Dwarves")
local direMaul = C.Instance(429)
c.SetPortraitTextureFromCreatureDisplayID = function(t, display) assert(t == texture and display == 5710) end
assert(UI.EncounterPortrait(texture, dwarves, uldaman) == "client" and texture.encounterMember == "Baelog",
    "a verified group portrait identifies the member it depicts")
c.SetPortraitTextureFromCreatureDisplayID = function(t, display) assert(t == texture and display == 7552) end
assert(UI.EncounterPortrait(texture, C.Boss(direMaul, "Pusillin"), direMaul) == "client" and not texture.encounterMember,
    "reusing the portrait clears a previous group member label")
c.SetPortraitTextureFromCreatureDisplayID = function() return false end
assert(UI.EncounterPortrait(texture, dwarves, uldaman) == "placeholder" and not texture.encounterMember,
    "a rejected group portrait leaves no incorrect member label")
local temple, stratholme, blackrock = C.Instance(109), C.Instance(329), C.Instance(230)
local wardens = C.Boss(temple, "Wardens of the Dream")
wardens.displayInfo = 7553
c.SetPortraitTextureFromCreatureDisplayID = function(t, got) assert(t == texture and got == 6375) end
assert(UI.EncounterPortrait(texture, wardens, temple) == "client" and texture.encounterMember == "Weaver",
    "an exact group record takes precedence over the first Journal creature")
wardens.displayInfo = nil
for _, example in ipairs({
    { temple, "Dreamscythe and Weaver", "Dreamscythe", 7553 },
    { temple, "Jammal'an and Ogom", "Jammal'an the Prophet", 6708 },
    { temple, "Morphaz and Hazzas", "Morphaz", 7975 },
    { stratholme, "Jarien and Sothos", "Sothos", 16003 },
    { blackrock, "Ring of Law", "Gorosh the Dervish", 8760 },
    { blackrock, "The Vault", "Watchman Doomgrip", 8655 },
}) do
    local instance, encounter, member, display = unpack(example)
    c.SetPortraitTextureFromCreatureDisplayID = function(t, got) assert(t == texture and got == display) end
    assert(UI.EncounterPortrait(texture, C.Boss(instance, encounter), instance) == "client" and texture.encounterMember == member,
        "the exact group record names its verified portrait member")
end
assert(C.Boss(blackrock, "Ring of Law").npc == 10096, "the alternate portrait preserves the tracking identity")
assert(UI.EncounterPortrait(texture, { name = "Ring of Law", npc = 9027 }, blackrock) == "placeholder",
    "the alternate portrait accepts only the catalogued tracking identity")
for _, example in ipairs({
    { 2970, "Deathless Guardians", 142245, "Deathless Marrow" },
    { 2981, "Time-Lost Battalion", 136165, "Vaelorian" },
    { 2981, "Council of Thorns", 136168, "Elder Sendariel" },
    { 2981, "The Wild King", 136172, "Valdrus Blackthorne" },
    { 3052, "Well of Sorrow", 144287 },
    { 3052, "Torment of the Sayaad", 2834, "Darlissa" },
    { 3052, "Del'lynar Songwood", 142070 },
    { 3052, "Sonya Darkhallow", 142071 },
}) do
    local id, encounter, display, member = unpack(example)
    local instance = C.Instance(id)
    c.SetPortraitTextureFromCreatureDisplayID = function(t, got) assert(t == texture and got == display) end
    assert(UI.EncounterPortrait(texture, C.Boss(instance, encounter), instance) == "client" and texture.encounterMember == member)
end
c.SetPortraitTextureFromCreatureDisplayID = function() return false end
assert(UI.EncounterPortrait(texture, C.Boss(hall, "Infurnus"), hall) == "placeholder", "rejected display has neutral art")
c.EJ_GetEncounterInfo = function(id) assert(id == 3494); return "Plunder" end
c.EJ_GetCreatureInfo = function(_, id) assert(id == 3494); return nil, nil, nil, 786 end
c.SetPortraitTextureFromCreatureDisplayID = function(t, display) assert(t == texture and display == 786) end
assert(UI.EncounterPortrait(texture, C.Boss(hall, "Plunder"), hall) == "client")
print("adventure catalog: OK")
