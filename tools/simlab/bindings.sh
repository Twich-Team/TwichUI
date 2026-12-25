#!/usr/bin/env bash
# TwichUI's key bindings in the simulator (docs/bindings.md): the settings page and quick bind, one screenshot each.
# Run with bash. Not the real client or input, and no proof that a press casts.
#
#   bash tools/simlab/bindings.sh [page|conditions|map|quick|radial|ring ...]     (default: all of them)
#   SIMLAB_WIDTH=3440 SIMLAB_HEIGHT=1440 for ultrawide.
#
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
RUN="${SIMLAB_RUN:-$LAB/artifacts/bindings-$(date +%Y%m%d-%H%M%S)}"
mkdir -p "$RUN"
export SIMLAB_FORWARD="WOW_SIM_SOFTWARE_RENDER=1 WOW_SIM_NO_PARTY=1"
if [ "$#" -eq 0 ]; then set -- page conditions map quick radial ring; fi
simlab_art_default   # once, before the views run side by side
simlab_stage
for view in "$@"; do
    { printf 'SIMLAB_PARAMS = { view = "%s" }\n' "$view"; cat "$SIMLAB_DIR/scenarios/lib.lua" "$SIMLAB_DIR/scenarios/bindings.lua"; } > "$LAB/fixtures/bindings-$view.lua"
    timeout 280 "$SIMLAB_DIR/sim.sh" --no-saved-vars --addons-path "$ROOT" --exec-lua "@$LAB/fixtures/bindings-$view.lua" \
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
    good = bool(done and len(checks) >= 2 and not errors['unknown'] and not errors['unexpected'])
    print(name, 'PASS' if good else 'FAIL', len(checks), 'handler/state checks')
    if not good:
        print('\n'.join(line for line in text.splitlines() if 'FAIL' in line or 'Lua error:' in line)[:3000])
    failed |= not good
sys.exit(1 if failed else 0)
PY
