"""Marker-free packaging must select exactly the latest completed native run."""

from io import BytesIO
import json
import os
from pathlib import Path
import sys
import tempfile
import unittest
from zipfile import ZipFile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import package_design_review as pack


class PackageDesignReviewTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        root = Path(self.temp.name)
        self.wow, self.output = root / "Forever", root / "review"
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


if __name__ == "__main__":
    unittest.main()
