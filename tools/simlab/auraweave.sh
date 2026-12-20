#!/usr/bin/env bash
# Existing read-only simulator installation; synthetic Studio construction only.
set -euo pipefail
# Orthogonal catalog: all inspectors plus representative size/look/group/motion
# combinations. Explicit arguments keep iteration focused; --list does not stage.
catalog=(home design auras auras-hidden position profiles transport
    design-background design-fill design-icon design-name design-duration
    design-stacks design-border design-motion
    narrow-fill narrow-duration narrow-position
    preset-static preset-minimal preset-bronze
    scope-helpful scope-harmful
    motion-static motion-subtle motion-enhanced reduced reduced-global playback)
if [ "${1:-}" = --list ]; then printf '%s\n' "${catalog[@]}"; exit 0; fi
poses=("$@")
[ "${#poses[@]}" -gt 0 ] || poses=("${catalog[@]}")
for pose in "${poses[@]}"; do
    case "$pose" in
        home|design|auras|auras-hidden|position|profiles|transport|design-bars|design-background|design-fill|design-icon|design-name|design-duration|design-stacks|design-border|design-motion|narrow-fill|narrow-duration|narrow-position|narrow-profiles|preset-living|preset-static|preset-minimal|preset-bronze|scope-helpful|scope-harmful|motion-static|motion-subtle|motion-enhanced|reduced|reduced-global|playback) ;;
        *) echo "unknown Auraweave pose: $pose" >&2; exit 2 ;;
    esac
done
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
RUN="${SIMLAB_RUN:-$LAB/artifacts/auraweave-$(date +%Y%m%d-%H%M%S)}"
mkdir -p "$RUN"
export SIMLAB_ASSETS="${SIMLAB_ASSETS:-1}"
export SIMLAB_FORWARD="WOW_SIM_SOFTWARE_RENDER=1 WOW_SIM_NO_PARTY=1"
simlab_stage
echo "artifacts: $RUN"
for pose in "${poses[@]}"; do
    { printf 'SIMLAB_PARAMS = { pose = "%s" }\n' "$pose"; cat "$SIMLAB_DIR/scenarios/lib.lua" "$SIMLAB_DIR/scenarios/auraweave.lua"; } > "$LAB/fixtures/auraweave-$pose.lua"
    timeout 280 "$SIMLAB_DIR/sim.sh" --no-saved-vars --addons-path "$ROOT" --exec-lua "@$LAB/fixtures/auraweave-$pose.lua" \
        screenshot --png -o "$RUN/$pose.png" --width 1600 --height 1200 \
        > "$RUN/$pose.stdout" 2> "$RUN/$pose.stderr"
    python3 -B - "$RUN" "$pose" "$SIMLAB_DIR" <<'PY'
import re, sys
from pathlib import Path
sys.path.insert(0, sys.argv[3])
import known_failures as kf
from verdict import read_rgba
run, pose = Path(sys.argv[1]), sys.argv[2]
text = '\n'.join((run / (pose + '.' + ext)).read_text(errors='replace') for ext in ('stdout', 'stderr'))
errors = kf.classify(text, allow=('voice-settings-unsupplied',))
checks = len(re.findall(r'^SIMLAB check PASS ', text, re.M))
good = bool(re.search(r'SIMLAB done .*failed=0 aborted=false stopped=false', text))
good = good and checks >= 12 and not errors['unknown'] and not errors['unexpected']
w, h, _ = read_rgba(run / (pose + '.png'))
good = good and (w, h) == (1600, 1200)
print(pose, 'PASS' if good else 'FAIL', checks, 'synthetic integration checks; structural screenshot only', flush=True)
if not good:
    print('\n'.join(line for line in text.splitlines() if 'FAIL' in line or 'Lua error:' in line))
sys.exit(0 if good else 1)
PY
done
simlab_disclose
echo 'Auraweave: simulated Studio construction only. No engine duration, combat/taint, exact EUI anchoring, game font/texture or packaged-install qualification.'
