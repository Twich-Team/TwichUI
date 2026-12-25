-- TwichUI: saved data, schema and recovery
-- The one place that knows what TwichUI keeps between sessions and how an older or damaged copy is
-- made safe to use. docs/persistence.md describes every saved variable, who owns it and the upgrade paths.
--
-- Versions (separate from the addon's release version, and from each other):
--   TwichUIDB.schema           settings, profiles and sharing records, SCHEMA below. Missing = 0 = every release
--                              before schemas existed. Ordered, repeatable steps in STEPS bring it up to date.
--   TwichUIChronicleDB.version the Journey Chronicle, owned by chronicle/Data.lua (CHRONICLE_VERSION).
--   The other roots (restore points, undo backups, your shareable setup) carry no number: they hold
--   other addons' tables as they were saved and are checked for shape on load by the module that owns them.
--
-- Rules every part of this follows:
--   * Missing values are filled in; existing ones, including false, 0 and empty tables, are kept.
--   * Unknown fields are kept. One bad value never resets its neighbours or a whole table.
--   * Features validate their own values (ranges, textures) when they read them and never erase a value
--     they cannot use, so a texture whose media pack is absent today is still chosen when it returns.
--   * Saved data from a NEWER schema is never changed or downgraded: it is set aside for the session and
--     handed back unchanged at logout (see Hold), and the session runs on fresh defaults.
--   * A failed upgrade leaves the saved data exactly as it was and is tried again next load.
--   * Nothing here plays a sound, shows a card, registers a game event for a feature or touches the game.
--
-- First run: this very load found no saved settings at all and no other TwichUI saved variable (Chronicle, backups,
-- received setups) holding anything: the reliable signs of a new installation. Only then is the onboarding record
-- (TwichUIDB.onboarding, owned by Onboarding.lua: the layout setup offered as TwichUI's first-install experience) made
-- "new". An installation from before the record existed gets one from what it already has (NormalizeOnboarding), never
-- "new" unless it was itself a new installation still owed its welcome; so an upgrade can never start onboarding.
-- TwichUIDB.welcome.state, the older marker, is still "pending" or "seen" by the same rule; the welcome dialog no longer
-- opens by itself, and the marker is read only as evidence of an existing user.

local R = TwichUI
local P = {}
R.Persist = P

P.SCHEMA = 2
P.CHRONICLE_VERSION = 1

-- Profiles (Profiles.lua runs them; their shape is checked here with the rest). The name a profile made from
-- the settings of an earlier release, or a new installation's, is given.
P.DEFAULT_PROFILE = "Default"
P.PROFILE_NAME_MAX = 32   -- characters

-- Must match Share.lua's SH.TRANSPORTS (a test checks that they do).
local VALID_TRANSPORT = { DIRECT = true, PARTY = true, GUILD = true }

---------------------------------------------------------------------------
-- What happened this load: counts under stable reason codes, never contents.
-- A loss code means something the player stored was reset or set aside; only those earn the one notice.
---------------------------------------------------------------------------
P.CODES = {
    ["profile-entry-preserved"] = false, -- unreadable profile/index entries are retained for recovery
    ["defaults-added"] = false,          -- a setting that was missing got its default
    ["schema-invalid"] = false,          -- the stored schema number was unreadable; treated as unversioned
    ["legacy-key-removed"] = false,      -- a key an earlier build wrote and nothing reads any more
    ["held-recovered"] = false,          -- a set-aside copy was found in the saved file and put back
    ["list-entry-dropped"] = false,      -- an entry of a list that is rebuilt (the last search) or re-asked (trusted senders)
    ["pack-field-reset"] = false,        -- a label or number on a received setup that was not readable
    ["apply-entry-rejected"] = false,    -- a table a setup or backup named was refused when applying
    ["chronicle-entry-set-aside"] = false, -- a Chronicle entry this version does not know, kept unchanged
    ["chronicle-entry-repaired"] = false,  -- a Chronicle entry kept after fixing its id, title or date
    ["chronicle-trimmed"] = false,       -- automatic Chronicle entries removed to keep within the limit
    ["restore-point-repaired"] = false,  -- a backup kept after fixing its id, name or date
    ["profile-renamed"] = false,         -- a stored profile with the name of the one in use, kept under a free name
    ["profile-state-repaired"] = false,  -- which profile is in use, or the one for new characters, had to be named again
    ["profile-selection-missing"] = false, -- this character's profile was not there; it uses the one for new characters
    ["profile-dropped"] = true,          -- a stored profile that was not a table
    ["root-not-table"] = true,           -- a whole saved variable was not a table
    ["container-not-table"] = true,      -- a settings group was not a table
    ["module-not-boolean"] = true,       -- an on/off setting held something else; back to its default
    ["received-pack-dropped"] = true,    -- a received setup that could not be read (the sender can send it again)
    ["setup-table-dropped"] = true,      -- one addon's settings inside a setup or backup that could not be used
    ["pending-dropped"] = true,          -- a queued apply or undo that could not be read
    ["share-pack-dropped"] = true,       -- your own shareable setup could not be read (save it again)
    ["backup-dropped"] = true,           -- an undo backup that could not be read
    ["restore-point-dropped"] = true,
    ["chronicle-record-dropped"] = true, -- a character's Chronicle record that was not a table
    ["chronicle-entry-dropped"] = true,  -- a Chronicle entry with nothing readable in it
    ["ledger-record-dropped"] = true,    -- a character's gold ledger record that was not a table
    ["ledger-entry-dropped"] = true,     -- a gold ledger entry or day total with nothing readable in it
    ["ledger-repaired"] = false,         -- the gold ledger's version number was unreadable; read as the current layout
    ["migration-failed"] = true,
    ["future-schema"] = true,
    ["onboarding-repaired"] = false,     -- the onboarding record was unreadable; kept as an existing installation's
}

local report = {
    main = { current = P.SCHEMA },
    chronicle = { current = P.CHRONICLE_VERSION },
    repairs = {},
}
local notified = false

function P.Repair(code, n)
    report.repairs[code] = (report.repairs[code] or 0) + (n or 1)
end

-- { stored, current, outcome } for each versioned root, and { [code] = count }. A copy.
function P.Report()
    local out = { main = {}, chronicle = {}, repairs = {} }
    for k, v in pairs(report.main) do out.main[k] = v end
    for k, v in pairs(report.chronicle) do out.chronicle[k] = v end
    for k, v in pairs(report.repairs) do out.repairs[k] = v end
    out.lost = P.Lost()
    return out
end

function P.Lost()
    local n = 0
    for code, count in pairs(report.repairs) do
        if P.CODES[code] then n = n + count end
    end
    return n
end

function P.SetChronicle(stored, outcome)
    report.chronicle.stored, report.chronicle.outcome = stored, outcome
end

---------------------------------------------------------------------------
-- Small shared helpers
---------------------------------------------------------------------------
-- A copy that shares nothing with the original. Only plain saved data survives.
local function DeepCopy(src, seen)
    if type(src) ~= "table" then return src end
    seen = seen or {}
    if seen[src] then return seen[src] end
    local dst = {}
    seen[src] = dst
    for k, v in next, src do
        local kt, vt = type(k), type(v)
        if (kt == "string" or kt == "number" or kt == "boolean") and (vt == "string" or vt == "number" or vt == "boolean" or vt == "table") then
            dst[k] = (vt == "table") and DeepCopy(v, seen) or v
        end
    end
    return dst
end
P.DeepCopy = DeepCopy

-- The values at positive whole-number keys, in key order, whatever holes there are. ipairs stops at the
-- first hole and would leave everything after it behind.
function P.Sequence(t)
    local keys = {}
    for k in pairs(t) do
        if type(k) == "number" and k >= 1 and k % 1 == 0 then keys[#keys + 1] = k end
    end
    table.sort(keys)
    local out = {}
    for i = 1, #keys do out[i] = t[keys[i]] end
    return out
end

function P.IsCount(n) return type(n) == "number" and n == n and n >= 0 and n % 1 == 0 and n < 2 ^ 53 end

---------------------------------------------------------------------------
-- Setting a newer copy aside (and getting it back)
-- The client saves each saved variable's global as it is at logout. To leave a newer copy alone, it is
-- swapped out for a stand-in, and put back on PLAYER_LOGOUT (a documented synchronous event, which
-- fires for a reload too). The stand-in also holds the original (heldStored), so that if the client
-- were ever to save without that event having run, the next load finds the original and puts it back.
---------------------------------------------------------------------------
local held = {}

function P.Hold(name, stored, standIn)
    standIn.heldStored = stored
    held[name] = stored
    _G[name] = standIn
end

function P.IsHeld(name) return held[name] ~= nil end

local function Release()
    for name, stored in pairs(held) do
        _G[name] = stored
        held[name] = nil
    end
end
P.Release = Release   -- tests; the game calls it at PLAYER_LOGOUT
-- Core invokes Release after all TwichUI logout listeners, so a later listener
-- cannot write runtime defaults through the preserved original.

-- If the saved file holds a stand-in from a session that ended without the swap back, return the original.
function P.Recover(name)
    local cur = _G[name]
    if type(cur) == "table" and type(cur.heldStored) == "table" and held[name] == nil then
        _G[name] = cur.heldStored
        P.Repair("held-recovered")
    end
end

-- A saved variable that must be a table: made one when it is missing or damaged.
function P.EnsureRoot(name)
    P.Recover(name)
    local cur = _G[name]
    if type(cur) ~= "table" then
        if cur ~= nil then P.Repair("root-not-table") end
        _G[name] = {}
    end
    return _G[name]
end

---------------------------------------------------------------------------
-- Upgrading TwichUIDB
-- STEPS[n] brings schema n-1 up to n. A step works on `work`, a copy that shares the live tables until
-- ctx.own(key) makes a private copy of one of them; it must change nothing it did not take with own().
-- Steps are repeatable: running one on data it already upgraded changes nothing.
---------------------------------------------------------------------------
local CONTAINERS = { "modules", "ui", "setup", "gear", "storedData", "whisperProbe", "pins",
    "profiles", "profileKeys", "profileState", "layouts", "magicInventory", "workshop", "unlockLibrary" }
local PROFILE_ROOTS = { "profiles", "profileKeys", "profileState" }

local function DeriveTransport(modules)
    local m = type(modules) == "table" and modules or {}
    return (m.shareGroup == true and "PARTY") or (m.shareGuild == true and "GUILD") or "DIRECT"
end

P.STEPS = {
    -- 0 -> 1: the unversioned layout of every release so far. Gathers the clean-ups that used to run on
    -- every load, now once.
    [1] = function(work, ctx)
        -- Sending used to be three switches (shareWhisper, shareGroup, shareGuild). A saved "on" for group or
        -- guild was a choice and is kept; everything else, including having left the defaults, is Direct.
        -- The old keys stay as they were.
        if not VALID_TRANSPORT[work.shareTransport] then work.shareTransport = DeriveTransport(work.modules) end
        -- The unfinished combo points display was removed before release; only its saved keys go.
        local modules, ui = ctx.own("modules"), ctx.own("ui")
        if modules then
            for _, k in ipairs({ "comboPoints", "comboPointsHideGame" }) do
                if modules[k] ~= nil then modules[k] = nil; ctx.repair("legacy-key-removed") end
            end
        end
        if ui then
            for _, k in ipairs({ "comboPoints", "comboPointsPosition" }) do
                if ui[k] ~= nil then ui[k] = nil; ctx.repair("legacy-key-removed") end
            end
        end
        -- Left by earlier builds of the addon-data scan and its temporary check.
        local stored = ctx.own("storedData")
        if stored and stored.scanMode ~= nil then stored.scanMode = nil; ctx.repair("legacy-key-removed") end
        if work.svTest ~= nil then work.svTest = nil; ctx.repair("legacy-key-removed") end
    end,
    -- 1 -> 2: profiles (Profiles.lua). The settings every character has shared until now become the profile
    -- "Default" where they already are (modules, ui, gear): nothing is moved, copied or removed. No character
    -- has a choice yet, so each one uses the profile for new characters, "Default", as before. A profile root
    -- that is already a table (this step ran before) is left as it is.
    [2] = function(work)
        -- A schema 1 save always has a sending method (every load wrote one); one that was lost since is
        -- derived again as step 1 does, so the upgraded copy is usable.
        if not VALID_TRANSPORT[work.shareTransport] then work.shareTransport = DeriveTransport(work.modules) end
        if type(work.profileState) ~= "table" then
            work.profileState = { live = P.DEFAULT_PROFILE, newCharacters = P.DEFAULT_PROFILE }
        end
        if type(work.profiles) ~= "table" then work.profiles = {} end
        if type(work.profileKeys) ~= "table" then work.profileKeys = {} end
    end,
}

-- A migrated copy must be usable before it replaces anything.
local function Valid(work, target)
    if work.schema ~= target then return false, "schema" end
    for _, key in ipairs(CONTAINERS) do
        if work[key] ~= nil and type(work[key]) ~= "table" then return false, key end
    end
    if not VALID_TRANSPORT[work.shareTransport] then return false, "shareTransport" end
    if target >= 2 then
        for _, key in ipairs(PROFILE_ROOTS) do
            if type(work[key]) ~= "table" then return false, key end
        end
    end
    return true
end

-- Runs steps from+1 .. target on a working copy. Returns true, work, repairs  |  false, step, reason.
-- The live table is not touched.
function P.Migrate(db, steps, from, target)
    -- Upgrades are infrequent: isolate the entire source so even a step which
    -- forgets ctx.own cannot partially change the player's only saved copy.
    local work, repairs = DeepCopy(db), {}
    local ctx = {}
    function ctx.own(key)
        local cur = work[key]
        if type(cur) ~= "table" then return nil end
        return cur
    end
    function ctx.repair(code, n) repairs[code] = (repairs[code] or 0) + (n or 1) end
    for n = from + 1, target do
        if type(steps[n]) ~= "function" then return false, n, "no-such-step" end
        local ok, err = pcall(steps[n], work, ctx)
        if not ok then return false, n, tostring(err) end
    end
    work.schema = target
    local okValid, why = Valid(work, target)
    if not okValid then return false, target, "invalid-result:" .. tostring(why) end
    return true, work, repairs
end

-- Puts a validated working copy into the live table. Plain assignments only, after everything has passed.
local function SameData(a,b,seen)
    if type(a)~=type(b) then return false end
    if type(a)~="table" then return a==b end
    seen=seen or {};if seen[a]==b then return true end;seen[a]=b
    for k,v in pairs(a) do if not SameData(v,b[k],seen) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
function P.Commit(db, work)
    for k in pairs(db) do
        if work[k] == nil then db[k] = nil end
    end
    for k, v in pairs(work) do
        -- Keep untouched groups' original references, as the former copy-on-
        -- write migration did. Isolation is needed while steps run, not after
        -- a successful validation of an unchanged branch.
        if db[k] ~= v and not SameData(db[k],v) then db[k] = v end
    end
end

---------------------------------------------------------------------------
-- Making TwichUIDB usable: containers, on/off settings, defaults
---------------------------------------------------------------------------
-- The first-run marker. Only a new installation is ever "pending"; a missing or unreadable marker on
-- anything else is "seen" (not counted as a repair: nothing the player stored was lost).
local function NormalizeWelcome(db, fresh)
    local w = db.welcome
    if type(w) ~= "table" then
        db.welcome = { state = fresh and "pending" or "seen" }
    elseif w.state ~= "pending" and w.state ~= "seen" then
        w.state = "seen"
    end
end

-- The onboarding record (Onboarding.lua owns what each state means; docs/unlock-mode.md). Made once, here:
--   a new installation: "new" (the layout setup is offered once the game is ready);
--   an installation from before the record: "done" when a layout install is managed and nothing is left unfinished, "new"
--   when it was a new installation still owed the old welcome, else "existing" (never offered by itself). An old "welcome
--   seen" says only that TwichUI was used before, not that a layout was set up.
-- An unreadable record becomes "existing" (never a fresh offer); a record from a newer TwichUI is left exactly as it is.
local ONBOARDING_VERSION = 1
local ONBOARDING_STATES = { new = true, started = true, deferred = true, installing = true, done = true, skipped = true, existing = true }
P.ONBOARDING_VERSION = ONBOARDING_VERSION
P.ONBOARDING_STATES = ONBOARDING_STATES

local function Migrated(db)
    local layouts = type(db.layouts) == "table" and db.layouts or nil
    local install = layouts and layouts.install
    local managed = layouts and type(layouts.managed) == "table"
    if managed and (install == nil or (type(install) == "table" and install.state == "verified")) then return "done", "migrated-managed" end
    if install ~= nil or managed then return "existing", "migrated-layout" end
    if type(db.welcome) == "table" and db.welcome.state == "pending" then return "new", "migrated-new" end
    return "existing", "migrated"
end

local function NormalizeOnboarding(db, fresh)
    local o = db.onboarding
    if o == nil then
        local state, why = "new", "fresh"
        if not fresh then state, why = Migrated(db) end
        db.onboarding = { v = ONBOARDING_VERSION, state = state, offers = 0, why = why }
        return
    end
    if type(o) ~= "table" then
        db.onboarding = { v = ONBOARDING_VERSION, state = "existing", offers = 0, why = "repaired" }
        P.Repair("onboarding-repaired")
        return
    end
    if P.IsCount(o.v) and o.v > ONBOARDING_VERSION then return end   -- a newer TwichUI's: left as it is
    if o.v ~= ONBOARDING_VERSION then o.v = ONBOARDING_VERSION end
    if not ONBOARDING_STATES[o.state] then
        o.state, o.why = "existing", "repaired"
        P.Repair("onboarding-repaired")
    end
    if not P.IsCount(o.offers) then o.offers = 0 end
    if o.held ~= nil and o.held ~= true then o.held = nil end
    if o.why ~= nil and not (type(o.why) == "string" and #o.why <= 32 and o.why:match("^[%w%-]+$")) then o.why = nil end
end

-- Groups the features write into without checking first.
local UI_GROUPS = { "qol", "foodDrink", "brokerMenu", "refreshments", "refreshmentsStyle",
    "restedxpSkin", "restedxpSkinText", "restedxpSkinState", "restedxpTimerLook", "restedxpTimerText", "chronicleLook", "chronicleAppearance", "guideWaypoint", "guideAuto", "guideTracker", "mageSell", "restock", "restockPromptStyle", "magicInventory", "chatClean", "classBars", "classBarsLook", "classBarsOverrides", "classBarsPosition", "ammoCustom", "hazard", "hazardCustom", "hazardBuiltin", "cozyBag", "cozyBagButton", "cozyBagOffer", "reminders", "healerWatch", "healerWatchBarLook", "buffBack", "echoes", "buffBackLook", "lootRolls",
    "markers", "markerOrder", "markerBar", "markerBarStyle", "markerBarPosition",
    "campingBar", "campingBarPosition", "campingRestPosition",
    "partyPins", "pinsLook", "pinsAppearance", "pinsMapText", "pinsBroker", "pinsBrokerMenu", "pinsEditorLook",
    "navigation", "navigationLook", "navTravel", "mapExplore", "npcMap",
    "notifyLook", "notifyLookArrival", "notifyLookTraining", "notifyLookFriend", "notifyLookWelcome",
    "settingsWindow" }

-- Keys the settings window used to keep and nothing reads any more. "Show advanced options" hid some settings
-- behind a switch; every setting is shown now, so a stored value (true or false) has no effect. Removed
-- wherever it is found, once it is, which is repeatable and needs no schema step. "easyFishingClient" was the
-- record Easy Fishing (since removed) kept of the game settings it had changed. The Hunter ammunition warning was
-- replaced by ammunition reminders (reminders/Ammunition.lua): its look, place and options go; the ammunition the
-- player registered (ammoCustom) is kept, and so is every reminder.
local OBSOLETE_UI = { "showAdvanced", "easyFishingClient", "ammo", "ammoLook", "ammoPosition" }
local OBSOLETE_MODULES = { "ammoWarning" }

local function RemoveObsoleteModules(modules)
    for _, k in ipairs(OBSOLETE_MODULES) do
        if modules[k] ~= nil then
            modules[k] = nil
            P.Repair("legacy-key-removed")
        end
    end
end

local function RemoveObsoleteUi(ui)
    for _, k in ipairs(OBSOLETE_UI) do
        if ui[k] ~= nil then
            ui[k] = nil
            P.Repair("legacy-key-removed")
        end
    end
end

local function NormalizeUiGroups(ui)
    for _, k in ipairs(UI_GROUPS) do
        if ui[k] ~= nil and type(ui[k]) ~= "table" then
            ui[k] = nil
            P.Repair("container-not-table")
        end
    end
end

---------------------------------------------------------------------------
-- Profiles: names, and the shape of what is stored (Profiles.lua does everything else)
---------------------------------------------------------------------------
local function Characters(s)
    local n = 0
    for _ in s:gmatch("[^\128-\191]") do n = n + 1 end
    return n
end

-- The first n characters of s (whole characters, never part of one).
local function FirstCharacters(s, n)
    local out, count = {}, 0
    for ch in s:gmatch("[^\128-\191][\128-\191]*") do
        if count >= n then break end
        count = count + 1
        out[count] = ch
    end
    return table.concat(out)
end

-- A profile name as typed, with the spaces around it trimmed: the name, or nil and why ("empty", "long",
-- "characters"). A name is plain text: "|" (where the game's color and texture codes start) and control
-- characters are refused. The length is counted in characters, not bytes.
function P.ProfileName(raw)
    if type(raw) ~= "string" then return nil, "empty" end
    if #raw > P.PROFILE_NAME_MAX * 8 then return nil, "long" end
    local name = raw:match("^%s*(.-)%s*$")
    if name == "" then return nil, "empty" end
    if name:find("[%c|]") then return nil, "characters" end
    if Characters(name) > P.PROFILE_NAME_MAX then return nil, "long" end
    return name
end

-- base, or "base (2)", "base (3)" ... : the first that taken(name) says is free, shortened to fit the limit.
function P.FreeProfileName(base, taken)
    for n = 1, 999 do
        local suffix = n == 1 and "" or (" (" .. n .. ")")
        local name = FirstCharacters(base, P.PROFILE_NAME_MAX - Characters(suffix)) .. suffix
        if P.ProfileName(name) == name and not taken(name) then return name end
    end
end

-- One stored profile (not the one in use): its groups must be tables and its switches booleans. A value that
-- can't be used is removed, so it takes its default when the profile is used; its neighbours are kept.
function P.NormalizeProfileData(data)
    for _, key in ipairs({ "modules", "ui", "gear" }) do
        if data[key] ~= nil and type(data[key]) ~= "table" then
            data[key] = nil
            P.Repair("container-not-table")
        end
        if data[key] == nil then data[key] = {} end
    end
    for k in pairs(R.DEFAULT_MODULES or {}) do
        local cur = data.modules[k]
        if cur ~= nil and type(cur) ~= "boolean" then
            data.modules[k] = nil
            P.Repair("module-not-boolean")
        end
    end
    NormalizeUiGroups(data.ui)
end

-- profileState { live, newCharacters }, profiles[name], profileKeys[character] = name. Repeatable.
local function NormalizeProfiles(db, fresh)
    if type(db.profiles) ~= "table" then db.profiles = {} end
    if type(db.profileKeys) ~= "table" then db.profileKeys = {} end
    if type(db.profileState) ~= "table" then
        db.profileState = {}
        if not fresh then P.Repair("profile-state-repaired") end
    end
    local state, profiles, keys = db.profileState, db.profiles, db.profileKeys

    -- The profile in use is the one modules, ui and gear hold: it always has a name.
    local live = P.ProfileName(state.live)
    if live == nil or live ~= state.live then
        live = live or P.DEFAULT_PROFILE
        if not fresh then P.Repair("profile-state-repaired") end
        state.live = live
    end

    -- Unreadable entries remain recovery evidence. A key that isn't a usable name (a
    -- number, a text with spaces around it) is kept as it is but never offered.
    local drop, clash = {}, nil
    for name, data in pairs(profiles) do
        if type(data) ~= "table" then
            drop[#drop + 1] = name
        elseif P.ProfileName(name) == name then
            P.NormalizeProfileData(data)
            if name == live then clash = data end
        end
    end
    for _, name in ipairs(drop) do
        P.Repair("profile-entry-preserved")
    end
    -- A stored copy under the name of the one in use (a hand-edited file): both are kept, the stored one
    -- under a free name.
    if clash then
        local function Taken(n)
            local lower = n:lower()
            if live:lower() == lower then return true end
            for k in pairs(profiles) do
                if type(k) == "string" and k:lower() == lower then return true end
            end
            return false
        end
        profiles[live] = nil
        local name = P.FreeProfileName(live, Taken)
        if name then profiles[name] = clash else profiles[live]=clash end
        P.Repair("profile-renamed")
    end

    local nc = state.newCharacters
    if not (type(nc) == "string" and (nc == live or (type(profiles[nc]) == "table" and P.ProfileName(nc) == nc))) then
        if not fresh then P.Repair("profile-state-repaired") end
        if nc==nil then state.newCharacters=live end
    end

    -- A character's choice is a name; one naming a profile that is gone is kept here and settled when that
    -- character logs in (Profiles.lua), so it can be told.
    local bad = {}
    for k, v in pairs(keys) do
        if type(k) ~= "string" or type(v) ~= "string" then bad[#bad + 1] = k end
    end
    for _, k in ipairs(bad) do
        P.Repair("profile-entry-preserved")
    end
end

-- Fills what is missing and fixes what cannot be used, one value at a time. Repeatable.
-- fresh: this load found no saved settings (see "First run" above).
function P.Normalize(db, fresh)
    for _, key in ipairs(CONTAINERS) do
        if db[key] ~= nil and type(db[key]) ~= "table" then
            db[key] = nil
            P.Repair("container-not-table")
        end
    end
    if type(db.modules) ~= "table" then db.modules = {} end
    local added = 0
    for k, v in pairs(R.DEFAULT_MODULES or {}) do
        local cur = db.modules[k]
        if cur == nil then
            db.modules[k] = v
            added = added + 1
        elseif type(cur) ~= "boolean" then
            -- R:Enabled counts anything but false as on, so a stray number or text would switch a feature on.
            db.modules[k] = v
            P.Repair("module-not-boolean")
        end
    end
    if added > 0 then P.Repair("defaults-added", added) end
    RemoveObsoleteModules(db.modules)
    if type(db.ui) == "table" then
        NormalizeUiGroups(db.ui)
        RemoveObsoleteUi(db.ui)
    end
    if not VALID_TRANSPORT[db.shareTransport] then db.shareTransport = DeriveTransport(db.modules) end
    NormalizeWelcome(db, fresh)
    NormalizeOnboarding(db, fresh)
    -- Profiles exist from schema 2 on. Data still at an older schema (an upgrade that failed this load) is
    -- left without them until its upgrade succeeds.
    if fresh or (P.IsCount(db.schema) and db.schema >= 2) then NormalizeProfiles(db, fresh) end
end

local function ValidSchemaNumber(n) return P.IsCount(n) end

-- Whether any other TwichUI saved variable holds something (read as loaded from disk; nothing is created).
local OTHER_ROOTS = { "TwichUIChronicleDB", "TwichUIBackupDB", "TwichUIShareDB", "TwichUIRestoreDB", "TwichUILedgerDB", "TwichUIAdventureDB", "TwichUISupportDB" }
local function HasOtherData()
    for _, name in ipairs(OTHER_ROOTS) do
        local t = _G[name]
        if type(t) == "table" and next(t) ~= nil then return true end
    end
    return false
end

-- Called once from Core.lua when the saved variables have loaded, before any module starts.
function P.LoadMain()
    local main = report.main
    P.EnsureRoot("TwichUIBackupDB")
    P.EnsureRoot("TwichUIShareDB")
    local db = P.EnsureRoot("TwichUIDB")

    -- A backup's TwichUI settings (or their Undo) queued last session go in first, so the upgrade and checks
    -- below run on them exactly as on any saved file (setup/Restore.lua).
    -- ApplyOwnAtLoad already refuses newer current settings before any writes;
    -- let it consume/refuse the queued job and retain its player notification.
    if R.Restore and R.Restore.ApplyOwnAtLoad then
        local okRestore, err = pcall(R.Restore.ApplyOwnAtLoad, db)
        if not okRestore and R.Diag then R.Diag.Error("backup restore", tostring(err)) end
    end

    if next(db) == nil then
        main.outcome = "fresh"
        -- No settings, so defaults. It is a new installation (owed the welcome) only if nothing else of TwichUI's is
        -- saved either: a player whose settings file was lost but whose Chronicle, backups or received setups remain
        -- has used TwichUI before.
        P.Normalize(db, not HasOtherData())
        db.schema = P.SCHEMA
        return
    end

    local stored = db.schema
    if stored ~= nil and not ValidSchemaNumber(stored) then
        P.Repair("schema-invalid")
        stored = nil
    end
    main.stored = stored
    local from = stored or 0

    if from > P.SCHEMA then
        -- Written by a newer TwichUI. Leave it exactly as it is and run this session on defaults.
        local standIn = {}
        P.Normalize(standIn)
        standIn.schema = P.SCHEMA
        P.Hold("TwichUIDB", db, standIn)
        main.outcome = "future"
        P.Repair("future-schema")
        return
    end

    if from < P.SCHEMA then
        -- On success: true, the migrated copy, its repair counts. On failure: false, the step, a reason.
        local ok, a, b = P.Migrate(db, P.STEPS, from, P.SCHEMA)
        if ok then
            P.Commit(db, a)
            for code, n in pairs(b) do P.Repair(code, n) end
            main.outcome = "migrated"
        else
            -- Keep the exact failed input away from runtime initializers.
            main.outcome = "failed"
            main.failedStep = a
            P.Repair("migration-failed")
            if R.Diag then R.Diag.Error("saved data upgrade", ("step %s: %s"):format(tostring(a), tostring(b))) end
            local standIn=P.DeepCopy(db)
            P.Normalize(standIn)
            P.Hold("TwichUIDB",db,standIn)
            return
        end
    else
        main.outcome = "current"
    end
    P.Normalize(db)
    db.schema = P.SCHEMA
end

---------------------------------------------------------------------------
-- One short notice, only when something was set aside, reset or could not be upgraded
---------------------------------------------------------------------------
function P.Notice()
    local parts = {}
    local main, chron = report.main, report.chronicle
    if main.outcome == "future" and chron.outcome == "future" then
        parts[#parts + 1] = "Your saved settings and Journey Chronicle were made by a newer TwichUI. They are untouched, but this session starts from defaults and its changes are not saved. Update TwichUI to use them."
    elseif main.outcome == "future" then
        parts[#parts + 1] = "Your saved settings were made by a newer TwichUI. They are untouched, but this session starts from defaults and its changes are not saved. Update TwichUI to use them."
    elseif chron.outcome == "future" then
        parts[#parts + 1] = "Your Journey Chronicle was made by a newer TwichUI. It is untouched, but it looks empty this session and anything you add is not saved. Update TwichUI to see it."
    end
    if main.outcome == "failed" then
        parts[#parts + 1] = "TwichUI could not upgrade its saved settings. Nothing was changed, and it will try again next time."
    end
    local lost = P.Lost() - (report.repairs["future-schema"] or 0) - (report.repairs["migration-failed"] or 0)
    if lost > 0 then
        parts[#parts + 1] = ("TwichUI reset or set aside %d saved item%s it could not read; everything readable was kept."):format(lost, lost == 1 and "" or "s")
    end
    if #parts == 0 then return nil end
    return table.concat(parts, " ") .. " Details: /tui diagnostics."
end

R:On("PLAYER_LOGIN", function()
    if notified then return end
    notified = true
    local text = P.Notice()
    if text then R.Print("%s", text) end
end)
