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


# Independently pinned from the read-only owner kit validation; exact original
# bytes remain protected when adding transparent artwork.
ORIGINAL.update({'flipbook/edge_shimmer_breath_8f.tga': 'e5547f7d4cc90e5409d86144007624f9ae6df4d55cef30d88d69353731b0937f',
 'flipbook/sparse_motes_breath_8f.tga': '46c20201908f12d04b05369907e6a9e52debfd0305f3041a44b7b023df183dbf',
 'fx/arcane_threads.tga': '7876098dc31e115b20c824fd85eb22fb7045a57d03228de8ae356dede671de63',
 'fx/base_gradient.tga': 'f758803ac11fc527d4aef0c62258e055cb52bb111bd7dc28c149f4fd561d5399',
 'fx/edge_line.tga': '8672b865b1b512304b801400e66049271c3e86e2c960ce28a635bfb18a366406',
 'fx/edge_shimmer.tga': 'df1ddf73640ba4465c48722e9865f02dc493f2d41820169f420b80778b80250c',
 'fx/fire_embers.tga': 'e3af3096a3d6dff9567e964f8307079430b1f9358970b0ff352f48fcb9501776',
 'fx/frost_crystals.tga': '809185dc3f41d16903dc2f346ac12703356ff67b968c4deed4ccd93c5b5c226b',
 'fx/holy_rays.tga': 'f05c61b99884c90e1ee88193b444fe02f36d4a0f28ee3013b4437965d93ed9fe',
 'fx/nature_veins.tga': 'ac18dd37fecb8ce2c1caf3dea4f159f0f5e415df5cd9a2f194cac15abe7fc275',
 'fx/physical_sheen.tga': '78d88451b6acca6853db566cc5ac52276ccfecabf847e8cd39c7d0a07e3e7bd3',
 'fx/shadow_threads.tga': 'b22c04e362a4fbe4e39db6d7cff395ce65bead7921ceb04c7ae4fbf4fe240b3b',
 'fx/soft_gradient.tga': '1347332e08eb7f2a63d6125346f65bec7e083934567fe903bb724c9f6635cce5',
 'fx/sparse_motes.tga': '06bd1da79bd59e1c71f93ab013f569c5a474bc5ed8a6e98b2e48637171ed11b3',
 'fx/tip_glint.tga': 'e984737c8e862f13ed59c545393699b78400f0d64b55e977a2920ea3ffe2fe3e'})
THEMES = ("shadow", "holy", "fire", "nature", "frost", "arcane", "physical")
# Without flowing ink (bit 2) every theme composes the same pixels; only the shadow copy ships.
DERIVED = {f"derived/{theme}_{bits}.tga" for theme in THEMES for bits in range(8) if theme == "shadow" or bits & 2}
# Sources of the derived art, kept in assets/archive/auraweave/ and never shipped.
ARCHIVED = {"fx/base_gradient.tga", "fx/soft_gradient.tga", "fx/sparse_motes.tga"}
# Reviewed derived inventory: names + SHA256 lines in lexical order. This pins
# every generated output independently of a mutable packaging manifest.
DERIVED_DIGEST = "227bc005bce1a56b4dc320d9153013aa7290e184fd814d4da92e00d8b086d51d"

class AuraweaveArt(unittest.TestCase):
    def test_selected_assets_are_original_and_complete(self):
        files = {str(p.relative_to(MEDIA)): p for p in MEDIA.rglob("*") if p.is_file()}
        self.assertEqual(set(files), (set(ORIGINAL) - ARCHIVED) | DERIVED, "ship selected runtime art only")
        manifest = json.loads(MANIFEST.read_text())
        entries = {e["path"].removeprefix("!!!TwichUI/media/auraweave/"): e for e in manifest["files"]}
        self.assertEqual(set(entries), (set(ORIGINAL) - ARCHIVED) | DERIVED)
        self.assertEqual(manifest["sourceManifestSha256"], "5a5795583b2f5a7ea96740ed4040e80e8a3691ee0c5a9f7d65def7c738f29900")
        self.assertEqual(manifest["sourceValidationSha256"], "c5b7825c87756aae8a736129f7d0af7ffe70b7505460563885e00db43b2ad549")
        for rel, path in files.items():
            with self.subTest(rel=rel):
                data = path.read_bytes()
                entry = entries[rel]
                digest = hashlib.sha256(data).hexdigest()
                if rel in ORIGINAL:
                    self.assertEqual(digest, ORIGINAL[rel])
                    self.assertEqual(entry["source"], "art/runtime/" + rel)
                else:
                    self.assertIsNone(entry["source"])
                    theme, bits = Path(rel).stem.rsplit("_", 1)
                    self.assertEqual((entry["theme"], entry["components"]), (theme, int(bits)))
                    for source in entry["sources"]:
                        self.assertEqual(source["sha256"], ORIGINAL[source["path"].removeprefix("art/runtime/")])
                self.assertEqual(entry["sha256"], digest)
                self.assertEqual(ROOT / entry["path"], path)
                self.assertEqual(entry["bytes"], len(data))

    def test_header_payload_alpha_orientation_and_neutral_fills(self):
        for rel in (set(ORIGINAL) - ARCHIVED) | DERIVED:
            with self.subTest(rel=rel):
                data = (MEDIA / rel).read_bytes()
                self.assertEqual(tuple(data[:3]), (0, 0, 2), "no ID, colormap, or compression")
                self.assertEqual(tuple(data[3:12]), (0,) * 9, "no palette or image offsets")
                width, height = (2048, 128) if rel.startswith("flipbook/") else (64, 64) if rel == "fx/tip_glint.tga" else (512, 64)
                self.assertEqual(int.from_bytes(data[12:14], "little"), width)
                self.assertEqual(int.from_bytes(data[14:16], "little"), height)
                self.assertEqual(data[16], 32)
                self.assertEqual(data[17], 0x28, "top-left origin, eight alpha bits")
                self.assertEqual(len(data), 18 + width * height * 4)
                if rel.startswith(("fill/", "track/", "derived/")):
                    self.assertEqual(set(data[21::4]), {255}, "opaque native fill/track")
                else:
                    self.assertEqual(min(data[21::4]), 0, "transparent FX background")
                    self.assertGreater(max(data[21::4]), 0, "visible authored FX")
                    self.assertEqual(set(data[18::4]), {255}, "white RGB alpha masks")
                    self.assertEqual(set(data[19::4]), {255})
                    self.assertEqual(set(data[20::4]), {255})
                if rel.startswith(("fill/", "derived/")):
                    self.assertEqual(data[18::4], data[19::4], "no double tint from precolored fills")
                    self.assertEqual(data[19::4], data[20::4])
                    self.assertGreater(max(data[18::4]) - min(data[18::4]), 30, "painted structure, no solid placeholder")

    def test_derived_outputs_are_independently_pinned(self):
        lines = "".join(rel + " " + hashlib.sha256((MEDIA / rel).read_bytes()).hexdigest() + "\n" for rel in sorted(DERIVED))
        self.assertEqual(hashlib.sha256(lines.encode()).hexdigest(), DERIVED_DIGEST)
        for theme in THEMES:
            variants = {(MEDIA / f"derived/{theme}_{bits}.tga").read_bytes() for bits in range(8) if f"derived/{theme}_{bits}.tga" in DERIVED}
            self.assertEqual(len(variants), 8 if theme == "shadow" else 4, "all component selections visibly change material")

    def test_binder_paths_match_exact_case_and_selection(self):
        lua = (ROOT / "!!!TwichUI/auraweave/Media.lua").read_text()
        paths = {p.replace("\\", "/") for p in re.findall(r"\[\[((?:fill|track)\\[^\]]+\.tga)\]\]", lua)}
        self.assertEqual(paths, {p for p in ORIGINAL if p.startswith(("fill/", "track/"))})
        effects = (ROOT / "!!!TwichUI/auraweave/Effects.lua").read_text()
        self.assertIn('"derived\\\\"', effects)
        for name in ("shadow_threads", "holy_rays", "fire_embers", "nature_veins", "frost_crystals", "arcane_threads", "physical_sheen"):
            self.assertIn(name, effects)


if __name__ == "__main__":
    unittest.main()
