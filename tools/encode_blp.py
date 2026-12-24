#!/usr/bin/env python3
"""Encode artwork as a BLP2 (DXT1 when opaque, DXT5 with transparency), the game's own compressed texture format.

    python3 tools/encode_blp.py SOURCE OUTPUT.blp [--used WIDTH HEIGHT]

--used names the drawn top-left area of a padded texture: the unused padding is filled from the edge pixels, so
block compression and filtering cannot pull padding colour into the picture. No mipmaps, matching the TGA
files this replaces. Needs g++, libsquish-dev and Pillow.
"""
import argparse, ctypes, os, struct, subprocess, tempfile
from PIL import Image

HEADER = 4 + 4 + 4 + 8 + 64 + 64 + 1024


def library(folder):
    shim = os.path.join(os.path.dirname(os.path.abspath(__file__)), "blp", "squish_shim.cpp")
    path = os.path.join(folder, "squish_shim.so")
    subprocess.run(["g++", "-O2", "-shared", "-fPIC", shim, "-o", path, "-lsquish"], check=True)
    lib = ctypes.CDLL(path)
    for call in (lib.compress_dxt1, lib.compress_dxt5):
        call.argtypes = [ctypes.c_char_p, ctypes.c_int, ctypes.c_int, ctypes.c_char_p]
    return lib


def extend(image, used):
    width, height = image.size
    w, h = used
    out = image.crop((0, 0, width, height))
    if w < width:
        out.paste(out.crop((w - 1, 0, w, h)).resize((width - w, h)), (w, 0))
    if h < height:
        out.paste(out.crop((0, h - 1, width, h)).resize((width, height - h)), (0, h))
    return out


def encode(lib, source, output, used=None):
    image = Image.open(source)
    alpha = "A" in image.getbands() and image.getchannel("A").getextrema()[0] < 255
    image = image.convert("RGBA")
    width, height = image.size
    if width & (width - 1) or height & (height - 1) or min(width, height) < 4:
        raise SystemExit(f"{source}: {width}x{height} is not a power of two")
    if used:
        image = extend(image, used)
    blocks = ctypes.create_string_buffer(width * height if alpha else width * height // 2)
    (lib.compress_dxt5 if alpha else lib.compress_dxt1)(image.tobytes(), width, height, blocks)
    # type 1 (direct), encoding 2 (DXT), alpha depth, alpha type (0 DXT1, 7 DXT5), no mipmaps
    head = struct.pack("<4sIBBBBII", b"BLP2", 1, 2, 8 if alpha else 0, 7 if alpha else 0, 0, width, height)
    head += struct.pack("<16I", HEADER, *[0] * 15) + struct.pack("<16I", len(blocks.raw), *[0] * 15) + bytes(1024)
    with open(output, "wb") as handle:
        handle.write(head + blocks.raw)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source")
    parser.add_argument("output")
    parser.add_argument("--used", nargs=2, type=int, metavar=("WIDTH", "HEIGHT"))
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as folder:
        encode(library(folder), args.source, args.output, args.used)


if __name__ == "__main__":
    main()
