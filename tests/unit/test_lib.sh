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

make_dplay_redist() {
  python3 -I - "$1" <<'PY'
import sys
open(sys.argv[1], "wb").write(b"MZ sfx stub")
PY
}

fake_cab_extract() {
  mkdir -p "$2"
  local f
  for f in DPLAYX.DLL DPWSOCKX.DLL DPMODEMX.DLL DPLAYSVR.EXE LICENSE.TXT; do printf 'ms %s' "$f" > "$2/$f"; done
}

test_install_dplay_copies_native_files() {
  make_game g
  : > g/dplay60a.exe
  mkdir -p pfx/drive_c/windows/syswow64
  printf 'Wine builtin DLL' > pfx/drive_c/windows/syswow64/dpwsockx.dll
  AOE_DPLAY_EXTRACT=fake_cab_extract aoe_install_dplay g pfx
  assert_eq 0 "$?" "install status"
  assert_eq "ms DPWSOCKX.DLL" "$(cat pfx/drive_c/windows/syswow64/dpwsockx.dll)" "dpwsockx replaced"
  assert_eq "ms DPLAYX.DLL" "$(cat pfx/drive_c/windows/syswow64/dplayx.dll)" "dplayx"
  assert_eq "ms DPMODEMX.DLL" "$(cat pfx/drive_c/windows/syswow64/dpmodemx.dll)" "dpmodemx"
  assert_eq "ms DPLAYSVR.EXE" "$(cat pfx/drive_c/windows/syswow64/dplaysvr.exe)" "dplaysvr"
  assert_ok aoe_has_native_dplay pfx
}

test_install_dplay_finds_any_case() {
  make_game g
  : > g/DPLAY60A.EXE
  mkdir -p pfx/drive_c/windows/syswow64
  AOE_DPLAY_EXTRACT=fake_cab_extract aoe_install_dplay g pfx
  assert_eq 0 "$?" "upper-case installer found"
}

test_install_dplay_missing_redist() {
  make_game g
  mkdir -p pfx/drive_c/windows/syswow64
  aoe_install_dplay g pfx
  assert_eq 2 "$?" "no dplay60a.exe -> 2"
  assert_fail aoe_has_native_dplay pfx
}

test_has_native_dplay_rejects_builtin() {
  mkdir -p pfx/drive_c/windows/syswow64
  printf 'xx Wine builtin DLL xx' > pfx/drive_c/windows/syswow64/dpwsockx.dll
  assert_fail aoe_has_native_dplay pfx
}

test_dplay_reg_scoped_to_game() {
  local reg
  reg=$(aoe_dplay_reg)
  assert_ok grep -qF 'AppDefaults\EMPIRESX.EXE\DllOverrides]' <<<"$reg"
  assert_ok grep -qF '"dplayx"="native,builtin"' <<<"$reg"
  assert_ok grep -qF '"dpwsockx"="native,builtin"' <<<"$reg"
  assert_ok grep -qF '"dpmodemx"="native,builtin"' <<<"$reg"
  assert_ok grep -qF 'AppDefaults\dplaysvr.exe\DllOverrides]' <<<"$reg"
  assert_fail grep -qF '[HKEY_CURRENT_USER\Software\Wine\DllOverrides]' <<<"$reg"
}

test_mp_defaults_reg() {
  local reg
  reg=$(aoe_mp_reg trial 'Tên "Anh"\x')
  assert_ok grep -qF '[HKEY_CURRENT_USER\Software\Microsoft\Microsoft Games\Age of Empires Expansion Trial\1.00]' <<<"$reg"
  assert_ok grep -qF '"Default Age Of Empires Multiplayer Service"="Internet TCP/IP Connection For DirectPlay"' <<<"$reg"
  assert_ok grep -qF '"Default Age Of Empires Player Name"="Tên Anhx"' <<<"$reg"
}

test_cab_extract_real_carver() {
  printf 'junkMSCF\0\0\0\0' > fake.exe
  assert_fail aoe_dplay_cab_extract fake.exe out
}

no_spotlight() { return 0; }

test_find_game_candidates_scans_common_dirs() {
  make_game "$T/home/Games/AoE"
  make_game "$T/home/Downloads/Đế chế/RoR" empiresx.exe
  mkdir -p "$T/home/Documents/empty"
  local out
  out=$(HOME="$T/home" AOE_SPOTLIGHT=no_spotlight aoe_find_game_candidates)
  assert_ok grep -qxF "$T/home/Games/AoE" <<<"$out"
  assert_ok grep -qxF "$T/home/Downloads/Đế chế/RoR" <<<"$out"
  assert_eq 2 "$(grep -c . <<<"$out")" "exactly two candidates"
}

test_find_game_candidates_skips_own_copy() {
  make_game "$T/support/game"
  make_game "$T/home/Games/AoE"
  local out
  out=$(HOME="$T/home" AOE_SUPPORT_DIR="$T/support" AOE_SPOTLIGHT=true bash -c ". '$HERE/../../launcher/lib.sh'; aoe_paths; aoe_find_game_candidates")
  assert_fail grep -qF "$T/support/game" <<<"$out"
  assert_ok grep -qxF "$T/home/Games/AoE" <<<"$out"
}

fake_spotlight() { printf '%s\n' "$T/spot/AoE/EMPIRESX.EXE" "$T/spot/AoE/EMPIRESX.EXE" "/nonexistent/EMPIRESX.EXE"; }

test_find_game_candidates_uses_spotlight_and_dedups() {
  make_game "$T/spot/AoE"
  mkdir -p "$T/home"
  local out
  out=$(HOME="$T/home" AOE_SPOTLIGHT=fake_spotlight aoe_find_game_candidates)
  assert_eq "$T/spot/AoE" "$out" "one deduped existing spotlight hit"
}

test_find_game_candidates_none() {
  mkdir -p "$T/home"
  local out
  out=$(HOME="$T/home" AOE_SPOTLIGHT=no_spotlight aoe_find_game_candidates)
  assert_eq "" "$out" "no candidates"
}

test_find_game_candidates_prefers_full_over_trial() {
  make_game "$T/home/Games/Trial" EMPIRESX.EXE "Age of Empires Expansion Trial"
  make_game "$T/home/Games/Full" EMPIRESX.EXE "Age of Empires Expansion"
  local out
  out=$(HOME="$T/home" AOE_SPOTLIGHT=no_spotlight aoe_find_game_candidates)
  assert_eq "$T/home/Games/Full" "$(head -1 <<<"$out")" "full version listed first"
}

test_game_key_read_from_exe() {
  make_game full EMPIRESX.EXE 'x Software\Microsoft\Microsoft Games\Age of Empires Expansion\1.0 y'
  make_game trial EMPIRESX.EXE 'x Software\Microsoft\Microsoft Games\Age of Empires Expansion Trial\1.00 Age of Empires Expansion Trial y'
  make_game bare EMPIRESX.EXE 'nothing'
  assert_eq 'Age of Empires Expansion\1.0' "$(aoe_game_key full)" "full key"
  assert_eq 'Age of Empires Expansion Trial\1.00' "$(aoe_game_key trial)" "trial key"
  assert_eq 'Age of Empires Expansion\1.0' "$(aoe_game_key bare)" "fallback key"
}

test_game_reg_uses_exe_key() {
  make_game full EMPIRESX.EXE 'Software\Microsoft\Microsoft Games\Age of Empires Expansion\1.0'
  local reg
  reg=$(aoe_game_reg_for full 'C:\AOE\')
  assert_ok grep -qF 'Wow6432Node\Microsoft\Microsoft Games\Age of Empires Expansion\1.0]' <<<"$reg"
  assert_ok grep -qF '"EXE Path"="C:\\AOE\\"' <<<"$reg"
}

test_mp_reg_uses_exe_key() {
  make_game full EMPIRESX.EXE 'Software\Microsoft\Microsoft Games\Age of Empires Expansion\1.0'
  local reg
  reg=$(aoe_mp_reg_for full 'An')
  assert_ok grep -qF '[HKEY_CURRENT_USER\Software\Microsoft\Microsoft Games\Age of Empires Expansion\1.0]' <<<"$reg"
  assert_ok grep -qF '"Default Age Of Empires Player Name"="An"' <<<"$reg"
}

test_find_exe_prefers_plain_name() {
  make_game g Empiresx.exe
  printf 'x' > g/EmpiresxM.exe
  printf 'x' > g/Empiresxhd.exe
  assert_eq Empiresx.exe "$(aoe_find_exe g)" "plain empiresx.exe chosen"
}

test_retire_game_keeps_old_copy() {
  make_game "$T/sup/game" EMPIRESX.EXE "Age of Empires Expansion Trial"
  local moved
  moved=$(aoe_retire_game "$T/sup/game")
  assert_eq 0 "$?" "retire status"
  assert_fail test -e "$T/sup/game"
  assert_ok test -f "$moved/EMPIRESX.EXE"
  case "$moved" in "$T/sup/game-old-"*) ;; *) assert_eq "$T/sup/game-old-*" "$moved" "retired path" ;; esac
}

test_full_upgrade_candidate() {
  make_game "$T/home/Games/Full" Empiresx.exe "Age of Empires Expansion"
  make_game "$T/sup/game" EMPIRESX.EXE "Age of Empires Expansion Trial"
  local out
  out=$(HOME="$T/home" AOE_SPOTLIGHT=true AOE_GAME_DIR="$T/sup/game" aoe_full_upgrade_candidate)
  assert_eq "$T/home/Games/Full" "$out" "full found while trial imported"
}

test_no_upgrade_when_already_full() {
  make_game "$T/home/Games/Full2" Empiresx.exe "Age of Empires Expansion"
  make_game "$T/sup/game" EMPIRESX.EXE "Age of Empires Expansion"
  local out
  out=$(HOME="$T/home" AOE_SPOTLIGHT=true AOE_GAME_DIR="$T/sup/game" aoe_full_upgrade_candidate)
  assert_eq "" "$out" "no offer when full already imported"
}

test_neutralize_local_dplay_renames_game_copies() {
  make_game g
  printf 'ego dplayx' > g/dplayx.dll
  printf 'ego dpwsockx' > g/DPWSOCKX.DLL
  aoe_neutralize_local_dplay g
  assert_eq 0 "$?" "status"
  assert_fail test -e g/dplayx.dll
  assert_fail test -e g/DPWSOCKX.DLL
  assert_eq "ego dplayx" "$(cat g/dplayx.dll.ego-disabled)" "dplayx kept"
  assert_eq "ego dpwsockx" "$(cat g/DPWSOCKX.DLL.ego-disabled)" "dpwsockx kept"
}

test_neutralize_local_dplay_noop_when_absent() {
  make_game g
  assert_ok aoe_neutralize_local_dplay g
  assert_eq "" "$(ls g | grep -i ego-disabled)" "nothing renamed"
}

test_neutralize_local_dplay_idempotent() {
  make_game g
  printf 'a' > g/dplayx.dll
  aoe_neutralize_local_dplay g
  printf 'b' > g/dplayx.dll
  aoe_neutralize_local_dplay g
  assert_eq a "$(cat g/dplayx.dll.ego-disabled)" "first backup preserved"
  assert_fail test -e g/dplayx.dll
}

test_dplay_reg_removes_modem_and_serial_providers() {
  local reg
  reg=$(aoe_dplay_reg)
  assert_ok grep -qF '[-HKEY_LOCAL_MACHINE\Software\Wow6432Node\Microsoft\DirectPlay\Service Providers\Modem Connection For DirectPlay]' <<<"$reg"
  assert_ok grep -qF '[-HKEY_LOCAL_MACHINE\Software\Wow6432Node\Microsoft\DirectPlay\Service Providers\Serial Connection For DirectPlay]' <<<"$reg"
  assert_ok grep -qF '[-HKEY_LOCAL_MACHINE\Software\Microsoft\DirectPlay\Service Providers\Modem Connection For DirectPlay]' <<<"$reg"
  assert_fail grep -qF 'Internet TCP/IP Connection For DirectPlay]' <<<"$reg"
}

test_dplay_reg_stale_when_wine_update_restores_modem() {
  mkdir -p pfx
  printf '[Software\\\\Microsoft\\\\DirectPlay\\\\Service Providers\\\\Internet TCP/IP Connection For DirectPlay] 1\n' > pfx/system.reg
  assert_fail aoe_dplay_reg_stale pfx
  printf '[Software\\\\Wow6432Node\\\\Microsoft\\\\DirectPlay\\\\Service Providers\\\\Modem Connection For DirectPlay] 1\n' >> pfx/system.reg
  assert_ok aoe_dplay_reg_stale pfx
}

fake_screens_two() { printf '0 0 1440 900 1\n-2560 -499 2560 1440 0\n'; }
fake_screens_one() { printf '0 0 1440 900 1\n'; }

test_external_screen_picks_largest_non_main() {
  assert_eq "-2560 -499 2560 1440" "$(AOE_SCREENS=fake_screens_two aoe_external_screen)" "dell rect"
}

test_external_screen_none_with_single_display() {
  AOE_SCREENS=fake_screens_one aoe_external_screen >/dev/null
  assert_eq 1 "$?" "no external"
}

test_apply_screen_writes_window_rect() {
  printf '[ddraw]\nrenderer=opengl\nwindowed=false\nfullscreen=true\nposX=5\n\n[empiresx]\nresolutions=2\n' > d.ini
  aoe_apply_screen d.ini "-2560 -499 2560 1440"
  assert_eq "windowed=true" "$(grep '^windowed=' d.ini)" "borderless windowed"
  assert_eq "fullscreen=false" "$(grep '^fullscreen=' d.ini)" "no main-screen fullscreen"
  assert_eq "border=false" "$(grep '^border=' d.ini)" "no border"
  assert_eq "posX=-2560" "$(grep '^posX=' d.ini)" "x"
  assert_eq "posY=-499" "$(grep '^posY=' d.ini)" "y"
  assert_eq "width=2560" "$(grep '^width=' d.ini)" "w"
  assert_eq "height=1440" "$(grep '^height=' d.ini)" "h"
  assert_eq 1 "$(grep -c '^posX=' d.ini)" "posX not duplicated"
  assert_eq "resolutions=2" "$(sed -n '/^\[empiresx\]/,$p' d.ini | grep '^resolutions=')" "game section untouched"
  assert_eq "" "$(sed -n '/^\[empiresx\]/,$p' d.ini | grep '^posX=')" "keys only in [ddraw]"
}

test_apply_screen_main_restores_fullscreen() {
  printf '[ddraw]\nwindowed=true\nfullscreen=false\nborder=false\nposX=-2560\nposY=-499\nwidth=2560\nheight=1440\n' > d.ini
  aoe_apply_screen d.ini ""
  assert_eq "fullscreen=true" "$(grep '^fullscreen=' d.ini)" "fullscreen on main"
  assert_eq "" "$(grep '^posX=' d.ini)" "posX removed"
  assert_eq "" "$(grep '^width=' d.ini)" "width removed"
}

test_apply_screen_handles_crlf_ini() {
  printf '; hdr\r\n[ddraw]\r\nwindowed=false\r\nfullscreen=true\r\nsavesettings=1\r\n[empiresx]\r\nresolutions=2\r\n' > d.ini
  aoe_apply_screen d.ini "-2560 -499 2560 1440"
  assert_eq 1 "$(grep -c '^posX=-2560' d.ini)" "posX written into CRLF ini"
  assert_eq 1 "$(grep -c '^fullscreen=false' d.ini)" "fullscreen replaced"
  assert_eq 0 "$(grep -c $'\r' d.ini)" "normalized to LF"
}

test_apply_screen_disables_savesettings() {
  printf '[ddraw]\nsavesettings=1\n' > d.ini
  aoe_apply_screen d.ini "-2560 -499 2560 1440"
  assert_eq "savesettings=0" "$(grep '^savesettings=' d.ini)" "launcher owns window placement"
}

fake_hotkeys() {
  local mode="$1" k on=""
  shift
  for k in "$@"; do
    case "$mode" in
      off) grep -vx "$k" "$T/hk-on" > "$T/hk-tmp"; mv "$T/hk-tmp" "$T/hk-on" ;;
      on) grep -qx "$k" "$T/hk-on" || echo "$k" >> "$T/hk-on" ;;
    esac
    grep -qx "$k" "$T/hk-on" && on="$on $k"
  done
  echo "$mode $*" >> "$T/hk-calls"
  printf '%s' "${on# }"
}

test_disable_hotkeys_records_and_turns_off_show_desktop() {
  printf '36\n37\n' > "$T/hk-on"
  AOE_HOTKEYS=fake_hotkeys aoe_disable_hotkeys "$T/hk-state"
  assert_eq 0 "$?" "status"
  assert_eq "36 37" "$(cat "$T/hk-state")" "recorded what was on"
  assert_eq "" "$(cat "$T/hk-on")" "show desktop off while playing"
}

test_restore_hotkeys_reenables_only_what_aoe_disabled() {
  printf '37\n' > "$T/hk-on"
  AOE_HOTKEYS=fake_hotkeys aoe_disable_hotkeys "$T/hk-state"
  AOE_HOTKEYS=fake_hotkeys aoe_restore_hotkeys "$T/hk-state"
  assert_eq 0 "$?" "status"
  assert_eq "37" "$(cat "$T/hk-on")" "user-disabled 36 stays off"
  assert_fail test -e "$T/hk-state"
}

test_restore_hotkeys_noop_without_state() {
  printf '36\n' > "$T/hk-on"
  : > "$T/hk-calls"
  AOE_HOTKEYS=fake_hotkeys aoe_restore_hotkeys "$T/none"
  assert_eq 0 "$?" "status"
  assert_eq "" "$(cat "$T/hk-calls")" "no hotkey call"
}

test_disable_hotkeys_keeps_state_left_by_crash() {
  : > "$T/hk-on"
  printf '36 37' > "$T/hk-state"
  AOE_HOTKEYS=fake_hotkeys aoe_disable_hotkeys "$T/hk-state"
  AOE_HOTKEYS=fake_hotkeys aoe_restore_hotkeys "$T/hk-state"
  assert_eq "36 37" "$(sort "$T/hk-on" | tr '\n' ' ' | sed 's/ $//')" "hotkeys from a crashed run re-enabled"
}

test_disable_hotkeys_nothing_on_writes_no_state() {
  : > "$T/hk-on"
  AOE_HOTKEYS=fake_hotkeys aoe_disable_hotkeys "$T/hk-state"
  assert_eq 0 "$?" "status"
  assert_fail test -e "$T/hk-state"
}

run_tests
