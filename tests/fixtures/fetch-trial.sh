#!/bin/bash
set -euo pipefail

DEST="${1:?usage: fetch-trial.sh DEST}"
HERE="$(cd "$(dirname "$0")" && pwd)"
. "$HERE/../../launcher/lib.sh"

URL=https://archive.org/download/AgeofEmpiresTheRiseofRome_1020/msaoex.zip
SHA=95d4639a3039de28a72a96250d52670f42a1adace8f6b3cd21db29e6bcbd1b77

[ -e "$DEST" ] && { echo "exists: $DEST" >&2; exit 1; }
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

curl -fsSL --retry 3 -o "$WORK/msaoex.zip" "$URL"
aoe_verify_sha256 "$WORK/msaoex.zip" "$SHA" || { echo "checksum mismatch" >&2; exit 1; }
mkdir "$WORK/zip"
/usr/bin/unzip -q "$WORK/msaoex.zip" -d "$WORK/zip"
python3 -I "$HERE/../../launcher/tools/carve_cab.py" "$WORK/zip/msaoex.exe" "$WORK/game.cab"
mkdir -p "$DEST"
/usr/bin/bsdtar -xf "$WORK/game.cab" -C "$DEST"
# The CAB stores 8.3 names; the trial installer renames them to these long names.
mv "$DEST/LANGUA~1.DLL" "$DEST/languagex.dll"
mv "$DEST/CAMPAIGN/FIRSTP~1.CPX" "$DEST/CAMPAIGN/First Punic War.cpx"
mv "$DEST/SCENARIO/MULTIP~1.SCX" "$DEST/SCENARIO/Multiplayer Mediterranean (4-Player maximum).scx"
echo "trial extracted: $(find "$DEST" -type f | wc -l | tr -d ' ') files in $DEST"
