#!/usr/bin/env bash
# Runs the wow-ui-sim Forever build inside a sandbox (docs/simulator-lab.md). Everything after the script name goes to
# wow-sim, for example: tools/simlab/sim.sh --no-addons --no-saved-vars lua-errors
#
# What the sandbox guarantees, whatever the simulator tries to do:
#   - the whole filesystem is read-only; only the lab's home, cache, data and artifacts folders can be written
#   - the real home folder (the repository and this machine's own settings) is not visible
#   - C: is not visible, unless SIMLAB_ASSETS=1, when only the game install appears, read-only
#   - there is no network
#
#   WOWSIM_LAB        the lab folder (default: wow-ui-sim-lab beside the repository)
#   SIMLAB_ASSETS     unset: 1 where the game is installed, otherwise cdn (lib.sh); 0 draws no game art
#   SIMLAB_ASSETS=1   let the simulator read Blizzard's textures and fonts from the game install, read-only
#   SIMLAB_ASSETS=cdn no game install: use the art tools/simlab/art.py fetched into the lab
#   SIMLAB_WOW        the game install SIMLAB_ASSETS shows
#   SIMLAB_FORWARD    extra NAME=VALUE pairs for the simulator, separated by spaces
#   SIMLAB_BIN        run this inside the sandbox instead of the simulator (to check what the sandbox allows)
[ -n "${BASH_VERSION:-}" ] || { echo "simlab: run this with bash" >&2; exit 2; }
set -euo pipefail

# shellcheck source=lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"   # sets REPO and LAB, and refuses a folder that is not a lab
RELEASE="wow-ui-sim-v0.1.37-forever-linux-x86_64"
INSTALL="${SIMLAB_INSTALL:-$LAB}"
BIN="${SIMLAB_BIN:-$INSTALL/release/$RELEASE/wow-sim}"
WOW="${SIMLAB_WOW:-/mnt/c/Program Files (x86)/World of Warcraft}"

[ -x "$BIN" ] || { echo "simlab: no simulator at $BIN (see docs/simulator-lab.md)" >&2; exit 2; }

# Launches running side by side (lib.sh simlab_pool) keep what the simulator writes about itself apart. The cache, which
# holds the game's interface files, is shared.
HOMES="$LAB/home" XDGS="$LAB/xdg"
if [ -n "${SIMLAB_SLOT:-}" ]; then
  HOMES="$LAB/home/slot$SIMLAB_SLOT" XDGS="$LAB/xdg/slot$SIMLAB_SLOT"
  mkdir -p "$HOMES" "$XDGS"/{data,config,state}
fi

args=(
  --ro-bind / /
  --dev /dev
  --proc /proc
  --tmpfs /tmp
  --tmpfs "$HOME"
  --tmpfs /mnt/c
  --ro-bind "$INSTALL/release" "$INSTALL/release"
  --ro-bind "$INSTALL/deps" "$INSTALL/deps"
  --bind "$LAB/home" "$LAB/home"
  --bind "$LAB/xdg" "$LAB/xdg"
  --bind "$LAB/artifacts" "$LAB/artifacts"
  --unshare-all
  --die-with-parent
  --new-session
  --clearenv
  --setenv PATH /usr/bin:/bin
  --setenv HOME "$HOMES"
  --setenv LD_LIBRARY_PATH "$INSTALL/deps/lib"
  --setenv XDG_CACHE_HOME "$LAB/xdg/cache"
  --setenv XDG_DATA_HOME "$XDGS/data"
  --setenv XDG_CONFIG_HOME "$XDGS/config"
  --setenv XDG_STATE_HOME "$XDGS/state"
  --setenv WOW_SIM_NO_SOUND 1
  --setenv WOW_SIM_WTF_PATH "$LAB/wtf"
)
[ -d "$LAB/roots" ] && args+=(--ro-bind "$LAB/roots" "$LAB/roots")
[ -d "$LAB/wtf" ] && args+=(--bind "$LAB/wtf" "$LAB/wtf")
[ -d "$LAB/fixtures" ] && args+=(--ro-bind "$LAB/fixtures" "$LAB/fixtures")

if [ "${SIMLAB_ASSETS:-0}" = "1" ]; then
  [ -d "$WOW" ] || { echo "simlab: no game install at $WOW (set SIMLAB_WOW)" >&2; exit 2; }
  args+=(--ro-bind "$WOW" "$WOW" --setenv WOW_INSTALL_PATH "$WOW")
elif [ "${SIMLAB_ASSETS:-0}" = "cdn" ]; then
  # No game install: the simulator reads what tools/simlab/art.py fetched into the lab. The empty folder stands in
  # for an install so the simulator looks in its cache; anything not there stays blank and is named in the log.
  # the simulator only checks that .build.info and these folders are there; its own attempt to read an install then fails harmlessly.
  mkdir -p "$LAB/art/install/Data"/{data,indices,config}
  printf 'Branch!STRING:0|Active!DEC:1|Product!STRING:0\nus|1|wowf\n' > "$LAB/art/install/.build.info"
  args+=(--ro-bind "$LAB/art" "$LAB/art" --setenv WOW_INSTALL_PATH "$LAB/art/install" --setenv ASSET_RESOLVER_DATA_DIR "$LAB/art")
else
  args+=(--setenv WOW_SIM_CASC 0)
fi

for pair in ${SIMLAB_FORWARD:-}; do
  args+=(--setenv "${pair%%=*}" "${pair#*=}")
done

launch=(bwrap "${args[@]}" -- "$BIN" "$@")
if [ "${SIMLAB_METRICS:-0}" = 1 ]; then
  # Unique run directory and exec fixture give each launch a distinct sidecar.
  fixture=launch
  for arg in "$@"; do
    case "$arg" in @*.lua) fixture="$(basename -- "${arg#@}" .lua)" ;; esac
  done
  fixture="${fixture#workshop-}"; fixture="${fixture#auctionpreview-}"; fixture="${fixture#reminders-}"
  previous=
  for arg in "$@"; do
    [ "$previous" != -o ] || fixture="$(basename -- "$arg" .png)"
    previous="$arg"
  done
  launch=(python3 -B "$SIMLAB_DIR/../measure_command.py" "$SIMLAB_RUN/$fixture.metrics.json" -- "${launch[@]}")
fi
[ "$SIMLAB_ASSETS" = cdn ] && [ -z "${SIMLAB_BIN:-}" ] || exec "${launch[@]}" 7>&-

# Downloaded art: a launch names the files it could not read. Fetch them and launch again (a later pass can name files
# the one before could not reach), then give the caller only the last launch's output.
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
for pass in 1 2 3 4; do
  status=0
  : > "$tmp/err.log"
  if [ /proc/self/fd/1 -ef /proc/self/fd/2 ]; then   # one log for both: keep the lines in order
    "${launch[@]}" > "$tmp/out.log" 2>&1 7>&- || status=$?
  else
    "${launch[@]}" > "$tmp/out.log" 2> "$tmp/err.log" 7>&- || status=$?
  fi
  [ "$pass" = 4 ] && break
  fetched=0
  ( flock 8; python3 -B -I "$SIMLAB_DIR/art.py" "$LAB" "$tmp" ) 8>"$LAB/art/lock" >&7 2>&7 || fetched=$?
  [ "$fetched" = 10 ] && continue
  [ "$fetched" = 0 ] || echo "simlab: WARNING: GAME ART DOWNLOAD FAILED (see above); this screenshot has blank art" >&7
  break
done
cat "$tmp/out.log"
cat "$tmp/err.log" >&2
exit "$status"
