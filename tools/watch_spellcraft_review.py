#!/usr/bin/env python3
"""Watch Forever's saved native review reports and export the matching deployed build."""

import argparse
import json
from pathlib import Path
import re
import sys
import time

import package_design_review as pack


LAB_TOC = Path("Interface/AddOns/TwichUI_TestLab/TwichUI_TestLab.toc")
CORE_TOC = Path("Interface/AddOns/!!!TwichUI/!!!TwichUI.toc")
BUILD_STAMPS = {
    "spellcraft": (LAB_TOC, "X-TwichUI-Revision"),
    "databars": (CORE_TOC, "X-Build"),
    pack.LIVING_HIGHLIGHTS: (CORE_TOC, "X-Build"),
}
LABELS = {"spellcraft": "Spellcraft", "databars": "Forged Instruments", pack.LIVING_HIGHLIGHTS: "Living Highlights"}


def exported(output, revision, run_id, mode="spellcraft"):
    series = output / pack.review_series(mode, "design-studio")
    pointer = series / "latest.json"
    if pointer.is_symlink():
        return False
    try:
        latest = json.loads(pointer.read_text(encoding="utf-8"))
    except (FileNotFoundError, ValueError):
        return False
    if not isinstance(latest, dict) or (latest.get("revision"), latest.get("run_id")) != (revision, run_id):
        return False
    name = latest.get("path")
    if not isinstance(name, str) or not name or name in (".", "..") or Path(name).name != name:
        return False
    return (series / name / "manifest.json").is_file()


def export_available(wow, output, mode="spellcraft"):
    latest = pack.latest_report(wow, pack.selected_suites(mode), missing_ok=True)
    if latest is None:
        return None
    _, report = latest
    facts = pack.review.report_facts(report)
    capture_mode = mode
    if mode == "databars" and facts.get("capture.selection") == ["databardesigner"]:
        capture_mode = "databardesigner"
    if pack.report_mode(report, facts) != [capture_mode]:
        return None

    toc, field = BUILD_STAMPS[mode]
    revision = re.search(rf"^## {field}:[ \t]*({pack.BUILD_REVISION})[ \t]*$",
                         (wow / toc).read_text(encoding="utf-8-sig"), re.MULTILINE)
    if not revision:
        raise ValueError(f"The installed {toc.name} has no valid {field} development revision.")
    deployed = revision[1].lower()
    recorded = facts.get("source.revision", [])
    if len(recorded) != 1 or not pack.matches_revision(recorded[0], deployed):
        return None
    if exported(output, recorded[0].lower(), pack.report_id(report), capture_mode):
        return None
    return pack.export_directory(wow, output, mode=capture_mode, revision=deployed)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--wow", type=Path, default=pack.DEFAULT_WOW, help="local Forever installation")
    parser.add_argument("--output-dir", help="review root, or use the exporter's default")
    parser.add_argument("--mode", choices=BUILD_STAMPS, default="spellcraft", help="capture series to watch (default: spellcraft)")
    parser.add_argument("--once", action="store_true", help="check for a pending export once and exit")
    args = parser.parse_args()
    label = LABELS[args.mode]
    try:
        output, windows = pack.review_root(args.output_dir)
        wow, output = pack.review_paths(args.wow, output)
    except (OSError, ValueError) as error:
        print(f"{label} watcher: {error}", file=sys.stderr)
        return 1

    if not args.once:
        series = pack.review_series(args.mode, "design-studio")
        target = f"{windows}\\{series}" if windows else output / series
        print(f"Watching saved {label} captures. Exports go to {target}. Press Ctrl+C to stop.", flush=True)
    last_error = None
    try:
        while True:
            try:
                path = export_available(wow, output, args.mode)
            except (OSError, ValueError) as error:
                if str(error) != last_error:
                    print(f"{label} export pending: {error}", file=sys.stderr, flush=True)
                    last_error = str(error)
                if args.once:
                    return 1
                time.sleep(15)
                continue

            last_error = None
            if path:
                print(f"Verified native review directory: {path}", flush=True)
            if args.once:
                if not path:
                    print(f"No new {label} review is ready to export.")
                return 0
            time.sleep(4)
    except KeyboardInterrupt:
        print(f"{label} watcher stopped.")
        return 0


if __name__ == "__main__":
    raise SystemExit(main())
