#!/usr/bin/env python3
"""Watch Forever's saved Spellcraft reports and export the latest deployed build."""

import argparse
import json
from pathlib import Path
import re
import sys
import time

import package_design_review as pack


LAB_TOC = Path("Interface/AddOns/TwichUI_TestLab/TwichUI_TestLab.toc")
REVISION = re.compile(r"^## X-TwichUI-Revision:[ \t]*([a-fA-F0-9]{7,64})[ \t]*$", re.MULTILINE)


def exported(output, revision, run_id):
    series = output / "spellcraft"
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


def export_available(wow, output):
    latest = pack.latest_report(wow, missing_ok=True)
    if latest is None:
        return None
    _, report = latest
    facts = pack.review.report_facts(report)
    if facts.get("capture.mode") != ["spellcraft"]:
        return None

    revision = REVISION.search((wow / LAB_TOC).read_text(encoding="utf-8-sig"))
    if not revision:
        raise ValueError("The installed Test Lab TOC has no valid development revision.")
    deployed = revision[1].lower()
    recorded = facts.get("source.revision", [])
    if len(recorded) != 1 or not recorded[0].lower().startswith(deployed):
        return None
    if exported(output, recorded[0].lower(), pack.report_id(report)):
        return None
    return pack.export_directory(wow, output, mode="spellcraft", revision=deployed)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--wow", type=Path, default=pack.DEFAULT_WOW, help="local Forever installation")
    parser.add_argument("--output-dir", help="Windows review root, or use the exporter's existing config")
    parser.add_argument("--once", action="store_true", help="check for a pending export once and exit")
    args = parser.parse_args()
    try:
        output, windows = pack.windows_root(args.output_dir)
        wow, output = pack.review_paths(args.wow, output)
    except (OSError, ValueError) as error:
        print(f"Spellcraft watcher: {error}", file=sys.stderr)
        return 1

    if not args.once:
        print(f"Watching saved Spellcraft captures. Exports go to {windows}\\spellcraft. Press Ctrl+C to stop.", flush=True)
    last_error = None
    try:
        while True:
            try:
                path = export_available(wow, output)
            except (OSError, ValueError) as error:
                if str(error) != last_error:
                    print(f"Spellcraft export pending: {error}", file=sys.stderr, flush=True)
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
                    print("No new Spellcraft review is ready to export.")
                return 0
            time.sleep(4)
    except KeyboardInterrupt:
        print("Spellcraft watcher stopped.")
        return 0


if __name__ == "__main__":
    raise SystemExit(main())
