#!/usr/bin/env python3
"""Check PR diffs for a changed regression and Test Lab coverage of new UI files."""
import argparse
import re
import subprocess

ADDONS = re.compile(r"^(?:!!!TwichUI|TwichUI_(?:Settings|NavData|Diagnostics|Layouts|LayoutWizard|Workshop|Fishing))/")
TEST = re.compile(r"^tests/test_[^/]+\.(?:lua|py)$")
LAB = re.compile(r"^TwichUI_TestLab/(?:cases/.+|[^/]+)\.lua$")
UI_FILE = re.compile(r"(?:^TwichUI_Settings/pages/.*\.lua$|(?:Window|Panel|Frame|Widget|UI)\.lua$|\.xml$)")


def numstat(base, *options):
    command = ["git", "diff", "--no-renames", "--numstat", "-z", *options, f"{base}...HEAD"]
    for entry in subprocess.check_output(command).decode().split("\0"):
        if entry:
            added, _, path = entry.split("\t", 2)
            yield path, added == "-" or int(added) > 0


def issues(changes, new_paths):
    changes = list(changes)
    runtime = [path for path, _ in changes if ADDONS.match(path)]
    if not runtime:
        return []
    violations = []
    if not any(added and TEST.fullmatch(path) for path, added in changes):
        violations.append("Addon changes need a new or strengthened tests/test_*.lua or tests/test_*.py regression.")
    if any(path in new_paths and UI_FILE.search(path) for path in runtime):
        if not any(added and LAB.fullmatch(path) for path, added in changes):
            violations.append("New UI files need a matching TwichUI_TestLab Lua case or visual pose.")
    return violations


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base", required=True, help="review base commit or ref (compared from merge base)")
    args = parser.parse_args()
    base = subprocess.check_output(["git", "rev-parse", "--verify", "--end-of-options", f"{args.base}^{{commit}}"],
                                   text=True).strip()
    failures = issues(numstat(base), {path for path, _ in numstat(base, "--diff-filter=A")})
    for failure in failures:
        print(failure)
    if not failures:
        print("Development evidence diff check passed. Review test quality and visual/gameplay evidence against docs/testing.md.")
    return int(bool(failures))


if __name__ == "__main__":
    raise SystemExit(main())
