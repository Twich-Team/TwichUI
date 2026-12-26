#!/usr/bin/env -S uv run --script
# /// script
# dependencies = ["Pillow==13.0.0"]
# ///
"""Package the most recent saved Design Studio walkthrough, without a pre-run marker."""

import argparse
from datetime import datetime
import hashlib
from io import BytesIO
import json
import re
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
from zipfile import BadZipFile, ZipFile

import live_review as review

DEFAULT_WOW = Path("/mnt/c/Program Files (x86)/World of Warcraft/_forever_")
DEFAULT_OUTPUT = review.ROOT / "test-output/design-system"
SUITES = ("design-studio", "visual-modernization", "migration-review")
DEFAULT_SCALE = 85
JPEG_QUALITY = 85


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


def latest_report(wow, selected_suites=SUITES):
    reports = set()
    for filename in ("TwichUI_TestLab.lua", "TwichUI_TestLab.lua.bak"):
        for path in (wow / "WTF/Account").glob(f"*/SavedVariables/{filename}"):
            for suite in selected_suites:
                reports.update(review.decode_reports(path, 0, suite))
    if not reports:
        raise ValueError("No saved Design Studio report found. Finish the capture, /reload in-game, then run this command again.")
    finished = max(at for at, _ in reports)
    latest = [report for at, report in reports if at == finished]
    if len(latest) != 1:
        raise ValueError("Multiple different Design Studio reports have the same finish time; use the marked-run collector to select the intended run.")
    return finished, latest[0]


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


def package(wow, output, scale=100):
    if scale is not None and not 50 <= scale <= 100:
        raise ValueError("Screenshot scale must be between 50 and 100 percent")
    wow, output = wow.resolve(), output.resolve()
    if not (wow / "Wow.exe").is_file() or output.is_relative_to(wow):
        raise ValueError("--wow must contain Wow.exe and --out must be outside the game installation")

    finished, report = latest_report(wow)
    epochs = [int(epoch) for _, epoch in review.DESIGN_EPOCH.findall(report)]
    facts = review.report_facts(report)
    focused = facts.get("capture.mode") == ["focused"]
    spellcraft = facts.get("capture.mode") == ["spellcraft"]
    if scale is None:
        scale = 100 if focused or spellcraft else DEFAULT_SCALE
    if focused and scale != 100:
        raise ValueError("Focused native reviews require full-resolution screenshots. Run without --scale or use --originals.")
    expected_value = facts.get("capture.expected", [])
    if expected_value and (len(expected_value) != 1 or not expected_value[0].isdecimal()):
        raise ValueError("The latest saved Design Studio report has an invalid expected capture count.")
    stopped = re.search(r"(\d+) stopped\b[^\n]*?\bended: ([^\n]+)", report)
    if not expected_value and stopped and int(stopped.group(1)):
        raise ValueError(f"The last capture run stopped early ({stopped.group(2).strip()}) after {len(epochs)} screenshots; "
                         f"{stopped.group(1)} cases never ran. Run the capture again and /reload before packaging. No ZIP was created.")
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
                         "Keep the original screenshots in the game Screenshots folder and finish/reload the intended run. No ZIP was created.")

    digest = hashlib.sha256(report.encode("utf-8")).hexdigest()[:12]
    suffix = "-focused" if focused else f"-review{scale}" if scale != 100 else ""
    surface = facts.get("capture.surface", [""])[0]
    phase = facts.get("capture.phase", ["candidate"])[0]
    prefix = f"TwichUI-v2.4-{surface}-{phase}" if surface in ("auction", "reminders", "migration") and phase in ("baseline", "candidate", "live", "pointer-guided") else "Design-Studio"
    if spellcraft:
        prefix = "TwichUI-v2.9-Spellcraft"
    if facts.get("capture.selection") in (["settingscenter"], ["settingsall"], ["settingsreview"], ["settingspolish"], ["settingsexperience"], ["settingsclean"], ["settingseditors"], ["foresight"], ["combatsettings"], ["economysettings"], ["adventuresettings"], ["acceptance"], ["finishing"]):
        prefix = f"TwichUI-v2.5-{facts['capture.selection'][0]}"
    name = f"{prefix}-native-review-{datetime.fromtimestamp(first):%Y%m%d-%H%M%S}-{digest}{suffix}.zip"
    output.mkdir(parents=True, exist_ok=True)
    destination = output / name
    if destination.exists():
        verify_bundle(destination, report, captures, scale)
        return destination

    selected_names = {original for _, original, _ in captures}
    marker = {"at_ns": first * 1_000_000_000, "expected": expected,
              "before": {name: signature for name, signature in signatures.items() if name not in selected_names},
              "recovered_after_run": True, "recovery_method": "Matched acknowledged native capture epochs."}
    # Keep the output directory clean when collection, packaging or verification fails.
    with TemporaryDirectory(prefix=".design-review-", dir=output) as work:
        run = Path(work) / "run"
        run.mkdir()
        (run / "capture-start.json").write_text(json.dumps(marker), encoding="utf-8")
        suite = next(suite for suite in SUITES if f"run: {suite}" in report)
        count, paired = review.collect(wow, run, suite, quiet=True)
        if not paired or count != expected or (run / review.NATIVE_REPORT).read_text(encoding="utf-8") != report:
            raise ValueError("The native report or screenshots changed during collection. Run the command again after the game has finished and reloaded.")
        (run / "Run Status.md").write_text(run_status(report, finished, expected, first), encoding="utf-8")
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


def package_migration(wow, output):
    """Collect the current candidate's two native suites in one original-byte ZIP."""
    wow, output = wow.resolve(), output.resolve()
    if not (wow / "Wow.exe").is_file() or output.is_relative_to(wow):
        raise ValueError("--wow must contain Wow.exe and --out must be outside the game installation")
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
    parser.add_argument("--out", type=Path, default=DEFAULT_OUTPUT, help="directory for the uniquely named review ZIP")
    sizing = parser.add_mutually_exclusive_group()
    sizing.add_argument("--scale", type=int, metavar="PERCENT",
                        help="full-walkthrough review scale, 50–100 (default 85; full-HD floor; focused runs always original)")
    sizing.add_argument("--originals", action="store_true", help="package exact full-resolution original screenshots")
    parser.add_argument("--consolidated-migration", action="store_true", help="combine current full migration and Auction House candidate suites at original resolution")
    args = parser.parse_args()
    try:
        if args.consolidated_migration and args.scale not in (None, 100):
            raise ValueError("Consolidated migration review retains full-resolution originals")
        path = package_migration(args.wow, args.out) if args.consolidated_migration else package(args.wow, args.out, 100 if args.originals else args.scale)
    except (ValueError, OSError, ImportError) as error:
        print(f"Design Studio review: {error}", file=sys.stderr)
        return 1
    print(f"Verified native review ZIP ({path.stat().st_size / 1024 / 1024:.1f} MiB):\n{path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
