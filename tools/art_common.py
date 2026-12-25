#!/usr/bin/env python3
"""Small image helpers shared by the art tools: fitting, checkerboard removal, PNG and TGA writing."""
import os
import struct
import sys
import zlib

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_map_tool_icons import read_png, content_box, resample  # noqa: E402
from make_training_art import bleed  # noqa: E402

NEUTRAL_SPREAD = 7      # max(r, g, b) - min(r, g, b) at most
NEUTRAL_MIN = 205       # and every channel at least this
RIM_REACH = 3           # pixels from the background that can be a soft rim
MIN_CONTRAST = 28       # a rim pixel closer to the checker grey than this to the picture's own edge colour stays opaque


def is_checker(row, x):
    r, g, b = row[x * 4], row[x * 4 + 1], row[x * 4 + 2]
    hi, lo = max(r, g, b), min(r, g, b)
    return hi - lo <= NEUTRAL_SPREAD and lo >= NEUTRAL_MIN


def remove_checkerboard(w, h, pixels):
    """Alpha for an opaque picture on a painted checkerboard. Returns (rows of RGBA, background pixel count, rim count)."""
    bg = [bytearray(w) for _ in range(h)]
    stack = []
    for x in range(w):
        for y in (0, h - 1):
            if is_checker(pixels[y], x) and not bg[y][x]:
                bg[y][x] = 1
                stack.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if is_checker(pixels[y], x) and not bg[y][x]:
                bg[y][x] = 1
                stack.append((x, y))
    while stack:
        x, y = stack.pop()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < w and 0 <= ny < h and not bg[ny][nx] and is_checker(pixels[ny], nx):
                bg[ny][nx] = 1
                stack.append((nx, ny))
    # distance (in steps) of every picture pixel from the background, out to RIM_REACH
    dist = [bytearray([255]) * w for _ in range(h)]
    frontier = []
    for y in range(h):
        for x in range(w):
            if bg[y][x]:
                dist[y][x] = 0
                frontier.append((x, y))
    for step in range(1, RIM_REACH + 1):
        nxt = []
        for x, y in frontier:
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and dist[ny][nx] == 255:
                    dist[ny][nx] = step
                    nxt.append((nx, ny))
        frontier = nxt
    out = [bytearray(w * 4) for _ in range(h)]
    rim = 0
    nbg = 0
    for y in range(h):
        src, dst = pixels[y], out[y]
        for x in range(w):
            i = x * 4
            if bg[y][x]:
                nbg += 1
                continue   # alpha 0
            d = dist[y][x]
            r, g, b = src[i], src[i + 1], src[i + 2]
            a = 255
            if d <= RIM_REACH:
                # the checker grey beside it, and the picture's own colour just inside
                grey_sum = grey_n = inner_n = 0
                inner = [0, 0, 0]
                for dy in range(-RIM_REACH - 1, RIM_REACH + 2):
                    ny = y + dy
                    if not 0 <= ny < h:
                        continue
                    for dx in range(-RIM_REACH - 1, RIM_REACH + 2):
                        nx = x + dx
                        if not 0 <= nx < w:
                            continue
                        if bg[ny][nx]:
                            grey_sum += pixels[ny][nx * 4]
                            grey_n += 1
                        elif dist[ny][nx] > RIM_REACH:
                            for c in range(3):
                                inner[c] += pixels[ny][nx * 4 + c]
                            inner_n += 1
                if grey_n and inner_n:
                    grey = grey_sum / float(grey_n)
                    v = [inner[c] / float(inner_n) - grey for c in range(3)]
                    den = v[0] * v[0] + v[1] * v[1] + v[2] * v[2]
                    if den >= MIN_CONTRAST * MIN_CONTRAST:
                        t = ((r - grey) * v[0] + (g - grey) * v[1] + (b - grey) * v[2]) / den
                        a = int(round(max(0.0, min(1.0, t)) * 255))
                        if a < 255:
                            rim += 1
                            if a > 0:
                                # the colour with the grey taken out
                                k = a / 255.0
                                r = int(round(max(0, min(255, (r - (1 - k) * grey) / k))))
                                g = int(round(max(0, min(255, (g - (1 - k) * grey) / k))))
                                b = int(round(max(0, min(255, (b - (1 - k) * grey) / k))))
            dst[i], dst[i + 1], dst[i + 2], dst[i + 3] = r, g, b, a
    return out, nbg, rim


def fit(pixels, w, h, box, cw, ch, margin):
    """The box's pixels, scaled uniformly to fit cw x ch with a margin, centred. Returns the canvas rows."""
    bw, bh = box[2] - box[0], box[3] - box[1]
    scale = min((cw - 2 * margin) / float(bw), (ch - 2 * margin) / float(bh))
    ow, oh = max(1, int(round(bw * scale))), max(1, int(round(bh * scale)))
    body = resample(pixels, box, ow, oh)
    canvas = [bytearray(cw * 4) for _ in range(ch)]
    ox, oy = (cw - ow) // 2, (ch - oh) // 2
    for y in range(oh):
        canvas[oy + y][ox * 4:(ox + ow) * 4] = body[y]
    bleed(canvas, cw, ch)
    return canvas, (ow, oh)


def row_runs(w, h, pixels, floor=8):
    """Runs of rows that hold any alpha above the floor (the bands a sheet's pictures sit in)."""
    runs, start = [], None
    for y in range(h):
        row = pixels[y]
        has = any(row[x * 4 + 3] > floor for x in range(w))
        if has and start is None:
            start = y
        if not has and start is not None:
            runs.append((start, y))
            start = None
    if start is not None:
        runs.append((start, h))
    return [r for r in runs if r[1] - r[0] >= 40]


def solid_interior(rows):
    """Painted pixels a hair under opaque (alpha 240+) become opaque; the soft rim below that is left as it is."""
    for row in rows:
        for x in range(len(row) // 4):
            if row[x * 4 + 3] >= ICON_OPAQUE:
                row[x * 4 + 3] = 255


def column_runs(w, h, pixels, floor=8):
    cols = [0] * w
    for y in range(h):
        row = pixels[y]
        for x in range(w):
            if row[x * 4 + 3] > floor:
                cols[x] += 1
    runs, start = [], None
    for x in range(w):
        if cols[x] and start is None:
            start = x
        if not cols[x] and start is not None:
            runs.append((start, x))
            start = None
    if start is not None:
        runs.append((start, w))
    # a stray run of a few columns is not a picture
    return [r for r in runs if r[1] - r[0] >= 40]


def write_tga(path, canvas, cw, ch):
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, cw, ch, 32, 8)
    with open(path, "wb") as f:
        f.write(header)
        for row in reversed(canvas):
            out = bytearray(cw * 4)
            for x in range(cw):
                r, g, b, a = row[x * 4:x * 4 + 4]
                out[x * 4:x * 4 + 4] = bytes((b, g, r, a))
            f.write(out)


def write_png(path, w, h, rows):
    def chunk(kind, data):
        body = kind + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xffffffff)
    raw = b"".join(b"\x00" + bytes(r) for r in rows)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def over(rows, color):
    """The rows composited over a flat colour (to look at a rim)."""
    out = []
    for row in rows:
        line = bytearray(len(row))
        for x in range(len(row) // 4):
            a = row[x * 4 + 3] / 255.0
            for c in range(3):
                line[x * 4 + c] = int(round(row[x * 4 + c] * a + color[c] * (1 - a)))
            line[x * 4 + 3] = 255
        out.append(line)
    return out
