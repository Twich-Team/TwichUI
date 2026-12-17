import json
from hashlib import sha256
from pathlib import Path
import sys
import unittest

root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root / 'tools'))

import adventure_cartography_align as align


class CartographyCalibrationTest(unittest.TestCase):
    def test_source_assets_match_the_reviewed_landmarks(self):
        manifest = json.loads(align.DEFAULT_CONTROLS.read_text())
        self.assertEqual(manifest['frame'], [1002, 668])
        for floor, entry in manifest['maps'].items():
            with self.subTest(floor=floor):
                controls, independent = align.read_landmarks(entry, manifest['frame'])
                self.assertGreaterEqual(len(controls), 8)
                self.assertGreaterEqual(len(independent), 5)
                original = (align.SOURCE / entry['artwork']).read_bytes()
                self.assertEqual(sha256(original).hexdigest(), entry['sha256'])
                self.assertTrue(original.startswith(b'\x89PNG'))
                if 'mask' in entry:
                    shape = (align.SOURCE / entry['mask']).read_bytes()
                    self.assertEqual(sha256(shape).hexdigest(), entry['mask_sha256'])
                    self.assertEqual(
                        [int.from_bytes(shape[index:index + 4], "big") for index in (16, 20)],
                        manifest['frame']
                    )

    def test_validation_cannot_reuse_a_control_under_a_new_label(self):
        record = {
            'controls': [
                ['north gate', [4, 3], [4, 3]],
                ['south gate', [7, 80], [8, 80]],
                ['right gate', [77, 7], [77, 8]],
            ],
            'validation': [
                ['alternative name for north gate', [4, 3], [4, 3]],
                ['independent south gate', [5, 75], [5, 73]],
            ],
        }
        with self.assertRaisesRegex(ValueError, 'independent'):
            align.read_landmarks(record, [100, 100])

    def test_geometry_must_be_finite_and_within_the_reviewed_frame(self):
        for x in (-1, 1001, float('inf'), float('nan'), True):
            with self.subTest(x=x), self.assertRaisesRegex(ValueError, 'outside the frame'):
                align.read_rows([['east gate', [x, 10], [20, 30]]], 1, [1000, 600], 'Control')


if __name__ == '__main__':
    unittest.main()
