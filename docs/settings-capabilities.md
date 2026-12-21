# Settings Center capabilities

`TwichUI_Settings/Platform.lua` attaches capabilities to the existing `K.pages[feature].def` during descriptor construction. It creates no windows, services or saved data. `K.RegisterCapability(feature, kind, id, adapter)` checks the contract and rejects duplicate IDs. Resolve with `K.Capability(feature, kind, id)` at the time of use. Missing, failed and unavailable pages or providers return no action. Registration and lookup must be read-only apart from descriptor metadata. Never use an ID, link or search result as consent.

## Current routes

| Feature and capability | Controller and boundary |
| --- | --- |
| overview / layout / setup | `K.OpenLayoutSetup()` calls `LayoutsLauncher.OpenWizard()` on a click. Settings closes only after success. The wizard owns review, explicit application, reload and recovery. |
| sharing / sharing / configuration | `R.Window:Show("share")` opens selection, transport and transfer controls. The Saved Data Explorer's `share:preview` uses the existing offer/data builders. |
| sharing / sharing / received | `R.Window:Show("received")` opens the received list. Existing review, profile choice, apply and Undo controllers stay authoritative. |
| reminders / sharing / reminder | Navigate to Reminders. Choose one item and use its Share action. The existing picker and receiver prompt own consent. Accepted reminders arrive off, scoped to the receiving character. |
| sharing / sharing / backup | `R.Window:Show("backups")` works offline with sharing off. `Portable.Check` validates before `Commit` can add a backup. Restore requires a separate decision. |

The sharing adapter takes the version from `Share.PROTOCOL` or `Portable.FORMAT`. The setup and reminder switches remain in force. In particular, a previously trusted setup sender may already have permission to deliver a setup. Delivery does not apply it. Party and guild routes are group channels, even when a message names a recipient. Portable backup text can include character and third-party data. Treat it as private. The allowlisted [TwichUI settings subset](twichui-sharing.md) excludes the profile's design overrides.

Existing protocol 2 uses AceComm and ChatThrottleLib, compressed data and targeted messages with transfer IDs. Setup control messages have a 65,536-byte encoded limit, published layouts a 786,432-byte wire limit and reminder messages a 16,384-byte limit. Portable backups use the separate TUIBK2 text format with bounded input and unpacked size. These limits cover different paths. They do not establish a universal decompression limit, replay cache or authenticated origin. Published layout distribution stays in its existing author workflow. No broad profile, preset or rule transfer is registered.

`Share.OutgoingStatus(transfer)` reports a phase, label and fraction without copying the recipient, payload or error text. The game accepting the last chunk means awaiting receipt. Only the remote acknowledgement indicates receipt. There is no remote application receipt. The existing service owns timeout, cancellation and errors. Settings coalesces visible refreshes and does no hidden polling.

## Extension contracts and gates

* **Sharing** requires a positive integral version, `available()` and `open()` for a real review workflow. Before any new wire scope, verify schema and dependencies, sender and recipient binding, consent, bounded decoding and storage, replay and rate controls, expiry, cancellation and outcome-specific receipts. Stage changes through the owning validator and recovery controller. Two-client native checks are required.
* **Preset** requires a positive integral version and `available()`, `validate(input)`, `plan(validated, context)` and `review(plan)`. Name the participating scopes and dependencies. A plan must identify conflicts, normalized differences, affected characters, reload needs and the recovery path. Review rechecks the active profile and dependencies before explicit consent. Each feature owns its writes and rollback. No preset adapter ships here.
* **Layout** requires `available()` and `open()` for an existing controller. A future placement provider must own its supported surfaces, combat gating, preview cleanup and restore path. The setup wizard does not unlock arbitrary frames.
* **Ownership** reserves one manager per independent surface, across all features. Require `available()`, `inspect()`, `review(choice)` and `suspend()`. Inspect must report preferred, detected, active or unknown, pending and last verified state separately. Persist a preference or dismissal only on an explicit decision through the future core owner. Prompt once per surface version at a safe time. Unknown ownership or missing cooperation blocks activation. Guide manual changes without writing another addon's data or disabling it.
* Before any replacement ships, a **core** manager must operate without Settings loaded. It must queue restricted transitions through combat, verify a single active owner, and offer global suspension and a recovery slash command. Preserve configuration and independent features. Verify native fallback and reload requirements without promising third-party reactivation. Require explicit reactivation. No ownership manager, recovery command or replacement is active in this milestone.

## Evidence

A synthetic client loading the production Quiet Forged tab adapter reproduced `TwichUI_LayoutWizard/Window.lua:519: attempt to index field 'bar' (a nil value)` before the fix. The launcher returned `false, "ERROR"` and used the same message for an opening failure as a load failure. The adapter owns its selected artwork. Only the original tab supplies the optional bar and fill. The regression in `tests/test_layout_wizard_ui.lua` exercises the actual adapter, advancing, reopening and missing-addon recovery. This is a reproduced cause consistent with the reported message. A native stack identifying the original occurrence was unavailable.

Offline tests cover routing, opt-out, backup access, transfer states, ownership collisions and payload exclusions. Native wizard rendering, consent, delivery, recipient review and a two-client round trip remain pending. Never use real profiles or player payloads for capture fixtures.
