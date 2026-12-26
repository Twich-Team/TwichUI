-- TwichUI Developer Lab: action bar scenarios. The same file runs in the game and in CI.
local DL = TwichUI.DevLab

local function Set(at, set) return { at = at, kind = "bars", set = set } end
DL.Scenario{ id = "bars.pages", adapter = "actionbars", title = "Pages, forms and vehicles",
    summary = "The first bar follows a page key, a form, a held Shift and a vehicle, and comes back each time.",
    turns = { turnShift = "bar2", turnFriend = "bar9" },
    events = { Set(1, { ["bar:2"] = true }), Set(3, { ["bar:2"] = false, ["bonusbar:3"] = true }), Set(5, { ["mod:shift"] = true }),
        Set(7, { vehicleui = true }), Set(9, { vehicleui = false }), Set(11, { ["mod:shift"] = false }), Set(13, { ["bonusbar:3"] = false }),
        Set(15, { help = true, nodead = true }), Set(17, { nodead = false }) },
    checks = {
        { at = 0.5, label = "Page 1 to begin with", field = "slot", equals = 1 },
        { at = 2, label = "The player's page 2", field = "slot", equals = 13 },
        { at = 4, label = "A form has a page of its own", field = "slot", equals = 97 },
        { at = 6, label = "A held Shift comes before the form", field = "slot", equals = 61 },
        { at = 8, label = "A vehicle comes before everything", field = "page", equals = "special" },
        { at = 10, label = "Back to the held key", field = "slot", equals = 61 },
        { at = 12, label = "Back to the form", field = "slot", equals = 97 },
        { at = 14, label = "And to page 1", field = "slot", equals = 1 },
        { at = 16, label = "A friendly target turns the page", field = "slot", equals = 13 },
        { at = 18, label = "A dead one does not", field = "slot", equals = 1 },
    } }

local function Wants(at, owner) return { at = at, kind = "wants", owner = owner } end
local function Leaves(at, owner) return { at = at, kind = "leaves", owner = owner } end
DL.Scenario{ id = "bars.owners", adapter = "actionbars", title = "Three wishes for one glow",
    summary = "A proc, an Action Bar Glow and a Reminder want the same button. Letting go of one never drops another.",
    events = { Wants(1, "procs"), Wants(3, "barGlows"), Wants(5, "reminders"), Leaves(7, "barGlows"), Leaves(9, "reminders"), Leaves(11, "procs") },
    checks = {
        { at = 2, label = "The game's proc", field = "shows", equals = "procs" },
        { at = 4, label = "The player's own glow comes first", field = "shows", equals = "barGlows" },
        { at = 6, label = "A Reminder before both", field = "shows", equals = "reminders" },
        { at = 8, label = "Still there when another lets go", field = "shows", equals = "reminders" },
        { at = 10, label = "The proc was never lost", field = "shows", equals = "procs" },
        { at = 12, label = "Nothing left", field = "shows", equals = "nothing" },
    } }

local function Cooldown(at, info)
    if info then info.isEnabled = true end
    return { at = at, kind = "ready", info = info }
end
DL.Scenario{ id = "bars.cooldowns", adapter = "actionbars", title = "A real cooldown and the global one",
    summary = "Only a spell's own cooldown is announced when it ends, also when its times are hidden.",
    events = { Cooldown(1, { isActive = true, isOnGCD = true }), Cooldown(3, { isActive = false }), Cooldown(5, { isActive = true, isOnGCD = false }),
        Cooldown(7, { isActive = true, isOnGCD = true }), Cooldown(9, { isActive = false }),
        Cooldown(10, { isActive = true, isOnGCD = false }), Cooldown(11, { isActive = false }), Cooldown(12, nil) },
    checks = {
        { at = 4, label = "The global cooldown ends in silence", field = "announced", equals = 0 },
        { at = 6, label = "A real one runs", field = "cooling", equals = true },
        { at = 9, label = "A covering global cooldown cannot prove completion", field = "announced", equals = 0 },
        { at = 12, label = "One verified completion", field = "announced", equals = 1 },
    } }

local function Import(at, data) return { at = at, kind = "import", data = data } end
DL.Scenario{ id = "bars.import", adapter = "actionbars", title = "Broken setups",
    summary = "A received setup is taken whole or not at all.",
    events = { Import(1, "x"), Import(3, { bars = { bar77 = { size = 40 } } }), Import(5, { bars = { all = { frame = "gold" } } }),
        Import(7, { bars = { all = { font = "|Hx|h" } } }), Import(9, { bars = {} }), Import(11, { bars = { all = { frame = "gilt" }, bar2 = { size = 44 } } }) },
    checks = {
        { at = 2, label = "Not a setup", field = "import", equals = "refused: shape" },
        { at = 4, label = "An unknown bar", field = "import", equals = "refused: invalid" },
        { at = 6, label = "An unknown value", field = "import", equals = "refused: invalid" },
        { at = 8, label = "Markup in a name", field = "import", equals = "refused: invalid" },
        { at = 10, label = "An empty one", field = "import", equals = "refused: empty" },
        { at = 12, label = "A good one", field = "import", equals = "accepted" },
    } }
