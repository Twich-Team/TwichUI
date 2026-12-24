#!/usr/bin/env python3
"""Fetches the game art a simulator run asked for, from Blizzard's public CDN (docs/simulator-lab.md "Game art").

    python3 tools/simlab/art.py LAB_FOLDER [LOG_OR_FOLDER...]

With no logs it only prepares: the file name list and the current build's indices (about 450 MB, once per build).
tools/simlab/sim.sh does both by itself.

The simulator logs "asset-cache miss: fdid N not cached at PATH" for every file it could not read. This reads those
lines from the logs and writes each file to PATH, inside the lab. Only files asked for are stored. Exit status 10
means files the logs missed are there now, so render again. The art is
Blizzard's: it stays in the lab, never in the repository or a package.
"""
import concurrent.futures, pathlib, re, struct, sys, urllib.request, zlib

PRODUCT = "wowf"  # WoW: Forever
VERSIONS = f"https://us.version.battle.net/v2/products/{PRODUCT}/versions"
CDN = "https://level3.ssl.blizzard.com/tpr/wow"
LISTFILE = "https://github.com/wowdev/wow-listfile/releases/latest/download/community-listfile.csv"
MISS = re.compile(r"asset-cache miss: fdid (\d+) not cached at (\S.*?), extracting")


def get(url, start=None, size=None):
    request = urllib.request.Request(url, headers={"User-Agent": "simlab-art"})
    if start is not None:
        request.add_header("Range", f"bytes={start}-{start + size - 1}")
    for attempt in range(4):
        try:
            with urllib.request.urlopen(request, timeout=120) as response:
                return response.read()
        except OSError:
            if attempt == 3:
                raise


def cdn(kind, key, suffix="", **kw):
    return get(f"{CDN}/{kind}/{key[:2]}/{key[2:4]}/{key}{suffix}", **kw)


def cached(store, name, make):
    path = store / name
    if not path.exists():
        part = path.with_name(path.name + ".part")
        part.write_bytes(make())
        part.rename(path)
    return path.read_bytes()


def blte(data):
    """Decodes Blizzard's container. Encrypted chunks are refused."""
    assert data[:4] == b"BLTE", "not BLTE"
    header = struct.unpack_from(">I", data, 4)[0]
    if header:
        count = int.from_bytes(data[9:12], "big")
        sizes = [struct.unpack_from(">I", data, 12 + 24 * i)[0] for i in range(count)]
    else:
        sizes = [len(data) - 8]
    out, at = [], header or 8
    for size in sizes:
        mode, body = data[at:at + 1], data[at + 1:at + size]
        if mode not in (b"N", b"Z"):
            raise ValueError(f"chunk mode {mode!r} (encrypted or unknown)")
        out.append(body if mode == b"N" else zlib.decompress(body))
        at += size
    return b"".join(out)


def encoding_keys(data, wanted):
    """content key -> (encoded key) for the wanted content keys."""
    assert data[:2] == b"EN"
    page_kb, _, pages, _, _, especs = struct.unpack_from(">HHIIBI", data, 5)
    start = 22 + especs + pages * 32
    found = {}
    for page in range(pages):
        at, end = start + page * page_kb * 1024, start + (page + 1) * page_kb * 1024
        while at + 22 <= end and data[at]:
            count = data[at]
            ckey = data[at + 6:at + 22]
            if ckey in wanted:
                found[ckey] = data[at + 22:at + 38]
            at += 22 + 16 * count
    return found


def root_keys(data, wanted):
    """file id -> content key for the wanted file ids, preferring the enUS entry."""
    assert data[:4] == b"TSFM", "unknown root format"
    header, version, total, named = struct.unpack_from("<IIII", data, 4)
    found, ranks, at = {}, {}, header
    while at < len(data):
        if version >= 2:
            count, locale, flags1, flags2, flags3 = struct.unpack_from("<IIIIB", data, at)
            flags, at = flags1 | flags2 | (flags3 << 17), at + 17
        else:
            count, flags, locale = struct.unpack_from("<III", data, at)
            at += 12
        deltas = struct.unpack_from(f"<{count}I", data, at)
        at += 4 * count
        keys, at = at, at + 16 * count
        if not (flags & 0x10000000 and total != named):
            at += 8 * count
        rank, fdid = (1 if locale & 0x2 else 0), -1
        for i, delta in enumerate(deltas):
            fdid += delta + 1
            if fdid in wanted and rank >= ranks.get(fdid, -1):
                found[fdid], ranks[fdid] = data[keys + 16 * i:keys + 16 * i + 16], rank
    return found


def archive_places(store, archives, wanted):
    """encoded key -> (archive, offset, size). The indices are downloaded once (the slow part of a first run)."""
    def scan(archive):
        data = cached(store, archive + ".index", lambda: cdn("data", archive, ".index"))
        found = {}
        # 4 KB pages of 24-byte entries; a table of contents and a footer follow and match no wanted key.
        for page in range(0, len(data) - 4095, 4096):
            for at in range(page, page + 4096 - 23, 24):
                key = data[at:at + 16]
                if key in wanted:
                    size, offset = struct.unpack_from(">II", data, at + 16)
                    found[key] = (archive, offset, size)
        return found
    places = {}
    with concurrent.futures.ThreadPoolExecutor(16) as pool:
        for found in pool.map(scan, archives):
            places.update(found)
    return places


def config(text):
    return {k.strip(): v.split() for k, _, v in (line.partition("=") for line in text.splitlines()) if v}


def build_index(store):
    """The current build's encoding and root tables and archive list, downloaded once per build."""
    rows = [line.split("|") for line in get(VERSIONS).decode().splitlines() if line.startswith("us|")]
    build_key, cdn_key, version = rows[0][1], rows[0][2], rows[0][5]
    build = config(cached(store, build_key, lambda: cdn("config", build_key)).decode())
    archives = config(cached(store, cdn_key, lambda: cdn("config", cdn_key)).decode())["archives"]
    encoding_ekey, root_ckey = build["encoding"][1], build["root"][0]

    def encoding():
        return cached(store, encoding_ekey, lambda: blte(cdn("data", encoding_ekey)))

    def root_ekey():
        key = bytes.fromhex(root_ckey)
        return encoding_keys(encoding(), {key})[key]

    ekey = cached(store, root_ckey + ".root-ekey", root_ekey).hex()
    root = cached(store, ekey, lambda: blte(cdn("data", ekey)))
    return version, encoding, root, archives


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    lab = pathlib.Path(sys.argv[1]).resolve()
    assert (lab / ".simlab-lab").exists(), f"{lab} is not a simulator lab"
    art = lab / "art"                       # downloads shared between runs; tools/simlab/sim.sh gives it to the simulator
    cache = lab / "xdg/cache/wow-ui-sim/casc-extract"
    store = art / "cdn"
    store.mkdir(parents=True, exist_ok=True)
    listfile = art / "community-listfile.csv"
    unavailable = art / "unavailable"       # files this build does not hold, so they are not asked for again
    gone = set(unavailable.read_text().split("\n")) if unavailable.exists() else set()

    seen, missing = set(), {}
    for arg in map(pathlib.Path, sys.argv[2:]):
        for log in (arg.rglob("*.log") if arg.is_dir() else [arg]):
            for fdid, path in MISS.findall(log.read_text(errors="replace")):
                # The path is inside the sandbox, which may name the lab differently: keep only the part in casc-extract.
                _, marker, relative = path.partition("/casc-extract/")
                if marker and not relative.startswith("/") and ".." not in relative.split("/"):
                    seen.add(relative)
                    if relative not in gone and not (cache / relative).exists():
                        missing[relative] = int(fdid)
    for sentinel in cache.rglob("*.missing"):
        sentinel.unlink(missing_ok=True)

    def arrived():                          # also true when a run in parallel fetched them
        return 10 if any((cache / relative).exists() for relative in seen) else 0

    if len(sys.argv) > 2 and not missing:
        return arrived()
    if not listfile.exists():               # the simulator needs it to turn texture paths into file ids
        print("art: downloading the game's file name list (first run only)", flush=True)
        cached(art, listfile.name, lambda: get(LISTFILE))
    version, encoding, root, archives = build_index(store)
    if len(sys.argv) == 2:
        if not all((store / (a + ".index")).exists() for a in archives):
            print(f"art: downloading the indices of {PRODUCT} {version} (once per build)", flush=True)
            archive_places(store, archives, set())
        return 0

    ckeys = root_keys(root, set(missing.values()))
    ekeys = encoding_keys(encoding(), set(ckeys.values()))
    places = archive_places(store, archives, set(ekeys.values()))

    def fetch(item):
        relative, fdid = item
        try:
            ekey = ekeys[ckeys[fdid]]
            if ekey in places:
                archive, offset, size = places[ekey]
                data = blte(cdn("data", archive, start=offset, size=size))
            else:                           # a loose file
                data = blte(cdn("data", ekey.hex()))
            out = cache / relative
            out.parent.mkdir(parents=True, exist_ok=True)
            out.write_bytes(data)
            return "stored"
        except (KeyError, ValueError):      # not in this build, or encrypted
            return "gone"
        except OSError as error:
            print(f"art: WARNING could not download {relative}: {error}")
            return "failed"

    with concurrent.futures.ThreadPoolExecutor(8) as pool:
        results = dict(zip(missing, pool.map(fetch, missing.items())))
    count = lambda what: sum(1 for result in results.values() if result == what)
    new = sorted(relative for relative, result in results.items() if result == "gone")
    if new:
        unavailable.write_text("\n".join(sorted(gone | set(new))))
    print(f"art: fetched {count('stored')} files of {version}"
          + (f"; {len(new)} are not in this build and stay blank" if new else ""))
    if count("failed"):
        print(f"art: WARNING {count('failed')} files failed to download and are BLANK in this run's screenshots")
        if not count("stored"):
            return 1
    return arrived()


if __name__ == "__main__":
    try:
        sys.exit(main())
    except OSError as error:
        sys.exit(f"art: {error}")
