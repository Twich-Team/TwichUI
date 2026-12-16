"""Developer import contracts for authentic geometry and absent art."""

from pathlib import Path
from hashlib import md5
import sys
from tempfile import TemporaryDirectory
from types import SimpleNamespace
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
import adventure_mapped_routes as m


class MappedRoutesTests(unittest.TestCase):
    def test_published_tile_must_match_installed_build_manifest(self):
        payload = b"verified tile"
        storage = SimpleNamespace(read=lambda _: None, version=m.BUILD,
                                  content_key=lambda _: md5(payload, usedforsecurity=False).digest())
        with TemporaryDirectory() as folder:
            cache = Path(folder)
            self.assertIsNone(m.floor_tile(storage, 7, cache))
            (cache / "7").write_bytes(payload)
            self.assertEqual(m.floor_tile(storage, 7, cache), payload)
            (cache / "7").write_bytes(b"unrelated build tile")
            with self.assertRaisesRegex(ValueError, "differs from"):
                m.floor_tile(storage, 7, cache)

    def test_unreadable_native_material_does_not_generate_shortcuts(self):
        cuts = m.visible_spans([(0.1, 0.2), (0.4, 0.2), (0.9, 0.2)], lambda x, _: x < .5 or x > .7)
        self.assertEqual(len(cuts), 2)
        self.assertEqual(cuts[0][0], (.1, .2))
        self.assertEqual(cuts[-1][-1], (.9, .2))
        self.assertLess(cuts[0][-1][0], .5)
        self.assertGreater(cuts[1][0][0], .7)
        self.assertNotEqual(cuts[0][-1], cuts[1][0])

    def test_source_and_floor_checks(self):
        clip = [609, 1, 2, 3, 4, 0, 0, 0, 1, 1, 0, 1, 1, 0]
        self.assertEqual(m.provenance_floor([1] * 12, [clip], True, lambda file: file != 609), ('unavailable', []))
        self.assertEqual(m.provenance_floor([1] * 12, [clip], False, lambda file: file != 609), ('chart', [1] * 12))
        self.assertEqual(m.provenance_floor([], [clip], True, lambda _: True), ('overhead', [clip]))
        self.assertRaises(ValueError, m.points, [-.01, 0, 1, 1])
        self.assertRaises(ValueError, m.points, [0, 0, 1])
        self.assertRaises(ValueError, m.numbers, 'NaN,1')

    def test_map_gap_keeps_notes_but_no_route_point(self):
        source = ('id', 'Sample', [(23, [(.1, .2), (.3, .2)])], [('boss', 23, .3, .2, 'Boss name', [34])])
        _, _, drawn, markers = m.compile_variant(source, {23: ('unavailable', [])}, lambda *_: None)
        self.assertEqual(drawn, [(23, False, [], [], True)])
        self.assertEqual(markers[0][:1], (23,))

    def test_stratholme_detours_return_to_the_confirmed_main_streets(self):
        main = [(.1, .1), (.5, .5), (.7, .7)]
        body = ('{kind="side", floor=317, title="The Unforgiven", pts={.1,.1,.1,.2,.1,.3}},\n'
                '{kind="side", floor=317, title="Skul, Ezra Grimm", pts={.5,.5,.6,.5}}')
        self.assertEqual(m.stratholme_detours(body, main),
                         [(.1, .1), (.1, .2), (.1, .3), (.1, .2), (.1, .1),
                          (.5, .5), (.6, .5), (.5, .5), (.7, .7)])
        with self.assertRaisesRegex(ValueError, 'lost its street junction'):
            m.stratholme_detours(body.replace('.5,.5,.6,.5', '.2,.5,.6,.5'), main)

    def test_underbelly_atlas_never_admits_the_old_main_path(self):
        ritual = m.underbelly_ritual(m.UNDERBELLY_RITUAL)
        floor = 1029592
        art = {floor: ('atlas', [])}
        _, _, proven, _ = m.compile_variant(ritual, art, lambda *_: None)
        _, _, legacy, _ = m.compile_variant(('default', 'Legacy main', ritual[2], ritual[3]), art, lambda *_: None)
        self.assertTrue(proven[0][1])
        self.assertEqual(legacy, [(floor, False, [], [], True)])


if __name__ == '__main__':
    unittest.main()
