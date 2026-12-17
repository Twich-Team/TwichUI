from copy import deepcopy
import json
import re
import sys
from pathlib import Path
import unittest


ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
import adventure_cartography_position as atlas


class AtlasPosition(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.evidence = json.loads(atlas.EVIDENCE.read_text())

    def test_complete_atlas_inventory_is_build_pinned(self):
        source = (ROOT / "!!!TwichUI/adventure/data/Cartography.lua").read_text()
        floors = set(map(int, re.findall(r"\[(\d+)\] = (?:Sheet\(|\{ art =)", source)))
        registered = {item["floor"] for chart in self.evidence["instances"].values() for item in chart}
        withheld = {item["floor"] for item in self.evidence["unresolved"]}
        self.assertEqual(len(floors), 34)
        self.assertEqual(floors, registered | withheld)
        self.assertFalse(registered & withheld)
        self.assertEqual(self.evidence["scope"]["matchingAtlasInstanceAssignments"], 0)
        self.assertEqual(atlas.OUTPUT.read_text(), atlas.render(self.evidence))
        wrong_build = {**self.evidence, "build": "1.60.1.0"}
        with self.assertRaises(ValueError):
            atlas.render(wrong_build)

    def test_wailing_entrance_uses_model_geometry_and_blocked_void_stays_out(self):
        wailing, = self.evidence["instances"]["43"]
        x, y = atlas.project(wailing["fit"], -162.67, 132.74)
        self.assertAlmostEqual(x, .447322, places=5)
        self.assertAlmostEqual(y, .605217, places=5)
        self.assertTrue(atlas.in_domain(wailing["domain"], x, y))
        self.assertFalse(atlas.in_domain(wailing["domain"], .08, .15))
        self.assertFalse(wailing["arrivalEligible"], "a combined elevation chart cannot certify travel arrival")

    def test_scarlet_chart_fit_identifies_the_right_wing(self):
        wings = self.evidence["instances"]["189"]
        self.assertEqual(len(wings), 4)
        for wing in wings:
            n, west, z = wing["simulatorProbe"]["world"]
            accepted = [other["floor"] for other in wings if other["z"][0] <= z <= other["z"][1]
                        and atlas.in_domain(other["domain"], *atlas.project(other["fit"], n, west))]
            self.assertEqual(accepted, [wing["floor"]])

    def test_inconsistent_projection_is_rejected(self):
        record = deepcopy(self.evidence["instances"]["43"][0])
        record["fit"][0][2] += .02
        with self.assertRaisesRegex(ValueError, "witnesses disagree"):
            atlas.validate(record)
        record = deepcopy(self.evidence["instances"]["43"][0])
        record["domain"] = "".zfill(atlas.COLS * atlas.ROWS // 4)
        with self.assertRaisesRegex(ValueError, "occupancy grid"):
            atlas.validate(record)


if __name__ == "__main__":
    unittest.main()
