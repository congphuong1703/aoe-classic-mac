#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DL="$ROOT/runtime/downloads"
APP="$ROOT/dist/Age of Empires.app"
RES="$APP/Contents/Resources"

[ -x "$DL/wine/bin/wine" ] || { echo "run scripts/fetch.sh first" >&2; exit 1; }

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$RES/cnc-ddraw" "$RES/config"

cp "$ROOT/launcher/AOE" "$APP/Contents/MacOS/AOE"
cp "$ROOT/launcher/Info.plist" "$APP/Contents/Info.plist"
cp "$ROOT/launcher/lib.sh" "$RES/lib.sh"
cp -R "$ROOT/launcher/tools" "$RES/tools"
ICON_GAME="${AOE_ICON_GAME:-$HOME/Library/Application Support/AOE Classic/game}"
if [ -d "$ICON_GAME" ] && python3 -I "$ROOT/scripts/game_icon.py" "$ICON_GAME" "$RES/AOE.icns" 2>/dev/null; then
  echo "icon: from $ICON_GAME"
else
  cp "$ROOT/launcher/icon/AOE.icns" "$RES/AOE.icns"
  echo "icon: built-in (no game found for the original icon)"
fi
cp -R "$ROOT/docs/licenses" "$RES/licenses"
cp -R "$ROOT/config/wine" "$ROOT/config/ddraw" "$RES/config/"
cp "$DL/cnc-ddraw/ddraw.dll" "$RES/cnc-ddraw/"
cp -R "$DL/cnc-ddraw/Shaders" "$RES/cnc-ddraw/"
cp -cR "$DL/wine" "$RES/wine" 2>/dev/null || cp -R "$DL/wine" "$RES/wine"

while IFS= read -r rel; do
  case "$rel" in ''|'#'*) continue ;; esac
  rm -rf "${RES:?}/wine/$rel"
done < "$ROOT/scripts/strip-list.txt"

for loader in "$RES/wine/lib/wine/x86_64-unix/wine" "$RES/wine/lib/wine/x86_64-unix/wine-preloader"; do
  [ -f "$loader" ] && python3 -I "$ROOT/scripts/brand_wine.py" "$loader" "Age of Empires" local.aoe-classic.game
done

xattr -cr "$APP"
codesign --force --deep -s - "$APP" >/dev/null 2>&1
codesign --verify --deep "$APP"
echo "built $APP ($(du -sh "$APP" | cut -f1))"
