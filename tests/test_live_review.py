"""The review workflow reads only the bounded Test Lab scratch data and explicit artifacts."""
import importlib.util
import json
from pathlib import Path
import os
import tempfile
import unittest
from unittest.mock import patch
from zipfile import ZipFile

SPEC = importlib.util.spec_from_file_location("live_review", Path(__file__).resolve().parents[1] / "tools/live_review.py")
review = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(review)


class LiveReviewTest(unittest.TestCase):
    @staticmethod
    def scratch_row(suite, finished, report):
        return ('{["suite"] = "%s", ["finishedAt"] = %d, ["reportHex"] = "%s",}'
                % (suite, finished, report.encode().hex()))

    def test_passive_collection_archives_bounded_scratch_without_a_capture_marker(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            wow, out = root / "Forever", root / "Reports"
            save = wow / "WTF/Account/private/SavedVariables"
            save.mkdir(parents=True)
            report = "TWICHUI-TESTLAB REPORT schema 1\n429.position.live=1"
            row = self.scratch_row("navigation-passive", 220, report)
            record = 'TwichUITestLabPassiveDB = {["schema"]=2, ["reports"]={' + row + ',},}'
            (save / "TwichUI_TestLabPassive.lua").write_text(record)
            (save / "TwichUI_TestLabPassive.lua.bak").write_text(record)
            (save / "OtherAddon.lua").write_text(record.replace("220", "221"))
            self.assertEqual(review.collect_passive(wow, out), 1)
            self.assertEqual(review.collect_passive(wow, out), 0)
            self.assertEqual([p.read_text() for p in out.iterdir()], [report + "\n"])

    def test_collect_filters_by_marker_suite_and_scratch_file(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            wow, out = root / "_forever_", root / "Review"
            shots = wow / "Screenshots"
            shots.mkdir(parents=True)
            (shots / "old.jpg").write_bytes(b"old")
            review.mark(wow, out, 1)
            marker = json.loads((out / "capture-start.json").read_text())
            save = wow / "WTF/Account/PrivateAccount/SavedVariables"
            save.mkdir(parents=True)
            report = "TWICHUI-TESTLAB REPORT schema 1\nréussite\n"
            record = ('TwichUITestLabEvidenceDB = {["schema"] = 1, ["finishedAt"] = %d, '
                      '["suite"] = "adventure", ["reportHex"] = "%s",}\n') % (
                          marker["at_ns"] // 1_000_000_000, report.encode().hex())
            (save / "OtherAddon.lua").write_text(record)
            (shots / "new.jpg").write_bytes(b"new")
            self.assertEqual(review.collect(wow, out, "adventure"), (1, False))
            scratch = save / "TwichUI_TestLab.lua"
            scratch.write_text(record)
            self.assertEqual(review.collect(wow, out, "workshop"), (1, False))
            self.assertEqual(review.collect(wow, out, "adventure"), (1, True))
            self.assertEqual((out / review.NATIVE_REPORT).read_text(), report)
            self.assertEqual(review.collect(wow, out, "workshop"), (1, False))
            self.assertEqual([p.name for p in (out / "Native screenshots").iterdir()], ["01-new.jpg"])
            self.assertEqual((shots / "new.jpg").read_bytes(), b"new")
            scratch.write_text(record.replace(report.encode().hex(), "0"))
            self.assertIsNone(review.decode_report(scratch, 0, "adventure"))
            scratch.write_text(record)
            self.assertIsNone(review.decode_report(scratch, marker["at_ns"] // 1_000_000_000 + 1, "adventure"))

    def test_back_to_back_sweeps_keep_separate_reports_in_one_save(self):
        with tempfile.TemporaryDirectory() as tmp:
            scratch = Path(tmp) / "TwichUI_TestLab.lua"
            adventure = "TWICHUI-TESTLAB REPORT schema 1\n49 poses\n"
            designer = "TWICHUI-TESTLAB REPORT schema 1\n2 poses\n"
            rows = (self.scratch_row("tracker-designer", 200, designer),
                    self.scratch_row("adventure", 198, adventure))
            reports = '["reports"] = { %s, -- [1]\n%s, -- [2]\n},' % rows
            schema = '["schema"] = 2,'
            for body in (reports + schema, schema + reports):
                scratch.write_text("TwichUITestLabEvidenceDB = {\n" + body + "\n}\n")
                self.assertEqual(review.decode_report(scratch, 190, "adventure"), (198, adventure))
                self.assertEqual(review.decode_report(scratch, 190, "tracker-designer"), (200, designer))
                self.assertEqual(review.decode_report(scratch, 190, None), (200, designer))
                self.assertIsNone(review.decode_report(scratch, 199, "adventure"))
                self.assertIsNone(review.decode_report(scratch, 190, "tracker"))
            too_many = ",".join(rows * 3)
            scratch.write_text('TwichUITestLabEvidenceDB = {["schema"] = 2, ["reports"] = {' + too_many + '} }')
            self.assertIsNone(review.decode_report(scratch, 190, "adventure"))
            scratch.write_text("TwichUITestLabEvidenceDB = {\n" + reports + schema + "\n}; print('trailing code')")
            self.assertIsNone(review.decode_report(scratch, 190, "adventure"))

    def test_consolidated_report_retains_late_designer_pose_beyond_old_byte_limit(self):
        with tempfile.TemporaryDirectory() as tmp:
            scratch = Path(tmp) / "TwichUI_TestLab.lua"
            report = ("TWICHUI-TESTLAB REPORT schema 1\n" + "detail " * 5000
                      + "capture.pose.56=tank-scarlet-wings capture.pose.60=tracker-broker-text\n")
            row = self.scratch_row("adventure-acceptance", 200, report)
            scratch.write_text('TwichUITestLabEvidenceDB = { ["schema"] = 2, ["reports"] = { ' + row + ', }, }')
            self.assertEqual(review.decode_report(scratch, 190, "adventure-acceptance"), (200, report))
            self.assertIsNone(review.decode_report(scratch, 190, "adventure"))

    def test_collect_can_read_a_matching_legacy_scratch_backup(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            wow, out = root / "wow", root / "review"
            review.mark(wow, out, 0)
            marker = json.loads((out / "capture-start.json").read_text())
            finished = marker["at_ns"] // 1_000_000_000
            save = wow / "WTF/Account/PrivateAccount/SavedVariables"
            save.mkdir(parents=True)
            report = "TWICHUI-TESTLAB REPORT schema 1\nverified backup\n"
            backup = 'TwichUITestLabEvidenceDB = {["schema"] = 1,' + self.scratch_row("adventure", finished, report)[1:]
            new = 'TwichUITestLabEvidenceDB = {["schema"] = 1,' + self.scratch_row("tracker-designer", finished, report)[1:]
            (save / "TwichUI_TestLab.lua").write_text(new)
            (save / "TwichUI_TestLab.lua.bak").write_text(backup)
            self.assertEqual(review.collect(wow, out, "adventure"), (0, True))
            self.assertEqual((out / review.NATIVE_REPORT).read_text(), report)

    def test_collect_uses_suite_finish_to_exclude_later_sweep_and_names_pose(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            wow, out = root / "wow", root / "first"
            shots = wow / "Screenshots"
            shots.mkdir(parents=True)
            with patch.object(review.time, "time_ns", return_value=100_000_000_000):
                review.mark(wow, out, 1)
                review.mark(wow, root / "second", 1)
            for name, at in (("adventure.jpg", 101_500_000_000), ("designer.jpg", 104_500_000_000)):
                shot = shots / name
                shot.write_bytes(b"native capture")
                os.utime(shot, ns=(at, at))
            save = wow / "WTF/Account/PrivateAccount/SavedVariables"
            save.mkdir(parents=True)
            first = self.scratch_row("adventure", 102, "TWICHUI-TESTLAB REPORT schema 1\nfacts: capture.pose.01=overview\n")
            second = self.scratch_row("tracker-designer", 105,
                                      "TWICHUI-TESTLAB REPORT schema 1\nfacts: capture.epoch.01=104 capture.pose.01=designer\n")
            (save / "TwichUI_TestLab.lua").write_text('TwichUITestLabEvidenceDB = {["schema"] = 2, ["reports"] = {'
                                                     + first + "," + second + "}}")
            self.assertEqual(review.collect(wow, out, "adventure"), (1, True))
            index = (out / "Capture index.md").read_text()
            self.assertIn("01-adventure.jpg) · overview", index)
            self.assertNotIn("designer.jpg", index)
            self.assertEqual(review.collect(wow, root / "second", "tracker-designer"), (1, True))
            second_index = (root / "second/Capture index.md").read_text()
            self.assertIn("01-designer.jpg) · designer", second_index)
            self.assertNotIn("adventure.jpg", second_index)

    def test_wait_requires_both_the_marked_count_and_a_matching_saved_report(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            wow, out = root / "wow", root / "review"
            review.mark(wow, out, 48)
            with patch.object(review, "collect", side_effect=[(47, True), (48, False), (48, True)]) as collect:
                with patch.object(review.time, "sleep") as sleep:
                    self.assertTrue(review.wait_for_run(wow, out, "adventure", 60))
                    self.assertEqual(sleep.call_count, 2)
                collect.assert_called_with(wow, out, "adventure", quiet=True)
            with patch.object(review, "collect", return_value=(49, True)):
                self.assertFalse(review.wait_for_run(wow, out, "adventure", 60))
            with patch.object(review, "collect", return_value=(48, False)):
                with patch.object(review.time, "monotonic", side_effect=[0, 60]):
                    self.assertFalse(review.wait_for_run(wow, out, "adventure", 60))

    def test_design_bundle_pairs_only_completed_collector_evidence(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp); wow = root / "wow"; run = root / "review"
            shots = wow / "Screenshots"; shots.mkdir(parents=True)
            with patch.object(review.time, "time_ns", return_value=100_000_000_000):
                review.mark(wow, run, 26)
            facts = ["evidence.kind=native-client-screenshot", "font.windowTitle.actual.1=Alegreya-Semibold.ttf,25,assigned",
                     "metrics.fields=fonts,textures,clip,chrome,animations,loading", "p01.metrics=13,20,2,0,0,1"]
            for i in range(1, 27):
                img = shots / f"native-{i:02d}.jpg"; img.write_bytes(f"original-{i}".encode())
                at = (100 + i) * 1_000_000_000; os.utime(img, ns=(at, at))
                facts.extend((f"capture.pose.{i:02d}=pose-{i:02d}", f"capture.epoch.{i:02d}={100+i}"))
            report = "TWICHUI-TESTLAB REPORT schema 1\nrun: design-studio | ended: complete\nfacts: " + " ".join(facts) + "\n"
            save = wow / "WTF/Account/Private/SavedVariables"; save.mkdir(parents=True)
            (save / "TwichUI_TestLab.lua").write_text('TwichUITestLabEvidenceDB = {["schema"] = 2, ["reports"] = {' + self.scratch_row("design-studio", 127, report) + '}}')
            self.assertEqual(review.collect(wow, run, "design-studio"), (26, True))
            output = root / "design.zip"; review.design_bundle(run, output)
            with ZipFile(output) as archive:
                evidence = json.loads(archive.read("Diagnostics.json"))
                self.assertEqual(evidence["evidence"], "native-paired")
                self.assertEqual(evidence["facts"]["font.windowTitle.actual.1"], ["Alegreya-Semibold.ttf,25,assigned"])
                self.assertEqual(archive.read("Native screenshots/01-pose-01.jpg"), b"original-1")
                self.assertEqual(len(evidence["poses"]), 26)
                self.assertEqual(evidence["poses"][0]["metrics"], {"fonts": 13, "textures": 20, "clip": 2, "chrome": 0, "animations": 0, "loading": 1})
                self.assertIn("Visual index.md", archive.namelist())
            (run / "Capture index.md").write_text("unpaired")
            with self.assertRaises(ValueError): review.design_bundle(run, root / "invalid.zip")
            review.design_bundle(run, root / "pending.zip", pending=True)
            with ZipFile(root / "pending.zip") as archive:
                self.assertEqual(json.loads(archive.read("Diagnostics.json"))["evidence"], "pending-or-unpaired")

    def test_design_recollect_retains_pending_images_and_rejects_other_run(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            wow, run = root / "wow", root / "review"
            shots = wow / "Screenshots"; shots.mkdir(parents=True)
            save = wow / "WTF/Account/PrivateAccount/SavedVariables"; save.mkdir(parents=True)
            scratch = save / "TwichUI_TestLab.lua"
            with patch.object(review.time, "time_ns", return_value=100_000_000_000):
                review.mark(wow, run, 2)

            def write_capture(epoch):
                img = shots / f"native-{epoch}.jpg"
                img.write_bytes(str(epoch).encode())
                os.utime(img, ns=(epoch * 1_000_000_000,) * 2)

            def report(first):
                facts = (f"capture.pose.01=one capture.epoch.01={first} "
                         f"capture.pose.02=two capture.epoch.02={first+2} "
                         "capture.expected=2 evidence.kind=native-client-screenshot")
                return "TWICHUI-TESTLAB REPORT schema 1\nrun: design-studio | ended: complete\nfacts: " + facts

            def write_report(first):
                scratch.write_text('TwichUITestLabEvidenceDB = {["schema"] = 2, ["reports"] = {'
                                   + self.scratch_row("design-studio", first+3, report(first)) + '}}')

            write_capture(101); write_capture(103)
            # Another same-count report finished after the marker; its epochs do not describe these images.
            write_report(100)
            os.utime(shots / "native-103.jpg", ns=(104_000_000_000,) * 2)
            self.assertEqual(review.collect(wow, run, "design-studio"), (2, False))
            review.design_bundle(run, root / "pending.zip", pending=True)
            # A new walk after the initial collection must not change the two images already archived.
            write_capture(111); write_capture(113); write_report(111)
            self.assertEqual(review.collect(wow, run, "design-studio"), (2, False))
            write_report(101)
            self.assertEqual(review.collect(wow, run, "design-studio"), (2, True))
            review.design_bundle(run, root / "paired.zip")
            with ZipFile(root / "paired.zip") as archive:
                self.assertEqual(archive.read("Native screenshots/01-one.jpg"), b"101")
                self.assertEqual(archive.read("Native screenshots/02-two.jpg"), b"103")
                self.assertEqual(archive.read(review.NATIVE_REPORT).decode(), report(101))

    def test_bundle_includes_before_after_tests_and_issues(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            before, after, results = [root / name for name in ("before", "after", "results")]
            for folder in (before, after):
                images = folder / "Native screenshots"
                images.mkdir(parents=True)
                (images / "01.jpg").write_bytes(b"image")
                (folder / "unrelated.txt").write_text("do not archive")
            results.mkdir()
            (results / review.OFFLINE_LOG).write_text("passed")
            sim = results / "Simulator screenshots/01-adventure"
            sim.mkdir(parents=True)
            (sim / "live-sweep.png").write_bytes(b"synthetic")
            issues = root / "issues.md"
            issues.write_text("Manual check pending")
            output = root / "review.zip"
            review.bundle(before, after, results, issues, output)
            with ZipFile(output) as archive:
                self.assertEqual(set(archive.namelist()), {
                    "Start Here.md", "Before/Native screenshots/01.jpg",
                    "After/Native screenshots/01.jpg", f"Regression Results/{review.OFFLINE_LOG}",
                    "Regression Results/Simulator screenshots/01-adventure/live-sweep.png",
                    "Unresolved Issues.md",
                })
                self.assertIsNone(archive.testzip())
            with self.assertRaises(FileExistsError):
                review.bundle(before, after, results, issues, output)
            (after / "Native screenshots/01.jpg").unlink()
            pending = root / "pending.zip"
            with self.assertRaises(ValueError):
                review.bundle(before, after, results, issues, pending)
            review.bundle(before, after, results, issues, pending, pending_native=True)
            with ZipFile(pending) as archive:
                self.assertIn(b"Candidate native screenshots are pending", archive.read("Start Here.md"))
                self.assertFalse(any(name.startswith("After/Native screenshots/") for name in archive.namelist()))
