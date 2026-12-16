"""Regression checks for sourced Adventure Center data import."""
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import adventure_reference as ref


class AdventureReferenceTests(unittest.TestCase):
    def test_confirmed_bonus_boss_drops_require_current_hotfix_and_raid_identity(self):
        instance, encounter, npc, boss, item, name = ref.PUBLISHED_RAID_DROPS[0]
        data = {instance: {"encounters": [{"encounter": encounter}], "drops": []}}
        with patch.object(ref, "PUBLISHED_RAID_DROPS", (ref.PUBLISHED_RAID_DROPS[0],)):
            with self.assertRaisesRegex(ValueError, "raid item"):
                ref.add_published_raid_drops(data, ({instance: {encounter: boss}}, {}), {})
            hotfix = {str(item): {"status": "valid", "name": name}}
            with self.assertRaisesRegex(ValueError, "raid encounter"):
                ref.add_published_raid_drops(data, ({instance: {encounter: "Unrelated"}}, {}), hotfix)
            self.assertEqual(ref.add_published_raid_drops(data, ({instance: {encounter: boss}}, {}), hotfix), 1)
            self.assertEqual(data[instance]["encounters"][0]["npc"], npc)
            self.assertEqual(data[instance]["drops"][0][0:5], (item, name, boss, "boss", 4))

    def test_published_observations_require_current_identity_and_preserve_scope(self):
        data = {33: {"encounters": [{"npc": 68, "name": "True Boss", "encounter": 71}], "drops": []},
                43: {"encounters": [], "drops": []}}
        sparse = {17: ("Pattern: Known Recipe", 3)}
        hotfixes = {"19": {"status": "valid", "name": "Zone Garment"}}
        with patch.object(ref, "PUBLISHED_RECIPE_DROPS", ((33, 68, "True Boss", 17),)), \
                patch.object(ref, "PUBLISHED_ZONE_DROPS", ((43, 19, "Zone Garment"),)):
            with self.assertRaisesRegex(ValueError, "native encounter"):
                ref.add_published_drops(data, ({33: {71: "Different Boss"}}, sparse), hotfixes)
            self.assertEqual(ref.add_published_drops(data, ({33: {71: "True Boss"}}, sparse), hotfixes), 2)
        self.assertEqual(data[33]["drops"][0][:4], (17, "Pattern: Known Recipe", "True Boss", "boss"))
        self.assertEqual(data[43]["drops"][0][:4], (19, "Zone Garment", "", "trash"))
        self.assertEqual(data[43]["drops"][0][9], {"observer": "Wowhead Forever"})

    def test_published_tribute_requires_exact_chest_and_item(self):
        data = {429: {"drops": []}}
        with tempfile.TemporaryDirectory() as directory:
            folder = Path(directory)
            source = folder / "dire maul.lua"
            with patch.object(ref, "PUBLISHED_TRIBUTE_DROPS", ((8766, "Morning Glory Dew", "Forever Drop Rate"),)):
                source.write_text("instanceroot(230, { -- Dire Maul\n  o(179564, { -- Unrelated Chest\n", encoding="utf-8")
                with self.assertRaisesRegex(ValueError, "Dire Maul chest"):
                    ref.add_published_tribute_drops(data, folder, {}, {})
                source.write_text("instanceroot(230, { -- Dire Maul\n  o(179564, { -- Gordok Tribute Chest\n", encoding="utf-8")
                with self.assertRaisesRegex(ValueError, "tribute item identity"):
                    ref.add_published_tribute_drops(data, folder, {8766: ("Different Item", 1)}, {})
                for _ in range(2):
                    self.assertEqual(ref.add_published_tribute_drops(data, folder, {8766: ("Morning Glory Dew", 1)}, {}), 1)
        self.assertEqual(data[429]["drops"], [
            (8766, "Morning Glory Dew", "", "treasure", 1, "Gordok Tribute Chest", "communityobserved", 0, False,
             {"observer": "Forever Drop Rate"}),
        ])

    def test_att_input_fingerprint_detects_a_stale_file_at_the_same_path(self):
        with tempfile.TemporaryDirectory() as directory:
            folder = Path(directory)
            world = folder / "pool.lua"
            zone = folder / "zone.lua"
            dungeon = folder / "dungeon.lua"
            for path in (world, zone, dungeon):
                path.write_text(path.name, encoding="utf-8")
            with patch.dict(ref.DUNGEONS, {"dungeon": 389}, clear=True), patch.object(ref, "VENDOR_FILES", ("zone",)):
                expected = ref.att_snapshot_sha256(folder, folder, world)
                dungeon.write_text("older data", encoding="utf-8")
                self.assertNotEqual(ref.att_snapshot_sha256(folder, folder, world), expected)
                dungeon.write_text(dungeon.name, encoding="utf-8")
                self.assertEqual(ref.att_snapshot_sha256(folder, folder, world), expected)

    def test_drop_classification(self):
        with tempfile.TemporaryDirectory() as directory:
            folder = Path(directory)
            (folder / "test dungeon.lua").write_text(
                """instanceroot(389, {
    o(1, { -- Named Chest
        i(10), -- Named Ring (RECIPE!)
        i(11), -- Quest Item (QI!)
    }),
    o(2, { -- Second Chest
        i(10), -- Named Ring
    }),
    n(TREASURES, {
        i(12, { -- Plans
            provider = { "o", 2 }, -- Named Plans
        }),
        i(13, { -- Unrelated
            provider = { "n", 2 }, -- Merchant
        }),
    }),
    n(ATALAI_DEFENDERS, {
        i(14), -- Shield
    }),
    e(80, { -- Relic Guardian
        i(17), -- Titan Relic (H) (QS!)
    }),
    n(SPECIAL, {
        i(15), -- Crafted Reward
        i(30, { -- Assembled item
            description = "Combine these two parts in your bags.",
            cost = {
                { "i", 10, 1 }, -- First part
                { "i", 12, 2 }, -- Second part
            },
        }),
        i(31, { -- Unsupported assembly
            description = "Combine these two parts.",
            cost = {
                { "i", 10, 1 },
                { "i", 15, 1 }, -- No verified drop
            },
        }),
    }),
    n(VENDORS, {
        o(8, { -- Vendor object
            i(16), -- Sold only
        }),
    }),
    q(20, { -- Quest
        qs = 17, -- Titan Relic (H) (QS!)
        i(21), -- Quest Reward
        o(22, { -- Quest chest
            i(23), -- Quest objective item
        }),
    }),
    q(24, { -- Unreleased quest
        timeline = { TIMELINE.CREATED_1_60_1 },
    }),
    q(25, { -- Released quest
        timeline = { TIMELINE.CREATED_1_60_1, TIMELINE.ADDED_1_60_2 },
    }),
})""",
                encoding="utf-8",
            )
            with patch.dict(ref.DUNGEONS, {"test dungeon": 389}, clear=True):
                data = ref.catalog(folder)[389]
        self.assertEqual(data["drops"], [
            (10, "Named Ring", "", "treasure", "Named Chest", 0),
            (10, "Named Ring", "", "treasure", "Second Chest", 0),
            (12, "Plans", "", "treasure", "Named Plans", 0),
            (14, "Shield", "", "shared", "Atal'ai Defenders", 0),
            (17, "Titan Relic (H)", "Relic Guardian", "boss", "", 0),
            (30, "Assembled item", "", "assembly", "Assemble from drops", 0),
        ])
        self.assertEqual(data["lootDetails"], {17: {"startsQuest": 20}, 30: {"components": [[10, 1], [12, 2]]}})
        self.assertEqual([quest["id"] for quest in data["quests"]], [20, 25])
        self.assertEqual(data["quests"][0]["rewards"], [(21, "Quest Reward")])

    def test_rolls_require_exact_encounter_and_current_item(self):
        with tempfile.TemporaryDirectory() as directory:
            folder = Path(directory)
            common = {"clientBuild": ref.OBSERVATION_BUILD, "license": "CC BY 4.0", "product": "wowf", "schemaVersion": 1}
            loot = {"format": 3, "meta": dict(common, dataset="loot"), "rolls": {
                "encounter:1|threshold:2": {"kills": 2, "items": {
                    "11": {"drops": 1}, "12": {"drops": 0}, "13": {"drops": 1}, "14": {"drops": 1, "quest": True},
                    "15": {"drops": 1}, "16": {"drops": 1}, "18": {"drops": 1},
                }},
                "encounter:1|threshold:3": {"kills": 1, "items": {"11": {"drops": 1}}},
                "encounter:2|threshold:2": {"kills": 1, "items": {"17": {"drops": 1}}},
                "encounter:3|threshold:2": {"kills": 0, "items": {"17": {"drops": 1}}},
                "encounter:99|threshold:2": {"kills": 1, "items": {"17": {"drops": 1}}},
            }}
            hotfixes = {"meta": dict(common, dataset="item_hotfixes", locale="enUS"), "items": {
                "11": {"status": "valid", "name": "Recorded Item"},
                "12": {"status": "valid", "name": "Never Dropped"},
                "13": {"status": "invalid"},
                "17": {"status": "valid", "name": "Unassigned Item"},
            }}
            (folder / "item_hotfixes.enUS.json").write_text(json.dumps(hotfixes), encoding="utf-8")
            loot_path = folder / "loot.json"
            loot_path.write_text(json.dumps(loot), encoding="utf-8")
            data = {
                389: {"encounters": [
                    {"encounter": 1, "name": "Boss"},
                    {"encounter": 2, "name": "Ambiguous"},
                    {"encounter": 3, "name": "Not Won"},
                ], "drops": [(16, "Existing", "Boss", "boss", 3)]},
                34: {"encounters": [{"encounter": 2, "name": "Other Boss"}], "drops": []},
            }
            metadata = ({389: {1: "Boss", 2: "Ambiguous", 3: "Not Won"}, 34: {2: "Other Boss"}},
                        {13: ("Withheld", 3), 15: ("Sparse Item", 4)})
            self.assertEqual(ref.add_recorded_drops(data, metadata, folder), (2, 0))
            self.assertEqual(data[389]["drops"], [
                (11, "Recorded Item", "Boss", "boss", -1, "", "communityobserved", 0, 71346),
                (15, "Sparse Item", "Boss", "boss", 4, "", "communityobserved", 0, 71346),
                (16, "Existing", "Boss", "boss", 3),
            ])
            self.assertEqual(data[34]["drops"], [])
            loot["meta"]["clientBuild"] = "1.60.1.00000"
            loot_path.write_text(json.dumps(loot), encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "unexpected Efficient Games build"):
                ref.add_recorded_drops(data, metadata, folder)

    def test_polestar_recipes_require_observed_npc_map_consensus_and_recipe_identity(self):
        def boss(ident, npc, name, **details):
            return {"encounter": ident, "npc": npc, "name": name, **details}

        data = {
            33: {"encounters": [boss(1, 101, "O'Rell", wing=3300), boss(2, 102, "Wrong map"),
                                boss(4, 104, "Ambiguous"), boss(5, 105, "Wrong native name")],
                 "drops": [(10, "Known item", "O'Rell", "boss", 3)]},
            43: {"encounters": [boss(3, 104, "Other name")], "drops": []},
        }
        native = {33: {1: "O'Rell", 2: "Wrong map", 4: "Ambiguous", 5: "New name"}, 43: {3: "Other name"}}
        recordings = {"meta": {"through": 1795169594, "minVoters": 3}, "drops": {
            "101": {"windows": 8, "items": {
                "10": {"trusted": True, "voters": 4}, "11": {"trusted": True, "voters": 4},
                "12": {"trusted": True, "voters": 2}, "13": {"trusted": False, "voters": 5},
                "14": {"trusted": True, "voters": 5}, "15": {"trusted": True, "voters": 5},
                "16": {"trusted": True, "voters": 5},
            }},
            **{str(npc): {"windows": 8, "items": {"11": {"trusted": True, "voters": 5}}}
               for npc in (102, 104, 105)},
        }}
        sparse = {ident: ("Pattern: Clear result", 3) for ident in range(10, 17)}
        sparse[14] = ("Quest key", 3)
        sparse[15] = ("Pattern: Low quality", 1)
        hotfixes = {"16": {"status": "invalid"}}
        exports = [{
            "1": {"name": "O’Rell", "map": 33, "bosses": [101]},
            "2": {"name": "Wrong map", "map": 43, "bosses": [102]},
            "4": {"name": "Ambiguous", "map": 33, "bosses": [104]},
            "5": {"name": "Wrong native name", "map": 33, "bosses": [105]},
        }]
        self.assertEqual(ref.add_polestar_recipes(data, (native, sparse), hotfixes, recordings, exports), 1)
        self.assertEqual(data[33]["drops"][1], (
            11, "Pattern: Clear result", "O'Rell", "boss", 3, "", "historicalobserved", 3300, False,
            {"polestarThrough": "2026-11-20", "polestarVoters": 4},
        ))
        self.assertEqual(ref.add_polestar_recipes(data, (native, sparse), hotfixes, recordings, exports), 0)

    def test_polestar_snapshot_rejects_unpinned_data(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "recorded.json"
            path.write_text("{}", encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "differs from the pinned source"):
                ref.polestar_snapshot(path)

    def test_earlier_rolls_require_same_encounter_place_and_item_in_both_builds(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)

            def dataset(folder, build, name, key, rows, locale=None):
                meta = {"clientBuild": build, "dataset": name, "license": "CC BY 4.0",
                        "product": "wowf", "schemaVersion": 1}
                if locale:
                    meta["locale"] = locale
                file = ".".join(filter(None, (name, locale, "json")))
                (folder / file).write_text(json.dumps({"meta": meta, key: rows, "format": 3}), encoding="utf-8")

            def item(name):
                return {"status": "valid", "name": name}

            current = root / ref.OBSERVATION_BUILD
            current.mkdir()
            items = {"10": item("Current roll"), "11": item("Past Roll"), "12": item("New identity"),
                     "13": item("Map changed"), "14": item("Name changed"),
                     "15": {"status": "removed"}, "16": item("Missing past identity")}
            dataset(current, ref.OBSERVATION_BUILD, "item_hotfixes", "items", items, "enUS")
            dataset(current, ref.OBSERVATION_BUILD, "loot", "rolls", {
                "encounter:1|threshold:2": {"kills": 1, "items": {"10": {"drops": 1}}},
            })

            for version in (71309, 71139):
                build = f"1.60.1.{version}"
                prior = root / build
                prior.mkdir()
                dataset(prior, build, "item_hotfixes", "items", {
                    **{key: value for key, value in items.items() if key != "16"},
                    "12": item("Old identity"), "15": item("Removed"),
                }, "enUS")
                dataset(prior, build, "encounters", "encounters", {
                    "1": {"map": 389, "name": "O’Rell"},
                    "2": {"map": 34, "name": "Other"},
                    "3": {"map": 389, "name": "Old name"},
                })
                dataset(prior, build, "loot", "rolls", {
                    "encounter:1|threshold:2": {"kills": 1, "items": {key: {"drops": 1} for key in ("10", "11", "12", "15", "16")}},
                    "encounter:2|threshold:2": {"kills": 1, "items": {"13": {"drops": 1}}},
                    "encounter:3|threshold:2": {"kills": 1, "items": {"14": {"drops": 1}}},
                })

            metadata = ({389: {1: "O'Rell", 2: "Other", 3: "New name"}}, {})
            bosses = [{"encounter": key, "name": name} for key, name in metadata[0][389].items()]
            data = {389: {"encounters": bosses, "drops": []}}
            with patch.object(ref, "EG_LIVE_HISTORY", (71309, 71139)):
                self.assertEqual(ref.add_recorded_drops(data, metadata, current, root), (1, 1))
            self.assertEqual(data[389]["drops"], [
                (10, "Current roll", "O'Rell", "boss", -1, "", "communityobserved", 0, 71346),
                (11, "Past Roll", "O'Rell", "boss", -1, "", "historicalobserved", 0, 71309),
            ])

    def test_observed_rewards_match_authored_quest_and_current_item(self):
        authored = {"id": 10, "name": "A Dungeon Task (2/2) [Alliance]", "rewards": [(100, "Existing")]}
        conflict = {"id": 20, "name": "Original Quest", "rewards": []}
        data = {389: {"quests": [authored, conflict]}}
        observations = {
            "10": {"title": "A Dungeon Task", "rewards": {
                "items": [{"itemId": 100}, {"itemId": 101}, {"itemId": 102}, {"itemId": 104, "count": 0}],
                "choices": [{"itemId": 101}, {"itemId": 103}],
            }},
            "20": {"title": "Renamed Quest", "rewards": {"items": [{"itemId": 101}]}},
        }
        sparse = {100: ("Existing", 2), 102: ("Withheld", 3), 103: ("Uncommon reward", 2), 104: ("No reward", 2)}
        hotfix = {"101": {"status": "valid", "name": "New reward"}, "102": {"status": "invalid"}}
        self.assertEqual(ref.add_observed_quest_rewards(data, sparse, hotfix, observations), 2)
        self.assertEqual(authored["observedRewards"], [(101, "New reward"), (103, "Uncommon reward")])
        self.assertNotIn("observedRewards", conflict)

    def test_native_encounter_names_win_when_legacy_ids_move(self):
        data = {349: {"encounters": [
            {"name": "Noxxion", "encounter": 423, "npc": 13282},
            {"name": "Razorlash", "encounter": 424, "npc": 12258},
        ], "drops": []}}
        ref.use_client_facts(data, ({349: {422: "Noxxion", 423: "Razorlash"}}, {}))
        self.assertEqual([(row["encounter"], row["npc"], row["clientName"]) for row in data[349]["encounters"]],
                         [(422, 13282, "Noxxion"), (423, 12258, "Razorlash")])

    def test_shared_recipe_pool_requires_exact_instance_npc_and_current_item(self):
        with tempfile.TemporaryDirectory() as directory:
            world = Path(directory) / "world drops.lua"
            world.write_text("""local HEAD_RECIPE_BOSSES = {
    10, -- Same Boss <Rank>
    20, -- Ambiguous Boss
    30, -- Mismatched Boss
};
root(ROOTS.WorldDrops, {
    prof(BLACKSMITHING, {
        i(100, { -- Old name (RECIPE!)
            crs = HEAD_RECIPE_BOSSES,
        }),
        i(101, { -- Hidden
            crs = HEAD_RECIPE_BOSSES,
        }),
        i(102, { -- Unreleased
            crs = HEAD_RECIPE_BOSSES,
            timeline = { TIMELINE.CREATED_1_60_1 },
        }),
        i(103), -- World drop
    }),
})""", encoding="utf-8")
            data = {
                90: {"encounters": [{"npc": 10, "name": "Same Boss"}], "drops": []},
                43: {"encounters": [{"npc": 20, "name": "Ambiguous Boss"}], "drops": []},
                389: {"encounters": [{"npc": 20, "name": "Ambiguous Boss"}, {"npc": 30, "name": "Other Boss"}], "drops": []},
            }
            sparse = {i: (f"Recipe {i}", 3) for i in range(100, 104)}
            self.assertEqual(ref.add_world_recipe_pools(data, world, sparse, {"101": {"status": "invalid"}}), 1)
            self.assertEqual(data[90]["drops"], [(100, "Recipe 100", "", "recipepool", 3, "Shared recipe pool")])
            self.assertEqual(data[43]["drops"], [])
            self.assertEqual(data[389]["drops"], [])

    def test_quest_objective_drop_requires_exact_creature_cache_and_quest_data(self):
        data = {90: {
            "encounters": [
                {"name": "Guardian", "clientName": "Guardian", "npc": 1},
                {"name": "Commander", "clientName": "Commander", "npc": 2},
            ],
            "drops": [],
            "questDropCandidates": [
                (100, 10, 1, "Guardian"), (101, 11, 1, "Guardian"),
                (102, 12, 2, "Commander"), (103, 13, 2, "Commander"),
                (104, 14, 2, "Commander"), (105, 15, 999, "Commander"),
            ],
        }}
        quests = {str(q): {"title": f"Quest {q}", "objectives": [{"type": "item", "objectId": q + 90}]}
                  for q in range(10, 16)}
        quests["13"]["objectives"][0]["objectId"] = 104  # No exact quest requirement for item 103.
        sparse = {i: (f"Item {i}", 1) for i in range(100, 107)}
        latest = {"2": {"name": "Commander", "questItems": [102, 106]}}
        older = {"1": {"name": "Guardian", "questItems": [100, 101]},
                 "2": {"name": "Commander", "questItems": [104]}}
        oldest = {"1": {"name": "Guardian", "questItems": [100]},
                  "2": {"name": "Commander", "questItems": [104]}}
        observed = [(71346, latest), (71309, older), (71139, oldest)]
        self.assertEqual(ref.add_quest_objective_drops(data, sparse, {}, quests, observed), 3)
        self.assertNotIn("questDropCandidates", data[90])
        self.assertEqual(data[90]["drops"], [
            (100, "Item 100", "Guardian", "questobjective", 1, "", "foreverreference", 0, 71309,
             {"questObjectives": [(10, "Quest 10")]}),
            (102, "Item 102", "Commander", "questobjective", 1, "", "foreverreference", 0, 71346,
             {"questObjectives": [(12, "Quest 12")]}),
            (106, "Item 106", "Commander", "questobjective", 1, "", "foreverreference", 0, 71346,
             {"questObjectives": []}),
        ])


if __name__ == "__main__":
    unittest.main()
