#!/usr/bin/env python3
"""Make Auraweave's runtime ink layers: the gradient fill, the drifting wisps and motes, and the fill-edge glow.

Usage: python3 assets/auraweave/derive_ink.py   (needs numpy and Pillow; development only)
Sources are the owner's kit masks kept in assets/archive/auraweave/ and fill/living_ink.tga. Every texture is
grayscale or a white alpha mask, so the bar's color tints it. Wisps and motes repeat seamlessly left to right.
"""
from pathlib import Path
import struct
import numpy as np
from PIL import Image, ImageFilter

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


W, H = 1024, 128  # eight to one; tall enough for the largest bar and the zoomed preview
y = np.linspace(0, 1, H)[:, None]
ink = np.asarray(Image.open(MEDIA / 'fill/living_ink.tga').convert('L').resize((W, H), Image.LANCZOS), float) / 255
ink = periodic(ink)
ink = ink - ink.mean(axis=1, keepdims=True)
# nearly black at the top, rising to a bright line along the bottom
base = np.clip(.02 + .08 * y ** 2 + .50 * y ** 6 + ink * .30 * y, 0, 1)
base = base * np.ones((1, W))
base[-10:-6] = np.maximum(base[-10:-6], .72)
base[-6:] = 1
alpha = np.clip(.55 + .45 * y ** 2, 0, 1) * np.ones((1, W))
write(MEDIA / 'fill/ink_base.tga', base, alpha)
# The live body is the same art split in two, so the dark behind the light can be faded on its own: the light
# as a mask the bar color tints, and the backing as the gradient's coverage.
write(MEDIA / 'ink/light.tga', np.ones_like(base), base * alpha)
backing = (.55 + .45 * np.linspace(0, 1, 64)[:, None] ** 2) * np.ones((1, 8))
write(MEDIA / 'ink/backing.tga', np.ones_like(backing), backing)


def thicken(a):
    """Widens hair lines so they still read when a bar is only a couple of dozen pixels tall."""
    return np.maximum.reduce([np.roll(a, n, axis=0) * f for n, f in ((-2, .55), (-1, .85), (0, 1), (1, .85), (2, .55))])


def sharpen(a):
    """Restores the crispness the enlargement of the 512x64 kit masks takes away."""
    image = Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8))
    image = image.resize((W, H), Image.LANCZOS).filter(ImageFilter.UnsharpMask(radius=1.6, percent=90, threshold=1))
    return np.asarray(image, float) / 255


white = np.ones((H, W))
for theme, name in THEMES.items():
    mask = np.asarray(Image.open(ARCHIVE / f'{name}.tga').convert('RGBA'), float)[..., 3] / 255
    mask = thicken(sharpen(periodic(mask)))
    mask = np.clip(mask / max(np.percentile(mask, 98.8), 1e-3), 0, 1) ** 1.25
    write(MEDIA / f'ink/wisps_{theme}.tga', white, mask)

rng = np.random.default_rng(7)
motes = np.zeros((H, W))
px, py = np.arange(W), np.arange(H)[:, None]
for i in range(15):
    cx, cy = (i + rng.uniform(0, .9)) * W / 15, rng.uniform(16, 112)
    big = i % 5 == 0
    r = 6.8 if big else rng.uniform(3, 4.8)
    strength = 1 if big else rng.uniform(.55, .95)
    dx = np.minimum(np.abs(px - cx), W - np.abs(px - cx))
    d2 = (dx / r) ** 2 + ((py - cy) / r) ** 2
    dot = np.exp(-d2) + .22 * np.exp(-d2 / 7)
    motes = np.maximum(motes, strength * np.clip(dot, 0, 1))
write(MEDIA / 'ink/motes.tga', white, motes)


def radial(size):
    c = (np.arange(size) - (size - 1) / 2) / (size / 2)
    return c[None, :], c[:, None]


gx, gy = radial(128)
glow = np.clip(np.exp(-(gx ** 2 + gy ** 2) * 4.2) - np.exp(-4.2), 0, 1)
write(MEDIA / 'ink/glow.tga', np.ones_like(glow), glow)
sx, sy = radial(64)
spark = np.exp(-(sx ** 2 + sy ** 2) * 14) + .35 * np.exp(-(sx ** 2 + sy ** 2) * 3.5)
spark += .55 * np.exp(-(sy / .09) ** 2 - (sx / .55) ** 2) + .35 * np.exp(-(sx / .09) ** 2 - (sy / .45) ** 2)
spark *= np.clip(1 - (sx ** 2 + sy ** 2) ** 2, 0, 1)
write(MEDIA / 'ink/spark.tga', np.ones_like(spark), np.clip(spark, 0, 1))

y = np.linspace(0, 1, 128)[:, None]
tx = (np.arange(128) - 63.5) / 2
core = np.exp(-(tx / 2.6) ** 2)
halo = np.exp(-(tx / 11.0) ** 2)
window = np.sin(np.pi * np.clip((y * .92 + .04), 0, 1)) ** .5
tip = np.clip(core * (.15 + .85 * y ** 1.5) + halo * (.05 + .35 * y ** 2), 0, 1) * window
tip *= np.clip(1 - (np.abs(tx) / 32) ** 4, 0, 1)
write(MEDIA / 'ink/tip.tga', np.ones_like(tip), tip)

# Masks: the fill dissolves over the last part of the soft mask; the bar mask only trims the two ends.
u = np.linspace(0, 1, 256)[None, :] * np.ones((16, 1))
t = np.clip((u - .74) / .26, 0, 1)
edge = 1 - t * t * (3 - 2 * t)
write(MEDIA / 'ink/mask_edge.tga', edge, edge)
write(MEDIA / 'ink/mask_edge_rev.tga', edge[:, ::-1], edge[:, ::-1])
# Thinning for the drifting detail: sparse far from the moving edge, and quieter behind the time text.
u = np.linspace(0, 1, 256)[None, :] * np.ones((16, 1))
lead = .28 + .72 * np.clip((u - .28) / .55, 0, 1) ** 1.4
write(MEDIA / 'ink/mask_lead.tga', lead, lead)
write(MEDIA / 'ink/mask_lead_rev.tga', lead[:, ::-1], lead[:, ::-1])
calm = 1 - .60 * np.clip((u - .76) / .12, 0, 1)
write(MEDIA / 'ink/mask_calm.tga', calm, calm)
write(MEDIA / 'ink/mask_calm_rev.tga', calm[:, ::-1], calm[:, ::-1])
# The plate behind text: solid in the middle, soft at every side.
px_, py_ = np.linspace(-1, 1, 128)[None, :], np.linspace(-1, 1, 32)[:, None]
plate = np.clip((1 - np.abs(px_)) / .18, 0, 1) * np.clip((1 - np.abs(py_)) / .35, 0, 1)
write(MEDIA / 'ink/plate.tga', np.ones_like(plate), plate)
solid = np.ones((8, 8))
write(MEDIA / 'ink/mask_bar.tga', solid, solid)
