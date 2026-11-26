#!/bin/bash
set -u

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
APP="${AOE_APP:-$ROOT/dist/Age of Empires.app}"
TRIAL="${AOE_TRIAL:?set AOE_TRIAL to an extracted trial game folder}"
MODE="${1:-}"
WAIT=30

fail() { echo "SMOKE FAIL: $*"; exit 1; }
count_game() { pgrep -U "$(id -u)" -i -f 'empiresx\.exe' | wc -l | tr -d ' '; }
survivors() { pgrep -U "$(id -u)" -f "$APP/Contents/Resources/wine/" | wc -l | tr -d ' '; }

[ -x "$APP/Contents/MacOS/AOE" ] || fail "$APP missing (run scripts/build.sh)"
[ "$(count_game)" = 0 ] || fail "a game is already running; close it first"

SUPPORT=$(mktemp -d)/support
export AOE_SUPPORT_DIR="$SUPPORT" AOE_IMPORT_FROM="$TRIAL" AOE_WINEDEBUG="err+all,+msgbox"
"$APP/Contents/MacOS/AOE" &
LAUNCHER=$!

for _ in $(seq 1 180); do [ "$(count_game)" -ge 1 ] && break; sleep 1; done
[ "$(count_game)" -ge 1 ] || fail "game never started; logs in $SUPPORT/logs"
sleep "$WAIT"
[ "$(count_game)" = 1 ] || fail "game died within ${WAIT}s; logs in $SUPPORT/logs"
grep -q 'trace:msgbox' "$SUPPORT"/logs/run-*.log && fail "game showed a message box: $(grep -h 'trace:msgbox' "$SUPPORT"/logs/run-*.log | head -1)"
echo "ok   game alive ${WAIT}s, no message box"

"$APP/Contents/MacOS/AOE"
[ "$(count_game)" = 1 ] || fail "second launch started another copy"
echo "ok   second launch did not start a second copy"

if [ "$MODE" = --kill-game ]; then
  pkill -KILL -U "$(id -u)" -i -f 'empiresx\.exe'
else
  WINEPREFIX="$SUPPORT/wine-prefix" "$APP/Contents/Resources/wine/bin/wine" taskkill /IM EMPIRESX.EXE >/dev/null 2>&1 ||
    pkill -TERM -U "$(id -u)" -i -f 'empiresx\.exe'
fi
wait "$LAUNCHER"
for _ in $(seq 1 10); do [ "$(survivors)" = 0 ] && break; sleep 1; done
[ "$(survivors)" = 0 ] || fail "$(survivors) Wine processes survived exit: $(pgrep -fl -f "$APP/Contents/Resources/wine/")"
echo "ok   no Wine process left after exit ${MODE:-(clean)}"
rm -rf "$(dirname "$SUPPORT")"
echo "SMOKE PASS"
