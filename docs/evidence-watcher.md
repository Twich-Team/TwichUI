# Evidence watcher

Native Test Lab captures from the owner's Forever client are packaged automatically onto the owner's network drive.
Look there first when a task needs the latest screenshots or capture report. Don't ask the owner to collect them.

## What it does

[`tools/evidence_watcher.ps1`](../tools/evidence_watcher.ps1) is a Windows PowerShell 5.1 script. It runs on the owner's PC without
WSL or an AI session. Every 5 s it checks the Test Lab saved file, `TwichUI_TestLab.lua`, the scratch variable
`TwichUITestLabEvidenceDB`. When a `/reload` or logout has fully written that file, the watcher:

1. keeps a local copy of it and records which build was installed at that moment;
2. for every new finished report, of any suite, finds the capture's screenshots by their recorded pose times and waits
   until they are fully written;
3. builds the capture folder under a temporary `.incoming-` name, then renames it, so a reader never sees half a folder;
4. rewrites `index.json` and `README.md` at the evidence root, newest first.

Failed and partial captures are recorded too. Their result is `failed` or `partial`, and `autoProblems` lists the
missing screens and failing cases. A capture is identified by suite and finish time, so a reload without a new capture
adds nothing, and repeated runs never duplicate a capture.

The watcher only reads the game install. It never moves or deletes the game's screenshots, and it never runs the saved
file as code: it reads the report's hex fields with regular expressions. It does not touch the repository.

## Where evidence lands

`Z:\TwichUI Evidence\` holds one folder per capture, named `YYYY-MM-DD_HHMM_<suite>_<build8>`. The time is MST, when
the first screen was taken. Folders from before the watcher have no time in their name. Each folder holds:

| File | Content |
| --- | --- |
| `capture-report.txt` | the Test Lab report, with facts, overruns and per-case results |
| `screens.txt` | `NN-<pose>.jpg <- WoWScrnShot_….jpg`, or `MISSING` |
| `NN-<pose>.jpg` | the screenshots at original size, numbered in capture order |
| `capture.json` | this capture's index entry |
| `review/` | optional; review images added by hand |

From WSL the drive is not mounted, and mounting it needs sudo. Read and write it through Windows PowerShell:
`powershell.exe -NoProfile -Command "Get-Content 'Z:\TwichUI Evidence\README.md'"`, with `Copy-Item` to bring files
across. In a loop, pass `< /dev/null` so PowerShell does not consume the loop's input. The cloud review cannot reach
Z:, so a session that shares a capture still zips it and attaches it.

## Reading README.md and index.json

`README.md` is for people and for agents that read prose. It covers the project (repo, branches, approval state), the
latest capture with its full path, the installed build, a table of all captures, and a section per capture.
`index.json` holds the same data and is the source of truth:

- `about`: hand-written project notes (repo, branch, test branch, approval, notes).
- `installed`: the build in the game now (`commit`, `xbuild`, `time`, `state`: `installed, not captured yet` or
  `installed and captured`) and a hand-written `source`.
- `captures[]`, newest first:
  - written by the watcher: `id`, `folder`, `suite`, `finishedAt` (epoch), `time`, `build`, `xbuild`, `resolution`,
    `screens`, `expected`, `result`, `summary`, `overruns`, `worstStep`, `worstFrame`, `overrunsByCase`,
    `autoProblems`, `packagedAt`;
  - hand-written: `notes` (`shows`, `source`, `problems[]`, `approval`, and any others you need).
- `latestReturn`, hand-written: the newest written return to the overseer (`path` under the evidence root, optional `proposal`,
  `assignment`, `capture`, `written`, `summary`). The README shows it first. Put the return and its comparison images in
  a `review` folder inside the capture they report on.

**A passed capture only means every screen was taken and the Test Lab checks passed. It is never approval of the look.**
Only the owner approves appearance, as [AGENTS.md](../AGENTS.md) says. Record approval in `notes.approval`.

## Keeping the notes current

Edit `index.json` on Z: to record a capture's Heart Forge or feature source commit, its known faults, later fixes, or
its approval. Change only `about`, `installed.source`, `latestReturn` and `notes`, then re-render. The watcher keeps those fields. It
regenerates everything else, and rewrites `README.md` whole every time, so never edit `README.md` by hand.

## Start, stop, re-render

The installed copy is `%LOCALAPPDATA%\TwichUIEvidence\twichui-evidence.ps1`, a copy of the tool. Its state sits in the
same folder: `watcher.log` (errors and each packaged capture), `new-captures.log` (one line per new capture, for
alerts), `since.txt` (reports older than this epoch are ignored) and `snapshots\` (saved-file copies waiting or done).

| Action | Command (Windows, or `powershell.exe` from WSL with `cd /mnt/c`) |
| --- | --- |
| Start, hidden | `powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%LOCALAPPDATA%\TwichUIEvidence\twichui-evidence.ps1"` |
| Stop (within 5 s) | the same, with `-Stop` |
| Process waiting captures once | the same, with `-Once` |
| Re-render README only | the same, with `-Render` |
| Dry run in a scratch folder | `-Once -EvidenceRoot <scratch> -StateDir <scratch state> -SavedFile <copy> -Since <epoch>` |

A scheduled task, **TwichUI Evidence Watcher**, starts it at the owner's Windows sign-in. It runs under the owner's
account at limited rights, with no time limit, and a second instance is ignored. The script also holds a mutex, so two
watchers never run side by side. To update the installed copy, stop the watcher, copy `tools/evidence_watcher.ps1`
over it and start it again. To remove the task: `Unregister-ScheduledTask -TaskName 'TwichUI Evidence Watcher'`.

An agent with a session on the PC can be alerted to new captures by waiting on `new-captures.log`, for example in a
background shell loop that exits when the file grows. It then zips the new folder and attaches it.

## Limits

- It covers the Forever client only: it reads the newest `WTF\Account\*\SavedVariables\TwichUI_TestLab.lua`.
- The saved file keeps one report per suite, four at most. A capture that was never followed by a reload, or that
  another run of the same suite replaced before the watcher saw it, cannot be recovered.
- `build` is the TwichUI_TestLab deploy marker at reload time. If a newer build was installed before the capture was
  packaged, the capture is flagged as uncertain.
- Screenshots are matched to pose times within -1 to +2 s. It waits up to 90 s after the report for late ones, then
  records the rest as missing.
- If Z: is offline, captures wait in `snapshots\` and are retried every 5 s. If the game screenshots are removed
  before Z: returns, those screens are recorded as missing.
- Without the sign-in task it does not survive a PC restart. It does survive a WSL restart.
- The script lives in `tools/`, which the packager ignores (`.pkgmeta`). It is never part of the shipped addon.
