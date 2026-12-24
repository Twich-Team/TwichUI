#!/usr/bin/env python3
"""Reproduce owner-supplied Auraweave media additions; never alter the kit.
Usage: python3 assets/auraweave/derive_fx.py /path/to/TwichUI-Auraweave-v1.0
Requires Pillow only in the development environment, never at runtime.
"""
import hashlib
import json
from pathlib import Path
import shutil
import sys
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
KIT = Path(sys.argv[1]).resolve()
DEST = ROOT / '!!!TwichUI/media/auraweave'
MANIFEST = ROOT / 'assets/auraweave/manifest.json'
THEMES = {'shadow':'shadow_threads', 'holy':'holy_rays', 'fire':'fire_embers',
          'nature':'nature_veins', 'frost':'frost_crystals', 'arcane':'arcane_threads', 'physical':'physical_sheen'}
def sha(path): return hashlib.sha256(path.read_bytes()).hexdigest()
def record(path, source, purpose, **extra):
    im = Image.open(path)
    return dict(path=str(path.relative_to(ROOT)), source=source, sha256=sha(path),
                bytes=path.stat().st_size, width=im.width, height=im.height,
                origin='top-left', purpose=purpose, **extra)
def write_tga(im, path):
    # Write type-2 RGBA32 explicitly: row-major BGRA pixels, top-left origin.
    import struct
    path.parent.mkdir(parents=True, exist_ok=True)
    header = struct.pack('<BBBHHBHHHHBB', 0, 0, 2, 0, 0, 0, 0, 0, im.width, im.height, 32, 0x28)
    path.write_bytes(header + im.convert('RGBA').tobytes('raw', 'BGRA'))
    assert Image.open(path).convert('RGBA').tobytes() == im.convert('RGBA').tobytes()

def mask(name): return Image.open(KIT / f'art/runtime/fx/{name}.tga').convert('RGBA')
def overlay(base, name, opacity):
    layer = mask(name)
    layer.putalpha(layer.getchannel('A').point(lambda a: round(a * opacity)))
    return Image.alpha_composite(base, layer)

manifest = json.loads(MANIFEST.read_text())
ARCHIVED = {'base_gradient', 'soft_gradient', 'sparse_motes'}
# Keep original 13 records and bytes intact; replace only additions on repeat generation.
manifest['files'] = [r for r in manifest['files'] if '/fx/' not in r['path'] and '/flipbook/' not in r['path'] and '/derived/' not in r['path']]
for family in ('fx', 'flipbook'):
    for source in sorted((KIT / 'art/runtime' / family).glob('*.tga')):
        path = DEST / family / source.name; path.parent.mkdir(parents=True, exist_ok=True)
        if source.stem in ARCHIVED:  # composition sources only, never shipped
            continue
        shutil.copyfile(source, path)
        manifest['files'].append(record(path, str(source.relative_to(KIT)), 'Preview-only clipped decorative layer; original owner-supplied bytes'))
# Neutral material from the original Minimal fill; it contains no school-specific threads.
material = Image.open(KIT / 'art/runtime/fill/minimal.tga').convert('RGBA')
rgb = material.convert('RGB').point(lambda c: round(c * .24))
base = rgb.convert('RGBA')
base = overlay(base, 'soft_gradient', .22)
base = overlay(base, 'base_gradient', .72)
for theme, wisp in THEMES.items():
    for bits in range(8):
        if not bits & 2 and theme != next(iter(THEMES)):  # identical for every theme; Effects.lua uses shadow
            continue
        im = base.copy()
        sources = ['art/runtime/fill/minimal.tga', 'art/runtime/fx/soft_gradient.tga', 'art/runtime/fx/base_gradient.tga']
        if bits & 1:
            im = overlay(im, 'edge_line', .65)
            im = overlay(im, 'edge_shimmer', .24)
            sources.extend(['art/runtime/fx/edge_line.tga', 'art/runtime/fx/edge_shimmer.tga'])
        if bits & 2:
            im = overlay(im, wisp, .48)
            sources.append(f'art/runtime/fx/{wisp}.tga')
        if bits & 4:
            im = overlay(im, 'sparse_motes', .24)
            sources.append('art/runtime/fx/sparse_motes.tga')
        path = DEST / 'derived' / f'{theme}_{bits}.tga'
        write_tga(im, path)
        manifest['files'].append(record(path, None, 'Opaque precomposed fill; engine clips all artwork',
            recipe='minimal RGB*0.24; BLEND soft_gradient*0.22, base_gradient*0.72; bits edge_line*0.65+edge_shimmer*0.24 / theme*0.48 / sparse_motes*0.24',
            components=bits, theme=theme, sources=[dict(path=s, sha256=sha(KIT/s)) for s in sources]))
manifest['version'] = 2
manifest['policy'] = 'Original 13 fills/tracks retained; all 13 FX and 2 flipbooks copied byte-for-byte. 32 opaque derived fills use original Minimal material + gradient masks + a bounded 3-bit component set. No reference image pixels, icons, fonts or external addon code.'
manifest['nativeValidation'] = 'Precomposed fill clipping is the StatusBar path; actual Forever texture loading, zero-fill, tint and UI-scale appearance pending client probe. Animated overlays are preview-only.'
MANIFEST.write_text(json.dumps(manifest, indent=2) + '\n')
print(f'{len(manifest["files"])} media files, {sum(r["bytes"] for r in manifest["files"])} bytes')
