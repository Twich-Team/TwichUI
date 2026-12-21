"""The shipped bookmark textures: real TGAs, both states on one canvas with identical padding, and packaged."""
from pathlib import Path
import struct
import unittest

ROOT = Path(__file__).resolve().parents[1]
MEDIA = ROOT / "!!!TwichUI/media/auction"
DESIGN_MEDIA = ROOT / "!!!TwichUI/media/design-v1/Controls"


def load(name, side, directory=MEDIA, descriptor=8):
    data = (directory / name).read_bytes()
    header = struct.unpack("<BBBHHBHHHHBB", data[:18])
    assert header[2] == 2 and header[8:] == (side, side, 32, descriptor), name
    assert len(data) == 18 + side * side * 4
    return data


def bounds(data, side):
    alpha = data[21::4]
    rows = [alpha[y * side:(y + 1) * side] for y in range(side)]
    ys = [y for y, r in enumerate(rows) if max(r) > 8]
    xs = [x for x in range(side) if any(r[x] > 8 for r in rows)]
    return min(xs), max(xs), min(ys), max(ys)


class BookmarkArtTests(unittest.TestCase):
    def test_states_share_canvas_and_padding(self):
        for suffix, side in (("", 64), ("-small", 32)):
            unsaved = load("list-bookmark-unsaved%s.tga" % suffix, side)
            saved = load("list-bookmark-saved%s.tga" % suffix, side)
            self.assertNotEqual(unsaved, saved)
            self.assertEqual(bounds(unsaved, side), bounds(saved, side))
            self.assertGreater(min(bounds(saved, side)[0], bounds(saved, side)[2]), 0, "transparent margin")

    def test_lua_names_match_shipped_files(self):
        adapter = (ROOT / "TwichUI_Workshop/auction/ListsMenu.lua").read_text()
        marker = (ROOT / "!!!TwichUI/design/ListMarker.lua").read_text()
        tokens = (ROOT / "!!!TwichUI/design/Tokens.lua").read_text()
        self.assertIn("C.ListMarker(", adapter)
        self.assertIn('"Controls/list_marker_" .. (listed and "filled" or "outline")', marker)
        for side in (16, 32, 64):
            arts = []
            for state in ("filled", "outline"):
                key = "Controls/list_marker_%s_%s" % (state, side)
                self.assertIn('["%s"] = "%s.tga"' % (key, key), tokens)
                arts.append(load("list_marker_%s_%s.tga" % (state, side), side, DESIGN_MEDIA, 40))
            self.assertNotEqual(*arts)
            self.assertEqual(bounds(arts[0], side), bounds(arts[1], side))
            self.assertGreater(min(bounds(arts[0], side)[0], bounds(arts[0], side)[2]), 0)

    def test_inside_the_package_folder(self):
        # .pkgmeta packages the whole core folder; nothing ignores media/auction.
        meta = (ROOT / ".pkgmeta").read_text()
        self.assertNotIn("media/auction", meta)
        self.assertNotIn("media/design-v1", meta)


if __name__ == "__main__":
    unittest.main()
