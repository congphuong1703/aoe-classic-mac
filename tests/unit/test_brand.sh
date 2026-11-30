#!/bin/bash
HERE="$(cd "$(dirname "$0")" && pwd)"
. "$HERE/assert.sh"
ROOT="$HERE/../.."
WINE_LOADER="$ROOT/runtime/downloads/wine/lib/wine/x86_64-unix/wine"

extract_plist() {
  python3 -I - "$1" <<'PY'
import sys
d = open(sys.argv[1], "rb").read()
i = d.find(b"<?xml")
j = d.find(b"</plist>", i)
sys.stdout.write(d[i:j + 8].decode())
PY
}

plist_span() {
  python3 -I - "$1" <<'PY'
import sys
d = open(sys.argv[1], "rb").read()
i = d.find(b"<?xml")
j = d.find(b"</plist>", i) + 8
while j < len(d) and d[j] in (0x0A, 0x20):
    j += 1
print(i, j)
PY
}

test_brand_renames_bundle_in_loader() {
  [ -f "$WINE_LOADER" ] || { echo "  skip: run scripts/fetch.sh"; return 0; }
  cp "$WINE_LOADER" loader
  local before after
  before=$(plist_span loader)
  python3 -I "$ROOT/scripts/brand_wine.py" loader "AOE Classic" local.aoe-classic.game
  assert_eq 0 "$?" "brand status"
  after=$(plist_span loader)
  assert_eq "$before" "$after" "embedded plist keeps its offset and size"
  extract_plist loader > p.plist
  assert_ok plutil -lint p.plist
  assert_eq "AOE Classic" "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleName' p.plist)" "name"
  assert_eq "local.aoe-classic.game" "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' p.plist)" "id"
  assert_eq "WineApplication" "$(/usr/libexec/PlistBuddy -c 'Print :NSPrincipalClass' p.plist)" "principal class kept"
  assert_eq "wine" "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' p.plist)" "executable kept"
}

test_brand_keeps_loader_signature_valid() {
  [ -f "$WINE_LOADER" ] || return 0
  cp "$WINE_LOADER" loader
  python3 -I "$ROOT/scripts/brand_wine.py" loader "AOE Classic" local.aoe-classic.game
  assert_ok codesign --verify --strict loader
  assert_eq "local.aoe-classic.game" "$(codesign -dv loader 2>&1 | sed -n 's/^Identifier=//p')" "signing identifier"
}

test_brand_rejects_name_that_does_not_fit() {
  [ -f "$WINE_LOADER" ] || return 0
  cp "$WINE_LOADER" loader
  assert_fail python3 -I "$ROOT/scripts/brand_wine.py" loader "$(printf 'x%.0s' $(seq 1 2000))" id
  assert_ok cmp -s loader "$WINE_LOADER"
}

run_tests
