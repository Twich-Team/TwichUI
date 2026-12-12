"""Test native evidence handling with synthetic files; never connect to WoW."""
import json
from pathlib import Path
import sys
import tempfile
import unittest
from zipfile import ZipFile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import check_development_evidence as policy
import collect_verification_evidence as ci
import review_evidence as evidence


class ReviewEvidenceTests(unittest.TestCase):
    token = "0123456789abcdef"
    report = ('TwichUITestLabEvidence = "TWL1;run|0123456789abcdef|settings|complete|70888|BugGrabber|0|0;'
              'case|visual-settings.overview|pass|;fact|visual-settings.overview|frame.size|800%20x%20500;'
              'image|overview;manual|Click%20with%20physical%20input"\n')

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.saved = self.root / evidence.SAVED

    def parse(self, text=None, token=None):
        self.saved.write_text(text if text is not None else self.report, encoding="ascii")
        return evidence.parse_export(self.saved, token or self.token, "settings")

    def test_token_and_fixed_record_only(self):
        self.assertIsNone(self.parse(token="fedcba9876543210"))
        self.assertIsNone(self.parse(self.report + "unrelated()\n"))
        self.assertIsNone(self.parse(self.report.replace("TwichUITestLabEvidence", "Unrelated")))
        run = self.parse()
        self.assertEqual(run["manual_gameplay"], ["Click with physical input"])
        self.assertEqual(run["facts"][0][-1], "800 x 500")

    def test_selects_new_native_file_and_refuses_ambiguous_files(self):
        shots = self.root / "Screenshots"
        shots.mkdir()
        old = shots / "old.jpg"
        old.write_bytes(b"older picture")
        before = evidence.screenshots(shots)
        current = shots / "new.jpg"
        current.write_bytes(b"new picture")
        run = self.parse()
        evidence.collect_images(shots, before, 0, sys.maxsize, run, self.root)
        self.assertEqual(run["images"], ["overview.jpg"])
        self.assertEqual((self.root / "overview.jpg").read_bytes(), b"new picture")
        (shots / "manual.jpg").write_bytes(b"extra capture")
        run = self.parse()
        evidence.collect_images(shots, before, 0, sys.maxsize, run, self.root)
        self.assertEqual(run["images"], [])
        self.assertIn("Ambiguous", run["issues"][0])

    def test_bundle_pairs_native_images_and_lists_unresolved_results(self):
        before, after, verify = (self.root / name for name in ("before", "after", "verification"))
        for directory in (before, after, verify):
            directory.mkdir()
        for directory, commit in ((before, "a" * 40), (after, "b" * 40)):
            data = self.parse()
            data.update(images=["overview.jpg"], declared_revision=commit)
            if directory == after:
                data["ended"] = "combat"
            evidence.record_json(directory / "live.json", data)
            (directory / "overview.jpg").write_bytes(b"synthetic test fixture")
        evidence.record_json(verify / "report.json", {"passed": False, "simulators": []})
        (verify / "syntax.log").write_text("example failure")
        out = evidence.bundle(self.root / "review.zip", verify, before, after)
        with ZipFile(out) as archive:
            self.assertIsNone(archive.testzip())
            self.assertIn("live/before/screenshots/overview.jpg", archive.namelist())
            self.assertIn("live/after/screenshots/overview.jpg", archive.namelist())
            self.assertIn("tests/logs/syntax.log", archive.namelist())
            unresolved = archive.read("UNRESOLVED.md").decode()
            self.assertIn("After native verification is incomplete", unresolved)
            self.assertIn("Automated verification failed", unresolved)
            self.assertIn("manual gameplay", unresolved)
        with self.assertRaises(FileExistsError):
            evidence.bundle(out, verify)

    def test_ci_archive_uses_collected_diagnostics_and_marks_missing_native_coverage(self):
        root_path = self.root / "checkout"
        verification = root_path / "test-output/verification/fixture"
        verification.mkdir(parents=True)
        (verification / "report.json").write_text(json.dumps({"passed": True}))
        (root_path / "private.txt").write_text("fixture that must stay excluded")
        destination = self.root / "ci"
        result = ci.collect(root_path, destination)
        ci.review_zip(destination, result)
        with ZipFile(destination / "review.zip") as archive:
            self.assertIn("test-output/verification/fixture/report.json", archive.namelist())
            self.assertNotIn("private.txt", archive.namelist())
            self.assertIn(b"outside CI", archive.read("UNRESOLVED.md"))


class PolicyTests(unittest.TestCase):
    def test_requires_added_or_changed_regression_for_every_shipped_addon(self):
        for name in ("!!!TwichUI", "TwichUI_Settings", "TwichUI_Workshop", "TwichUI_Fishing",
                     "TwichUI_NavData", "TwichUI_Diagnostics", "TwichUI_LayoutWizard", "TwichUI_Layouts"):
            path = name + "/example.lua"
            deleted_test = ("tests/test_feature.lua", False)
            with self.subTest(name=name):
                self.assertTrue(policy.issues([(path, True), deleted_test], set()))
                self.assertEqual(policy.issues([(path, True), ("tests/test_feature.lua", True)], set()), [])
        self.assertEqual(policy.issues([("docs/testing.md", True)], set()), [])

    def test_new_ui_file_requires_lab_extension(self):
        path = "TwichUI_Settings/pages/New.lua"
        changes = [(path, True), ("tests/test_settings.lua", True)]
        self.assertIn("TestLab", policy.issues(changes, {path})[0])
        cases = [("TwichUI_TestLab/cases/VisualSettings.lua", True)]
        self.assertEqual(policy.issues(changes + cases, {path}), [])


if __name__ == "__main__":
    unittest.main()
