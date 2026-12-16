#!/usr/bin/env python3
"""Watch for a user-started Forever Test Lab sweep and build a private review ZIP."""
import argparse
import json
import re
import secrets
import shutil
import subprocess
import time
from pathlib import Path
from urllib.parse import unquote
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parent.parent
ID = re.compile(r"[a-z0-9][a-z0-9-]{0,59}")
IMAGES = {".jpg", ".jpeg", ".png", ".tga"}
SAVED = "TwichUI_TestLab.lua"
MAX_EXPORT = 1024 * 1024
MAX_IMAGE = 24 * 1024 * 1024
MAX_BUNDLE = 200 * 1024 * 1024


def parse_export(path, token, suite):
    # No Lua evaluation, stack locals, or other account files. Ignore an old export while
    # the user is still in the client. Never match a token outside the one Lab variable.
    if path.is_symlink() or not path.is_file() or path.stat().st_size > MAX_EXPORT:
        return None
    match = re.fullmatch(r'\s*TwichUITestLabEvidence\s*=\s*"(TWL1;[^"\\\r\n]*)"\s*',
                         path.read_text(encoding="ascii", errors="replace"))
    if not match:
        return None
    rows = [[unquote(field, errors="replace") for field in line.split("|")]
            for line in match[1].split(";")[1:]]
    header, *rows = rows
    if header[:3] != ["run", token, suite]:
        return None
    if len(header) != 8 or not header[6].isdigit() or not header[7].isdigit():
        raise ValueError("invalid Test Lab record header")
    cases, facts, poses, issues, manual, errors = [], [], [], [], [], []
    for kind, *fields in rows:
        if kind == "case" and len(fields) == 3:
            cases.append(dict(id=fields[0], status=fields[1], detail=fields[2]))
        elif kind == "fact" and len(fields) == 3:
            facts.append(fields)
        elif kind == "image" and len(fields) == 1 and ID.fullmatch(fields[0]):
            poses.append(fields[0])
        elif kind == "issue" and len(fields) == 1:
            issues.append(fields[0])
        elif kind == "manual" and len(fields) == 1:
            manual.append(fields[0])
        elif kind == "error" and len(fields) == 2 and fields[0].isdigit():
            errors.append(dict(count=int(fields[0]), message=fields[1]))
        else:
            raise ValueError("invalid Test Lab record")
    if len(poses) > 40 or len(poses) != len(set(poses)) or not cases:
        raise ValueError("invalid Test Lab pose or case list")
    return dict(mode="live-client", token=token, suite=suite, ended=header[3], client_build=header[4],
                error_source=header[5], blocked=int(header[6]), extra_events=int(header[7]), cases=cases,
                facts=facts, poses=poses, issues=issues, manual_gameplay=manual, errors=errors)


def screenshots(folder):
    return {p: (st.st_mtime_ns, st.st_size) for p in folder.iterdir()
            if not p.is_symlink() and p.is_file() and p.suffix.lower() in IMAGES and (st := p.stat())}


def collect_images(shot_dir, before, started, saved_at, run, out):
    found = sorted((sig[0], path, sig[1]) for path, sig in screenshots(shot_dir).items()
                   if sig != before.get(path) and started <= sig[0] <= saved_at)
    run["images"] = []
    if (run["extra_events"] or len(found) != len(run["poses"])
            or len({row[0] for row in found}) != len(found)):
        run["issues"].append(f"Ambiguous screenshots. {len(run['poses'])} acknowledgements, {len(found)} new files. Repeat without other captures.")
        return
    for (_, path, size), pose in zip(found, run["poses"]):
        if not 0 < size <= MAX_IMAGE:
            run["issues"].append(f"Invalid image size for {pose}.")
            continue
        name = f"{pose}{path.suffix.lower()}"
        shutil.copyfile(path, out / name)
        run["images"].append(name)


def capture(wow, out, suite, revision, timeout):
    wow = wow.resolve()
    out = out.resolve()
    if wow.name.lower() != "_forever_" or not (wow / "Wow.exe").is_file() or out.is_relative_to(wow):
        raise ValueError("supply Forever's _forever_ folder and an output directory outside the client")
    if not ID.fullmatch(suite) or len(suite) > 32 or not 1 <= timeout <= 1800:
        raise ValueError("invalid suite name or timeout (1–1800 seconds)")
    if not (wow / "Interface/AddOns/TwichUI_TestLab/TwichUI_TestLab.toc").is_file():
        raise ValueError("install the development Test Lab first")
    shot_dir = wow / "Screenshots"
    if shot_dir.is_symlink():
        raise ValueError("the native screenshot directory must be part of the development client")
    if not shot_dir.is_dir():
        # The client may create the folder on its first screenshot.
        before = {}
    else:
        before = screenshots(shot_dir)
    commit = subprocess.check_output(["git", "rev-parse", "--verify", "--end-of-options", f"{revision}^{{commit}}"],
                                     cwd=ROOT, text=True).strip()
    if (wow / "WTF/Account").resolve().parent.parent != wow:
        raise ValueError("the Forever account directory must be inside this development client")
    out.mkdir(parents=True, exist_ok=False)
    token = secrets.token_hex(8)
    started = time.time_ns()
    deadline = time.monotonic() + timeout
    print(f"In the development client: /tuilab visual {suite} {token}", flush=True)
    print("Load Test Lab first. After the sweep, log out or /reload normally. Keep the collector running.", flush=True)
    run = None
    while time.monotonic() < deadline:
        for path in (wow / "WTF/Account").glob(f"*/SavedVariables/{SAVED}"):
            if path.resolve().parent.parent.parent != wow / "WTF/Account":
                continue
            try:
                run = parse_export(path, token, suite)
                if run:
                    if shot_dir.is_dir() and not shot_dir.is_symlink():
                        collect_images(shot_dir, before, started, path.stat().st_mtime_ns, run, out)
                    else:
                        run["images"] = []
                        run["issues"].append("Native screenshot folder is unavailable.")
                    break
            except FileNotFoundError:
                continue  # the game may be rotating this file during logout
        if run:
            break
        time.sleep(1)
    if not run:
        run = dict(mode="live-client", suite=suite, token=token, ended="unverified", images=[],
                   cases=[], issues=["No matching Test Lab export was flushed before timeout."])
    run["declared_revision"] = commit
    if run.get("error_source") != "BugGrabber":
        run["issues"].append("Client-wide TwichUI Lua error coverage unavailable; runner errors are recorded.")
    record_json(out / "live.json", run)
    passed = live_passed(run)
    print(f"{'PASS' if passed else 'INCOMPLETE / FAIL'} native capture: {out}")
    return 0 if passed else 1


def live_passed(run):
    return (run.get("ended") == "complete" and bool(run.get("images")) and not run.get("issues")
            and not run.get("blocked") and not run.get("errors")
            and all(case["status"] == "pass" for case in run["cases"]))


def record_json(path, value):
    path.write_text(json.dumps(value, indent=2, ensure_ascii=True) + "\n", encoding="utf-8")


def safe_file(path):
    return path.is_file() and not any(p.is_symlink() for p in (path, *path.parents))


def bundle(out, verification=None, before=None, after=None, issues_file=None, simulator_root=None):
    files, notes, issues = {}, [], []
    if (before is None) != (after is None):
        raise ValueError("provide both --before and --after for a native comparison")
    if before and before.resolve() == after.resolve():
        raise ValueError("before and after must be different run directories")

    def keep(path, name):
        if not safe_file(path):
            raise ValueError(f"missing or unsafe review input: {path.name}")
        if name in files:
            raise ValueError(f"duplicate bundle entry: {name}")
        files[name] = path

    if verification is not None:
        report = verification / "report.json"
        keep(report, "tests/report.json")
        data_tested = json.loads(report.read_text(encoding="utf-8"))
        notes.append("Offline regression tests and selected simulator results are recorded in tests/report.json.")
        if not data_tested["passed"]:
            issues.append("Automated verification failed or was interrupted. Read tests/report.json and logs.")
        for log in sorted(verification.glob("*.log")):
            keep(log, f"tests/logs/{log.name}")
        simulated = data_tested.get("simulators", [])
        if not simulated:
            notes.append("Simulator scenarios were not run.")
        else:
            notes.append("Simulator images are synthetic and are separated from native captures.")
        for number, result in enumerate(simulated, 1):
            if not result.get("artifacts") or not simulator_root:
                continue
            folder = Path(result["artifacts"])
            if not folder.resolve().is_relative_to(simulator_root.resolve()):
                raise ValueError("simulator artifact path lies outside the test output root")
            for name in result.get("screenshots", []):
                if Path(name).name != name or not name.lower().endswith(".png"):
                    raise ValueError("unexpected simulator image name")
                keep(folder / name, f"simulator/{number:02d}/{name}")
    else:
        issues.append("Automated test results were not supplied.")
    versions = {}
    for phase, directory in (("before", before), ("after", after)):
        if directory is None:
            continue
        report = directory / "live.json"
        keep(report, f"live/{phase}/report.json")
        data = json.loads(report.read_text(encoding="utf-8"))
        versions[phase] = data
        for name in data["images"]:
            if not ID.fullmatch(Path(name).stem) or Path(name).name != name or Path(name).suffix not in IMAGES:
                raise ValueError("unexpected native image name")
            keep(directory / name, f"live/{phase}/screenshots/{name}")
        if not live_passed(data):
            issues.append(f"{phase.title()} native verification is incomplete or failed; see its report.")
        issues.extend(f"{phase.title()}: {issue}" for issue in data["issues"])
        issues.extend(f"{phase.title()} manual gameplay (unverified here): {item}"
                      for item in data.get("manual_gameplay", []))
    if versions:
        baseline, candidate = versions["before"], versions["after"]
        notes.append("Native images were taken by the game. Confirm the run token and pose badge, review layout and check for private details before sharing.")
        notes.extend(f"{phase.title()} source (declared deployment): {run['declared_revision']}"
                     for phase, run in versions.items())
        if baseline["suite"] != candidate["suite"] or baseline["client_build"] != candidate["client_build"]:
            issues.append("The before/after suite or client build differs. Verify the comparison context.")
        tested_source = data_tested.get("source", {}) if verification is not None else {}
        if tested_source and (tested_source.get("commit") != candidate["declared_revision"] or tested_source.get("dirty")):
            issues.append("The automated run and declared candidate deployment cannot be matched to one clean commit.")
        if baseline["declared_revision"] == candidate["declared_revision"]:
            issues.append("Both native runs declare the same source revision. Confirm that the comparison uses the intended builds.")
        if baseline.get("poses") != candidate.get("poses"):
            issues.append("Before/after native pose coverage differs.")
    else:
        issues.append("Native-client comparison was not supplied. If this is a significant visual change, it is pending.")
    if issues_file is not None:
        keep(issues_file, "review-notes.md")
        notes.append("Read review-notes.md for developer findings and remaining gameplay cases.")
    if sum(path.stat().st_size for path in files.values()) > MAX_BUNDLE:
        raise ValueError("review bundle exceeds 200 MiB; use a focused run or smaller capture set")
    out.parent.mkdir(parents=True, exist_ok=True)
    with ZipFile(out, "x", ZIP_DEFLATED) as archive:
        archive.writestr("START-HERE.md", "# TwichUI independent review\n\n" + "\n".join(f"- {line}" for line in notes) + "\n")
        archive.writestr("UNRESOLVED.md", "# Unresolved verification\n\n" +
                         ("\n".join(f"- {line}" for line in issues) or "No unresolved verification was recorded.") + "\n")
        for name, path in files.items():
            archive.write(path, name)
    return out


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    watch = commands.add_parser("capture", help="collect a user-started native sweep automatically")
    watch.add_argument("--wow", type=Path, required=True)
    watch.add_argument("--out", type=Path, required=True)
    watch.add_argument("--suite", default="settings")
    watch.add_argument("--revision", default="HEAD", help="revision of the deployed addon being observed")
    watch.add_argument("--timeout", type=int, default=600)
    pack = commands.add_parser("bundle", help="assemble a local, private ZIP for independent review")
    for argument in ("--out", "--tests", "--before", "--after", "--issues"):
        pack.add_argument(argument, type=Path, required=argument == "--out")
    args = parser.parse_args()
    try:
        if args.command == "capture":
            return capture(args.wow, args.out, args.suite, args.revision, args.timeout)
        print(bundle(args.out, args.tests, args.before, args.after, args.issues, ROOT / "test-output"))
        return 0
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"review evidence: {error}\n")


if __name__ == "__main__":
    raise SystemExit(main())
