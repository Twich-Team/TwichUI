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
        { unit = "player", name = "Seraphine", class = "PRIEST" }, { unit = "target", name = "Training Dummy" } },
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
