#!/usr/bin/env python3
"""Run focused TwichUI verification and package an owner-started native UI review."""
import argparse
import hashlib
import json
from pathlib import Path
import re
from shutil import copy2
import subprocess
import time
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parents[1]
IMAGE_SUFFIXES = {".png", ".jpg", ".jpeg", ".tga"}
NATIVE_REPORT = "Native report.txt"
OFFLINE_LOG = "Regression results.txt"
RUNNER_REPORT = "Runner report.json"
MAX_REPORT_BYTES = 64_000
MAX_REPORTS = 4
SCRATCH_ROOT = re.compile(r"\s*(TwichUITestLabEvidenceDB|TwichUITestLabPassiveDB)\s*=\s*\{(.*)\}\s*", re.DOTALL)
SCRATCH_SCHEMA = re.compile(r'\["schema"\]\s*=\s*([12])(?:\s*,|(?=\s*$))')
SCRATCH_FIELD = re.compile(r'\s*\["(schema|finishedAt|suite|reportHex)"\]\s*=\s*(\d{1,12}|"[\w,.-]*")\s*(?:,|$)', re.ASCII)
SCRATCH_LIST = re.compile(r'\s*,?\s*\["reports"\]\s*=\s*\{(.*)\}\s*,?\s*', re.DOTALL)
SCRATCH_ROW = re.compile(r'\s*(?:\[[1-4]\]\s*=\s*)?\{([^{}]*)\}\s*(?:,|$)')
CAPTURE_POSE = re.compile(r'\bcapture\.pose\.(\d{2})=([a-z0-9-]+)\b')
CAPTURE_EPOCH = re.compile(r'\bcapture\.epoch\.\d{2}=(\d{1,12})\b')


def image_files(folder):
    if not folder.is_dir():
        return []
    return [p for p in folder.iterdir() if p.is_file() and not p.is_symlink() and p.suffix.lower() in IMAGE_SUFFIXES]


def identity(path):
    s = path.stat()
    return [s.st_mtime_ns, s.st_size]


def mark(wow, out, expected):
    out.mkdir(parents=True, exist_ok=True)
    record = {"at_ns": time.time_ns(), "expected": expected,
              "before": {p.name: identity(p) for p in image_files(wow / "Screenshots")}}
    with (out / "capture-start.json").open("x", encoding="utf-8") as stream:
        json.dump(record, stream, indent=2)
    print(f"Ready for the player to start the Test Lab. Run marker: {out / 'capture-start.json'}")


def _report_fields(body, legacy=False):
    fields = {}
    pos = 0
    until = len(body.rstrip())
    while pos < until:
        match = SCRATCH_FIELD.match(body, pos)
        if not match or match[1] in fields:
            return {}
        fields[match[1]] = match[2]
        pos = match.end()
    required = {"finishedAt", "suite", "reportHex"}
    if legacy:
        required.add("schema")
    return fields if fields.keys() == required else {}


def _decode_row(body, started, suite, legacy=False):
    fields = _report_fields(body, legacy)
    finish = fields.get("finishedAt", "")
    group = re.fullmatch(r'"([\w,.-]{0,100})"', fields.get("suite", ""), re.ASCII)
    payload = re.fullmatch(r'"([a-f0-9]+)"', fields.get("reportHex", ""))
    if not (finish.isascii() and finish.isdecimal() and group and payload):
        return None
    finished = int(finish)
    if finished < started or (suite and suite not in group[1].split(",")):
        return None
    if len(payload[1]) > MAX_REPORT_BYTES * 2:
        return None
    try:
        report = bytes.fromhex(payload[1]).decode("utf-8")
    except (ValueError, UnicodeError):
        return None
    if len(report.encode()) > MAX_REPORT_BYTES or not report.startswith("TWICHUI-TESTLAB REPORT "):
        return None
    return finished, report


def decode_reports(path, started, suite, variable="TwichUITestLabEvidenceDB"):
    """Read only the scratch addon's fixed, bounded fields. Never execute SavedVariables."""
    if path.is_symlink() or not path.is_file() or path.stat().st_size > MAX_REPORT_BYTES * 2 * MAX_REPORTS + 4096:
        return []
    raw = path.read_text(encoding="utf-8-sig", errors="replace")
    # WoW annotates the numeric indices of serialized arrays with these comments.
    raw = re.sub(r"-- \[[1-4]\][ \t]*(?=\r?$)", "", raw, flags=re.MULTILINE)
    root = SCRATCH_ROOT.fullmatch(raw)
    if not root or root[1] != variable:
        return []
    body = root[2]
    schema = SCRATCH_SCHEMA.search(body)
    if not schema:
        return []
    if schema[1] == "1":
        parsed = _decode_row(body, started, suite, legacy=True)
        return [parsed] if parsed else []
    records = SCRATCH_LIST.fullmatch(body[:schema.start()] + body[schema.end():])
    if not records:
        return []
    body, pos, entries = records[1], 0, []
    until = len(body.rstrip())
    for _ in range(MAX_REPORTS):
        if pos >= until:
            break
        row = SCRATCH_ROW.match(body, pos)
        if not row:
            return []
        parsed = _decode_row(row[1], started, suite)
        if parsed:
            entries.append(parsed)
        pos = row.end()
    return entries if pos >= until else []


def decode_report(path, started, suite):
    return max(decode_reports(path, started, suite), key=lambda item: item[0], default=None)


def collect_passive(wow, out):
    """Archive normal SavedVariables flushes. No screenshot, game control or gameplay DB reads."""
    account = wow / "WTF" / "Account"
    written = 0
    for pattern in ("TwichUI_TestLabPassive.lua", "TwichUI_TestLabPassive.lua.bak"):
        for path in account.glob(f"*/SavedVariables/{pattern}"):
            for finished, report in decode_reports(path, 0, "navigation-passive", "TwichUITestLabPassiveDB"):
                digest = hashlib.sha256(report.encode()).hexdigest()[:16]
                dest = out / f"Navigation {finished}-{digest}.txt"
                out.mkdir(parents=True, exist_ok=True)
                try:
                    with dest.open("x", encoding="utf-8") as file:
                        file.write(report + "\n")
                    written += 1
                except FileExistsError:
                    pass
    return written


def collect(wow, out, suite=None, quiet=False):
    record = json.loads((out / "capture-start.json").read_text(encoding="utf-8"))
    reports = []
    account = wow / "WTF" / "Account"
    for filename in ("TwichUI_TestLab.lua", "TwichUI_TestLab.lua.bak"):
        for path in account.glob(f"*/SavedVariables/{filename}"):
            parsed = decode_report(path, record["at_ns"] // 1_000_000_000, suite)
            if parsed:
                reports.append(parsed)
    finished, report = max(reports, key=lambda item: item[0], default=(None, None))
    if report:
        (out / NATIVE_REPORT).write_text(report, encoding="utf-8")
    first_capture = min(map(int, CAPTURE_EPOCH.findall(report or "")), default=None)
    start_ns = max(record["at_ns"], first_capture * 1_000_000_000 if first_capture is not None else 0)
    end_ns = (finished + 1) * 1_000_000_000 if finished is not None else None
    candidates = []
    for path in image_files(wow / "Screenshots"):
        signature = identity(path)
        if (signature[0] >= start_ns and (end_ns is None or signature[0] < end_ns)
                and signature != record["before"].get(path.name) and signature[1] > 0):
            candidates.append((signature[0], path.name, path))
    capture_poses = {int(index): label for index, label in CAPTURE_POSE.findall(report or "")}
    paired = len(candidates) == record.get("expected") and set(capture_poses) == set(range(1, len(candidates) + 1))
    images = out / "Native screenshots"
    rows = []
    if candidates:
        images.mkdir(exist_ok=True)
        for number, (_, original, path) in enumerate(sorted(candidates), 1):
            dest = images / f"{number:02d}-{original}"
            if not dest.exists() or identity(dest) != identity(path):
                copy2(path, dest)
            pose = f" · {capture_poses[number]}" if paired else ""
            rows.append(f"- [{dest.name}](Native%20screenshots/{dest.name}){pose}")
    has_report = report is not None
    expected = record.get("expected")
    count = f"{len(rows)} native screenshot file(s)"
    if expected is not None:
        count += f"; expected {expected}"
    status = "Native Test Lab report collected." if has_report else "Native report pending normal client logout or reload."
    (out / "Capture index.md").write_text(
        f"# Native screenshot collection\n\n{count}. {status}\n\n"
        "Read the pose badge to verify each image. Manual screenshots and interrupted runs can change the count.\n\n"
        + "\n".join(rows) + "\n", encoding="utf-8")
    if not quiet:
        print(f"{count}. {status}")
    return len(rows), has_report


def wait_for_run(wow, out, suite, seconds):
    expected = json.loads((out / "capture-start.json").read_text(encoding="utf-8"))["expected"]
    deadline = time.monotonic() + seconds
    while True:
        count, report = collect(wow, out, suite, quiet=True)
        complete = count == expected if expected is not None else count > 0
        if complete and report:
            print(f"Collected {count} native captures and the matching Test Lab report.")
            return True
        remaining = deadline - time.monotonic()
        if remaining <= 0 or expected is not None and count > expected:
            print(f"Collection incomplete. Retained {count} captures. See {out / 'Capture index.md'}.")
            return False
        time.sleep(min(5, remaining))


def verify(out, group, tier, extra_groups):
    out.mkdir(parents=True, exist_ok=True)
    command = ["./tests/run.sh", tier, group]
    for extra in extra_groups:
        command.extend(("--with-group", extra))
    artifacts = None
    with (out / OFFLINE_LOG).open("x", encoding="utf-8") as log:
        log.write("$ " + " ".join(command) + "\n")
        with subprocess.Popen(command, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                              text=True, errors="replace") as process:
            for line in process.stdout:
                print(line, end="", flush=True)
                log.write(line)
                if line.startswith("artifacts: "):
                    candidate = Path(line.partition(": ")[2].strip()).resolve()
                    if candidate.is_relative_to(ROOT / "test-output" / "verification"):
                        artifacts = candidate
        result = process.returncode
    if artifacts:
        report = artifacts / "report.json"
        if report.is_file():
            copy2(report, out / RUNNER_REPORT)
            for number, job in enumerate(json.loads(report.read_text()).get("simulators", []), 1):
                if not job.get("artifacts"):
                    continue
                source = Path(job["artifacts"]).resolve()
                if not source.is_relative_to(ROOT / "test-output"):
                    continue
                label = re.sub(r"[^a-zA-Z0-9_-]", "_", job["script"])
                destination = out / "Simulator screenshots" / f"{number:02d}-{label}"
                by_name = {p.name: p for p in image_files(source)}
                for name in job.get("screenshots", []):
                    if name in by_name:
                        destination.mkdir(parents=True, exist_ok=True)
                        copy2(by_name[name], destination / name)
    return result


def bundle(before, after, results, issues, output, pending_native=False):
    before_images = image_files(before / "Native screenshots")
    after_images = image_files(after / "Native screenshots")
    if not before_images or not after_images and not pending_native:
        raise ValueError("before and after runs must each contain native screenshots")
    if not (results / OFFLINE_LOG).is_file() or not issues.is_file():
        raise ValueError("regression results and the unresolved-issues file are mandatory")
    output.parent.mkdir(parents=True, exist_ok=True)
    with ZipFile(output, "x", ZIP_DEFLATED) as archive:
        native_status = ("Before contains native Forever baseline captures. Candidate native screenshots are pending. "
                         if not after_images else "Before and After contain native Forever captures. Match the pose badges for comparison. ")
        archive.writestr("Start Here.md", "# TwichUI independent visual review\n\n" + native_status +
                         "Use the per-run capture indexes and Test Lab reports for client evidence. "
                         "Regression Results records offline checks and any selected simulator suites. "
                         "Unresolved Issues lists checks requiring further evidence or manual gameplay.\n")
        for label, directory, images in (("Before", before, before_images), ("After", after, after_images)):
            for img in sorted(images):
                archive.write(img, f"{label}/Native screenshots/{img.name}")
            for name in ("Capture index.md", NATIVE_REPORT, "Run Status.md"):
                path = directory / name
                if path.is_file() and not path.is_symlink():
                    archive.write(path, f"{label}/{name}")
        for name in (OFFLINE_LOG, RUNNER_REPORT):
            path = results / name
            if path.is_file() and not path.is_symlink():
                archive.write(path, f"Regression Results/{name}")
        simulator = results / "Simulator screenshots"
        if simulator.is_dir():
            for catalog in sorted(simulator.iterdir()):
                if catalog.is_dir() and not catalog.is_symlink():
                    for img in sorted(image_files(catalog)):
                        archive.write(img, f"Regression Results/Simulator screenshots/{catalog.name}/{img.name}")
        archive.write(issues, "Unresolved Issues.md")
    print(f"Wrote {output}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="mode", required=True)
    for mode in ("mark", "collect", "passive"):
        cmd = commands.add_parser(mode)
        cmd.add_argument("--wow", type=Path, required=True, help="Forever product folder")
        cmd.add_argument("--out", type=Path, required=True, help="local evidence directory outside WoW")
        if mode == "mark":
            cmd.add_argument("--expected", type=int, help="expected number of native poses")
        elif mode == "collect":
            cmd.add_argument("--suite", help="only collect a report for this Test Lab suite")
            cmd.add_argument("--wait-seconds", type=int, help="wait locally for the marked captures and saved report")
    run = commands.add_parser("verify")
    run.add_argument("group")
    run.add_argument("--tier", choices=("development", "feature", "integration"), default="feature")
    run.add_argument("--with-group", action="append", default=[])
    run.add_argument("--out", type=Path, required=True)
    pack = commands.add_parser("bundle")
    for flag in ("before", "after", "results", "issues", "out"):
        pack.add_argument("--" + flag, type=Path, required=True)
    pack.add_argument("--pending-native", action="store_true", help="label a candidate packet awaiting a native after sweep")
    args = parser.parse_args()
    if args.mode == "verify":
        return verify(args.out, args.group, args.tier, args.with_group)
    if args.mode == "bundle":
        bundle(args.before, args.after, args.results, args.issues, args.out, args.pending_native)
        return 0
    wow, out = args.wow.resolve(), args.out.resolve()
    if out.is_relative_to(wow) or not (wow / "Wow.exe").is_file():
        parser.error("--wow must contain Wow.exe and --out must be outside the installation")
    if args.mode == "mark":
        mark(wow, out, args.expected)
    elif args.mode == "passive":
        print(f"Collected {collect_passive(wow, out)} new passive reports.")
    elif args.wait_seconds is not None:
        if args.wait_seconds < 1:
            parser.error("--wait-seconds must be positive")
        return 0 if wait_for_run(wow, out, args.suite, args.wait_seconds) else 1
    else:
        collect(wow, out, args.suite)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
