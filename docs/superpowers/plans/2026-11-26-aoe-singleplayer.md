# AOE Classic Single-Player POC Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `AOE.app` / `AOE.dmg` that runs a user-supplied Age of Empires: Rise of Rome folder on Apple Silicon through a bundled, pinned Wine + cnc-ddraw, with zero leftover processes after exit.

**Architecture:** A bash 3.2 launcher (`Contents/MacOS/AOE`) sources a function library (`lib.sh`). On first run it imports the game folder into `~/Library/Application Support/AOE Classic/`, installs cnc-ddraw into that copy, creates one Wine prefix, and imports the registry. On every run it launches `EMPIRESX.EXE` and kills the prefix's wineserver on exit. Build scripts fetch pinned artifacts, assemble and strip the bundle, then package a DMG.

**Tech Stack:** bash 3.2 (macOS `/bin/bash`), Gcenx `wine-stable-11.0_1` (WoW64, x86_64 under Rosetta 2), cnc-ddraw v7.1.0.0, `hdiutil`, `codesign` (ad-hoc), python3 for the dev-only fixture tool.

**Spec:** `docs/superpowers/specs/2026-11-26-aoe-singleplayer-design.md`

## Global Constraints

- Shell is `#!/bin/bash` and must stay bash 3.2 compatible: no associative arrays, no `${v,,}`, no `mapfile`.
- The app bundle is never written at runtime. All mutable data lives in `${AOE_SUPPORT_DIR:-$HOME/Library/Application Support/AOE Classic}`.
- One Wine prefix: `$AOE_SUPPORT_DIR/wine-prefix`.
- The game executable is never modified. No game files or Microsoft DLLs in the repo, the app, or the DMG.
- Game speed is untouched: `maxgameticks=0` in `ddraw.ini`.
- Pins: Wine `wine-stable-11.0_1-osx64.tar.xz`, sha256 `b50dc50ec7f41d58b115a6b685d4d1315ba3c797bd3aa0f49213f2703cb82388`. cnc-ddraw `v7.1.0.0` `cnc-ddraw.zip`, sha256 recorded on first fetch.
- Fetch stops on any checksum mismatch.
- Keep `dplayx`, `dpwsockx`, `dpnet`, `ws2_32` in the runtime. They are needed for the multiplayer phase.
- User-facing dialogs are in Vietnamese.
- On exit, no process of this app remains: `wineserver -k` runs scoped to our `WINEPREFIX` only.
- Never kill Wine processes outside our prefix.
- Targets (report met / not met): total size < 1 GB, DMG < 700 MB, RAM < 500 MB, CPU avg < 10%, startup < 5 s.

## Review Focus

1. Paths with spaces and non-ASCII characters (`Application Support`, `AOE Classic`, a source folder like `~/Trò chơi/AoE`) work end to end. Test: Task 2 `test_import_path_with_spaces`.
2. Exe name casing varies between copies (`EMPIRESX.EXE`, `empiresx.exe`, `EmpiresX.exe`). Test: Task 2 `test_find_exe_case_insensitive`.
3. Source folder on another volume (APFS clone impossible) still imports by plain copy. Test: Task 2 `test_import_falls_back_without_clone`.
4. Game crashes or is force-quit: the launcher's EXIT trap still runs `wineserver -k`, so no wineserver survives. Test: Task 4 `smoke.sh --kill-game`.
5. A second double-click while the game runs must not start a second copy or a second wineserver. Test: Task 2 `test_is_running` and Task 4 smoke step.

---

### Task 1: Pinned runtime fetch

**Files:**
- Create: `runtime/versions.lock`, `scripts/fetch.sh`, `tests/unit/assert.sh`, `tests/unit/run.sh`, `tests/unit/test_fetch.sh`

**Interfaces:**
- Produces: `runtime/versions.lock`, lines of `name url sha256`. Two names: `wine` and `cncddraw`.
- Produces: `scripts/fetch.sh [--dest DIR]`. Default dest is `runtime/downloads`. Results: `runtime/downloads/wine/` (unpacked Wine tree root containing `bin/wine`) and `runtime/downloads/cnc-ddraw/` (`ddraw.dll`, `Shaders/`).
- Produces: `aoe_verify_sha256 FILE HEX` in `launcher/lib.sh`. Returns 0 on match, 1 otherwise.
- Produces: `tests/unit/assert.sh` with `assert_eq EXP ACT MSG`, `assert_ok CMD...`, `assert_fail CMD...`.
- Produces: `tests/unit/run.sh`. Runs every `tests/unit/test_*.sh` and exits non-zero on any failure.

- [ ] Step 1: Write `test_fetch.sh`:
  - `test_verify_sha256_match`: hash of a temp file passes.
  - `test_verify_sha256_mismatch`: a wrong hash fails.
- [ ] Step 2: Run `tests/unit/run.sh`. Expect FAIL: `aoe_verify_sha256` not defined.
- [ ] Step 3: Implement `aoe_verify_sha256` with `/usr/bin/shasum -a 256`.
- [ ] Step 4: Implement `fetch.sh`:
  - Download with `curl -fL` into a temp file, verify, then unpack.
  - If the `cncddraw` hash in the lock is `PENDING`, compute it and write it into the lock, printing a notice.
- [ ] Step 5: Run tests (PASS), then run `scripts/fetch.sh`. Expect `runtime/downloads/wine/bin/wine` to exist.
- [ ] Step 6: Record in `docs/decisions.md`: the Wine tree layout, where Mono/Gecko/GStreamer live, and the unpacked size.
- [ ] Step 7: Commit: `feat: pinned runtime fetch with checksum verification`.

### Task 2: Launcher library

**Files:**
- Create: `launcher/lib.sh`, `tests/unit/test_lib.sh`

**Interfaces:**
- Consumes: `aoe_verify_sha256` (Task 1).
- Produces, all in `launcher/lib.sh`:
  - `aoe_paths`: exports `AOE_SUPPORT_DIR AOE_GAME_DIR AOE_PREFIX AOE_LOG_DIR AOE_SAVES_DIR`.
  - `aoe_find_exe DIR`: prints the basename of the case-insensitive `empiresx.exe`, or returns 1.
  - `aoe_detect_variant DIR`: prints `trial` if the exe contains `Age of Empires Expansion Trial`, otherwise `full`. Returns 1 if there is no exe.
  - `aoe_game_reg VARIANT WINPATH`: prints REGEDIT4 text for `[HKEY_LOCAL_MACHINE\Software\Wow6432Node\Microsoft\Microsoft Games\<Age of Empires Expansion Trial|Age of Empires Expansion>\1.00]` with `InstallationDirectory`, `EXE Path`, `CDPath`, `AppPath`, `InstallDirectory`. Values are Windows paths with escaped backslashes.
  - `aoe_import_game SRC DEST`: validates the exe, copies with `cp -cR`, falls back to `cp -R`. Returns 1 if there is no exe or DEST already exists.
  - `aoe_install_ddraw GAMEDIR CNCDIR INI`: copies `ddraw.dll`, `Shaders/` and INI. If the game dir already has a `ddraw.dll` that isn't byte-identical to cnc-ddraw's, it is renamed to `ddraw.dll.orig` first.
  - `aoe_preflight`: returns 0 if OK, 10 if not Apple Silicon/Intel, 11 if macOS < 11, 12 if Rosetta is missing. The Rosetta probe is `arch -x86_64 /usr/bin/true`, and only runs on arm64.
  - `aoe_is_running PREFIX`: returns 0 if a process with `EMPIRESX.EXE` in its command line runs under this user, otherwise 1.
  - `aoe_rotate_logs DIR KEEP`: deletes all but the newest KEEP `*.log` files.

- [ ] Step 1: Write `test_lib.sh`, using fake game dirs built in a temp dir. The fake exe is a text file containing the marker string.
  - `test_find_exe_case_insensitive`: `empiresx.exe` and `EmpiresX.exe` are both found.
  - `test_detect_variant`: returns `trial` with the marker present, `full` without it.
  - `test_game_reg_wow6432`: the output contains `Wow6432Node`, the variant key name, and `C:\\AOE\\` escaped.
  - `test_import_path_with_spaces`: works with SRC `"$T/Trò chơi/AoE"` and DEST `"$T/AOE Classic/game"`.
  - `test_import_rejects_missing_exe`.
  - `test_import_falls_back_without_clone`: sets `AOE_CP_CLONE_FLAG=-X` (an invalid flag) so the clone fails; the import still succeeds.
  - `test_install_ddraw_preserves_foreign`: an existing different `ddraw.dll` ends up as `ddraw.dll.orig`.
  - `test_rotate_logs`: 7 logs with keep 5 leaves 5.
  - `test_is_running`: false when nothing is running.
- [ ] Step 2: Run `tests/unit/run.sh`. Expect FAIL.
- [ ] Step 3: Implement `lib.sh`. `AOE_CP_CLONE_FLAG` defaults to `-c` and exists only so the fallback can be tested.
- [ ] Step 4: Run `tests/unit/run.sh`. Expect PASS.
- [ ] Step 5: Commit: `feat: launcher library (import, registry, preflight, ddraw install)`.

### Task 3: Config, launcher entrypoint, trial fixture, first POC run

**Files:**
- Create: `config/wine/aoe.reg`, `config/ddraw/ddraw.ini`, `launcher/AOE`, `launcher/Info.plist`, `tests/fixtures/fetch-trial.sh`, `tests/fixtures/carve_cab.py`

**Interfaces:**
- Consumes: all of `lib.sh` (Task 2) and `runtime/downloads/*` (Task 1).
- Produces: `launcher/AOE`. It resolves `RES` from `$AOE_RESOURCES` if set, else `"$(dirname "$0")/../Resources"`. The Wine binary is `$RES/wine/bin/wine`.
- Produces: env `AOE_IMPORT_FROM=DIR`, which skips the folder-picker dialog (used by tests and benchmark).
- Produces: `tests/fixtures/fetch-trial.sh DEST`. It downloads archive.org `AgeofEmpiresTheRiseofRome_1020/msaoex.zip`, verifies sha256 `95d4639a3039de28a72a96250d52670f42a1adace8f6b3cd21db29e6bcbd1b77`, carves the MSCF cabinet, and extracts it with `bsdtar` into DEST.

**`config/wine/aoe.reg` content:**
- `AppDefaults\EMPIRESX.EXE\DllOverrides` and `AppDefaults\Empires.exe\DllOverrides` set `"ddraw"="native,builtin"`.
- `Mac Driver` sets `LeftOptionIsAlt`/`RightOptionIsAlt`=`y`.
- `WineDbg` sets `ShowCrashDialog`=dword:0.

**`config/ddraw/ddraw.ini`:**
- `[ddraw]`: `renderer=opengl`, `maxgameticks=0`, `maxfps=60`, `windowed=true`, `fullscreen=true` (borderless upscaled, toggle with Alt+Enter), `savesettings=1`.
- `[empiresx]`: copied verbatim from cnc-ddraw: `nonexclusive=true`, `adjmouse=true`, `resolutions=2`.

**Launcher flow:** see spec §6.
- Wine env: `WINEPREFIX=$AOE_PREFIX`, `WINEDEBUG=-all`, `WINEDLLOVERRIDES="mscoree,mshtml=;winemenubuilder.exe=d"`.
- `trap` on EXIT runs `"$RES/wine/bin/wineserver" -k` with our `WINEPREFIX`.
- The game dir is mapped as drive `D:` with type `cdrom` via the `[Software\Wine\Drives]` registry entry and the `dosdevices/d:` symlink.

**Steps:**
- [ ] Step 1: Write the fixture scripts, then run `tests/fixtures/fetch-trial.sh "$SCRATCH/ror-trial"`. Expect 46 files including `EMPIRESX.EXE`.
- [ ] Step 2: Write the configs, `launcher/AOE` and `Info.plist`. `Info.plist` has bundle id `local.aoe-classic`, `LSMinimumSystemVersion` 11.0, and `NSLocalNetworkUsageDescription` in Vietnamese.
- [ ] Step 3: Run `bash -n launcher/AOE`. Expect no output.
- [ ] Step 4: POC run:
  - Launch with `AOE_RESOURCES` pointing at a dev staging dir (`runtime/downloads/wine` → `wine`, plus `config`, `cnc-ddraw`), with `AOE_SUPPORT_DIR="$SCRATCH/support"` and `AOE_IMPORT_FROM=<trial>`.
  - Wait about 25 s, then `screencapture`.
  - Expect the RoR main menu on screen and `loaddll` showing a native ddraw. Use a one-off run with `WINEDEBUG=+loaddll` if needed.
- [ ] Step 5: Debug loop until the main menu shows: registry keys, CD check, renderer. Record every finding in `docs/decisions.md`.
- [ ] Step 5b: Saves: if the game accepts a symlinked `savegame/` (save → quit → relaunch → load works), link `$AOE_GAME_DIR/savegame` → `$AOE_SAVES_DIR`. Otherwise leave saves in the game copy and note it in decisions.md.
- [ ] Step 6: Exit the game, then confirm no `wine`/`wineserver` process from our prefix survives (`ps` check against the PIDs recorded at launch).
- [ ] Step 7: Commit: `feat: launcher entrypoint, Wine/cnc-ddraw config, trial fixture`.

### Task 4: App bundle build + smoke test

**Files:**
- Create: `scripts/build.sh`, `scripts/strip-list.txt`, `scripts/cleanup.sh`, `tests/gameplay/smoke.sh`

**Interfaces:**
- Consumes: `runtime/downloads/*`, `launcher/*`, `config/*`.
- Produces: `scripts/build.sh` writes `dist/AOE.app` with:
  - `Contents/MacOS/AOE`
  - `Contents/Resources/{lib.sh,wine/,cnc-ddraw/,config/}`
  - `Contents/Info.plist`
  - Strips the paths in `strip-list.txt` (relative to `Resources/wine`), then signs ad-hoc with `codesign --force --deep -s -`.
- Produces: `scripts/cleanup.sh`. Runs `wineserver -k` for `$AOE_PREFIX` only, then lists survivors.
- Produces: `tests/gameplay/smoke.sh [--kill-game]`:
  - Opens `dist/AOE.app` with a temp `AOE_SUPPORT_DIR` and `AOE_IMPORT_FROM`, waits for `EMPIRESX.EXE`, then screenshots to `tests/gameplay/out/`.
  - Then quits the game. `--kill-game` sends SIGKILL to the game process instead of a clean exit.
  - Asserts zero survivors in our prefix within 10 s.
  - Also launches a second time while running and asserts that only one `EMPIRESX.EXE` exists.

**Steps:**
- [ ] Step 1: Write `smoke.sh`. Run it before the build exists: expect FAIL "dist/AOE.app missing".
- [ ] Step 2: Write `build.sh`. Leave `strip-list.txt` empty for now, then build.
- [ ] Step 3: Run `smoke.sh` and `smoke.sh --kill-game`. Expect PASS plus a menu screenshot.
- [ ] Step 4: Clean-machine static check: `otool -L` over every Mach-O in the bundle shows no `/opt/homebrew` and no `/usr/local`. Run the launcher under `env -i HOME="$HOME" PATH=/usr/bin:/bin`.
- [ ] Step 5: Commit: `feat: AOE.app build and smoke test`.

### Task 5: Size optimization + benchmark

**Files:**
- Create: `scripts/benchmark.sh`, `tests/performance/` results, `docs/benchmark-report.md`
- Modify: `scripts/strip-list.txt`

**Interfaces:**
- Consumes: `build.sh`, `smoke.sh`.
- Produces: `scripts/benchmark.sh [--seconds N]`. It writes `tests/performance/<date>.txt` containing:
  - `du` sizes for the app, `wine/`, the prefix, the game copy, and the DMG if present.
  - Time from launch to `EMPIRESX.EXE` process start.
  - RSS and %CPU of the app's process tree, sampled every 1 s with `ps` for N s (avg/max).
  - Processes still alive 10 s after exit.

**Steps:**
- [ ] Step 1: Write `benchmark.sh` and take a baseline run on the unstripped build.
- [ ] Step 2: Add strip candidates one group at a time:
  1. wine-mono
  2. wine-gecko
  3. GStreamer
  4. d3d10/11/12, dxgi, vulkan, winevulkan, MoltenVK
  5. debug/static libs and headers
  6. unused programs

  After each group: rebuild, run `smoke.sh`, check that the trial intro video and sound play (ask the user if a human ear is needed), then commit. Revert a group if the smoke test fails. Never strip the DirectPlay/winsock DLLs from Global Constraints.
- [ ] Step 3: Final benchmark. Write `docs/benchmark-report.md` with Measured / Inferred / Not met columns covering every spec §11 item. Anything that wasn't measured is labelled as not measured. Also create `tests/gameplay/checklist.md` with the spec §11 gameplay items, each with a status column (PASS / FAIL / NOT TESTED, plus tester and date).
- [ ] Step 4: Commit: `perf: strip unused runtime, add benchmark report`.

### Task 6: DMG + docs

**Files:**
- Create: `scripts/package.sh`, `README.md`, `docs/install.md`, `docs/troubleshooting.md`, `docs/uninstall.md`, `docs/licenses/{WINE-LGPL.txt,CNC-DDRAW-MIT.txt,SOURCES.md}`, `LICENSE`
- Modify: `launcher/Info.plist` (version)

**Interfaces:**
- Consumes: `dist/AOE.app`.
- Produces: `scripts/package.sh [--sign "Developer ID…"]`:
  - Writes `dist/AOE.dmg` as `hdiutil create -format ULMO` from a staging folder holding `AOE.app` plus an `Applications` symlink.
  - With `--sign`: hardened runtime + notarytool. Without it: ad-hoc only.

**Steps:**
- [ ] Step 1: Write `package.sh` and run it. Expect `dist/AOE.dmg` < 700 MB. Mount it and check that `AOE.app` opens via `smoke.sh` pointed at the mounted path.
- [ ] Step 2: Write the docs in Vietnamese: install (Open Anyway step), troubleshooting (logs path, `cleanup.sh`), uninstall (two paths to delete). `SOURCES.md` links the Wine source for tag `wine-11.0` and the cnc-ddraw `v7.1.0.0` source.
- [ ] Step 3: Commit: `feat: DMG packaging and user docs`.
