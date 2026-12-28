"""Check the packaged Forged Instruments registration and tile, rim and glyph invariants."""
import hashlib
import json
import re
import struct
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
CORE = ROOT / "!!!TwichUI"


class DatabarArtwork(unittest.TestCase):
    def test_status_material_masters_and_runtime(self):
        manifest = json.loads((ROOT / "docs/design-system/asset-manifest.json").read_text())
        library = manifest["quietForgedStatusBars"]
        tokens = (CORE / "design/StatusBars.lua").read_text()
        self.assertEqual(sorted(row["category"] for row in library.values()), ["fill"] * 7 + ["overlay"] * 3 + ["track"] * 2)
        for material, row in library.items():
            with self.subTest(material=material):
                self.assertIn('"' + material.rsplit(".", 1)[1] + '"', tokens)
                data = (CORE / row["file"]).read_bytes()
                master = (ROOT / "assets/originals/!!!TwichUI/media/design-v1/StatusBars" / row["source"]).read_bytes()
                self.assertEqual(hashlib.sha256(data).hexdigest(), row["sha256"])
                self.assertEqual(hashlib.sha256(master).hexdigest(), row["sourceSha256"])
                self.assertEqual(struct.unpack_from("<HHBB", data, 12), (256, 32, 32, 40))
                self.assertEqual(struct.unpack_from(">II", master, 16), (512, 64))
                pixels = data[18:]
                if row["category"] != "overlay":
                    self.assertEqual(set(pixels[3::4]), {255})
                    self.assertEqual(pixels[0::4], pixels[1::4])
                    self.assertEqual(pixels[1::4], pixels[2::4])

    def test_manifest_registry_and_artwork(self):
        manifest = json.loads((ROOT / "docs/design-system/asset-manifest.json").read_text())
        kit = manifest["forgedInstruments"]
        media = ROOT / kit["runtimeRoot"]
        tokens = (CORE / "design/Tokens.lua").read_text()
        registered = dict(re.findall(r'\["(Gameplay/Databars/[^"]+)"\] = "([^"]+\.tga)"', tokens))
        self.assertEqual(registered, {key: row["file"] for key, row in kit["assets"].items()})
        self.assertEqual({media / name for name in registered.values()}, set((media / "Gameplay/Databars").rglob("*.tga")))
        assets = {}
        for key, row in kit["assets"].items():
            with self.subTest(key=key):
                data = (media / row["file"]).read_bytes()
                width, height = struct.unpack_from("<HH", data, 12)
                self.assertEqual((width, height), (row["width"], row["height"]))
                self.assertEqual((data[2], data[16], data[17]), (2, 32, 40))
                self.assertEqual(len(data), 18 + width * height * 4)
                self.assertEqual(hashlib.sha256(data).hexdigest(), row["sha256"])
                pixels = data[18:]
                assets[key] = [pixels[start:start + width * 4] for start in range(0, len(pixels), width * 4)]
        self.assertEqual(sum("/Supplemental/" not in key for key in assets), 153)
        frames = "Gameplay/Databars/Frames/"
        for part, height in (("shade", 32), ("lip", 8)):
            rows = assets[frames + "quiet_rail_" + part]
            self.assertEqual(len(rows), height)
            for row in rows:
                self.assertEqual(row, row[:4] * 16, "stretched profile must be x-invariant")
        refined = "Gameplay/Databars/Refinement/Frames/"

        def chain(keys):
            for left, right in zip(keys, keys[1:]):
                a, b = assets[refined + left], assets[refined + right]
                self.assertEqual(len(a), len(b))
                self.assertEqual([row[-4:] for row in a], [row[:4] for row in b], (left, right))
            for key in keys:
                if key.startswith(("connected_center", "connected_wing")) or "_span" in key:
                    for row in assets[refined + key]:
                        self.assertEqual(row, row[:4] * (len(row) // 4), key)

        for parts in (("connected_left", "connected_wing", "connected_shoulder_left", "connected_center",
                       "connected_shoulder_right", "connected_wing", "connected_right"),
                      ("floating_left", "floating_span", "floating_right"),
                      ("ribbon_left", "ribbon_span", "ribbon_right")):
            for layer in ("rim", "rim_neutral", "body", "mask"):
                chain([part + "_" + layer for part in parts])
            for part in parts:
                def alpha(layer):
                    return b"".join(assets[refined + part + "_" + layer])[3::4]
                self.assertEqual(alpha("rim"), alpha("rim_neutral"))
                self.assertEqual(alpha("body"), alpha("mask"))
        for family in ("satin_fill", "satin_track"):
            chain([family + "_" + side for side in ("left", "span", "right")])
        for name in ("clock", "latency", "fps", "coins", "bags", "durability", "location", "dungeon",
                     "reputation", "hearth", "xp", "currency", "mail", "social", "micromenu", "launcher"):
            for size in (32, 64):
                suffix = "_32" if size == 32 else ""
                masks = []
                for variant in ("brass", "neutral", "gold"):
                    key = f"Gameplay/Databars/Glyphs/{name}_{variant}{suffix}"
                    if variant == "gold":
                        key = key.replace("/Glyphs/", "/Refinement/Glyphs/")
                    rows = assets[key]
                    self.assertEqual((len(rows), len(rows[0])), (size, size * 4))
                    alpha = b"".join(rows)[3::4]
                    self.assertGreaterEqual(max(alpha), 180)
                    self.assertFalse(any(alpha[:size] + alpha[-size:] + alpha[::size] + alpha[size-1::size]))
                    masks.append(alpha)
                self.assertEqual(masks[0], masks[1], "custom tint must preserve the authored silhouette")
                self.assertEqual(masks[0], masks[2], "gold retains the original glyph silhouette")
