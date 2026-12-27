"""Check the packaged Forged Instruments registration and authored slice seams."""
import hashlib
import json
import re
import struct
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
CORE = ROOT / "!!!TwichUI"


class DatabarArtwork(unittest.TestCase):
    def test_manifest_registry_and_slice_seams(self):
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
        for family in ("rail", "instrument", "centerpiece", "ribbon"):
            for layer in ("body", "trim", "trim_neutral"):
                key = f"Gameplay/Databars/Frames/{family}_{layer}"
                with self.subTest(family=family, layer=layer):
                    left, middle, right = (assets[f"{key}_{side}"] for side in ("left", "center", "right"))
                    self.assertEqual(len(left), len(middle))
                    self.assertEqual(len(right), len(middle))
                    for l_row, m_row, r_row in zip(left, middle, right):
                        self.assertEqual(l_row[-4:], m_row[:4])
                        self.assertEqual(r_row[:4], m_row[-4:])
                        self.assertEqual(len(l_row) // 4, len(left) // 2)
                        self.assertEqual(len(r_row), len(l_row))
