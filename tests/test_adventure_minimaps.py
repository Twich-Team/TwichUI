"""Build-inspected WDT map assets retain their real order and checked bounds."""
from pathlib import Path
import struct
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import adventure_minimaps as ref


class AdventureMinimapTests(unittest.TestCase):
    def test_wdt_grid_and_crop(self):
        matrix = bytearray(ref.ENTRY.size * 64 * 64)
        for x, y, tile in [(31, 29, 20), (31, 30, 21), (32, 30, 22), (32, 31, 23)]:
            struct.pack_into("<I", matrix, ref.ENTRY.size * (y * 64 + x) + 28, tile)
        wdt = b"DIAM" + struct.pack("<I", len(matrix)) + matrix
        tiles = ref.world_tiles(wdt)
        self.assertEqual(tiles, {(31, 29): 20, (31, 30): 21, (32, 30): 22, (32, 31): 23})
        self.assertEqual(ref.grid(tiles, (31, 30, 32, 31), lambda _: True), (2, 2, [21, 22, 0, 23]))
        self.assertIsNone(ref.grid(tiles, (32, 30, 33, 31), lambda _: True))
        self.assertIsNone(ref.grid(tiles, None, lambda tile: tile != 23))
        self.assertEqual(ref.world_tiles(b"DIAM\x00\x00\x00\x00"), {})

    def test_output_is_metadata_only(self):
        result = ref.render({5: ("Hall", 2, 2, [21, 22, 0, 23])})
        for build in ref.BUILDS:
            self.assertIn(f'["{build}"] = true', result)
        self.assertIn("21, 22,\n        0, 23,", result)
        self.assertIn("}, 512, 512, 256, 256 },", result)

    def test_hall_crop_is_within_its_reviewed_tiles(self):
        result = ref.render({3065: ("Hall", 2, 3, [21, 22, 23, 24, 25, 26])})
        self.assertIn("512, 768, 256, 256, { 108, 188, 414, 594 }", result)
        with self.assertRaises(ValueError):
            ref.render({3065: ("Hall", 1, 1, [21])})

    def test_model_excerpt_is_scoped_and_positions_reviewed_client_pieces(self):
        def chunk(name, data):
            return name[::-1] + struct.pack("<I", len(data)) + data

        header = bytearray(64)
        struct.pack_into("<I", header, 4, 2)
        struct.pack_into("<I", header, 32, 20740)
        geometry = ref.WMO_GROUP.pack(0, -6, 10, 0, 4, 20, 1, 0)
        geometry += ref.WMO_GROUP.pack(0, 4, 5, 0, 14, 15, 1, 0)
        root = chunk(b"MOHD", header) + chunk(b"MOGI", geometry)
        image = b"BLP2" + b"\0" * 8 + struct.pack("<II", 32, 32)
        files = {33: root, 101: image, 102: image}
        groups = ((0, 101, (32, 32), (2, 3, 22, 23)), (1, 102, (32, 32), (0, 1, 20, 21)))
        width, height, pieces = ref.model_excerpt(files.get, 33, 20740, groups)
        self.assertEqual((width, height), (64, 54))
        self.assertEqual([piece[:5] for piece in pieces], [(101, 12, 12, 20, 20), (102, 32, 22, 20, 20)])
        output = ref.render({}, {2970: ("Ataal'Byzal", width, height, pieces)})
        self.assertIn("101, 102 }, 64, 54, pieces = {", output)
        self.assertIn("12, 12, 20, 20, 0.062500, 0.687500", output)
        self.assertIsNone(ref.model_excerpt(files.get, 33, 21177, groups))
        self.assertIsNone(ref.model_excerpt(files.get, 33, 20740, [(1, 102, (32, 32), (0, 1, 32, 31))]))
        del files[102]
        self.assertIsNone(ref.model_excerpt(files.get, 33, 20740, groups))

    def test_global_model_tiles_rotate_and_keep_native_grid_alignment(self):
        def chunk(name, data):
            return name[::-1] + struct.pack("<I", len(data)) + data

        wdt = chunk(b"MODF", struct.pack("<II3f3f6fHHHH", 33, 1, *([0] * 12), 8, 0, 0, 1024))
        header = bytearray(64)
        struct.pack_into("<I", header, 4, 1)
        struct.pack_into("<I", header, 32, 21066)
        root = chunk(b"MOHD", header) + chunk(b"MOGI", ref.WMO_GROUP.pack(0, -6, 10, 0, 134, 35, 1, 0))
        image = b"BLP2" + b"\0" * 8 + struct.pack("<II", 256, 64)
        edge = b"BLP2" + b"\0" * 8 + struct.pack("<II", 32, 64)
        files = {33: root, 101: image, 102: edge}
        groups = (((101, 102),),)

        width, height, pieces = ref.model_minimap(files.get, wdt, 33, 21066, groups)
        self.assertEqual((width, height), (74, 304))
        self.assertEqual(pieces, [
            (101, 12, 12, 50, 256, 0., 1., .21875, 1., 1),
            (102, 12, 268, 50, 24, 0., .75, .21875, 1., 1),
        ])
        self.assertIsNone(ref.model_minimap(files.get, wdt, 32, 21066, groups))
        del files[102]
        self.assertIsNone(ref.model_minimap(files.get, wdt, 33, 21066, groups))


if __name__ == "__main__":
    unittest.main()
