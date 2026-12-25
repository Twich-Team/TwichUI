#!/usr/bin/env bash
# Turns the layouts released in Layout Studio into !!!TwichUI/unlock/Shipped.lua.
# Usage: tools/ship-layouts.sh [path/to/SavedVariables/!!!TwichUI.lua]
# Without a path it takes the newest one under the WoW Forever folder ($WOW_FOREVER_DIR to override).
# Type /reload (or log out) in game first: that is when the game writes the file.
set -euo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
saved="${1:-}"
if [ -z "$saved" ]; then
  wow="${WOW_FOREVER_DIR:-/mnt/c/Program Files (x86)/World of Warcraft/_forever_}"
  for f in "$wow"/WTF/Account/*/SavedVariables/'!!!TwichUI.lua'; do
    [ -f "$f" ] && { [ -z "$saved" ] || [ "$f" -nt "$saved" ]; } && saved="$f"
  done
fi
[ -f "$saved" ] || { echo "ship-layouts: no saved TwichUI settings found. Pass the path to SavedVariables/!!!TwichUI.lua." >&2; exit 1; }
exec lua5.1 "$repo/tools/ship_layouts.lua" "$saved" "$repo/!!!TwichUI/unlock/Shipped.lua"
