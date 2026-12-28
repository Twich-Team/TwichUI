#!/usr/bin/env python3
"""Compare the native edge sweep against its clean gameplay reference."""

import argparse
from pathlib import Path

from PIL import Image


def capture(directory, pose):
    matches = list(directory.glob(f"*-{pose}.*"))
    if len(matches) != 1:
        raise ValueError(f"Expected one native image for {pose}")
    with Image.open(matches[0]) as source:
        return source.convert("RGB"), source.format


def rows(image, reference, x, width, edge, start, stop, threshold=14):
    def y_at(distance):
        return distance if edge == "top" else image.height - distance - 1

    def coverage(distance):
        y = y_at(distance)
        return sum(max(abs(a - b) for a, b in zip(image.getpixel((column, y)), reference.getpixel((column, y)))) >= threshold
                   for column in range(x, x + width)) / width

    return [coverage(distance) for distance in range(start, stop)]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("run", type=Path, help="verified edge capture directory")
    parser.add_argument("output", type=Path, help="separate directory for magnified crops and pixel report")
    args = parser.parse_args()
    native = args.run / "Native screenshots"
    reference, reference_format = capture(native, "edge-background")
    args.output.mkdir(parents=True, exist_ok=True)
    report = ["# Data Bar edge pixels", "", "Row zero is the outside row of the native screen.", "",
              "| Capture | Rail sample | First changed row | Row zero coverage | Background noise | Confidence |",
              "|---|---|---:|---:|---:|---|"]
    for edge in ("top", "bottom"):
        for pose in (f"owner-edge-{edge}", f"designer-dock-{edge}"):
            if pose.startswith("owner") and not list(native.glob(f"*-{pose}.*")):
                continue
            image, image_format = capture(native, pose)
            if image.size != reference.size:
                raise ValueError(f"{pose} and the reference have different resolutions")
            for label, fraction in (("outer left", .1), ("left wing", .28), ("centerpiece", .5),
                                    ("right wing", .72), ("outer right", .9)):
                width, depth = 64, 14
                x = round(image.width * fraction) - width // 2
                coverage = rows(image, reference, x, width, edge, 0, depth)
                noise = max(rows(image, reference, x, width, edge, 72, 80))
                first = next((index for index, fraction in enumerate(coverage) if fraction >= .6), "none")
                confidence = "moving background" if noise >= .2 else (
                    "lossy source" if "JPEG" in (image_format, reference_format) else "lossless comparison")
                report.append(f"| {pose} | {label} | {first} | {coverage[0]:.0%} | {noise:.0%} | {confidence} |")
                y = 0 if edge == "top" else image.height - depth
                sample = image.crop((x, y, x + width, y + depth))
                name = label.replace(" ", "-")
                sample.resize((width * 6, depth * 6), Image.Resampling.NEAREST).save(args.output / f"{pose}-{name}.png")
    report.extend(("", "The comparison needs a static scene. Existing interface elements can cover part of a rail. "
                   "JPEG can spread the rim's color into a neighboring row. "
                   "Use the lossless originals and the crops to verify contact. No source image is modified."))
    (args.output / "Edge pixel report.md").write_text("\n".join(report) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
