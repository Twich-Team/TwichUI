-- TwichUI Developer Lab: group, encounter, healer and action bar scenarios.
local DL = TwichUI.DevLab

local PARTY = {
    { unit = "player", name = "Seraphine", class = "MAGE", role = "DAMAGER" },
    { unit = "party1", name = "Brannock", class = "WARRIOR", role = "TANK" },
    { unit = "party2", name = "Elyndra", class = "PRIEST", role = "HEALER" },
    { unit = "party3", name = "Sorrel", class = "ROGUE", role = "DAMAGER" },
    { unit = "party4", name = "Wren", class = "HUNTER", role = "DAMAGER" },
}
local function Mana(at, value) return { at = at, kind = "power", unit = "party2", value = value, max = 100, type = "MANA" } end
local function Drink(at) return { at = at, kind = "aura", unit = "party2", spell = "drink", name = "Drink", duration = 18 } end
local function HP(at, unit, v) return { at = at, kind = "health", unit = unit, health = v } end

DL.Scenario{ id = "healer.oom", adapter = "healer", title = "Low mana and drinking", units = PARTY,
    summary = "The healer's mana drains through a pull, they call it in chat, then drink.",
    events = {
        Mana(0, 90), { at = 1, kind = "combat", on = true },
        Mana(4, 55), Mana(8, 27), Mana(12, 12),
        { at = 13, kind = "chat", unit = "party2", text = "oom!" },
        { at = 16, kind = "combat", on = false },
        Drink(18), Mana(20, 30), Mana(24, 33), Mana(28, 60), { at = 32, kind = "unaura", unit = "party2", spell = "drink" }, Mana(32, 96),
    },
    checks = {
        { at = 2, label = "Watching the healer", field = "healer", equals = "Elyndra" },
        { at = 2, label = "Mana is fine", field = "band", equals = "ok" },
        { at = 9, label = "Low below 30%", field = "band", equals = "low" },
        { at = 12.5, label = "Critical below 15%", field = "band", equals = "critical" },
        { at = 14, label = "Sees the chat message", field = "chat", equals = true },
        { at = 19, label = "Drinking confirmed by the aura", field = "drinking", equals = true },
        { at = 25, label = "Still low until it clears 35%", field = "band", equals = "low" },
        { at = 34, label = "Recovered", field = "band", equals = "ok" },
    } }

DL.Scenario{ id = "healer.restricted", adapter = "healer", title = "Restricted mana", units = PARTY,
    summary = "In an encounter the game keeps mana and auras from addons: nothing may be called low or not drinking.",
    events = {
        Mana(0, 80), { at = 1, kind = "combat", on = true }, { at = 3, kind = "restrict", power = true, auras = true },
        Mana(5, 8), Drink(6),
        { at = 10, kind = "restrict", power = false, auras = false },
    },
    checks = {
        { at = 6.5, label = "Restricted mana is never low", field = "band", equals = "unknown" },
        { at = 6.5, label = "Drinking cannot be seen", field = "view.drinkHidden", equals = true },
        { at = 6.5, label = "The panel still shows", field = "shown", equals = true },
        { at = 11, label = "Readable again: critical", field = "band", equals = "critical" },
        { at = 11, label = "Readable again: drinking", field = "drinking", equals = true },
    } }

local function Boss(at, name, phase, health) return { at = at, kind = "encounter", name = name, phase = phase, health = health } end
DL.Scenario{ id = "group.encounter", adapter = "world", title = "Boss phases, deaths, wipe", units = PARTY,
    summary = "A boss fight through two phases ending in a wipe, then a clean kill.",
    events = {
        { at = 0, kind = "progress", dungeon = "Sample dungeon", total = 3, killed = 0 },
        { at = 1, kind = "combat", on = true }, Boss(1, "Sample Boss", 1, 100),
        HP(3, "party1", 60), Boss(5, nil, 1, 71), HP(6, "party3", 30), { at = 8, kind = "death", unit = "party3" },
        Boss(10, nil, 2, 48), HP(11, "party1", 25), { at = 13, kind = "death", unit = "party1" },
        { at = 14, kind = "death", unit = "party2" }, { at = 15, kind = "death", unit = "player" }, { at = 16, kind = "death", unit = "party4" },
        { at = 17, kind = "combat", on = false }, { at = 17, kind = "encounter", name = false },
        { at = 20, kind = "revive", unit = "player" }, { at = 20, kind = "revive", unit = "party1" }, { at = 20, kind = "revive", unit = "party2" },
        { at = 20, kind = "revive", unit = "party3" }, { at = 20, kind = "revive", unit = "party4" },
        { at = 22, kind = "combat", on = true }, Boss(22, "Sample Boss", 1, 100), Boss(25, nil, 2, 50), Boss(28, nil, 2, 0),
        { at = 29, kind = "progress", killed = 1, boss = "Sample Boss" }, { at = 29, kind = "combat", on = false }, { at = 29, kind = "encounter", name = false },
    },
    checks = {
        { at = 9, label = "One death", field = "dead", equals = 1 },
        { at = 11, label = "Second phase", field = "phase", equals = 2 },
        { at = 18, label = "Wipe counted once", field = "wipes", equals = 1 },
        { at = 18, label = "Each fallen party member announced once, never yourself", field = "noticed", equals = "Sorrel, Brannock, Elyndra, Wren" },
        { at = 21, label = "Everyone back", field = "alive", equals = 5 },
        { at = 30, label = "Boss killed", field = "killed", equals = 1 },
    } }

local NAMES = { [168] = "Frost Armor", [1459] = "Arcane Intellect" }
DL.Scenario{ id = "glows.mage", adapter = "glows", title = "Missing buffs", names = NAMES, known = { 168, 1459 },
    units = { { unit = "player", name = "Seraphine", class = "MAGE" } },
    summary = "A mage's armor and intellect: glow when missing, stop when cast, and never glow on hidden auras.",
    events = {
        { at = 3, kind = "aura", unit = "player", spell = 168, name = "Frost Armor", duration = 1800 },
        { at = 6, kind = "aura", unit = "player", spell = 1459, name = "Arcane Intellect", duration = 1800 },
        { at = 9, kind = "unaura", unit = "player", spell = 168 },
        { at = 12, kind = "restrict", auras = true },
        { at = 15, kind = "restrict", auras = false },
        { at = 18, kind = "context", resting = true },
    },
    checks = {
        { at = 1, label = "Both are missing", field = "count", equals = 2 },
        { at = 4, label = "Armor cast: one left", field = "count", equals = 1 },
        { at = 7, label = "Nothing glows", field = "count", equals = 0 },
        { at = 10, label = "Armor fell off", field = "count", equals = 1 },
        { at = 13, label = "Hidden auras never glow", field = "count", equals = 0 },
        { at = 16, label = "Readable again", field = "count", equals = 1 },
        { at = 19, label = "Quiet in town", field = "count", equals = 0 },
    } }

local function Dot(at, spell, name, duration, extra)
    local e = { at = at, kind = "aura", unit = "target", spell = spell, name = name, duration = duration, polarity = "harmful" }
    for k, v in pairs(extra or {}) do e[k] = v end
    return e
end
DL.Scenario{ id = "auraweave.rotation", adapter = "auraweave", title = "Target and player bars", units = {
        { unit = "player", name = "Seraphine", class = "PRIEST" }, { unit = "target", name = "Young Wolf" } },
    summary = "Damage over time on the target and buffs on you, with another player's debuff and a long buff left out.",
    events = {
        Dot(1, 589, "Shadow Word: Pain", 18), Dot(3, 34914, "Vampiric Touch", 15),
        Dot(4, 2944, "Devouring Plague", 24), Dot(4, 9999, "Someone else's debuff", 30, { mine = false }),
        { at = 5, kind = "aura", unit = "player", spell = 17, name = "Power Word: Shield", duration = 30, polarity = "helpful" },
        { at = 5, kind = "aura", unit = "player", spell = 1243, name = "Power Word: Fortitude", duration = 1800, polarity = "helpful" },
        Dot(19, 589, "Shadow Word: Pain", 18),
    },
    checks = {
        { at = 2, label = "One bar on the target", field = "count", equals = 1 },
        { at = 6, label = "Three of yours plus the shield", field = "count", equals = 4 },
        { at = 6, label = "The soonest to end is first", field = "harmful.1.name", equals = "Vampiric Touch" },
        { at = 6, label = "Fortitude is ignored by default", test = function(s) return #s.helpful == 1 end },
        { at = 20, label = "Refreshed Pain is last again", test = function(s) return s.harmful[#s.harmful].name == "Shadow Word: Pain" end },
    } }

local WAR = { [7384] = "Overpower", [5308] = "Execute", [2687] = "Bloodrage" }
DL.Scenario{ id = "glows.warrior", adapter = "glows", title = "Procs and ready cooldowns", names = WAR, known = { 7384, 5308, 2687 },
    units = { { unit = "player", name = "Brannock", class = "WARRIOR" } },
    summary = "A warrior's Overpower and Execute windows and Bloodrage coming off cooldown, including one the game hides.",
    events = {
        { at = 0.5, kind = "cooldown", spell = 2687, duration = 60 },
        { at = 2, kind = "combat", on = true },
        { at = 4, kind = "glow", spell = 7384, on = true },
        { at = 7, kind = "glow", spell = 7384, on = false },
        { at = 9, kind = "cooldown", spell = 2687, duration = 0 },
        { at = 12, kind = "glow", spell = 5308, on = true },
        { at = 15, kind = "restrict", cooldowns = true },
        { at = 18, kind = "restrict", cooldowns = false },
        { at = 20, kind = "combat", on = false },
    },
    checks = {
        { at = 3, label = "Nothing is ready yet", field = "count", equals = 0 },
        { at = 5, label = "Overpower window glows", field = "count", equals = 1 },
        { at = 8, label = "The window closed", field = "count", equals = 0 },
        { at = 10, label = "Bloodrage is ready", field = "ids", equals = "readyCooldown:bloodrage" },
        { at = 13, label = "Execute joins it", field = "count", equals = 2 },
        { at = 16, label = "A hidden cooldown is not called ready", field = "ids", equals = "proc:execute" },
        { at = 19, label = "Readable again", field = "count", equals = 2 },
    } }

-- more classes: the same decisions on what each of them watches
local function Buff(at, unit, spell, name) return { at = at, kind = "aura", unit = unit, spell = spell, name = name, duration = 1800 } end
local function Context(at, set) set.at, set.kind = at, "context"; return set end
local function Fight(at, on) return { at = at, kind = "combat", on = on } end
local function Has(at, label, id, want)
    return { at = at, label = label, test = function(s) return ((" " .. s.ids .. " "):find(" " .. id .. " ", 1, true) ~= nil) == want end }
end
local function Count(at, label, n) return { at = at, label = label, field = "count", equals = n } end
local function Me(name, class) return { { unit = "player", name = name, class = class } } end

DL.Scenario{ id = "glows.paladin", adapter = "glows", title = "Paladin: blessing, aura, seal", units = Me("Aldric", "PALADIN"),
    names = { [465] = "Devotion Aura", [19740] = "Blessing of Might", [21084] = "Seal of Righteousness" }, known = { 465, 19740, 21084 },
    summary = "A blessing and an aura to keep up out of combat, and a seal that only matters in a fight.",
    events = { Fight(3, true), Buff(6, "player", 21084, "Seal of Righteousness"), Buff(9, "player", 465, "Devotion Aura"),
        Buff(12, "player", 19740, "Blessing of Might"), { at = 15, kind = "unaura", unit = "player", spell = 21084 }, Fight(18, false) },
    checks = { Count(1, "Aura and blessing missing", 2), Has(4, "In combat the seal glows too", "missingSeal:righteousness", true),
        Has(7, "Seal cast", "missingSeal:righteousness", false), Count(13, "Nothing left", 0),
        Has(16, "The seal ran out", "missingSeal:righteousness", true), Count(19, "Out of combat it can wait", 0) } }

DL.Scenario{ id = "glows.shaman", adapter = "glows", title = "Shaman: weapon, shield, reagent", units = Me("Tovak", "SHAMAN"),
    names = { [8017] = "Rockbiter Weapon", [324] = "Lightning Shield", [546] = "Water Walking", [17058] = "Fish Oil" },
    known = { 8017, 324, 546 }, summary = "A bare weapon, a missing shield and the last Fish Oil.",
    events = { Context(0, { mainHand = false, bags = { [17058] = 1 } }), Context(4, { mainHand = true }),
        Buff(7, "player", 324, "Lightning Shield"), Context(10, { bags = { [17058] = 10 } }) },
    checks = { Has(1, "The weapon has no imbue", "weaponBuff:rockbiter", true), Has(1, "Shield missing", "missingBuff:lightningShield", true),
        Has(1, "Fish Oil is low", "lowReagent:fishOil", true), Has(5, "Imbued", "weaponBuff:rockbiter", false),
        Has(8, "Shield up", "missingBuff:lightningShield", false), Count(11, "Restocked: nothing glows", 0) } }

DL.Scenario{ id = "glows.hunter", adapter = "glows", title = "Hunter: aspect and tracking", units = Me("Wren", "HUNTER"),
    names = { [13165] = "Aspect of the Hawk", [13163] = "Aspect of the Monkey", [1494] = "Track Beasts" }, known = { 13165, 13163, 1494 },
    remembered = { aspect = "aspectOfTheHawk", tracking = "trackBeasts" },
    summary = "Any aspect satisfies the aspect reminder; tracking has its own.",
    events = { Context(0, { tracking = false }), Buff(4, "player", 13163, "Aspect of the Monkey"), Context(8, { tracking = true }),
        { at = 11, kind = "unaura", unit = "player", spell = 13163 } },
    checks = { Has(1, "The last aspect used glows", "missingBuff:aspectOfTheHawk", true), Has(1, "Tracking is off", "missingTracking:trackBeasts", true),
        Has(5, "Another aspect counts", "missingBuff:aspectOfTheHawk", false), Count(9, "Nothing glows", 0),
        Has(12, "Aspect gone again", "missingBuff:aspectOfTheHawk", true) } }

DL.Scenario{ id = "glows.rogue", adapter = "glows", title = "Rogue: poisons and powder", units = Me("Sorrel", "ROGUE"),
    names = { [6947] = "Instant Poison", [1856] = "Vanish", [5140] = "Flash Powder" }, known = { 1856, 6947 },
    summary = "Two bare weapons, then one, then both poisoned, with Flash Powder running low.",
    events = { Context(0, { mainHand = false, offHand = false, offHandWeapon = true, bags = { [6947] = 4, [5140] = 3 } }),
        Context(4, { mainHand = true }), Context(8, { offHand = true }), Context(11, { bags = { [5140] = 20 } }) },
    checks = { Has(1, "Poison to apply", "weaponBuff:instantPoison", true), Has(1, "Flash Powder is low", "lowReagent:flashPowder", true),
        Has(5, "Off hand still bare", "weaponBuff:instantPoison", true), Has(9, "Both poisoned", "weaponBuff:instantPoison", false),
        Count(12, "Restocked: nothing glows", 0) } }

DL.Scenario{ id = "glows.warlock", adapter = "glows", title = "Warlock: armor and shards", units = Me("Morrow", "WARLOCK"),
    names = { [687] = "Demon Skin", [706] = "Demon Armor", [697] = "Summon Voidwalker", [6265] = "Soul Shard" }, known = { 706, 697 },
    summary = "Demon Armor to keep up and too few Soul Shards to summon with.",
    events = { Context(0, { bags = { [6265] = 1 } }), Buff(4, "player", 706, "Demon Armor"), Context(8, { bags = { [6265] = 5 } }) },
    checks = { Has(1, "Armor missing", "missingBuff:demonArmor", true), Has(1, "Shards are low", "lowReagent:soulShard", true),
        Has(5, "Armor up", "missingBuff:demonArmor", false), Count(9, "Enough shards", 0) } }

local DRUIDS = { { unit = "player", name = "Fen", class = "DRUID" }, { unit = "party1", name = "Brannock", class = "WARRIOR" },
    { unit = "party2", name = "Elyndra", class = "PRIEST" } }
local MARK = { [1126] = "Mark of the Wild", [21849] = "Gift of the Wild", [17021] = "Wild Berries" }
local function Label(at, label, want)
    return { at = at, label = label, test = function(s) return s.due[1] ~= nil and s.due[1].label == want end }
end
DL.Scenario{ id = "glows.druid", adapter = "glows", title = "Druid: the group's Mark", units = DRUIDS, names = MARK, known = { 1126, 21849 },
    summary = "Group members without your Mark of the Wild: the group version when several lack it and you carry the reagent.",
    events = { Context(0, { bags = { [17021] = 20, [17026] = 20 } }), Buff(4, "player", 1126, "Mark of the Wild"), Buff(4, "party1", 1126, "Mark of the Wild"),
        Buff(8, "party2", 1126, "Mark of the Wild") },
    checks = { Label(1, "Several missing: Gift of the Wild", "Gift of the Wild"), Label(5, "One left: the single buff", "Mark of the Wild"),
        Count(9, "Everyone has it", 0) } }

local RAID = { { unit = "player", name = "Seraphine", class = "PRIEST" } }
do
    local classes = { "WARRIOR", "PRIEST", "MAGE", "ROGUE", "HUNTER", "DRUID", "WARLOCK", "PALADIN", "SHAMAN" }
    for i = 1, 39 do RAID[#RAID + 1] = { unit = "raid" .. i, name = "Raider " .. i, class = classes[(i - 1) % #classes + 1] } end
end
local raidEvents = { Context(0, { bags = { [17028] = 20, [17029] = 20 } }), Buff(4, "player", 21562, "Prayer of Fortitude") }
for i = 1, 39 do raidEvents[#raidEvents + 1] = Buff(8, "raid" .. i, 21562, "Prayer of Fortitude") end
raidEvents[#raidEvents + 1] = { at = 12, kind = "death", unit = "raid3" }
raidEvents[#raidEvents + 1] = { at = 12, kind = "unaura", unit = "raid3", spell = 21562 }
raidEvents[#raidEvents + 1] = Fight(16, true)
DL.Scenario{ id = "glows.raid", adapter = "glows", title = "Raid of forty: Fortitude", units = RAID,
    names = { [1243] = "Power Word: Fortitude", [21562] = "Prayer of Fortitude", [17029] = "Sacred Candle" }, known = { 1243, 21562 },
    summary = "Forty players without Fortitude, then buffed, then one loses it. In combat the raid is not scanned.",
    events = raidEvents,
    checks = { Label(1, "The raid lacks it: the group version", "Prayer of Fortitude"), Label(5, "You have it, the others do not", "Prayer of Fortitude"),
        Count(9, "Everyone has it", 0), Count(13, "One lost it: it glows again", 1), Count(17, "Not while fighting", 0) } }

-- a real fight, recorded in the game (client 1.60.1 build 71619): two pulls on a Priest with a Mana Potion, no names.
-- In combat the game hid cooldown times, so those events only say that one is running.
DL.Scenario{ id = "real.priest", adapter = "replay", title = "Real fight: Priest", category = "recordings", source = "replay",
    summary = "Two pulls and a Mana Potion, recorded in the game. Hidden cooldown times are estimated.", duration = 50,
    events = {
        { at = 0, kind = "unit", unit = "player", name = "You", class = "PRIEST" },
        { at = 0, kind = "aura", unit = "player", spell = "spell:15473", name = "Shadowform", charges = 0, duration = 0 },
        { at = 0, kind = "aura", unit = "player", spell = "spell:10952", name = "Inner Fire", charges = 7, duration = 600, remaining = 234.8 },
        { at = 0, kind = "aura", unit = "player", spell = "spell:17670", name = "Argent Dawn Commission", charges = 0, duration = 0 },
        { at = 5, kind = "cast", spell = "spell:10901", name = "Power Word: Shield", base = 4 },
        { at = 5, kind = "aura", unit = "player", spell = "spell:10901", name = "Power Word: Shield", charges = 0, duration = 30, remaining = 30 },
        { at = 5, kind = "cooldown", spell = "spell:10901", duration = 4, remaining = 3.8 },
        { at = 7.4, kind = "cast", spell = "spell:10894", name = "Shadow Word: Pain" },
        { at = 7.4, kind = "combat", on = true },
        { at = 7.4, kind = "restrict", auras = true, identity = false },
        { at = 7.4, kind = "cooldown", spell = "spell:10901", hidden = true, active = true },
        { at = 7.4, kind = "restrict", cooldowns = true },
        { at = 8.6, kind = "cast", spell = "spell:19280", name = "Devouring Plague", base = 24 },
        { at = 8.6, kind = "cooldown", spell = "spell:19280", hidden = true, active = true },
        { at = 9.9, kind = "cast", spell = "spell:15286", name = "Vampiric Embrace", base = 30 },
        { at = 9.9, kind = "cooldown", spell = "spell:15286", hidden = true, active = true },
        { at = 11.3, kind = "cast", spell = "spell:1309636", name = "Shadow Word: Death", base = 18 },
        { at = 11.3, kind = "cooldown", spell = "spell:1309636", hidden = true, active = true },
        { at = 14.6, kind = "cooldown", spell = "spell:10901", hidden = true, active = false },
        { at = 14.9, kind = "cast", spell = "spell:10947", name = "Mind Blast", base = 8, castTime = 1.304 },
        { at = 14.9, kind = "cooldown", spell = "spell:10947", hidden = true, active = true },
        { at = 16.1, kind = "channel", spell = "spell:18807", duration = 3 },
        { at = 16.1, kind = "cast", spell = "spell:18807", name = "Mind Flay" },
        { at = 19.6, kind = "restrict", auras = false, identity = false },
        { at = 19.6, kind = "aura", unit = "player", spell = "spell:10952", name = "Inner Fire", charges = 4, duration = 600, remaining = 215.2 },
        { at = 19.6, kind = "aura", unit = "player", spell = "spell:1326168", name = "Dark Inspiration", charges = 0, duration = 10, remaining = 9.5 },
        { at = 19.6, kind = "unaura", unit = "player", spell = "spell:10901" },
        { at = 19.6, kind = "combat", on = false },
        { at = 19.6, kind = "cooldown", spell = "spell:19280", duration = 24, remaining = 12.9 },
        { at = 19.6, kind = "cooldown", spell = "spell:15286", duration = 30, remaining = 20.2 },
        { at = 19.6, kind = "cooldown", spell = "spell:1309636", duration = 18, remaining = 9.6 },
        { at = 19.6, kind = "cooldown", spell = "spell:10947", duration = 6, remaining = 1.3 },
        { at = 19.6, kind = "restrict", cooldowns = false },
        { at = 29.1, kind = "unaura", unit = "player", spell = "spell:1326168" },
        { at = 29.8, kind = "cooldown", spell = "spell:1309636", duration = 0 },
        { at = 29.8, kind = "cooldown", spell = "spell:10947", duration = 0 },
        { at = 29.9, kind = "cast", spell = "spell:10894", name = "Shadow Word: Pain" },
        { at = 29.9, kind = "combat", on = true },
        { at = 29.9, kind = "restrict", auras = true, identity = false },
        { at = 29.9, kind = "cooldown", spell = "spell:19280", hidden = true, active = true },
        { at = 29.9, kind = "cooldown", spell = "spell:15286", hidden = true, active = true },
        { at = 29.9, kind = "restrict", cooldowns = true },
        { at = 32.5, kind = "cast", spell = "spell:10947", name = "Mind Blast", base = 8, castTime = 1.304 },
        { at = 32.5, kind = "cooldown", spell = "spell:19280", hidden = true, active = false },
        { at = 32.5, kind = "cooldown", spell = "spell:10947", hidden = true, active = true },
        { at = 34.5, kind = "cast", spell = "spell:2023", name = "Restore Mana", base = 60, item = 3827, itemName = "Mana Potion" },
        { at = 34.5, kind = "cooldown", spell = "spell:2023", hidden = true, active = true },
        { at = 35.7, kind = "channel", spell = "spell:18807", duration = 3 },
        { at = 35.7, kind = "cast", spell = "spell:18807", name = "Mind Flay" },
        { at = 38.7, kind = "cooldown", spell = "spell:10947", hidden = true, active = false },
        { at = 40.4, kind = "cast", spell = "spell:10947", name = "Mind Blast", base = 8, castTime = 1.304 },
        { at = 40.4, kind = "cooldown", spell = "spell:15286", hidden = true, active = false },
        { at = 40.4, kind = "cooldown", spell = "spell:10947", hidden = true, active = true },
        { at = 40.9, kind = "cast", spell = "spell:1309636", name = "Shadow Word: Death", base = 18 },
        { at = 40.9, kind = "cooldown", spell = "spell:1309636", hidden = true, active = true },
        { at = 42.2, kind = "channel", spell = "spell:18807", duration = 3 },
        { at = 42.2, kind = "cast", spell = "spell:18807", name = "Mind Flay" },
        { at = 44.2, kind = "restrict", auras = false, identity = false },
        { at = 44.2, kind = "aura", unit = "player", spell = "spell:1326168", name = "Dark Inspiration", charges = 0, duration = 10, remaining = 6.2 },
        { at = 44.2, kind = "unaura", unit = "player", spell = "spell:10952" },
        { at = 44.2, kind = "combat", on = false },
        { at = 44.2, kind = "cooldown", spell = "spell:1309636", duration = 18, remaining = 14.6 },
        { at = 44.2, kind = "cooldown", spell = "spell:10947", duration = 6, remaining = 2.2 },
        { at = 44.2, kind = "cooldown", spell = "spell:2023", duration = 120, remaining = 110.1 },
        { at = 44.2, kind = "restrict", cooldowns = false },
    },
    checks = {
        { at = 9, label = "The first pull starts", field = "combat", equals = true },
        { at = 21, label = "And ends", field = "combat", equals = false },
        { at = 31, label = "The second pull", field = "combat", equals = true },
        { at = 40, label = "Potion cooldown uses the real 120 s, not the 60 s base",
            test = function(s) return (s.left["spell:2023"] or 0) > 100 end },
        { at = 47, label = "Out of combat", field = "combat", equals = false },
        { at = 47, label = "Fourteen casts seen", field = "casts", equals = 14 },
        { at = 47, label = "One of them the potion", field = "items", equals = 1 },
    } }
