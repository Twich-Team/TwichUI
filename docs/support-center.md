# Support Center

Captures errors from TwichUI's own code, keeps a journal, and sends a report to another player on a click. Open with `/tui support` (under System).

## Capture
- `!!!TwichUI/support/Capture.lua` post-hooks the client's `ScriptErrorsFrame:DisplayMessageInternal`. No error handler is replaced. `AddLuaErrorHandler` asserts `issecure()` on Forever, so addons cannot use it.
- With BugGrabber installed the client's window hears nothing; its `BugGrabber_BugGrabbed` callback is used instead.
- `R.Fault` errors and `ADDON_ACTION_BLOCKED/FORBIDDEN` for TwichUI addons are recorded too. Local variables are never read.
- An error is TwichUI's only if thrown in our files, or in a library or the game's code called straight from ours. Otherwise it is "source unclear" (no popup) or ignored.
- History, settings and the inbox are account-wide in `TwichUISupportDB`.

## Reports
`errreport` / `errack` messages over the sharing engine (`setup/Share.lua`). "Delivered" is shown only after `errack`. Received reports are validated field by field (`Report.Clean`) and only ever displayed.

## Not yet verified
- Native capture on Forever, and an exchange between two players.
- Developer Lab scenarios are not written yet.
- Dedicated card artwork and a warning emblem: the existing troubleshooting art is used.
