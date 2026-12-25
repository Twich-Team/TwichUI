"""Regression checks for observed encounter model attribution."""
import importlib.util
from pathlib import Path
import struct
import unittest

spec = importlib.util.spec_from_file_location(
    "adventure_portraits", Path(__file__).resolve().parents[1] / "tools" / "adventure_portraits.py",
)
portraits = importlib.util.module_from_spec(spec)
spec.loader.exec_module(portraits)


class TestAdventureArtwork(unittest.TestCase):
    def test_v2_landscapes_and_cards_keep_runtime_resolution(self):
        base = Path(__file__).resolve().parents[1] / "assets" / "originals" / "!!!TwichUI" / "media" / "adventure"
        sizes = {
            **dict.fromkeys(("raid-gear", "potential-upgrades"), (512, 256)),
            "progression": (1024, 256),
            **dict.fromkeys(("timbermaw", "brood", "zandalar", "watchers", "hyjal", "barkskin"), (1024, 512)),
        }
        for name, size in sizes.items():
            with self.subTest(name=name), (base / f"scene-{name}.tga").open("rb") as texture:
                header = texture.read(18)
                self.assertEqual(struct.unpack_from("<HH", header, 12), size)
                self.assertEqual(header[2], 2, "WoW-compatible uncompressed truecolor")
                self.assertEqual(header[16], 24)
        for name in ("razorfen-kraul", "razorfen-downs", "dire-maul", "sunken-temple", "maraudon", "stratholme",
                     "blackrock-spire", "city-of-dalaran", "blackmaw-hold", "barrow-deeps"):
            with self.subTest(name=name), (base / f"banner-{name}.tga").open("rb") as texture:
                self.assertEqual(struct.unpack_from("<HH", texture.read(18), 12), (1024, 512))


def creature(name, *displays):
    return {"name": name, "displays": [
        {"displayId": ident, "probability": chance} for ident, chance in displays
    ]}


class TestEncounterPortraits(unittest.TestCase):
    def test_raid_display_checks_tracking_identity_and_exact_client_model(self):
        valid = (2981, 2981, "Time-Lost Battalion", 0, 3339)
        bosses = [valid, (2981, 0, valid[2], 0, 3339), (2981, 2981, valid[2], 263564, 3339)]
        result = {}
        self.assertEqual(portraits.add_reviewed_portraits(result, bosses, {136165: 7581813}), 0)
        self.assertEqual(portraits.add_reviewed_portraits(result, bosses, {136165: 974343}, {"250081": [136167]}), 0)
        self.assertEqual(portraits.add_reviewed_portraits(result, bosses, {136165: 974343}, {"250081": [136165]}), 1)
        self.assertEqual(result, {2981: {"timelostbattalion": (136165, 250081, portraits.REVIEWED_BUILD, "Vaelorian")}})

    def test_barrow_model_requires_a_scoped_current_native_encounter(self):
        valid = (3052, 3052, "Torment of the Sayaad", 0, 3485)
        wrong_encounter = (3052, 3052, valid[2], 0, 3488)
        exact_model = {2834: 126081}
        result = {}
        self.assertEqual(portraits.add_reviewed_portraits(result, [valid], {2834: 974343}, {}), 0)
        self.assertEqual(portraits.add_reviewed_portraits(result, [wrong_encounter], exact_model, {}), 0)
        self.assertEqual(portraits.add_reviewed_portraits(result, [valid], exact_model, {}), 1)
        self.assertEqual(result[3052]["tormentofthesayaad"], (2834, 259906, portraits.REVIEWED_BUILD, "Darlissa"))

    def test_deathless_guardians_portrait_represents_the_defeat_target(self):
        bosses = [(2970, 2970, "Deathless Guardians", 0, 3478), (2970, 2970, "Deathless Guardians", 0, 3479)]
        sources = [("1.60.1.70959", {"260202": creature("Deathless Marrow", (142245, 1))}, {})]
        self.assertEqual(portraits.portraits(bosses, sources, {142245}),
                         {2970: {"deathlessguardians": (142245, 260202, "1.60.1.70959", "Deathless Marrow")}})

    def test_rejects_wrong_map_and_ambiguous_creature_or_display(self):
        bosses = [(1, 255, "True Boss", 0, 30)]
        creatures = {"500": creature("True Boss", (1, .6), (2, .4))}
        for map_id, npcs in ((256, [500]), (255, [500, 501]), (255, [500])):
            context = {"30": {"map": map_id, "bosses": npcs}}
            self.assertEqual(portraits.portraits(bosses, [("build", creatures, context)]), {})

    def test_accepts_only_matching_name_and_positive_display(self):
        bosses = [(1, 255, "The True Boss", 500, 30), (2, 257, "False Boss", 500, 32)]
        creatures = {"500": creature("True Boss", (671, 1), (672, 0))}
        self.assertEqual(
            portraits.portraits(bosses, [("build", creatures, {})]),
            {1: {"trueboss": (671, 500, "build")}},
        )

    def test_newer_ambiguous_observation_overrides_old_unique_model(self):
        boss = (1, 255, "True Boss", 500, 30)
        newer = {"500": creature("True Boss", (1, .6), (2, .4))}
        older = {"500": creature("True Boss", (2, 1))}
        self.assertEqual(portraits.portraits([boss], [("new", newer, {}), ("old", older, {})]), {})

    def test_identified_rare_and_verified_model_variations(self):
        boss = (229, 229, "Example <Group Champion> (Rare)", 500, 0)
        known = {"500": creature("Example", (16, 25), (14, 25))}
        changed = {"500": creature("Example", (16, 25), (13, 25))}
        self.assertEqual(portraits.portraits([boss], [("new", known, {})], {13, 14, 16}), {})
        self.assertEqual(portraits.portraits([boss], [("new", known, {}), ("old", changed, {})], {13, 14, 16}), {})
        self.assertEqual(portraits.portraits([boss], [("new", known, {}), ("old", known, {})], {14, 16}),
                         {229: {"examplegroupchampionrare": (14, 500, "new")}})

    def test_hall_rename_is_scoped_to_encounter_and_npc(self):
        bosses = [
            (3065, 3065, "Infurnus", 261316, 3495),
            (3064, 3064, "Infurnus", 261316, 3495),
            (3065, 3065, "Infurnus", 261316, 3496),
        ]
        creatures = {"261316": creature("Magmatus", (1070, 1))}
        self.assertEqual(
            portraits.portraits(bosses, [("71309", creatures, {})]),
            {3065: {"infurnus": (1070, 261316, "71309")}},
        )

    def test_verified_journal_names_without_a_creature_id_are_scoped(self):
        bosses = [
            (48, 48, "Geilhast", 0, 2914),
            (109, 109, "Hazzas", 0, 3585),
            (48, 48, "Geilhast", 0, 2913),
            (289, 289, "Geilhast", 0, 2914),
        ]
        data = {
            "6243": creature("Gelihast", (1773, 1)),
            "5722": creature("Hazzas", (9584, 1)),
        }
        self.assertEqual(portraits.portraits(bosses, [("71346", data, {})]), {
            48: {"geilhast": (1773, 6243, "71346")}, 109: {"hazzas": (9584, 5722, "71346")},
        })
        data["5722"] = creature("Another creature", (9584, 1))
        result = portraits.portraits(bosses, [("71346", data, {})], {9584})
        self.assertEqual(result, {})

    def test_zero_weight_display_needs_two_builds_and_current_client_identity(self):
        boss = (90, 90, "Grubbis", 7361, 2925)
        grubbis = {"7361": creature("Grubbis", (144378, 0))}
        older = {"7361": creature("Grubbis", (42, 0))}
        latest = ("current", grubbis, {})
        previous = ("previous", grubbis, {})
        self.assertEqual(portraits.portraits([boss], [latest], {144378}), {})
        self.assertEqual(portraits.portraits([boss], [latest, previous]), {})
        self.assertEqual(portraits.portraits([boss], [latest, ("other", older, {})], {42, 144378}), {})
        self.assertEqual(
            portraits.portraits([boss], [latest, previous], {144378}),
            {90: {"grubbis": (144378, 7361, "current")}},
        )

    def test_named_onyxia_model_confirms_a_single_observed_build(self):
        boss = (249, 249, "Onyxia", 10184, 1084)
        creatures = {"10184": creature("Onyxia", (8570, 0))}
        sources = [("71139", creatures, {})]
        self.assertEqual(portraits.portraits([boss], sources, {8570}, {8570: "creature/dragon/dragon.m2"}), {})
        self.assertEqual(portraits.portraits([boss], sources, {8570}, {8570: "creature/dragon/dragononyxia.m2"}),
                         {249: {"onyxia": (8570, 10184, "71139")}})

    def test_group_portrait_requires_the_scoped_member_and_retains_the_name(self):
        valid = (70, 70, "The Lost Dwarves", 0, 548)
        other_encounter = (70, 70, "The Lost Dwarves", 0, 549)
        different_creature = (70, 70, "The Lost Dwarves", 6907, 548)
        candidates = [valid, other_encounter, different_creature]
        data = {"6906": creature("Baelog", (5710, 1))}
        self.assertEqual(
            portraits.portraits(candidates, [("71309", data, {})], {5710}),
            {70: {"lostdwarves": (5710, 6906, "71309", "Baelog")}},
        )
        self.assertEqual(portraits.portraits([other_encounter, different_creature], [("71309", data, {})], {5710}), {})
        data["6906"] = creature("Different creature", (5710, 1))
        self.assertEqual(portraits.portraits([valid], [("71309", data, {})], {5710}), {})

    def test_pusillin_corroboration_still_requires_a_forever_observation_and_display(self):
        boss = (429, 429, "Pusillin", 14354, 2792)
        wrong_encounter = (429, 429, "Pusillin", 14354, 2793)
        sources = [("71139", {"14354": creature("Pusillin", (7552, 0))}, {})]
        self.assertEqual(portraits.portraits([boss], [], {7552}), {})
        self.assertEqual(portraits.portraits([boss], sources, {7553}), {})
        self.assertEqual(portraits.portraits([wrong_encounter], sources, {7552}), {})
        self.assertEqual(
            portraits.portraits([boss], sources, {7552}),
            {429: {"pusillin": (7552, 14354, "71139")}},
        )

    def test_blackrock_group_portraits_use_combatants_and_keep_the_journal_identity(self):
        ring = (230, 230, "Ring of Law", 10096, 230)
        vault = (230, 230, "The Vault", 0, 2791)
        creatures = {"9027": creature("Gorosh the Dervish", (8760, 1)),
                     "9476": creature("Watchman Doomgrip", (8655, 1))}
        sources = [("71346", creatures, {})]
        self.assertEqual(portraits.portraits([ring, vault], sources, {8760, 8655}), {
            230: {"ringoflaw": (8760, 9027, "71346", "Gorosh the Dervish", 10096),
                  "vault": (8655, 9476, "71346", "Watchman Doomgrip")},
        })
        wrong_anchor = (230, 230, "Ring of Law", 9027, 230)
        wrong_encounter = (230, 230, "Ring of Law", 10096, 231)
        self.assertEqual(portraits.portraits([wrong_anchor, wrong_encounter], sources, {8760}), {})

    def test_sunken_temple_and_shapers_terrace_group_portraits(self):
        bosses = [
            (109, 109, "Wardens of the Dream", 0, 459),
            (109, 109, "Atal'ai Defenders", 0, 2954),
            (109, 109, "Festering Rotslime", 0, 2953),
            (90, 90, "Mechanical Menagerie", 0, 2935),
            (3001, 3001, "Ravasaur Hunters", 0, 3499),
        ]
        creatures = {
            "5720": creature("Weaver", (6375, 1)),
            "5713": creature("Gasher", (6698, 1)),
            "261811": creature("Tor'Rel", (143039, 1)),
            "6507": creature("Ravasaur Hunter", (5292, 1)),
        }
        result = portraits.portraits(bosses, [("71309", creatures, {})], {6375, 6698, 143039, 5292})
        self.assertEqual(result, {
            109: {"wardensofthedream": (6375, 5720, "71309", "Weaver"),
                  "atal'aidefenders": (6698, 5713, "71309", "Gasher")},
            3001: {"ravasaurhunters": (143039, 261811, "71309", "Tor'Rel")},
        })


if __name__ == "__main__":
    unittest.main()
