#!/usr/bin/env python3
"""Timeflow's code-drawn art: the leaf particle, the backing panel and the rail diamond. The rest is the owner's
artwork, cut by tools/make_drop_art.py (docs/timeflow.md).

Everything is white on alpha so a theme can tint it. Icon borders are the Design Studio sockets. Needs numpy and Pillow.
Usage: python3 tools/make_timeflow_art.py
"""
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "!!!TwichUI/media/timeflow"


def grid(w, h, ss=4):
    x = (np.arange(w * ss) + .5) / ss
    y = (np.arange(h * ss) + .5) / ss
    return np.meshgrid(x, y)


def save(name, alpha, rgb=None, ss=4, folder=OUT):
    h, w = alpha.shape[0] // ss, alpha.shape[1] // ss
    a = np.clip(alpha, 0, 1).reshape(h, ss, w, ss).mean((1, 3))
    if rgb is None:
        c = np.ones((h, w, 3))
    else:
        c = np.clip(rgb, 0, 1).reshape(h, ss, w, ss, 3).mean((1, 3))
    img = np.dstack([c, a])
    Image.fromarray((img * 255 + .5).astype(np.uint8), "RGBA").save(folder / name)


def gauss(d, s):
    return np.exp(-(d / s) ** 2)


def leaf():
    x, y = grid(32, 32)
    c, s = np.cos(-.6), np.sin(-.6)
    u = c * (x - 16) - s * (y - 16)
    v = s * (x - 16) + c * (y - 16)
    half = 6.5 * np.clip(1 - (u / 12.5) ** 2, 0, 1)
    body = np.clip((half - np.abs(v)) * 1.4, 0, 1) * (np.abs(u) < 12.5)
    body *= 1 - gauss(v, .6) * .45
    save("leaf.tga", body * .95)


def panel():
    """The optional backing: a flat charcoal surface whose edges fade to nothing."""
    x, y = grid(128, 64)

    def ramp(v):
        t = np.clip(v, 0, 1)
        return t * t * (3 - 2 * t)

    save("panel.tga", ramp(np.minimum(x, 128 - x) / 20) * ramp(np.minimum(y, 64 - y) / 16))


def diamond():
    """The small mark where an icon's stem meets the rail."""
    x, y = grid(32, 32)
    d = np.abs(x - 16) + np.abs(y - 16)
    save("diamond.tga", np.clip((11 - d) / 2, 0, 1) + gauss(d, 14) * .25 * np.clip((15.5 - d) / 4, 0, 1))


def rounded(x, y, cx, cy, half, radius):
    qx, qy = np.abs(x - cx) - (half - radius), np.abs(y - cy) - (half - radius)
    return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - radius


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for make in (leaf, panel, diamond):
        make()
    total = sum(f.stat().st_size for f in OUT.glob("*.tga"))
    print(f"timeflow art: {len(list(OUT.glob('*.tga')))} files, {total // 1024} KB")


if __name__ == "__main__":
    main()
