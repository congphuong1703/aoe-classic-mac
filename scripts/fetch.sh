#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LOCK="$ROOT/runtime/versions.lock"
DEST="$ROOT/runtime/downloads"
[ "${1:-}" = "--dest" ] && DEST="$2"
. "$ROOT/launcher/lib.sh"

lock_field() { awk -v n="$1" -v f="$2" '$1 == n { print $f }' "$LOCK"; }

fetch_verified() {
  local name="$1" out="$2" url sha
  url=$(lock_field "$name" 2)
  sha=$(lock_field "$name" 3)
  if [ -f "$out" ] && [ "$sha" != PENDING ] && aoe_verify_sha256 "$out" "$sha"; then
    echo "$name: cached, checksum ok"
    return 0
  fi
  echo "$name: downloading $url"
  curl -fL --retry 3 -o "$out.part" "$url"
  if [ "$sha" = PENDING ]; then
    sha=$(/usr/bin/shasum -a 256 "$out.part" | cut -d' ' -f1)
    /usr/bin/sed -i '' "s|^\($name .*\) PENDING\$|\1 $sha|" "$LOCK"
    echo "$name: NOTICE no upstream digest; pinned first-fetch sha256 $sha in versions.lock"
  elif ! aoe_verify_sha256 "$out.part" "$sha"; then
    echo "$name: CHECKSUM MISMATCH, refusing to use $url" >&2
    rm -f "$out.part"
    exit 1
  fi
  mv "$out.part" "$out"
  echo "$name: checksum ok"
}

mkdir -p "$DEST/archives"

fetch_verified wine "$DEST/archives/wine.tar.xz"
if [ ! -x "$DEST/wine/bin/wine" ]; then
  rm -rf "$DEST/wine" "$DEST/wine.tmp"
  mkdir -p "$DEST/wine.tmp"
  tar -xJf "$DEST/archives/wine.tar.xz" -C "$DEST/wine.tmp"
  mv "$DEST/wine.tmp"/*/Contents/Resources/wine "$DEST/wine"
  rm -rf "$DEST/wine.tmp"
fi

fetch_verified cncddraw "$DEST/archives/cnc-ddraw.zip"
if [ ! -f "$DEST/cnc-ddraw/ddraw.dll" ]; then
  rm -rf "$DEST/cnc-ddraw"
  mkdir -p "$DEST/cnc-ddraw"
  /usr/bin/unzip -q "$DEST/archives/cnc-ddraw.zip" -d "$DEST/cnc-ddraw"
fi

echo "wine: $DEST/wine/bin/wine"
echo "cnc-ddraw: $DEST/cnc-ddraw/ddraw.dll"
