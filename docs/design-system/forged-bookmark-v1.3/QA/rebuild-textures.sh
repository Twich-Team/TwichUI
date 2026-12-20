#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p PNG/Controls Textures/Controls
source=Source/forged-bookmark-original.png
# Exact matched bounds from the transparent artwork. Two extra pixels on each
# edge preserve the original soft alpha contour. Both have the same canvas.
magick "$source" -crop 573x797+116+121 +repage -alpha on PNG/Controls/list_marker_outline_master.png
magick "$source" -crop 573x797+807+121 +repage -alpha on PNG/Controls/list_marker_filled_master.png
for state in outline filled; do
  for dim in 16 32 64; do
    case "$dim" in
      16) h=14 ;;
      32) h=28 ;;
      64) h=56 ;;
    esac
    base="list_marker_${state}_${dim}"
    magick "PNG/Controls/list_marker_${state}_master.png" -filter Lanczos -resize "x${h}" -background none -gravity center -extent "${dim}x${dim}" -alpha on -depth 8 PNG32:"PNG/Controls/${base}.png"
    magick "PNG/Controls/${base}.png" -alpha on -depth 8 -type TrueColorAlpha -compress none -define tga:bits-per-pixel=32 TGA:"Textures/Controls/${base}.tga"
  done
done
