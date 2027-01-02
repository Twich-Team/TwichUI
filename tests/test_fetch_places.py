"""tools/fetch_places.py keeps the shipped copy when ForeverDB fails or answers oddly, and writes a good answer."""
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "tools"))
import fetch_places as fp  # noqa: E402


def answer(vendors, trainers):
    row = {"name": 'A "B"', "title": "", "side": "A", "map": 1429, "x": 1.5, "y": 2.0}
    return {"build": "1.60.1", "vendors": [dict(row, id=i + 1, items=[(5, 100), (6, 0)], seen=True) for i in range(vendors)],
            "trainers": [dict(row, id=i + 1, profession="Tailoring", seen=True) for i in range(trainers)]}


class FetchPlaces(unittest.TestCase):
    def run_with(self, old, fetcher, *extra):
        with tempfile.TemporaryDirectory() as folder:
            path = os.path.join(folder, "Data.lua")
            with open(path, "w") as f:
                f.write(old)
            code = fp.main(["--out", path, *extra], fetcher=fetcher)
            with open(path) as f:
                return code, f.read()

    def test_good_answer_is_written(self):
        code, text = self.run_with("old", lambda: answer(900, 250))
        self.assertEqual(code, 0)
        self.assertEqual(fp.shipped_counts(text), (900, 250))
        self.assertIn('"A \\"B\\""', text)
        self.assertIn("{5,100,6,0}", text)

    def test_failure_keeps_the_copy(self):
        def down():
            raise OSError("down")
        self.assertEqual(self.run_with("old", down), (0, "old"))
        self.assertEqual(self.run_with("old", down, "--strict"), (1, "old"))

    def test_short_answers_keep_the_copy(self):
        self.assertEqual(self.run_with("old", lambda: answer(10, 250)), (0, "old"))
        full = fp.render(answer(2000, 250))
        self.assertEqual(self.run_with(full, lambda: answer(1000, 250)), (0, full))

    def test_code_titles_are_blanked(self):
        for code in ("B!4", 'B"4', "B 4", "B :", "B(&", "B^>", "?33C@"):
            self.assertEqual(fp.title(code), "", code)
        for real in ("Innkeeper", "Smokywood Pastures", "Hallow's End Treats", "Food & Drink", "Bow & Gun Merchant"):
            self.assertEqual(fp.title(real), real)

    def test_event_vendors_are_left_out(self):
        self.assertTrue(fp.seasonal({"reputationFaction": {"id": 909}}))
        self.assertTrue(fp.seasonal({"title": "Hallow's End Treats"}))
        self.assertTrue(fp.seasonal({"title": "B!4", "sells": [{"itemId": 17402}]}))
        # a broken title alone, or one holiday item on an ordinary innkeeper, is not an event NPC
        self.assertFalse(fp.seasonal({"title": "B(&", "reputationFaction": {"id": 530}}))
        self.assertFalse(fp.seasonal({"title": "Innkeeper", "sells": [{"itemId": 21829}]}))

    def test_side(self):
        self.assertEqual(fp.side({"reaction": {"alliance": "friendly", "horde": "hostile"}}), "A")
        self.assertEqual(fp.side({"faction": "Both"}), "N")
        self.assertIsNone(fp.side({}))


if __name__ == "__main__":
    unittest.main()
