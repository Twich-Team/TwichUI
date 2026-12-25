#!/usr/bin/env python3
"""tools/guardrails.py: each rule catches its realistic mistake and leaves ordinary code alone."""
import contextlib
import io
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
import guardrails

LEGACY_FILE = "local R = TwichUI\nleaked = 1\nloadstring('x')\n"


class Guardrails(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.repo = Path(self.tmp.name)
        self.write("Addon/Addon.toc", "## SavedVariables: AddonDB\nOld.lua\n")
        self.write("Addon/Old.lua", LEGACY_FILE)
        self.git("init", "-q")
        self.commit()

    def git(self, *args):
        subprocess.run(["git", "-C", str(self.repo), "-c", "user.name=t", "-c", "user.email=t@example.invalid",
                        *args], check=True, capture_output=True)

    def commit(self):
        self.git("add", "-A")
        self.git("commit", "-qm", "x")

    def write(self, path, text):
        target = self.repo / path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(text)

    def rules(self, code=None, warnings=False):
        if code is not None:
            self.write("Addon/Old.lua", LEGACY_FILE + code)
        findings, _ = guardrails.run(self.repo, "HEAD")
        return sorted({f.rule for f in findings if f.warning == warnings})

    def test_untouched_legacy_problems_are_not_reported(self):
        self.assertEqual(self.rules("local x = 1\n"), [])

    def test_compile_errors_and_compiler_limits(self):
        self.assertEqual(self.rules("goto done\n::done::\n"), ["lua-compile"])
        names = ", ".join(f"v{i}" for i in range(61))
        self.assertEqual(self.rules(f"local {names}\nreturn function() return {names} end\n"), ["lua-compile"])
        names = ", ".join(f"v{i}" for i in range(56))
        self.assertEqual(self.rules(f"local {names}\nreturn function() return {names} end\n", True),
                         ["upvalue-limit"])

    def test_removed_and_unknown_apis(self):
        self.assertEqual(self.rules("local n = GetSpellInfo(1)\n"), ["removed-api"])
        self.assertEqual(self.rules("C_Spell.GetSpelName(1)\n"), ["unknown-api"])
        self.assertEqual(self.rules("R:On('PLAYER_LOGGED_INN', print)\n"), ["unknown-event"])

    def test_real_guarded_and_quoted_apis_pass(self):
        self.assertEqual(self.rules(
            "local a = C_Spell.GetSpellName(1)\n"
            "if GetSpellInfo then a = GetSpellInfo(1) end\n"
            "local b = IsAddOnLoaded and IsAddOnLoaded('x')\n"
            "local c = C_Nope and C_Nope.Thing and C_Nope.Thing()\n"
            "-- GetItemInfo(1) and C_Spell.Imaginary() in a comment\n"
            "local d = 'loadstring(x) C_Spell.Imaginary'\n"
            "local e = a.load(1)\n"
            "R:On('PLAYER_LOGIN', print)\n"), [])

    def test_globals(self):
        self.assertEqual(self.rules("local a = 1\n_, a = a, 2\n"), ["accidental-global"])
        self.assertEqual(self.rules("AddonDB = {}\nSLASH_ADDON1 = '/a'\nTwichUIThing = 1\n"), [])

    def test_local_used_before_it_is_declared(self):
        self.assertEqual(self.rules("local function a() if mover then return 1 end end\nlocal mover\n"),
                         ["late-local"])
        self.assertEqual(self.rules("local GetTime = GetTime\nlocal function b() return GetTime() end\n"
                                    "local mover\nlocal function c() return mover end\n"), [])

    def test_combat_deferral(self):
        broken = ("local function Apply()\n    if InCombatLockdown() then\n"
                  "        R:On('PLAYER_REGEN_ENABLED', function() Apply() end)\n        return\n    end\nend\n")
        self.assertEqual(self.rules(broken), ["listener-closure"])
        self.assertEqual(self.rules("while InCombatLockdown() do end\n"), ["combat-wait"])
        self.assertEqual(self.rules("local function f()\n    if InCombatLockdown() then\n"
                                    "        C_Timer.After(1, f)\n    end\nend\n", True), ["combat-timer"])
        named = ("local pending\nlocal function Redo() pending = false end\n"
                 "if InCombatLockdown() then pending = true R:On('PLAYER_REGEN_ENABLED', Redo) end\n")
        self.assertEqual(self.rules(named), [])
        self.assertEqual(self.rules(named, True), [])

    def test_exception_needs_the_rule_and_a_reason(self):
        self.assertEqual(self.rules("leak = 1 -- guardrail: allow accidental-global -- another addon reads it\n"), [])
        self.assertEqual(self.rules("leak = 1 -- guardrail: allow accidental-global\n"), ["accidental-global"])
        self.assertEqual(self.rules("leak = 1 -- guardrail: allow removed-api -- the wrong rule here\n"),
                         ["accidental-global"])

    def test_new_files_must_be_listed(self):
        self.write("Addon/New.lua", "local x = 1\n")
        self.assertEqual(self.rules(), ["toc-missing"])
        self.write("Addon/Addon.toc", "## SavedVariables: AddonDB\nOld.lua\nNew.lua\n")
        self.assertEqual(self.rules(), [])
        self.write("Addon/libs/Dep.lua", "dep = 1\n")
        self.write("tests/test_x.lua", "stub = 1\n")
        self.assertEqual(self.rules(), [])

    def test_listed_files_must_exist(self):
        (self.repo / "Addon/Old.lua").unlink()
        self.assertEqual(self.rules(), ["toc-stale"])

    def test_tests_that_name_a_changed_file_are_suggested(self):
        self.write("tests/test_a.lua", "dofile(ROOT .. 'ui\\\\Panel.lua')\n")
        self.write("tests/test_b.lua", "dofile(ROOT .. 'ui/OtherPanel.lua')\n")
        self.assertEqual(guardrails.related_tests(self.repo, ["Addon/ui/Panel.lua", "Addon/Alone.lua"]),
                         (["test_a.lua"], ["Addon/Alone.lua"]))

    def test_exit_status(self):
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(guardrails.main(["--repo", str(self.repo), "--base", "HEAD"]), 0)
            self.write("Addon/Old.lua", LEGACY_FILE + "seterrorhandler(print)\n")
            self.assertEqual(guardrails.main(["--repo", str(self.repo), "--base", "HEAD"]), 1)


if __name__ == "__main__":
    unittest.main()
