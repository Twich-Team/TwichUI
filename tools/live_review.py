#!/usr/bin/env python3
"""Run focused TwichUI verification and package an owner-started native UI review."""
import argparse
from datetime import datetime
import hashlib
from io import BytesIO
import json
from pathlib import Path
import re
from shutil import copy2
import subprocess
import time
from zipfile import ZIP_DEFLATED, ZipFile

from deploy_dev import has_client_executable

ROOT = Path(__file__).resolve().parents[1]
IMAGE_SUFFIXES = {".png", ".jpg", ".jpeg", ".tga"}
NATIVE_REPORT = "Native report.txt"
OFFLINE_LOG = "Regression results.txt"
RUNNER_REPORT = "Runner report.json"
MAX_REPORT_BYTES = 1_024_000
MAX_REPORTS = 4
SCRATCH_ROOT = re.compile(r"\s*(TwichUITestLabEvidenceDB|TwichUITestLabPassiveDB)\s*=\s*\{(.*)\}\s*", re.DOTALL)
SCRATCH_SCHEMA = re.compile(r'\["schema"\]\s*=\s*([12])(?:\s*,|(?=\s*$))')
SCRATCH_FIELD = re.compile(r'\s*\["(schema|finishedAt|suite|reportHex)"\]\s*=\s*(\d{1,12}|"[\w,.-]*")\s*(?:,|$)', re.ASCII)
SCRATCH_LIST = re.compile(r'\s*,?\s*\["reports"\]\s*=\s*\{(.*)\}\s*,?\s*', re.DOTALL)
SCRATCH_ROW = re.compile(r'\s*(?:\[[1-4]\]\s*=\s*)?\{([^{}]*)\}\s*(?:,|$)')
CAPTURE_POSE = re.compile(r'\bcapture\.pose\.(\d{2,3})=([A-Za-z0-9-]+(?: [A-Za-z0-9-]+)*)(?=\s|$)')
CAPTURE_EPOCH = re.compile(r'\bcapture\.epoch\.\d{2,3}=(\d{1,12})\b')
DESIGN_EPOCH = re.compile(r'\bcapture\.epoch\.(\d{2,3})=(\d{1,12})\b')
LIVING_HIGHLIGHTS = "living-highlights"
DESIGN_SUITES = ("design-studio", "visual-modernization", "migration-review")
NATIVE_DESIGN_SUITES = (*DESIGN_SUITES, LIVING_HIGHLIGHTS)
WOW_SCREENSHOT = re.compile(r'WoWScrnShot_(\d{6}_\d{6})(?:_\d+)?$', re.IGNORECASE)


def image_files(folder):
    if not folder.is_dir():
        return []
    return [p for p in folder.iterdir() if p.is_file() and not p.is_symlink() and p.suffix.lower() in IMAGE_SUFFIXES]


def numbered(paths):
    """Sort "NN-name" captures by number: by name, 100 would fall between 10 and 11."""
    def key(path):
        prefix = path.name.split("-", 1)[0]
        return (int(prefix) if prefix.isdecimal() else -1, path.name)
    return sorted(paths, key=key)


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


def design_suite(report):
    run = re.search(r"^run: ([a-z-]+)(?:[ |]|$)", report, re.MULTILINE)
    return run[1] if run and run[1] in NATIVE_DESIGN_SUITES else None


def native_design_report(report):
    suite = design_suite(report)
    # The first deployed Living Highlights suite identifies itself by its
    # dedicated runner suite and fixture fact. It predates evidence.kind.
    if suite == LIVING_HIGHLIGHTS:
        return report_facts(report).get("capture.fixture", [""])[0].startswith(
            "Native client, synthetic claims on production-rendered")
    return bool(suite and "evidence.kind=native-client-screenshot" in report)


def design_report_matches(report, captures, expected):
    """Use each acknowledged epoch, not just a run's finish time or file count."""
    poses = CAPTURE_POSE.findall(report)
    epochs = DESIGN_EPOCH.findall(report)
    if (not isinstance(expected, int) or len(captures) != expected or len(poses) != expected
            or len(epochs) != expected or not native_design_report(report) or "ended: complete" not in report):
        return False
    pose_indices = [int(i) for i, _ in poses]
    by_index = {int(i): int(epoch) for i, epoch in epochs}
    if sorted(pose_indices) != list(range(1, expected + 1)) or sorted(by_index) != sorted(pose_indices):
        return False
    last = 0
    for i, (mtime, original, _) in enumerate(captures, 1):
        epoch = by_index[i]
        # WoW names screenshots with local wall time. The file can be completed in
        # the following second; compare the acknowledged request and filename as well.
        match = WOW_SCREENSHOT.fullmatch(Path(original).stem)
        if match:
            try:
                named = int(datetime.strptime(match[1], "%m%d%y_%H%M%S").timestamp())
            except ValueError:
                return False
            if not epoch <= named <= epoch + 1:
                return False
        if epoch <= last or not epoch * 1_000_000_000 <= mtime < (epoch + 2) * 1_000_000_000:
            return False
        last = epoch
    return True


def archived_design_captures(out):
    captures = []
    for i, path in enumerate(numbered(image_files(out / "Native screenshots")), 1):
        prefix = f"{i:02d}-"
        if not path.name.startswith(prefix) or not path.stat().st_size:
            return []
        captures.append((path.stat().st_mtime_ns, path.name[len(prefix):], path))
    return captures


def collect_design(wow, out, record, quiet, suite="design-studio"):
    expected = record.get("expected")
    archived = archived_design_captures(out)
    candidates = []
    for path in image_files(wow / "Screenshots"):
        sig = identity(path)
        if sig[0] >= record["at_ns"] and sig != record["before"].get(path.name) and sig[1] > 0:
            candidates.append((sig[0], path.name, path))
    candidates.sort()
    reports = set()
    for filename in ("TwichUI_TestLab.lua", "TwichUI_TestLab.lua.bak"):
        for path in (wow / "WTF" / "Account").glob(f"*/SavedVariables/{filename}"):
            reports.update(decode_reports(path, record["at_ns"] // 1_000_000_000, suite))
    # Once all expected files have been copied, retain that immutable sequence for
    # the next collection even if another sweep or unrelated screenshots now exist.
    captures = archived if len(archived) == expected else candidates
    report = None
    for finish, candidate_report in sorted(reports):
        first = min(map(int, CAPTURE_EPOCH.findall(candidate_report)), default=finish)
        subset = captures if len(archived) == expected else [
            row for row in candidates if first * 1_000_000_000 <= row[0] < (finish + 1) * 1_000_000_000]
        if design_report_matches(candidate_report, subset, expected):
            captures, report = subset, candidate_report
    # Previously paired diagnostics may outlive the bounded SavedVariables history.
    previous = out / NATIVE_REPORT
    if report is None and previous.is_file():
        candidate_report = previous.read_text(encoding="utf-8")
        if design_report_matches(candidate_report, captures, expected):
            report = candidate_report
    if report:
        previous.write_text(report, encoding="utf-8")
    poses = dict((int(i), name) for i, name in CAPTURE_POSE.findall(report or ""))
    rows = []
    for number, (_, original, source) in enumerate(captures, 1):
        images = out / "Native screenshots"
        images.mkdir(exist_ok=True)
        dest = images / f"{number:02d}-{original}"
        if source != dest and not dest.exists():
            copy2(source, dest)
        if identity(dest) != identity(source):
            raise ValueError(f"Previously copied screenshot changed: {dest.name}")
        pose = f" · {poses[number]}" if report else ""
        rows.append(f"- [{dest.name}](Native%20screenshots/{dest.name}){pose}")
    if len(image_files(out / "Native screenshots")) != len(rows):
        raise ValueError("Capture folder has extra files; use a fresh run folder for a different screenshot sequence")
    count = f"{len(rows)} native screenshot file(s); expected {expected}"
    status = ("Native Test Lab report matched to every capture epoch." if report else
              "Matching native report pending. Use /reload or log out after the in-game completion notice, then run collect again against this same folder. Existing captures are retained.")
    (out / "Capture index.md").write_text(f"# Native screenshot collection\n\n{count}. {status}\n\n"
                                           + "\n".join(rows) + "\n", encoding="utf-8")
    if not quiet:
        print(f"{count}. {status}")
    return len(rows), report is not None


def collect(wow, out, suite=None, quiet=False):
    record = json.loads((out / "capture-start.json").read_text(encoding="utf-8"))
    if suite in NATIVE_DESIGN_SUITES:
        return collect_design(wow, out, record, quiet, suite)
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


def report_facts(report):
    facts = {}
    for line in report.splitlines():
        if line.startswith("facts: "):
            raw = line[7:]
            matches = list(re.finditer(r"(?:^| )([\w.\-]+)=", raw))
            for j, match in enumerate(matches):
                end = matches[j + 1].start() if j + 1 < len(matches) else len(raw)
                facts.setdefault(match[1], []).append(raw[match.end():end].strip())
    return facts


def settings_contact_sheets(index, originals, facts):
    """Produce small, named workspace sheets from the paired native originals."""
    try:
        from PIL import Image, ImageDraw, ImageFont, UnidentifiedImageError
    except ImportError:
        return [], "Contact sheets require Pillow (provided by package_design_review.py's script environment)."

    groups = {}
    for row, original in zip(index, originals):
        category = row.get("category", "settings-other")
        if not re.fullmatch(r"settings(?:center|-[a-z]+)", category):
            category = "settings-other"
        groups.setdefault(category, []).append((row, original))

    def numeric(key):
        return float(facts.get(key, [""])[0])

    def preview(image, row):
        # Native frame rects are expressed in the frame's own units; convert
        # through the measured UIParent dimensions. Keep overlays and selected
        # samples in full-screen thumbnails because they may extend outside.
        if any(part in row["pose"] for part in ("font-browser", "color-picker", "healer-selection", "healer-docked", "search-", "sharing-scope", "reminders-guided-rules", "reminders-grouped-rules", "reminders-collection", "reminders-placement", "food-appearance-selector", "fishing-assistance", "theme-texture-browser")):
            return image, "Full screen"
        key = f"p{row['number']:02d}"
        try:
            x, y, w, h = map(float, facts[key + ".bounds"][0].split(","))
            relative = numeric(key + ".scale") / numeric("effective.scale")
            sx, sy = image.width / numeric("ui.width"), image.height / numeric("ui.height")
            left, right = round(x * relative * sx), round((x + w) * relative * sx)
            top, bottom = image.height - round((y + h) * relative * sy), image.height - round(y * relative * sy)
            if 0 <= left < right <= image.width and 0 <= top < bottom <= image.height:
                return image.crop((left, top, right, bottom)), "Window crop"
        except (KeyError, ValueError, ZeroDivisionError, IndexError, OverflowError):
            pass
        return image, "Full screen"

    sheets = []
    title_font = ImageFont.load_default(size=22)
    label_font = ImageFont.load_default(size=16)
    tile_w, tile_h, gap = 720, 440, 16
    for category, rows in groups.items():
        for start in range(0, len(rows), 8):
            batch = rows[start:start + 8]
            sheet = Image.new("RGB", (2 * tile_w + 3 * gap, 56 + ((len(batch) + 1) // 2) * (tile_h + gap)), "#171819")
            draw = ImageDraw.Draw(sheet)
            draw.text((gap, 13), f"{category.replace('-', ' ').title()}  ·  {start + 1}–{start + len(batch)} of {len(rows)}", font=title_font, fill="#eadabb")
            for i, (row, original) in enumerate(batch):
                x, y = gap + (i % 2) * (tile_w + gap), 48 + (i // 2) * (tile_h + gap)
                draw.rectangle((x, y, x + tile_w, y + tile_h), fill="#222426")
                try:
                    with Image.open(original) as source:
                        thumb, mode = preview(source.convert("RGB"), row)
                        thumb.thumbnail((tile_w - 12, tile_h - 51), Image.Resampling.LANCZOS)
                        sheet.paste(thumb, (x + (tile_w - thumb.width) // 2, y + 5 + (tile_h - 51 - thumb.height) // 2))
                except (UnidentifiedImageError, OSError):
                    return [], "Contact sheets could not be rendered from these original image files. See the full visual index."
                draw.text((x + 8, y + tile_h - 43), f"{row['number']:02d} · {row['pose']}", font=label_font, fill="#f0e6d2")
                draw.text((x + 8, y + tile_h - 22), f"{mode} · {row.get('origin', 'origin unavailable')}", font=label_font, fill="#b3b0a7")
            buffer = BytesIO()
            sheet.save(buffer, format="JPEG", quality=88, subsampling=0, optimize=True)
            sheets.append((f"Contact sheets/{category}-{start // 8 + 1:02d}.jpg", buffer.getvalue()))
    return sheets, None


def design_bundle(run, output, pending=False, quiet=False, image_transform=None, directory=False):
    """Write the collector's Design Studio evidence and machine-readable visual index."""
    report_path = run / NATIVE_REPORT
    report = report_path.read_text(encoding="utf-8") if report_path.is_file() else ""
    marker = json.loads((run / "capture-start.json").read_text()) if (run / "capture-start.json").is_file() else {}
    expected = marker.get("expected")
    timestamps_match = design_report_matches(report, archived_design_captures(run), expected)
    if not timestamps_match:
        report = ""  # A stale or unrelated report must never accompany a different native run.
    captures = {int(i): name for i, name in CAPTURE_POSE.findall(report)}
    facts = report_facts(report)
    images = numbered(image_files(run / "Native screenshots"))
    collector_index = (run / "Capture index.md").read_text(encoding="utf-8") if (run / "Capture index.md").is_file() else ""
    epochs = list(map(int, CAPTURE_EPOCH.findall(report)))
    paired = (isinstance(expected, int) and expected > 0 and (expected == 26 or facts.get("capture.expected") == [str(expected)]) and len(images) == expected and len(captures) == expected
              and len(epochs) == expected and len(set(epochs)) == expected
              and set(captures) == set(range(1, expected + 1))
              and native_design_report(report) and "ended: complete" in report
              and all(f"{image.name}) · {captures[number]}" in collector_index for number, image in enumerate(images, 1)))
    if not paired and not pending:
        raise ValueError("Design review needs the marked native captures and completed matching Test Lab report; use --pending-native for incomplete evidence")
    settings_review = facts.get("capture.selection") in (["settingscenter"], ["settingsall"], ["settingsreview"], ["settingspolish"], ["settingsexperience"], ["settingsclean"], ["settingseditors"], ["foresight"], ["combatsettings"], ["economysettings"], ["adventuresettings"], ["acceptance"], ["finishing"])
    # Never silently relabel incomplete or unpaired screenshots as named poses.
    index = []
    payloads = []
    for number, img in enumerate(images, 1):
        label = captures[number] if paired else "unpaired"
        row = {"number": number, "pose": label, "file": f"Native screenshots/{number:02d}-{label}{img.suffix.lower()}", "original": img.name}
        metrics = facts.get(f"p{number:02d}.metrics", []) if paired else []
        fields = facts.get("metrics.fields", [""])[0].split(",")
        if len(metrics) == 1:
            values = metrics[0].split(",")
            if len(values) == len(fields) and all(value.isdecimal() for value in values):
                row["metrics"] = dict(zip(fields, map(int, values)))
        if paired:
            for key in ("category", "origin", "feature.readiness", "workshop.data"):
                value = facts.get(f"p{number:02d}.{key}", [])
                if len(value) == 1:
                    row[key] = value[0]
            if settings_review and re.fullmatch(r"settings(?:center|-[a-z]+)", row.get("category", "")):
                row["file"] = f"Native screenshots/{row['category']}/{number:02d}-{label}{img.suffix.lower()}"
            for phase in ("prepare", "settle"):
                entries = facts.get(f"p{number:02d}.{phase}", [])
                if len(entries) == 1:
                    values = entries[0].split(",")
                    if (len(values) == 5 and values[0] in ("stable", "timeout", "closed")
                            and re.fullmatch(r"\d+(?:\.\d+)?", values[1])
                            and all(value.isdecimal() for value in values[2:])):
                        row[phase] = {"status": values[0], "elapsed_ms": float(values[1]),
                                      "frames": int(values[2]), "changes": int(values[3]), "stable_frames": int(values[4])}
            if facts.get(f"p{number:02d}.state.changed") == ["true"]:
                row["state_changed_after_settle"] = True
        if image_transform:
            rendered, metadata = image_transform(img)
            row["file"] = f"Native screenshots/{number:02d}-{label}{rendered.suffix.lower()}"
            row["image"] = metadata
            payloads.append(rendered)
        else:
            payloads.append(img)
        index.append(row)
    image_note = ("Screenshots are high-quality review copies; per-image source and review dimensions are in Diagnostics.json. Native display diagnostics retain their original values. Original screenshots remain in the game Screenshots folder."
                  if image_transform else "Full-resolution original bytes are retained.")
    title = "TwichUI V2.5 Settings Center visual review" if settings_review else "TwichUI production visual review" if facts.get("capture.surface") else "Design Studio visual review"
    if design_suite(report) == LIVING_HIGHLIGHTS:
        title = "TwichUI 2.10 Living Highlights native review"
    status = "Native captures paired with acknowledged poses; owner visual review pending." if paired else "Native capture incomplete or pending; no visual verdict."
    focused_migration = facts.get("capture.selection") in (["stabilization"], ["qualification"], ["tooltip"])
    input_note = ("Reminders tooltip evidence requires a guided native pointer sample. Capture origins identify synthetic fixtures and owner data. "
                  "Native screenshots of owner data or synthetic review states do not establish live gameplay outcomes." if focused_migration else
                  "Hover/press poses are addon-owned visual-handler states; physical input and visual approval remain manual.")
    if design_suite(report) == LIVING_HIGHLIGHTS:
        input_note = "These native images show fixture conditions on the production renderer. Live gameplay footage is separate."
    requested = facts.get("capture.requested", [str(expected or 26)])[0]
    coverage = "\n".join(f"- {key.removeprefix('coverage.')} · {', '.join(values)}" for key, values in sorted(facts.items()) if key.startswith("coverage."))
    coverage_note = "\n\n## Pose coverage\n\n" + coverage if (focused_migration or settings_review) and coverage else ""
    sheets, sheet_note = settings_contact_sheets(index, images, facts) if settings_review and paired and not directory else ([], None)
    visual_rows = []
    if sheets:
        visual_rows.append("## Contact sheets\n")
        for path, _ in sheets:
            visual_rows.append(f"- [{Path(path).stem}]({path.replace(' ', '%20')})")
    elif sheet_note:
        visual_rows.append(sheet_note + "\n")
    seen_category = None
    for row in index:
        category = row.get("category", "Other")
        if settings_review and seen_category != category:
            visual_rows.append(f"\n## {category.replace('-', ' ').title()}\n")
            seen_category = category
        visual_rows.append(f"- {row['number']:02d} · {row['pose']} · [{row['original']}]({row['file'].replace(' ', '%20')})")
    diagnostics = "diagnostics/" if directory else ""
    start_name = "START-HERE.md" if directory else "Start Here.md"
    run_summary = next((line for line in report.splitlines() if line.startswith("run: ")), "Native runner result pending.")
    guidance = ("Read the [visual index](Visual%20index.md), [verification report](diagnostics/Verification%20report.md), "
                "and [manifest](manifest.json). " if directory else "Read Visual index.md and Diagnostics.json. ")
    entries = {
        start_name: "# " + title + "\n\n" + status + "\n\n" + guidance + image_note + " " + input_note + "\n",
        diagnostics + "Diagnostics.json": json.dumps({"schema": 1, "evidence": "native-paired" if paired else "pending-or-unpaired",
            "expected": expected, "facts": facts, "poses": index, "contact_sheets": [path for path, _ in sheets]}, indent=2),
        "Visual index.md": "# Visual index\n\n" + status + "\n\n" + "\n".join(visual_rows) + "\n",
        diagnostics + "Verification report.md": ("# Verification\n\n" + status + f"\n\nCaptures: {len(images)}/{requested}.\n\n{run_summary}\n\n"
            "The native report records diagnostics and errors. No simulator screenshots are counted." + coverage_note + "\n"),
    }
    entries.update(sheets)
    for name in (OFFLINE_LOG, RUNNER_REPORT, "Run Status.md"):
        path = run / name
        if path.is_file() and not path.is_symlink():
            entries[diagnostics + name] = path
    if report:
        entries[diagnostics + NATIVE_REPORT] = report_path
    entries.update((row["file"], img) for row, img in zip(index, payloads))
    if (run / "Capture index.md").is_file():
        if directory:
            for row in index:
                collector_index = collector_index.replace(f"(Native%20screenshots/{row['original']})",
                                                          f"(../{row['file'].replace(' ', '%20')})")
            entries[diagnostics + "Collector index.md"] = collector_index
        else:
            entries["Collector index.md"] = run / "Capture index.md"
    if directory:
        output.mkdir(parents=True)
        for name, value in entries.items():
            destination = output / name
            destination.parent.mkdir(parents=True, exist_ok=True)
            if isinstance(value, Path):
                copy2(value, destination)
            else:
                destination.write_bytes(value.encode("utf-8") if isinstance(value, str) else value)
    else:
        output.parent.mkdir(parents=True, exist_ok=True)
        with ZipFile(output, "x", ZIP_DEFLATED, strict_timestamps=False) as archive:
            for name, value in entries.items():
                if isinstance(value, Path):
                    archive.write(value, name)
                else:
                    archive.writestr(name, value)
    if not quiet:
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
    design = commands.add_parser("design-bundle")
    design.add_argument("--run", type=Path, required=True)
    design.add_argument("--out", type=Path, required=True)
    design.add_argument("--pending-native", action="store_true")
    pack = commands.add_parser("bundle")
    for flag in ("before", "after", "results", "issues", "out"):
        pack.add_argument("--" + flag, type=Path, required=True)
    pack.add_argument("--pending-native", action="store_true", help="label a candidate packet awaiting a native after sweep")
    args = parser.parse_args()
    if args.mode == "verify":
        return verify(args.out, args.group, args.tier, args.with_group)
    if args.mode == "design-bundle":
        design_bundle(args.run, args.out, args.pending_native)
        return 0
    if args.mode == "bundle":
        bundle(args.before, args.after, args.results, args.issues, args.out, args.pending_native)
        return 0
    wow, out = args.wow.resolve(), args.out.resolve()
    if out.is_relative_to(wow) or not has_client_executable(wow):
        parser.error("--wow must contain the game executable and --out must be outside the installation")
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
