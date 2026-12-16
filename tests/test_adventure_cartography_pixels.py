from hashlib import sha256
import json
from pathlib import Path
import sys
import unittest


sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
import adventure_cartography_pixels as pixels


class AtlasPixelReviewTest(unittest.TestCase):
    @staticmethod
    def board_mask(width, height, x, y, side):
        mask = bytearray(width * height)
        half = side // 2
        for row in range(y - half, y + half):
            left = row * width + x - half
            mask[left:left + side] = b'\xff' * side
        return mask

    def test_fiducials_locate_the_canvas_at_two_client_scales(self):
        for scale in (0.5, 1.5):
            with self.subTest(scale=scale):
                width, height = 1200, 800
                x, y = 75, 100
                right, bottom = x + int(pixels.BOARD_W * scale), y + int(pixels.BOARD_H * scale)
                side = int(scale * 12)
                marks = [self.board_mask(width, height, a, b, side) for a, b in
                         ((x, y), (right, y), (x, bottom), (right, bottom))]
                board = pixels.board_bounds(marks, width)
                self.assertEqual(board, (x, y, right, bottom))
                l, t, r, b = pixels.cell_art_box(5, 1002, 668, board)
                self.assertAlmostEqual((r - l) / (b - t), 1.5, delta=0.04)
                self.assertAlmostEqual(b - t, scale * 90, delta=1)
                self.assertGreater(l, x + scale * pixels.CELL_W)
                self.assertGreater(t, y + scale * pixels.CELL_H)
                marks[3] = bytearray(width * height)
                with self.assertRaisesRegex(ValueError, 'one complete'):
                    pixels.board_bounds(marks, width)

    @staticmethod
    def map_pattern(floor):
        paper, stone, water = (211, 171, 112), (101, 84, 54), (32, 101, 91)
        return [stone if (3 < y < 7 or 19 < y < 22) and 1 < x < 24 else water if 4 < x < 10 < y < 19 else paper
                for y, x in ((i // 32, i % 32) if floor == 1 else (i % 32, i // 32) for i in range(32**2))]

    def test_art_has_matching_spatial_information(self):
        original = self.map_pattern(1)
        slightly_changed = [tuple(c + i % 7 - 2 for c in pixel) for i, pixel in enumerate(original)]
        self.assertTrue(pixels.visible_art(pixels.metrics(original, slightly_changed)))

    def test_black_blank_and_incorrect_floor_are_rejected(self):
        original = self.map_pattern(1)
        for captured in ([(0, 0, 0)] * len(original), [(211, 171, 112)] * len(original), self.map_pattern(2)):
            self.assertFalse(pixels.visible_art(pixels.metrics(original, captured)))

    def test_shipped_textures_match_the_lossless_reencoding_inventory(self):
        evidence = pixels.ROOT / 'assets/adventure-center/cartography/evidence/runtime-textures.json'
        rows = json.loads(evidence.read_text())
        files = {path.name: path for path in pixels.TEXTURES.glob('*.tga')}
        self.assertEqual(len(rows), 34)
        self.assertEqual(files.keys(), {row['file'] for row in rows})
        for row in rows:
            actual = sha256(files[row['file']].read_bytes()).hexdigest()
            self.assertEqual(actual, row['runtime_sha256'], row['file'])


if __name__ == '__main__':
    unittest.main()
