# Technical decisions

Ghi lại các quyết định kỹ thuật: nguyên nhân và dữ liệu đo được. Mới nhất ở cuối.

## 2026-11-26: Runtime Wine (Gcenx wine-stable 11.0_1)

- Tarball: `Wine Stable.app/Contents/Resources/wine/{bin,lib,share}`. `fetch.sh` lấy thư mục `wine/` ra.
- Kích thước (đo thật, chưa bỏ gì):

  | Thành phần | Dung lượng |
  |---|---|
  | Tarball | 177 MB |
  | Đã giải nén | 711 MB |
  | `share/wine/gecko` | 236 MB |
  | `share/wine/mono` | 104 MB |
  | `lib/wine/i386-windows` | 150 MB |
  | `lib/wine/x86_64-windows` | 154 MB |
  | `lib/*.dylib` (95 file, gồm ICU 31 MB và MoltenVK) | 50 MB |
  | `nls` | 10 MB |
  | `fonts` | 0.9 MB |

- Bản `wine-stable` 11.0_1 **không** kèm `GStreamer.framework`. Bản devel/staging thì có. Vì vậy GStreamer không có trong danh sách cần bỏ.
- Binary là Mach-O x86_64, chạy qua Rosetta 2. `bin/wine` chỉ link `libSystem`, còn các dylib phụ thuộc nằm trong `lib/`. Bản này dùng được trên máy không có Homebrew; kiểm tra lại bằng `otool` ở Task 4.
- Gecko và Mono chiếm 340 MB nhưng AoE không cần. Đây là ứng viên bỏ đầu tiên (Task 5).

## 2026-11-26: cnc-ddraw v7.1.0.0

- GitHub release không công bố digest. SHA-256 lần tải đầu là `0b13ab89a64c9918189b1dadd449ef6ed3cb3b7b19cabd96d8adbd95505bb908`, đã ghim vào `runtime/versions.lock`.
- Zip gồm `ddraw.dll`, `ddraw.ini`, `Shaders/` và `cnc-ddraw config.exe`. File `config.exe` là GUI cấu hình, không cần nên không đóng gói.

## 2026-11-26: Lần chạy POC đầu tiên (RoR Trial, Wine 11.0 + cnc-ddraw)

- **Tên file trong bản trial.** CAB của bộ cài trial lưu tên 8.3 (`LANGUA~1.DLL`, `FIRSTP~1.CPX`, `MULTIP~1.SCX`), còn bộ cài đổi sang tên dài khi cài. Nếu thiếu `languagex.dll` thì game hiện hộp thoại trống ("Unable to find the language specific dll") rồi dừng. `tests/fixtures/fetch-trial.sh` làm lại bước đổi tên đó. Bản full đã cài sẵn thì có sẵn tên dài.
- **Kết quả chạy.**
  - `DDRAW.dll` nạp bản native (cnc-ddraw), qua override AppDefaults.
  - Game mở toàn màn hình 1440x900. Anh thấy hộp thoại lỗi TCP/IP bên dưới, nghĩa là game đã chạy tới phần giao diện. Màn hình menu chính chưa được xác nhận bằng ảnh chụp, vì terminal chưa có quyền Screen Recording.
  - Lỗi `NtUserChangeDisplaySettings … returned -2` không gây hỏng: cnc-ddraw tự lo việc đổi chế độ màn hình.
- **Multiplayer (đã biết trước, để phase sau).**
  - Create TCP/IP game báo "Unable to create game… connect to the internet".
  - Log: `dplay:DP_ReadConnections no service providers?` và `DP_InitializeDPSP … DPERR_UNAVAILABLE`, khớp với việc dpwsockx của Wine chưa hỗ trợ tạo phòng.
  - Tham khảo: dự án DucLong06/aoe-linux (MIT, Linux, cập nhật 2026-11-25) cài DirectPlay native từ `Dplay60a.exe` có sẵn trong thư mục game và báo LAN chạy được. Đây là hướng cho phase 3. Dự án đó còn phát link Google Drive chứa file game; mình **không dùng** link đó.
- **Đo nhanh (chưa phải benchmark chính thức).**
  - RSS của EMPIRESX.EXE từ 47 đến 87 MB. Cả cây tiến trình (wineserver + 2 winedevice + game) dưới 110 MB.
  - CPU của game có lúc 16.8% khi ở màn hình multiplayer. Task 5 cần đo kỹ.

## 2026-11-26: AOE.app build (chưa lược bớt)

- Build xong `dist/AOE.app`, dung lượng 668 MB. Ký ad-hoc, `codesign --verify --deep` đạt.
- Smoke test (đo thật) đều đạt ở ba chế độ: thoát bình thường, `--kill-game` (SIGKILL), và `env -i` với PATH tối thiểu không có Homebrew. Cả ba đều kiểm tra:
  - game sống ít nhất 30 giây và không hiện hộp thoại lỗi;
  - mở app lần hai không sinh thêm bản game thứ hai;
  - sau khi thoát không còn tiến trình Wine nào.
- Quét `otool -L` cả bundle: chỉ có `libSDL2-2.0.0.dylib`, và chỉ có install-name (ID) của chính nó trỏ về `/opt/local/lib`. ID đó không ảnh hưởng khi dylib được nạp, nên không phụ thuộc gì vào máy. Không có tham chiếu nào tới `/opt/homebrew` hay `/usr/local`.
- Chưa test trên Mac sạch vì anh không có máy thứ hai. Việc "chạy được trên máy không có Homebrew" hiện là **suy luận**, dựa trên `otool` và lần chạy `env -i`.

## 2026-11-26: LAN — DirectPlay chính hãng từ dplay60a.exe

- **Nguyên nhân lỗi "Unable to create game".**
  - Dù prefix đã có registry Service Providers ở cả hai nhánh 64-bit và Wow6432Node, `dpwsockx` builtin của Wine vẫn báo `DP_InitializeDPSP DPERR_UNAVAILABLE`.
  - Mã nguồn Wine ghi thẳng: `session creation is not yet supported`.
- **Giải pháp.** Dùng DirectPlay 6.0a của Microsoft, có sẵn trong thư mục game (`dplay60a.exe`).
  - Lấy file CAB nằm trong `dplay60a.exe` bằng `tools/carve_cab.py`, giải nén bằng `bsdtar`. Không chạy bộ cài.
  - Chép `dplayx.dll`, `dpwsockx.dll`, `dpmodemx.dll`, `dplaysvr.exe` vào `syswow64` của prefix.
  - Override `native,builtin` chỉ áp cho `EMPIRESX.EXE`, `Empires.exe` và `dplaysvr.exe` (AppDefaults), không áp toàn cục.
- **Pháp lý.** `LICENSE.TXT` của redist cho phép dùng "in conjunction with the application for which its use is intended". Launcher lấy DLL từ chính bản game người dùng nhập vào, không đóng gói DLL Microsoft vào app/DMG, nên khớp yêu cầu §9 của spec.
- **Mặc định multiplayer.** Ghi `Default Age Of Empires Multiplayer Service` = `Internet TCP/IP Connection For DirectPlay` (đây chính là kiểu kết nối LAN), tên người chơi lấy từ tên tài khoản macOS. Tất cả vào `HKCU\Software\Microsoft\Microsoft Games\<variant>\1.00`, cùng key game tự ghi cài đặt.
- **Đo thật.** Sau khi cài, log game có `DPLAYX.dll … native`, lỗi `no service providers` / `DPERR_UNAVAILABLE` không còn, smoke test đạt.
- **Chưa kiểm thử:** tạo phòng thật, Windows ↔ Mac, nhiều máy Mac. Multiplayer vẫn **CHƯA HOÀN THÀNH** cho tới khi có kết quả test thật.
- Tham khảo: DucLong06/aoe-linux (MIT) dùng cùng cách và báo LAN chạy được trên Linux.

## 2026-11-26: Tự tìm game, tên app, icon

- **Tự tìm game (lần mở đầu).** Spotlight (`mdfind -onlyin $HOME`, tìm `empiresx.exe` không phân biệt hoa thường) trước. Sau đó quét `~/Games`, `~/Downloads`, `~/Desktop`, `~/Documents`, `/Applications`, sâu tối đa 4 cấp, phòng khi Spotlight bị tắt.
  - Kết quả được khử trùng lặp, bỏ bản sao của chính app, xếp bản full trước bản trial.
  - Có 1 bản: hỏi "Dùng bản này?". Có nhiều bản: cho chọn trong danh sách. Không có bản nào, hoặc anh bấm "Chọn thư mục khác…": mở ô chọn thư mục như cũ.
  - Đo thật trên máy dev: 0,4 giây.
- **Tên app.** `AOE Classic.app`, `CFBundleName` = "AOE Classic". Trước đó tên là `AOE.app`, khó tìm.
- **Icon.** Tự vẽ bằng `launcher/icon/make-icon.swift` (bức tường thành và chữ AOE, nền đỏ sẫm). Không lấy icon từ EMPIRESX.EXE vì đó là tài sản Microsoft, cũng không dùng logo WineHQ.

## 2026-11-26: Bản game anh tải từ EGO (`~/Downloads/AOEFULL`)

- **Nhận diện.**
  - `Empiresx.exe` là bản đầy đủ RoR, key `Microsoft Games\Age of Empires Expansion\1.0`. Bản trial dùng `…Trial\1.00`, nên launcher giờ **đọc key thẳng từ exe** thay vì đoán.
  - Thư mục có 8 bản exe (`M`, `hd`, `r`…). Launcher chọn `Empiresx.exe`.
- **EGO đã sửa exe.** Bảng import của `Empiresx.exe` gọi thêm:
  - `ExWE.dll`: `InitExWE`, màn hình MP setup, lưu/nạp cài đặt.
  - `EGOPlay.dll`: `lpif`/`giif`/`zif`/`apif`/`apgpiif`.
  - `Service.dll`: thư viện curl, OpenSSL, LOGIN.
  - `data\dsound.dll`.

  Vì vậy đây **không phải file Microsoft gốc**, và các DLL của EGO chạy chung tiến trình với game. `EGOPlay.dll` có URL thống kê `batv.tech` (`go.asp?...`).
- **Chạy thử cách ly** (prefix và thư mục game nằm trong scratchpad, đo thật):
  - Game sống hơn 25 giây, không có hộp thoại lỗi, cửa sổ 1440x900.
  - `DDRAW.dll` nạp đúng bản cnc-ddraw của mình. `ddraw.dll` của EGO (bản fork cnc-ddraw có HUD/replay) được đổi tên thành `.orig`.
  - `dplayx.dll` nạp từ **thư mục game** (bản EGO, khác bản MS 6.0a ở syswow64) vì Windows ưu tiên thư mục của exe. Bản MS 6.0a trong `Dplay60a.exe` trùng SHA-256 với bản trong trial.
- **Chưa xác minh:** menu và gameplay của bản EGO (cần anh nhìn màn hình), Random Map, AI, 8 người, LAN với máy Windows.
- **Chuyển từ trial sang full.** Khi đang dùng trial mà tìm thấy bản full, app hỏi "Chuyển sang bản đầy đủ?". Bản cũ đổi tên thành `game-old-<thời điểm>`, không xóa. Save nằm trong `saves/` nên dùng chung.

## 2026-11-26: Bỏ bản trial, mặc định bản full

- Theo yêu cầu của anh, đã xóa bản trial ở `~/Games/AoE RoR Trial`, bản đã nhập trong `AOE Classic/game` và prefix cũ. Không có save nào nên không mất dữ liệu.
- Lần đầu mở app: nếu tìm thấy đúng 1 bản full thì **dùng luôn, không hỏi**. Chỉ hỏi khi có nhiều bản full, hoặc chỉ có bản trial.

## 2026-11-26: CPU 100% — đã điều tra, CHƯA sửa được

Đo thật trên M2 với bản full EGO, đứng yên ở menu, đo bằng CPU time trong 15 giây, mỗi cấu hình 3 lần:
- Bản gốc: 97–98% một nhân.
- Nguyên nhân (theo relay trace): luồng game gọi `PeekMessageA(PM_REMOVE)` liên tục, khoảng 16 nghìn lần/giây, từ `0x418164` trong exe. Hàng đợi rỗng thì quay lại gọi ngay. Đây là vòng lặp bận của chính game, Windows cũng 100% một nhân.
- Đã thử, **không** giảm được:
  - `maxgameticks=60` / `30`: vẫn khoảng 82–84%. Hướng này còn đụng tới tốc độ game, nên loại.
  - `limiter_type=4`: 84%.
  - `singlecpu=false`: 94%.
- Đã thử vá cnc-ddraw v7.1.0.0 thêm `idle_sleep`: khi `PeekMessageA` rỗng thì `Sleep(1)`. Build bằng llvm-mingw 20261117 (SHA-256 đã xác minh).
  - Đo 1 lần ra 51%, nhưng lặp lại 3 lần thì 95–97%, tức là **không có tác dụng**.
  - Relay cho thấy `Sleep` không hề được gọi: cnc-ddraw **không vá IAT của exe** trên bản EGO này. Lần dò module chỉ so tên DLL rồi bỏ qua, không có `VirtualProtect`. Nhiều khả năng do exe bị EGO sửa (section `WE_COD`/`.Silvana`, import thêm ExWE/EGOPlay).
  - Patch nằm ở `scratchpad/cnc-ddraw-idle-sleep.patch`, **không** đưa vào app.
- **Hướng tiếp theo**, mỗi hướng cần anh đồng ý:
  1. Tìm hiểu vì sao hook không gắn vào exe EGO, rồi sửa trong cnc-ddraw.
  2. Thêm một DLL proxy nhỏ, tự viết, chỉ bọc `PeekMessageA` để nhường CPU khi hàng đợi rỗng. Không sửa exe, không đổi thời gian game.
  3. Chấp nhận 100% một nhân như trên Windows. App vẫn chạy được, chỉ tốn pin hơn.

## 2026-11-26: Bản EGO treo khi bấm Multiplayer

- Anh báo: bấm Multiplayer rồi chờ mãi không vào được, sau đó không thoát được game. Em đã tắt bằng `wineserver -k` của chính prefix AOE, không còn tiến trình nào sót lại.
- Phân tích tĩnh thư mục EGO:
  - `dplayx.dll` và `dpwsockx.dll` trong thư mục game là bản **EGO tự build** (`dpwsockx` có 17 chuỗi "EGOPLAY": network HUD, replay, `report_*`, `is_host`, "unsupported EXE; skipped"). Game nạp bản trong thư mục game trước, nên bỏ qua DirectPlay 6.0a của Microsoft mà app đã cài vào syswow64.
  - `ExWE.dll` vẽ màn hình MP setup riêng (`InitMPSetupScreen`). `Service.dll` có RPC server, LDAP, curl/OpenSSL và LOGIN. `EGOPlay.dll` dùng WinINet để gọi về server EGO.
  - Nghĩa là màn Multiplayer của bản này **phụ thuộc client và server EGO**. Không có client EGO (chỉ chạy trên Windows) thì có thể chờ mãi.
- Đây là **suy luận** từ phân tích tĩnh, chưa trace runtime màn Multiplayer.

## 2026-11-26: Multiplayer chạy được với bản full (EGO)

- **Lỗi 1: treo.**
  - Nguyên nhân: `dplayx.dll` và `dpwsockx.dll` của EGO nằm trong thư mục game và được nạp trước.
  - Cách sửa: launcher đổi tên chúng thành `*.ego-disabled` trong **bản sao** của app (thư mục gốc `Downloads/AOEFULL` không bị đụng). Game dùng DirectPlay 6.0a của Microsoft trong syswow64.
- **Lỗi 2: game tự thoát khi vào Multiplayer.**
  - Nguyên nhân: `dpmodemx.dll` (Modem/Serial SP) gọi TAPI, mà TAPI trong Wine chỉ là stub, nên `lineInitialize` lỗi rồi `NtRaiseException: Exception frame is not in stack limits` trên luồng mạng.
  - Cách sửa: `aoe_dplay_reg` xóa Service Provider Modem và Serial ở cả hai nhánh registry. TCP/IP vẫn giữ.
- **Đo thật:** anh xác nhận **vào được phòng chờ** (Multiplayer → TCP/IP → Create). Log có `dplayx.dll native` và `dpwsockx.dll native` từ system32, không còn exception.
- **Chưa kiểm thử:** một máy khác vào phòng, Windows ↔ Mac, chơi hết một trận.

## 2026-11-26: Màn hình ngoài và F11

- **Mở trên màn hình ngoài.** Mỗi lần chạy, launcher hỏi macOS danh sách màn hình (JXA `NSScreen`). Nếu có màn hình ngoài, chọn màn hình lớn nhất không phải màn chính và ghi vào `[ddraw]`: `windowed=true`, `fullscreen=false`, `border=false`, cùng `posX`/`posY`/`width`/`height` theo màn đó (cửa sổ không viền phủ kín màn). Không có màn hình ngoài thì quay về toàn màn hình trên màn chính.
  - cnc-ddraw ghi đè ini khi thoát (`savesettings=1`) và ghi bằng CRLF, nên phải đổi `savesettings=0`, và hàm sửa ini bỏ `\r` trước khi xử lý.
- **F11.** Trên Mac, F11 là phím tắt "Show Desktop" của macOS (thu nhỏ hết cửa sổ), nên game không nhận được phím.
  - Hai cách: bấm **Fn+F11**, hoặc tắt phím tắt Show Desktop trong System Settings → Keyboard → Keyboard Shortcuts → Mission Control.
  - App **không tự đổi cài đặt hệ thống**, vì đó là ngoài phạm vi project.

## 2026-11-26: Mở app hoàn toàn tự động

- Bỏ mọi hộp thoại chọn game:
  - Lần đầu: tự lấy bản tốt nhất tìm được (full trước trial).
  - Đang dùng trial mà có bản full: tự chuyển, không hỏi.
  - Ô chọn thư mục chỉ hiện khi **không tìm thấy** game nào trên máy.
- **Tên "wine" trên Dock/menu (đã thử, chưa xong).**
  - Đã vá `Info.plist` nhúng trong loader `x86_64-unix/wine` (`CFBundleName` = "AOE Classic"), cùng kích thước, ký lại ad-hoc, smoke đạt.
  - NSRunningApplication vẫn báo `localizedName = wine`, vì macOS lấy tên từ **tên file thực thi**. Mà ntdll luôn `exec` lại `<ntdll_dir>/wine` (`wineloader = build_path(ntdll_dir, "wine")`), nên không đổi được bằng symlink hay wrapper.
  - Muốn hiện "AOE Classic" thì phải build Wine với tên loader khác, hoặc launcher Swift tự host. Để sau. Bản vá plist vẫn giữ vì vô hại: thanh menu "Hide/Quit AOE Classic" dùng `CFBundleName`.

## 2026-11-26: Đóng gói DMG (đo thật)

- Bỏ `share/wine/mono` (87 MB) và `share/wine/gecko` (207 MB). App giảm từ 668 MB xuống **373 MB**. Smoke test với bản full vẫn đạt.
- `dist/AOE.dmg`: **100 MB** (APFS, nén ULMO), gồm app, symlink Applications và "Hướng dẫn cài đặt.txt".
- Mount DMG ở chế độ chỉ đọc rồi chạy app ngay trong đó: smoke đạt. `codesign --verify --deep --strict` đạt.
- **Gatekeeper.** Chưa có Developer ID Application (máy chỉ có chứng chỉ "Apple Development"), nên:
  - App chỉ ký ad-hoc, `spctl` báo **rejected**.
  - Người nhận tải về sẽ gặp cảnh báo, phải vào Privacy & Security → **Open Anyway**. Đã ghi trong hướng dẫn.
  - Muốn mở không cảnh báo thì cần tài khoản Apple Developer trả phí để có Developer ID, sau đó chạy `package.sh --sign`, rồi notarize.
- License: kèm `Resources/licenses/` gồm LGPL và LICENSE của Wine, MIT của cnc-ddraw, và `SOURCES.md` có link mã nguồn đúng tag. Không kèm file game hay DLL Microsoft.

## 2026-11-26: F11 trong game

- **Nguyên nhân:** macOS gán F11 cho "Show Desktop" (symbolic hotkey 36 và 37). WindowServer bắt phím trước Wine, nên game không bao giờ nhận được F11. Trên máy anh, 36 và 37 đang bật (`CGSIsSymbolicHotKeyEnabled`). Máy có Touch Bar (Mac14,7) và bàn phím rời (keydous). Cách "Fn + F11" không dùng được.
- **Cách sửa:** trước khi chạy game, launcher gọi `CGSSetSymbolicHotKeyEnabled(36/37, false)` qua JXA, ghi lại phím nào đã tắt vào `.hotkeys-off`, rồi bật lại trong `cleanup` (EXIT trap).
- **Phạm vi thay đổi:**
  - Chỉ có hiệu lực trong phiên đăng nhập. Đã đo: `com.apple.symbolichotkeys.plist` không đổi (cùng mtime và size sau khi tắt).
  - Phím tắt mà người dùng đã tự tắt sẵn thì không bị bật lên lúc thoát.
  - Nếu launcher bị kill -9, lần mở sau sẽ gộp trạng thái cũ và vẫn bật lại khi thoát. Đăng xuất cũng khôi phục.
- **Chưa đo:** chưa thử bấm F11 trong game thật sau khi sửa.

## 2026-11-26: Tên "Age of Empires" và logo gốc

- **Tên hiển thị:** đổi thành "Age of Empires" ở `Info.plist`, tiêu đề hộp thoại, plist nhúng trong Wine loader, tên volume DMG và tên `.app`.
- **Giữ nguyên tên nội bộ:** thư mục dữ liệu `~/Library/Application Support/AOE Classic` vẫn giữ tên cũ, để không mất bản game đã import, prefix và save.
- **Logo:** `scripts/game_icon.py` đọc icon gốc (36×36, 8-bit) từ `Empiresx.exe` trong bản game local, phóng to theo kiểu nearest-neighbor rồi tạo `.icns`. Repo không chứa icon này. Nếu máy không có game, app dùng icon tự vẽ `launcher/icon/AOE.icns`.
- **Lưu ý:** icon là tài sản của Microsoft. DMG build trên máy có game sẽ mang icon này đi. Nếu muốn tuân thủ chặt quy tắc "không phát hành file game", build DMG với `AOE_ICON_GAME=/nonexistent`.

## 2026-11-30: Bản DMG phát hành không chứa gì của Microsoft

- **Tên app:** đổi lại thành "AOE Classic" ở `Info.plist`, tiêu đề hộp thoại, plist nhúng trong Wine loader, tên `.app` và tên volume DMG. "Age of Empires" là thương hiệu của Microsoft, dùng làm tên app dễ bị hiểu là sản phẩm chính thức. Hướng dẫn cài đặt ghi rõ đây là launcher không chính thức.
- **Icon:** `build.sh` mặc định dùng icon tự vẽ `launcher/icon/AOE.icns`. Icon gốc của game chỉ được nhúng khi đặt `AOE_ICON_GAME=<thư mục game>`, dành cho bản tự dùng, **không gửi đi**.

## 2026-11-30: Bấm Multiplayer → OK thì game thoát (lỗi cũ quay lại)

- **Triệu chứng:** anh báo vào Multiplayer, bấm OK là bị văng ra. Log run không có lỗi vì `WINEDEBUG=-all`.
- **Bằng chứng trong prefix:**
  - `aoe-dplay.reg` (xóa Modem/Serial) chạy lúc 11-26 13:49, nhưng `system.reg` lại có khóa Modem/Serial ở cả hai nhánh, timestamp 11-26 13:57.
  - `.update-timestamp` của prefix = mtime `wine.inf` của app mới (11-30 15:37). Mỗi lần build lại app, `wine.inf` có mtime mới, Wine chạy lại `wine.inf` khi mở game và **thêm lại** Modem/Serial.
  - `.aoe-mp-ready` đã có, nên launcher không bao giờ xóa lại chúng. Đây đúng là nguyên nhân crash đã ghi ở mục "Lỗi 2" (TAPI stub).
- **Cách sửa:** `aoe_dplay_reg_stale` kiểm tra `system.reg` mỗi lần mở. Nếu Modem/Serial quay lại thì chạy lại `aoe-dplay.reg`.
- **Chưa đo:** chưa mở game thật để bấm Multiplayer → OK sau khi sửa.
