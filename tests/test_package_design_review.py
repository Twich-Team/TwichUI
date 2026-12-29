"""Marker-free packaging must select exactly the latest completed native run."""

from contextlib import redirect_stdout
from hashlib import sha256
from io import BytesIO, StringIO
import json
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch
from zipfile import ZipFile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import package_design_review as pack
import watch_spellcraft_review as watcher
from test_diagnostics_export import database as observatory_db, session as observatory_session


class PackageDesignReviewTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        root = Path(self.temp.name).resolve()
        # The repository runner keeps its temporary fixtures under test-output.
        # Model the repository and external review destination as separate roots.
        self.repo = root / "repository"
        repo_root = patch.object(pack.review, "ROOT", self.repo)
        repo_root.start()
        self.addCleanup(repo_root.stop)
        self.wow, self.output = root / "_forever_", root / "review"
        self.shots = self.wow / "Screenshots"
        self.shots.mkdir(parents=True)
        (self.wow / "Wow.exe").touch()
        saved = self.wow / "WTF/Account/private/SavedVariables"
        saved.mkdir(parents=True)
        self.scratch = saved / "TwichUI_TestLab.lua"

    def capture(self, epoch):
        image = self.shots / f"native-{epoch}.jpg"
        image.write_bytes(f"original-{epoch}".encode())
        os.utime(image, ns=(epoch * 1_000_000_000,) * 2)

    def report(self, first, revision, mode="full"):
        return ("TWICHUI-TESTLAB REPORT schema 1\nrun: design-studio | ended: complete\n"
                f"facts: capture.expected=2 capture.pose.01=first capture.epoch.01={first} "
                f"capture.pose.02=second capture.epoch.02={first+2} evidence.kind=native-client-screenshot source.revision={revision} capture.mode={mode}"
                + (" p01.prepare=stable,450.00,30,0,30 p01.settle=stable,450,30,0,30 p02.settle=timeout,3000,120,2,0 p02.state.changed=true" if mode == "focused" else ""))

    def save_reports(self, *runs):
        rows = [('{["suite"]="design-studio",["finishedAt"]=%d,["reportHex"]="%s",}'
                 % (run[0] + 3, self.report(*run).encode().hex())) for run in runs]
        self.scratch.write_text('TwichUITestLabEvidenceDB = {["schema"]=2,["reports"]={' + ",".join(rows) + "}}")

    def test_latest_only_with_prior_screenshots_and_reports(self):
        for epoch in (101, 103, 110, 112):
            self.capture(epoch)
        self.save_reports((101, "old"), (110, "latest"))
        before = self.scratch.read_bytes()
        path = pack.package(self.wow, self.output)
        with ZipFile(path) as bundle:
            evidence = json.loads(bundle.read("Diagnostics.json"))
            self.assertEqual(evidence["evidence"], "native-paired")
            self.assertEqual(evidence["facts"]["source.revision"], ["latest"])
            self.assertEqual(len(evidence["poses"]), 2)
            self.assertEqual(bundle.read("Native screenshots/01-first.jpg"), b"original-110")
            self.assertEqual(bundle.read("Native screenshots/02-second.jpg"), b"original-112")
            self.assertIn("Run Status.md", bundle.namelist())
        self.assertEqual(pack.package(self.wow, self.output), path)
        self.assertEqual(list(self.output.iterdir()), [path])
        self.assertEqual(self.scratch.read_bytes(), before)
        self.assertEqual(len(list(self.shots.iterdir())), 4)

    def test_downsample_only_latest_and_preserve_originals(self):
        try:
            from PIL import Image
        except ImportError:
            self.skipTest("Pillow is available in the packaging script environment")
        for epoch in (101, 103, 110, 112):
            path = self.shots / f"native-{epoch}.jpg"
            size = (2400, 1440) if epoch != 112 else (1920, 1080)
            Image.effect_noise(size, 40).convert("RGB").save(path, quality=95)
            os.utime(path, ns=(epoch * 1_000_000_000,) * 2)
        self.save_reports((101, "old"), (110, "latest"))
        originals = {path.name: path.read_bytes() for path in self.shots.iterdir()}
        path = pack.package(self.wow, self.output, scale=85)
        with ZipFile(path) as bundle:
            evidence = json.loads(bundle.read("Diagnostics.json"))
            self.assertEqual(evidence["facts"]["source.revision"], ["latest"])
            self.assertEqual(len(evidence["poses"]), 2)
            first, second = evidence["poses"]
            self.assertEqual(first["image"]["source_dimensions"], [2400, 1440])
            self.assertEqual(first["image"]["review_dimensions"], [2040, 1224])
            with Image.open(BytesIO(bundle.read(first["file"]))) as image:
                self.assertEqual(image.size, (2040, 1224))
            self.assertEqual(bundle.read(second["file"]), originals["native-112.jpg"])
        self.assertEqual(pack.package(self.wow, self.output, scale=85), path)
        self.assertNotEqual(pack.package(self.wow, self.output), path)
        self.assertEqual({p.name: p.read_bytes() for p in self.shots.iterdir()}, originals)

    def test_focused_latest_run_automatically_preserves_native_bytes(self):
        for epoch in (101, 103, 110, 112):
            self.capture(epoch)
        self.save_reports((101, "full"), (110, "latest", "focused"))
        path = pack.package(self.wow, self.output, scale=None)
        self.assertIn("-focused.zip", path.name)
        with ZipFile(path) as bundle:
            evidence = json.loads(bundle.read("Diagnostics.json"))
            self.assertEqual(evidence["facts"]["capture.mode"], ["focused"])
            self.assertEqual(evidence["poses"][0]["settle"]["stable_frames"], 30)
            self.assertEqual(evidence["poses"][1]["settle"]["status"], "timeout")
            self.assertTrue(evidence["poses"][1]["state_changed_after_settle"])
            self.assertEqual(len(evidence["poses"]), 2)
            self.assertEqual(bundle.read("Native screenshots/01-first.jpg"), b"original-110")
            self.assertEqual(bundle.read("Native screenshots/02-second.jpg"), b"original-112")
        self.assertEqual(pack.package(self.wow, self.output, scale=100), path)
        with self.assertRaisesRegex(ValueError, "require full-resolution"):
            pack.package(self.wow, self.output, scale=85)

    def test_settings_catalog_preserves_originals_in_category_folders(self):
        for epoch in (110, 112):
            self.capture(epoch)
        self.save_reports((110, "settings-v25", "focused"))
        original = self.report(110, "settings-v25", "focused")
        updated = original.replace("run: design-studio", "run: migration-review")
        updated += (" capture.selection=settingsall capture.surface=migration capture.phase=candidate"
                    " p01.category=settings-home p02.category=settings-combat"
                    " coverage.settings-home-overview=captured: native-owner-config-preview")
        content = self.scratch.read_text().replace('"design-studio"', '"migration-review"')
        self.scratch.write_text(content.replace(original.encode().hex(), updated.encode().hex()))
        path = pack.package(self.wow, self.output, scale=100)
        self.assertIn("TwichUI-v2.5-settingsall", path.name)
        with ZipFile(path) as bundle:
            self.assertEqual(bundle.read("Native screenshots/settings-home/01-first.jpg"), b"original-110")
            self.assertEqual(bundle.read("Native screenshots/settings-combat/02-second.jpg"), b"original-112")
            self.assertIn("Settings Combat", bundle.read("Visual index.md").decode())
        self.assertEqual(pack.package(self.wow, self.output, scale=100), path)

    def test_focused_settings_polish_names_and_contact_sheets(self):
        try:
            from PIL import Image
        except ImportError:
            self.skipTest("Pillow is required for native contact sheets")
        for epoch in (110, 112):
            path = self.shots / f"native-{epoch}.jpg"
            Image.new("RGB", (800, 450), (30, 50, 70)).save(path)
            os.utime(path, ns=(epoch * 1_000_000_000,) * 2)
        self.save_reports((110, "settings-v25-ux", "focused"))
        original = self.report(110, "settings-v25-ux", "focused")
        updated = original.replace("run: design-studio", "run: migration-review").replace("capture.pose.01=first", "capture.pose.01=settings-interface-mapToolbar")
        updated += (" capture.selection=settingspolish capture.surface=migration capture.phase=candidate"
                    " p01.category=settings-interface p02.category=settings-combat"
                    " p01.bounds=10,10,600,400 p01.scale=1 effective.scale=1 ui.width=800 ui.height=450")
        content = self.scratch.read_text().replace('"design-studio"', '"migration-review"')
        self.scratch.write_text(content.replace(original.encode().hex(), updated.encode().hex()))
        path = pack.package(self.wow, self.output, scale=100)
        self.assertIn("TwichUI-v2.5-settingspolish", path.name)
        with ZipFile(path) as bundle:
            evidence = json.loads(bundle.read("Diagnostics.json"))
            self.assertEqual(evidence["poses"][0]["pose"], "settings-interface-mapToolbar")
            self.assertEqual(bundle.read(evidence["poses"][0]["file"]), (self.shots / "native-110.jpg").read_bytes())
            self.assertEqual(len(evidence["contact_sheets"]), 2)
            for sheet in evidence["contact_sheets"]:
                with Image.open(BytesIO(bundle.read(sheet))) as image:
                    self.assertGreater(image.width, 1000)
                    self.assertGreater(image.height, 400)
            self.assertIn("Contact sheets", bundle.read("Visual index.md").decode())

    def test_stabilization_reports_pending_poses_and_provisional_data(self):
        for epoch in (110, 112):
            self.capture(epoch)
        self.save_reports((110, "production", "focused"))
        original = self.report(110, "production", "focused")
        updated = original.replace("run: design-studio", "run: migration-review")
        updated += (" capture.selection=stabilization capture.surface=migration capture.phase=candidate capture.requested=12"
                    " p01.origin=owner-profile-native-pointer p02.origin=owner-data p02.feature.readiness=pending: calculation"
                    " p02.workshop.data=provisional: calculation coverage.workshop-opps=captured with exceptions: owner-data")
        content = self.scratch.read_text().replace('"design-studio"', '"migration-review"')
        self.scratch.write_text(content.replace(original.encode().hex(), updated.encode().hex()))
        path = pack.package(self.wow, self.output, scale=None)
        with ZipFile(path) as archive:
            evidence = json.loads(archive.read("Diagnostics.json"))
            self.assertEqual(evidence["poses"][0]["origin"], "owner-profile-native-pointer")
            self.assertEqual(evidence["poses"][1]["feature.readiness"], "pending: calculation")
            self.assertEqual(evidence["poses"][1]["workshop.data"], "provisional: calculation")
            self.assertIn(b"Captures: 2/12", archive.read("Verification report.md"))
            self.assertIn(b"workshop-opps", archive.read("Verification report.md"))
            self.assertIn(b"guided native pointer", archive.read("Start Here.md"))
            self.assertIn(b"2/12 requested poses", archive.read("Run Status.md"))
            self.assertEqual(archive.read("Native screenshots/01-first.jpg"), b"original-110")

    def test_production_review_uses_same_latest_native_pairing(self):
        for epoch in (110,112):
            self.capture(epoch)
        self.save_reports((110,"production","focused"))
        text=self.scratch.read_text().replace('"design-studio"','"visual-modernization"')
        old=self.report(110,"production","focused").encode().hex()
        new=self.report(110,"production","focused").replace("run: design-studio", "run: visual-modernization").encode().hex()
        self.scratch.write_text(text.replace(old,new))
        path=pack.package(self.wow,self.output,scale=None)
        with ZipFile(path) as archive:
            self.assertIn(b"run: visual-modernization",archive.read("Native report.txt"))
            self.assertEqual(archive.read("Native screenshots/01-first.jpg"),b"original-110")

    def test_physical_and_passive_reviews_keep_auction_identity(self):
        for phase in ("live", "pointer-guided"):
            with self.subTest(phase=phase):
                for epoch in (110, 112):
                    self.capture(epoch)
                self.save_reports((110, phase, "focused"))
                original = self.report(110, phase, "focused")
                updated = original.replace("run: design-studio", "run: visual-modernization")
                updated += " capture.surface=auction capture.phase=" + phase
                content = self.scratch.read_text().replace('"design-studio"', '"visual-modernization"')
                self.scratch.write_text(content.replace(original.encode().hex(), updated.encode().hex()))
                path = pack.package(self.wow, self.output, scale=None)
                self.assertTrue(path.name.startswith("TwichUI-v2.4-auction-" + phase))
                with ZipFile(path) as archive:
                    self.assertEqual(archive.read("Native screenshots/01-first.jpg"), b"original-110")

    def test_unflushed_new_run_never_packages_previous_run(self):
        for epoch in (101, 103, 110, 112):
            self.capture(epoch)
        self.save_reports((101, "old"))
        with self.assertRaisesRegex(ValueError, "newer than the latest saved"):
            pack.package(self.wow, self.output)
        self.assertFalse(self.output.exists())
        self.save_reports((101, "old"), (110, "latest"))
        path = pack.package(self.wow, self.output)
        with ZipFile(path) as bundle:
            self.assertEqual(bundle.read("Native screenshots/01-first.jpg"), b"original-110")

    def test_consolidated_migration_selects_latest_matching_candidate_and_originals(self):
        for epoch in (101, 103, 110, 112, 120, 122):
            self.capture(epoch)
        rows = []
        for first, revision, suite, surface in ((101, "old", "visual-modernization", "auction"),
                                                (110, "current", "visual-modernization", "auction"),
                                                (120, "current", "migration-review", "migration")):
            report = self.report(first, revision, "focused").replace("design-studio", suite)
            report += f" capture.surface={surface} capture.phase=candidate"
            if surface == "migration":
                report += " capture.selection=all p01.category=windows p02.category=gameplay p02.origin=synthetic-fixture coverage.gameplay-active-tracker=pending: active run required"
            rows.append('{["suite"]="%s",["finishedAt"]=%d,["reportHex"]="%s",}' % (suite, first+3, report.encode().hex()))
        self.scratch.write_text('TwichUITestLabEvidenceDB = {["schema"]=2,["reports"]={' + ",".join(rows) + "}}")
        path = pack.package_migration(self.wow, self.output)
        with ZipFile(path) as archive:
            diagnostics = json.loads(archive.read("Diagnostics.json"))
            self.assertEqual(diagnostics["source_revision"], "current")
            self.assertEqual(len(diagnostics["poses"]), 4)
            for row, epoch in zip(diagnostics["poses"], (110, 112, 120, 122)):
                self.assertEqual(archive.read(row["file"]), f"original-{epoch}".encode())
            self.assertIn(b"pending: active run required", archive.read("Migration coverage report.md"))
            self.assertIn(b"Game", archive.read("Visual index.md"))
        # Same dates with a different deployed revision cannot become a combined review.
        altered = bytes.fromhex(rows[-1].split('["reportHex"]="')[1].split('"')[0]).decode()
        self.scratch.write_text(self.scratch.read_text().replace(altered.encode().hex(), altered.replace("source.revision=current", "source.revision=other").encode().hex()))
        with self.assertRaisesRegex(ValueError, "same deployed candidate"):
            pack.package_migration(self.wow, self.output)

    def test_same_count_with_wrong_epochs_is_rejected(self):
        self.capture(110)
        self.capture(111)
        self.save_reports((110, "wrong"))
        # The file count is correct but the second screenshot predates its request.
        with self.assertRaisesRegex(ValueError, "do not match its capture epochs"):
            pack.package(self.wow, self.output)
        self.assertFalse(self.output.exists())

    def save_spellcraft(self, first=110, revision="1234567890abcdef0123456789abcdef01234567", requested=None):
        for epoch in (first, first + 2):
            self.capture(epoch)
        self.save_reports((first, revision, "spellcraft"))
        original = self.report(first, revision, "spellcraft")
        enriched = original.replace("run: design-studio | ended:",
            "client 1.60.1 build 71619 interface 16001\nrun: design-studio | 1 fail | ended:").replace(
            "capture.pose.01=first", "capture.pose.01=spellcraft-gameplay-previous").replace(
            "capture.pose.02=second", "capture.pose.02=spellcraft-gameplay-r3")
        enriched += " physical.width=3440 physical.height=1440 effective.scale=0.64"
        if requested is not None:
            enriched += f" capture.requested={requested}"
        self.scratch.write_text(self.scratch.read_text().replace(original.encode().hex(), enriched.encode().hex()))
        return enriched

    def test_directory_is_the_default_and_retains_r3_live_native_bytes(self):
        report = self.save_spellcraft()
        args = ["package_design_review.py", "--wow", str(self.wow), "--output-dir", str(self.output),
                "--mode", "spellcraft", "--revision", "12345678"]
        with (patch.object(sys, "argv", args),
              patch.object(sys, "platform", "linux"),
              patch.object(pack, "windows_root", return_value=(self.output, r"C:\Reviews")) as root,
              patch.object(pack.review, "collect", wraps=pack.review.collect) as collector,
              patch.object(pack.review, "design_bundle", wraps=pack.review.design_bundle) as stage):
            with redirect_stdout(StringIO()) as stdout:
                self.assertEqual(pack.main(), 0)
        root.assert_called_once_with(str(self.output))
        self.assertFalse(collector.call_args.args[1].is_relative_to(self.output))
        self.assertTrue(stage.call_args.args[1].is_relative_to(self.output / "spellcraft"))
        self.assertIn(r"C:\Reviews\spellcraft", stdout.getvalue())
        series = self.output / "spellcraft"
        latest = json.loads((series / "latest.json").read_text())
        directory = series / latest["path"]
        manifest = json.loads((directory / "manifest.json").read_text())
        self.assertEqual(manifest["run_id"], latest["run_id"])
        self.assertEqual(manifest["revision"], latest["revision"])
        self.assertTrue(manifest["captured_at"].endswith("+00:00"))
        self.assertEqual(manifest["capture"], {"complete": True, "expected": 2, "actual": 2, "omissions": []})
        self.assertEqual(manifest["client"]["build"], "71619")
        self.assertEqual(manifest["display"]["ui_scale"], "0.64")
        self.assertIn("1 fail", manifest["diagnostics"]["runner_summary"])
        self.assertIn("No unambiguous Spellcraft probe", " ".join(manifest["diagnostics"]["omissions"]))
        self.assertEqual((directory / "diagnostics" / "Native report.txt").read_text(), report)
        self.assertTrue((directory / "START-HERE.md").is_file())
        for row, epoch in zip(manifest["screenshots"], (110, 112), strict=True):
            source = (self.shots / row["original"]).read_bytes()
            self.assertEqual(row["original"], f"native-{epoch}.jpg")
            self.assertEqual((directory / row["path"]).read_bytes(), source)
            self.assertEqual(manifest["files"][row["path"]], {"bytes": len(source), "sha256": sha256(source).hexdigest()})
        self.assertEqual(pack.export_directory(self.wow, self.output), directory)
        self.assertEqual(set(series.iterdir()), {directory, series / "latest.json"})
        self.assertFalse(list(self.output.rglob("*.zip")))

    def test_spellcraft_links_most_recent_compatible_pre_capture_probe(self):
        self.save_spellcraft(first=810)
        revision = "1234567890abcdef0123456789abcdef01234567"
        probe = f"client 1.60.1 build 71619 interface 16001\nrevision: {revision}\nObserved native cooldown."
        reports = [(200, probe + " old"), (750, probe), (800, probe.replace("71619", "71000")),
                   (801, probe.replace(revision, "wrong")), (815, probe + " after")]
        saved_reports = pack.saved_reports
        with patch.object(pack, "saved_reports", side_effect=lambda wow, suites:
                          reports if suites == ("spellcraft-probe",) else saved_reports(wow, suites)):
            directory = pack.export_directory(self.wow, self.output, mode="spellcraft")
        manifest = json.loads((directory / "manifest.json").read_text())
        self.assertEqual((directory / "diagnostics/Spellcraft probe.txt").read_text(), probe)
        self.assertEqual(manifest["diagnostics"]["spellcraft_probe_completed_at"], pack.utc_stamp(750))

    def spellcraft_session(self, uid, started, *, revision="1234567890abcdef0123456789abcdef01234567", build="71619"):
        session = observatory_session(uid=uid, start=started)
        session.update(name="Spellcraft", duration=30)
        session["twichui"]["build"] = revision
        session["client"]["build"] = build
        session["capture"]["note"] = r"C:\Users\review-owner\WTF\Account\private\trace"
        return session

    def save_spellcraft_sessions(self, *sessions):
        (self.scratch.parent / "TwichUI_DeveloperLab.lua").write_text(observatory_db(list(sessions)), encoding="utf-8")

    def test_spellcraft_includes_the_latest_redacted_gameplay_trace_in_verified_directory(self):
        self.save_spellcraft(first=810)
        matching = self.spellcraft_session("matching", 710)
        matching["bookmarks"][0].update(t=42, unix=752)
        matching["pauses"] = [{"from": 1, "to": 31}]
        later = dict(self.spellcraft_session("paused-after-sweep", 730), pauses=[{"from": 1, "to": 74}])
        self.save_spellcraft_sessions(self.spellcraft_session("too-old", 100), self.spellcraft_session("earlier", 730),
                                      matching, self.spellcraft_session("future", 785), later,
                                      self.spellcraft_session("old-revision", 745, revision="12345678"),
                                      self.spellcraft_session("another-client-build", 750, build="71000"),
                                      dict(self.spellcraft_session("other-name", 755), name="Another session"),
                                      dict(self.spellcraft_session("passive", 760), mode="passive"))
        (self.shots / "bookmark.jpg").write_bytes(b"private bookmark")
        os.utime(self.shots / "bookmark.jpg", (752, 752))
        with redirect_stdout(StringIO()) as stdout:
            directory = pack.export_directory(self.wow, self.output, mode="spellcraft")
        self.assertEqual(stdout.getvalue(), "")
        manifest = json.loads((directory / "manifest.json").read_text())
        trace = manifest["diagnostics"]["spellcraft_performance"]
        self.assertEqual(trace["completed_at"], pack.utc_stamp(770))
        report = json.loads((directory / trace["path"] / "performance-summary.json").read_text())
        self.assertEqual(report["frames"]["avgFps"], 50)
        summary = json.loads((directory / trace["path"] / "session-summary.json").read_text())
        self.assertEqual(summary["uid"], "matching")
        self.assertIn(r"Users\<user>\WTF\Account\<account>", summary["note"])
        for item in (directory / trace["path"]).rglob("*"):
            if item.is_file():
                self.assertEqual(manifest["files"][item.relative_to(directory).as_posix()], pack.file_stats(item))
        self.assertFalse(list(directory.rglob("bookmark.jpg")))
        self.assertFalse(list((directory / trace["path"]).rglob("*.jpg")))
        self.assertFalse(list(directory.rglob("*.zip")))
        self.assertIn("recorded gameplay performance trace", (directory / "START-HERE.md").read_text())
        self.assertEqual(pack.export_directory(self.wow, self.output, mode="spellcraft"), directory)

    def test_ambiguous_or_damaged_spellcraft_traces_leave_a_review_omission(self):
        self.save_spellcraft(first=810)
        self.save_spellcraft_sessions(self.spellcraft_session("one", 740), self.spellcraft_session("two", 740))
        directory = pack.export_directory(self.wow, self.output, mode="spellcraft")
        manifest = json.loads((directory / "manifest.json").read_text())
        self.assertIsNone(manifest["diagnostics"]["spellcraft_performance"])
        self.assertIn("No unambiguous Spellcraft Observatory", " ".join(manifest["diagnostics"]["omissions"]))
        self.save_spellcraft(first=820)
        broken = self.spellcraft_session("broken", 750)
        del broken["capture"]["frames"]
        self.save_spellcraft_sessions(broken)
        newer = pack.export_directory(self.wow, self.output, mode="spellcraft")
        manifest = json.loads((newer / "manifest.json").read_text())
        self.assertIsNone(manifest["diagnostics"]["spellcraft_performance"])
        self.assertIn("could not be verified and exported", " ".join(manifest["diagnostics"]["omissions"]))
        self.assertEqual(json.loads((newer.parent / "latest.json").read_text())["path"], newer.name)

    def test_rejects_invalid_build_partial_report_and_unflushed_capture(self):
        self.save_spellcraft(requested=3)
        with self.assertRaisesRegex(ValueError, "requested 3"):
            pack.export_directory(self.wow, self.output, mode="spellcraft")
        self.assertFalse((self.output / "spellcraft/latest.json").exists())
        self.save_spellcraft()
        with self.assertRaisesRegex(ValueError, "does not match revision"):
            pack.export_directory(self.wow, self.output, revision="9876543")
        self.capture(120)
        with self.assertRaisesRegex(ValueError, "newer than the latest saved"):
            pack.export_directory(self.wow, self.output)
        self.assertFalse((self.output / "spellcraft/latest.json").exists())

    def test_finalization_and_reload_receipt_travel_with_the_acknowledged_run(self):
        self.save_spellcraft()
        previous = pack.export_directory(self.wow, self.output)
        pointer = previous.parent / "latest.json"
        original_pointer = pointer.read_bytes()
        report = self.save_spellcraft(130)
        pending = report + "\ncapture-finalized: pending"
        saved = self.scratch.read_text()
        self.scratch.write_text(saved.replace(report.encode().hex(), pending.encode().hex()))
        with self.assertRaisesRegex(ValueError, "did not finish finalization"):
            pack.export_directory(self.wow, self.output)
        self.assertEqual(pointer.read_bytes(), original_pointer)
        final = report + "\ncapture-finalized: complete\nreload-receipt: logout-during-confirmed-call\n"
        self.scratch.write_text(saved.replace(report.encode().hex(), final.encode().hex()))
        directory = pack.export_directory(self.wow, self.output)
        manifest = json.loads((directory / "manifest.json").read_text())
        self.assertEqual(manifest["diagnostics"]["reload_receipt"], "logout-during-confirmed-call")
        self.assertEqual((directory / "diagnostics/Native report.txt").read_text(), final)
        self.assertTrue(previous.is_dir())

    def test_watcher_exports_each_new_capture_from_the_deployed_build_once(self):
        self.assertIsNone(watcher.export_available(self.wow, self.output))
        toc = self.wow / watcher.LAB_TOC
        toc.parent.mkdir(parents=True)
        toc.write_text("## X-TwichUI-Revision: fedcba98\n")
        self.save_spellcraft()
        self.assertIsNone(watcher.export_available(self.wow, self.output))
        self.assertFalse(self.output.exists())

        toc.write_text("## X-TwichUI-Revision: 12345678\n")
        first = watcher.export_available(self.wow, self.output)
        self.assertTrue(first.is_dir())
        with patch.object(pack, "export_directory", side_effect=AssertionError("duplicate export")):
            self.assertIsNone(watcher.export_available(self.wow, self.output))
            self.save_reports((120, "12345678", "focused"))
            self.assertIsNone(watcher.export_available(self.wow, self.output))

        self.save_spellcraft(130)
        second = watcher.export_available(self.wow, self.output)
        self.assertNotEqual(first, second)
        self.assertTrue(first.is_dir())
        self.assertEqual(json.loads((second.parent / "latest.json").read_text())["path"], second.name)

    def test_living_highlights_watcher_exports_first_build_reports_and_full_pose_names(self):
        mode = pack.LIVING_HIGHLIGHTS
        build = "1234567890ab-dirty-highlights-479f99814b5f"
        core = self.wow / watcher.CORE_TOC
        core.parent.mkdir(parents=True)
        core.write_text("## X-Build: 1234567890ab-dirty-highlights-000000000000\n")
        self.capture(110)
        self.capture(112)
        report = self.report(110, build).replace("run: design-studio", f"run: {mode}")
        report = report.replace("capture.pose.02=second", "capture.pose.02=Proc activation")
        report = report.replace(" evidence.kind=native-client-screenshot", "")
        report = report.replace(" capture.mode=full", " capture.fixture=Native client, synthetic claims on production-rendered buttons")
        newer_unrelated = self.report(120, "1234567890ab")
        self.scratch.write_text('TwichUITestLabEvidenceDB = {["schema"]=2,["reports"]={'
                                + '{["suite"]="living-highlights",["finishedAt"]=113,["reportHex"]="' + report.encode().hex() + '",},'
                                + '{["suite"]="design-studio",["finishedAt"]=123,["reportHex"]="' + newer_unrelated.encode().hex() + '",}}}')
        self.assertIsNone(watcher.export_available(self.wow, self.output, mode))
        core.write_text(f"## X-Build: {build}\n")
        run = watcher.export_available(self.wow, self.output, mode)
        self.assertEqual(run.parent, self.output / mode)
        self.assertEqual((run / "Native screenshots/02-Proc activation.jpg").read_bytes(), b"original-112")
        self.assertEqual((run / "diagnostics" / pack.review.NATIVE_REPORT).read_text(), report)
        manifest = json.loads((run / "manifest.json").read_text())
        self.assertEqual((manifest["mode"], manifest["suite"], manifest["revision"]), (mode, mode, build))
        self.assertEqual(manifest["screenshots"][1]["pose"], "Proc activation")
        self.assertIsNone(watcher.export_available(self.wow, self.output, mode))
        archive = pack.package(self.wow, self.output, mode=mode, revision=build)
        with ZipFile(archive) as bundle:
            self.assertEqual(bundle.read("Native screenshots/02-Proc activation.jpg"), b"original-112")

    def test_databar_watcher_uses_the_core_build_and_its_own_series(self):
        core = self.wow / watcher.CORE_TOC
        core.parent.mkdir(parents=True)
        core.write_text("## X-Build: 1234567890ab\n")
        self.capture(110)
        self.capture(112)
        self.save_reports((110, "fedcba987654", "databars"))
        self.assertIsNone(watcher.export_available(self.wow, self.output, "databars"))
        self.assertFalse(self.output.exists())

        self.save_reports((110, "1234567890ab", "databars"))
        self.assertIsNone(watcher.export_available(self.wow, self.output))
        first = watcher.export_available(self.wow, self.output, "databars")
        self.assertEqual(first.parent, self.output / "databars")
        manifest = json.loads((first / "manifest.json").read_text())
        self.assertEqual(manifest["mode"], "databars")
        self.assertEqual(manifest["revision"], "1234567890ab")
        self.assertEqual(manifest["capture"]["actual"], 2)
        self.assertEqual((first / manifest["screenshots"][0]["path"]).read_bytes(), b"original-110")
        self.assertFalse((self.output / "spellcraft").exists())
        with patch.object(pack, "export_directory", side_effect=AssertionError("duplicate export")):
            self.assertIsNone(watcher.export_available(self.wow, self.output, "databars"))

        core.write_text("## X-Build: fedcba987654\n")
        self.assertIsNone(watcher.export_available(self.wow, self.output, "databars"))
        self.capture(120)
        self.capture(122)
        self.save_reports((120, "fedcba987654", "databars"))
        second = watcher.export_available(self.wow, self.output, "databars")
        self.assertTrue(first.is_dir())
        self.assertEqual(json.loads((second.parent / "latest.json").read_text())["path"], second.name)

    def test_databar_watcher_exports_designer_reviews_to_a_separate_series(self):
        core = self.wow / watcher.CORE_TOC
        core.parent.mkdir(parents=True)
        core.write_text("## X-Build: 1234567890ab-dirty\n")
        self.capture(110)
        self.capture(112)

        def save(mode, revision, selection):
            report = self.report(110, revision, mode).replace("run: design-studio", "run: migration-review")
            report += f" capture.surface=migration capture.selection={selection}"
            self.scratch.write_text('TwichUITestLabEvidenceDB = {["schema"]=2,["reports"]={'
                                    '{["suite"]="migration-review",["finishedAt"]=113,["reportHex"]="'
                                    + report.encode().hex() + '",}}}')

        save("focused", "1234567890ab-dirty", "canvasrefine")
        self.assertIsNone(watcher.export_available(self.wow, self.output, "databars"))
        save("databardesigner", "unavailable", "databardesigner")
        self.assertIsNone(watcher.export_available(self.wow, self.output, "databars"))
        save("databardesigner", "1234567890ab-dirty", "databardesigner")
        result = watcher.export_available(self.wow, self.output, "databars")
        self.assertEqual(result.parent, self.output / "databardesigner")
        self.assertFalse((self.output / "databars").exists())
        self.assertEqual(json.loads((result.parent / "latest.json").read_text())["path"], result.name)
        manifest = json.loads((result / "manifest.json").read_text())
        self.assertEqual(manifest["suite"], "migration-review")
        self.assertEqual(manifest["capture"]["actual"], 2)
        self.assertIsNone(watcher.export_available(self.wow, self.output, "databars"))

    def test_mac_watcher_packages_dirty_databars_capture_and_updates_latest(self):
        (self.wow / "Wow.exe").unlink()
        executable = self.wow / "World of Warcraft.app/Contents/MacOS/World of Warcraft"
        executable.parent.mkdir(parents=True)
        executable.touch()
        core = self.wow / watcher.CORE_TOC
        core.parent.mkdir(parents=True)
        core.write_text("## X-Build: 1234567-dirty\n")
        args = ["watch_spellcraft_review.py", "--wow", str(self.wow), "--mode", "databars", "--once"]
        first = self.output / "databars/latest.json"
        with (patch.object(sys, "argv", args), patch.object(sys, "platform", "darwin"),
              patch.dict(os.environ, {"TUI_REVIEW_DIR": str(self.output)}), redirect_stdout(StringIO())):
            for epoch, revision in ((110, "1234567890ab"), (120, "1234567890ab-dirty"), (130, "1234567890ab-dirty")):
                self.capture(epoch)
                self.capture(epoch + 2)
                self.save_reports((epoch, revision, "databars"))
                self.assertEqual(watcher.main(), 0)
                if epoch == 110:
                    self.assertFalse(first.exists())
                else:
                    latest = json.loads(first.read_text())
                    self.assertEqual(latest["revision"], revision)
                    manifest = first.parent / latest["path"] / "manifest.json"
                    self.assertEqual(json.loads(manifest.read_text())["capture"]["actual"], 2)
                    if epoch == 120:
                        earlier = manifest
                    else:
                        self.assertNotEqual(manifest, earlier)
                        self.assertTrue(earlier.is_file())

    def test_interrupted_copy_keeps_latest_complete_run_and_removes_stage(self):
        self.save_spellcraft()
        previous = pack.export_directory(self.wow, self.output)
        pointer = previous.parent / "latest.json"
        original = pointer.read_bytes()
        self.save_spellcraft(120)
        with patch.object(pack.review, "copy2", side_effect=PermissionError("copy interrupted")):
            with self.assertRaisesRegex(PermissionError, "copy interrupted"):
                pack.export_directory(self.wow, self.output)
        self.assertEqual(pointer.read_bytes(), original)
        self.assertEqual(set(previous.parent.iterdir()), {previous, pointer})
        current = pack.export_directory(self.wow, self.output)
        self.assertNotEqual(previous, current)
        self.assertTrue(previous.is_dir())
        self.assertEqual(json.loads(pointer.read_bytes())["path"], current.name)

    def test_collisions_preserve_existing_files_and_pointer(self):
        self.save_spellcraft()
        directory = pack.export_directory(self.wow, self.output)
        pointer = directory.parent / "latest.json"
        original = pointer.read_bytes()
        screenshot = directory / "Native screenshots/01-spellcraft-gameplay-previous.jpg"
        screenshot.write_bytes(b"preexisting other content")
        with self.assertRaisesRegex(ValueError, "A different review already exists"):
            pack.export_directory(self.wow, self.output)
        self.assertEqual(screenshot.read_bytes(), b"preexisting other content")
        self.assertEqual(pointer.read_bytes(), original)
        self.assertEqual(set(directory.parent.iterdir()), {directory, pointer})

    def test_permission_error_is_reported_without_falling_back_to_zip(self):
        self.save_spellcraft()
        args = ["package_design_review.py", "--wow", str(self.wow), "--output-dir", str(self.output)]
        with patch.object(sys, "argv", args), patch.object(pack, "windows_root", return_value=(self.output, r"C:\Reviews")):
            with patch.object(pack.review, "copy2", side_effect=PermissionError("read-only Windows directory")):
                with patch.object(sys, "stderr", new_callable=StringIO) as error:
                    self.assertEqual(pack.main(), 1)
        self.assertIn("read-only Windows directory", error.getvalue())
        self.assertEqual(list(self.output.rglob("*")), [self.output / "spellcraft"])

    def test_mac_review_exports_native_captures_to_local_directory(self):
        self.save_spellcraft()
        (self.wow / "Wow.exe").unlink()
        executable = self.wow / "World of Warcraft.app/Contents/MacOS/World of Warcraft"
        executable.parent.mkdir(parents=True)
        executable.touch()
        args = ["package_design_review.py", "--wow", str(self.wow)]
        with (patch.object(sys, "argv", args), patch.object(sys, "platform", "darwin"),
              patch.dict(os.environ, {"TUI_REVIEW_DIR": str(self.output)}), redirect_stdout(StringIO())):
            self.assertEqual(pack.main(), 0)
        self.assertTrue((self.output / "spellcraft/latest.json").is_file())

    @unittest.skipIf(os.name == "nt", "WSL path translation and mount behavior")
    def test_windows_root_prefers_override_then_environment_then_config(self):
        fake_drive = Path(self.temp.name).resolve()
        config = fake_drive / "settings" / "twichui"
        config.mkdir(parents=True)
        (config / "review.json").write_text(json.dumps({"review_dir": r"C:\Configured"}))

        def translate(args, **kwargs):
            _, option, path = args
            if option == "-u":
                converted = str(fake_drive / path[3:].replace("\\", "/"))
            else:
                converted = "C:\\" + Path(path).relative_to(fake_drive).as_posix().replace("/", "\\")
            return pack.subprocess.CompletedProcess(args, 0, converted + "\n", "")

        with patch.object(pack.subprocess, "run", side_effect=translate), patch.object(Path, "is_mount", return_value=True):
            with patch.dict(os.environ, {"XDG_CONFIG_HOME": str(config.parent)}, clear=True):
                self.assertEqual(pack.windows_root(), (fake_drive / "Configured", r"C:\Configured"))
                os.environ["TUI_REVIEW_DIR"] = r"C:\Environment"
                self.assertEqual(pack.windows_root()[0], fake_drive / "Environment")
                self.assertEqual(pack.windows_root(str(fake_drive / "Override"))[1], r"C:\Override")
            with patch.object(Path, "is_mount", return_value=False):
                with self.assertRaisesRegex(ValueError, "not mounted"):
                    pack.windows_root(r"C:\Unavailable")


if __name__ == "__main__":
    unittest.main()
