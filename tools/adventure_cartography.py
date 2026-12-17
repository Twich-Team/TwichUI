#!/usr/bin/env python3
"""Constrain ImageGen paint to a build-pinned interior chart's pixel geometry."""
import argparse
import hashlib
import json
from pathlib import Path

from PIL import Image, ImageChops, ImageFilter, ImageOps, ImageStat


def next_power_of_two(number):
    return 1 << (number - 1).bit_length()


def write_runtime(image, output):
    """Pack registered RGB pixels like the existing native Adventure backdrop."""
    size = tuple(next_power_of_two(n) for n in image.size)
    if max(size) > 2048:
        raise ValueError("Atlas runtime textures are limited to 2048 pixels per axis")
    padded = Image.new("RGB", size)
    padded.paste(image.convert("RGB"), (0, 0))
    output.parent.mkdir(parents=True, exist_ok=True)
    padded.save(output, format="TGA")
    return size


def terrain_masks(reference):
    hue, saturation, value = reference.convert("HSV").split()
    water = ImageChops.multiply(hue.point(lambda h: 110 <= h <= 163 and 255),
                                saturation.point(lambda s: s > 96 and 255))
    moss = ImageChops.multiply(hue.point(lambda h: 48 <= h <= 108 and 255),
                               saturation.point(lambda s: s > 68 and 255))
    return water, moss, value


def chart(reference, painting, paper_painting, paper_box):
    size = reference.size
    ink = reference.getchannel("A")
    if not 0 < ink.histogram()[255] / (size[0] * size[1]) < .95:
        raise ValueError("A chart needs a reviewed footprint mask")
    painting = painting.convert("RGB")
    paper = paper_painting.convert("RGB")
    paper = paper.crop(tuple(round(q * d) for q, d in zip(paper_box, paper.size * 2)))
    if min(paper.size) < 16:
        raise ValueError("The unmarked paper swatch is too small")
    paper = Image.blend(ImageOps.fit(paper, size, Image.Resampling.BICUBIC), Image.new("RGB", size, "#dec090"), .38)
    paint = painting.resize(size, Image.Resampling.LANCZOS)
    water, moss, value = terrain_masks(reference)
    stone = ImageOps.colorize(value, "#422817", "#ead09d")
    # Paint contributes local hatching. The source controls broad terrain values,
    # water and portals, so unregistered model lines cannot determine walkability.
    luminance = ImageOps.grayscale(paint)
    strokes = ImageChops.subtract(luminance, luminance.filter(ImageFilter.GaussianBlur(3)), offset=128)
    dry = Image.blend(stone, paint, .42)
    dry = ImageChops.add(dry, Image.merge("RGB", (strokes,) * 3), offset=-128)
    shallows = Image.blend(ImageOps.colorize(value, "#1e5855", "#79bbb1"), paint, .20)
    green = ImageOps.colorize(value, "#444821", "#b2a768")
    ground = Image.composite(green, dry, moss.filter(ImageFilter.GaussianBlur(.5)))
    ground = Image.composite(shallows, ground, water.filter(ImageFilter.GaussianBlur(.4)))
    # Put every visible wall stroke on the verified footprint. Areas outside
    # this mask, including holes and disjoint floors, remain blank parchment.
    inside = ink.filter(ImageFilter.MinFilter(5))
    contour = ImageChops.subtract(ink, inside)
    ground = Image.composite(Image.new("RGB", size, "#53351d"), ground, contour)
    result = Image.composite(ground, paper, ink)
    if ImageChops.multiply(ImageChops.difference(result, paper).convert("L"), ink.point(lambda x: x == 0 and 255)).getbbox():
        raise ValueError("Cartography ink escaped the reviewed footprint")
    return result, ink, water


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("reference", type=Path, nargs="?", help="RGBA source already registered to the runtime floor canvas")
    parser.add_argument("painting", type=Path, nargs="?", help="ImageGen concept in the same orientation as the floor")
    parser.add_argument("output", type=Path, nargs="?", help="runtime TGA")
    parser.add_argument("--review", type=Path, help="high-resolution review PNG")
    parser.add_argument("--pack-runtime", type=Path, nargs=2, metavar=("REGISTERED_ART", "TGA"),
                        help="pack existing registered pixels without repainting or realigning")
    parser.add_argument("--paper-source", type=Path, default=Path(__file__).resolve().parents[1]
                        / "assets/adventure-center/cartography/wailing-caverns-source.png",
                        help="ImageGen sheet containing the reviewed unmarked parchment swatch")
    parser.add_argument("--paper", type=float, nargs=4, default=(.58, .03, .95, .22), help="unmarked parchment swatch")
    args = parser.parse_args()
    if args.pack_runtime:
        if any((args.reference, args.painting, args.output, args.review)):
            parser.error("pack-runtime takes only a registered image and output path")
        source, output = args.pack_runtime
        with Image.open(source) as registered:
            pixels = registered.convert("RGB")
        write_runtime(pixels, output)
        return
    if not all((args.reference, args.painting, args.output, args.review)):
        parser.error("supply reference, painting, output, and --review, or use --pack-runtime")
    reference = Image.open(args.reference).convert("RGBA")
    result, mask, water = chart(reference, Image.open(args.painting), Image.open(args.paper_source), args.paper)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.review.parent.mkdir(parents=True, exist_ok=True)
    result.save(args.review)
    texture_size = write_runtime(result, args.output)
    print(json.dumps(dict(source=args.reference.name, source_sha256=digest(args.reference),
                          painting=args.painting.name, painting_sha256=digest(args.painting),
                          paper_source_sha256=digest(args.paper_source), paper_swatch=args.paper,
                          runtime=args.output.name, runtime_sha256=digest(args.output),
                          canvas=list(result.size), texture=list(texture_size),
                          footprint=mask.getbbox(), coverage=round(ImageStat.Stat(mask).mean[0] / 255, 5),
                          water_coverage=round(ImageStat.Stat(ImageChops.multiply(mask, water)).mean[0] / 255, 5),
                          ink_outside_footprint=0)))


if __name__ == "__main__":
    main()
