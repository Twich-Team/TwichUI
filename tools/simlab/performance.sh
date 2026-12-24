#!/usr/bin/env bash
# Screenshots of the Performance tab with made-up recordings (scenarios/performance.lua).
# Usage: bash tools/simlab/performance.sh [-u] case:view ...    -u: ultrawide (3440x1440) instead of 1080p
#   case: empty recording short long leak slow     view: record findings charts charts-2 help export brief
# Seed the lab once first: bash tools/simlab/run.sh settings overview. Output: test-output/simlab/artifacts/performance/.
set -euo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
size=1920x1080; scale=0.9; tag=1080
if [ "${1:-}" = "-u" ]; then size=3440x1440; scale=1.2; tag=uw; shift; fi
install="$(realpath -e -- "${WOWSIM_INSTALL:-$(dirname "$repo")/wow-ui-sim-lab}")"
state="$repo/test-output/simlab"; out="$state/artifacts/performance"
export WOWSIM_LAB="$state" SIMLAB_INSTALL="$install" SIMLAB_LOCAL=1
export SIMLAB_FORWARD="WOW_SIM_SOFTWARE_RENDER=1 WOW_SIM_NO_PARTY=1"
export SIMLAB_EXTRA="TwichUI_TestLab TwichUI_Workshop TwichUI_Fishing TwichUI_Diagnostics"
. "$repo/tools/simlab/lib.sh"
simlab_stage
mkdir -p "$state/fixtures" "$out"
for pair in "$@"; do
  case="${pair%%:*}"; view="${pair#*:}"; name="$tag-$case-$view"
  s=$scale; case "$view" in charts*) [ "$tag" = 1080 ] && s=1;; esac   # the lab draws chart lines right only at scale 1
  { echo "CASE='$case'; VIEW='$view'; SCALE=$s"; cat "$repo/tools/simlab/scenarios/lib.lua" "$repo/tools/simlab/scenarios/performance.lua"; } > "$state/fixtures/$name.lua"
  timeout 280 "$repo/tools/simlab/sim.sh" --no-saved-vars --addons-path "$ROOT" --exec-lua "@$state/fixtures/$name.lua" \
    screenshot --png -o "$out/$name.png" --width "${size%x*}" --height "${size#*x}" > "$out/$name.log" 2>&1 || true
  grep -a "PERF " "$out/$name.log" | head -10 || true
  [ -s "$out/$name.png" ] && echo "$out/$name.png" || echo "FAILED $name"
done
