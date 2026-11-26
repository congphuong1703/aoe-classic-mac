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
  case "$1" in
    trial) key='Age of Empires Expansion Trial' ;;
    *) key='Age of Empires Expansion' ;;
  esac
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
