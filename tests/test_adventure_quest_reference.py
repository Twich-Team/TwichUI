"""Reproducible quest import joins records by exact ID and preserves uncertainty."""
from pathlib import Path
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import adventure_quest_reference as ref


class AdventureQuestReferenceTests(unittest.TestCase):
    def test_supplement_adds_scoped_quest_ids_without_replacing_existing_records(self):
        authored = {229: {"quests": [{"id": 10}, {"id": 11}]}}
        base = {"10": {"title": "Known starter", "nextQuestId": 11}}
        supplement = {"10": {"title": "Stale overlap"}, "11": {"title": "Missing follow-up",
                      "rewards": {"money": -500000, "items": [{"itemId": 99}]}},
                      "12": {"title": "Unrelated quest"}}
        with patch.dict(ref.EXTRA_QUESTS, {}, clear=True):
            records = ref.build(authored, base, {}, supplemental_rows=supplement)
        self.assertEqual(records[10]["name"], "Known starter")
        self.assertEqual(records[10]["next"], 11)
        self.assertEqual(records[11]["rewardMoney"], -500000)
        self.assertEqual(records[11]["fixed"], [[99, 1]])
        self.assertNotIn(12, records)

    def test_exact_links_and_rewards(self):
        authored = {389: {"quests": [{"id": 11, "requires": [10]}, {"id": 14, "requires": []}]}}
        quests = {
            "10": {"title": "Same name", "nextQuestId": 12},
            "11": {"title": "Main quest", "objectivesText": "Collect $1oa samples.", "objectives": [{"amount": 4}],
                   "rewards": {"choices": [{"itemId": 99, "count": 2}], "money": 1000, "xpDifficulty": 5}},
            "12": {"title": "Follow-up", "prerequisites": [13]},
            "13": {"title": "Same name"},
            "14": {"title": "No corroboration", "objectivesText": "Recover $2oa samples."},
        }
        npcs = {"1": {"name": "Quest Giver", "offers": {"10": {"title": "Same name"}},
                      "positions": [{"instance": 1, "uiMap": 1454, "mapX": .31, "mapY": .4},
                                    {"instance": 1, "uiMap": 1454, "mapX": .32, "mapY": .41}]},
                "2": {"name": "Unrelated", "offers": {"13": {"title": "Same name"}}}}
        with patch.dict(ref.EXTRA_QUESTS, {}, clear=True):
            records = ref.build(authored, quests, npcs)
        self.assertNotIn(13, records)
        self.assertEqual(records[10]["instance"], 389)
        self.assertEqual(records[10]["start"], "Quest Giver")
        self.assertEqual(records[10]["startPoint"], [1454, .315, .405])
        self.assertEqual(records[10]["next"], 12)
        self.assertIsNone(records[12]["requires"])
        self.assertEqual(records[11]["choices"], [[99, 2]])
        self.assertEqual(records[11]["rewardMoney"], 1000)
        self.assertEqual(records[11]["rewardXP"], 5)

        self.assertEqual(records[11]["goal"], "Collect 4 samples.")
        self.assertIsNone(records[14]["goal"])

    def test_wailing_exact_breadcrumb_and_materials(self):
        authored = {43: {"quests": [
            {"id": 1489, "requires": [880]}, {"id": 3370}, {"id": 6981},
        ]}}
        quests = {
            "870": {"title": "The Forgotten Pools"},
            "877": {"title": "The Stagnant Oasis", "startItemId": 5068},
            "880": {"title": "Altered Beings"},
            "886": {"title": "The Barrens Oases"},
            "1489": {"title": "Hamuul Runetotem"},
            "3370": {"title": "In Nightmares", "startItemId": 10649},
            "6981": {"title": "The Glowing Shard", "startItemId": 10441},
        }
        records = ref.build(authored, quests, {})
        self.assertEqual(records[880]["requires"], [877])
        self.assertEqual(records[877]["requires"], [870])
        self.assertEqual(records[886]["next"], 870)
        self.assertIsNone(records[870]["requires"])
        self.assertEqual(records[870]["start"], "Tonga Runetotem")
        self.assertIsNone(records[877]["startItem"])
        self.assertIsNone(records[3370]["startItem"])
        self.assertEqual(records[6981]["startItem"], 10441)
        self.assertEqual(records[6981]["turnIn"], "Falla Sagewind")

    def test_unstable_and_interior_coordinates_are_not_waypoints(self):
        first = {"instance": 0, "uiMap": 1454, "mapX": .31, "mapY": .4}
        for second in ({**first, "mapX": .6}, {**first, "uiMap": 1455}, {**first, "instance": 389}, {**first, "mapX": 0}):
            with self.subTest(second=second):
                self.assertIsNone(ref.point({"positions": [first, second]}))

    def test_portrait_requires_one_name_display_and_matching_observed_giver(self):
        authored = {389: {"quests": [{"id": 10}, {"id": 11}, {"id": 12}, {"id": 13}]}}
        quests = {str(ident): {"title": str(ident)} for ident in range(10, 14)}
        names = {"1": "Field Scout", "2": "Traveling Merchant", "3": "Quartermaster", "6": "Recruiter"}
        npcs = {key: {"name": name, "offers": {str(ident): {}}}
                for ident, (key, name) in enumerate(names.items(), 10)}
        creatures = {
            "1": {"name": "Field Scout", "displays": [{"displayId": 42}]},
            "2": {"name": "Traveling Merchant", "displays": [{"displayId": 43}, {"displayId": 44}]},
            "3": {"name": "Quartermaster", "displays": [{"displayId": 45}]},
            "4": {"name": "Quartermaster", "displays": [{"displayId": 46}]},
            "5": {"name": "Recruiter", "displays": [{"displayId": 47}]},
        }
        rows = ref.build(authored, quests, npcs, creatures)
        self.assertEqual(rows[10]["startPortrait"], [1, 42])
        for ident in (11, 12, 13):
            with self.subTest(ident=ident):
                self.assertIsNone(rows[ident]["startPortrait"])


if __name__ == "__main__":
    unittest.main()
