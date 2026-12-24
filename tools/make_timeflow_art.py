#!/usr/bin/env python3
"""Timeflow's placeholder art, drawn from code until the owner's final assets exist (docs/timeflow.md).

Everything is white on alpha so a theme can tint it, except the icon border (brass). Needs numpy and Pillow.
Usage: python3 tools/make_timeflow_art.py
"""
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "!!!TwichUI/media/timeflow"
ICONS = ROOT / "!!!TwichUI/media/icons"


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


def strand():
    """A flowing thread that repeats seamlessly: a bright core and two faint wandering filaments."""
    w, h = 512, 32
    x, y = grid(w, h)
    t = x / w * 2 * np.pi
    a = gauss(y - 16, .8) * (.86 + .14 * np.sin(3 * t))
    a += gauss(y - 16, 4.5) * .16
    for amp, k, phase, weight, width in ((5.5, 3, 0.4, .34, .7), (4.0, 5, 2.1, .26, .6), (8.0, 2, 4.0, .14, .8)):
        path = 16 + amp * np.sin(k * t + phase) * (.6 + .4 * np.sin(t + phase))
        fade = .45 + .55 * np.sin((k + 2) * t + phase * 2) ** 2
        a += gauss(y - path, width) * weight * fade
    rng = np.random.default_rng(7)
    for _ in range(34):
        cx, cy, r = rng.uniform(0, w), 16 + rng.normal(0, 5), rng.uniform(.5, 1.1)
        dx = np.minimum(abs(x - cx), w - abs(x - cx))
        a += gauss(np.hypot(dx, y - cy), r) * rng.uniform(.3, .8)
    save("strand.tga", a)


def beacon():
    """The NOW marker: a tall needle of light with a small cross flare."""
    x, y = grid(64, 128)
    dx, dy = x - 32, y - 64
    a = gauss(dx, .8) * gauss(dy, 50) + gauss(dx, 2.4) * gauss(dy, 30) * .22
    a += gauss(dy, .6) * gauss(dx, 7) * .55
    r = np.hypot(dx, dy)
    a += gauss(r, 2.8) + gauss(r, 8) * .18
    save("now.tga", a)


def glow():
    x, y = grid(64, 64)
    r = np.hypot(x - 32, y - 32)
    save("glow.tga", gauss(r, 15) * np.clip((31 - r) / 8, 0, 1))


def burst():
    """The completion flare: a soft ring and fine rays."""
    x, y = grid(128, 128)
    dx, dy = x - 64, y - 64
    r, th = np.hypot(dx, dy), np.arctan2(dy, dx)
    a = gauss(r - 40, 1.3) * .75 + gauss(r - 40, 7) * .2
    rays = (np.abs(np.cos(th * 6)) ** 60) * .8 + (np.abs(np.cos(th * 10 + .5)) ** 90) * .45
    a += rays * gauss(r - 30, 18) * np.clip((r - 8) / 12, 0, 1)
    a += gauss(r, 12) * .5
    save("burst.tga", a * np.clip((62 - r) / 8, 0, 1))


def mote():
    x, y = grid(32, 32)
    dx, dy = x - 16, y - 16
    r = np.hypot(dx, dy)
    a = gauss(r, 3.2) + gauss(r, 9) * .3 + (gauss(dx, .7) * gauss(dy, 8) + gauss(dy, .7) * gauss(dx, 8)) * .5
    save("mote.tga", a * np.clip((15.5 - r) / 3, 0, 1))


def leaf():
    x, y = grid(32, 32)
    c, s = np.cos(-.6), np.sin(-.6)
    u = c * (x - 16) - s * (y - 16)
    v = s * (x - 16) + c * (y - 16)
    half = 6.5 * np.clip(1 - (u / 12.5) ** 2, 0, 1)
    body = np.clip((half - np.abs(v)) * 1.4, 0, 1) * (np.abs(u) < 12.5)
    body *= 1 - gauss(v, .6) * .45
    save("leaf.tga", body * .95)


def wisp():
    """The history trail: fine strands that thin out away from NOW (NOW is at the right edge)."""
    w, h = 256, 64
    x, y = grid(w, h)
    u = x / w
    a = np.zeros_like(u)
    for amp, k, phase, weight, width in ((10, 1.3, .2, .75, .75), (16, 1.0, 2.4, .5, .65), (7, 2.2, 4.1, .65, .55),
                                          (20, .8, 5.2, .32, .7), (4, 3.0, 1.1, .4, .5), (13, 1.7, 3.3, .3, .5)):
        path = 32 + amp * np.sin(k * 2 * np.pi * u + phase) * (1 - u ** 2)
        a += gauss(y - path, width) * weight
    a += gauss(y - 32, 1.4) * u ** 3 * .5
    save("wisp.tga", a * u ** 1.6 * np.clip((1 - u) / .03, 0, 1))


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


def border():
    """A thin aged-brass edge around a spell icon: dark keyline, beveled metal, inner keyline."""
    x, y = grid(64, 64)
    d = rounded(x, y, 32, 32, 31.5, 8)
    inside = np.clip(.5 - d * 2, 0, 1)
    edge = np.clip(1 - (-d) / 6, 0, 1)
    alpha = inside * (d > -6.5)
    light = np.clip(1 - (x + y) / 128, 0, 1)
    base = np.array([.42, .31, .16])
    high = np.array([.93, .78, .48])
    rgb = base + (high - base) * (light * .9 + .05)[..., None]
    dark = ((edge > .78) | (d < -4.6))[..., None]
    rgb = np.where(dark, np.array([.07, .05, .03]), rgb)
    save("border.tga", alpha, rgb)


def glyphs():
    x, y = grid(32, 32)
    dx, dy = x - 16, y - 16

    def diamond(px, py, w, h):
        return np.clip((1 - (np.abs(x - px) / w + np.abs(y - py) / h)) * 6, 0, 1)

    core = np.maximum(diamond(16, 16, 3.2, 14), diamond(16, 13, 9, 3))
    save("lane-core.tga", core)
    half = np.where(y < 16, 10.5, 10.5 * np.clip(1 - ((y - 16) / 13.5) ** 2, 0, 1))
    shield = np.clip((half - np.abs(dx)) * 1.5, 0, 1) * (y > 4)
    inner = np.clip((half - 3 - np.abs(dx)) * 1.5, 0, 1) * (y > 7) * (y < 25)
    save("lane-defensive.tga", shield - inner * .6)
    c, s = np.cos(-.75), np.sin(-.75)
    u, v = c * dx - s * dy, s * dx + c * dy
    lf = np.clip((6.5 * np.clip(1 - (u / 13) ** 2, 0, 1) - np.abs(v)) * 1.4, 0, 1) * (np.abs(u) < 13)
    save("lane-utility.tga", lf * (1 - gauss(v, .7) * .6))


def nav_icon():
    """An hourglass in brass for the Settings Center navigation (64 and 32 px)."""
    for name, size in (("timeflow.tga", 64), ("timeflow-small.tga", 32)):
        k = size / 64
        x, y = grid(size, size)
        x, y = x / k, y / k
        dx, dy = x - 32, y - 32
        caps = ((np.abs(np.abs(dy) - 25) < 3.2) & (np.abs(dx) < 19)).astype(float)
        half = 2.2 + 13 * np.clip((np.abs(dy) - 1) / 19, 0, 1) ** .8
        glass = ((np.abs(dx) < half) & (np.abs(dy) < 22)).astype(float)
        shell = glass * (np.abs(dx) > half - 2.6)
        sand = glass * (((dy > 12) & (np.abs(dx) < (dy - 8))) | ((dy > -15) & (dy < -3) & (np.abs(dx) < -dy * .7)))
        stream = ((np.abs(dx) < 1.1) & (dy > -3) & (dy < 14)).astype(float)
        a = np.clip(caps + shell + sand + stream + glass * .16, 0, 1)
        light = np.clip(1 - (x + y) / 128, 0, 1)
        rgb = np.array([.55, .40, .20]) + (np.array([1, .88, .58]) - np.array([.55, .40, .20])) * light[..., None]
        rgb = np.where((sand + stream > 0)[..., None], np.array([1, .86, .50]), rgb)
        save(name, a, rgb, folder=ICONS)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for make in (strand, beacon, glow, burst, mote, leaf, wisp, panel, diamond, border, glyphs, nav_icon):
        make()
    total = sum(f.stat().st_size for f in OUT.glob("*.tga"))
    print(f"timeflow art: {len(list(OUT.glob('*.tga')))} files, {total // 1024} KB")


if __name__ == "__main__":
    main()
