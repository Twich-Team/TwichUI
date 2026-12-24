"""Original Settings Center materials: rounded nine-slice surfaces and a tiled grain.
Each surface is 128x128 at 2 px per unit: an 8 px shadow margin around a shape with a 12 px corner radius.
The addon cuts it at 24 px (center/Materials.lua). Run: python3 tools/make_center_materials.py"""
import random
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "TwichUI_Settings/media/center"
S, M, R, K = 128, 8, 12, 4   # canvas, margin, radius, supersample


def mask(inset=0):
    im = Image.new("L", (S * K, S * K), 0)
    a = (M + inset) * K
    ImageDraw.Draw(im).rounded_rectangle((a, a, S * K - a - 1, S * K - a - 1), (R - inset) * K, fill=255)
    return im.resize((S, S), Image.LANCZOS)


def gradient(top, bottom):
    im = Image.new("RGB", (1, S))
    for y in range(S):
        t = min(1, max(0, (y - M) / (S - 2 * M - 1)))
        im.putpixel((0, y), tuple(round(a + (b - a) * t) for a, b in zip(top, bottom)))
    return im.resize((S, S))


def paint(base, color, alpha):
    base.paste(Image.new("RGB", (S, S), color), (0, 0), alpha)


def scaled(im, k):
    return im.point(lambda v: round(v * k))


def surface(name, top, bottom, edge, edge_a=1.0, light=(255, 255, 255), light_a=0.0, shadow=0.0, inner=0.0):
    shape = mask()
    body = gradient(top, bottom)
    if inner:   # recessed: the upper lip shades the floor
        shade = ImageChops.subtract(shape, ImageChops.offset(shape, 0, 6)).filter(ImageFilter.GaussianBlur(3))
        paint(body, (0, 0, 0), scaled(shade, inner))
    ring = ImageChops.subtract(shape, mask(2))
    paint(body, edge, scaled(ring, edge_a))
    if light_a:   # a fine lit line just under the top edge
        lit = ImageChops.subtract(mask(2), ImageChops.offset(mask(2), 0, 2))
        paint(body, light, scaled(lit, light_a))
    out = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    if shadow:
        fall = ImageChops.offset(shape, 0, 3).filter(ImageFilter.GaussianBlur(3))
        out.putalpha(scaled(fall, shadow))
    face = body.convert("RGBA")
    face.putalpha(shape)
    out.alpha_composite(face)
    out.save(OUT / f"{name}.tga", orientation=1)


def rim(name, edge, light_a=.10):
    """A card's rounded rim, laid over its art: the corner notches take the window's tone, the middle is clear."""
    shape = mask()
    square = Image.new("L", (S, S), 0)
    ImageDraw.Draw(square).rectangle((M, M, S - M - 1, S - M - 1), fill=255)
    out = Image.new("RGBA", (S, S), (22, 23, 25, 0))
    out.putalpha(ImageChops.subtract(square, shape))
    for color, alpha in ((edge, ImageChops.subtract(shape, mask(2))),
                         ((255, 244, 220), scaled(ImageChops.subtract(mask(2), ImageChops.offset(mask(2), 0, 2)), light_a))):
        layer = Image.new("RGBA", (S, S), color + (0,))
        layer.putalpha(alpha)
        out.alpha_composite(layer)
    out.save(OUT / f"{name}.tga", orientation=1)


INK = {"windowBackground": (20, 22, 24), "panelBackground": (28, 30, 32), "overlayBackground": (37, 39, 41),
       "inputBackground": (16, 18, 20), "selectionBackground": (41, 59, 70), "hoverBackground": (40, 43, 46)}


def inks():
    """Solid fills and the art shade, baked: files keep their colors, SetColorTexture does not."""
    for name, color in INK.items():
        Image.new("RGBA", (8, 8), color + (255,)).save(OUT / f"ink_{name}.tga", orientation=1)
    shade = Image.new("RGBA", (8, 128))
    for y in range(128):
        for x in range(8):
            shade.putpixel((x, y), (18, 19, 22, round(255 * min(1, y / 120))))
    shade.save(OUT / "shade.tga", orientation=1)


def grain():
    """Soft two-tone speckle, tiled at 1:1; alpha carries the strength."""
    rng = random.Random(25)
    size = 256
    pixels = []
    for _ in range(size * size):   # uniform per pixel: no clumps to read as blotches
        v = rng.randrange(-128, 128)
        pixels.append(((255, 250, 240) if v > 0 else (0, 0, 0)) + (round(abs(v) * (.012 if v > 0 else .05)),))
    im = Image.new("RGBA", (size, size))
    im.putdata(pixels)
    im.save(OUT / "grain.tga", orientation=1)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    surface("selected", (47, 75, 88), (30, 50, 61), (84, 116, 128), .75, (150, 196, 208), .34, shadow=.55)
    surface("button", (45, 47, 51), (30, 32, 35), (94, 84, 66), .62, light_a=.09, shadow=.45)
    surface("primary", (92, 72, 43), (60, 46, 28), (170, 134, 78), .80, (255, 226, 170), .24, shadow=.50)
    surface("field", (13, 14, 16), (19, 20, 23), (92, 82, 64), .60, inner=.55)
    for state, edge, a in (("hover", (140, 124, 92), .80), ("focus", (110, 160, 178), .95), ("invalid", (190, 98, 84), .95)):
        surface("field_" + state, (13, 14, 16), (19, 20, 23), edge, a, inner=.55)
    surface("raised", (34, 36, 40), (27, 29, 32), (84, 78, 66), .42, light_a=.07, shadow=.45)
    surface("recessed", (14, 15, 17), (18, 19, 22), (58, 55, 50), .55, inner=.60)
    rim("rim", (78, 72, 60))
    rim("rim_hover", (156, 128, 84), .18)
    rim("rim_selected", (108, 150, 164), .22)
    grain()
    inks()
    print("wrote", OUT)
