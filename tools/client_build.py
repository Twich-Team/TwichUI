#!/usr/bin/env python3
"""Builds the addon folders for one game client into a staging directory .

  client_build.py --client forever|retail --out DIR [--repo DIR]

forever  the repository's folders as they are: the release's six (tools/release.py), TwichUI_DeveloperLab and TwichUI_TestLab.
retail   DEVELOPMENT ONLY. The files tools/retail/manifest.txt names, TOCs for interface 120107, the adapter in
         tools/retail/adapter and the art the included code names. Forever stays the only supported game.

Both stamp the git commit (plus -dirty) into "## X-Build" of the staged core .toc. Standard library only.
"""
import argparse
import re
import shutil
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import release  # noqa: E402  (the one list of released folders)

REPO = Path(__file__).resolve().parent.parent
CORE, SETTINGS = release.CORE, release.SETTINGS
LAB = "TwichUI_DeveloperLab"
STUDIO = "TwichUI_TestLab"   # holds the Design Studio (/tui dev design); development only, never released
CLIENTS = ("forever", "retail")
FOREVER_ADDONS = release.ADDONS + (LAB, STUDIO)
RETAIL_INTERFACE = "120107"
MANIFEST = "tools/retail/manifest.txt"
ADAPTER = "tools/retail/adapter"
# Adapter files: (file, addon, the .toc entry it follows; None: after everything)
ADAPTERS = (("Client.lua", CORE, "Core.lua"), ("Unsupported.lua", CORE, None), ("Settings.lua", SETTINGS, None))
ADAPTER_DIR = "retail"
# Header lines a development build does not take over: the client version, and CurseForge's project (an addon
# manager must not replace this build with a release).
DROPPED_HEADERS = ("Interface", "X-Curse-Project-ID", "X-Build")
SKIP = shutil.ignore_patterns("*:Zone.Identifier", "*.code-workspace", "__pycache__", ".git*")


class BuildError(Exception):
    pass


def commit(repo=REPO):
    def git(*args):
        r = subprocess.run(["git", *args], cwd=repo, capture_output=True, text=True)
        return r.stdout.strip() if r.returncode == 0 else None
    head = git("rev-parse", "--short=12", "HEAD")
    if not head:
        return "unknown"
    return head + ("-dirty" if git("status", "--porcelain", "--untracked-files=normal") else "")


def read_toc(path):
    """(header lines, entries with forward slashes) of a .toc."""
    headers, entries = [], []
    for raw in Path(path).read_text(encoding="utf-8-sig").splitlines():
        line = raw.strip()
        if line.startswith("##"):
            headers.append(line)
        elif line and not line.startswith("#"):
            entries.append(line.replace("\\", "/"))
    return headers, entries


def manifest(repo=REPO):
    """{addon: [.toc entries to load, in the .toc's order]}; refuses a line that matches nothing."""
    wanted = {}
    for raw in (Path(repo) / MANIFEST).read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        addon, _, pattern = line.partition("/")
        wanted.setdefault(addon, []).append(pattern)
    selected = {}
    for addon, patterns in wanted.items():
        _, entries = read_toc(Path(repo) / addon / f"{addon}.toc")
        take = set()
        for pattern in patterns:
            if pattern == "*":
                found = entries
            elif pattern.endswith("/*"):
                found = [e for e in entries if e.startswith(pattern[:-1])]
            else:
                found = [e for e in entries if e == pattern]
            if not found:
                raise BuildError(f"{MANIFEST}: {addon}/{pattern} is not in {addon}.toc")
            take.update(found)
        selected[addon] = [e for e in entries if e in take]
    return selected


def media_folders(repo, selected):
    """The media the included code names, as (addon, path under media). The core's art is also what the other
    addons point into (R.PATH)."""
    named = set()
    for addon, entries in selected.items():
        for entry in entries:
            text = (Path(repo) / addon / entry).read_text(encoding="utf-8-sig", errors="replace")
            for name in re.findall(r"media(?:\\\\|\\|/)+([A-Za-z0-9_-]+)", text, re.I):
                named.add(name.lower())
    found = []
    for addon in selected:
        media = Path(repo) / addon / "media"
        if media.is_dir():
            found += [(addon, child.name) for child in sorted(media.iterdir())
                      if child.name.lower() in named or child.stem.lower() in named]
    return found


def stamp(toc, build):
    text = toc.read_text(encoding="utf-8-sig")
    line = f"## X-Build: {build}"
    text, n = re.subn(r"^## X-Build:.*$", line, text, flags=re.M)
    if not n:
        text = re.sub(r"^(## Version:.*)$", r"\1\n" + line, text, count=1, flags=re.M)
    toc.write_text(text, encoding="utf-8", newline="\n")


def build_forever(repo, out):
    for addon in FOREVER_ADDONS:
        source = Path(repo) / addon
        if not source.is_dir():
            raise BuildError(f"missing addon folder {addon}")
        shutil.copytree(source, out / addon, ignore=SKIP)
    return list(FOREVER_ADDONS)


def build_retail(repo, out):
    repo = Path(repo)
    selected = manifest(repo)
    for addon, entries in selected.items():
        headers, _ = read_toc(repo / addon / f"{addon}.toc")
        target = out / addon
        target.mkdir(parents=True)
        for entry in entries:
            (target / entry).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(repo / addon / entry, target / entry)
        order = list(entries)
        for name, where, after in ADAPTERS:
            if where != addon:
                continue
            if after is not None and after not in order:
                raise BuildError(f"the adapter {name} follows {after}, which the manifest leaves out")
            (target / ADAPTER_DIR).mkdir(exist_ok=True)
            shutil.copy2(repo / ADAPTER / name, target / ADAPTER_DIR / name)
            order.insert(order.index(after) + 1 if after else len(order), f"{ADAPTER_DIR}/{name}")
        lines = [f"## Interface: {RETAIL_INTERFACE}"]
        lines += [h for h in headers if h[2:].split(":", 1)[0].strip() not in DROPPED_HEADERS]
        lines += ["## X-Flavor: retail-development", ""]
        lines += [e.replace("/", "\\") for e in order]
        (target / f"{addon}.toc").write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
    for addon, name in media_folders(repo, selected):
        source, target = repo / addon / "media" / name, out / addon / "media" / name
        target.parent.mkdir(parents=True, exist_ok=True)
        if source.is_dir():
            shutil.copytree(source, target, ignore=SKIP)
        else:
            shutil.copy2(source, target)
    for notice in ("LICENSES", "licenses"):
        if (repo / CORE / notice).is_dir():
            shutil.copytree(repo / CORE / notice, out / CORE / notice, ignore=SKIP)
    return list(selected)


def build(client, out, repo=REPO):
    """Builds into out (which must be empty or absent). Returns (addon names, commit)."""
    out = Path(out)
    if client not in CLIENTS:
        raise BuildError(f"unknown client {client}")
    if out.exists() and any(out.iterdir()):
        raise BuildError(f"{out} is not empty")
    out.mkdir(parents=True, exist_ok=True)
    addons = (build_forever if client == "forever" else build_retail)(repo, out)
    build_id = commit(repo)
    stamp(out / CORE / f"{CORE}.toc", build_id)
    return addons, build_id


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--client", required=True, choices=CLIENTS)
    p.add_argument("--out", required=True)
    p.add_argument("--repo", default=str(REPO))
    a = p.parse_args(argv)
    try:
        addons, build_id = build(a.client, a.out, a.repo)
    except (BuildError, OSError) as e:
        print(f"client_build: {e}", file=sys.stderr)
        return 1
    print(f"{a.client} build {build_id}: {', '.join(addons)} in {a.out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
