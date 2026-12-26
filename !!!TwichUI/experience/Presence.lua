-- The Living Forge: how present something should be, from a policy and the context. Opacity only: it never shows,
-- hides or moves a frame, so it is safe in a fight, and a faint button still takes clicks.
--
--   P.Alpha(policy, live) -> alpha, why
--     policy = { mode = "never"|"mouse"|"combat"|"living", full, rest, quiet, primary }   alphas 0..1
--     live   = { combat, over, held, state (Context.State()), facts (Context.Facts()) }
--
-- "living" is a list of ordinary rules (the player conditions reminders use) read in order; the first that matches
-- gives the opacity. Custom per-component rules use the same shape through policy.rules.

local R = TwichUI
local X = R.Experience
local P = {}
X.Presence = P

local function Cond(state, negate) return { type = "player", state = state, negate = negate or false } end
-- level: "full", "quiet" (the sanctuary level) or "calm" (between)
P.LIVING = {
    { name = "In combat", match = "any", conditions = { Cond("combat") }, level = "full" },
    { name = "In a dungeon or raid", match = "any", conditions = { Cond("dungeon"), Cond("raid") }, level = "full" },
    { name = "Resting", match = "all", conditions = { Cond("resting") }, level = "quiet" },
    { name = "Exploring", match = "all", conditions = { Cond("resting", true) }, level = "calm" },
}
-- Utility bars stay at full strength in town and exploration. These are the same player
-- conditions as living bars, with a quieter target during a pull or instance.
P.UTILITY = {
    { name = "Combat or instance", match = "any", conditions = { Cond("combat"), Cond("dungeon"), Cond("raid") },
        level = "calm" },
}

local results = {}
function P.Matches(rule, facts)
    local C, E = R.ReminderConditions, R.ReminderEval
    if not (C and E) then return false end   -- no rules loaded: a living bar simply stays whole
    wipe(results)
    for i, cond in ipairs(rule.conditions) do
        local provider = C.Get(cond.type)
        results[i] = provider and provider.Evaluate(cond, facts) or C.UNKNOWN
    end
    return E.Combine(rule.match, results) == C.MATCH
end

local function Level(level, policy)
    local full = policy.full
    local quiet = math.min(full, policy.quiet or full)
    if type(level) == "number" then return math.min(full, level) end
    if level == "quiet" then return quiet end
    if level == "calm" then return policy.primary and full or (full + quiet) / 2 end
    return full
end

function P.Alpha(policy, live)
    local full = policy.full
    if policy.mode == "never" then return full, "always" end
    if live.held then return full, "held" end
    if live.over then return full, "pointer" end
    if policy.mode == "mouse" then return math.min(full, policy.rest), "resting" end
    if policy.mode == "combat" then
        if live.combat then return full, "combat" end
        return math.min(full, policy.rest), "resting"
    end
    local facts = live.facts or {}
    if policy.rules ~= P.UTILITY then
        if live.combat then return full, "combat" end
        if facts.target then return full, "target" end
    end
    if facts.vehicle then return full, "vehicle" end   -- its actions are the only way to play it
    if policy.rules == P.UTILITY and facts.place == "other" then
        return Level("calm", policy), P.UTILITY[1].name
    end
    for _, rule in ipairs(policy.rules or P.LIVING) do
        if P.Matches(rule, facts) then return Level(rule.level, policy), rule.name end
    end
    return full, "unknown"
end
