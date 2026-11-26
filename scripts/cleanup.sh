#!/bin/bash
APP="${1:-/Applications/Age of Empires.app}"
SUPPORT="${AOE_SUPPORT_DIR:-$HOME/Library/Application Support/AOE Classic}"
WINESERVER="$APP/Contents/Resources/wine/bin/wineserver"
[ -x "$WINESERVER" ] || { echo "not found: $WINESERVER (pass the AOE.app path)" >&2; exit 1; }
WINEPREFIX="$SUPPORT/wine-prefix" "$WINESERVER" -k
sleep 2
left=$(pgrep -fl -f "$APP/Contents/Resources/wine/")
[ -z "$left" ] && echo "AOE: không còn tiến trình nào." || { echo "Còn sót:"; echo "$left"; }
