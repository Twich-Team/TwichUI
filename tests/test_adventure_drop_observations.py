import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import adventure_drop_observations as imports


class AdventureDropObservationTests(unittest.TestCase):
    def setUp(self):
        self.bosses = [(36, 36, "Mr. Smite", 646, 2991)]
        self.items = {253904: ("Pattern: Filigreed Silky Gown", 3)}
        self.scope = {36: {253904}}
        self.mob = {"name": "Mr. Smite", "from": {"live-player": 1}, "buckets": {
            "3": {"opened": 1, "items": {"253904": {"drops": 1}}},
        }}

    def collect(self):
        return imports.observations(self.bosses, {"646": self.mob}, self.items, self.scope)

    def test_observes_exact_positive_corpse_loot(self):
        self.assertEqual(self.collect(), [(36, 646, "Mr. Smite", 253904, "Pattern: Filigreed Silky Gown", 3)])

    def test_excludes_beta_and_unopened_corpses(self):
        self.mob["from"]["blackthornes-mit"] = 1
        self.assertEqual(self.collect(), [])
        self.mob["from"].pop("blackthornes-mit")
        self.mob["buckets"]["3"]["opened"] = 0
        self.assertEqual(self.collect(), [])

    def test_requires_unambiguous_instance_and_current_item_identity(self):
        self.bosses.append((43, 43, "Mr. Smite", 646, 2992))
        self.assertEqual(self.collect(), [])
        self.bosses.pop()
        self.mob["name"] = "Different NPC"
        self.assertEqual(self.collect(), [])
        self.mob["name"] = "Mr. Smite"
        self.items[253904] = ("Different item", 3)
        self.assertEqual(self.collect(), [])


if __name__ == "__main__":
    unittest.main()
