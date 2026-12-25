#!/usr/bin/env python3
"""Packages one Performance Observatory session for analysis outside the game.

  diagnostics_export.py                              the newest session of any client
  diagnostics_export.py --list                       what is saved
  diagnostics_export.py --session 2 --baseline <an earlier package .zip or folder>

Reads <client>/WTF/Account/*/SavedVariables/TwichUI_DeveloperLab.lua (or --file) with sv_inspect's strict reader; the
file is never run. Only the fields docs/observatory-capture.md names are copied out, and account folder names and
user folder paths are replaced. Standard library only. See docs/observatory.md.
"""
import argparse
import json
import math
import os
import re
import shutil
import sys
import time
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import deploy_dev  # noqa: E402
import sv_inspect as sv  # noqa: E402

FILE = "TwichUI_DeveloperLab.lua"
SCHEMA = 1
FORMAT = "twichui-diagnostics"
MODES = ("passive", "diagnostic", "deep")
CLIENTS = ("forever", "retail")
SHOT_SECONDS = 5
NEAR_SECONDS = 2
MAX_FILE = 200 * 1048576
DEFAULT_PERCENT = 25.0
BUDGET_KEYS = ("frames", "modules", "memory", "events")
# TwichUI's operation prefixes, as observatory/Stats.lua names them
MODULES = {"actionbars": "Action Bars", "bindings": "Key bindings", "radial": "Radial menu", "glows": "Action bar glows",
           "reminders": "Rules (Reminders)", "style": "Style Engine", "settings": "Settings", "core": "Shared core",
           "devlab": "Developer Lab", "event": "Event callbacks without a scope"}
PERCENTILE_LABEL = "estimated: upper edge of a log histogram bucket (buckets are about 19% wide), capped at the worst frame"
LOW1_LABEL = "estimated: mean of the slowest 1% of frames, taken from the histogram buckets"


class ExportError(Exception):
    pass


# ---------------------------------------------------------------------------
# Reading the file as data
# ---------------------------------------------------------------------------
_ESCAPES = {b"a": b"\a", b"b": b"\b", b"f": b"\f", b"n": b"\n", b"r": b"\r", b"t": b"\t", b"v": b"\v",
            b"\\": b"\\", b'"': b'"', b"'": b"'", b"\n": b"\n", b"\r": b"\n"}
_ESCAPE = re.compile(rb"\\(\d{1,3}|\r\n|.)", re.S)


def _text(raw):
    def one(m):
        g = m.group(1)
        if g.isdigit():
            return bytes([int(g) % 256])
        return b"\n" if g == b"\r\n" else _ESCAPES.get(g, g)
    return _ESCAPE.sub(one, raw).decode("utf-8", errors="replace")


class Decoder(sv.Reader):
    """Builds Python values. Only used on data sv_inspect.read_variables has already accepted."""

    def value(self, depth):
        d = self.d
        c = d[self.i:self.i + 1]
        if c == b"{":
            return self.table(depth + 1)
        if c in (b'"', b"'"):
            start = self.i
            self.string()
            return _text(d[start + 1:self.i - 1])
        m = sv._LONG_OPEN.match(d, self.i)
        if m:
            self.long_string(m)
            body = d[m.end():self.i - len(m.group(1)) - 2]
            return body.lstrip(b"\r\n").decode("utf-8", errors="replace")
        m = sv._NUMBER.match(d, self.i)
        if m:
            self.i = m.end()
            raw = m.group()
            if b"#" in raw:
                return None
            if raw.lstrip(b"-").lower().startswith(b"0x"):
                return int(raw, 16)
            n = float(raw)
            if not math.isfinite(n):
                return None
            return int(n) if n == int(n) and abs(n) < 2 ** 53 else n
        m = sv._IDENT.match(d, self.i + (1 if c == b"-" else 0))
        word = m.group()
        self.i = m.end()
        if d.startswith(b"(ind)", self.i):
            self.i += 5
        return {b"true": True, b"false": False}.get(word)

    def table(self, depth):
        d = self.d
        self.i += 1
        out, position = {}, 0
        while True:
            self.ws()
            if d[self.i:self.i + 1] == b"}":
                self.i += 1
                break
            if d[self.i:self.i + 1] == b"[" and not sv._LONG_OPEN.match(d, self.i):
                self.i += 1
                self.ws()
                key = self.value(depth)
                self.ws()
                self.i += 1          # ]
                self.ws()
                self.i += 1          # =
                self.ws()
                out[key] = self.value(depth)
            else:
                m = sv._IDENT.match(d, self.i)
                if m and m.group() not in sv._WORDS:
                    self.i = m.end()
                    self.ws()
                    self.i += 1      # =
                    self.ws()
                    out[m.group().decode()] = self.value(depth)
                else:
                    position += 1
                    out[position] = self.value(depth)
            self.ws()
            if d[self.i:self.i + 1] in (b",", b";"):
                self.i += 1
        out = {k: v for k, v in out.items() if v is not None}
        if out and all(type(k) is int for k in out) and sorted(out) == list(range(1, len(out) + 1)):
            return [out[i] for i in range(1, len(out) + 1)]
        return out


def read_db(path):
    """The TwichUIDeveloperLabDB table of one file."""
    try:
        if path.stat().st_size > MAX_FILE:
            raise ExportError(f"{path.name} is too large to be the Developer Lab's saved data")
        data = path.read_bytes()
        if data.startswith(b"\xef\xbb\xbf"):
            data = data[3:]
        sv.read_variables(data)      # strict check first: anything that is not plain data stops here
        r = Decoder(data)
        r.ws()
        found = {}
        while r.i < len(data):
            m = sv._IDENT.match(data, r.i)
            r.i = m.end()
            r.ws()
            r.i += 1
            r.ws()
            found[m.group().decode()] = r.value(0)
            r.ws()
            if data[r.i:r.i + 1] == b";":
                r.i += 1
                r.ws()
    except sv.ParseError as e:
        raise ExportError(f"damaged or not plain saved data, nothing was run: {e}")
    except OSError as e:
        raise ExportError(f"can't read the file: {e.strerror}")
    except (ValueError, TypeError, AttributeError, RecursionError) as e:
        raise ExportError(f"damaged saved data: {type(e).__name__}")
    return found.get("TwichUIDeveloperLabDB")


def D(v):
    """A Lua table used as a record or map ([] and {} look the same in Lua)."""
    if isinstance(v, dict):
        return v
    if isinstance(v, list):
        return {i + 1: x for i, x in enumerate(v)}
    return {}


def L(v):
    """A Lua table used as a list; holes are dropped."""
    if isinstance(v, list):
        return v
    if isinstance(v, dict):
        return [v[k] for k in sorted(k for k in v if isinstance(k, int))]
    return []


def num(v, default=0):
    return v if isinstance(v, (int, float)) and not isinstance(v, bool) else default


def pick(table, *keys):
    t = D(table)
    return {k: t[k] for k in keys if k in t}


def sessions_of(db):
    obs = D(db).get("observatory")
    if not isinstance(obs, dict):
        raise ExportError("no Observatory data in this file (record a session, then /reload or log out)")
    if obs.get("schema") != SCHEMA:
        raise ExportError(f"unknown Observatory schema {obs.get('schema')!r}; this tool reads schema {SCHEMA}")
    raw = obs.get("sessions", [])
    if not (isinstance(raw, list) or raw == {}):
        raise ExportError("damaged Observatory data: 'sessions' is not a list")
    return L(raw)


def check_session(s):
    if not isinstance(s, dict):
        raise ExportError("damaged session: not a table")
    if s.get("schema") != SCHEMA:
        raise ExportError(f"unknown session schema {s.get('schema')!r}; this tool reads schema {SCHEMA}")
    for key, kind in (("uid", str), ("mode", str), ("client", dict), ("capture", dict), ("duration", (int, float)),
                      ("startedUnix", (int, float))):
        if not isinstance(s.get(key), kind):
            raise ExportError(f"damaged session: '{key}' is missing or has the wrong type")
    if s["mode"] not in MODES:
        raise ExportError(f"damaged session: unknown mode {s['mode']!r}")
    for key in ("frames", "timeline"):
        if not isinstance(s["capture"].get(key), dict):
            raise ExportError(f"damaged session: capture.{key} is missing")


# ---------------------------------------------------------------------------
# Finding files and sessions
# ---------------------------------------------------------------------------
def client_dirs(args, env=None):
    """[(client, folder)] for the game folders that exist."""
    env = os.environ if env is None else env
    wanted = [args.client] if args.client else list(CLIENTS)
    out = []
    root = sv.native(args.wow_root) if args.wow_root else None
    try:
        config = {} if root else deploy_dev.settings(env)
    except deploy_dev.DeployError as e:
        raise ExportError(str(e))
    for client in wanted:
        folder = deploy_dev.FOLDERS[client]
        if root:
            found = root if root.name.lower() == folder else root / folder
        else:
            try:
                found = deploy_dev.find(client, None, env, config)
            except deploy_dev.DeployError:
                found = next((sv.native(p) / folder for p in sv.DEFAULT_ROOTS if (sv.native(p) / folder).is_dir()), None)
        if found and found.is_dir():
            out.append((client, found))
    return out


def account_names(dirs):
    names = set()
    for _, folder in dirs:
        base = folder / "WTF" / "Account"
        if base.is_dir():
            names.update(p.name for p in base.iterdir() if p.is_dir() and p.name != "SavedVariables")
    return names


def sources(args):
    """([(client or None, client folder or None, file)], account folder names to scrub)."""
    if args.file:
        path = sv.native(args.file)
        if not path.is_file():
            raise ExportError("--file does not name a file")
        full = path.resolve()
        parts = [p.lower() for p in full.parts]
        client, folder, names = None, None, set()
        if len(parts) >= 6 and parts[-2] == "savedvariables" and parts[-4] == "account" and parts[-5] == "wtf":
            folder = full.parents[4]
            client = next((c for c, f in deploy_dev.FOLDERS.items() if f == folder.name.lower()), None)
            names = account_names([(client, folder)])
        for p in (Path(args.file), full):
            seg = p.parts
            names.update(seg[i + 1] for i in range(len(seg) - 2) if seg[i].lower() == "account")
        return [(client, folder, path)], names
    dirs = client_dirs(args)
    if not dirs:
        raise ExportError("World of Warcraft was not found. Pass --wow-root (the folder holding _forever_ and _retail_) "
                          "or --file.")
    out = []
    for client, folder in dirs:
        base = folder / "WTF" / "Account"
        if not base.is_dir():
            continue
        for account in sorted(p for p in base.iterdir() if p.is_dir()):
            if args.account and account.name.lower() != args.account.lower():
                continue
            path = account / "SavedVariables" / FILE
            if path.is_file():
                out.append((client, folder, path))
    if not out:
        raise ExportError(f"no {FILE} found. Record with /tui dev obs start, then /reload or log out.")
    return out, account_names(dirs)


def collect_sessions(args):
    """Newest first: [{session, client, folder, db}], names to scrub, and problems met."""
    found, problems = [], []
    files, names = sources(args)
    for client, folder, path in files:
        try:
            db = read_db(path)
            for s in sessions_of(db):
                actual = client or D(D(s).get("client")).get("flavor") or "unknown"
                if args.client and actual != args.client:
                    continue
                found.append({"session": s, "client": actual, "folder": folder, "db": db})
        except ExportError as e:
            problems.append(f"{client or 'file'}: {e}")
    found.sort(key=lambda f: num(D(f["session"]).get("startedUnix")), reverse=True)
    if not found:
        raise ExportError("; ".join(problems) or "no saved sessions (record one, then /reload or log out)")
    return found, names, problems


def choose(found, wanted):
    if not wanted:
        return found[0]
    for f in found:
        if D(f["session"]).get("uid") == wanted:
            return f
    if wanted.isdigit() and 1 <= int(wanted) <= len(found):
        return found[int(wanted) - 1]
    raise ExportError(f"no session '{wanted}' (see --list)")


# ---------------------------------------------------------------------------
# Scrubbing
# ---------------------------------------------------------------------------
class Scrubber:
    def __init__(self, names):
        names = sorted((n for n in names if n and n.lower() != "savedvariables"), key=len, reverse=True)
        self.names = re.compile("|".join(re.escape(n) for n in names), re.I) if names else None
        self.patterns = [
            (re.compile(r"(WTF[\\/]+Account[\\/]+)[^\\/\s\"']+", re.I), r"\1<account>"),
            (re.compile(r"((?:[A-Za-z]:|/mnt/[a-z])?[\\/]+(?:Users|home)[\\/]+)[^\\/\s\"']+", re.I), r"\1<user>"),
            (re.compile(r"\b(?:Player|Creature|Pet|Vehicle|GameObject)-[0-9A-F]+(?:-[0-9A-F]+)+\b"), "<guid>"),
            (re.compile(r"\b[^\W\d_]{2,}#\d{4,6}\b"), "<battletag>"),
        ]

    def text(self, s):
        for pattern, repl in self.patterns:
            s = pattern.sub(repl, s)
        return self.names.sub("<account>", s) if self.names else s

    def __call__(self, v, keys=False):
        """Values are always scrubbed; keys only where they come from the data (not from this tool)."""
        if isinstance(v, str):
            return self.text(v)
        if isinstance(v, list):
            return [self(x, keys) for x in v]
        if isinstance(v, dict):
            return {(self.text(k) if keys and isinstance(k, str) else k): self(x, keys) for k, x in v.items()}
        return v


# ---------------------------------------------------------------------------
# What goes in the package
# ---------------------------------------------------------------------------
COLUMNS = ("t", "frames", "dtSum", "dtMax", "long", "core", "coreMax", "diag", "settings", "all", "work", "workMax",
           "events", "callbacks", "heap", "fps", "combat", "group", "gap", "mapShown", "settingsShown", "windowShown", "own")
OP_KEYS = ("id", "calls", "total", "self", "max", "min", "mean", "p50", "p95", "p99", "allocKB", "allocSelfKB",
           "allocMaxKB", "aborted", "reentered", "first", "last", "peak10s")


def buckets(table):
    """The capture's parallel arrays, with holes kept as null."""
    t = D(table)
    n = int(num(t.get("n")))
    out = {"n": n}
    if num(t.get("merged"), 0):
        out["merged"] = t["merged"]
    for field in COLUMNS:
        if field in t:
            col = D(t[field])
            out[field] = [col.get(i) for i in range(1, min(n, 20000) + 1)]
    return out


def context_events(events):
    return [pick(e, "t", "cat", "kind", "detail") for e in L(events)]


def errors_of(items):
    return [pick(e, "kind", "source", "text", "n", "first", "last", "combat", "ours") for e in L(items)]


def module_of(op_id):
    m = re.match(r"^([A-Za-z0-9_]+)[.:]", op_id)
    prefix = m.group(1) if m else op_id
    return MODULES.get(prefix, prefix)


def modules_of(ops, duration):
    by = {}
    for op in ops:
        name = module_of(str(op.get("id", "?")))
        m = by.setdefault(name, {"name": name, "selfMs": 0.0, "calls": 0, "maxMs": 0.0, "operations": []})
        m["selfMs"] += num(op.get("self"), num(op.get("total")))     # self times never overlap; inclusive ones do
        m["calls"] += num(op.get("calls"))
        m["maxMs"] = max(m["maxMs"], num(op.get("max")))
        m["operations"].append(op)
    out = sorted(by.values(), key=lambda m: (-m["selfMs"], m["name"]))
    for m in out:
        m["selfMsPerSecond"] = m["selfMs"] / duration if duration > 0 else None
        m["operations"].sort(key=lambda o: -num(o.get("self")))
    return out


def low1(frames):
    pairs = [L(p) for p in L(D(frames.get("hist")).get("buckets"))]
    pairs = sorted(([num(p[0]), num(p[1])] for p in pairs if len(p) == 2), reverse=True)
    total_n = sum(n for _, n in pairs)
    if not total_n:
        return None
    want = max(1, math.ceil(total_n * 0.01))
    left, total, worst = want, 0.0, num(frames.get("max"), math.inf)
    for upper, n in pairs:
        take = min(n, left)
        total += take * min(upper, worst)
        left -= take
        if left <= 0:
            break
    return 1000 / (total / want) if total > 0 else None


def performance(capture, duration, ops, events_total):
    frames = D(capture.get("frames"))
    count, ms = num(frames.get("count")), num(frames.get("ms"))
    memory = [pick(m, "t", "core", "settings", "diag", "heap") for m in L(capture.get("memory"))]
    growth = {}
    for key in ("heap", "core", "diag", "settings"):
        values = [(num(m.get("t")), m[key]) for m in memory if isinstance(m.get(key), (int, float))]
        if len(values) > 1:
            span = values[-1][0] - values[0][0]
            change = values[-1][1] - values[0][1]
            growth[key] = {"startKB": values[0][1], "endKB": values[-1][1], "changeKB": change,
                           "changeKBPerMinute": change / span * 60 if span > 0 else None,
                           "peakKB": max(v for _, v in values)}
    retained = capture.get("retained")
    o = D(capture.get("overhead"))
    calls = num(o.get("scopeCalls"), num(capture.get("scopeCalls")))
    scope_ms = num(o.get("perScopeMs")) * calls
    total = num(o.get("samplerMs")) + num(o.get("gaugeMs")) + num(o.get("memoryMs")) + scope_ms
    spikes = [pick(s, "t", "dt", "core", "all", "work", "top", "topMs", "combat", "before", "after", "diag", "diagRead")
              for s in L(frames.get("spikes"))]
    return {
        "frames": {
            "count": count, "measuredMs": ms, "avgFps": 1000 * count / ms if count and ms else None,
            "avgFpsLabel": "measured", "p50": frames.get("p50"), "p95": frames.get("p95"), "p99": frames.get("p99"),
            "percentileLabel": PERCENTILE_LABEL, "low1Fps": low1(frames), "low1Label": LOW1_LABEL,
            "maxMs": frames.get("max"), "maxLabel": "measured", "over": L(frames.get("over")),
            "thresholdsMs": L(frames.get("thresholds")),
        },
        "spikes": {"count": num(frames.get("spikeCount")), "thresholdMs": D(capture.get("config")).get("spikeMs"),
                   "kept": sorted(spikes, key=lambda s: -num(s.get("dt")))},
        "memory": {"growth": growth, "samples": memory,
                   "note": "Lua memory includes garbage not yet collected, so growth is not proof of a leak",
                   "retained": pick(retained, "startKB", "endKB", "growthKB") if retained else None},
        "modules": [{k: v for k, v in m.items() if k != "operations"} for m in modules_of(ops, duration)],
        "operationsTimed": bool(ops),
        "eventsPerMinute": events_total,
        "instrumentationOverhead": {
            "samplerMs": num(o.get("samplerMs")), "gaugeMs": num(o.get("gaugeMs")), "memoryMs": num(o.get("memoryMs")),
            "memoryWorstMs": num(o.get("memoryWorst")), "perScopeMs": o.get("perScopeMs"), "scopeCalls": calls,
            "scopeMsEstimated": scope_ms, "totalMs": total,
            "shareOfSessionPercent": total / (duration * 1000) * 100 if duration > 0 else None,
            "note": "sampler, gauge and memory time are measured; scope cost is calls times a calibrated empty scope",
        },
    }


def build(session, db, client):
    """The package's JSON documents, unscrubbed."""
    cap = D(session["capture"])
    duration = num(session.get("duration"))
    ops = []
    for raw in L(cap.get("ops")):
        op = pick(raw, *OP_KEYS)
        op["parents"] = [pick(p, "id", "calls") for p in L(D(raw).get("parents"))]
        op["exemplars"] = [pick(e, "ms", "at", "detail", "parent", "combat", "stack") for e in L(D(raw).get("exemplars"))]
        ops.append(op)
    counts = {str(k): v for k, v in D(session.get("eventCounts")).items() if isinstance(v, (int, float))}
    bus = [pick(e, "event", "received", "maxListeners", "callbacks", "total", "max") for e in L(cap.get("events"))]
    minutes = duration / 60

    def rate(n):
        return num(n) / minutes if minutes > 0 else None

    rates = {"client:" + k: rate(v) for k, v in counts.items()}
    rates.update({"twichui:" + str(e.get("event")): rate(e.get("received")) for e in bus})
    env = pick(cap.get("env"), "client", "build", "interface", "locale", "addonsInstalled", "addonsLoaded",
               "configFingerprint", "instance", "combatAtStart", "readAt")
    env["modulesOn"] = L(D(cap.get("env")).get("modulesOn"))
    env["twichuiAddons"] = [pick(a, "name", "version", "loaded") for a in L(D(cap.get("env")).get("addons"))]
    bookmarks = []
    for raw in L(session.get("bookmarks")):
        mark = pick(raw, "id", "t", "unix", "note", "combat", "screenshot")
        mark["context"] = pick(D(raw).get("context"), "instance", "difficulty", "group")
        mark["before"], mark["after"] = buckets(D(raw).get("before")), buckets(D(raw).get("after"))
        mark["events"] = context_events(D(raw).get("events"))
        mark["errors"] = errors_of(D(raw).get("errors"))
        bookmarks.append(mark)
    findings = []
    for raw in L(cap.get("findings")):
        f = pick(raw, "id", "title", "category", "severity", "confidence", "basis", "verify")
        for key in ("evidence", "limits", "window", "ids"):
            f[key] = L(D(raw).get(key))
        findings.append(f)
    probes = []
    for raw in L(D(db).get("probes")):
        p = pick(raw, "at", "combat", "checked")
        p["client"] = pick(D(raw).get("client"), "flavor", "version", "build", "interface", "project")
        for key in ("missing", "badEvents", "missingTemplates"):
            p[key] = L(D(raw).get(key))
        p["restrictions"] = D(D(raw).get("restrictions"))
        p["instance"] = pick(D(raw).get("instance"), "kind", "difficulty", "follower")
        probes.append(p)
    summary = {
        "uid": session["uid"], "name": session.get("name"), "mode": session["mode"], "startedAt": session.get("startedAt"),
        "startedUnix": session["startedUnix"], "durationSeconds": duration, "stopReason": session.get("stopReason"),
        "note": cap.get("note"), "pauses": [pick(p, "from", "to") for p in L(session.get("pauses"))],
        "bookmarkCount": len(bookmarks), "timelineDropped": num(session.get("timelineDropped")),
        "maxGroup": num(cap.get("maxGroup")), "errorCount": num(cap.get("errorCount")),
        "errorsDropped": num(cap.get("errorsDropped")), "warnings": num(cap.get("warnings")),
        "otherBlocked": num(cap.get("otherBlocked")), "errors": errors_of(cap.get("errors")),
        "errorNote": cap.get("errorNote"), "findings": findings,
        "truncated": {str(k): v for k, v in D(cap.get("truncated")).items() if v is True},
    }
    return {
        "environment": {
            "client": dict(pick(session.get("client"), "flavor", "version", "build", "interface", "project"), folder=client),
            "twichui": pick(session.get("twichui"), "version", "release", "build"),
            "display": pick(session.get("display"), "width", "height", "uiScale", "maxFPS", "maxFPSBk", "vsync",
                            "graphicsQuality"),
            "addons": L(session.get("addons")), "capture": env,
        },
        "session-summary": summary,
        "performance-summary": performance(cap, duration, ops, rates),
        "module-profiles": {"modules": modules_of(ops, duration),
                            "note": "selfMs never overlaps and may be added; 'total' is inclusive and must not be added"},
        "event-summary": {"durationSeconds": duration, "clientCounts": counts, "twichuiBus": bus, "perMinute": rates},
        "timeline": {
            "events": context_events(session.get("timeline")), "perSecond": buckets(cap.get("timeline")),
            "spikes": L(D(cap.get("frames")).get("spikes")) and [
                pick(s, "t", "dt", "work", "top", "topMs", "combat") for s in L(D(cap.get("frames")).get("spikes"))],
            "gaps": [pick(g, "t", "dt", "cause") for g in L(D(cap.get("frames")).get("gaps"))],
            "markers": [pick(m, "t", "kind", "label", "auto") for m in L(cap.get("markers"))],
            "pauses": [pick(p, "from", "to") for p in L(session.get("pauses"))],
        },
        "probes": {"probes": probes},
        "bookmarks": bookmarks,
    }


# ---------------------------------------------------------------------------
# Comparing with an earlier package
# ---------------------------------------------------------------------------
BASELINE_DOCS = ("manifest", "environment", "session-summary", "performance-summary", "module-profiles", "event-summary")


def load_baseline(path):
    path = sv.native(path)
    docs = {}
    try:
        if path.is_dir():
            for name in BASELINE_DOCS:
                docs[name] = json.loads((path / f"{name}.json").read_text(encoding="utf-8"))
        else:
            with zipfile.ZipFile(path) as z:      # read in memory, never extracted
                for name in BASELINE_DOCS:
                    hits = [i for i in z.infolist()
                            if i.filename.split("/")[-1] == f"{name}.json" and i.filename.count("/") <= 1]
                    if len(hits) != 1 or hits[0].file_size > MAX_FILE:
                        raise ExportError(f"--baseline is not a diagnostics package ({name}.json)")
                    docs[name] = json.loads(z.read(hits[0]))
    except (OSError, ValueError, zipfile.BadZipFile) as e:
        raise ExportError(f"can't read the --baseline package: {type(e).__name__}")
    manifest = docs["manifest"]
    if not isinstance(manifest, dict) or manifest.get("format") != FORMAT or manifest.get("schema") != SCHEMA:
        raise ExportError("--baseline is not a diagnostics package this tool reads")
    return docs


def load_budgets(path):
    budgets = {"default": DEFAULT_PERCENT}
    if path:
        try:
            given = json.loads(Path(path).read_text(encoding="utf-8"))
        except (OSError, ValueError) as e:
            raise ExportError(f"can't read --budgets: {type(e).__name__}")
        if not isinstance(given, dict) or any(k not in ("default",) + BUDGET_KEYS or not isinstance(v, (int, float))
                                              or v < 0 for k, v in given.items()):
            raise ExportError("--budgets holds percentages under: default, " + ", ".join(BUDGET_KEYS))
        budgets.update(given)
    return budgets


def compare(base, new, budgets):
    def threshold(kind):
        return budgets.get(kind, budgets["default"])

    rows = []

    def row(kind, name, before, after):
        r = {"kind": kind, "name": name, "baseline": before, "current": after, "changePercent": None, "flagged": False}
        if before is None or after is None:
            r["note"] = "only in one session" if before is not None or after is not None else "not recorded"
            r["flagged"] = (before is None) != (after is None) and kind in ("modules", "events")
        elif before == 0:
            r["flagged"] = after != 0
        else:
            r["changePercent"] = (after - before) / abs(before) * 100
            r["flagged"] = abs(r["changePercent"]) > threshold(kind)
        rows.append(r)

    notes = []
    benv, nenv = D(base["environment"]), D(new["environment"])
    bsum, nsum = D(base["session-summary"]), D(new["session-summary"])
    for label, a, b in (
            ("client", D(benv.get("client")).get("flavor"), D(nenv.get("client")).get("flavor")),
            ("client build", D(benv.get("client")).get("build"), D(nenv.get("client")).get("build")),
            ("resolution", [D(benv.get("display")).get(k) for k in ("width", "height")],
             [D(nenv.get("display")).get(k) for k in ("width", "height")]),
            ("mode", bsum.get("mode"), nsum.get("mode")),
            ("largest group size", bsum.get("maxGroup"), nsum.get("maxGroup"))):
        if a != b:
            notes.append(f"{label} differs ({a} then, {b} now)")

    bperf, nperf = D(base["performance-summary"]), D(new["performance-summary"])
    for key in ("p50", "p95", "p99", "avgFps", "low1Fps"):
        row("frames", key, D(bperf.get("frames")).get(key), D(nperf.get("frames")).get(key))

    def heap(perf):
        return D(D(D(perf.get("memory")).get("growth")).get("heap")).get("changeKBPerMinute")

    row("memory", "Lua heap growth, KB per minute", heap(bperf), heap(nperf))
    if bperf.get("operationsTimed") and nperf.get("operationsTimed"):
        bm = {m["name"]: m.get("selfMsPerSecond") for m in L(bperf.get("modules"))}
        nm = {m["name"]: m.get("selfMsPerSecond") for m in L(nperf.get("modules"))}
        for name in sorted(set(bm) | set(nm)):
            row("modules", f"{name}: self ms per second", bm.get(name), nm.get(name))
    else:
        notes.append("module CPU not compared: one session timed no operations")
    be, ne = D(bperf.get("eventsPerMinute")), D(nperf.get("eventsPerMinute"))
    for name in sorted(set(be) | set(ne)):
        row("events", f"{name} per minute", be.get(name), ne.get(name))

    def key(e):
        return (e.get("kind"), e.get("source"), e.get("text"))

    known = {key(e) for e in L(bsum.get("errors"))}
    fresh = [e for e in L(nsum.get("errors")) if key(e) not in known]
    blocked = [e for e in fresh if e.get("kind") in ("blocked", "forbidden")]
    return {
        "baseline": {"uid": bsum.get("uid"), "startedAt": bsum.get("startedAt"), "mode": bsum.get("mode"),
                     "twichui": D(benv.get("twichui"))},
        "comparable": not notes or all(n.startswith("module CPU") for n in notes),
        "differences": notes, "thresholdPercent": budgets,
        "flagged": [r for r in rows if r["flagged"]], "all": rows,
        "newErrors": [e for e in fresh if e not in blocked], "newBlocked": blocked,
        "otherAddonsBlocked": {"baseline": bsum.get("otherBlocked"), "current": nsum.get("otherBlocked")},
        "note": "a flag is a change over the threshold, not a pass or fail; percentiles move in steps of about 19%",
    }


# ---------------------------------------------------------------------------
# START-HERE.md
# ---------------------------------------------------------------------------
def one(text, limit=160):
    s = " ".join(str(text if text is not None else "?").split())
    return s if len(s) <= limit else s[:limit - 3] + "..."


def f(v, digits=1):
    return "n/a" if not isinstance(v, (int, float)) else f"{v:.{digits}f}"


def clock(seconds):
    s = int(num(seconds))
    return f"{s // 3600}:{s // 60 % 60:02d}:{s % 60:02d}" if s >= 3600 else f"{s // 60}:{s % 60:02d}"


def start_here(doc, report, shots, shot_note):
    env, s, perf = doc["environment"], doc["session-summary"], doc["performance-summary"]
    client, tw, frames = env["client"], env["twichui"], perf["frames"]
    out = ["# TwichUI diagnostics: start here", "",
           f"- TwichUI {one(tw.get('version'))}, commit {one(tw.get('build'))}",
           f"- Client {one(client.get('flavor'))} {one(client.get('version'))}, build {one(client.get('build'))}",
           f"- Session \"{one(s.get('name'), 60)}\", {one(s.get('startedAt'))}, mode {s['mode']}, "
           f"{clock(s['durationSeconds'])} recorded, stopped: {one(s.get('stopReason'))}",
           f"- Modules on: {one(', '.join(map(str, env['capture']['modulesOn'])) or 'not recorded', 400)}",
           f"- Loaded addons: {len(env['addons'])} (names in environment.json)"]
    if s["truncated"]:
        out.append(f"- Truncated by storage limits: {one(', '.join(s['truncated']))}")
    out += ["", "## Observed",
            f"- FPS average {f(frames['avgFps'])} (measured); 1% low {f(frames['low1Fps'])} (estimate)",
            f"- Frame time ms p50 {f(frames['p50'])}, p95 {f(frames['p95'])}, p99 {f(frames['p99'])} (estimated from "
            f"histogram buckets about 19% wide); worst {f(frames['maxMs'])} (measured)",
            f"- Long frames: {perf['spikes']['count']} (threshold {perf['spikes']['thresholdMs']} ms)"]
    for x in s["findings"][:5]:
        out.append(f"- Finding ({one(x.get('confidence'))}): {one(x.get('title'))}")

    out += ["", "## Expensive modules (self time, never inclusive)"]
    if not perf["modules"]:
        out.append(f"- No operations were timed ({s['mode']} mode).")
    for m in perf["modules"][:6]:
        out.append(f"- {one(m['name'], 50)}: {f(m['selfMs'])} ms ({f(m['selfMsPerSecond'], 3)} ms/s), "
                   f"{m['calls']} calls, slowest {f(m['maxMs'], 2)} ms")

    out += ["", "## Worst long frames (events within 2 s: timing only, not shown to be a cause)"]
    events = doc["timeline"]["events"]
    spikes = perf["spikes"]["kept"][:6]
    if not spikes:
        out.append("- None kept.")
    for sp in spikes:
        near = [e for e in events if abs(num(e.get("t")) - num(sp.get("t"))) <= NEAR_SECONDS]
        said = "; ".join(one(f"{e.get('cat')} {e.get('kind')} {e.get('detail') or ''}".strip(), 50) for e in near[:4])
        top = f", largest timed work {one(sp.get('top'), 50)} {f(sp.get('topMs'), 2)} ms" if sp.get("top") else ""
        out.append(f"- {clock(sp.get('t'))}: {f(sp.get('dt'))} ms{', in combat' if sp.get('combat') else ''}{top}. "
                   f"Nearby: {said or 'nothing on the timeline'}" + (f" (+{len(near) - 4})" if len(near) > 4 else ""))

    out += ["", "## Possible causes (not established; repeat to check)"]
    checks = [one(x.get("verify"), 200) for x in s["findings"] if x.get("verify")][:4]
    out += [f"- To check: {c}" for c in checks] or ["- None suggested by the capture."]

    out += ["", "## Memory"]
    for key, label in (("heap", "Whole-UI Lua heap"), ("core", "TwichUI core")):
        g = perf["memory"]["growth"].get(key)
        if g:
            out.append(f"- {label}: {f(g['startKB'], 0)} to {f(g['endKB'], 0)} KB ({f(g['changeKBPerMinute'])} KB/min, "
                       f"peak {f(g['peakKB'], 0)}). Includes uncollected garbage.")
    if not perf["memory"]["growth"]:
        out.append("- Not enough readings.")
    o = perf["instrumentationOverhead"]
    out.append(f"- Recording overhead: {f(o['totalMs'])} ms, {f(o['shareOfSessionPercent'], 2)}% of the session "
               f"(worst memory read {f(o['memoryWorstMs'])} ms)")

    out += ["", "## Errors and blocked actions",
            f"- TwichUI errors: {s['errorCount']}; warnings: {s['warnings']}; blocked actions blamed on other addons: "
            f"{s['otherBlocked']}"]
    for e in s["errors"][:5]:
        out.append(f"- {one(e.get('kind'))} x{e.get('n')}: {one(e.get('text'))}")
    if s.get("errorNote"):
        out.append(f"- Owner's error note: {one(s['errorNote'])}")

    out += ["", "## Bookmarks"]
    for m in doc["bookmarks"][:10]:
        out.append(f"- #{m.get('id')} at {clock(m.get('t'))}{' (combat)' if m.get('combat') else ''}: "
                   f"{one(m.get('note') or 'no note', 100)}")
    if len(doc["bookmarks"]) > 10:
        out.append(f"- and {len(doc['bookmarks']) - 10} more in bookmarks/")
    if not doc["bookmarks"]:
        out.append("- None.")
    if shots:
        out.append(f"- Screenshots: {len(shots)} copied. They show whatever was on screen, which can include names.")
    else:
        out.append(f"- Screenshots: {shot_note or 'none matched'}.")

    if report:
        out += ["", "## Compared with the baseline"]
        if not report["comparable"]:
            out.append("- NOT COMPARABLE: the sessions were made under different conditions.")
        out += [f"- {one(d)}" for d in report["differences"]]
        for r in sorted(report["flagged"], key=lambda r: -abs(r["changePercent"] or 1e9))[:10]:
            change = "new or gone" if r["changePercent"] is None else f"{r['changePercent']:+.0f}%"
            out.append(f"- {one(r['name'], 80)}: {f(r['baseline'], 2)} to {f(r['current'], 2)} ({change})")
        out.append(f"- {len(report['flagged'])} flagged in all; new errors {len(report['newErrors'])}, "
                   f"new blocked {len(report['newBlocked'])}")

    out += ["", "## Which file to open",
            "- performance-summary.json: frames, long frames, memory, module totals, overhead",
            "- module-profiles.json: each operation, callers and slowest calls",
            "- timeline.json and event-summary.json: what happened when, and how often",
            "- bookmarks/, screenshots/: what was marked",
            "- errors.log, probes.json, environment.json, session-summary.json, manifest.json"]
    if report:
        out.append("- regression-report.json: every compared figure")
    return "\n".join(out) + "\n"


def errors_log(doc):
    s = doc["session-summary"]
    lines = [f"TwichUI errors in this session: {s['errorCount']} ({s['errorsDropped']} not kept). Warnings: {s['warnings']}. "
             f"Blocked actions blamed on other addons: {s['otherBlocked']}."]
    for e in s["errors"]:
        lines.append(f"[{e.get('kind')}] {e.get('source')} x{e.get('n')} first {clock(e.get('first'))} last "
                     f"{clock(e.get('last'))} combat={bool(e.get('combat'))}: {one(e.get('text'), 1000)}")
    if s.get("errorNote"):
        lines.append(f"Owner's note: {one(s['errorNote'], 400)}")
    return "\n".join(lines) + "\n"


# ---------------------------------------------------------------------------
# Writing
# ---------------------------------------------------------------------------
def screenshots(folder, bookmarks):
    """[(name in the package, source)] for pictures taken within a few seconds of a bookmark that asked for one."""
    base = folder / "Screenshots"
    if not base.is_dir():
        return []
    images = sorted((p.stat().st_mtime, p) for p in base.iterdir()
                    if p.is_file() and not p.is_symlink() and p.suffix.lower() in (".jpg", ".jpeg", ".png", ".tga"))
    out, used = [], set()
    for mark in bookmarks:
        at = num(mark.get("unix"))
        if not mark.get("screenshot") or not at:
            continue
        near = [(abs(t - at), p) for t, p in images if abs(t - at) <= SHOT_SECONDS and p not in used]
        if near:
            path = min(near)[1]
            used.add(path)
            out.append((f"screenshots/bookmark-{int(num(mark.get('id'))):02d}{path.suffix.lower()}", path))
    return out


def export(args):
    found, names, problems = collect_sessions(args)
    chosen = choose(found, args.session)
    session = chosen["session"]
    check_session(session)
    scrub = Scrubber(names)
    try:
        doc = build(session, chosen["db"], chosen["client"])
    except (TypeError, ValueError, KeyError, AttributeError) as e:
        raise ExportError(f"damaged session: a field has the wrong type ({type(e).__name__})")
    # keys that come from the data, not from this tool
    for name, keys in (("event-summary", ("clientCounts", "perMinute")), ("performance-summary", ("eventsPerMinute",))):
        for key in keys:
            doc[name][key] = scrub(doc[name][key], keys=True)
    for probe in doc["probes"]["probes"]:
        probe["restrictions"] = scrub(probe["restrictions"], keys=True)
    doc = {k: scrub(v) for k, v in doc.items()}

    report = None
    if args.baseline:
        base = load_baseline(args.baseline)
        try:
            report = scrub(compare(base, doc, load_budgets(args.budgets)))
        except (TypeError, KeyError, AttributeError) as e:
            raise ExportError(f"the --baseline package is damaged ({type(e).__name__})")

    shots, shot_note = [], None
    if args.no_screenshots:
        shot_note = "left out (--no-screenshots)"
    elif not chosen["folder"]:
        shot_note = "not looked for (the file is not inside a game folder)"
    else:
        shots = screenshots(chosen["folder"], doc["bookmarks"])

    started = time.localtime(num(session["startedUnix"]))
    safe = re.sub(r"[^a-z]", "", str(chosen["client"]).lower()) or "unknown"
    name = f"TwichUI-Diagnostics-{time.strftime('%Y%m%d-%H%M', started)}-{safe}-{session['mode']}"
    out = Path(args.out).expanduser()
    out.mkdir(parents=True, exist_ok=True)
    folder, n = out / name, 1
    while folder.exists() or (out / f"{folder.name}.zip").exists():
        n += 1
        folder = out / f"{name}-{n}"

    files = {"START-HERE.md": start_here(doc, report, shots, shot_note), "errors.log": errors_log(doc)}
    for key in ("environment", "session-summary", "performance-summary", "module-profiles", "event-summary", "timeline",
                "probes"):
        files[f"{key}.json"] = doc[key]
    if report:
        files["regression-report.json"] = report
    for i, mark in enumerate(doc["bookmarks"], 1):
        files[f"bookmarks/bookmark-{i:02d}.json"] = mark
    files["manifest.json"] = {
        "format": FORMAT, "schema": SCHEMA, "session": doc["session-summary"]["uid"],
        "client": safe, "mode": session["mode"], "created": time.strftime("%Y-%m-%d %H:%M:%S"),
        "files": sorted(list(files) + ["manifest.json"] + [s for s, _ in shots]),
    }

    folder.mkdir()
    for rel, content in files.items():
        path = folder / rel
        path.parent.mkdir(exist_ok=True)
        if not isinstance(content, str):
            content = json.dumps(content, indent=1) + "\n"
        path.write_text(content, encoding="utf-8")
    for rel, source in shots:
        (folder / rel).parent.mkdir(exist_ok=True)
        shutil.copyfile(source, folder / rel)
    archive = out / f"{folder.name}.zip"
    with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as z:
        for path in sorted(folder.rglob("*")):
            if path.is_file():
                z.write(path, f"{folder.name}/{path.relative_to(folder).as_posix()}")
    for problem in problems:
        print(f"warning: skipped {scrub.text(problem)}", file=sys.stderr)
    print(f"Wrote {folder}")
    print(f"Wrote {archive}")
    return folder


def list_sessions(args):
    found, names, problems = collect_sessions(args)
    scrub = Scrubber(names)
    for i, item in enumerate(found, 1):
        s = D(item["session"])
        try:
            check_session(item["session"])
            state = ""
        except ExportError as e:
            state = f"  [{e}]"
        print(scrub.text(f"{i:2d}  {s.get('uid')}  {item['client']}  {s.get('startedAt')}  {s.get('mode')}  "
                         f"{clock(s.get('duration'))}  {one(s.get('name'), 60)}{state}"))
    for problem in problems:
        print(f"warning: skipped {scrub.text(problem)}", file=sys.stderr)


def main(argv=None):
    p = argparse.ArgumentParser(description="Package a Performance Observatory session for analysis.")
    p.add_argument("--wow-root", help="folder holding _forever_ and _retail_ (or one of them)")
    p.add_argument("--client", choices=CLIENTS)
    p.add_argument("--account", help="only this account folder")
    p.add_argument("--file", help="a TwichUI_DeveloperLab.lua to read instead of searching")
    p.add_argument("--list", action="store_true", help="show the saved sessions")
    p.add_argument("--session", help="uid or number from --list (default: the newest)")
    p.add_argument("--out", default="diagnostics-out", help="where packages go (default ./diagnostics-out/)")
    p.add_argument("--baseline", help="an earlier package (.zip or folder) to compare with")
    p.add_argument("--budgets", help='JSON of percentages that flag a change, e.g. {"default": 25, "frames": 15}')
    p.add_argument("--no-screenshots", action="store_true")
    args = p.parse_args(argv)
    try:
        if args.list:
            list_sessions(args)
        else:
            export(args)
    except ExportError as e:
        print(f"diagnostics_export: {e}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
