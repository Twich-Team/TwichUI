# Saved data: schema, upgrades and recovery

The production profile hotfix and current preservation/recovery contract are documented in [profile recovery](profile-recovery.md). `TwichUIDB.profileRecovery` is local account recovery metadata, versioned independently of schema 2; it is excluded from profiles, configuration sharing and ordinary configuration restores.

For anyone changing what TwichUI stores. The code is `Persist.lua`; each owner module checks its own part (see
"Who checks what"). Nothing here is verified in the game yet; see "Manual acceptance test" for what still has to be
done there.

## What is stored, and who owns it

All five variables are account-wide (declared in the `.toc`; there is no per-character variable). Per-character data
is keyed by `"Name - Realm"` inside an account-wide variable.

| Variable | Kind | Owner | Version | Holds |
|---|---|---|---|---|
| `TwichUIDB` | configuration | `Persist.lua`, `Core.lua`, `Profiles.lua`, each feature | `schema` (integer) | `profiles`, `profileState`, `profileKeys` (TwichUI's profiles; see `docs/profiles.md`), and the profile in use: `modules` (on/off switches), `ui` (places, text choices, `qol`, `foodDrink`, `brokerMenu`, `refreshments`, `refreshmentsStyle`, `chronicleLook`, `chronicleAppearance`, `mageSell`, `partyPins`, `pinsLook`, `pinsAppearance`, `pinsMapText`, `pinsBroker`, `pinsBrokerMenu`, `pinsEditorLook`, `restockPromptStyle`, `magicInventory` (Magic Inventory's rules and destination names; see `docs/magic-inventory.md`), `barGlows` (Action bar glows' choices) and `barGlowsMemory` (account-wide, never in a profile: what each character used last; see `docs/bar-glows.md`)), `gear` (preferences, stat weights, per-character tree choice), `shareTransport`, `whisperProbe`, `storedData` (addon-data scan notes), `pins` (local map pins, and a party session kept for one `/reload`; see `docs/party-pins.md`), `npcs` (the vendors and trainers you noted or were sent; see `docs/npc-map.md`), `guildLoc` (account-wide: Guild Locations' sharing/invisible/off choice, interval, the last epoch used and an owed-withdrawal flag; never in a profile, a share or a backup, protected from cleanup; see `docs/guild-locations.md`), `magicInventory` (account-wide: each character's Magic Inventory recipients and guild bank tabs, recipients chosen for all characters, the Never transfer list; never in a profile, a share or a backup; see `docs/magic-inventory.md`), `quickAccess` (account-wide: which settings features each character opens, `{ v, chars["Name - Realm"] = { seen, f[page] = { s, t } } }`; never in a profile, a share or a backup; see `docs/quick-access.md`), `layouts` (absent until a layout is installed or the setup remembers a choice: `install` = which package, its state, the picks made, its steps, the snapshot it restores from, what it expects to read back, owned by `TwichUI_Layouts/Journal.lua`; `wizard` = `{ v, picks, resume }`, the choices the layout setup remembers and a note that a reload was started from it, owned by `TwichUI_LayoutWizard/State.lua`; see `docs/layouts/`), `setup` (see below) |
| `TwichUIDB.setup` | sharing records | `setup/Setups.lua`, `Share.lua`, `Ellesmere.lua`, `TwichConfig.lua` | covered by `schema` | `detected`/`selection` (last "find settings" result), `received` (setups friends sent, each possibly with a `twichui` part), `trusted`, `recommend`, `twichui` (which of TwichUI's own settings go into your setup; absent until ticked), `twichUndo` (the values the last import of someone else's TwichUI settings replaced; one slot), and the one-shot hand-offs `pending`, `scanNext`, `restoreNext`, `lastScan`, `eui` |
| `TwichUIDB.lootSparklesWas` | recovery record | `qol/LootSparkles.lua` | covered by `schema` | The native quest sparkle CVar before TwichUI enabled it (`"0"` only). Absent unless changed by TwichUI; kept outside profiles, sharing and backups so disabling can restore it after a profile change or reload. |
| `TwichUIDB.gatheringSparklesCVars` | recovery record | `qol/GatheringSparkles.lua` | covered by `schema` | At most six named interaction CVars, each `{ was, set }` with validated numeric strings. Outside profiles, sharing and backups. Restore only while the live value matches `set`; external changes win. Logout returns settings when combat permits, with unfinished recovery retained for the next load. |
| `TwichUIShareDB` | your shareable setup | `setup/Setups.lua` | `pack.format = 2` | `pack` (addon tables, an EllesmereUI profile, and optionally `twichui`: TwichUI's own settings by feature, `schema` 1; see `docs/twichui-sharing.md`) |
| `TwichUIBackupDB` | undo snapshots | `setup/Setups.lua` | none | one `[character]` snapshot per character that applied a setup |
| `TwichUIRestoreDB` | restore points ("Backups") | `setup/Restore.lua` | none | `points[]` (each: addon `tables`, and `own`: TwichUI's own settings, see "Backups of TwichUI's own settings"), `ownUndo` (the TwichUI settings the last restore replaced; one slot), `applyOwn` (a restore or Undo of them queued for the next load) |
| `TwichUIChronicleDB` | feature data (the Journey Chronicle) | `chronicle/Data.lua` | `version` (integer) | `chars["Name - Realm"]` records: entries, notes, tracking state |
| `TwichUIAdventureDB` | feature data (the Adventure Center), account-wide | `adventure/Store.lua` | `version` (integer, 1) | `wishlist`, `players` (your private Player Journal: everyone you finished a run with, unrated until you add a rating, tags or a note), `runs` (bounded run history), `active` (each character's run in progress, for `/reload` and re-entry), `observed` (encounter IDs and drops seen in play), `chars["Name - Realm"]` (last bank reading), `profiles` (readiness profiles). Never in a profile, a share or a backup; a newer or unreadable save is held, not written. Its preferences are `TwichUIDB.ui.adventure`. See `docs/adventure-center.md` |
| `TwichUIFishingDB` | feature data and preferences (TwichUI Fishing), declared by `TwichUI_Fishing.toc`, read only once that addon loads | `TwichUI_Fishing/Store.lua` | `schema` (integer) | `config` (fishing preferences, account-wide, not yet in profiles), `client` (interaction settings to put back), `capability`, `chars["Name - Realm"]` records: the session in progress, session summaries (at most 100), lifetime totals, the container queue, the gear snapshot; see `docs/fishing.md` |

Kept apart on purpose: configuration (`TwichUIDB`) is small and safe to reset; sharing records and restore points are
other addons' tables kept verbatim; the Chronicle is the player's own writing. The Chronicle is never part of
sharing, setups, backups or exports (names beginning `TwichUI` are refused everywhere; a test checks it). TwichUI's own
settings are shared only as the curated `twichui` part of a setup, by named field (`docs/twichui-sharing.md`), never
as a table and never from a walk of the saved variables. Your own backups keep them as `own`, below.

## Backups of TwichUI's own settings

A backup (`setup/Restore.lua`) holds `own = { schema, made, addon, keys }`: copies of the `TwichUIDB` keys that are
settings. `RS.OWN_KEYS`: `modules`, `ui`, `gear`, `groupFinder`, `shareTransport`, `profiles`, `profileKeys`, `profileState`;
`RS.OWN_SETUP` (inside `setup`): `selection`, `recommend`, `trusted`, `twichui`. That is every setting, including the
switches that act for you, places and the profile choices. Everything else is a record or a copy, not a setting, and
is listed in `RS.OWN_LEFT_OUT` with its reason: `pins` (a restore never removes a pin), `npcs` (nor an NPC), `guildLoc` (a restore never changes whether your position is shared), `layouts` (a layout install's record), `storedData`, `whisperProbe`,
`welcome`, `onboarding` (where the first-install setup has got to), `magicInventory` (recipients and guild tabs, so a backup never carries names), `schema`, `migrated`, `heldStored`, and `setup.detected`/`received`/`pending`/`scanNext`/`restoreNext`/
`lastScan`/`twichUndo`/`eui`. The other saved variables (backups, Undo copies, your saved setup, the Chronicle) are
never in a backup. `tests/test_backup_own.lua` fails when `TwichUIDB` gains a key that is in neither list.

Restoring queues `applyOwn` and reloads. At the start of the next load, inside `Persist.LoadMain` and before the
upgrade, the checks, profiles or any feature, `RS.ApplyOwnAtLoad` takes the job once, checks the part
(`RS.OwnProblem`, `ST.CheckData`), copies everything, keeps what it replaces as `ownUndo`, and writes with plain
assignments; `TwichUIDB.schema` becomes the backup's. The usual upgrade steps and checks then run on the result as on
any saved file (steps are repeatable, so the keys a backup doesn't hold pass through unchanged). Nothing written at
logout can follow it. Refused, with a message and nothing changed: a part from a newer schema or with fields this
version doesn't know, a damaged part, and current settings from a newer TwichUI (those are never replaced). "Undo last
change" puts back `ownUndo` the same way, together with the addon Undo copy when one restore made both (matched by
the backup's date), otherwise only the later of the two.

Profiles: TwichUI's own are described in `docs/profiles.md`: named sets of `modules`/`ui`/`gear`, the one in use kept
where it always was, the others in `TwichUIDB.profiles`, each character's choice in `TwichUIDB.profileKeys`. Map
pins, sharing records, the Chronicle and the other variables are never part of one. Other addons' profiles
(EllesmereUI, AceDB-style tables) are separate: when a setup is applied, `PointProfiles` points this character's
`profileKeys` *in that addon's data* at a profile that exists in the data it just applied, falls back to `Default`,
and otherwise leaves the reference empty. It never rewrites a profile.

Not stored (runtime only): the notification queue and which card owns which lane, previews and their sample data,
diagnostic traces and timers, pending transfers, acknowledgments and timeouts (`Share.incoming`/`outgoing`), frames,
callbacks, animations and event registrations. A test saves a session that used all of these and checks that no
variable holds anything but plain data, that only declared fields exist, and that none of it returns after a reload.

To look through these tables in the game, read-only, use the Saved Data Explorer (`/tui saved`; see
`docs/saved-data-explorer.md`).

## Versions and upgrade paths

Two numbers, separate from the release version (`## Version:` in the `.toc`):

- `TwichUIDB.schema`, currently **2** (`Persist.SCHEMA`). A missing number means **0**: every release before schemas.
- `TwichUIChronicleDB.version`, currently **1** (`Persist.CHRONICLE_VERSION`).

The other variables carry no number. They hold other addons' tables as they were saved, and are checked for shape on
load. A change to their layout has to add a number first.

Supported upgrades: **schema 0 → 1 → 2**, for the layouts of releases 3.0.4 to 3.0.8 (schema 0), and **1 → 2** for
3.0.10 to 3.0.12 (`tests/fixtures/saved_v3.0.12.lua`, made by running 3.0.12's code, is tested in `test_profiles.lua`). The tests load what each of those
releases actually wrote (`tests/fixtures/saved_v3.0.*.lua`, produced by running that release's own code for a made-up
character), not hand-written approximations. Earlier releases than 3.0.4 and anything not listed are not claimed.

Step 1 (`Persist.STEPS[1]`) does what used to run on every load:

1. `shareTransport` is derived from the old switches (`shareGroup` → Party, `shareGuild` → Guild, both → Party, else
   Direct). A valid `shareTransport` is never overwritten. The old keys stay.
2. The removed combo points display's keys are removed (`modules.comboPoints`, `comboPointsHideGame`,
   `ui.comboPoints`, `comboPointsPosition`).
3. Leftovers of earlier addon-data scans are removed (`storedData.scanMode`, top-level `svTest`).

Releases 3.0.4 and 3.0.5 also wrote `TwichUIDB.migrated = 301`, a one-time marker for a change since reversed. Nothing
reads it; it is left alone.

### How an upgrade runs

`Persist.LoadMain` runs once from `Core.lua` as soon as the saved variables are in, before any module starts:

1. Make sure the roots are tables. Look for a set-aside copy (below).
2. Empty → new install: defaults, schema written, nothing announced.
3. Stored schema higher than this build → newer data (below).
4. Lower → `Persist.Migrate` runs the steps on a **working copy**: it shares the live tables until a step takes a
   private copy with `ctx.own(key)`, so a step cannot change live data by accident. The result is validated
   (`schema` set, groups are tables, transport valid). Only then `Persist.Commit` assigns it into the live table.
5. A step that errors, or a result that fails validation, **changes nothing**: the schema is not advanced, the session
   runs on what is stored (every reader tolerates the old layout), one notice is shown, and the next load tries again.
6. `Persist.Normalize` fills what is missing and fixes what cannot be used (below). It is repeatable.

Migrations do not draw, play sounds, register game events or touch the game. Profile and setting changes at runtime
are separate from all of this and keep their combat rules.

### Schema 2: profiles

Step 2 (`Persist.STEPS[2]`) adds `profileState = { live = "Default", newCharacters = "Default" }`, `profiles = {}`
and `profileKeys = {}`, and moves nothing: the settings every character shared become the profile "Default" where they
already are. It derives a sending method for a schema-1 save that lost its own (as step 1 does). From schema 2 the
result must have the three profile roots as tables. Load-time checks of profiles are in `docs/profiles.md`.

A release that writes schema 1 treats a schema 2 save as newer data (below): it runs that session on defaults and
hands the save back unchanged.

### Adding a schema 3

Add `STEPS[3]` (it must be repeatable and must take `ctx.own(key)` before changing anything), raise `Persist.SCHEMA`,
add a fixture of schema 2 data to `tests/fixtures`, and add the cases to `tests/test_persist.lua` (upgrade from 0, 1
and 2, repeat, injected failure). Document the step here. Never reuse or reorder a number. Stored profiles hold
`modules`/`ui`/`gear` too: a step that changes a key there must change it in every `profiles[name]` as well.

## Defaults and validation

- **Defaults** fill only what is missing (`nil`). `false`, `0`, `""` and empty tables are values and stay. Defaults
  are scalars copied into the live table; no default table is shared with anything.
- **Switches** (`modules.*` that TwichUI defines) must be booleans. `Enabled()` treats anything but `false` as on, so a
  stray number or text would switch a feature on; it is put back to its default and counted (`module-not-boolean`).
  Switches TwichUI does not define are left untouched.
- **Groups** must be tables (`modules`, `ui`, `setup`, `gear`, `storedData`, `whisperProbe`, `profiles`, `profileKeys`,
  `profileState`, `layouts` (its record is checked by `TwichUI_Layouts` when it loads, and never repaired by itself), and `ui.qol`,
  `ui.foodDrink`, `ui.brokerMenu`, `ui.refreshments`, `ui.refreshmentsStyle`, `ui.restedxpSkin`, `ui.restedxpSkinText`,
  `ui.restedxpSkinState`, `ui.restedxpTimerLook`, `ui.restedxpTimerText`, `ui.chronicleLook`, `ui.chronicleAppearance`, `ui.guideWaypoint`, `ui.mageSell`, `ui.chatClean`, `ui.classBars`, `ui.classBarsLook`, `ui.classBarsOverrides`, `ui.classBarsPosition`, `ui.ammoCustom`, `ui.reminders`, `ui.partyPins`, `ui.pinsLook`, `ui.pinsAppearance`,
  `ui.pinsMapText`, `ui.pinsBroker`, `ui.pinsBrokerMenu`, `ui.pinsEditorLook`, `ui.restockPromptStyle`, `ui.magicInventory`, `ui.npcMap`, and the top-level `magicInventory`). One that is not is dropped and rebuilt by its owner (`container-not-table`); its
  neighbours are untouched.
- **Values** (ranges, texts, textures, positions) are judged by the feature that reads them, every time it reads
  them (for example `FoodDrink.Get`, `MenuStyle.Get`, `Position()`), and an unusable one falls back to the default
  **without being erased**. A texture whose media pack is absent today stays chosen for when it returns. Persist does
  not duplicate those rules.
- **Unknown fields** are kept everywhere (including inside the Chronicle's `journey` and records), so a downgrade or a
  hand edit does not lose a newer version's data.
- One bad value never resets a whole table or profile.

## First run: the onboarding record and the welcome marker

`TwichUIDB.onboarding = { v = 1, state, offers, why, held }`, made and repaired by `Persist.Normalize`
(`NormalizeOnboarding`): `new` on a new installation (the rule below), and for a save from before it, `done` when a layout
install is managed and finished, `new` when the welcome marker below is still `pending` with nothing installed, else
`existing`. An unreadable record becomes `existing` (`onboarding-repaired`, not a loss); one with `v` above 1 is left as it
is. What the states mean, and when the layout setup opens by itself, is `docs/onboarding.md` (`Onboarding.lua` owns it).

`TwichUIDB.welcome = { state = "pending" | "seen" }`, the older marker, written by `Persist.Normalize`. The welcome dialog
no longer opens by itself; the marker is read as evidence of an existing user (above) and settles to `seen` when the dialog is
shown by hand.

- A load that finds **no saved settings at all** (`next(TwichUIDB) == nil`, the same test that says `outcome = "fresh"`)
  **and nothing in the other TwichUI saved variables** (`TwichUIChronicleDB`, `TwichUIBackupDB`, `TwichUIShareDB`,
  `TwichUIRestoreDB`; they are in the same file, so deleting `!!!TwichUI.lua` empties them all) writes `pending`. A
  player whose settings were lost but whose Chronicle, backups or received setups remain has used TwichUI before and gets
  `seen` (the settings are still fresh defaults). Nothing else ever writes `pending`: not a missing marker, not a schema upgrade, not a failed upgrade, not a
  damaged marker, not a newer save's stand-in. Those write or leave `seen`, so an upgrade can never start onboarding.
- `modules/Welcome.lua` changes `pending` to `seen` when the dialog is shown (`/tui about`, Home > Welcome).
- The marker is account-wide, like the rest of `TwichUIDB`: other characters, other addons' profiles, the options'
  **Defaults** button and the feature-level **Reset** buttons never touch it (it is not one of `modules`).
- **Full reset:** TwichUI has no "reset everything" command. Deleting `!!!TwichUI.lua` from `SavedVariables` (see the
  manual test) is a new installation again and offers the layout setup once more (`/tui layout firstrun reset` does that
  for the setup alone). Restoring an older copy of that file brings its markers back with it.
- An unreadable marker is quietly `seen`, and is not counted as a loss (`Report().lost` stays 0): nothing the player
  stored is gone.

## Newer data is never touched

If `TwichUIDB.schema` or `TwichUIChronicleDB.version` is higher than this build understands, TwichUI does not read,
change or downgrade it. The client saves a variable's *global* at logout, so the stored table is **set aside**: a
stand-in with defaults is installed for the session and the original is put back on `PLAYER_LOGOUT` (a documented
synchronous event in the Forever API documentation, fired for a reload too). The stand-in also carries the original
(`heldStored`), so if the client ever saved without that event having run, the next load finds the original there and
restores it (`held-recovered`). Cost: the session starts from defaults (or an empty Chronicle) and what changes in it
is not saved; one notice says so and to update TwichUI.

The one thing this relies on that is not verifiable offline is that the client writes saved variables *after*
`PLAYER_LOGOUT`. The documentation lists the event as synchronous; the order of the write is not documented in the
UI source, and it is exactly the case to check in the game.

## Who checks what

| Where | Check | When |
|---|---|---|
| `Persist.lua` | roots, schema, upgrade, groups, switches, `shareTransport` | every load |
| `setup/Setups.lua` `NormalizeDb`/`NormalizeStores` | the shape of `setup.*`, received setups, your setup, undo snapshots, `pending`, hand-off flags | every load |
| `setup/Restore.lua` `Normalize` | restore points: id, name, date, unreadable tables, an `own` that isn't one; `ownUndo`, `applyOwn` | every load |
| `chronicle/Data.lua` | version, records, entries (below) | every load |
| `gear/Prefs.lua` | the groups inside `gear` | first use |
| `setup/StoredData.lua` | `storedData.found` | every load |
| every feature | its own values, on every read | at use |

Load-time checks are about **shape** (so the windows and the apply code cannot fail on it) and cost one pass over the
structure, not the contents; they do not walk the data inside received setups. Contents are checked where they come
in, and again where they are applied (next section).

## Imports, received setups and restore points: one set of rules

A table of an addon's settings can reach `ApplyOne` from a friend, a pasted backup, a restore point, a file or an
earlier save. The same rules apply at each door:

| Rule | Friend's setup | Pasted backup | Restore point | At apply time |
|---|---|---|---|---|
| Name is an identifier ≤ 128, not `TwichUI…`, not `_G`/`_ENV` (`ST.ValidName`) | on arrival | on check | when restored | yes |
| Entry is `{ owner = text, data = table }` (`ST.ValidEntry`) | on arrival | on check | when restored | yes |
| Data is plain (text/number/boolean/table), depth ≤ 64, ≤ 3,000,000 values, text ≤ 2 MB, no cycles (`ST.CheckData`) | on arrival | on check | — | yes |
| Name is not a table that holds code (`ST.SafeName`: `string`, `SlashCmdList`…) | — | preview shows "won't apply" | — | yes |
| Whole thing refused if any part fails | yes | yes | n/a | the one table is skipped and reported |
| Preview and confirm before applying | yes | importing only stores it | yes | — |

Before this pass `SafeName` accepted any existing table, so a setup naming `_G` would have passed every check; applying
it would have wiped the global environment and, at logout, every addon's saved variables. That is closed.

Nothing is executed: data is decoded with LibDeflate and LibSerialize and walked, never loaded as Lua. Exports hold
only the backup's chosen tables and its `own` part, never `TwichUI…` tables, Chronicle entries, notes or transient
state. An imported `own` is checked by the same `RS.OwnProblem` and data walk as at restore time.

Isolation: a restore point, your shareable setup and the search results are separate copies (`DeepCopy` at creation).
Applying copies again. `Portable.Commit` hands the checked tables over to the stored backup and gives them up (no
24 MB second copy), so a second click imports nothing; the count and size limits are checked again at that moment.

**Export string format:** `TUIBK2`, format 2, which adds the optional `own` part. Format 1 (`TUIBK1`) strings from
earlier versions still import; an earlier TwichUI given a format 2 string says to update rather than dropping part of
it. The `ST.ValidName` rule is the one the importer already enforced (identifier, ≤ 128, not `TwichUI…`) plus
`_G`/`_ENV`.

## The Chronicle

- `version` is no longer rewritten on every load; a higher one sets the whole Chronicle aside (above).
- A **note is kept whenever it has any text**. A repeated or missing id gets a fresh one, a missing title becomes
  "Note", and a missing or unreadable date stays missing (shown as "Date unknown", sorted first; nothing is invented).
- An entry of a kind this version does not know is moved **unchanged** to `rec.unreadable`, which a later version that
  knows the kind can read back. It is not shown, counted or trimmed.
- Dropped: a row that is not a table, an entry with nothing readable, and an automatic entry missing its title or
  time. Nothing the player wrote is in those.
- Unchanged and by design: text over the limits is shortened on load (notes at 240 characters, titles at 120). The
  window will not produce one; it can only happen with a hand-edited file or if a limit is lowered. **Decision for
  you:** whether notes should be exempt from shortening on load, since they are the player's own text.
- Automatic entries beyond 500 are removed oldest first, zone arrivals first; notes are never removed, and the 500th
  note makes new notes refuse (existing behaviour).
- Unknown fields on records and inside `journey` are carried over.

## Growth and retention

Nothing is pruned by this pass. Findings:

| Collection | Growth | Rule today | Player control | Proposed safeguard |
|---|---|---|---|---|
| Chronicle entries, per character | up to 500 | automatic entries go first; notes never | none | none needed |
| Chronicle records | one per character ever played; never removed | none | none | **built, opt-in (needs your review):** another character's record can be removed from the Saved Data Explorer's advanced cleanup (`Chronicle.Forget`): explicit, one character at a time, never the current character, with its notes named in the review and a bounded in-memory Undo. Nothing is removed automatically |
| `rec.unreadable` (new) | only entries a newer version wrote | none | none | none until it is seen to matter |
| Restore points | unbounded when you create them; imports stop at 20 points or 32 MB in total | imports capped | delete in Backups / Saved data | a size note in Backups once the total passes a threshold; no automatic deletion |
| Undo snapshots | one per character, replaced by the next apply, kept when the character is gone | replace | delete in Saved data, or advanced cleanup | other characters' are listed as information (TwichUI can't tell whether the character still exists) |
| Received setups | one per sender | replace | delete in Saved data | none |
| Your shareable setup | one | replace | delete in Saved data | none |
| `setup.pending` | one slot, **no expiry**: a load-on-demand addon that never loads keeps it queued | cleared when done | none | **needs approval:** an expiry (it would change when a queued apply happens) |
| `setup.eui.imports`/`ids` | one entry per EllesmereUI profile imported or shared | none | none | small; leave |
| `layouts.install` | one record, bounded by the units a package may name (256 per adapter, plus up to 64 placed positions; fingerprints, not copies; 25 KB for Classic Adventure, measured offline), and at most 8 picks | removed once a restore checks out; replaced by the next install of another package only after a restore | `/tui layout detach confirm`, or Keep this setup / Forget the record in the layout setup | none needed |
| `layouts.wizard` | one small table: the chosen layout's id, one option id per choice the package declares (3) and an optional resume note | the picks are replaced as the player changes them; the resume note is used up when the result is shown; nothing else removes it | none (it holds no setting) | a pick that isn't an option goes back to its default and the rest is kept; a layout that isn't the package's goes back to the first; a newer version is never overwritten |
| `gear.*`, `ui.*`, positions, `trusted`, `recommend` | bounded by the settings that exist, plus one entry per character/class/sender | none | settings and Defaults | none |

The game itself warns (`SAVED_VARIABLES_TOO_LARGE`, a popup from the client) when a saved file is too large; TwichUI
does not duplicate that. There is no recurring copy of saved data anywhere; restore points are made only when asked.

## Recovery and diagnostics

`/tui diagnostics` has a **Saved data** section: the stored and current schema and Chronicle version, the outcome
(new, current, upgraded, newer-and-left-alone, failed), and a count for each repair by a stable code. It never holds
setting values, setup contents, character names, notes or dumps.

| Code | Meaning | Counts as "reset or set aside" |
|---|---|---|
| `defaults-added`, `legacy-key-removed`, `schema-invalid`, `held-recovered`, `list-entry-dropped`, `pack-field-reset`, `apply-entry-rejected`, `chronicle-entry-set-aside`, `chronicle-entry-repaired`, `chronicle-trimmed`, `restore-point-repaired`, `profile-renamed`, `profile-state-repaired`, `profile-selection-missing` | ordinary: something filled, tidied or kept | no |
| `root-not-table`, `container-not-table`, `module-not-boolean`, `received-pack-dropped`, `setup-table-dropped`, `pending-dropped`, `share-pack-dropped`, `backup-dropped`, `restore-point-dropped`, `chronicle-record-dropped`, `chronicle-entry-dropped`, `profile-dropped`, `migration-failed`, `future-schema` | a stored value was reset, dropped or set aside | yes |

One login notice, only when something in the second group happened: newer data (and how to fix it), a failed upgrade,
or "reset or set aside N saved items it could not read"; always ending with where to look. It is never shown for an
ordinary upgrade or a new install.

What can and cannot be recovered:

- **Can:** upgrade older layouts; fill defaults; repair a group, a switch or an entry without touching its neighbours;
  keep a newer version's data intact; recover a set-aside copy that was saved by mistake.
- **Cannot:** anything missing or too damaged to read (a setup whose tables are not tables, a backup with nothing in
  it). Dropped received setups can be sent again; your own shareable setup can be saved again; backups and notes
  cannot be rebuilt, so they are kept whenever any of them can be used.
- **Outside TwichUI's control:** whether the client writes the files at all (a crash or kill before logout writes
  nothing, and the previous file stays), file corruption on disk, a full disk, saved files too large, and another addon
  or program changing the files. TwichUI makes no claim to be crash-proof and adds no workaround.

## Tests

`./tests/run.sh` (Lua 5.1 + luabitop). `tests/test_persist.lua` covers: a new install; complete current data; partial
data; `false`/`0`/empty values; wrong types and non-table roots; each supported older layout (5 real-writer fixtures
plus a synthetic one); repeating a load, a step and `Normalize`; an injected failing step and an unusable result with
no change to live data; newer data and its return at logout (and after a "crash"); newer Chronicle; profile keys when
applying; isolation between defaults, search, restore points, your setup and live data; imports and received
setups, valid and refused (`_G`, `TwichUI…`, too deep, cycles, code in data, no owner); damaged setups, backups and
restore points; transient state excluded and not replayed; the Chronicle's notes, ids, dates, unknown kinds and
limits; and that the diagnostics report holds codes but no contents.

These simulate the game closely enough to exercise the code paths; they are not the game. Lua here is 5.1 with a
stand-in WoW API; behaviour that depends on the client (event order, what the client writes and when) is the
manual part.

## Manual acceptance test (in the game)

Needs: the candidate package, a package of the previous release (CurseForge or `git archive v3.0.8`), and the game
closed whenever files are copied. **Never replace a file while the client is running.**

SavedVariables for TwichUI are in
`<game folder>/WTF/Account/<ACCOUNT>/SavedVariables/!!!TwichUI.lua` (the file is named for the addon folder, and
holds all five variables; the client also keeps `!!!TwichUI.lua.bak`). `python3 tools/sv_inspect.py show '!!!TwichUI'`
lists what is in it without running it (read-only; add `--redact` to share a report).

1. **Back up.** Close the game. Copy the whole `WTF` folder somewhere safe (or at least the `SavedVariables` folder and
   each character's `SavedVariables`). Keep that copy until the end.
2. **Fresh install, isolated.** With the game closed, *move* (do not delete) `!!!TwichUI.lua` and its `.bak` out of
   `SavedVariables`. Other addons' files stay. Start the game with the candidate package installed. Expect: no
   TwichUI notice in chat, and the **Welcome to TwichUI** dialog appears once a few seconds after the world loads; `/tui options` shows the defaults; `/tui diagnostics` → **Saved data** says "new, nothing
   saved before" and "stored values reset or set aside: 0". Log out normally.
3. **Configure.** Back in: switch several features on and off (include some you turn *off* that default on, such as
   Welcome Back), set a Food and Drink size and border, move the New Training, Friend Login and Welcome Back cards in
   Edit Mode, pick a Mage menu texture if a Mage, choose a sending method, change two Gear preferences, write two
   Chronicle notes. Create a **Backup** in `/tui restore` and note its name.
4. **Restore point.** Change one addon's settings (any addon you are willing to change), then restore the backup,
   accept the reload, and check the addon went back and that **Undo** is offered. Restore Undo too. Then change a few
   TwichUI settings (a switch, a window's place, a look) and add a map pin, restore the backup, and check the settings
   went back, the pin stayed, the chat line says so, and **Undo** puts the changed settings back.
5. **Profiles.** TwichUI's own: follow "In-game checks" in `docs/profiles.md`. Other addons': if you use EllesmereUI,
   switch its profile and confirm TwichUI's settings did not move, and that EllesmereUI's profiles are unchanged after
   TwichUI applied, restored or switched anything.
6. **Reload, then log out and in.** `/reload`, check everything from step 3 is as you left it. Then log out
   normally, quit the game, start it, and check again.
7. **Upgrade from a supported version.** Close the game. Restore the moved `!!!TwichUI.lua` from step 2's backup (or,
   better, use a copy of a save made by the *previous release*: install the previous release, configure it as in step
   3, log out, quit). Install the candidate over it. Start the game. Expect: your settings and notes are all there;
   `/tui diagnostics` shows "settings schema: stored none … upgraded at this load"; **no** notice appears in chat
   unless something was actually unreadable.
8. **Nothing resumes.** Before logging out in step 3 or 6, start `/tui diagnostics start`, trigger a preview from
   the Notifications page and leave a card queued, and open a share window with a transfer in progress (a
   `/tui share test` to yourself). After the next login: no card appears by itself, tracing is off, no transfer is
   shown as running.
9. **Diagnostics.** Open `/tui diagnostics` after steps 2, 6 and 7. Read the **Saved data** section: stored and
   current versions, outcome, and repair codes. Confirm the report contains no setting values, character names, notes
   or setup contents before sharing it.
10. **Newer data (needs a separate copy).** Close the game, make a copy of your save, and in the *copy* change the
    `["schema"] = 1,` line inside `TwichUIDB = {` to `["schema"] = 99,`. Install that copy as `!!!TwichUI.lua` with the
    candidate, and start the game. Expect: a notice that the saved settings were made by a newer TwichUI, a default session, and after a
    normal logout the file still says `["schema"] = 99` with the rest intact. This is the check for the one thing
    the tests cannot prove: that the client writes saved variables after `PLAYER_LOGOUT`.

Steps 2, 7 and 10 need a separate save (or a spare account/install); the rest can use your normal one after the backup.
Record what actually happened for each step; none of this has been run yet.
