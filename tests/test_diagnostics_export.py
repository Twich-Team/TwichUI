#!/usr/bin/env python3
"""tools/diagnostics_export.py over a handwritten SavedVariables file and, where lua5.1 exists, one the recorder's own
test writes. Offline only: nothing here says anything about the game."""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
TOOL = REPO / "tools" / "diagnostics_export.py"
ACCOUNT = "SECRETACCT#7"
T0 = 1798205000


def lua(v):
    if isinstance(v, dict):
        return "{\n" + "".join(f"[{lua(k)}] = {lua(x)},\n" for k, x in v.items()) + "}"
    if isinstance(v, list):
        return "{\n" + "".join(f"{lua(x)}, -- [{i}]\n" for i, x in enumerate(v, 1)) + "}"
    if isinstance(v, str):
        return '"' + v.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'
    if isinstance(v, bool):
        return "true" if v else "false"
    return repr(v)


def session(uid="1-1", p95=20, selfms=100, start=T0, errors=()):
    bucket = {"n": 2, "t": [0, 1], "dtMax": [20, 180], "heap": [1000, 1100]}
    return {
        "schema": 1, "uid": uid, "name": f"run by {ACCOUNT.lower()}", "mode": "diagnostic", "duration": 600,
        "startedAt": "2026-12-25 13:00:00", "startedUnix": start, "stopReason": "manual",
        "client": {"flavor": "forever", "version": "1.0", "build": "100"},
        "twichui": {"version": "2.7", "build": "abc123"}, "display": {"width": 2560, "height": 1440},
        "addons": ["!!!TwichUI"], "secretField": "NOTEXPORTED",
        "eventCounts": {"SPELL_UPDATE_COOLDOWN": 600}, "pauses": [],
        "timeline": [{"t": 99.5, "cat": "combat", "kind": "start"}, {"t": 400, "cat": "group", "kind": "changed"}],
        "bookmarks": [
            {"id": 1, "t": 100, "unix": start + 100, "note": "stutter", "combat": True, "screenshot": True,
             "context": {"instance": "Test Halls"}, "before": bucket, "after": bucket, "events": [], "errors": []},
            {"id": 2, "t": 200, "unix": start + 200, "screenshot": False, "context": {}, "before": {"n": 0},
             "after": {"n": 0}, "events": {}, "errors": {}}],
        "capture": {
            "frames": {"count": 1000, "ms": 20000, "p50": 16, "p95": p95, "p99": 40, "max": 180, "spikeCount": 1,
                       "hist": {"n": 1000, "buckets": [[20, 990], [40, 9], [190, 1]]},
                       "spikes": [{"t": 100.5, "dt": 180, "work": 4, "top": "actionbars.layout", "topMs": 4, "combat": True}]},
            "timeline": bucket, "config": {"spikeMs": 50},
            "ops": [{"id": "actionbars.layout", "calls": 10, "total": selfms * 3, "self": selfms, "max": 9},
                    {"id": "actionbars.cooldowns", "calls": 5, "total": 7, "self": 7, "max": 2}],
            "events": [{"event": "PLAYER_REGEN_DISABLED", "received": 3}],
            "memory": [{"t": 0, "heap": 1000, "core": 500}, {"t": 600, "heap": 1600, "core": 510}],
            "errors": list(errors), "errorCount": len(errors), "otherBlocked": 0, "maxGroup": 5,
            "overhead": {"samplerMs": 10, "gaugeMs": 2, "memoryMs": 3, "memoryWorst": 1.5, "perScopeMs": 0.001},
            "scopeCalls": 1000, "env": {"modulesOn": ["actionbars"]},
            "findings": [{"title": "Long frames seen", "confidence": "measured", "verify": "Repeat it."}],
        },
    }


def database(sessions, schema=1):
    return "\nTwichUIDeveloperLabDB = " + lua({
        "observatory": {"schema": schema, "sessions": sessions, "settings": {}},
        "other": {"keep": "NOTEXPORTED"},
        "probes": [{"checked": 3, "missing": [f"C:\\Users\\bob\\WTF\\Account\\{ACCOUNT}\\x"], "restrictions": {}}],
    }) + "\n"


class Export(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tmp)
        self.client = self.tmp / "wow" / "_forever_"
        self.saved = self.client / "WTF" / "Account" / ACCOUNT / "SavedVariables"
        self.saved.mkdir(parents=True)
        (self.client / "Screenshots").mkdir()
        self.file = self.saved / "TwichUI_DeveloperLab.lua"
        self.out = self.tmp / "out"

    def write(self, text):
        self.file.write_text(text, encoding="utf-8")

    def run_tool(self, *args, ok=True):
        env = dict(os.environ, TWICHUI_DEPLOY_CONFIG=str(self.tmp / "none.json"))
        done = subprocess.run([sys.executable, "-B", str(TOOL), "--out", str(self.out), *args],
                              capture_output=True, text=True, env=env, cwd=self.tmp)
        self.assertEqual(done.returncode == 0, ok, done.stdout + done.stderr)
        return done

    def export(self, *args):
        done = self.run_tool("--wow-root", str(self.tmp / "wow"), *args)
        return Path(done.stdout.splitlines()[0].split("Wrote ", 1)[1])

    def load(self, folder, name):
        return json.loads((folder / name).read_text(encoding="utf-8"))

    def test_package(self):
        self.write(database([session(errors=[{"kind": "error", "source": "x", "text": f"in {ACCOUNT}", "n": 1}])]))
        for name, at in (("near.jpg", T0 + 102), ("far.jpg", T0 + 150), ("unasked.jpg", T0 + 200)):
            path = self.client / "Screenshots" / name
            path.write_bytes(name.encode())
            os.utime(path, (at, at))
        folder = self.export()
        self.assertRegex(folder.name, r"^TwichUI-Diagnostics-\d{8}-\d{4}-forever-diagnostic$")
        for name in ("START-HERE.md", "manifest.json", "environment.json", "session-summary.json",
                     "performance-summary.json", "module-profiles.json", "event-summary.json", "timeline.json",
                     "errors.log", "probes.json", "bookmarks/bookmark-01.json", "bookmarks/bookmark-02.json"):
            self.assertTrue((folder / name).is_file(), name)
        self.assertFalse((folder / "regression-report.json").exists())
        self.assertEqual([p.name for p in (folder / "screenshots").iterdir()], ["bookmark-01.jpg"])
        self.assertEqual((folder / "screenshots/bookmark-01.jpg").read_bytes(), b"near.jpg")

        with zipfile.ZipFile(f"{folder}.zip") as z:
            self.assertIn(f"{folder.name}/START-HERE.md", z.namelist())
            for name in z.namelist():
                text = (name + z.read(name).decode("utf-8", "replace")).lower()
                for secret in ("secretacct", "notexported", "users\\\\bob", "users\\bob", str(self.tmp).lower()):
                    self.assertNotIn(secret, text, name)

        perf = self.load(folder, "performance-summary.json")
        self.assertEqual(perf["frames"]["avgFps"], 50)
        self.assertEqual(perf["modules"][0]["selfMs"], 107, "self times, never inclusive")
        self.assertEqual(perf["memory"]["growth"]["heap"]["changeKBPerMinute"], 60)
        self.assertAlmostEqual(perf["instrumentationOverhead"]["totalMs"], 16)
        self.assertAlmostEqual(perf["eventsPerMinute"]["client:SPELL_UPDATE_COOLDOWN"], 60)
        self.assertLess(perf["frames"]["low1Fps"], 50)
        start = (folder / "START-HERE.md").read_text()
        for needed in ("abc123", "combat start", "Possible causes", "stutter"):
            self.assertIn(needed, start)
        self.assertNotIn("group changed", start)
        self.assertLess(len(start.splitlines()), 120)

    def test_long_session_stays_short(self):
        s = session(errors=[{"kind": "error", "text": f"e{i}", "n": 1} for i in range(50)])
        s["bookmarks"] = [dict(s["bookmarks"][0], id=i) for i in range(1, 31)]
        s["capture"]["ops"] = [{"id": f"m{i}.x", "self": i, "calls": 1} for i in range(100)]
        s["capture"]["frames"]["spikes"] *= 40
        s["timeline"] = [{"t": 100, "cat": "a", "kind": "b\nc"}] * 600
        self.write(database([s]))
        folder = self.export("--no-screenshots")
        self.assertLess(len((folder / "START-HERE.md").read_text().splitlines()), 120)
        self.assertFalse((folder / "screenshots").exists())

    def test_choosing_and_listing(self):
        self.write(database([session("old-1", start=T0 - 9000), session("new-2")]))
        listed = self.run_tool("--file", str(self.file), "--list").stdout
        self.assertLess(listed.index("new-2"), listed.index("old-1"))
        self.assertNotIn("secretacct", listed.lower())
        self.assertEqual(self.load(self.export(), "manifest.json")["session"], "new-2")
        self.assertEqual(self.load(self.export("--session", "2"), "manifest.json")["session"], "old-1")
        self.assertEqual(self.load(self.export("--session", "old-1"), "manifest.json")["session"], "old-1")
        self.run_tool("--file", str(self.file), "--session", "nope", ok=False)

    def test_schema_and_damage_rejected(self):
        damaged = session()
        del damaged["capture"]
        for text in (database([session()], schema=2), database([dict(session(), schema=9)]), database([damaged]),
                     database([session()])[:-200], "TwichUIDeveloperLabDB = {}\n", database("oops")):
            self.write(text)
            done = self.run_tool("--file", str(self.file), ok=False)
            self.assertIn("diagnostics_export:", done.stderr)
            self.assertNotIn("Traceback", done.stderr)
        self.assertFalse(self.out.exists())

    def test_hostile_file_is_not_executed(self):
        mark = self.tmp / "ran"
        for text in (f'os.execute("touch {mark}")\n', f'TwichUIDeveloperLabDB = os.execute("touch {mark}")\n',
                     f'TwichUIDeveloperLabDB = {{ x = (function() io.open("{mark}","w") end)() }}\n'):
            self.write(text)
            self.run_tool("--file", str(self.file), ok=False)
            self.assertFalse(mark.exists())

    def test_comparison(self):
        self.write(database([session("a-1")]))
        base = self.export()
        self.write(database([session("b-2", p95=30, selfms=200, errors=[
            {"kind": "blocked", "source": "!!!TwichUI", "text": "Show()", "n": 1},
            {"kind": "error", "source": "x", "text": "new one", "n": 1}])]))
        for baseline in (str(base), f"{base}.zip"):
            report = self.load(self.export("--baseline", baseline), "regression-report.json")
            flagged = {r["name"] for r in report["flagged"]}
            self.assertIn("p95", flagged)
            self.assertIn("Action Bars: self ms per second", flagged)
            self.assertNotIn("p50", flagged)
            self.assertNotIn("Lua heap growth, KB per minute", flagged)
            self.assertTrue(report["comparable"])
            self.assertEqual((len(report["newBlocked"]), len(report["newErrors"])), (1, 1))
        budgets = self.tmp / "b.json"
        budgets.write_text('{"frames": 80}')
        report = self.load(self.export("--baseline", str(base), "--budgets", str(budgets)), "regression-report.json")
        self.assertNotIn("p95", {r["name"] for r in report["flagged"]})
        other = session("c-3")
        other["display"]["width"] = 1920
        other["mode"] = "deep"
        self.write(database([other]))
        report = self.load(self.export("--baseline", str(base)), "regression-report.json")
        self.assertFalse(report["comparable"])
        self.assertEqual(len(report["differences"]), 2)
        self.run_tool("--file", str(self.file), "--baseline", str(self.file), ok=False)

    @unittest.skipUnless(shutil.which("lua5.1"), "lua5.1 not installed")
    def test_recorder_output(self):
        made = self.tmp / "obs.lua"
        script = self.tmp / "run.lua"
        script.write_text(f'OBSERVATORY_SV={lua(str(made))}\nTESTS="tests/"\nROOT="!!!TwichUI/"\n'
                          'dofile("tests/test_observatory.lua")\n')
        subprocess.run(["lua5.1", str(script)], cwd=REPO, check=True, capture_output=True)
        self.write(made.read_text(encoding="utf-8"))
        listed = self.run_tool("--file", str(self.file), "--list").stdout.splitlines()
        self.assertEqual(len(listed), 5)
        folder = self.export("--no-screenshots")
        self.assertGreater(self.load(folder, "performance-summary.json")["frames"]["count"], 0)
        self.assertEqual(len(self.load(folder, "probes.json")["probes"]), 1)


if __name__ == "__main__":
    unittest.main()
