#!/usr/bin/env bash
# TwichUI's own action bars in the simulator (docs/simulator-lab.md, docs/action-bars.md): the real secure buttons,
# state driver and handover over the simulator's sample character, plus a screenshot per view. Run with bash.
#
#   bash tools/simlab/actionbars.sh [default|states|play|back|unlock|owner|settings|design|perf ...]     (default: the first four)
#
# SIMLAB_WIDTH and SIMLAB_HEIGHT change the screen (1920 x 1080).
# scenarios/actionbars.lua says what is real. Not the real client, real input, or proof about combat or taint.
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
RUN="${SIMLAB_RUN:-$LAB/artifacts/actionbars-$(date +%Y%m%d-%H%M%S)}"
mkdir -p "$RUN"
export SIMLAB_FORWARD="WOW_SIM_SOFTWARE_RENDER=1 WOW_SIM_NO_PARTY=1"
if [ "$#" -eq 0 ]; then set -- play back unlock owner; fi
simlab_art_default   # once, before the views run side by side
simlab_stage
for view in "$@"; do
    { printf 'SIMLAB_PARAMS = { view = "%s" }\n' "$view"; cat "$SIMLAB_DIR/scenarios/lib.lua" "$SIMLAB_DIR/scenarios/actionbars.lua"; } > "$LAB/fixtures/actionbars-$view.lua"
    timeout 280 "$SIMLAB_DIR/sim.sh" --no-saved-vars --addons-path "$ROOT" --exec-lua "@$LAB/fixtures/actionbars-$view.lua" \
        screenshot --png -o "$RUN/$view.png" --width "${SIMLAB_WIDTH:-1920}" --height "${SIMLAB_HEIGHT:-1080}" \
        > "$RUN/$view.stdout" 2> "$RUN/$view.stderr" || true &
done
wait
echo "artifacts: $RUN"
simlab_disclose
python3 -B - "$RUN" "$SIMLAB_DIR" "$@" <<'PY'
import sys, re
from pathlib import Path
sys.path.insert(0, sys.argv[2])
import known_failures as kf
run = Path(sys.argv[1]); failed = False
for name in sys.argv[3:]:
    text = '\n'.join((run / (name + '.' + s)).read_text(errors='replace') for s in ('stdout', 'stderr'))
    done = re.search(r'SIMLAB done .*failed=0 aborted=false stopped=false', text)
    errors = kf.classify(text, allow=('voice-settings-unsupplied',))
    checks = re.findall(r'^SIMLAB check PASS ', text, re.M)
    good = bool(done and len(checks) >= 3 and not errors['unknown'] and not errors['unexpected'])
    print(name, 'PASS' if good else 'FAIL', len(checks), 'handler/state checks')
    if not good:
        print('\n'.join(line for line in text.splitlines() if 'FAIL' in line or 'Lua error:' in line)[:3000])
    failed |= not good
sys.exit(1 if failed else 0)
PY
