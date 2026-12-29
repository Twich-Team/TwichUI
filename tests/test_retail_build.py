#!/usr/bin/env python3
"""The per-client builds (tools/client_build.py), the development-only Retail build's offline load test
(tests/retail_load.lua) and tools/deploy_dev.py against a made-up game folder. Runs by itself."""
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
import client_build  # noqa: E402
import deploy_dev  # noqa: E402
import release  # noqa: E402

CORE = client_build.CORE


def files(folder):
    return {p.relative_to(folder).as_posix() for p in Path(folder).rglob("*") if p.is_file()}


class Built(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.retail = Path(cls.tmp.name) / "retail"
        cls.forever = Path(cls.tmp.name) / "forever"
        cls.retail_addons, cls.commit = client_build.build("retail", cls.retail)
        cls.forever_addons, _ = client_build.build("forever", cls.forever)

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def test_retail_tocs_and_contents(self):
        self.assertEqual(set(self.retail_addons), {CORE, release.SETTINGS, release.DIAGNOSTICS, client_build.LAB})
        for addon in self.retail_addons:
            headers, entries = client_build.read_toc(self.retail / addon / f"{addon}.toc")
            self.assertIn("## Interface: 120107", headers)
            self.assertFalse([h for h in headers if "Curse" in h], addon)
            for entry in entries:
                self.assertTrue((self.retail / addon / entry).is_file(), f"{addon}/{entry}")
        core = (self.retail / CORE / f"{CORE}.toc").read_text(encoding="utf-8")
        self.assertIn(f"## X-Build: {self.commit}", core)
        _, entries = client_build.read_toc(self.retail / CORE / f"{CORE}.toc")
        self.assertEqual(entries[entries.index("Core.lua") + 1], "retail/Client.lua")
        self.assertEqual(entries[-1], "retail/Unsupported.lua")
        for left_out in ("adventure", "auction", "nav", "map", "modules/MageSell.lua", "inventory"):
            self.assertFalse((self.retail / CORE / left_out).exists(), left_out)
        for wanted in ("actionbars/Main.lua", "libs/LibActionButton-1.0/LibActionButton-1.0.lua", "media/design-v1"):
            self.assertTrue((self.retail / CORE / wanted).exists(), wanted)

    def test_every_developer_lab_file_is_taken(self):
        _, source = client_build.read_toc(ROOT / client_build.LAB / f"{client_build.LAB}.toc")
        _, staged = client_build.read_toc(self.retail / client_build.LAB / f"{client_build.LAB}.toc")
        self.assertEqual(source, staged)

    def test_forever_is_the_repository_folders(self):
        self.assertEqual(set(self.forever_addons), set(release.ADDONS) | {client_build.LAB, client_build.STUDIO})
        for addon in self.forever_addons:
            source = {f for f in files(ROOT / addon)
                      if not f.endswith((":Zone.Identifier", ".code-workspace", ".pyc"))
                      and not Path(f).name.startswith(".git")}
            self.assertEqual(files(self.forever / addon), source, addon)
        self.assertFalse((self.forever / CORE / client_build.ADAPTER_DIR).exists())
        for path in (ROOT / CORE).rglob("*.toc"):
            self.assertNotIn("retail", path.read_text(encoding="utf-8").lower().replace("retail-only", ""))

    def test_release_package_leaves_retail_out(self):
        meta = (ROOT / ".pkgmeta").read_text(encoding="utf-8")
        ignored = meta.split("\nignore:", 1)[1]
        self.assertRegex(ignored, r"(?m)^\s+- tools$")
        self.assertNotIn("tools/", meta.split("move-folders:", 1)[1].split("\n\n", 1)[0])
        self.assertNotIn(client_build.LAB, release.ADDONS)

    @unittest.skipUnless(shutil.which("lua5.1"), "lua5.1 is not installed")
    def test_retail_loads_offline(self):
        source = Path(os.environ.get("WOW_UI_RETAIL") or ROOT.parent / "wow-ui-retail")
        command = ["lua5.1", str(ROOT / "tests/retail_load.lua"), str(self.retail)]
        if (source / "Interface/AddOns").is_dir():
            command.append(str(source))
        else:
            print("no Retail interface source: Retail's functions and events are not checked")
        run = subprocess.run(command, capture_output=True, text=True, timeout=120)
        self.assertEqual(run.returncode, 0, run.stdout + run.stderr)


class Deploy(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.wow = Path(tmp.name) / "World of Warcraft"
        self.addons = self.wow / "_retail_/Interface/AddOns"
        (self.addons / "OtherAddon").mkdir(parents=True)
        (self.addons / "OtherAddon/OtherAddon.toc").write_text("## Title: Other\n")
        (self.wow / "_retail_/WTF").mkdir()
        (self.wow / "_retail_/WTF/keep.lua").write_text("x=1\n")
        (self.wow / ".build.info").write_text(
            "Branch!STRING:0|Active!DEC:1|Version!STRING:0|Product!STRING:0\nus|1|12.1.7.71586|wow\n")
        self.env = {"HOME": tmp.name}
        self.said = []

    def deploy(self, client="retail", **kw):
        deploy_dev.deploy(client, kw.pop("wow_root", str(self.wow)), env=self.env, log=self.said.append, **kw)

    def test_dry_run_writes_nothing(self):
        before = files(self.wow)
        self.deploy(dry_run=True)
        self.assertEqual(files(self.wow), before)
        self.assertTrue(any("12.1.7.71586" in line for line in self.said))

    def test_deploy_twice_touches_only_its_own(self):
        self.deploy()
        (self.addons / CORE / "stale.lua").write_text("")
        self.deploy()
        self.assertTrue((self.addons / CORE / deploy_dev.MARKER).is_file())
        self.assertFalse((self.addons / CORE / "stale.lua").exists())
        self.assertTrue((self.addons / "OtherAddon/OtherAddon.toc").is_file())
        self.assertEqual((self.wow / "_retail_/WTF/keep.lua").read_text(), "x=1\n")
        self.assertFalse([p for p in self.addons.iterdir() if p.name.startswith(".")])

    def test_mac_forever_install_can_deploy_before_first_launch(self):
        forever = self.wow / "_forever_"
        exe = forever / "World of Warcraft.app/Contents/MacOS/World of Warcraft"
        exe.parent.mkdir(parents=True)
        exe.touch()
        (self.wow / ".build.info").write_text(
            "Version!STRING:0|Product!STRING:0\n1.60.1.71619|wowf\n")
        with patch.object(deploy_dev.sys, "platform", "darwin"), patch.object(deploy_dev, "MAC_WOW_ROOT", self.wow):
            before = files(forever)
            self.deploy("forever", wow_root=None, dry_run=True)
            self.assertEqual(files(forever), before)
            self.deploy("forever", wow_root=None)
        self.assertTrue((forever / "Interface/AddOns" / CORE / deploy_dev.MARKER).is_file())

    def test_foreign_folder_of_the_same_name_stops_everything(self):
        (self.addons / "TwichUI_Settings").mkdir()
        (self.addons / "TwichUI_Settings/mine.txt").write_text("keep")
        with self.assertRaisesRegex(deploy_dev.DeployError, "does not look like"):
            self.deploy()
        self.assertFalse((self.addons / CORE).exists())
        self.assertEqual((self.addons / "TwichUI_Settings/mine.txt").read_text(), "keep")

    def test_a_link_is_left_alone(self):
        (self.addons / CORE).symlink_to(ROOT / CORE, target_is_directory=True)
        with self.assertRaisesRegex(deploy_dev.DeployError, "is a link"):
            self.deploy()
        self.assertTrue((ROOT / CORE / "Core.lua").is_file())

    def test_missing_or_wrong_client(self):
        with self.assertRaisesRegex(deploy_dev.DeployError, "Forever was not found"):
            self.deploy("forever")
        with self.assertRaisesRegex(deploy_dev.DeployError, "Retail was not found"):
            self.deploy(wow_root=str(self.wow / "nowhere"))
        (self.wow / "_forever_/Interface/AddOns").mkdir(parents=True)
        with self.assertRaisesRegex(deploy_dev.DeployError, "no installed Forever"):
            self.deploy("forever")
        self.env["TWICHUI_RETAIL_DIR"] = str(self.wow / "_forever_")
        with self.assertRaisesRegex(deploy_dev.DeployError, "not a _retail_ folder"):
            self.deploy(wow_root=None)


if __name__ == "__main__":
    unittest.main()
