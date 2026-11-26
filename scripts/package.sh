#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/dist/Age of Empires.app"
DMG="$ROOT/dist/AOE.dmg"
SIGN_ID=""
[ "${1:-}" = "--sign" ] && SIGN_ID="$2"

[ -d "$APP" ] || { echo "run scripts/build.sh first" >&2; exit 1; }

if [ -n "$SIGN_ID" ]; then
  codesign --force --deep --options runtime --timestamp \
    --entitlements "$ROOT/launcher/entitlements.plist" -s "$SIGN_ID" "$APP"
fi
codesign --verify --deep --strict "$APP"

STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
cp "$ROOT/docs/HUONG-DAN.txt" "$STAGE/Hướng dẫn cài đặt.txt"

rm -f "$DMG"
hdiutil create -volname "Age of Empires" -srcfolder "$STAGE" -fs APFS -format ULMO -quiet "$DMG"
[ -n "$SIGN_ID" ] && codesign --force -s "$SIGN_ID" "$DMG"
hdiutil verify -quiet "$DMG"
echo "packaged $DMG ($(du -h "$DMG" | cut -f1))"
echo "sha256 $(shasum -a 256 "$DMG" | cut -d' ' -f1)"
