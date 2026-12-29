#!/usr/bin/env -S uv run --script
# /// script
# dependencies = ["Pillow==13.0.0"]
# ///
"""Export the most recent saved native Design Studio review without a pre-run marker."""

import argparse
from contextlib import redirect_stderr, redirect_stdout
from dataclasses import dataclass
from datetime import datetime, timezone
import hashlib
from io import BytesIO, StringIO
import json
import os
import re
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
from zipfile import BadZipFile, ZipFile

import diagnostics_export as observatory
import live_review as review
from deploy_dev import MAC_WOW_ROOT, has_client_executable

DEFAULT_WOW = (MAC_WOW_ROOT if sys.platform == "darwin"
               else Path("/mnt/c/Program Files (x86)/World of Warcraft")) / "_forever_"
DEFAULT_OUTPUT = review.ROOT / "test-output/design-system"
BUILD_REVISION = r"[a-fA-F0-9]{7,64}(?:-dirty)?(?:-highlights-[a-fA-F0-9]{12})?"
SUITES = review.DESIGN_SUITES
LIVING_HIGHLIGHTS = review.LIVING_HIGHLIGHTS
FEATURE_SERIES = {"spellcraft", "databars", "databardesigner", LIVING_HIGHLIGHTS}
DEFAULT_SCALE = 85
JPEG_QUALITY = 85
SPELLCRAFT_REVIEW_SECONDS = 600
SPELLCRAFT_PERFORMANCE_DIR = "Spellcraft performance"


@dataclass(frozen=True)
class CaptureRun:
    suite: str
    first: int
    finished: int
    report: str
    facts: dict[str, list[str]]
    captures: list[tuple[int, str, Path]]
    marker: dict


def review_dimensions(size, scale):
    width, height = size
    # Keep full-HD captures intact, and preserve the original aspect ratio.
    factor = min(1, max(scale / 100, max(1920 / width, 1080 / height)))
    return round(width * factor), round(height * factor)


def render_review_image(source, directory, scale):
    from PIL import Image

    original = source.read_bytes()
    with Image.open(BytesIO(original)) as image:
        size = image.size
        target = review_dimensions(size, scale)
        rendered = source
        payload = original
        if target != size:
            buffer = BytesIO()
            image.convert("RGB").resize(target, Image.Resampling.LANCZOS).save(
                buffer, format="JPEG", quality=JPEG_QUALITY, subsampling=0, optimize=True)
            candidate = buffer.getvalue()
            if len(candidate) < len(original):
                rendered = directory / (source.stem + ".jpg")
                rendered.write_bytes(candidate)
                payload = candidate
        return rendered, {
            "source_dimensions": list(size),
            "review_dimensions": list(target if rendered != source else size),
            "source_sha256": hashlib.sha256(original).hexdigest(),
            "review_sha256": hashlib.sha256(payload).hexdigest(),
            "resampled": rendered != source,
            "scale_percent": scale,
        }


def saved_reports(wow, selected_suites):
    reports = set()
    for filename in ("TwichUI_TestLab.lua", "TwichUI_TestLab.lua.bak"):
        for path in (wow / "WTF/Account").glob(f"*/SavedVariables/{filename}"):
            for suite in selected_suites:
                reports.update(review.decode_reports(path, 0, suite))
    return reports


def latest_report(wow, selected_suites=SUITES, *, missing_ok=False):
    reports = saved_reports(wow, selected_suites)
    if not reports:
        if missing_ok:
            return None
        raise ValueError("No saved Design Studio report found. Finish the capture, /reload in-game, then run this command again.")
    finished = max(at for at, _ in reports)
    latest = [report for at, report in reports if at == finished]
    if len(latest) != 1:
        raise ValueError("Multiple different Design Studio reports have the same finish time; use the marked-run collector to select the intended run.")
    return finished, latest[0]


def selected_suites(mode):
    return (LIVING_HIGHLIGHTS,) if mode == LIVING_HIGHLIGHTS else SUITES


def report_mode(report, facts):
    if review.design_suite(report) == LIVING_HIGHLIGHTS:
        return [LIVING_HIGHLIGHTS]
    return facts.get("capture.mode", [])


def report_id(report):
    return hashlib.sha256(report.encode("utf-8")).hexdigest()[:12]


def review_series(mode, suite):
    return mode if mode in FEATURE_SERIES else suite


def run_status(report, finished, expected, first):
    facts = review.report_facts(report)

    def fact(key):
        return ", ".join(facts.get(key, ["unavailable"]))

    mismatches = [v for key, values in facts.items() if key.startswith("font.") and key.endswith(".mismatch") for v in values]
    font_summary = sum(map(int, mismatches)) if mismatches and all(v.isdecimal() for v in mismatches) else "unavailable"
    return "\n".join([
        "# Native run status", "",
        f"- Capture time (local wall clock): {datetime.fromtimestamp(first):%Y-%m-%d %H:%M:%S} through {datetime.fromtimestamp(finished):%H:%M:%S}.",
        f"- Capture mode: {fact('capture.mode')}.",
        f"- Development revision: `{fact('source.revision')}`.",
        f"- Physical display: {fact('physical.width')} × {fact('physical.height')}; effective UI scale: {fact('effective.scale')}.",
        f"- {expected}/{expected} original screenshots matched to their individual acknowledged capture epochs."
        + (f" {expected}/{fact('capture.requested')} requested poses captured." if 'capture.requested' in facts else ""),
        f"- Native report: {len(report.encode('utf-8')):,} bytes; {'truncated by Test Lab' if '(cut at ' in report else 'no truncation marker'}.",
        f"- Blocked TwichUI actions: {fact('blocked.twichui')}; new BugGrabber errors: {fact('buggrabber.new.twichui')}.",
        f"- Capture settle timeouts: {fact('capture.settle.timeout')}; minimum stable client frames: {fact('capture.settle.min.stable.frames')}.",
        f"- Assigned-font mismatches: {font_summary}.",
        f"- Cached gallery pages: {fact('cached.pages')}; closed animations: {fact('closed.animations')}; closed loading groups: {fact('closed.loading.animations')}; closed display listeners: {fact('closed.listeners')}.",
        "",
        "See Verification report.md for the runner result and timing/overrun counts. Review the packaged screenshots for visual acceptance; original captures remain available in the game Screenshots folder. No simulator captures are counted.",
        "",
    ])


def verify_bundle(path, report, captures, scale=100):
    """Check run identity, pose pairing and original or derived image integrity."""
    try:
        with ZipFile(path) as archive:
            if archive.testzip() is not None:
                raise ValueError("ZIP integrity check failed")
            diagnostics = json.loads(archive.read("Diagnostics.json"))
            poses = diagnostics["poses"]
            expected_poses = dict((int(i), pose) for i, pose in review.CAPTURE_POSE.findall(report))
            if (diagnostics["evidence"] != "native-paired" or diagnostics["expected"] != len(captures)
                    or len(poses) != len(captures) or archive.read(review.NATIVE_REPORT) != report.encode("utf-8")):
                raise ValueError("ZIP does not contain the selected native report and capture count")
            for number, (row, (_, original, source)) in enumerate(zip(poses, captures), 1):
                if (row["number"] != number or row["pose"] != expected_poses[number]
                        or row["original"] != f"{number:02d}-{original}"):
                    raise ValueError(f"ZIP screenshot {number} does not match the native pose")
                payload = archive.read(row["file"])
                native = source.read_bytes()
                if scale == 100:
                    if payload != native:
                        raise ValueError(f"ZIP screenshot {number} does not match the native original")
                else:
                    from PIL import Image

                    metadata = row["image"]
                    with Image.open(BytesIO(native)) as original_image, Image.open(BytesIO(payload)) as review_image:
                        expected_size = review_dimensions(original_image.size, scale) if metadata["resampled"] else original_image.size
                        if (metadata["scale_percent"] != scale
                                or metadata["source_sha256"] != hashlib.sha256(native).hexdigest()
                                or metadata["review_sha256"] != hashlib.sha256(payload).hexdigest()
                                or metadata["source_dimensions"] != list(original_image.size)
                                or metadata["review_dimensions"] != list(expected_size)
                                or review_image.size != expected_size
                                or (not metadata["resampled"] and payload != native)):
                            raise ValueError(f"ZIP screenshot {number} failed review image verification")
            if "Visual index.md" not in archive.namelist() or "Verification report.md" not in archive.namelist():
                raise ValueError("ZIP is missing the review index or verification report")
    except (BadZipFile, KeyError, TypeError, json.JSONDecodeError) as error:
        raise ValueError(f"Invalid review ZIP: {path}") from error


def review_paths(wow, output):
    wow, output = wow.resolve(), output.resolve()
    if not has_client_executable(wow) or output.is_relative_to(wow):
        raise ValueError("--wow must contain the game executable and --out must be outside the game installation")
    return wow, output


def capture_run(wow, mode=None, revision=None):
    finished, report = latest_report(wow, selected_suites(mode))
    epochs = [int(epoch) for _, epoch in review.DESIGN_EPOCH.findall(report)]
    facts = review.report_facts(report)
    if mode and report_mode(report, facts) != [mode]:
        raise ValueError(f"The latest saved report is not a {mode} capture. Finish that capture and /reload in Forever.")
    if revision:
        if not re.fullmatch(BUILD_REVISION, revision):
            raise ValueError("--revision must match a valid deployed build stamp.")
        recorded = facts.get("source.revision", [])
        if len(recorded) != 1 or not matches_revision(recorded[0], revision):
            raise ValueError(f"The latest saved report does not match revision {revision}. Capture the deployed build and /reload in Forever.")
    expected_value = facts.get("capture.expected", [])
    if expected_value and (len(expected_value) != 1 or not expected_value[0].isdecimal()):
        raise ValueError("The latest saved Design Studio report has an invalid expected capture count.")
    stopped = re.search(r"(\d+) stopped\b[^\n]*?\bended: ([^\n]+)", report)
    if not expected_value and stopped and int(stopped.group(1)):
        raise ValueError(f"The last capture run stopped early ({stopped.group(2).strip()}) after {len(epochs)} screenshots; "
                         f"{stopped.group(1)} cases never ran. Run the capture again and /reload before exporting.")
    expected = int(expected_value[0]) if expected_value else 26
    if not epochs or not 1 <= expected <= 199:
        raise ValueError("The last saved walkthrough has no complete capture list. Finish the capture and /reload before packaging.")
    first = min(epochs)

    # Recover the original run marker from the acknowledged capture epochs. The
    # existing collector still performs the strict filename/time/count checks.
    images = review.image_files(wow / "Screenshots")
    signatures = {image.name: review.identity(image) for image in images}
    end_ns = (finished + 1) * 1_000_000_000
    newer = [image for image in images if signatures[image.name][0] >= end_ns]
    if newer:
        raise ValueError(
            f"There are {len(newer)} screenshots newer than the latest saved Design Studio report ({datetime.fromtimestamp(finished):%Y-%m-%d %H:%M:%S}). "
            "Finish the latest walkthrough, /reload in-game and run this command again. The earlier run will not be packaged."
        )
    captures = sorted((signatures[image.name][0], image.name, image) for image in images
                      if first * 1_000_000_000 <= signatures[image.name][0] < end_ns and signatures[image.name][1] > 0)
    if not review.design_report_matches(report, captures, expected):
        raise ValueError(f"The last saved report expects {expected} screenshots, but {len(captures)} files in its time window do not match its capture epochs. "
                         "Keep the original screenshots in the game Screenshots folder and finish/reload the intended run.")

    selected_names = {original for _, original, _ in captures}
    marker = {"at_ns": first * 1_000_000_000, "expected": expected,
              "before": {name: signature for name, signature in signatures.items() if name not in selected_names},
              "recovered_after_run": True, "recovery_method": "Matched acknowledged native capture epochs."}
    suite = review.design_suite(report)
    return CaptureRun(suite, first, finished, report, facts, captures, marker)


def collect_run(wow, evidence, run):
    run.mkdir()
    (run / "capture-start.json").write_text(json.dumps(evidence.marker), encoding="utf-8")
    count, paired = review.collect(wow, run, evidence.suite, quiet=True)
    if not paired or count != len(evidence.captures) or (run / review.NATIVE_REPORT).read_text(encoding="utf-8") != evidence.report:
        raise ValueError("The native report or screenshots changed during collection. Run the command again after the game has finished and reloaded.")
    (run / "Run Status.md").write_text(run_status(evidence.report, evidence.finished, count, evidence.first), encoding="utf-8")


def package(wow, output, scale=100, *, mode=None, revision=None):
    if scale is not None and not 50 <= scale <= 100:
        raise ValueError("Screenshot scale must be between 50 and 100 percent")
    wow, output = review_paths(wow, output)
    evidence = capture_run(wow, mode, revision)
    report, facts, captures = evidence.report, evidence.facts, evidence.captures
    highlights = evidence.suite == LIVING_HIGHLIGHTS
    focused = highlights or facts.get("capture.mode") in (["focused"], ["databardesigner"])
    spellcraft = facts.get("capture.mode") == ["spellcraft"]
    if scale is None:
        scale = 100 if focused or spellcraft else DEFAULT_SCALE
    if focused and scale != 100:
        raise ValueError("Focused native reviews require full-resolution screenshots. Run without --scale or use --originals.")

    digest = report_id(report)
    suffix = "-focused" if focused else f"-review{scale}" if scale != 100 else ""
    surface = facts.get("capture.surface", [""])[0]
    phase = facts.get("capture.phase", ["candidate"])[0]
    prefix = f"TwichUI-v2.4-{surface}-{phase}" if surface in ("auction", "reminders", "migration") and phase in ("baseline", "candidate", "live", "pointer-guided") else "Design-Studio"
    if spellcraft:
        prefix = "TwichUI-v2.9-Spellcraft"
    if highlights:
        prefix = "TwichUI-v2.10-Living-Highlights"
    if facts.get("capture.selection") == ["databardesigner"]:
        prefix = "TwichUI-v2.10-Instrument-Designer"
    if facts.get("capture.selection") in (["settingscenter"], ["settingsall"], ["settingsreview"], ["settingspolish"], ["settingsexperience"], ["settingsclean"], ["settingseditors"], ["foresight"], ["combatsettings"], ["economysettings"], ["adventuresettings"], ["acceptance"], ["finishing"]):
        prefix = f"TwichUI-v2.5-{facts['capture.selection'][0]}"
    name = f"{prefix}-native-review-{datetime.fromtimestamp(evidence.first):%Y%m%d-%H%M%S}-{digest}{suffix}.zip"
    output.mkdir(parents=True, exist_ok=True)
    destination = output / name
    if destination.exists():
        verify_bundle(destination, report, captures, scale)
        return destination

    # Copy the captures in local scratch to preserve their exact mtimes on
    # Windows exports. Stage the finished archive on the publication volume.
    with (TemporaryDirectory(prefix=".design-review-", dir=output) as work,
          TemporaryDirectory(prefix="twich-review-collector-") as scratch):
        run = Path(scratch) / "run"
        collect_run(wow, evidence, run)
        staged = Path(work) / name
        transform = None
        if scale != 100:
            directory = Path(work) / "review-images"
            directory.mkdir()
            transform = lambda source: render_review_image(source, directory, scale)
        review.design_bundle(run, staged, quiet=True, image_transform=transform)
        verify_bundle(staged, report, captures, scale)
        if destination.exists():
            verify_bundle(destination, report, captures, scale)
        else:
            staged.rename(destination)
    return destination


def windows_root(override=None):
    configured = override or os.environ.get("TUI_REVIEW_DIR")
    if not configured:
        settings = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config") / "twichui/review.json"
        if settings.is_file():
            try:
                configured = json.loads(settings.read_text(encoding="utf-8"))["review_dir"]
            except (ValueError, KeyError, TypeError) as error:
                raise ValueError(f"Set a valid review_dir in {settings} or provide --output-dir.") from error
    if not isinstance(configured, str) or not configured.strip():
        raise ValueError("Set TUI_REVIEW_DIR, configure review_dir in twichui/review.json, or provide --output-dir on a Windows drive.")

    def convert(flag, name):
        try:
            result = subprocess.run(["wslpath", flag, name], capture_output=True, text=True, check=True, timeout=10)
        except (OSError, subprocess.SubprocessError) as error:
            raise ValueError(f"Could not resolve the Windows review destination: {configured}") from error
        return result.stdout.strip()

    local_drive = r"[A-Za-z]:[\\/]"
    if os.name != "nt" and re.match(local_drive, configured):
        configured = convert("-u", configured)
    root = Path(configured).expanduser().resolve()
    windows = str(root) if os.name == "nt" else convert("-w", str(root))
    if not re.match(local_drive, windows):
        raise ValueError("The review destination must be on a Windows drive. WSL-only paths cannot be shared with the overseer.")
    if os.name != "nt":
        drive_mount = Path(convert("-u", windows[:2] + "\\")).resolve()
        if not drive_mount.is_mount() or not root.is_relative_to(drive_mount):
            raise ValueError(f"The Windows review drive is not mounted: {windows[:2]}")
    return root, windows


def review_root(override=None):
    if sys.platform == "darwin":
        return Path(override or os.environ.get("TUI_REVIEW_DIR") or "~/TwichUI Evidence").expanduser().resolve(), None
    return windows_root(override)


def matches_revision(recorded, deployed):
    if not re.fullmatch(BUILD_REVISION, recorded) or not re.fullmatch(BUILD_REVISION, deployed):
        return False
    if "-highlights-" in recorded.lower() or "-highlights-" in deployed.lower():
        return recorded.lower() == deployed.lower()
    recorded_hash, _, recorded_state = recorded.lower().partition("-")
    deployed_hash, _, deployed_state = deployed.lower().partition("-")
    return recorded_state == deployed_state and recorded_hash.startswith(deployed_hash)


def file_stats(path):
    if not path.is_file() or path.is_symlink():
        raise ValueError(f"Expected an ordinary review file: {path.name}")
    with path.open("rb") as stream:
        digest = hashlib.file_digest(stream, "sha256").hexdigest()
        size = os.fstat(stream.fileno()).st_size
    return {"bytes": size, "sha256": digest}


def file_inventory(root):
    return {path.relative_to(root).as_posix(): file_stats(path) for path in sorted(root.rglob("*"))
            if not path.is_dir() or path.is_symlink()}


def utc_stamp(epoch):
    return datetime.fromtimestamp(epoch, timezone.utc).isoformat(timespec="seconds")


def spellcraft_recording_end(session, first):
    started = observatory.num(session.get("startedUnix"))
    active = observatory.num(session.get("duration"))
    if not 0 < started <= first or not 0 < active <= first - started:
        return None
    elapsed = active
    previous = 0
    # Observatory duration measures active collection. Its pause offsets retain the wall-clock gaps.
    for pause in observatory.L(session.get("pauses")):
        window = observatory.D(pause)
        start = observatory.num(window.get("from"), -1)
        stop = observatory.num(window.get("to"), -1)
        if not previous <= start <= stop <= first - started:
            return None
        elapsed += stop - start
        previous = stop
    ended = started + elapsed
    return ended if first - SPELLCRAFT_REVIEW_SECONDS <= ended <= first else None


def stage_spellcraft_performance(wow, first, revision, build, diagnostics_dir):
    missing = "No unambiguous Spellcraft Observatory trace matches the revision, client build and ten-minute review window."
    unreadable = "The matching Spellcraft Observatory trace could not be verified and exported."
    args = argparse.Namespace(wow_root=str(wow), client="forever", account=None, file=None,
                              baseline=None, budgets=None, no_screenshots=True)
    try:
        found, names, _ = observatory.collect_sessions(args)
    except (observatory.ExportError, OSError):
        return None, missing

    matches = []
    for item in found:
        session = observatory.D(item["session"])
        client = observatory.D(session.get("client"))
        twichui = observatory.D(session.get("twichui"))
        stop = session.get("stopReason")
        if (item["client"] == client.get("flavor") == "forever" and session.get("name") == "Spellcraft"
                and session.get("mode") == "diagnostic" and isinstance(stop, str) and stop
                and twichui.get("build") == revision and build and str(client.get("build")) == build):
            ended = spellcraft_recording_end(session, first)
            if ended is not None:
                matches.append((ended, session))
    if not matches:
        return None, missing
    ended = max(end for end, _ in matches)
    newest = [session for end, session in matches if end == ended]
    if len(newest) != 1:
        return None, missing
    session = newest[0]
    uid = session.get("uid")
    if not isinstance(uid, str) or not uid:
        return None, unreadable
    if sum(observatory.D(item["session"]).get("uid") == uid for item in found) != 1:
        return None, missing

    try:
        observatory.check_session(session)
        with TemporaryDirectory(prefix=".performance-stage-", dir=diagnostics_dir.parent) as scratch:
            args.out, args.session = scratch, uid
            # The Observatory's own export redacts the saved data and writes its package without screenshots.
            with redirect_stdout(StringIO()), redirect_stderr(StringIO()):
                folder = observatory.export(args)
            summary = json.loads((folder / "session-summary.json").read_text(encoding="utf-8"))
            env = json.loads((folder / "environment.json").read_text(encoding="utf-8"))
            scrub = observatory.Scrubber(names)
            if (summary["uid"] != scrub(uid) or summary["name"] != scrub("Spellcraft") or summary["mode"] != "diagnostic"
                    or summary["startedUnix"] != session["startedUnix"] or summary["durationSeconds"] != session["duration"]
                    or summary["pauses"] != [observatory.pick(pause, "from", "to") for pause in observatory.L(session.get("pauses"))]
                    or env["twichui"]["build"] != scrub(revision) or env["client"]["flavor"] != "forever"
                    or str(env["client"]["build"]) != scrub(build)):
                return None, unreadable
            index = folder / "manifest.json"
            manifest = json.loads(index.read_text(encoding="utf-8"))
            # Anchor the nested package timestamp to the evidence so a repeated review export stays identical.
            manifest["created"] = utc_stamp(ended)
            index.write_text(json.dumps(manifest, indent=1) + "\n", encoding="utf-8")
            folder.rename(diagnostics_dir / SPELLCRAFT_PERFORMANCE_DIR)
    except (observatory.ExportError, OSError, ValueError, TypeError, KeyError, OverflowError, AttributeError):
        return None, unreadable
    return {"path": f"diagnostics/{SPELLCRAFT_PERFORMANCE_DIR}", "completed_at": utc_stamp(ended)}, None


def capture_manifest(wow, evidence, staged, revision, run_id):
    facts = evidence.facts

    def fact(key):
        values = facts.get(key, [])
        return values[0] if len(values) == 1 else None

    diagnostics_dir = staged / "diagnostics"
    native_report = diagnostics_dir / review.NATIVE_REPORT
    diagnostics = json.loads((diagnostics_dir / "Diagnostics.json").read_text(encoding="utf-8"))
    expected = len(evidence.captures)
    requested = fact("capture.requested")
    if requested is not None and (not requested.isdecimal() or int(requested) != expected):
        raise ValueError(f"The latest report pairs {expected} captures, but requested {requested}. Run the complete review before exporting.")
    poses = diagnostics["poses"]
    if (diagnostics["evidence"] != "native-paired" or diagnostics["expected"] != expected or len(poses) != expected
            or native_report.read_bytes() != evidence.report.encode("utf-8")):
        raise ValueError("Directory does not contain the selected native report and expected captures.")
    labels = {int(i): title for i, title in review.CAPTURE_POSE.findall(evidence.report)}
    epochs = {int(i): int(epoch) for i, epoch in review.DESIGN_EPOCH.findall(evidence.report)}
    files = file_inventory(staged)
    screenshots = []
    for i, (pose, (_, original, source)) in enumerate(zip(poses, evidence.captures), 1):
        if pose["number"] != i or pose["original"] != f"{i:02d}-{original}" or pose["pose"] != labels[i]:
            raise ValueError(f"Directory screenshot {i} does not match the selected native pose.")
        path = pose["file"]
        original_stats = file_stats(source)
        if not path.startswith("Native screenshots/") or files.get(path) != original_stats:
            raise ValueError(f"Directory screenshot {i} does not match the native original.")
        screenshots.append({"number": i, "pose": labels[i], "original": original, "path": path,
                            "captured_at": utc_stamp(epochs[i]), **original_stats})
    if sum(path.startswith("Native screenshots/") for path in files) != expected:
        raise ValueError("Staged review contains the wrong number of screenshot files.")

    client = re.search(r"^client (\S+) build (\S+) interface (\S+)", evidence.report, re.MULTILINE)
    version = fact("client.version") or (client[1] if client else None)
    build = fact("client.build") or (client[2] if client else None)
    mode = LIVING_HIGHLIGHTS if evidence.suite == LIVING_HIGHLIGHTS else fact("capture.mode")
    diagnostics_omissions = []
    coverage_omissions = []
    probe_ended = None
    performance = None
    settings = mode == "spellcraft" and fact("capture.spellcraft.selection") == "settings"
    if mode == "spellcraft" and not settings:
        performance, performance_omission = stage_spellcraft_performance(wow, evidence.first, revision, build, diagnostics_dir)
        if performance_omission:
            diagnostics_omissions.append(performance_omission + " The native report includes runner timings.")
        else:
            files.update({f"{performance['path']}/{path}": stats
                          for path, stats in file_inventory(staged / performance["path"]).items()})
            guide = staged / "START-HERE.md"
            with guide.open("a", encoding="utf-8") as stream:
                stream.write("\nRead the [recorded gameplay performance trace](diagnostics/Spellcraft%20performance/START-HERE.md).\n")
            files["START-HERE.md"] = file_stats(guide)
        probes = {(end, text) for end, text in saved_reports(wow, ("spellcraft-probe",))
                  if evidence.first - SPELLCRAFT_REVIEW_SECONDS <= end <= evidence.finished and f"\nrevision: {revision}\n" in text
                  and build and re.search(rf"^client \S+ build {re.escape(build)} interface ", text, re.MULTILINE)}
        most_recent = max((end for end, _ in probes), default=None)
        latest = {text for end, text in probes if end == most_recent}
        if len(latest) == 1:
            probe_ended = utc_stamp(most_recent)
            probe_path = diagnostics_dir / "Spellcraft probe.txt"
            probe_path.write_bytes(latest.pop().encode("utf-8"))
            files["diagnostics/Spellcraft probe.txt"] = file_stats(probe_path)
        else:
            diagnostics_omissions.append("No unambiguous Spellcraft probe report matches the revision, client build and ten-minute review window.")
        names = set(labels.values())
        after = {"spellcraft-gameplay-refined", "spellcraft-gameplay-r3"}
        if "spellcraft-gameplay-previous" not in names or names.isdisjoint(after):
            coverage_omissions.append("Live gameplay comparison was unavailable in this capture.")
    elif not settings:
        diagnostics_omissions.append("No separate performance trace is linked to this capture. The native report includes runner timings.")

    # Older reports have no receipt. The report hash covers this trailer
    # together with the matching capture epochs and source revision.
    receipt = re.search(
        r"\nreload-receipt: (confirmation-invoked|logout-during-confirmed-call|logout-after-confirmed-call"
        r"|client-blocked|combat-after-call|client-stayed-running)\n$",
        evidence.report,
    )
    report_details = {"runner_summary": next(line for line in evidence.report.splitlines() if line.startswith("run: ")),
                      "spellcraft_probe_completed_at": probe_ended, "omissions": diagnostics_omissions}
    if settings:
        report_details["scope"] = "read-only native Settings Center fixtures"
    if mode == LIVING_HIGHLIGHTS:
        report_details["scope"] = "native action-button renderer with fixture conditions"
    if receipt:
        report_details["reload_receipt"] = receipt[1]
    if mode == "spellcraft":
        report_details["spellcraft_performance"] = performance
    return {
        "schema": 1, "run_id": run_id, "revision": revision, "source_base": fact("source.base"),
        "suite": evidence.suite, "mode": mode,
        "client": {"product": "WoW Forever", "version": version, "build": build, "interface": client[3] if client else None},
        "captured_at": utc_stamp(evidence.first), "completed_at": utc_stamp(evidence.finished),
        "display": {"ui_scale": fact("effective.scale"), "physical_width": fact("physical.width"),
                    "physical_height": fact("physical.height"), "logical_width": fact("logical.width") or fact("ui.width"),
                    "logical_height": fact("logical.height") or fact("ui.height")},
        "capture": {"complete": True, "expected": expected, "actual": len(screenshots), "omissions": coverage_omissions},
        "diagnostics": report_details,
        "screenshots": screenshots, "files": files,
    }


def publish_directory(staged, destination, manifest, work):
    series = destination.parent
    lock = series / ".publish-lock"
    try:
        lock.mkdir()
    except FileExistsError as error:
        raise ValueError("Another review export is publishing in this destination. Verify it has finished before retrying.") from error
    try:
        latest = series / "latest.json"
        pointer = {"schema": 1, "path": destination.name, "run_id": manifest["run_id"], "revision": manifest["revision"],
                   "captured_at": manifest["captured_at"], "completed_at": manifest["completed_at"],
                   "capture_count": manifest["capture"]["actual"]}
        previous = None
        if latest.is_symlink() or latest.exists():
            if latest.is_symlink() or not latest.is_file():
                raise ValueError(f"Cannot update the review pointer: {latest}")
            previous = json.loads(latest.read_text(encoding="utf-8"))
            if (not isinstance(previous, dict) or previous.get("schema") != 1
                    or not re.fullmatch(r"\d{8}-\d{6}-[a-fA-F0-9]+-[a-f0-9]{12}", str(previous.get("path")))
                    or not isinstance(previous.get("completed_at"), str)):
                raise ValueError(f"The existing review pointer is not recognized: {latest}")
        if destination.is_symlink() or destination.exists():
            if destination.is_symlink() or not destination.is_dir() or file_inventory(destination) != file_inventory(staged):
                raise ValueError(f"A different review already exists at {destination}. Existing files were preserved.")
        else:
            staged.rename(destination)
        if previous != pointer and (previous is None or previous["completed_at"] <= pointer["completed_at"]):
            temp_pointer = work / "latest.json"
            temp_pointer.write_text(json.dumps(pointer, indent=2) + "\n", encoding="utf-8")
            temp_pointer.replace(latest)
    finally:
        lock.rmdir()


def export_directory(wow, output, *, mode=None, revision=None):
    wow, output = review_paths(wow, output)
    if output.is_relative_to(review.ROOT):
        raise ValueError("Keep native directory exports outside the repository.")
    evidence = capture_run(wow, mode, revision)
    if "capture-finalized: pending" in evidence.report.splitlines():
        raise ValueError("The native capture did not finish finalization. The previous review remains current.")
    recorded = evidence.facts.get("source.revision", [])
    if len(recorded) != 1 or not re.fullmatch(BUILD_REVISION, recorded[0]):
        raise ValueError("The matching native report does not identify a deployed source revision.")
    recorded_revision = recorded[0].lower()
    run_id = report_id(evidence.report)
    timestamp = datetime.fromtimestamp(evidence.first, timezone.utc).strftime("%Y%m%d-%H%M%S")
    capture_mode = report_mode(evidence.report, evidence.facts)
    series = output / review_series(capture_mode[0] if len(capture_mode) == 1 else None, evidence.suite)
    if series.is_symlink():
        raise ValueError(f"Review series directory is a link: {series}")
    series.mkdir(parents=True, exist_ok=True)
    destination = series / f"{timestamp}-{recorded_revision.split('-')[0][:12]}-{run_id}"
    # The collector checks source mtimes to pair native epochs. DrvFS can round
    # the mtime when copying between Windows paths, so collect in local scratch
    # and stage the verified original bytes on the publication volume.
    with (TemporaryDirectory(prefix=".review-stage-", dir=series) as temporary,
          TemporaryDirectory(prefix="twich-review-collector-") as scratch):
        work = Path(temporary)
        run, staged = Path(scratch) / "collector", work / "review"
        collect_run(wow, evidence, run)
        review.design_bundle(run, staged, quiet=True, directory=True)
        manifest = capture_manifest(wow, evidence, staged, recorded_revision, run_id)
        (staged / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
        publish_directory(staged, destination, manifest, work)
    return destination


def package_migration(wow, output):
    """Collect the current candidate's two native suites in one original-byte ZIP."""
    wow, output = review_paths(wow, output)
    native = sorted((review.identity(path)[0], path.name, path) for path in review.image_files(wow / "Screenshots"))
    runs = []
    for suite, surface in (("visual-modernization", "auction"), ("migration-review", "migration")):
        finished, report = latest_report(wow, (suite,))
        facts = review.report_facts(report)
        if facts.get("capture.surface") != [surface] or facts.get("capture.phase") != ["candidate"]:
            raise ValueError(f"The latest {suite} report is not the candidate {surface} sweep. Capture that suite again.")
        if surface == "migration" and facts.get("capture.selection") != ["all"]:
            raise ValueError("Package focused recaptures separately or rerun the full migration sweep before consolidation.")
        epochs = list(map(int, review.CAPTURE_EPOCH.findall(report)))
        expected = facts.get("capture.expected", [])
        if len(expected) != 1 or not expected[0].isdecimal() or not epochs:
            raise ValueError(f"The latest {suite} report has no complete acknowledged capture list.")
        first = min(epochs)
        captures = [row for row in native if first * 10**9 <= row[0] < (finished + 1) * 10**9 and row[2].stat().st_size > 0]
        if not review.design_report_matches(report, captures, int(expected[0])):
            raise ValueError(f"The latest {suite} captures do not match their acknowledged original files.")
        runs.append((suite, surface, first, finished, report, facts, captures))
    revisions = [run[5].get("source.revision") for run in runs]
    if revisions[0] != revisions[1] or not revisions[0] or revisions[0] == ["unavailable"]:
        raise ValueError("Capture both native suites from the same deployed candidate revision before combining them.")
    latest = max(run[3] for run in runs)
    if any(row[0] >= (latest + 1) * 10**9 for row in native):
        raise ValueError("Screenshots newer than the latest saved report exist. Finish the latest capture and reload first.")
    all_files = [row[1] for run in runs for row in run[-1]]
    if len(all_files) != len(set(all_files)):
        raise ValueError("Native capture suites overlap; capture them sequentially and reload after each.")
    digest = hashlib.sha256("\n".join(run[4] for run in runs).encode()).hexdigest()[:12]
    destination = output / f"TwichUI-v2.4-migration-native-review-{datetime.fromtimestamp(latest):%Y%m%d-%H%M%S}-{digest}.zip"
    output.mkdir(parents=True, exist_ok=True)
    if destination.exists():
        raise ValueError(f"This exact consolidated review already exists: {destination}")
    index, diagnostics, coverage, summaries = {}, [], [], []
    with TemporaryDirectory(prefix=".migration-review-", dir=output) as work:
        staged = Path(work) / destination.name
        with ZipFile(staged, "x") as archive:
            for suite, surface, first, finished, report, facts, captures in runs:
                report_file = f"Diagnostics/{suite}.txt"
                archive.writestr(report_file, report)
                archive.writestr(f"Diagnostics/{suite}-status.md", run_status(report, finished, len(captures), first))
                summary = next(line for line in report.splitlines() if line.startswith("run: "))
                summaries.append(f"- {summary} · [native diagnostics]({report_file})")
                poses = {int(number): label for number, label in review.CAPTURE_POSE.findall(report)}
                for number, (_, original, source) in enumerate(captures, 1):
                    label = poses[number]
                    prefix = f"p{number:02d}"
                    category = facts.get(prefix + ".category", ["other"])[0] if surface == "migration" else "auction-and-shared-components"
                    if category not in {"settings", "windows", "workshop", "adventure", "fishing", "gameplay", "auction-and-shared-components", "other"}:
                        raise ValueError("Invalid migration evidence category")
                    origin = facts.get(prefix + ".origin", ["synthetic-fixture" if label.endswith("-fixture") else "owner-preview-observation"])[0]
                    file = f"Native screenshots/{category}/{number:02d}-{label}{source.suffix.lower()}"
                    payload = source.read_bytes()
                    archive.writestr(file, payload)
                    diagnostics.append({"suite": suite, "pose": label, "category": category, "origin": origin,
                                        "original": original, "file": file, "sha256": hashlib.sha256(payload).hexdigest(),
                                        "settle": facts.get(prefix + ".settle", ["unavailable"])[0]})
                    index.setdefault(category, []).append(f"- [{label}]({file.replace(' ', '%20')}) · {origin}")
                    if surface == "auction":
                        coverage.append(f"- {label} · {origin}")
                for key, values in sorted(facts.items()):
                    if key.startswith("coverage."):
                        coverage.append(f"- {key.removeprefix('coverage.')} · {', '.join(values)}")
            archive.writestr("Start Here.md", "# V2.4 consolidated native migration review\n\n"
                             f"Candidate revision `{revisions[0][0]}`. {len(diagnostics)} original native screenshots. Read the categorized [Visual index](Visual%20index.md), [Migration coverage report](Migration%20coverage%20report.md) and verification results. Owner visual review remains pending.\n")
            archive.writestr("Visual index.md", "# Categorized visual index\n\n" + "\n\n".join(f"## {category.replace('-', ' ').title()}\n\n" + "\n".join(rows) for category, rows in sorted(index.items())) + "\n")
            archive.writestr("Migration coverage report.md", "# Migration coverage\n\n" + "\n".join(coverage) + "\n\n## Further owner or feature-specific checks\n\n- Live auction listings, native deposit, and posting completion require owner observation. No transactions were submitted during this review.\n- Active loot rolls, combat/class utilities, live notifications, and active Navigation/Tank Assist require their real gameplay context or existing dedicated native sweeps.\n- Existing Adventure acceptance and Tracker Designer sweeps contain deeper interaction and page-specific coverage.\n")
            archive.writestr("Verification report.md", "# Verification\n\n" + "\n".join(summaries) + "\n\nThe native reports record assertions, settling, and errors. Offline results remain separate from native evidence.\n")
            archive.writestr("Diagnostics.json", json.dumps({"schema": 1, "source_revision": revisions[0][0], "poses": diagnostics}, indent=2))
        with ZipFile(staged) as archive:
            if archive.testzip() is not None:
                raise ValueError("Consolidated ZIP integrity check failed")
            for row in diagnostics:
                if hashlib.sha256(archive.read(row["file"])).hexdigest() != row["sha256"]:
                    raise ValueError(f"Original bytes changed for {row['pose']}")
        staged.rename(destination)
    return destination


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--wow", type=Path, default=DEFAULT_WOW, help="local Forever installation")
    parser.add_argument("--output-dir", "--out", help="local review root (defaults to ~/TwichUI Evidence on macOS)")
    parser.add_argument("--format", choices=("directory", "zip"), default="directory", help="review directory or explicit legacy ZIP")
    parser.add_argument("--mode", help="require the latest saved capture to have this mode, for example spellcraft")
    parser.add_argument("--revision", help="require the latest saved capture to match this deployed Git revision")
    sizing = parser.add_mutually_exclusive_group()
    sizing.add_argument("--scale", type=int, metavar="PERCENT",
                        help="legacy ZIP scale, 50–100 (default 85 for full walkthroughs; focused runs retain originals)")
    sizing.add_argument("--originals", action="store_true", help="package exact full-resolution original screenshots")
    parser.add_argument("--consolidated-migration", action="store_true", help="combine current full migration and Auction House candidate suites at original resolution")
    args = parser.parse_args()
    try:
        if args.consolidated_migration or args.format == "zip":
            output = Path(args.output_dir) if args.output_dir else DEFAULT_OUTPUT
            if args.consolidated_migration:
                if args.scale not in (None, 100) or args.revision or args.mode:
                    raise ValueError("The legacy consolidated migration review retains originals and requires both recorded candidate suites.")
                path = package_migration(args.wow, output)
            else:
                path = package(args.wow, output, 100 if args.originals else args.scale, mode=args.mode, revision=args.revision)
            print(f"Verified native review ZIP ({path.stat().st_size / 1024 / 1024:.1f} MiB):\n{path}")
        else:
            if args.scale not in (None, 100):
                raise ValueError("Directory reviews retain original screenshots. A different scale requires --format zip.")
            output, windows = review_root(args.output_dir)
            path = export_directory(args.wow, output, mode=args.mode, revision=args.revision)
            print(f"Verified native review directory\n{path}")
            if windows:
                relative = path.relative_to(output).as_posix().replace("/", "\\")
                print(f"{windows.rstrip(chr(92) + '/')}\\{relative}")
    except (ValueError, OSError, ImportError) as error:
        print(f"Design Studio review: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
