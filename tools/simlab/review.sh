#!/usr/bin/env bash
# Screenshot-driven settings review: renders the Test Lab's capture plan in the simulator, one screen per launch.
# Usage: bash tools/simlab/review.sh [-s 1600x1200] [-u uiscale] [-j 4] [-o dir] [number|id-substring ...]
# -u is UIParent's scale in pixels per unit: the owner's 3440x1440 at 0.64 is 1.2, and 1920x1080 at 0.64 is 0.9.
# No game install is needed: TwichUI's own art is drawn, the game's art and fonts are not. SIMLAB_ASSETS=1 (with
# SIMLAB_WOW) draws the game's art too. SIMLAB_ASSETS=cdn does it with no install (tools/simlab/art.py); fonts stay the game's own either way (docs/simulator-lab.md).
set -euo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
size=1600x1200; jobs=4; uiscale=1; out="$repo/test-output/review"; group=acceptance
while getopts 's:j:o:g:u:' opt; do
  case "$opt" in s) size="$OPTARG" ;; j) jobs="$OPTARG" ;; o) out="$OPTARG" ;; g) group="$OPTARG" ;; u) uiscale="$OPTARG" ;; *) exit 2 ;; esac
done
shift $((OPTIND - 1))
install="$(realpath -e -- "${WOWSIM_INSTALL:-$(dirname "$repo")/wow-ui-sim-lab}")"
state="$repo/test-output/simlab"
[ -d "$state/xdg/cache/wow-ui-sim" ] || { echo 'review: run "bash tools/simlab/run.sh settings overview" once to seed the lab' >&2; exit 2; }
exec 9> "$repo/test-output/simlab.lock"; flock -n 9 || { echo 'review: another simulator run is active' >&2; exit 2; }
export WOWSIM_LAB="$state" SIMLAB_INSTALL="$install" SIMLAB_LOCAL=1
export SIMLAB_ASSETS="${SIMLAB_ASSETS:-0}"   # 1 on a machine with the game install: real art
export SIMLAB_FORWARD="WOW_SIM_SOFTWARE_RENDER=1 WOW_SIM_NO_PARTY=1"
export SIMLAB_EXTRA="TwichUI_TestLab TwichUI_Workshop TwichUI_Fishing"
. "$repo/tools/simlab/lib.sh"
simlab_stage
run="$(mktemp -d "$state/artifacts/review-XXXXXXXX")"; mkdir -p "$out" "$state/fixtures"
export run out size group uiscale
fixture() { { printf 'REVIEW = { group = "%s", scale = %s, %s }\n' "$group" "$uiscale" "$1"; cat "$repo/tools/simlab/scenarios/lib.lua" "$repo/tools/simlab/scenarios/review.lua"; } > "$state/fixtures/$2.lua"; }
fixture 'list = true' review-list
timeout 280 "$repo/tools/simlab/sim.sh" --no-saved-vars --addons-path "$ROOT" --exec-lua "@$state/fixtures/review-list.lua" \
  screenshot --png -o "$run/list.png" --width 800 --height 600 > "$run/list.log" 2>&1
sed -n 's/^.*REVIEW pose \([0-9]*\) \([^ ]*\) .*/\1 \2/p' "$run/list.log" | awk '!seen[$1]++' > "$run/plan.txt"
[ -s "$run/plan.txt" ] || { echo "review: no poses; see $run/list.log" >&2; exit 1; }
[ "$#" -gt 0 ] || rm -f "$out"/[0-9][0-9][0-9]-*.png   # a full run replaces the last one
cp "$run/plan.txt" "$out/plan.txt"
if [ "$#" -gt 0 ]; then
  : > "$run/chosen.txt"
  for want in "$@"; do awk -v w="$want" '$1==w || (w !~ /^[0-9]+$/ && index($2,w))' "$run/plan.txt" >> "$run/chosen.txt"; done
else cp "$run/plan.txt" "$run/chosen.txt"; fi
render() {
  n="$1"; id="$2"; name="$(printf '%03d-%s' "$n" "${id#settings-}")"
  fixture "index = $n" "review-$n"
  timeout 280 "$repo/tools/simlab/sim.sh" --no-saved-vars --addons-path "$ROOT" --exec-lua "@$state/fixtures/review-$n.lua" \
    screenshot --png -o "$run/$name.png" --width "${size%x*}" --height "${size#*x}" > "$run/$name.log" 2>&1 || true
  [ -f "$run/$name.png" ] && cp "$run/$name.png" "$out/$name.png"
  grep -ho 'REVIEW \(fail\|pending\|error\) .*' "$run/$name.log" | sed "s/^/$name /" | sort -u || true
}
export -f render fixture; export repo state run ROOT
render_chosen() { xargs -a "$run/chosen.txt" -n 2 -P "$jobs" bash -c 'render "$@"' _; }
fetch_art() { local status=0; python3 -B "$repo/tools/simlab/art.py" "$state" "$run" || status=$?; [ "$status" = 10 ] || [ "$status" = 0 ] || exit "$status"; return "$status"; }
if [ "$SIMLAB_ASSETS" = cdn ]; then
  fetch_art || true                    # the listfile, on a first run
  for pass in 1 2 3; do                # a pass can name files the one before could not reach
    render_chosen
    fetch_art && break
  done
else
  render_chosen
fi
echo "review: $(wc -l < "$run/chosen.txt") screens in $out"
