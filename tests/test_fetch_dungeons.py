#!/usr/bin/env python3
"""tools/fetch_dungeons.py: what is kept, how it is written, and that a bad fetch leaves the shipped copy alone."""
import contextlib
import io
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "tools"))
import fetch_dungeons as F  # noqa: E402


class FetchDungeons(unittest.TestCase):
    def test_keep_write_and_fallback(self):
        kept = F.drop({"itemId": 5, "name": "Blade", "quality": "Rare", "seenInForever": True,
                       "dropChancePercent": 38.18, "dropChanceKills": 55}, False)
        assert kept == (5, "Blade", 3, 38.18, 55)
        assert F.drop({"itemId": 6, "name": "Cloth", "quality": "Common", "seenInForever": True}, False)[2] == 0   # by id only
        assert F.drop({"itemId": 7, "name": "Green", "quality": "Uncommon", "seenInForever": True}, True)[2] == 0  # trash greens
        assert F.drop({"itemId": 8, "name": "Old", "quality": "Epic", "seenInForever": False,
                       "classicDropChancePercent": 5}, False) == (8, "Old", 4, 5, 0)
        assert F.drop({"itemId": -1, "name": "x"}, False) is None

        inst = F.instance({"id": 36, "name": 'Dead"mines', "kind": "dungeon",
                           "entrances": [{"uiMapId": 1436, "x": 38.16, "y": 77.48}, {"uiMapId": 1, "x": 200, "y": 1}],
                           "bosses": [{"name": "Rhahk'Zor", "encounterId": 2741, "loot": [
                               {"itemId": 5, "name": "Blade", "quality": "Rare", "seenInForever": True,
                                "dropChancePercent": 38.18, "dropChanceKills": 55},
                               {"itemId": 6, "name": "Cloth", "quality": "Common", "seenInForever": True}]}]})
        out = F.render({"build": "1", "instances": [inst]})
        assert '[5]={"Blade",3},' in out and "[6]" not in out
        assert '{ "Rhahk\'Zor", 2741, {{5,38.18,55}}, {6} },' in out
        assert '{ 36, 1436, 38.16, 77.48, "Dead\\"mines", "dungeon" },' in out

        with tempfile.TemporaryDirectory() as folder:
            path = os.path.join(folder, "Loot.lua")
            with open(path, "w") as f:
                f.write("shipped")
            with contextlib.redirect_stdout(io.StringIO()):
                assert F.main(["--out", path], lambda: {"build": "1", "instances": [inst]}) == 0   # far too little
                assert F.main(["--out", path, "--strict"], lambda: 1 / 0) == 1
            with open(path) as f:
                assert f.read() == "shipped"


if __name__ == "__main__":
    unittest.main()
