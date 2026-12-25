# Support Center

Captures errors from TwichUI's own code (and, only if turned on, from other addons), keeps a journal, and sends a report to another player on a click. Open with `/tui support` (under System).

## Capture
- `!!!TwichUI/support/Capture.lua` post-hooks the client's `ScriptErrorsFrame:DisplayMessageInternal`. No error handler is replaced. `AddLuaErrorHandler` asserts `issecure()` on Forever, so addons cannot use it.
- With BugGrabber installed the client's window hears nothing (it takes the handler over). TwichUI listens to its `BugGrabber.BugGrabbed` event on `EventRegistry` and fetches the error with `GetErrorByID` (v12; older versions' `BugGrabber_BugGrabbed` callback still works). `/tui support status` says what is attached and how often it was called.
- The notice can be moved in Unlock Mode ("Error notice").
- An error with no file and no stack (the game's secure code) is attributed by the client's own "tainted by 'Folder'" note. Every new incident records what was running: active addon restrictions and which of TwichUI's aura containers were live.
- `R.Fault` errors and `ADDON_ACTION_BLOCKED/FORBIDDEN` for TwichUI addons are recorded too. Local variables are never read.
- An error is TwichUI's only if thrown in our files, or in a library or the game's code called straight from ours. Otherwise it is "source unclear" (no popup) or ignored.
- "Also catch other addons' errors" is off by default and independent of TwichUI capture. Those are kept as `ownership = "other"`, named by the addon's title, reported as "not TwichUI", rate limited apart and pruned first.
- `/tui support test` (or the overview button) raises a real, harmless error, marked as a test.
- History, settings and the inbox are account-wide in `TwichUISupportDB`.

## Reports
`errreport` / `errack` messages over the sharing engine (`setup/Share.lua`). "Delivered" is shown only after `errack`. Received reports are validated field by field (`Report.Clean`) and only ever displayed.

## Not yet verified
- Native capture on Forever, and an exchange between two players.
- Developer Lab scenarios cover the service (`lua5.1 tools/devlab/run.lua --client`); persistence across a reload and the late confirmation are covered by `tests/test_support.lua`.
- Dedicated card artwork and a warning emblem: the existing troubleshooting art is used.
