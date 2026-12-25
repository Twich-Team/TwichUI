-- TwichUI Developer Lab: Support Center scenarios. The same file runs in the game and in CI.
local R = TwichUI
local DL = R.DevLab

local FILE = "!!!TwichUI/auction/Host.lua:42"
local function Error(at, extra)
    local e = { at = at, kind = "error", file = FILE }
    for k, v in pairs(extra or {}) do e[k] = v end
    return e
end
local function Is(at, label, field, value) return { at = at, label = label, field = field, equals = value } end
local function Scenario(id, title, summary, events, checks)
    DL.Scenario{ id = "support." .. id, adapter = "support", title = title, summary = summary, units = {}, events = events, checks = checks }
end

Scenario("simple", "One TwichUI error", "A single error is journaled and announced once.",
    { Error(1) },
    { Is(2, "One incident", "incidents", 1), Is(2, "One notice", "notices", 1) })

Scenario("repeat", "The same error over and over", "Repeats are counted, not listed or announced again.",
    { Error(1), Error(2, { times = 200 }) },
    { Is(3, "Still one incident", "incidents", 1), Is(3, "Every occurrence counted", "count", 201), Is(3, "One notice", "notices", 1) })

Scenario("same-feature", "Two errors in one feature", "Different errors stay separate.",
    { Error(1), Error(2, { file = "!!!TwichUI/auction/Host.lua:88", text = "bad argument" }) },
    { Is(3, "Two incidents", "incidents", 2), Is(3, "Two notices", "notices", 2) })

Scenario("external", "Another addon's error", "An error that is not ours is not recorded, and one only passing through is not announced.",
    { Error(1, { file = "OtherAddon/core.lua:1" }), Error(3, { file = "OtherAddon/core.lua:2", stack = "!!!TwichUI/Core.lua" }) },
    { Is(2, "Ignored", "incidents", 0), Is(4, "Kept as unclear", "unclear", true), Is(4, "No notice", "notices", 0) })

Scenario("others-on", "Catching other addons, once asked", "With the option on, another addon's error is recorded under its own name.",
    { { at = 1, kind = "others" }, Error(2, { file = "OtherAddon/core.lua:1" }) },
    { Is(3, "Recorded", "incidents", 1), Is(3, "Marked as another addon's", "other", true),
        Is(3, "Named for that addon", "feature", "OtherAddon"), Is(3, "One notice", "notices", 1) })

Scenario("restricted", "Hidden error data", "A message the game hides is recorded as unavailable, without touching it.",
    { Error(1, { secret = true }) },
    { Is(2, "One incident", "incidents", 1), Is(2, "Marked restricted", "restricted", true) })

Scenario("ignore", "Dismiss and ignore this session", "After Ignore this session the count goes on and no notice returns.",
    { Error(1), { at = 2, kind = "dismiss" }, { at = 3, kind = "ignore" }, Error(4, { times = 3 }) },
    { Is(5, "Counting goes on", "count", 4), Is(5, "No second notice", "notices", 1) })

Scenario("combat", "An error during a fight", "The notice waits for combat to end.",
    { { at = 1, kind = "combat", on = true }, Error(2), { at = 5, kind = "combat", on = false } },
    { Is(3, "Held back in combat", "notices", 0), Is(3, "Waiting", "waiting", 1), Is(6, "Shown afterwards", "notices", 1) })

Scenario("delivered", "A report arrives", "Delivered only once the other side confirms; a resend is not a second report.",
    { Error(1), { at = 2, kind = "send" }, { at = 4, kind = "deliver" }, { at = 6, kind = "send" }, { at = 7, kind = "deliver" } },
    { Is(3, "Waiting for confirmation", "delivery", "waiting"), Is(5, "Delivered", "delivery", "delivered"),
      Is(8, "Stored once", "inbox", 1) })

Scenario("interrupted", "Interrupted, then retried", "A lost confirmation is a failure; the retry is stored once and confirmed.",
    { Error(1), { at = 2, kind = "send" }, { at = 3, kind = "deliver", lost = true }, { at = 4, kind = "timeout" },
      { at = 6, kind = "send" }, { at = 7, kind = "deliver" } },
    { Is(5, "Not delivered", "delivery", "failed"), Is(8, "Delivered on retry", "delivery", "delivered"), Is(8, "Stored once", "inbox", 1) })

Scenario("refused", "The game refuses the send", "The report stays in the journal and can be tried again.",
    { Error(1), { at = 2, kind = "send", offline = true } },
    { Is(3, "Not delivered", "delivery", "failed"), Is(3, "Still kept", "incidents", 1) })

Scenario("invalid", "Bad incoming reports", "Malformed or unsupported reports are refused and nothing is stored.",
    { Error(1), { at = 2, kind = "incoming", bad = "shape" }, { at = 3, kind = "incoming", bad = "schema" },
      { at = 4, kind = "incoming", bad = "id" }, { at = 5, kind = "incoming", bad = "text" } },
    { Is(6, "Nothing stored", "inbox", 0) })

Scenario("clear", "Clear history", "Clearing empties the journal.",
    { Error(1), Error(2, { file = "!!!TwichUI/map/View.lua:5" }), { at = 3, kind = "clear" } },
    { Is(2.5, "Two kept", "incidents", 2), Is(4, "Empty", "incidents", 0) })
