#!/bin/bash
HERE="$(cd "$(dirname "$0")" && pwd)"
. "$HERE/assert.sh"
. "$HERE/../../launcher/lib.sh"

make_game() {
  mkdir -p "$1/data2"
  printf 'MZ fake %s' "${3:-}" > "$1/${2:-EMPIRESX.EXE}"
  printf 'drs' > "$1/data2/graphics.drs"
}

test_paths_default_and_override() {
  local out
  out=$(HOME=/h AOE_SUPPORT_DIR= bash -c ". '$HERE/../../launcher/lib.sh'; aoe_paths; echo \"\$AOE_PREFIX|\$AOE_GAME_DIR\"")
  assert_eq "/h/Library/Application Support/AOE Classic/wine-prefix|/h/Library/Application Support/AOE Classic/game" "$out" "default paths"
  out=$(AOE_SUPPORT_DIR=/x bash -c ". '$HERE/../../launcher/lib.sh'; aoe_paths; echo \"\$AOE_LOG_DIR|\$AOE_SAVES_DIR\"")
  assert_eq "/x/logs|/x/saves" "$out" "override paths"
}

test_find_exe_case_insensitive() {
  make_game a EMPIRESX.EXE
  make_game b empiresx.exe
  make_game c EmpiresX.exe
  assert_eq EMPIRESX.EXE "$(aoe_find_exe a)" "upper"
  assert_eq empiresx.exe "$(aoe_find_exe b)" "lower"
  assert_eq EmpiresX.exe "$(aoe_find_exe c)" "mixed"
  mkdir d
  assert_fail aoe_find_exe d
}

test_detect_variant() {
  make_game t EMPIRESX.EXE "Age of Empires Expansion Trial"
  make_game f EMPIRESX.EXE "Age of Empires Expansion"
  assert_eq trial "$(aoe_detect_variant t)" "trial marker"
  assert_eq full "$(aoe_detect_variant f)" "no trial marker"
  mkdir e
  assert_fail aoe_detect_variant e
}

test_game_reg_wow6432() {
  local reg
  reg=$(aoe_game_reg trial 'C:\AOE\')
  case "$reg" in REGEDIT4*) ;; *) assert_eq REGEDIT4 "${reg%%$'\n'*}" "header" ;; esac
  assert_ok grep -qF 'Software\Wow6432Node\Microsoft\Microsoft Games\Age of Empires Expansion Trial\1.00]' <<<"$reg"
  assert_ok grep -qF '"InstallationDirectory"="C:\\AOE\\"' <<<"$reg"
  assert_ok grep -qF '"EXE Path"="C:\\AOE\\"' <<<"$reg"
  assert_ok grep -qF '"CDPath"="C:\\AOE\\"' <<<"$reg"
  assert_ok grep -qF '"AppPath"="C:\\AOE\\"' <<<"$reg"
  assert_ok grep -qF '"InstallDirectory"="C:\\AOE\\"' <<<"$reg"
  reg=$(aoe_game_reg full 'C:\AOE\')
  assert_ok grep -qF 'Microsoft Games\Age of Empires Expansion\1.00]' <<<"$reg"
}

test_import_path_with_spaces() {
  make_game "$T/Trò chơi/AoE"
  assert_ok aoe_import_game "$T/Trò chơi/AoE" "$T/AOE Classic/game"
  assert_ok test -f "$T/AOE Classic/game/EMPIRESX.EXE"
  assert_ok test -f "$T/AOE Classic/game/data2/graphics.drs"
  assert_ok test -f "$T/Trò chơi/AoE/EMPIRESX.EXE"
}

test_import_rejects_missing_exe() {
  mkdir -p src/data2
  assert_fail aoe_import_game src dest
  assert_fail test -e dest
}

test_import_rejects_existing_dest() {
  make_game src
  mkdir dest
  assert_fail aoe_import_game src dest
}

test_import_falls_back_without_clone() {
  make_game src
  AOE_CP_CLONE_FLAG=-X aoe_import_game src dest
  assert_eq 0 "$?" "import status"
  assert_ok test -f dest/EMPIRESX.EXE
}

test_install_ddraw_preserves_foreign() {
  make_game g
  mkdir -p cnc/Shaders
  printf 'cnc' > cnc/ddraw.dll
  printf 'shader' > cnc/Shaders/a.glsl
  printf '[ddraw]\n' > my.ini
  printf 'foreign' > g/ddraw.dll
  assert_ok aoe_install_ddraw g cnc my.ini
  assert_eq foreign "$(cat g/ddraw.dll.orig)" "foreign kept"
  assert_eq cnc "$(cat g/ddraw.dll)" "cnc installed"
  assert_ok test -f g/Shaders/a.glsl
  assert_eq "[ddraw]" "$(cat g/ddraw.ini)" "ini installed"
  assert_ok aoe_install_ddraw g cnc my.ini
  assert_eq foreign "$(cat g/ddraw.dll.orig)" "reinstall does not clobber orig"
}

test_rotate_logs() {
  local i
  for i in 1 2 3 4 5 6 7; do touch -t "20260101000$i" "run-$i.log"; done
  aoe_rotate_logs . 5
  assert_eq 5 "$(ls *.log | wc -l | tr -d ' ')" "kept count"
  assert_fail test -e run-1.log
  assert_ok test -e run-7.log
}

test_rotate_logs_empty_dir() {
  assert_ok aoe_rotate_logs . 5
}

test_is_running() {
  assert_fail aoe_is_running "$T/no-prefix"
}

test_preflight_ok_here() {
  aoe_preflight
  assert_eq 0 "$?" "this M2 Mac with Rosetta passes"
}

test_link_saves_fresh() {
  make_game g
  assert_ok aoe_link_saves g "$T/saves"
  assert_ok test -L g/savegame
  assert_eq "$T/saves" "$(readlink g/savegame)" "link target"
}

test_link_saves_moves_existing() {
  make_game g
  mkdir -p g/savegame
  printf 'old' > g/savegame/a.gam
  assert_ok aoe_link_saves g "$T/saves"
  assert_eq old "$(cat "$T/saves/a.gam")" "existing save moved"
  assert_eq old "$(cat g/savegame/a.gam)" "visible through link"
}

test_link_saves_idempotent() {
  make_game g
  aoe_link_saves g "$T/saves"
  printf 'x' > "$T/saves/b.gam"
  assert_ok aoe_link_saves g "$T/saves"
  assert_ok test -f "$T/saves/b.gam"
}

run_tests
