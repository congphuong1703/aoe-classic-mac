#!/bin/bash
HERE="$(cd "$(dirname "$0")" && pwd)"
. "$HERE/assert.sh"
ROOT="$HERE/../.."
GAME="${AOE_ICON_TEST_GAME:-$HOME/Library/Application Support/AOE Classic/game}"

probe() {
  python3 -I -B - "$ROOT/scripts" "$1" "$2" <<'PY'
import sys
sys.path.insert(0, sys.argv[1])
import game_icon
size = int(sys.argv[3])
img = game_icon.render(game_icon.load_icon(game_icon.find_exe(sys.argv[2])), size)
px = lambda x, y: img[(y * size + x) * 4:(y * size + x) * 4 + 4]
print(px(0, 0)[3], px(size // 2, size // 2)[3], len(img) == size * size * 4)
PY
}

test_icon_rendered_from_game_exe() {
  [ -d "$GAME" ] || { echo "  skip: no imported game"; return 0; }
  assert_eq "0 255 True" "$(probe "$GAME" 1024)" "transparent corner, opaque centre, full size"
  assert_eq "0 255 True" "$(probe "$GAME" 16)" "smallest size renders"
}

test_icon_icns_written() {
  [ -d "$GAME" ] || return 0
  assert_ok python3 -I "$ROOT/scripts/game_icon.py" "$GAME" out.icns
  assert_ok iconutil -c iconset -o back.iconset out.icns
  assert_eq "1024" "$(sips -g pixelWidth back.iconset/icon_512x512@2x.png | awk '/pixelWidth/{print $2}')" "retina 512"
}

test_icon_rejects_non_pe() {
  mkdir g
  printf 'not a pe' > g/EMPIRESX.EXE
  assert_fail python3 -I "$ROOT/scripts/game_icon.py" g out.icns
  assert_fail test -e out.icns
}

test_icon_rejects_dir_without_exe() {
  mkdir g
  assert_fail python3 -I "$ROOT/scripts/game_icon.py" g out.icns
}

run_tests
