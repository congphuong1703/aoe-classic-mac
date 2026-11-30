#!/bin/bash

aoe_verify_sha256() {
  [ -f "$1" ] || return 1
  local actual
  actual=$(/usr/bin/shasum -a 256 "$1" | cut -d' ' -f1)
  [ "$actual" = "$2" ]
}

aoe_paths() {
  export AOE_SUPPORT_DIR="${AOE_SUPPORT_DIR:-$HOME/Library/Application Support/AOE Classic}"
  export AOE_GAME_DIR="$AOE_SUPPORT_DIR/game"
  export AOE_PREFIX="$AOE_SUPPORT_DIR/wine-prefix"
  export AOE_LOG_DIR="$AOE_SUPPORT_DIR/logs"
  export AOE_SAVES_DIR="$AOE_SUPPORT_DIR/saves"
}

aoe_find_exe() {
  [ -d "$1" ] || return 1
  local f
  for f in "$1"/*; do
    case "$(basename "$f" | tr '[:upper:]' '[:lower:]')" in
      empiresx.exe) basename "$f"; return 0 ;;
    esac
  done
  return 1
}

aoe_detect_variant() {
  local exe
  exe=$(aoe_find_exe "$1") || return 1
  if grep -aqF 'Age of Empires Expansion Trial' "$1/$exe"; then
    echo trial
  else
    echo full
  fi
}

aoe_game_reg() {
  local key
  key=$(aoe_variant_key "$1")
  local p="${2//\\/\\\\}"
  printf 'REGEDIT4\n\n'
  printf '[HKEY_LOCAL_MACHINE\\Software\\Wow6432Node\\Microsoft\\Microsoft Games\\%s\\1.00]\n' "$key"
  local name
  for name in InstallationDirectory 'EXE Path' CDPath AppPath InstallDirectory; do
    printf '"%s"="%s"\n' "$name" "$p"
  done
  printf '\n'
}

aoe_import_game() {
  local src="$1" dest="$2"
  aoe_find_exe "$src" >/dev/null || return 1
  [ -e "$dest" ] && return 1
  mkdir -p "$(dirname "$dest")" || return 1
  if ! cp "${AOE_CP_CLONE_FLAG:--c}" -R "$src" "$dest" 2>/dev/null; then
    rm -rf "$dest"
    cp -R "$src" "$dest" || { rm -rf "$dest"; return 1; }
  fi
}

aoe_install_ddraw() {
  local game="$1" cnc="$2" ini="$3"
  if [ -f "$game/ddraw.dll" ] && ! cmp -s "$game/ddraw.dll" "$cnc/ddraw.dll" && [ ! -e "$game/ddraw.dll.orig" ]; then
    mv "$game/ddraw.dll" "$game/ddraw.dll.orig" || return 1
  fi
  cp "$cnc/ddraw.dll" "$game/ddraw.dll" &&
    rm -rf "$game/Shaders" &&
    cp -R "$cnc/Shaders" "$game/Shaders" &&
    cp "$ini" "$game/ddraw.ini"
}

aoe_preflight() {
  case "$(uname -m)" in
    arm64) arch -x86_64 /usr/bin/true 2>/dev/null || return 12 ;;
    x86_64) ;;
    *) return 10 ;;
  esac
  local major
  major=$(sw_vers -productVersion | cut -d. -f1)
  [ "$major" -ge 11 ] || return 11
}

aoe_is_running() {
  pgrep -U "$(id -u)" -i -f 'empiresx\.exe' >/dev/null 2>&1
}

aoe_rotate_logs() {
  local dir="$1" keep="$2"
  [ -d "$dir" ] || return 0
  (
    cd "$dir" || exit 1
    ls -t -- *.log 2>/dev/null | tail -n +"$((keep + 1))" | while IFS= read -r f; do rm -f -- "$f"; done
  )
}

aoe_link_saves() {
  local game="$1" saves="$2"
  mkdir -p "$saves" || return 1
  [ -L "$game/savegame" ] && [ "$(readlink "$game/savegame")" = "$saves" ] && return 0
  if [ -d "$game/savegame" ] && [ ! -L "$game/savegame" ]; then
    cp -R "$game/savegame/." "$saves/" && rm -rf "$game/savegame" || return 1
  fi
  ln -sfn "$saves" "$game/savegame"
}

AOE_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AOE_DPLAY_FILES="dplayx.dll dpwsockx.dll dpmodemx.dll dplaysvr.exe"

aoe_find_file_ci() {
  local f want
  want=$(printf '%s' "$2" | tr '[:upper:]' '[:lower:]')
  for f in "$1"/*; do
    [ "$(basename "$f" | tr '[:upper:]' '[:lower:]')" = "$want" ] && { printf '%s\n' "$f"; return 0; }
  done
  return 1
}

aoe_dplay_cab_extract() {
  local cab
  cab="$(mktemp -d)/dplay.cab"
  /usr/bin/python3 -I "$AOE_LIB_DIR/tools/carve_cab.py" "$1" "$cab" || { rm -rf "$(dirname "$cab")"; return 1; }
  mkdir -p "$2" && /usr/bin/bsdtar -xf "$cab" -C "$2"
  local rc=$?
  rm -rf "$(dirname "$cab")"
  return "$rc"
}

aoe_has_native_dplay() {
  local f="$1/drive_c/windows/syswow64/dpwsockx.dll"
  [ -f "$f" ] && ! grep -aqF 'Wine builtin DLL' "$f"
}

aoe_install_dplay() {
  local game="$1" prefix="$2" redist work f src
  redist=$(aoe_find_file_ci "$game" dplay60a.exe) || redist=$(aoe_find_file_ci "$game" dplay61a.exe) || return 2
  work=$(mktemp -d)
  "${AOE_DPLAY_EXTRACT:-aoe_dplay_cab_extract}" "$redist" "$work/x" || { rm -rf "$work"; return 1; }
  for f in $AOE_DPLAY_FILES; do
    src=$(aoe_find_file_ci "$work/x" "$f") || { rm -rf "$work"; return 1; }
    cp "$src" "$prefix/drive_c/windows/syswow64/$f" || { rm -rf "$work"; return 1; }
  done
  rm -rf "$work"
}

aoe_dplay_reg() {
  local exe f view sp
  printf 'REGEDIT4\n\n'
  # dpmodemx.dll calls TAPI, which Wine stubs; enumerating it crashes the game's network thread.
  for view in 'Software\Wow6432Node' 'Software'; do
    for sp in 'Modem Connection For DirectPlay' 'Serial Connection For DirectPlay'; do
      printf '[-HKEY_LOCAL_MACHINE\\%s\\Microsoft\\DirectPlay\\Service Providers\\%s]\n\n' "$view" "$sp"
    done
  done
  for exe in EMPIRESX.EXE Empires.exe dplaysvr.exe; do
    printf '[HKEY_CURRENT_USER\\Software\\Wine\\AppDefaults\\%s\\DllOverrides]\n' "$exe"
    for f in $AOE_DPLAY_FILES; do
      case "$f" in *.dll) printf '"%s"="native,builtin"\n' "${f%.dll}" ;; esac
    done
    printf '\n'
  done
}

# Wine re-runs wine.inf whenever the app's Wine is newer than the prefix, which re-adds the
# Modem/Serial providers that aoe_dplay_reg removed.
aoe_dplay_reg_stale() {
  grep -qE 'DirectPlay\\\\Service Providers\\\\(Modem|Serial) Connection For DirectPlay\]' "$1/system.reg"
}

aoe_variant_key() {
  case "$1" in
    trial) echo 'Age of Empires Expansion Trial' ;;
    *) echo 'Age of Empires Expansion' ;;
  esac
}

aoe_mp_reg() {
  local key name
  key=$(aoe_variant_key "$1")
  name=$(printf '%s' "$2" | tr -d '"\\')
  printf 'REGEDIT4\n\n'
  printf '[HKEY_CURRENT_USER\\Software\\Microsoft\\Microsoft Games\\%s\\1.00]\n' "$key"
  printf '"Default Age Of Empires Multiplayer Service"="Internet TCP/IP Connection For DirectPlay"\n'
  printf '"Default Age Of Empires Player Name"="%s"\n\n' "$name"
}

aoe_spotlight_exes() {
  /usr/bin/mdfind -onlyin "$HOME" 'kMDItemFSName == "empiresx.exe"c' 2>/dev/null
}

aoe_find_game_candidates() {
  local d hits="" own="${AOE_GAME_DIR:-}"
  while IFS= read -r d; do
    [ -n "$d" ] && hits="$hits$(dirname "$d")"$'\n'
  done < <("${AOE_SPOTLIGHT:-aoe_spotlight_exes}")
  for d in "$HOME/Games" "$HOME/Downloads" "$HOME/Desktop" "$HOME/Documents" /Applications; do
    [ -d "$d" ] || continue
    while IFS= read -r d; do
      hits="$hits$(dirname "$d")"$'\n'
    done < <(/usr/bin/find "$d" -maxdepth 4 -iname empiresx.exe -type f 2>/dev/null)
  done
  local full="" trial="" seen=$'\n'
  while IFS= read -r d; do
    [ -n "$d" ] || continue
    case "$seen" in *$'\n'"$d"$'\n'*) continue ;; esac
    seen="$seen$d"$'\n'
    [ -n "$own" ] && [ "$d" = "$own" ] && continue
    case "$(aoe_detect_variant "$d")" in
      full) full="$full$d"$'\n' ;;
      trial) trial="$trial$d"$'\n' ;;
    esac
  done <<<"$hits"
  printf '%s%s' "$full" "$trial"
}

aoe_game_key() {
  local exe key
  exe=$(aoe_find_exe "$1") || return 1
  key=$(LC_ALL=C grep -aoE 'Software\\Microsoft\\Microsoft Games\\Age of Empires Expansion( Trial)?\\1\.00?' "$1/$exe" | head -1)
  key="${key#Software\\Microsoft\\Microsoft Games\\}"
  printf '%s' "${key:-Age of Empires Expansion\\1.0}"
}

aoe_reg_block() {
  local root="$1" key="$2"
  printf '[%s\\Microsoft\\Microsoft Games\\%s]\n' "$root" "$key"
}

aoe_game_reg_for() {
  local key p="${2//\\/\\\\}" name
  key=$(aoe_game_key "$1") || return 1
  printf 'REGEDIT4\n\n'
  aoe_reg_block 'HKEY_LOCAL_MACHINE\Software\Wow6432Node' "$key"
  for name in InstallationDirectory 'EXE Path' CDPath AppPath InstallDirectory; do
    printf '"%s"="%s"\n' "$name" "$p"
  done
  printf '\n'
}

aoe_mp_reg_for() {
  local key name
  key=$(aoe_game_key "$1") || return 1
  name=$(printf '%s' "$2" | tr -d '"\\')
  printf 'REGEDIT4\n\n'
  aoe_reg_block 'HKEY_CURRENT_USER\Software' "$key"
  printf '"Default Age Of Empires Multiplayer Service"="Internet TCP/IP Connection For DirectPlay"\n'
  printf '"Default Age Of Empires Player Name"="%s"\n\n' "$name"
}

aoe_retire_game() {
  local dest
  dest="$1-old-$(date +%Y%m%d-%H%M%S)"
  mv "$1" "$dest" && printf '%s' "$dest"
}

aoe_full_upgrade_candidate() {
  [ "$(aoe_detect_variant "$AOE_GAME_DIR" 2>/dev/null)" = trial ] || return 0
  local d
  while IFS= read -r d; do
    [ -n "$d" ] && [ "$(aoe_detect_variant "$d")" = full ] && { printf '%s' "$d"; return 0; }
  done < <(aoe_find_game_candidates)
}

aoe_neutralize_local_dplay() {
  local name f
  for name in dplayx.dll dpwsockx.dll; do
    f=$(aoe_find_file_ci "$1" "$name") || continue
    if [ -e "$f.ego-disabled" ]; then
      rm -f "$f"
    else
      mv "$f" "$f.ego-disabled" || return 1
    fi
  done
}

aoe_list_screens() {
  /usr/bin/osascript -l JavaScript -e '
ObjC.import("AppKit");
var s = $.NSScreen.screens, main = s.objectAtIndex(0).frame, out = [];
for (var i = 0; i < s.count; i++) {
  var f = s.objectAtIndex(i).frame;
  out.push([f.origin.x, main.size.height - (f.origin.y + f.size.height), f.size.width, f.size.height, i === 0 ? 1 : 0].join(" "));
}
out.join("\n");' 2>/dev/null
}

aoe_external_screen() {
  "${AOE_SCREENS:-aoe_list_screens}" | awk '$5 == 0 { if ($3 * $4 > best) { best = $3 * $4; r = $1 " " $2 " " $3 " " $4 } } END { if (r == "") exit 1; print r }'
}

# macOS binds F11 to Show Desktop (symbolic hotkeys 36/37), which swallows the game's F11.
# CGSSetSymbolicHotKeyEnabled is per login session and never written to preferences.
AOE_SHOW_DESKTOP_HOTKEYS="36 37"

aoe_hotkeys() {
  /usr/bin/osascript -l JavaScript -e '
ObjC.import("Cocoa");
ObjC.bindFunction("CGSIsSymbolicHotKeyEnabled", ["bool", ["int"]]);
ObjC.bindFunction("CGSSetSymbolicHotKeyEnabled", ["int", ["int", "bool"]]);
function run(argv) {
  var mode = argv.shift(), on = [];
  argv.forEach(function (s) {
    var k = parseInt(s, 10);
    if (mode === "off" || mode === "on") $.CGSSetSymbolicHotKeyEnabled(k, mode === "on");
    if ($.CGSIsSymbolicHotKeyEnabled(k)) on.push(k);
  });
  return on.join(" ");
}' "$@" 2>/dev/null
}

aoe_disable_hotkeys() {
  local state="$1" on
  on=$("${AOE_HOTKEYS:-aoe_hotkeys}" get $AOE_SHOW_DESKTOP_HOTKEYS)
  [ -f "$state" ] && on="$(cat "$state") $on"
  on=$(printf '%s\n' $on | sort -un | paste -sd' ' -)
  [ -n "$on" ] || return 0
  printf '%s' "$on" > "$state" || return 1
  "${AOE_HOTKEYS:-aoe_hotkeys}" off $on >/dev/null
}

aoe_restore_hotkeys() {
  local state="$1"
  [ -f "$state" ] || return 0
  "${AOE_HOTKEYS:-aoe_hotkeys}" on $(cat "$state") >/dev/null
  rm -f "$state"
}

aoe_ini_set_ddraw() {
  local ini="$1" key="$2" value="$3"
  awk -v k="$key" -v v="$value" '
    { sub(/\r$/, "") }
    /^\[/ { if (in_dd && !done && v != "") { print k "=" v; done = 1 } in_dd = ($0 == "[ddraw]") }
    in_dd && index($0, k "=") == 1 { if (!done && v != "") { print k "=" v; done = 1 } next }
    { print }
    END { if (in_dd && !done && v != "") print k "=" v }
  ' "$ini" > "$ini.tmp" && mv "$ini.tmp" "$ini"
}

aoe_apply_screen() {
  local ini="$1" rect="$2" x y w h
  aoe_ini_set_ddraw "$ini" savesettings 0
  if [ -n "$rect" ]; then
    set -- $rect
    x=$1 y=$2 w=$3 h=$4
    aoe_ini_set_ddraw "$ini" windowed true
    aoe_ini_set_ddraw "$ini" fullscreen false
    aoe_ini_set_ddraw "$ini" border false
    aoe_ini_set_ddraw "$ini" posX "$x"
    aoe_ini_set_ddraw "$ini" posY "$y"
    aoe_ini_set_ddraw "$ini" width "$w"
    aoe_ini_set_ddraw "$ini" height "$h"
  else
    aoe_ini_set_ddraw "$ini" windowed true
    aoe_ini_set_ddraw "$ini" fullscreen true
    for k in border posX posY width height; do aoe_ini_set_ddraw "$ini" "$k" ""; done
  fi
}
