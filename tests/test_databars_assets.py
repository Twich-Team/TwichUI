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
        forge = "Gameplay/Databars/ObsidianForge/"
        ember = "Gameplay/Databars/LivingEmber/"
        tempered = "Gameplay/Databars/TemperedAwakening/"
        legacy_roles = tuple(f"_rim{finish}_{role}" for finish in ("", "_neutral")
                             for role in ("rail_screen_edge", "rail_world_edge", "ornament"))
        self.assertEqual(sum("/Supplemental/" not in key and not key.startswith((forge, ember, tempered))
                             and not key.endswith(legacy_roles) for key in assets), 153)
        self.assertEqual(sum(key.startswith(ember) for key in assets), 72)
        self.assertEqual(sum(key.startswith(tempered) for key in assets), 35)
        parts = ("wing", "shoulder_left", "center", "shoulder_right")
        for part in parts:
            base = tempered + part + "_"
            body = assets[base + "body"]
            mask = assets[base + "mask"]
            self.assertEqual(b"".join(body)[3::4], b"".join(mask)[3::4])
            self.assertEqual(set(body[63][3::4]), {255})
            roles = [asset for asset in ("ornament", "rail_screen_edge", "rail_world_edge") if base + asset in assets]
            for pixels in zip(*(b"".join(assets[base + name])[3::4] for name in roles)):
                self.assertLessEqual(sum(pixel > 0 for pixel in pixels), 1)
            if part == "wing":
                continue
            self.assertTrue(any(assets[base + "ornament"][62][3::4]), "plaque owns its screen-facing bevel")
            for ms in (120, 260, 420, 560, 780, 980):
                heat = assets[base + "heat_" + str(ms)]
                scale = len(heat[0]) // len(body[0])
                for cover, overlay in zip(body, heat):
                    self.assertFalse(any(a and not cover[(i // scale) * 4 + 3] for i, a in enumerate(overlay[3::4])))
        for left, right in zip(("wing",) + parts[1:], parts[1:] + ("wing",)):
            for a, b in zip(assets[tempered + left + "_body"], assets[tempered + right + "_body"]):
                self.assertEqual(a[-1], b[3])
        # Each legacy shoulder retains both bevel sides in the inner portion.
        for folder, prefix in (("Refinement/Frames/", "connected_"), ("ObsidianForge/", ""), ("LivingEmber/", "")):
            for part in ("shoulder_left", "shoulder_right"):
                for variant in ("rim", "rim_neutral") if folder != "LivingEmber/" else ("rim",):
                    stem = f"Gameplay/Databars/{folder}{prefix}{part}_{variant}"
                    parts_data = [b"".join(assets[stem + "_" + role])
                                  for role in ("rail_screen_edge", "rail_world_edge", "ornament")]
                    if folder == "LivingEmber/":
                        base = ember + part + "_"
                        full = [b"".join(assets[base + role]) for role in ("rail_screen_edge", "ornament")]
                        original = bytes(a | b for a, b in zip(*full))
                    else:
                        original = b"".join(assets[stem])
                    self.assertEqual(bytes(a | b | c for a, b, c in zip(*parts_data)), original)
                    for pixels in zip(*(data[3::4] for data in parts_data)):
                        self.assertLessEqual(sum(pixel > 0 for pixel in pixels), 1)
                    self.assertTrue(any(assets[stem + "_ornament"][62][3::4]))
                    self.assertTrue(any(assets[stem + "_rail_screen_edge"][62][3::4]))
        for part in ("center", "wing", "shoulder_left", "shoulder_right"):
            other = "rail_world_edge" if part == "wing" else "ornament"
            screen = assets[ember + part + "_rail_screen_edge"]
            inner = assets[ember + part + "_" + other]
            legacy = assets["Gameplay/Databars/Refinement/Frames/connected_" + part + "_rim"]
            for a, b, original in zip(screen, inner, legacy):
                for x, y, alpha in zip(a[3::4], b[3::4], original[3::4]):
                    self.assertFalse(x and y)
                    self.assertEqual(x + y, alpha)
        self.assertEqual(sum(key.startswith(forge) for key in assets), 50)
        for part in ("center", "wing", "shoulder_left", "shoulder_right"):
            base = forge + part + "_"
            for role in ("body", "rim", "rim_neutral"):
                original = "Gameplay/Databars/Refinement/Frames/connected_" + part + "_" + role
                self.assertEqual(b"".join(assets[base + role])[3::4], b"".join(assets[original])[3::4])
            if part in ("center", "wing"):
                for row, detail in zip(assets[base + "body"], assets[base + "body_detail"]):
                    self.assertEqual(detail[3::4], row[3::4] * 8)
            if part == "wing":
                continue
            body = assets[base + ("body_detail" if part == "center" else "body")]
            frames = [170, 230, 290, 345, 560, 680, 420 if part == "center" else 100]
            for layer in ["channel_dormant"] + ["pulse_" + str(ms) for ms in frames]:
                overlay = assets[base + layer]
                self.assertEqual(len(overlay[0]), len(body[0]))
                self.assertFalse(any(a and not b for a, b in zip(b"".join(overlay)[3::4], b"".join(body)[3::4])))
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
