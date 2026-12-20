"""Audit the exact selected owner-supplied runtime TGAs. Not a WoW loader test."""
import hashlib
import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MEDIA = ROOT / "!!!TwichUI/media/auraweave"
MANIFEST = ROOT / "assets/auraweave/manifest.json"
# Original kit validation hashes, independently pinned here. Re-exporting or
# replacing art requires a deliberate review of both provenance and the fixture.
ORIGINAL = {
    "fill/arcane_ink.tga": "3aa0b15f9861dfd11fa62ed77d7768d2f167775a6f9c2aba609274a1be5de41b",
    "fill/fire_ink.tga": "936378c33c319854fe928788d20c7703c27cf5773a0b29dbb88011477971df47",
    "fill/frost_ink.tga": "47a247665e928113f071689ad6a4fc7cdd6c1bb4b11503b35032036d59aa13b0",
    "fill/holy_ink.tga": "aac76ebae6aecb4caf39f960969e3621d29116a0dd13b9418810d6406379a4c2",
    "fill/living_ink.tga": "42f2c1a2975870c509b17a9c0638763773e9a2d0f69ff136feb3244885a08509",
    "fill/minimal.tga": "1dc5312d526bd339efdd77552a2c955bd72383a779450975c73044cc98f173d9",
    "fill/nature_ink.tga": "4662984cd05d606bfd77190ea5f5dc2b3ca86d1d15239211fb3004b53fc902c8",
    "fill/physical_ink.tga": "cf255c47a6d49743bd9ee26d6e8dbc65bf3eb929c260b068e9db14bbff9aec8b",
    "fill/shadow_ink.tga": "af91e43a70fa1d66101d8af8aad9496542831d563ffbae3915ce3302788b9825",
    "track/brushed_metal.tga": "5c506f9a5287728d467c404691d264040d9363a87e5f57c4f260008d9c78563a",
    "track/charcoal.tga": "360ab968ae21b3f92c0f1f3e138d70e210b911f8ad99dc62282e4c1322f391d3",
    "track/graphite.tga": "c1f8ea948780ff9f6a6f10341582941ea78777cad45761172b94d48c3b9fc51e",
    "track/warm_leather.tga": "a51b55cd9ec5c9ea1861f48e093a59351ef8b529cfc971d15ba5ae9ffaa90b77",
}


class AuraweaveArt(unittest.TestCase):
    def test_selected_assets_are_original_and_complete(self):
        files = {str(p.relative_to(MEDIA)): p for p in MEDIA.rglob("*") if p.is_file()}
        self.assertEqual(set(files), set(ORIGINAL), "ship selected runtime art only")
        manifest = json.loads(MANIFEST.read_text())
        entries = {e["source"].removeprefix("art/runtime/"): e for e in manifest["files"]}
        self.assertEqual(set(entries), set(ORIGINAL))
        self.assertEqual(manifest["sourceManifestSha256"], "5a5795583b2f5a7ea96740ed4040e80e8a3691ee0c5a9f7d65def7c738f29900")
        self.assertEqual(manifest["sourceValidationSha256"], "c5b7825c87756aae8a736129f7d0af7ffe70b7505460563885e00db43b2ad549")
        for rel, path in files.items():
            with self.subTest(rel=rel):
                data = path.read_bytes()
                entry = entries[rel]
                self.assertEqual(hashlib.sha256(data).hexdigest(), ORIGINAL[rel])
                self.assertEqual(entry["sha256"], ORIGINAL[rel])
                self.assertEqual(ROOT / entry["path"], path)
                self.assertEqual(entry["bytes"], len(data))

    def test_header_payload_alpha_orientation_and_neutral_fills(self):
        for rel in ORIGINAL:
            with self.subTest(rel=rel):
                data = (MEDIA / rel).read_bytes()
                self.assertEqual(tuple(data[:3]), (0, 0, 2), "no ID, colormap, or compression")
                self.assertEqual(tuple(data[3:12]), (0,) * 9, "no palette or image offsets")
                self.assertEqual(int.from_bytes(data[12:14], "little"), 512)
                self.assertEqual(int.from_bytes(data[14:16], "little"), 64)
                self.assertEqual(data[16], 32)
                self.assertEqual(data[17], 0x28, "top-left origin, eight alpha bits")
                self.assertEqual(len(data), 18 + 512 * 64 * 4)
                self.assertEqual(set(data[21::4]), {255}, "opaque original fill/track")
                if rel.startswith("fill/"):
                    self.assertEqual(data[18::4], data[19::4], "no double tint from precolored fills")
                    self.assertEqual(data[19::4], data[20::4])
                    self.assertGreater(max(data[18::4]) - min(data[18::4]), 30, "painted structure, no solid placeholder")

    def test_binder_paths_match_exact_case_and_selection(self):
        lua = (ROOT / "!!!TwichUI/auraweave/Appearance.lua").read_text()
        paths = {p.replace("\\", "/") for p in re.findall(r"\[\[((?:fill|track)\\[^\]]+\.tga)\]\]", lua)}
        self.assertEqual(paths, set(ORIGINAL))
        self.assertNotIn("fx\\", lua)
        self.assertNotIn("flipbook\\", lua)


if __name__ == "__main__":
    unittest.main()
