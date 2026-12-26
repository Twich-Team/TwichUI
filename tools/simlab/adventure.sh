#!/usr/bin/env bash
# Adventure Center: the real window, pages, tracker and summary; synthetic instance, roster, loot and listing data.
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
RUN="${SIMLAB_RUN:-$LAB/artifacts/adventure-$(date +%Y%m%d-%H%M%S)}"
mkdir -p "$RUN"
export SIMLAB_FORWARD="WOW_SIM_SOFTWARE_RENDER=1 WOW_SIM_NO_PARTY=1"
poses=("$@")
catalog=(
    small-rail-labels fresh fresh-quests fresh-finder fresh-finder-levels fresh-finder-list-myself fresh-finder-upper-spire fresh-journal fresh-bosses fresh-compact-boss-note fresh-loot
    fresh-ragefire-chain fresh-wailing-quest-planner fresh-compact-wailing-quests fresh-quest-checklist fresh-quest-tree fresh-compact-quest-tree fresh-hall-tree fresh-hall-quests fresh-hall-bosses fresh-hall-map fresh-archive fresh-watchers fresh-gnomeregan fresh-uldaman
    fresh-hall-minimap fresh-ruins-minimap fresh-excavation-minimap fresh-dalaran-minimap fresh-drowned-excerpt
    fresh-readiness fresh-journal-loot fresh-players fresh-history fresh-progression fresh-reputation fresh-broker fresh-endgame
    fresh-onyxia-portrait fresh-hyjal-portraits fresh-barrow-portraits fresh-maraudon-portraits fresh-scholomance-portraits fresh-wailing-route fresh-stockade-route fresh-shadowfang-route fresh-hall-route
    fresh-loot-recorded fresh-loot-treasure fresh-loot-earlier fresh-loot-polestar fresh-aquanis-circlet fresh-loot-ragefire-recipe fresh-loot-starter fresh-loot-assembly fresh-loot-quest-reward fresh-loot-pool fresh-loot-objective
    overview finder dense-finder recruit recruit-inbox finder-preview journal bosses journal-loot journal-quests journal-prep journal-history quest-playflow quest-crafting-fee map ragefire-route ragefire-route-markers loot lootboss
    tank-assist-record tank-assist-preview tank-assist-tracker tank-assist-prebuilt tank-assist-ragefire-path tank-assist-active-path tank-assist-foundry
    tank-assist-popout tank-assist-ragefire-popout tank-assist-compact tank-assist-kills tank-assist-zulfarrak tank-assist-wailing-overhead tank-assist-blackfathom tank-assist-razorfen-downs tank-assist-position dungeon-area-cue progression-key-guide
    tank-assist-spire-wings tank-assist-gnomeregan-transition tank-assist-alcaz-sequence tank-assist-scarlet-wings tank-assist-mapped tank-assist-mapped-forever tank-assist-mapped-pull tank-assist-mapped-run live-navigation-flow navigation-live-sweep navigation-world-floors navigation-restricted-floor navigation-spire-chart
    tracker-look-compact tracker-context-menu tracker-compact-start tracker-compact-partial tracker-compact-clear tracker-compact-overflow
    tracker-designer tracker-designer-wide tracker-designer-broker tracker-designer-host-text tracker-designer-inline tracker-designer-inspector tracker-designer-sweep tracker-custom-run tracker-broker-running
    readiness ready-complete ready-unknown players history history-delete progression reputation tracker tracker-short tracker-clear small-tracker summary complete-summary small small-overview small-readiness disabled
    cartography-43-43-journal cartography-3052-1030521-tank atlas-visibility-sweep
)
if [[ "${1:-}" == --cartography ]]; then
    if [[ "$#" -ne 2 || ( "$2" != journal && "$2" != tank ) ]]; then
        echo 'usage: adventure --cartography journal|tank' >&2
        exit 2
    fi
    mapfile -t poses < <(lua5.1 - "$REPO/!!!TwichUI/adventure/data/Cartography.lua" "$2" <<'LUA'
TwichUI = { Adventure = { Reference = {} } }
dofile(arg[1])
local rows = {}
for instance, floors in pairs(TwichUI.Adventure.Reference.cartography) do
    for floor in pairs(floors) do
        -- The upper wing shares Lower Spire's game instance ID.
        local journal = instance == 229 and floor >= 1002295 and 1229 or instance
        rows[#rows + 1] = ("cartography-%d-%d-%s"):format(journal, floor, arg[2])
    end
end
table.sort(rows)
for _, row in ipairs(rows) do print(row) end
LUA
)
    if [[ "${#poses[@]}" -eq 0 ]]; then
        echo 'No cartography poses found' >&2
        exit 2
    fi
fi
[ "${#poses[@]}" -gt 0 ] || poses=("${catalog[@]}")
if [[ " ${poses[*]} " == *" live-sweep "* || " ${poses[*]} " == *" live-acceptance "* || " ${poses[*]} " == *" tracker-live-sweep "* || " ${poses[*]} " == *" tracker-designer-sweep "* || " ${poses[*]} " == *" navigation-live-sweep "* || " ${poses[*]} " == *" atlas-visibility-sweep "* ]]; then export SIMLAB_EXTRA="TwichUI_TestLab"; fi
if [[ " ${poses[*]} " == *" navigation-passive "* ]]; then
    export SIMLAB_EXTRA="${SIMLAB_EXTRA:+$SIMLAB_EXTRA }TwichUI_TestLab/TwichUI_TestLabPassive"
fi
simlab_stage
echo "artifacts: $RUN"
failed=0
for pose in "${poses[@]}"; do
    if [[ ! "$pose" =~ ^cartography-[0-9]+-[0-9]+-(journal|tank)$ && ( ! "$pose" =~ ^[a-z-]+$ || ( " ${catalog[*]} " != *" $pose "* && "$pose" != live-sweep && "$pose" != live-acceptance && "$pose" != tracker-live-sweep && "$pose" != navigation-passive ) ) ]]; then
        echo "unknown Adventure Center pose: $pose" >&2
        exit 2
    fi
    { printf 'SIMLAB_PARAMS = { pose = "%s" }\n' "$pose"; cat "$SIMLAB_DIR/scenarios/lib.lua" "$SIMLAB_DIR/scenarios/adventure.lua"; } > "$LAB/fixtures/adventure-$pose.lua"
    width=1626; height=968
    [[ "$pose" != small* && "$pose" != fresh-compact* ]] || { width=1280; height=800; }
    if ! timeout 280 "$SIMLAB_DIR/sim.sh" --no-saved-vars --addons-path "$ROOT" --exec-lua "@$LAB/fixtures/adventure-$pose.lua" \
        screenshot --png -o "$RUN/$pose.png" --width "$width" --height "$height" --dump-tree TwichUI \
        > "$RUN/$pose.stdout" 2> "$RUN/$pose.stderr"; then
        echo "$pose FAIL simulator did not finish. See $RUN/$pose.stderr"
        failed=1
        continue
    fi
    if ! python3 -B - "$RUN" "$pose" "$SIMLAB_DIR" "$width" "$height" <<'PY'
import re,sys
from pathlib import Path
sys.path.insert(0,sys.argv[3])
import known_failures as kf
from verdict import read_rgba
run,pose=Path(sys.argv[1]),sys.argv[2]
text='\n'.join((run/(pose+'.'+ext)).read_text(errors='replace') for ext in ('stdout','stderr'))
errors=kf.classify(text,allow=('voice-settings-unsupplied',))
checks=re.findall(r'^SIMLAB check PASS ',text,re.M)
good=bool(re.search(r'SIMLAB done .*failed=0 aborted=false stopped=false',text)) and len(checks)>=8 and not errors['unknown'] and not errors['unexpected']
w,h,_=read_rgba(run/(pose+'.png'))
good=good and (w,h)==(int(sys.argv[4]),int(sys.argv[5]))
print(pose,'PASS' if good else 'FAIL',len(checks),'synthetic handler/state checks; structural screenshot only',flush=True)
if not good: print('\n'.join(line for line in text.splitlines() if line.startswith(('SIMLAB check FAIL','Lua error:'))))
sys.exit(0 if good else 1)
PY
    then failed=1
    fi
done
simlab_disclose
echo "Adventure Center: instance, roster, kill, loot, bank and listing data are synthetic. Screenshots are simulated renders (game art: SIMLAB_ASSETS=$SIMLAB_ASSETS). No combat lockdown, secure action, real loot or reload persistence is claimed."
exit "$failed"
