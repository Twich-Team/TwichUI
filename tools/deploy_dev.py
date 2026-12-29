#!/usr/bin/env python3
"""Puts a development build of this working tree into your own game.

  deploy_dev.py (--forever | --retail | --all) [--wow-root DIR] [--dry-run]

The World of Warcraft folder (the one holding _forever_ and _retail_) is taken from, in order: --wow-root,
TWICHUI_WOW_ROOT, "wow_root" in ~/.config/twichui/deploy.json, and the usual macOS and WSL install locations.
One client's folder can be named by itself: TWICHUI_FOREVER_DIR / TWICHUI_RETAIL_DIR, or "forever" / "retail" in the
config file. TWICHUI_DEPLOY_CONFIG names another config file.

Only TwichUI's own addon folders are written; each gets a marker file. A folder of the same name that is not
TwichUI's, or that is a link, stops the deploy before anything changes. Saved variables (WTF) are never read or
written: each client keeps its own. The Retail build is for development only (tools/client_build.py).
"""
import argparse
import json
import os
import shutil
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import client_build  # noqa: E402

MARKER = ".twichui-deploy.json"
FOLDERS = {"forever": "_forever_", "retail": "_retail_"}
PLACES = ("Program Files (x86)/World of Warcraft", "Program Files/World of Warcraft", "World of Warcraft",
          "Games/World of Warcraft", "Blizzard/World of Warcraft")
DRIVES = ("/mnt/c", "/mnt/d")
MAC_WOW_ROOT = Path("/Applications/World of Warcraft")


class DeployError(Exception):
    pass


def settings(env):
    path = Path(env.get("TWICHUI_DEPLOY_CONFIG") or Path(env.get("HOME", "~")).expanduser() / ".config/twichui/deploy.json")
    if not path.exists():
        return {}
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError) as e:
        raise DeployError(f"can't read {path}: {e}")
    if not isinstance(data, dict):
        raise DeployError(f"{path} must hold a JSON object")
    return data


def has_client_executable(folder):
    return any((folder / name).is_file() for name in (
        "Wow.exe", "World of Warcraft.app/Contents/MacOS/World of Warcraft"))


def find(client, wow_root, env, config, drives=DRIVES):
    """The client's folder (.../_retail_), or an error that says where was looked."""
    folder = FOLDERS[client]
    named = None if wow_root else env.get(f"TWICHUI_{client.upper()}_DIR") or config.get(client)
    root = wow_root or env.get("TWICHUI_WOW_ROOT") or config.get("wow_root")
    if named:
        candidates = [Path(named).expanduser()]
    elif root:
        candidates = [Path(root).expanduser() / folder]
    else:
        candidates = [Path(d) / place / folder for d in drives for place in PLACES]
        if sys.platform == "darwin":
            candidates.insert(0, MAC_WOW_ROOT / folder)
    for candidate in candidates:
        if candidate.is_dir():
            return candidate
    looked = "\n  ".join(str(c) for c in candidates)
    raise DeployError(
        f"{client.capitalize()} was not found. Looked for:\n  {looked}\n"
        f"Name your game folder with --wow-root (the folder holding {folder}), TWICHUI_WOW_ROOT, or \"wow_root\" in "
        "~/.config/twichui/deploy.json. From WSL a Windows drive is under /mnt, such as "
        "\"/mnt/d/World of Warcraft\". The client also has to be installed.")


def build_info(root):
    """[(product, version)] from the install's .build.info; None when there is none to read."""
    path = root / ".build.info"
    if not path.is_file():
        return None
    rows = [line.split("|") for line in path.read_text(encoding="utf-8", errors="replace").splitlines() if line]
    if not rows:
        return None
    columns = [c.split("!")[0] for c in rows[0]]
    out = []
    for row in rows[1:]:
        entry = dict(zip(columns, row))
        out.append((entry.get("Product", ""), entry.get("Version", "")))
    return out


def verify(client, folder):
    """The client's AddOns folder and its installed version, after checking the folder really is that client."""
    folder = folder.resolve()
    if folder.name.lower() != FOLDERS[client]:
        raise DeployError(f"{folder} is not a {FOLDERS[client]} folder, so it is not taken for {client.capitalize()}")
    addons = folder / "Interface" / "AddOns"
    if addons.is_symlink() or addons.parent.is_symlink():
        raise DeployError(f"{addons} or its parent is a link")
    if not addons.is_dir() and (addons.exists() or not has_client_executable(folder)):
        raise DeployError(f"{addons} does not exist. Start {client.capitalize()} once, or make the folder, and try again.")
    info = build_info(folder.parent)
    version = None
    if info is not None:
        if client == "retail":
            matches = [v for p, v in info if p.lower() == "wow"]
        else:
            matches = [v for p, v in info if v.startswith("1.6") or p.lower().startswith("wowf")]
        if not matches:
            raise DeployError(f"{folder.parent / '.build.info'} lists no installed {client.capitalize()} client")
        version = matches[0]
    return addons, version


def ours(target):
    """Whether an existing folder is one of TwichUI's: it has our marker, or its .toc says so."""
    if (target / MARKER).is_file():
        return True
    toc = target / f"{target.name}.toc"
    if not toc.is_file():
        return False
    headers, _ = client_build.read_toc(toc)
    return any(h.startswith("## Author: twichie") for h in headers) and any("Twich" in h for h in headers
                                                                           if h.startswith("## Title:"))


def check_targets(addons_dir, names):
    for name in names:
        target = addons_dir / name
        if target.is_symlink():
            raise DeployError(f"{target} is a link. It is left alone; remove it yourself if a copy should take its place.")
        if target.exists() and not (target.is_dir() and ours(target)):
            raise DeployError(f"{target} does not look like TwichUI's, so nothing was changed.")


def install(stage, addons_dir, names, client, commit):
    """Swaps each folder in whole: copied beside the old one first, so a failed copy leaves what was there."""
    work = Path(tempfile.mkdtemp(prefix=".twichui-deploy-", dir=addons_dir))   # the game ignores dot folders
    try:
        for name in names:
            shutil.copytree(stage / name, work / "new" / name)
            (work / "new" / name / MARKER).write_text(json.dumps(
                {"tool": "tools/deploy_dev.py", "client": client, "commit": commit}) + "\n", encoding="utf-8")
        (work / "old").mkdir()
        for name in names:
            target = addons_dir / name
            if target.exists():
                os.replace(target, work / "old" / name)
            try:
                os.replace(work / "new" / name, target)
            except OSError:
                if (work / "old" / name).exists():
                    os.replace(work / "old" / name, target)
                raise
    finally:
        shutil.rmtree(work, ignore_errors=True)


def deploy(client, wow_root=None, dry_run=False, env=None, repo=client_build.REPO, log=print, drives=DRIVES):
    env = os.environ if env is None else env
    folder = find(client, wow_root, env, settings(env), drives)
    addons_dir, version = verify(client, folder)
    with tempfile.TemporaryDirectory(prefix="twichui-build-") as tmp:
        stage = Path(tmp) / client
        names, commit = client_build.build(client, stage, repo)
        check_targets(addons_dir, names)
        headers, _ = client_build.read_toc(stage / client_build.CORE / f"{client_build.CORE}.toc")
        found = dict(h[3:].split(": ", 1) for h in headers if ": " in h)
        log(f"{client.capitalize()}: TwichUI {found.get('Version', '?')} (release {found.get('X-Release', '?')}), "
            f"commit {commit}, for interface {found.get('Interface', '?')}")
        log(f"  to {addons_dir} (installed client: {version or 'no .build.info to say'})")
        for name in names:
            verb = "replaces" if (addons_dir / name).exists() else "adds"
            log(f"  {verb} {name}")
        if client == "retail":
            log("  development build: Retail is not a supported game")
        if dry_run:
            log("  dry run: nothing was written")
            return
        addons_dir.mkdir(parents=True, exist_ok=True)
        install(stage, addons_dir, names, client, commit)
        log("  done. Reload the game's interface (/reload), or restart it if addons were added.")


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    which = p.add_mutually_exclusive_group(required=True)
    for name in ("forever", "retail", "all"):
        which.add_argument(f"--{name}", dest="client", action="store_const", const=name)
    p.add_argument("--wow-root")
    p.add_argument("--dry-run", action="store_true")
    a = p.parse_args(argv)
    failed = False
    for client in (client_build.CLIENTS if a.client == "all" else (a.client,)):
        try:
            deploy(client, a.wow_root, a.dry_run)
        except (DeployError, client_build.BuildError, OSError) as e:
            print(f"deploy_dev: {e}", file=sys.stderr)
            failed = True
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
