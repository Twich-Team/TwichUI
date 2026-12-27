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
        self.assertEqual(len(assets), 72)
        frames = "Gameplay/Databars/Frames/"
        for part, height in (("shade", 32), ("lip", 8)):
            rows = assets[frames + "quiet_rail_" + part]
            self.assertEqual(len(rows), height)
            for row in rows:
                self.assertEqual(row, row[:4] * 16, "stretched profile must be x-invariant")
        for rim in ("floating_rim", "raised_rim"):
            rows = assets[frames + rim]
            self.assertEqual((len(rows), len(rows[0])), (64, 64 * 4))
            for row in rows[12:52]:
                self.assertFalse(any(row[3::4][12:52]), "rim must leave the tiled center open")
            self.assertEqual(b"".join(rows)[3::4], b"".join(assets[frames + rim + "_neutral"])[3::4])
        for name in ("clock", "latency", "fps", "coins", "bags", "durability", "location", "dungeon",
                     "reputation", "hearth", "xp", "currency", "mail", "social", "micromenu", "launcher"):
            for size in (32, 64):
                suffix = "_32" if size == 32 else ""
                masks = []
                for variant in ("brass", "neutral"):
                    key = f"Gameplay/Databars/Glyphs/{name}_{variant}{suffix}"
                    rows = assets[key]
                    self.assertEqual((len(rows), len(rows[0])), (size, size * 4))
                    alpha = b"".join(rows)[3::4]
                    self.assertGreaterEqual(max(alpha), 180)
                    self.assertFalse(any(alpha[:size] + alpha[-size:] + alpha[::size] + alpha[size-1::size]))
                    masks.append(alpha)
                self.assertEqual(*masks, "custom tint must preserve the authored silhouette")
