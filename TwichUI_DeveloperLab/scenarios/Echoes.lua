-- TwichUI Developer Lab: Echoes of Faith scenarios. The same file runs in the game and in CI.
local R = TwichUI
local DL = R.DevLab

local PARTY = {
    { unit = "player", name = "Seraphine", class = "PRIEST", role = "HEALER" },
    { unit = "party1", name = "Brannock", class = "WARRIOR", role = "TANK" },
    { unit = "party2", name = "Elyndra", class = "MAGE", role = "DAMAGER" },
    { unit = "party3", name = "Sorrel", class = "ROGUE", role = "DAMAGER" },
    { unit = "party4", name = "Wren", class = "HUNTER", role = "DAMAGER" },
}

local function Prayer(at, unit, charges, extra)
    local e = { at = at, kind = "aura", unit = unit, spell = "mending", name = "Prayer of Mending", charges = charges, duration = 30 }
    for k, v in pairs(extra or {}) do e[k] = v end
    return e
end
local function Drop(at, unit, silent) return { at = at, kind = "unaura", unit = unit, spell = "mending", silent = silent } end
local function Cast(at, unit) return { at = at, kind = "cast", spell = "mending", target = unit } end
local function CD(at, duration) return { at = at, kind = "cooldown", spell = "mending", duration = duration } end

DL.Scenario{ id = "echoes.lifecycle", adapter = "echoes", title = "Application, jumps and the last charge", units = PARTY,
    summary = "The prayer is cast on the tank, jumps through the group losing a charge each time, and is used up.",
    events = {
        { at = 1, kind = "combat", on = true },
        Cast(2, "party1"), CD(2, 10), Prayer(2.2, "party1", 5),
        Drop(6, "party1"), Prayer(6, "party2", 4),
        Drop(10, "party2"), Prayer(10, "party3", 3),
        CD(12, 0),
        Prayer(14, "party3", 2),
        Drop(18, "party3"), Prayer(18, "party4", 1),
        Drop(22, "party4"),
        { at = 25, kind = "combat", on = false },
    },
    checks = {
        { at = 2.1, label = "A cast shows at once, as an estimate", field = "confidence", equals = "estimated" },
        { at = 3.4, label = "The aura reading confirms it", field = "confidence", equals = "verified" },
        { at = 3.4, label = "Five charges on the tank", field = "charges", equals = 5 },
        { at = 3.4, label = "Recipient is the tank", field = "recipient.name", equals = "Brannock" },
        { at = 3.4, label = "Spell is on cooldown", field = "cooldown.ready", equals = false },
        { at = 7, label = "Jumped to the mage", field = "recipient.name", equals = "Elyndra" },
        { at = 7, label = "One charge spent", field = "charges", equals = 4 },
        { at = 13, label = "Cooldown finished", field = "cooldown.ready", equals = true },
        { at = 15, label = "A heal on the same player spends a charge", field = "charges", equals = 2 },
        { at = 19, label = "Last charge on the hunter", field = "charges", equals = 1 },
        { at = 24, label = "Prayer ended", field = "status", equals = "idle" },
        { at = 24, label = "Ended because every charge was used", field = "lastEnd.type", equals = "consumed" },
    } }

DL.Scenario{ id = "echoes.expiry", adapter = "echoes", title = "Running out unused", units = PARTY,
    summary = "Nobody takes damage: the prayer runs out with all five charges.",
    events = { Cast(1, "party1"), Prayer(1.2, "party1", 5) },
    checks = {
        { at = 15, label = "Still active half way", field = "status", equals = "active" },
        { at = 15, label = "About half the time left", field = "remaining", equals = 16.2 },
        { at = 33, label = "Ran out", field = "lastEnd.type", equals = "expired" },
        { at = 33, label = "Verified by a reading, not guessed", field = "lastEnd.confidence", equals = "verified" },
    } }

DL.Scenario{ id = "echoes.hidden", adapter = "echoes", title = "Unreadable auras and hidden names", units = PARTY,
    summary = "The game hides auras and names mid fight. The tracker must say it is estimating, then recover.",
    events = {
        { at = 1, kind = "combat", on = true },
        Cast(2, "party1"), CD(2, 10), Prayer(2.2, "party1", 5),
        { at = 5, kind = "restrict", auras = true, identity = true },
        -- the prayer jumps while hidden: the game sends updates that cannot be read
        Drop(6, "party1"), Prayer(6, "party2", 4),
        -- recast on someone whose name the game will not give
        CD(12, 0), Cast(13, "party3"), Drop(13, "party2"), Prayer(13.2, "party3", 5), CD(13.2, 10),
        { at = 20, kind = "restrict", auras = false, identity = false },
        { at = 22, kind = "combat", on = false },
    },
    checks = {
        { at = 4, label = "Verified before the restriction", field = "confidence", equals = "verified" },
        { at = 5.5, label = "Downgraded to estimated", field = "confidence", equals = "estimated" },
        { at = 5.5, label = "Marked as the last reading", field = "stale", equals = true },
        { at = 5.5, label = "Hidden identities are not mistaken for a departure", field = "status", equals = "active" },
        { at = 8, label = "A hidden jump is not invented", field = "recipient.name", equals = "Brannock" },
        { at = 16, label = "Recast while hidden is an estimate", field = "confidence", equals = "estimated" },
        { at = 16, label = "With the target name hidden, the tracker assumes you", field = "recipient.name", equals = "Seraphine" },
        { at = 16, label = "Charges are labelled as assumed", field = "assumed.charges", equals = true },
        { at = 21, label = "Recovers to verified", field = "confidence", equals = "verified" },
        { at = 21, label = "Finds the real recipient", field = "recipient.name", equals = "Sorrel" },
    } }

DL.Scenario{ id = "echoes.recovery", adapter = "echoes", title = "Reload, missed removal and a death", units = PARTY,
    summary = "A /reload mid prayer, a removal the game never reports, then a recipient who dies.",
    events = {
        Cast(1, "party1"), Prayer(1.2, "party1", 5),
        { at = 5, kind = "reload" },
        -- the aura goes away and no event says so
        Drop(9, "party1", true),
        { at = 12, kind = "unit", unit = "party4", health = 90 },
        Cast(16, "party2"), Prayer(16.2, "party2", 5),
        { at = 20, kind = "death", unit = "party2" },
    },
    checks = {
        { at = 6, label = "Found again after the reload", field = "status", equals = "active" },
        { at = 6, label = "Read from the aura", field = "source", equals = "aura" },
        { at = 10, label = "A missed removal goes unnoticed until something else happens", field = "status", equals = "active" },
        { at = 13, label = "The next group event corrects it", field = "status", equals = "idle" },
        { at = 18, label = "Cast again", field = "charges", equals = 5 },
        { at = 22, label = "Recipient died", field = "lastEnd.type", equals = "lost" },
    } }
