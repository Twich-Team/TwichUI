#!/usr/bin/env python3
"""Partition existing connected trim artwork into disjoint screen, world and ornament roles."""

from pathlib import Path
from struct import unpack_from

ROOT = Path(__file__).resolve().parents[1] / "!!!TwichUI/media/design-v1/Gameplay/Databars"
SHOULDERS = {"shoulder_left": 18, "shoulder_right": 18}


def split_shoulder(source, part):
    width, height, bits, flags = unpack_from("<HHBB", source, 12)
    assert (width, height, bits, flags) == (128, 64, 32, 40)
    assert source[:3] == b"\0\0\2"
    outputs = {name: bytearray(source[:18] + bytes(len(source) - 18))
               for name in ("rail_screen_edge", "rail_world_edge", "ornament")}
    for y in range(height):
        for x in range(width):
            # At the wing side of the old shoulder, the first 18 columns
            # carry the straight lines. The inner shoulder owns both contours
            # and the screen-facing part of the plaque.
            outer = (x if part == "shoulder_left" else width - 1 - x) < SHOULDERS[part]
            if outer and y >= 51:
                role = "rail_screen_edge"
            elif outer and 23 <= y <= 35:
                role = "rail_world_edge"
            else:
                role = "ornament"
            start = 18 + 4 * (y * width + x)
            outputs[role][start:start + 4] = source[start:start + 4]
    return outputs


def ember_rim(part):
    base = ROOT / "LivingEmber"
    shape = (base / f"{part}_ornament.tga").read_bytes()
    straight = (base / f"{part}_rail_screen_edge.tga").read_bytes()
    assert shape[:18] == straight[:18] and len(shape) == len(straight)
    combined = bytearray(shape)
    for i in range(18, len(shape), 4):
        assert not (shape[i + 3] and straight[i + 3])
        if straight[i + 3]:
            combined[i:i + 4] = straight[i:i + 4]
    return combined


def outputs():
    for material, prefix in (("Refinement/Frames", "connected_"), ("ObsidianForge", ""), ("LivingEmber", "")):
        folder = ROOT / material
        for part in SHOULDERS:
            variants = ("rim", "rim_neutral") if material != "LivingEmber" else ("rim",)
            for variant in variants:
                stem = f"{prefix}{part}_{variant}"
                source = ember_rim(part) if material == "LivingEmber" else (folder / f"{stem}.tga").read_bytes()
                for role, tile in split_shoulder(source, part).items():
                    yield folder / f"{stem}_{role}.tga", tile
    yield ROOT / "LivingEmber/center_rim_complete.tga", ember_rim("center")


if __name__ == "__main__":
    for target, data in outputs():
        target.write_bytes(data)
