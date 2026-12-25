#!/usr/bin/env bash
# Renders views of the Developer Lab in the simulator: bash tools/simlab/devlab.sh [-s 1920x1080] [-u 0.9] [-o dir] view ...
# A view is name:tab[:scenario[:seconds]], for example jump:scenarios:echoes.lifecycle:7. Seed the lab first
# (bash tools/simlab/run.sh settings overview).
set -euo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
size=1920x1080; uiscale=0.9; out="$repo/test-output/devlab"
while getopts 's:u:o:' opt; do
  case "$opt" in s) size="$OPTARG" ;; u) uiscale="$OPTARG" ;; o) out="$OPTARG" ;; *) exit 2 ;; esac
done
shift $((OPTIND - 1))
install="$(realpath -e -- "${WOWSIM_INSTALL:-$(dirname "$repo")/wow-ui-sim-lab}")"
state="$repo/test-output/simlab"
[ -d "$state/xdg/cache/wow-ui-sim" ] || { echo 'devlab: seed the lab first (tools/simlab/run.sh settings overview)' >&2; exit 2; }
exec 9> "$repo/test-output/simlab.lock"; flock -n 9 || { echo 'devlab: another simulator run is active' >&2; exit 2; }
export WOWSIM_LAB="$state" SIMLAB_INSTALL="$install" SIMLAB_LOCAL=1
export SIMLAB_FORWARD="WOW_SIM_SOFTWARE_RENDER=1 WOW_SIM_NO_PARTY=1"
export SIMLAB_EXTRA="TwichUI_DeveloperLab TwichUI_Diagnostics ${DEVLAB_EXTRA:-}"
. "$repo/tools/simlab/lib.sh"
simlab_stage
run="$(mktemp -d "$state/artifacts/devlab-XXXXXXXX")"; mkdir -p "$out" "$state/fixtures"
for view in "$@"; do
  IFS=: read -r name tab scenario at <<< "$view"
  {
    printf 'DEVLAB = { tab = "%s", scale = %s' "${tab:-scenarios}" "$uiscale"
    [ -z "${scenario:-}" ] || printf ', scenario = "%s"' "$scenario"
    [ -z "${at:-}" ] || printf ', at = %s' "$at"
    [ -z "${DEVLAB_RUN:-}" ] || printf ', run = [==[%s]==]' "$DEVLAB_RUN"
    printf ' }\n'
    cat "$repo/tools/simlab/scenarios/lib.lua" "$repo/tools/simlab/scenarios/devlab.lua"
  } > "$state/fixtures/devlab-$name.lua"
  timeout 280 "$repo/tools/simlab/sim.sh" --no-saved-vars --addons-path "$ROOT" --exec-lua "@$state/fixtures/devlab-$name.lua" \
    screenshot --png -o "$run/$name.png" --width "${size%x*}" --height "${size#*x}" > "$run/$name.log" 2>&1 || true
  [ -f "$run/$name.png" ] && cp "$run/$name.png" "$out/$name.png" || echo "$name: no picture ($run/$name.log)"
  grep -ho 'DEVLAB .*' "$run/$name.log" | sort -u | sed "s/^/$name: /" || true
done
