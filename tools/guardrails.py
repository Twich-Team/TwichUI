#!/usr/bin/env python3
"""Fast static guardrails for changed TwichUI Lua and manifests; see docs/guardrails.md.

    python3 tools/guardrails.py              this branch and the working tree against origin/main
    python3 tools/guardrails.py --base HEAD  only what is not committed yet
    python3 tools/guardrails.py --test       then run the offline tests that name the changed files
    python3 tools/guardrails.py --update-api ../wow-ui-source

Whole changed files are compiled; policy rules look only at added or changed lines, so legacy code is
never forced into a cleanup. This is static analysis: it cannot prove combat safety or find every misuse
of a secret value. Those stay native checks.
"""
import argparse
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SNAPSHOT = Path(__file__).resolve().parent / "forever_api.txt"

# Globals older guides use. --update-api keeps only those the Forever source neither documents nor defines.
LEGACY = {
    "GetSpellInfo": "C_Spell.GetSpellInfo (returns a table)",
    "GetSpellTexture": "C_Spell.GetSpellTexture",
    "GetSpellCooldown": "C_Spell.GetSpellCooldown or C_Spell.GetSpellCooldownDuration",
    "GetSpellCharges": "C_Spell.GetSpellCharges",
    "GetItemInfo": "C_Item.GetItemInfo",
    "GetItemInfoInstant": "C_Item.GetItemInfoInstant",
    "GetItemCount": "C_Item.GetItemCount",
    "GetItemIcon": "C_Item.GetItemIconByID",
    "GetContainerNumSlots": "C_Container.GetContainerNumSlots",
    "GetContainerItemInfo": "C_Container.GetContainerItemInfo",
    "GetContainerItemID": "C_Container.GetContainerItemID",
    "GetContainerItemLink": "C_Container.GetContainerItemLink",
    "UseContainerItem": "C_Container.UseContainerItem",
    "PickupContainerItem": "C_Container.PickupContainerItem",
    "GetAddOnMetadata": "C_AddOns.GetAddOnMetadata",
    "IsAddOnLoaded": "C_AddOns.IsAddOnLoaded",
    "LoadAddOn": "C_AddOns.LoadAddOn",
    "GetNumAddOns": "C_AddOns.GetNumAddOns",
    "GetAddOnInfo": "C_AddOns.GetAddOnInfo",
    "UnitAura": "C_UnitAuras.GetAuraDataByIndex",
    "UnitBuff": "C_UnitAuras.GetBuffDataByIndex",
    "UnitDebuff": "C_UnitAuras.GetDebuffDataByIndex",
    "GetMouseFocus": "GetMouseFoci",
    "InterfaceOptions_AddCategory": "the TwichUI settings window",
    "InterfaceOptionsFrame_OpenToCategory": "R:OpenSettings",
    "CombatLogGetCurrentEventInfo": "a supported event; check docs/forever-api.md first",
    "SetGradientAlpha": "Texture:SetGradient with CreateColor",
    "EasyMenu": "the shared dropdown components",
}
# (rule, pattern, message) applied to added lines of shipped addon code, comments and strings removed.
UNSAFE = (
    ("executes-text", r"(?<![\w.:])(loadstring|load|RunScript)\s*\(",
     "executes text as code. Fix: parse and validate the data; never deserialize by running it"),
    ("error-handler", r"(?<![\w.:])seterrorhandler\s*\(",
     "replaces the global error handler. Fix: use the support/diagnostics capture"),
    ("esc-handler", r"\bRegisterGameMenuEscHandler\b",
     "must never be called from addon code. Fix: use the shared window close handling"),
    ("combat-wait", r"\bwhile\b.*\bInCombatLockdown\s*\(",
     "loops until combat ends and freezes the client. Fix: set a pending flag, redo on PLAYER_REGEN_ENABLED"),
)
# Reported but never failing: rules that need a human to judge.
LOCAL_STYLE = re.compile(
    r"(:(SetColorTexture|SetVertexColor|SetTextColor|SetBackdropColor|SetBackdropBorderColor)\s*\(\s*[\d.]+\s*,)"
    r"|(:SetBackdrop\s*\(\s*\{)")
EXCEPTION = re.compile(r"--\s*guardrail:\s*allow\s+([\w-]+)\s*(.*)")


class Finding:
    def __init__(self, path, line, rule, message, warning=False):
        self.path, self.line, self.rule, self.message, self.warning = path, line, rule, message, warning

    def __str__(self):
        level = "warning" if self.warning else "error"
        return f"{self.path}:{self.line}: {level} [{self.rule}] {self.message}"


def git(repo, *args, check=True):
    result = subprocess.run(["git", "-C", str(repo), "-c", "core.quotepath=false", *args],
                            capture_output=True, text=True, errors="replace")
    if check and result.returncode:
        raise SystemExit(f"guardrails: git {' '.join(args)}: {result.stderr.strip()}")
    return result.stdout if result.returncode == 0 else None


def default_base(repo):
    base = git(repo, "merge-base", "origin/main", "HEAD", check=False)
    return base.strip() if base else "HEAD"


def changes(repo, base):
    """{path: set of added or changed line numbers, or None for every line}, deleted paths, new paths."""
    lines, deleted, new = {}, set(), set()
    fields = git(repo, "diff", "--name-status", "-z", "-M", base, "--").split("\0")
    index = 0
    while index < len(fields) - 1:
        status, path = fields[index][0], fields[index + 1]
        index += 2
        if status in "RC":
            deleted.add(path)
            path = fields[index]
            index += 1
        if status == "D":
            deleted.add(path)
            continue
        lines[path] = set()
        if status in "ARC":
            new.add(path)
    current = None
    for row in git(repo, "diff", "-U0", "-M", "--no-color", "--src-prefix=a/", "--dst-prefix=b/", base, "--").splitlines():
        if row.startswith("+++ "):
            current = row[6:].rstrip("\t") if row.startswith("+++ b/") else None
        elif row.startswith("@@") and current in lines:
            start, _, count = re.search(r"\+(\d+)(,(\d+))?", row).groups()
            lines[current].update(range(int(start), int(start) + int(1 if count is None else count)))
    for path in git(repo, "ls-files", "--others", "--exclude-standard", "-z").split("\0"):
        if path:
            lines[path] = None
            new.add(path)
    return lines, deleted, new


def addon_of(repo, path):
    """The addon folder a path ships in, or None (tests, tools, docs and third-party libraries)."""
    parts = Path(path).parts
    if len(parts) < 2 or "libs" in parts or not (repo / parts[0] / f"{parts[0]}.toc").is_file():
        return None
    return parts[0]


def strip(source):
    """Source with comments and string contents blanked, keeping line numbers."""
    pattern = re.compile(r'--\[(=*)\[.*?\]\1\]|--[^\n]*|\[(=*)\[.*?\]\2\]|"(\\.|[^"\\\n])*"|\'(\\.|[^\'\\\n])*\'', re.S)
    def blank(match):
        text = match.group(0)
        rest = "\n" * text.count("\n")
        return text[0] * 2 + rest if text[0] in "\"'" else rest
    return pattern.sub(blank, source)


def load_snapshot(path=SNAPSHOT):
    api, events, legacy = {}, set(), set()
    if path.is_file():
        for row in path.read_text().splitlines():
            kind, _, rest = row.partition(" ")
            if kind == "ns":
                name, *members = rest.split()
                api[name] = set(members)
            elif kind == "event":
                events.add(rest)
            elif kind == "removed":
                legacy.add(rest)
    return api, events, legacy


def luac():
    found = shutil.which("luac5.1")
    if not found:
        raise SystemExit("guardrails: luac5.1 is required")
    return found


def bytecode(repo, path):
    """(compile error or None, [(op, line, name)], [(line of function, upvalue count)])."""
    result = subprocess.run([luac(), "-l", "-p", "--", path], cwd=repo, capture_output=True, text=True, errors="replace")
    if result.returncode:
        return result.stderr.strip(), [], []
    accesses = [(op, int(line), name) for line, op, name in
                re.findall(r"^\t\d+\t\[(\d+)\]\t(GETGLOBAL|SETGLOBAL)\s+[-\d ]+\t; (\S+)", result.stdout, re.M)]
    functions = [(int(line), int(count)) for line, count in
                 re.findall(r"^(?:main|function) <[^\n]*:(\d+),\d+>[^\n]*\n[^\n]*?(\d+) upvalues?,", result.stdout, re.M)]
    return None, accesses, functions


def toc_entries(toc):
    for number, row in enumerate(toc.read_text(errors="replace").splitlines(), 1):
        row = row.lstrip("\ufeff").strip()
        if row and not row.startswith("#"):
            yield number, row.split(" [")[0].replace("\\", "/")


def saved_variables(repo):
    names = set()
    for toc in repo.glob("*/*.toc"):
        for row in re.findall(r"^## SavedVariables[\w]*:(.*)$", toc.read_text(errors="replace"), re.M):
            names.update(part.strip() for part in row.split(",") if part.strip())
    return names


def check_manifests(repo, lines, deleted, new):
    findings = []
    addons = {addon_of(repo, p) for p in [*lines, *deleted]} - {None}
    for addon in sorted(addons):
        folder, toc = repo / addon, repo / addon / f"{addon}.toc"
        listed = {}
        for number, entry in toc_entries(toc):
            listed[entry.lower()] = number
            relative = f"{addon}/{entry}"
            touched = lines.get(f"{addon}/{addon}.toc", set())
            if not (folder / entry).is_file() and (touched is None or number in touched or relative in deleted):
                findings.append(Finding(f"{addon}/{addon}.toc", number, "toc-stale",
                                        f"lists {entry}, which does not exist. Fix: correct or remove the line"))
        included = set()
        for xml in folder.rglob("*.xml"):
            for ref in re.findall(r'file\s*=\s*"([^"]+)"', xml.read_text(errors="replace")):
                ref = ref.replace("\\", "/")
                included.add((xml.parent / ref).as_posix().lower())
                included.add((folder / ref).as_posix().lower())
        for path in sorted(new):
            if addon_of(repo, path) != addon or not path.endswith(".lua"):
                continue
            inside = path[len(addon) + 1:].lower()
            if inside not in listed and (repo / path).as_posix().lower() not in included:
                findings.append(Finding(path, 1, "toc-missing",
                                        f"new file is not listed in {addon}/{addon}.toc, so the game never loads it. "
                                        "Fix: add it below the files it uses"))
    return findings


def check_lua(repo, path, changed, snapshot, globals_ok):
    api, events, legacy = snapshot
    source = (repo / path).read_text(errors="replace")
    raw = source.split("\n")
    code = strip(source).split("\n")
    findings = []

    def add(line, rule, message, warning=False):
        findings.append(Finding(path, line, rule, message, warning))

    error, accesses, functions = bytecode(repo, path)
    if error:
        match = re.search(r":(\d+):\s*(.*)", error)
        add(int(match.group(1)) if match else 1, "lua-compile",
            f"does not compile under Lua 5.1: {match.group(2) if match else error}")
        return findings
    shipped = addon_of(repo, path)
    if not shipped:
        return findings
    for line, count in functions:
        if count >= 55:
            add(max(line, 1), "upvalue-limit", f"function has {count} of Lua 5.1's 60 upvalues. "
                "Fix: group related locals into a table", warning=True)
    every = changed is None
    touched = lambda number: every or number in changed

    late = {}
    for number, row in enumerate(code, 1):
        match = re.match(r"local\s+(?:function\s+([A-Za-z_]\w*)|([A-Za-z_]\w*(?:\s*,\s*[A-Za-z_]\w*)*))", row)
        if match:
            for name in (match.group(1) or match.group(2)).split(","):
                name = name.strip()
                if not re.search(rf"=.*(?<![\w.:]){name}\b", row):
                    late.setdefault(name, number)

    def guarded(number, name):
        around = "\n".join(code[max(number - 3, 0):number])
        escaped = re.escape(name)
        return bool(re.search(rf"(\bif|\band|\bor|\bnot|=)\s*\(?\s*{escaped}\s*(then|and|or|\)|$)|{escaped}\s+and\b", around, re.M))

    for op, number, name in accesses:
        if not touched(number):
            continue
        if op == "SETGLOBAL":
            if not (name in globals_ok or name.startswith(("SLASH_", "BINDING_", "TwichUI"))):
                add(number, "accidental-global", f"writes the global '{name}'. Fix: declare it local, "
                    "or publish it on R")
        elif name in late and number < late[name] and len(raw) >= number:
            add(number, "late-local", f"reads '{name}' as a global, but it is a local declared later at line "
                f"{late[name]}, so this is nil. Fix: declare it above this use")
        elif name in legacy and not guarded(number, name):
            add(number, "removed-api", f"'{name}' is not a Forever global. Use {LEGACY.get(name, 'the C_ API')}")

    for number, row in enumerate(code, 1):
        if not touched(number):
            continue
        for namespace, member in re.findall(r"(?<![\w.:])(C_\w+)\.(\w+)", row):
            if api and member not in api.get(namespace, ()) and not guarded(number, f"{namespace}.{member}"):
                add(number, "unknown-api", f"{namespace}.{member} is not in the Forever client source. Fix: check "
                    "docs/forever-api.md (refresh the snapshot if the client changed)")
        if events:
            for event in re.findall(r"(?:\bR:O(?:n|ff)\(|(?<!pcall\()\bRegister(?:Unit)?Event\()\s*[\"']([A-Z0-9_]+)[\"']",
                                    raw[number - 1] if row.strip() else ""):
                if event not in events:
                    add(number, "unknown-event", f"'{event}' is not a Forever event. Fix: look it up in "
                        "Blizzard_APIDocumentationGenerated")
        if re.match(r"\s", row) and re.search(r"\bR:On\([^,]*,\s*function\b", row):
            deferral = "PLAYER_REGEN_" in raw[number - 1] and any(
                "InCombatLockdown" in before for before in code[max(number - 4, 0):number])
            add(number, "listener-closure", "registers a new anonymous listener every time this code runs, and R:Off "
                "cannot remove it. Fix: pass a named file-level function (fine only if this code runs once)",
                warning=not deferral)
        for rule, pattern, message in UNSAFE:
            if re.search(pattern, row):
                add(number, rule, message)
        if re.search(r"\bC_Timer\.(After|NewTimer|NewTicker)\b", row) and any(
                "InCombatLockdown" in before for before in code[max(number - 4, 0):number]):
            add(number, "combat-timer", "looks like a timer waiting out combat. Prefer a pending flag redone on "
                "PLAYER_REGEN_ENABLED", warning=True)
        if "/design/" not in path and LOCAL_STYLE.search(row):
            add(number, "local-style", "local color or backdrop. Design Studio factories and tokens come first "
                "(player-chosen and game data colors are fine)", warning=True)
        if re.search(r"=\s*[\w.]*\bStyle\.Apply\(", row):
            add(number, "border-padding", "Style.Apply returns the whole border thickness; lay content out with "
                "Style.ApplyInset (docs/dev-rules.md, EllesmereUI borders)", warning=True)

    kept = []
    findings = list({(f.line, f.rule, f.message): f for f in findings}.values())
    for finding in findings:
        allowed = None
        for number in (finding.line, finding.line - 1):
            match = EXCEPTION.search(raw[number - 1]) if 0 < number <= len(raw) else None
            if match and match.group(1) == finding.rule:
                allowed = match.group(2).strip(" -:")
        if allowed is None:
            kept.append(finding)
        elif len(allowed) < 8:
            finding.message = "an exception needs a reason: -- guardrail: allow " + finding.rule + " <why>"
            kept.append(finding)
    return kept


def run(repo, base, snapshot_path=SNAPSHOT):
    lines, deleted, new = changes(repo, base)
    snapshot = load_snapshot(snapshot_path)
    globals_ok = saved_variables(repo)
    findings = check_manifests(repo, lines, deleted, new)
    for path in sorted(lines):
        if path.endswith(".lua") and "libs" not in Path(path).parts and (repo / path).is_file() \
                and (lines[path] is None or lines[path] or path in new):
            findings.extend(check_lua(repo, path, lines[path], snapshot, globals_ok))
    return findings, sorted({*lines, *deleted})


def related_tests(repo, paths):
    """Offline tests that are themselves changed or that name a changed addon file."""
    tests, unmatched = set(), []
    contents = {t.name: t.read_text(errors="replace").replace("\\\\", "/").replace("\\", "/")
                for t in (repo / "tests").glob("test_*.*") if t.suffix in (".lua", ".py")}
    for path in paths:
        parts = Path(path).parts
        if len(parts) == 2 and parts[0] == "tests" and parts[1] in contents:
            tests.add(parts[1])
            continue
        if not path.endswith((".lua", ".py", ".toc")) or parts[0] in ("tests", "docs") or path.endswith(".toc"):
            continue
        needle = "/".join(parts[1:]) if len(parts) > 1 else path
        exact = re.compile(rf"(?<!\w){re.escape(needle)}(?!\w)")
        hits = [name for name, text in contents.items() if needle in text and exact.search(text)]
        tests.update(hits)
        if not hits:
            unmatched.append(path)
    return sorted(tests), unmatched


def narrowest_group(repo, path):
    """The test group with the fewest syntax files that covers path, or None."""
    groups = repo / "tests/groups.json"
    if not groups.is_file():
        return None
    found = []
    for name, spec in json.loads(groups.read_text()).items():
        files = {f.relative_to(repo).as_posix() for pattern in spec["syntax"] for f in repo.glob(pattern)}
        if path in files and spec["tests"]:
            found.append((len(files), name))
    return min(found)[1] if found else None


def run_tests(repo, tests):
    sys.path.insert(0, str(repo / "tools"))
    import test_runner
    return subprocess.call([sys.executable, "-B", "-c",
                            "import sys, pathlib, tempfile; sys.path.insert(0, sys.argv[1]); import test_runner as t\n"
                            "repo = pathlib.Path(sys.argv[2]); out = pathlib.Path(tempfile.mkdtemp(prefix='twichui-guard-')); (out / 'tmp').mkdir()\n"
                            "rows = t.run_tests(repo, sys.argv[3:], 2, out, t.Processes(), 300)\n"
                            "bad = sum(1 for r in rows if not r['passed'])\n"
                            "print(f'{len(rows) - bad}/{len(rows)} targeted tests passed'); raise SystemExit(bool(bad))",
                            str(Path(test_runner.__file__).parent), str(repo), *tests])


def update_api(source, target=SNAPSHOT):
    addons = source / "Interface" / "AddOns"
    docs = addons / "Blizzard_APIDocumentationGenerated"
    if not docs.is_dir():
        raise SystemExit(f"guardrails: {source} is not a wow-ui-source checkout")
    api, events, documented = {}, set(), set()
    for file in docs.glob("*.lua"):
        text = file.read_text(errors="replace")
        header = re.search(r'Namespace = "(\w+)"', text.split("Functions", 1)[0])
        events.update(re.findall(r'LiteralName = "([A-Z0-9_]+)"', text))
        for match in re.finditer(r'Name = "(\w+)",\s*Type = "Function",(\s*Namespace = "(\w*)",)?', text):
            namespace = match.group(3) if match.group(2) else (header.group(1) if header else "")
            if namespace.startswith("C_"):
                api.setdefault(namespace, set()).add(match.group(1))
            elif not namespace:
                documented.add(match.group(1))
    defined = set()
    for file in addons.rglob("*.lua"):
        text = file.read_text(errors="replace")
        for namespace, member in re.findall(r"(?<![\w.:])(C_\w+)\.(\w+)", text):
            api.setdefault(namespace, set()).add(member)
        events.update(re.findall(r'Register(?:Unit)?Event\(\s*"([A-Z0-9_]+)"', text))
        # Deprecation fallbacks only exist behind a CVar, so they do not count as available.
        if "Deprecat" not in file.as_posix():
            defined.update(a or b for a, b in re.findall(r"^(?:function\s+(\w+)\s*\(|(\w+)\s*=)", text, re.M))
    removed = sorted(name for name in LEGACY if name not in documented and name not in defined)
    version = (source / "version.txt").read_text().strip() if (source / "version.txt").is_file() else "unknown"
    commit = (git(source, "rev-parse", "HEAD", check=False) or "unknown").strip()
    rows = [f"# Generated by tools/guardrails.py --update-api from Gethe/wow-ui-source (forever).",
            f"# client {version} commit {commit}. Names only; do not edit or load into agent context."]
    rows += [f"ns {name} {' '.join(sorted(api[name]))}" for name in sorted(api)]
    rows += [f"event {name}" for name in sorted(events)]
    rows += [f"removed {name}" for name in removed]
    target.write_text("\n".join(rows) + "\n")
    print(f"{target.name}: client {version}, {len(api)} namespaces, {len(events)} events, {len(removed)} removed globals")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--base", help="compare with this commit (default: merge base with origin/main)")
    parser.add_argument("--repo", type=Path, default=ROOT)
    parser.add_argument("--test", action="store_true", help="run the offline tests that name the changed files")
    parser.add_argument("--update-api", type=Path, metavar="WOW_UI_SOURCE")
    args = parser.parse_args(argv)
    if args.update_api:
        update_api(args.update_api.resolve())
        return 0
    repo = args.repo.resolve()
    base = args.base
    if not base or set(base) == {"0"} or git(repo, "rev-parse", "--verify", base + "^{commit}", check=False) is None:
        if base:
            print(f"guardrails: base {base} is not available; using the default")
        base = default_base(repo)
    findings, paths = run(repo, base)
    for finding in findings:
        print(finding)
    errors = sum(1 for f in findings if not f.warning)
    print(f"guardrails: {len(paths)} changed files, {errors} errors, {len(findings) - errors} warnings"
          f" (base {base[:10]})")
    tests, unmatched = related_tests(repo, paths)
    status = 0
    if args.test and tests:
        status = run_tests(repo, tests)
    elif tests:
        shown = " ".join(tests[:8]) + (f" and {len(tests) - 8} more" if len(tests) > 8 else "")
        print(f"targeted tests ({len(tests)}; add --test to run): {shown}")
    if unmatched:
        groups = sorted({g for g in (narrowest_group(repo, p) for p in unmatched) if g})
        print(f"no test names {len(unmatched)} changed file(s); " + (
            "run " + "; ".join(f"./tests/run.sh development {g}" for g in groups[:4]) if groups else
            f"choose a group with ./tests/run.sh --recommend '{unmatched[0]}'"))
    return 1 if errors else status


if __name__ == "__main__":
    raise SystemExit(main())
