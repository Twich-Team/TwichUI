# TwichUI evidence watcher (Windows PowerShell 5.1).
#
# Watches the Forever client's Test Lab saved file. When a reload writes a new finished capture report, it
# builds one folder per capture under the evidence root (report, screens list, numbered screenshots as plain
# files), then regenerates index.json and README.md there, newest first.
#
# Only reads the game folders: it never writes, moves or deletes anything in the game install, and it never
# runs the saved file as code. Hand-written notes live in index.json ("about" and each capture's "notes")
# and are kept as they are; README.md is regenerated from index.json every time.
#
#   Start:   powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File evidence_watcher.ps1
#   Stop:    powershell -NoProfile -ExecutionPolicy Bypass -File evidence_watcher.ps1 -Stop
#   Once:    ... -Once              (process what is waiting, then exit)
#   Render:  ... -Render            (rewrite README.md from index.json only)
#   Test:    ... -Once -EvidenceRoot <scratch folder> -SavedFile <copy of the saved file> -Since <epoch>

param(
    [string]$EvidenceRoot = 'Z:\TwichUI Evidence',
    [string]$Game = 'C:\Program Files (x86)\World of Warcraft\_forever_',
    [string]$StateDir = (Join-Path $env:LOCALAPPDATA 'TwichUIEvidence'),
    [string]$SavedFile = '',
    [long]$Since = 0,
    [int]$PollSeconds = 5,
    [int]$ScreenshotWaitSeconds = 90,
    [switch]$Once,
    [switch]$Render,
    [switch]$Stop
)

$ErrorActionPreference = 'Stop'
$Utf8 = New-Object System.Text.UTF8Encoding $false
$Mst = [TimeZoneInfo]::FindSystemTimeZoneById('US Mountain Standard Time')   # Arizona time, no daylight saving

New-Item -ItemType Directory -Force -Path $StateDir, (Join-Path $StateDir 'snapshots'), (Join-Path $StateDir 'snapshots\done') | Out-Null
$LogFile = Join-Path $StateDir 'watcher.log'
$StopFile = Join-Path $StateDir 'stop.flag'
$FeedFile = Join-Path $StateDir 'new-captures.log'
$SinceFile = Join-Path $StateDir 'since.txt'

function Log([string]$Text) {
    $line = '{0:yyyy-MM-dd HH:mm:ss} {1}' -f (Get-Date), $Text
    [IO.File]::AppendAllText($LogFile, $line + "`r`n", $Utf8)
}
function WriteText([string]$Path, [string]$Text) {
    $tmp = "$Path.tmp"
    [IO.File]::WriteAllText($tmp, $Text, $Utf8)
    Move-Item -LiteralPath $tmp -Destination $Path -Force
}
function ToMst([long]$Epoch) { [TimeZoneInfo]::ConvertTimeFromUtc([DateTimeOffset]::FromUnixTimeSeconds($Epoch).UtcDateTime, $Mst) }
function NowEpoch { [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() }

if ($Stop) { [IO.File]::WriteAllText($StopFile, 'stop', $Utf8); Write-Output "Stop requested; the watcher exits within $PollSeconds s."; return }

# ---------------------------------------------------------------- reading the saved file, as data only
function Find-SavedFile {
    if ($SavedFile) { return $SavedFile }
    $files = Get-ChildItem -Path (Join-Path $Game 'WTF\Account\*\SavedVariables\TwichUI_TestLab.lua') -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTimeUtc -Descending
    if ($files) { return $files[0].FullName }
    return $null
}

function Read-Reports([string]$Path) {
    $raw = [IO.File]::ReadAllText($Path, $Utf8)
    if ($raw.Length -gt 12MB -or $raw -notmatch '^\s*TwichUITestLabEvidenceDB\s*=') { return @() }
    $out = @()
    $rows = [regex]::Matches($raw, '(?s)\{\s*((?:\["(?:suite|finishedAt|reportHex)"\]\s*=\s*(?:"[^"]*"|\d+),?\s*(?:--[^\r\n]*)?\s*)+)\}')
    foreach ($row in $rows) {
        $b = $row.Groups[1].Value
        $suite = [regex]::Match($b, '\["suite"\]\s*=\s*"([\w,.\-]{0,100})"')
        $fin = [regex]::Match($b, '\["finishedAt"\]\s*=\s*(\d{1,12})')
        $hex = [regex]::Match($b, '\["reportHex"\]\s*=\s*"([a-f0-9]+)"')
        if (-not ($suite.Success -and $fin.Success -and $hex.Success)) { continue }
        $h = $hex.Groups[1].Value
        if ($h.Length % 2 -ne 0 -or $h.Length -gt 2048000) { continue }
        $bytes = New-Object byte[] ($h.Length / 2)
        for ($i = 0; $i -lt $bytes.Length; $i++) { $bytes[$i] = [Convert]::ToByte($h.Substring($i * 2, 2), 16) }
        $text = $Utf8.GetString($bytes)
        if (-not $text.StartsWith('TWICHUI-TESTLAB REPORT ')) { continue }
        $out += [pscustomobject]@{ Suite = $suite.Groups[1].Value; FinishedAt = [long]$fin.Groups[1].Value; Text = $text }
    }
    return $out
}

function Parse-Report([string]$Text) {
    $r = [ordered]@{ poses = @{}; epochs = @{}; shots = @{}; expected = $null; width = $null; height = $null;
        cases = 0; pass = 0; fail = 0; skipped = 0; error = 0; timeout = 0; stopped = 0; seconds = $null;
        worstStep = $null; worstFrame = $null; overruns = $null; ended = 'unknown'; failures = @(); byCase = $null }
    foreach ($m in [regex]::Matches($Text, 'capture\.pose\.(\d+)=(\S+)')) { $r.poses[[int]$m.Groups[1].Value] = $m.Groups[2].Value }
    foreach ($m in [regex]::Matches($Text, 'capture\.epoch\.(\d+)=(\d+)')) { $r.epochs[[int]$m.Groups[1].Value] = [long]$m.Groups[2].Value }
    foreach ($m in [regex]::Matches($Text, '(?<![\w.])pose\.(\d+)\.capture=(\w+)')) { $r.shots[[int]$m.Groups[1].Value] = $m.Groups[2].Value }
    $m = [regex]::Match($Text, 'capture\.expected=(\d+)'); if ($m.Success) { $r.expected = [int]$m.Groups[1].Value }
    $m = [regex]::Match($Text, 'physical\.width=(\d+)'); if ($m.Success) { $r.width = [int]$m.Groups[1].Value }
    $m = [regex]::Match($Text, 'physical\.height=(\d+)'); if ($m.Success) { $r.height = [int]$m.Groups[1].Value }
    $m = [regex]::Match($Text, '(?m)^run: .*? \| (\d+) cases: (\d+) pass, (\d+) fail, (\d+) skipped, (\d+) error, (\d+) timeout, (\d+) stopped \| ([\d.]+) s \|(.*)\| ended: (\w+)')
    if ($m.Success) {
        $r.cases = [int]$m.Groups[1].Value; $r.pass = [int]$m.Groups[2].Value; $r.fail = [int]$m.Groups[3].Value
        $r.skipped = [int]$m.Groups[4].Value; $r.error = [int]$m.Groups[5].Value; $r.timeout = [int]$m.Groups[6].Value
        $r.stopped = [int]$m.Groups[7].Value; $r.seconds = [double]$m.Groups[8].Value; $r.ended = $m.Groups[10].Value
        $mid = $m.Groups[9].Value
        $w = [regex]::Match($mid, 'worst ([\d.]+) ms, worst frame ([\d.]+) ms, overruns (\d+)')
        if ($w.Success) { $r.worstStep = [double]$w.Groups[1].Value; $r.worstFrame = [double]$w.Groups[2].Value; $r.overruns = [int]$w.Groups[3].Value }
    }
    $m = [regex]::Match($Text, '(?m)^\s*by case: (.+)$'); if ($m.Success) { $r.byCase = $m.Groups[1].Value.Trim() }
    foreach ($m in [regex]::Matches($Text, '(?m)^(FAIL|ERROR|TIMEOUT|STOPPED|SKIP)\s+(.+)$')) { $r.failures += ($m.Groups[1].Value + ' ' + $m.Groups[2].Value.Trim()) }
    return $r
}

# ---------------------------------------------------------------- the installed build
function Installed-Build {
    $marker = Join-Path $Game 'Interface\AddOns\TwichUI_TestLab\.twichui-deploy.json'
    $toc = Join-Path $Game 'Interface\AddOns\!!!TwichUI\!!!TwichUI.toc'
    $b = [ordered]@{ commit = $null; xbuild = $null; installedAt = $null }
    if (Test-Path -LiteralPath $marker) {
        $j = [IO.File]::ReadAllText($marker, $Utf8) | ConvertFrom-Json
        $b.commit = $j.commit
        $b.installedAt = [DateTimeOffset]::new((Get-Item -LiteralPath $marker).LastWriteTimeUtc).ToUnixTimeSeconds()
    }
    if (Test-Path -LiteralPath $toc) {
        $m = [regex]::Match([IO.File]::ReadAllText($toc, $Utf8), '(?m)^## X-Build:\s*(\S+)')
        if ($m.Success) { $b.xbuild = $m.Groups[1].Value }
    }
    return $b
}

# ---------------------------------------------------------------- screenshots
function Find-Shot([long]$Epoch, $Used) {
    $dir = Join-Path $Game 'Screenshots'
    $t = [DateTimeOffset]::FromUnixTimeSeconds($Epoch).LocalDateTime
    foreach ($d in 0, 1, 2, -1) {
        $name = 'WoWScrnShot_{0:MMddyy_HHmmss}.jpg' -f $t.AddSeconds($d)
        $p = Join-Path $dir $name
        if (-not $Used.ContainsKey($name) -and (Test-Path -LiteralPath $p)) { return Get-Item -LiteralPath $p }
    }
    return $null
}
function Is-Settled($File) {
    $a = $File.Length; Start-Sleep -Milliseconds 700
    $f2 = Get-Item -LiteralPath $File.FullName
    return ($f2.Length -eq $a) -and (((Get-Date) - $f2.LastWriteTime).TotalSeconds -ge 2)
}

# ---------------------------------------------------------------- index and README
function Load-Index([string]$Root) {
    $p = Join-Path $Root 'index.json'
    if (Test-Path -LiteralPath $p) { return ([IO.File]::ReadAllText($p, $Utf8) | ConvertFrom-Json) }
    return [pscustomobject]@{ schema = 1; about = [pscustomobject]@{}; installed = $null; captures = @() }
}
function Save-Index([string]$Root, $Index) {
    $Index.captures = @($Index.captures | Sort-Object -Property finishedAt -Descending)
    WriteText (Join-Path $Root 'index.json') ($Index | ConvertTo-Json -Depth 10)
}
function Val($o, [string]$name) { if ($o -and $o.PSObject.Properties[$name]) { return $o.$name } return $null }

function Render-Readme([string]$Root, $Index) {
    $a = $Index.about; $L = New-Object System.Collections.Generic.List[string]
    $L.Add('# TwichUI evidence'); $L.Add('')
    $L.Add('Native-client capture evidence for TwichUI, one folder per capture, newest first below. Each folder holds')
    $L.Add('`capture-report.txt` (the Test Lab report), `screens.txt` (screen number, name and original file) and the')
    $L.Add('numbered screenshots at original size. `capture.json` in each folder and `index.json` here are the machine-readable forms.'); $L.Add('')
    $L.Add('**A passed capture only means every screen was taken and the Test Lab checks passed. It does not mean the look was approved.**'); $L.Add('')
    $L.Add('This file is regenerated by the evidence watcher. Put hand-written notes in `index.json` (`about`, and `notes` on a capture); they are kept.'); $L.Add('')
    $ret = Val $Index 'latestReturn'
    if ($ret) {
        $L.Add('## Latest written return to the overseer'); $L.Add('')
        $L.Add(('- `{0}`' -f (Join-Path $Root (Val $ret 'path'))))
        $pp = Val $ret 'proposal'; if ($pp) { $L.Add(('- Also beside it: `{0}`' -f (Join-Path $Root $pp))) }
        foreach ($k in 'assignment', 'capture', 'written', 'summary') { $v = Val $ret $k; if ($v) { $L.Add("- **${k}:** $v") } }
        $L.Add('')
    }
    $L.Add('## Project'); $L.Add('')
    foreach ($k in 'repo', 'branch', 'testBranch', 'approval', 'notes') { $v = Val $a $k; if ($v) { $L.Add("- **${k}:** $v") } }
    $L.Add('')
    $latest = @($Index.captures | Sort-Object finishedAt -Descending)[0]
    if ($latest) {
        $L.Add('## Latest capture'); $L.Add('')
        $L.Add(('- **{0}**, {1}, build {2}' -f $latest.time, $latest.suite, $latest.build))
        $L.Add(('- Path: `{0}`' -f (Join-Path $Root $latest.folder))); $L.Add('')
    }
    $ins = $Index.installed
    if ($ins) {
        $L.Add('## Installed build'); $L.Add('')
        $L.Add(('- Build {0} (X-Build {1}), installed {2}: **{3}**' -f $ins.commit, $ins.xbuild, $ins.time, $ins.state))
        $s = Val $ins 'source'; if ($s) { $L.Add("- Source: $s") }
        $L.Add('')
    }
    $L.Add('## Captures, newest first'); $L.Add('')
    $L.Add('| Time (MST) | Suite | Build | Screens | Result | Folder |'); $L.Add('| --- | --- | --- | --- | --- | --- |')
    foreach ($c in $Index.captures) { $L.Add(('| {0} | {1} | {2} | {3} | {4} | `{5}` |' -f $c.time, $c.suite, $c.build, $c.screens, $c.result, $c.folder)) }
    $L.Add('')
    foreach ($c in $Index.captures) {
        $n = $c.notes
        $L.Add(('### {0}, {1}, build {2}' -f $c.time, $c.suite, $c.build)); $L.Add('')
        $shows = Val $n 'shows'; if ($shows) { $L.Add("- Shows: $shows") }
        $L.Add(('- Path: `{0}`' -f (Join-Path $Root $c.folder)))
        $L.Add(('- Build {0}, X-Build {1}{2}' -f $c.build, $c.xbuild, $(if (Val $n 'source') { ', Heart Forge source ' + $n.source } else { '' })))
        $L.Add(('- {0}, {1} of {2} screens, {3}' -f $c.resolution, $c.screens, $c.expected, $c.summary))
        $L.Add(('- Result: **{0}**{1}' -f $c.result, $(if ($c.overruns -ne $null) { ('; {0} overruns, worst step {1} ms, worst frame {2} ms' -f $c.overruns, $c.worstStep, $c.worstFrame) } else { '' })))
        foreach ($p in @(Val $c 'autoProblems')) { if ($p) { $L.Add("- Problem (found by the watcher): $p") } }
        foreach ($p in @(Val $n 'problems')) { if ($p) { $L.Add("- Known problem: $p") } }
        $ap = Val $n 'approval'; $L.Add('- Approval: ' + $(if ($ap) { $ap } else { 'none recorded' }))
        $L.Add('')
    }
    WriteText (Join-Path $Root 'README.md') ($L -join "`r`n")
}

# ---------------------------------------------------------------- building one capture folder
# The NAS can hold a just-written folder for a short while after its files are closed, so the final rename is retried
# for up to a minute before the capture counts as failed (and is tried again on the next pass).
function Rename-Folder([string]$Path, [string]$NewName) {
    $start = Get-Date; $tries = 0
    while ($true) {
        $tries++
        try { Rename-Item -LiteralPath $Path -NewName $NewName -ErrorAction Stop; break }
        catch { if (((Get-Date) - $start).TotalSeconds -ge 60) { throw }; Start-Sleep -Seconds 2 }
    }
    if ($tries -gt 1) { Log ("renamed {0} after {1} tries, {2:N0} s" -f $NewName, $tries, ((Get-Date) - $start).TotalSeconds) }
}
function Build-Capture($Report, [string]$Root, $Index, $b) {
    $r = Parse-Report $Report.Text
    $numbers = @($r.epochs.Keys | Sort-Object)
    # the screenshots: wait while they may still be arriving, then take what is there
    $deadline = (Get-Date).AddSeconds([Math]::Max(0, $ScreenshotWaitSeconds - ((NowEpoch) - $Report.FinishedAt)))
    do {
        $used = @{}; $found = @{}
        foreach ($n in $numbers) { $f = Find-Shot $r.epochs[$n] $used; if ($f) { $used[$f.Name] = $true; $found[$n] = $f } }
        if ($found.Count -ge $numbers.Count) { break }
        Start-Sleep -Seconds 3
    } while ((Get-Date) -lt $deadline)
    foreach ($f in $found.Values) { while (-not (Is-Settled $f)) { Start-Sleep -Seconds 1; $f = Get-Item -LiteralPath $f.FullName } }

    if (-not $b) { $b = Installed-Build }
    $build = if ($b.commit) { $b.commit.Substring(0, [Math]::Min(8, $b.commit.Length)) } else { 'unknown' }
    $problems = @()
    if ($b.installedAt -and $b.installedAt -gt $Report.FinishedAt) { $problems += "A newer build was installed before this was packaged; the build shown ($build) may not be the captured one." }
    $first = if ($numbers.Count) { $r.epochs[$numbers[0]] } else { $Report.FinishedAt }
    $t = ToMst $first
    $suiteName = $Report.Suite -replace ',', '+'
    $name = '{0:yyyy-MM-dd_HHmm}_{1}_{2}' -f $t, $suiteName, $build
    $final = Join-Path $Root $name; $k = 2
    while (Test-Path -LiteralPath $final) { $final = Join-Path $Root ('{0}-{1}' -f $name, $k); $k++ }
    $tmp = Join-Path $Root ('.incoming-' + (Split-Path $final -Leaf))
    if (Test-Path -LiteralPath $tmp) {   # our own leftover from an interrupted run; if it is still held, build beside it
        try { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction Stop }
        catch { $tmp = '{0}-{1:HHmmss}' -f $tmp, (Get-Date) }
    }
    New-Item -ItemType Directory -Path $tmp | Out-Null

    WriteText (Join-Path $tmp 'capture-report.txt') $Report.Text
    $lines = @()
    foreach ($n in $numbers) {
        $pose = if ($r.poses.ContainsKey($n)) { $r.poses[$n] -replace '[^\w.\-]', '_' } else { 'pose' }
        $file = '{0:D2}-{1}.jpg' -f $n, $pose
        if ($found.ContainsKey($n)) {
            Copy-Item -LiteralPath $found[$n].FullName -Destination (Join-Path $tmp $file)
            $lines += ('{0} <- {1}' -f $file, $found[$n].Name)
        } else { $lines += ('{0} MISSING (no screenshot found near {1:HH:mm:ss})' -f $file, (ToMst $r.epochs[$n])) }
    }
    WriteText (Join-Path $tmp 'screens.txt') (($lines -join "`r`n") + "`r`n")

    $missing = $numbers.Count - $found.Count
    $expected = if ($r.expected) { $r.expected } else { $numbers.Count }
    $badShots = @($r.shots.GetEnumerator() | Where-Object { $_.Value -ne 'success' }).Count
    if ($missing -gt 0) { $problems += "$missing screenshot(s) missing." }
    if ($numbers.Count -lt $expected) { $problems += ("Only {0} of {1} expected screens were recorded." -f $numbers.Count, $expected) }
    if ($badShots -gt 0) { $problems += "$badShots screen(s) not marked capture=success." }
    foreach ($f in $r.failures) { $problems += $f }
    $result = if ($r.fail + $r.error + $r.timeout + $r.stopped -gt 0 -or $r.ended -ne 'complete') { 'failed' }
              elseif ($missing -gt 0 -or $badShots -gt 0 -or $numbers.Count -lt $expected) { 'partial' } else { 'pass' }
    $entry = [ordered]@{
        id = '{0}@{1}' -f $Report.Suite, $Report.FinishedAt; folder = (Split-Path $final -Leaf); suite = $Report.Suite
        finishedAt = $Report.FinishedAt; time = ('{0:yyyy-MM-dd HH:mm} MST' -f $t); build = $build; xbuild = $b.xbuild
        resolution = $(if ($r.width) { '{0}x{1}' -f $r.width, $r.height } else { 'unknown' })
        screens = $found.Count; expected = $expected; result = $result
        summary = ('{0} cases: {1} pass, {2} fail, {3} error, {4} timeout, {5} stopped; {6} s; ended {7}' -f $r.cases, $r.pass, $r.fail, $r.error, $r.timeout, $r.stopped, $r.seconds, $r.ended)
        overruns = $r.overruns; worstStep = $r.worstStep; worstFrame = $r.worstFrame; overrunsByCase = $r.byCase
        autoProblems = @($problems); packagedAt = ('{0:yyyy-MM-dd HH:mm:ss} MST' -f (ToMst (NowEpoch))); notes = [pscustomobject]@{}
    }
    WriteText (Join-Path $tmp 'capture.json') ([pscustomobject]$entry | ConvertTo-Json -Depth 6)
    Rename-Folder $tmp (Split-Path $final -Leaf)

    $Index.captures = @($Index.captures) + @([pscustomobject]$entry)
    Log ("packaged {0}: {1}, {2}/{3} screens" -f $entry.folder, $result, $found.Count, $expected)
    [IO.File]::AppendAllText($FeedFile, ('{0}`t{1}`t{2}`t{3}' -f (NowEpoch), (Join-Path $Root $entry.folder), $result, $entry.suite).Replace('`t', "`t") + "`r`n", $Utf8)
}

function Update-Installed([string]$Root, $Index) {
    $b = Installed-Build
    if (-not $b.commit) { return }
    $latest = @($Index.captures | Sort-Object finishedAt -Descending)[0]
    $captured = $latest -and $latest.build -and $b.commit.StartsWith($latest.build) -and ($latest.finishedAt -ge $b.installedAt)
    $old = $Index.installed
    $src = if ($old -and $old.commit -eq $b.commit) { Val $old 'source' } else { $null }
    $Index.installed = [pscustomobject][ordered]@{
        commit = $b.commit; xbuild = $b.xbuild; time = ('{0:yyyy-MM-dd HH:mm} MST' -f (ToMst $b.installedAt))
        state = $(if ($captured) { 'installed and captured' } else { 'installed, not captured yet' }); source = $src }
}

# ---------------------------------------------------------------- one pass
function Process-Pending {
    $root = $EvidenceRoot
    if (-not (Test-Path -LiteralPath $root)) { Log "evidence root $root is not reachable; will retry"; return $false }
    $index = Load-Index $root
    $known = @{}; foreach ($c in $index.captures) { $known[$c.id] = $true }
    $changed = $false
    $snaps = Get-ChildItem -Path (Join-Path $StateDir 'snapshots\*.lua') | Sort-Object Name
    foreach ($s in $snaps) {
        $ok = $true
        $side = $s.FullName -replace '\.lua$', '.build.json'
        $b = if (Test-Path -LiteralPath $side) { [IO.File]::ReadAllText($side, $Utf8) | ConvertFrom-Json } else { $null }
        foreach ($rep in (Read-Reports $s.FullName | Sort-Object FinishedAt)) {
            $id = '{0}@{1}' -f $rep.Suite, $rep.FinishedAt
            if ($known.ContainsKey($id) -or $rep.FinishedAt -lt $script:SinceEpoch) { continue }
            try { Build-Capture $rep $root $index $b; $known[$id] = $true; $changed = $true }
            catch { Log ("failed to package {0}: {1}" -f $id, $_.Exception.Message); $ok = $false }
        }
        if ($ok) {
            Move-Item -LiteralPath $s.FullName -Destination (Join-Path $StateDir 'snapshots\done') -Force
            if (Test-Path -LiteralPath $side) { Move-Item -LiteralPath $side -Destination (Join-Path $StateDir 'snapshots\done') -Force }
        }
    }
    $before = if ($index.installed) { $index.installed | ConvertTo-Json -Compress } else { '' }
    Update-Installed $root $index
    $after = $index.installed | ConvertTo-Json -Compress
    if ($changed -or $before -ne $after -or -not (Test-Path -LiteralPath (Join-Path $root 'README.md'))) {
        Save-Index $root $index; Render-Readme $root $index
    }
    return $true
}

function Take-Snapshot([string]$Path) {
    $dest = Join-Path $StateDir ('snapshots\TwichUI_TestLab-{0:yyyyMMdd-HHmmss}.lua' -f (Get-Item -LiteralPath $Path).LastWriteTime)
    if (-not (Test-Path -LiteralPath $dest) -and -not (Test-Path -LiteralPath ($dest -replace '\\snapshots\\', '\snapshots\done\'))) {
        Copy-Item -LiteralPath $Path -Destination $dest
        # the build installed when this reload happened, so a later deploy cannot mislabel the capture
        WriteText ($dest -replace '\.lua$', '.build.json') ([pscustomobject](Installed-Build) | ConvertTo-Json)
    }
}

# ---------------------------------------------------------------- main
if ($Render) { $i = Load-Index $EvidenceRoot; Update-Installed $EvidenceRoot $i; Save-Index $EvidenceRoot $i; Render-Readme $EvidenceRoot $i; return }

if ($Since -gt 0) { $script:SinceEpoch = $Since }
elseif (Test-Path -LiteralPath $SinceFile) { $script:SinceEpoch = [long]([IO.File]::ReadAllText($SinceFile).Trim()) }
else { $script:SinceEpoch = NowEpoch; [IO.File]::WriteAllText($SinceFile, "$script:SinceEpoch", $Utf8) }

$mutex = New-Object System.Threading.Mutex($false, 'Local\TwichUIEvidenceWatcher')
if (-not $Once -and -not $mutex.WaitOne(0)) { Write-Output 'The evidence watcher is already running.'; return }
if (Test-Path -LiteralPath $StopFile) { Remove-Item -LiteralPath $StopFile -Force }
Log ("started (once={0}, root={1}, since={2})" -f [bool]$Once, $EvidenceRoot, $script:SinceEpoch)

$lastSeen = $null
try {
    while ($true) {
        try {
            $saved = Find-SavedFile
            if ($saved) {
                $f = Get-Item -LiteralPath $saved
                $stamp = '{0}|{1}' -f $f.LastWriteTimeUtc.Ticks, $f.Length
                if ($stamp -ne $lastSeen) {
                    Start-Sleep -Seconds 2
                    $g = Get-Item -LiteralPath $saved
                    if ($g.LastWriteTimeUtc -eq $f.LastWriteTimeUtc -and $g.Length -eq $f.Length) { Take-Snapshot $saved; $lastSeen = $stamp }
                }
            }
            [void](Process-Pending)
        } catch { Log ("error: " + $_.Exception.Message) }
        if ($Once -or (Test-Path -LiteralPath $StopFile)) { break }
        Start-Sleep -Seconds $PollSeconds
    }
} finally {
    if (Test-Path -LiteralPath $StopFile) { Remove-Item -LiteralPath $StopFile -Force }
    Log 'stopped'
    if (-not $Once) { $mutex.ReleaseMutex() }
}
