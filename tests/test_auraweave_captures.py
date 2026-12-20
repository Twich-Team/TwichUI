"""Capture selection contracts, with no simulator launch or shared lab writes."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / "tools/simlab/auraweave.sh"


class AuraweaveCaptures(unittest.TestCase):
    def test_default_catalog_is_bounded_and_covers_visual_requirements(self):
        # A listing must work before any lab exists and must not create artifacts.
        with tempfile.TemporaryDirectory() as scratch:
            lab = Path(scratch) / "missing-lab"
            env = dict(os.environ, WOWSIM_LAB=str(lab), SIMLAB_RUN=str(lab / "capture"))
            result = subprocess.run(["bash", str(SCRIPT), "--list"], env=env, text=True, capture_output=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertFalse(lab.exists())
        poses = result.stdout.splitlines()
        self.assertEqual(len(poses), len(set(poses)), "no redundant default launches")
        self.assertLessEqual(len(poses), 32, "orthogonal catalog, not a full Cartesian product")
        expected = {"home", "design", "auras", "auras-hidden", "position", "profiles", "transport", "narrow-fill", "narrow-duration", "narrow-position",
                    "preset-static", "preset-minimal", "preset-bronze", "scope-helpful", "scope-harmful",
                    "motion-static", "motion-subtle", "motion-enhanced", "reduced", "reduced-global", "playback"}
        expected.update("design-" + part for part in ("background", "fill", "icon", "name", "duration", "stacks", "border", "motion"))
        self.assertTrue(expected.issubset(poses), expected - set(poses))

    def test_unknown_pose_fails_before_staging_or_artifact_creation(self):
        for pose in ("missing", "design;false", "../../outside"):
            with self.subTest(pose=pose), tempfile.TemporaryDirectory() as scratch:
                lab = Path(scratch) / "missing-lab"
                result = subprocess.run(["bash", str(SCRIPT), pose], text=True, capture_output=True,
                                        env=dict(os.environ, WOWSIM_LAB=str(lab), SIMLAB_RUN=str(lab / "capture")))
                self.assertEqual(result.returncode, 2)
                self.assertIn("unknown Auraweave pose", result.stderr)
                self.assertFalse(lab.exists())


if __name__ == "__main__":
    unittest.main()
