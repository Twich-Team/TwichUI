#!/usr/bin/env python3
"""Dawnweaver art: pre-filtered smaller texture variants (run from the repo root; needs Pillow and numpy).

Why: the game samples a texture with bilinear filtering and no mipmaps for ordinary UI textures, so a 1024 px border drawn
about 150 px wide (a 7:1 reduction) skips most texels and looks jagged and shimmery. Resampling once, offline, with a
premultiplied-alpha Lanczos filter keeps the detail that survives at the displayed size and avoids dark fringes. The
runtime (echoes/Slots.lua, echoes/Vfx.lua) picks the smallest variant that is still at least as large as the displayed
size in physical pixels. Inputs are the full-size TGAs already in media/echoes/; outputs are NAME_<size>.tga beside them.
"""
import struct, pathlib, sys
import numpy as np
from PIL import Image

OUT = pathlib.Path('!!!TwichUI/media/echoes')

def read_tga(p):
    d = p.read_bytes()
    w, h = struct.unpack('<HH', d[12:16]); desc = d[17]
    px = np.frombuffer(d[18:18 + w * h * 4], dtype=np.uint8).reshape(h, w, 4)[:, :, [2, 1, 0, 3]]
    if not desc & 0x20: px = px[::-1]
    return Image.fromarray(np.ascontiguousarray(px), 'RGBA')

def write_tga(img, p):
    a = np.asarray(img.convert('RGBA'))[:, :, [2, 1, 0, 3]]
    w, h = img.size
    p.write_bytes(struct.pack('<BBBHHBHHHHBB', 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 0x28) + a.tobytes())

def shrink(img, size):
    a = np.asarray(img).astype(np.float32) / 255.0
    al = a[:, :, 3:4]
    pre = Image.fromarray((np.concatenate([a[:, :, :3] * al, al], 2) * 255).round().astype(np.uint8), 'RGBA')
    pre = pre.resize(size, Image.LANCZOS)
    b = np.asarray(pre).astype(np.float32) / 255.0
    al = b[:, :, 3:4]
    rgb = np.where(al > 1e-4, b[:, :, :3] / np.maximum(al, 1e-4), 0)
    return Image.fromarray((np.clip(np.concatenate([rgb, al], 2), 0, 1) * 255).round().astype(np.uint8), 'RGBA')

JOBS = {
    'DawnweaverBorder': [512, 256, 128], 'DawnweaverGemLit': [128, 64, 32],
    'VFXInnerRadiance': [128, 64, 32], 'VFXHalo': [128, 64, 32], 'VFXEmber': [64, 32], 'VFXDustCluster': [128, 64],
    'VFXHolyBurstAtlas': [512, 256], 'VFXCrestIllumination': [512, 256],
}
for name, widths in JOBS.items():
    original = pathlib.Path('assets/originals') / OUT / (name + '.tga')
    src = read_tga(original if original.exists() else OUT / (name + '.tga'))
    for w in widths:
        h = round(src.size[1] * w / src.size[0])
        write_tga(shrink(src, (w, h)), OUT / f'{name}_{w}.tga')
        print(name, w, h)
