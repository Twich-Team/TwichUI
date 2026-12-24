#!/usr/bin/env python3
"""Make Auraweave's runtime ink layers: the gradient fill, the drifting wisps and motes, and the fill-edge glow.

Usage: python3 assets/auraweave/derive_ink.py   (needs numpy and Pillow; development only)
Sources are the owner's kit masks kept in assets/archive/auraweave/ and fill/living_ink.tga. Every texture is
grayscale or a white alpha mask, so the bar's color tints it. Wisps and motes repeat seamlessly left to right.
"""
from pathlib import Path
import struct
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
ARCHIVE = ROOT / 'assets/archive/auraweave'
MEDIA = ROOT / '!!!TwichUI/media/auraweave'
THEMES = {'shadow': 'shadow_threads', 'holy': 'holy_rays', 'fire': 'fire_embers', 'nature': 'nature_veins',
          'frost': 'frost_crystals', 'arcane': 'arcane_threads', 'physical': 'physical_sheen'}


def write(path, value, alpha):
    path.parent.mkdir(parents=True, exist_ok=True)
    v = np.clip(value * 255 + .5, 0, 255).astype(np.uint8)
    a = np.clip(alpha * 255 + .5, 0, 255).astype(np.uint8)
    height, width = v.shape
    header = struct.pack('<BBBHHBHHHHBB', 0, 0, 2, 0, 0, 0, 0, 0, width, height, 32, 0x28)
    path.write_bytes(header + np.dstack([v, v, v, a]).tobytes())


def periodic(a):
    """Cross-fades a mask with itself shifted half a width, so its left and right edges meet."""
    w = a.shape[1]
    weight = np.sin(np.pi * np.arange(w) / w) ** 2
    return a * weight + np.roll(a, w // 2, axis=1) * (1 - weight)


y = np.linspace(0, 1, 64)[:, None]
x = np.arange(512)[None, :]
ink = np.asarray(Image.open(MEDIA / 'fill/living_ink.tga').convert('L'), float) / 255
ink = ink - ink.mean(axis=1, keepdims=True)
base = .16 + .20 * y + .56 * y ** 3 + ink * .35
base = np.repeat(base, 512, axis=1) if base.shape[1] == 1 else base
base[-4:-2] = np.maximum(base[-4:-2], .88)
base[-2:] = 1
write(MEDIA / 'fill/ink_base.tga', base, np.ones_like(base))

white = np.ones((64, 512))
for theme, name in THEMES.items():
    mask = np.asarray(Image.open(ARCHIVE / f'{name}.tga').convert('RGBA'), float)[..., 3] / 255
    write(MEDIA / f'ink/wisps_{theme}.tga', white, np.clip(periodic(mask) * 2.2, 0, 1))

rng = np.random.default_rng(7)
motes = np.zeros((64, 512))
px, py = np.arange(512), np.arange(64)[:, None]
for _ in range(46):
    cx, cy = rng.uniform(0, 512), 8 + 50 * rng.beta(2.2, 1.4)
    radius, strength = rng.uniform(.9, 2.2), rng.uniform(.45, 1)
    dx = np.minimum(np.abs(px - cx), 512 - np.abs(px - cx))
    d2 = dx ** 2 + (py - cy) ** 2
    motes = np.maximum(motes, strength * np.clip(np.exp(-d2 / radius ** 2) + .25 * np.exp(-d2 / (3 * radius) ** 2), 0, 1))
write(MEDIA / 'ink/motes.tga', white, motes)

tx = np.arange(64) - 31.5
core = np.exp(-(tx / 2.6) ** 2)
halo = np.exp(-(tx / 12.0) ** 2)
foot = np.exp(-(tx / 22.0) ** 2) * np.exp(-((1 - y) / .10) ** 2)
tip = np.clip(core * (.10 + .75 * y ** 2) + halo * (.04 + .34 * y ** 3) + foot, 0, 1)
tip *= np.clip(1 - (np.abs(tx) / 32) ** 4, 0, 1)
write(MEDIA / 'ink/tip.tga', np.ones_like(tip), tip)
