# AOE Classic for macOS: Phase 1, chơi đơn (Single Player)

Ngày: 2026-11-26 · Trạng thái: chờ anh duyệt lần cuối

## 1. Mục đích

Chơi **Age of Empires: Rise of Rome 1.0a**, bản người Việt chơi phổ biến (`EMPIRESX.EXE`), trên MacBook Apple Silicon.

- Dùng nguyên bộ game Windows anh có.
- Không sửa file game, không đổi logic.
- Mở `AOE.app` là vào thẳng game.
- Tốn ít tài nguyên máy nhất có thể.

Phase này chỉ làm **chơi đơn**. Multiplayer LAN với Windows là phase sau. Thiết kế phase này không được làm khó phase đó.

## 2. Mục tiêu / Ngoài phạm vi / Cấm

| Mục tiêu (phase này) | Ngoài phạm vi (để sau) | Cấm (dù chạy được cũng là hỏng) |
|---|---|---|
| AOE.app mở vào thẳng game | Multiplayer LAN, DirectPlay host | Sửa `EMPIRESX.EXE` hay file game |
| Lần đầu: chọn thư mục game rồi tự cấu hình | UPatch HD, Definitive Edition | Đổi tốc độ game (game tick) |
| Chơi đơn, campaign, random map, death match, scenario editor, save/load, âm thanh, phím, chuột, fullscreen/windowed, các độ phân giải gốc | Mac Intel (có thể chạy nhưng không test) | Đóng gói file game hoặc DLL Microsoft vào app/DMG |
| AOE.dmg | Notarization thật (cần tài khoản Apple Developer trả phí) | Bắt người dùng cài Homebrew, Xcode, Wine |
| Thoát game là không còn tiến trình nào | | Để lại `wineserver` chạy ngầm |
| Báo cáo benchmark đo thật | | Đụng vào Wine hay app khác trên máy |

## 3. Ràng buộc

- Máy dev: Apple M2, macOS 26.4.1, Rosetta 2 đã cài, ổ trống khoảng 21 GB.
- Game là mã x86 32-bit, nên **bắt buộc dùng Rosetta 2**. Apple thu hẹp Rosetta từ macOS 28 (2027) và chưa nói Wine có còn chạy được không. Rủi ro này chấp nhận, ghi vào tài liệu.
- Máy dev có Homebrew/Xcode, được dùng **lúc build**. Máy người chơi không cần.
- **Quy tắc của anh:** em không tự build hay chạy app/game. Mỗi lần cần chạy Wine, chạy game, build hay đóng gói, em sẽ xin phép trong lượt đó.
- File game anh tự cung cấp. Repo và DMG không chứa file game.

**Chỉ tiêu (theo prompt ban đầu).** Không đạt chỉ tiêu nào thì báo cáo ghi "chưa đạt", kèm nguyên nhân và trade-off đề xuất.

| Chỉ số | Chỉ tiêu |
|---|---|
| Tổng dung lượng sau cài | < 1 GB (tối đa 2 GB) |
| DMG | < 700 MB |
| RAM khi chơi | < 500 MB |
| CPU trung bình | < 10% (đo khi đứng yên ở menu chính và trong trận 1 vs 1 AI, 5 phút mỗi kịch bản) |
| Sau khi thoát | 0 tiến trình, 0 MB |
| Khởi động (lần 2 trở đi) | < 5 giây (từ lúc bấm mở app đến khi hiện menu chính) |

Phần tối ưu ở mục 9 **thuộc phase này**. Dừng khi đạt chỉ tiêu, hoặc khi bỏ thêm thành phần làm hỏng regression.

**Người dùng và phiên bản macOS** (em tự quyết):
- Hộp thoại và tài liệu viết bằng tiếng Việt.
- Khai báo hỗ trợ từ macOS 11, bản macOS đầu tiên chạy trên Apple Silicon.
- Chỉ test thật trên macOS 26.4.1, các bản khác ghi "chưa test".

## 4. Các cách đã cân nhắc

| Cách | Trade-off | Kết quả |
|---|---|---|
| **1. Wine build sẵn của Gcenx + cnc-ddraw** | Nhanh có bản chơi được. Phụ thuộc bản build bên ngoài, xử lý bằng cách ghim phiên bản và kiểm tra SHA-256 | **Anh chọn** |
| 2. Tự build Wine từ mã nguồn | Nhỏ nhất, vá DirectPlay được. Nhưng tốn nhiều giờ build, cần MacPorts/LLVM-mingw | Để dành cho phase multiplayer nếu cần vá |
| 3. Wine không dùng cnc-ddraw | Người làm trước đã thử: game báo lỗi display mode rồi thoát | Loại |
| Whisky / CrossOver | Whisky đã archive (05/2025). CrossOver trái yêu cầu ban đầu | Loại |

## 5. Thành phần (đã chốt)

| Thành phần | Phiên bản ghim | Giấy phép | Ghi chú |
|---|---|---|---|
| Wine | Gcenx `wine-stable-11.0_1-osx64.tar.xz`, SHA-256 `b50dc50ec7f41d58b115a6b685d4d1315ba3c797bd3aa0f49213f2703cb82388` | LGPL-2.1 | Bản WoW64 (chạy app 32-bit trong prefix 64-bit), x86_64 chạy qua Rosetta |
| cnc-ddraw | `v7.1.0.0` (`cnc-ddraw.zip`) | MIT | GitHub không cung cấp digest. Em tự tính SHA-256 lần đầu tải rồi ghi vào file lock |
| Launcher | Shell script trong `AOE.app/Contents/MacOS/` | (repo) | Chỉ chuyển sang Swift nếu shell script không xử lý được Dock hoặc thoát app |

Phiên bản ghim và checksum nằm trong `runtime/versions.lock`. Script tải sẽ dừng nếu checksum lệch.

## 6. Luồng chạy

```
Mở AOE.app
  ├─ Kiểm tra: arm64? macOS đủ mới? Có Rosetta? ── thiếu → hộp thoại hướng dẫn → thoát
  ├─ Đã nhập game chưa? ── chưa → chọn thư mục (osascript)
  │     → kiểm tra có EMPIRESX.EXE
  │     → sao chép kiểu APFS clone (cp -c, không tốn thêm dung lượng nếu cùng ổ)
  │       vào ~/Library/Application Support/AOE Classic/game/
  │     → đặt ddraw.dll + ddraw.ini + Shaders của cnc-ddraw vào thư mục đó
  ├─ Prefix có chưa? ── chưa → wineboot (tắt Mono/Gecko) → nhập config/wine/aoe.reg
  ├─ Game đang chạy rồi? → đưa cửa sổ lên trước, không mở bản thứ hai
  ├─ Chạy EMPIRESX.EXE (WINEDEBUG=-all, log vào logs/)
  └─ Game thoát → wineserver -k (chỉ prefix của AOE) → kiểm tra không còn tiến trình
```

## 7. Dữ liệu

| Ở đâu | Chứa gì | Ghi |
|---|---|---|
| `AOE.app` (ký, chỉ đọc) | Wine runtime, cnc-ddraw, launcher, file cấu hình mẫu | Không bao giờ ghi |
| `~/Library/Application Support/AOE Classic/game/` | Bản sao game (APFS clone) | Game ghi save/scenario vào đây như trên Windows |
| `…/wine-prefix/` | Prefix duy nhất | Một prefix, không tạo thêm |
| `…/saves/` | Save game | Symlink `game/savegame` trỏ về đây để save không mất khi nhập lại game. Em làm nếu game chấp nhận symlink, không thì bỏ |
| `…/logs/` | Log Wine và crash | Giữ vài lần chạy gần nhất |

Gỡ cài đặt: xóa `AOE.app` và thư mục `AOE Classic`. Tài liệu ghi đủ.

## 8. Cấu hình

**Wine (`config/wine/aoe.reg`):**
- Override riêng cho `EMPIRESX.EXE` và `Empires.exe`: `ddraw=native,builtin`, áp theo từng exe (AppDefaults) chứ không áp toàn cục.
- Tắt `winemenubuilder`, `mscoree`, `mshtml` để không cài Mono/Gecko, không sinh shortcut rác.
- Tắt hộp thoại crash của winedbg, crash ghi vào log.
- Mac Driver: phím Option hoạt động như Alt.
- Nếu game đòi registry key cài đặt (`HKLM\Software\Microsoft\Games\Age of Empires…`): em dò bằng trace rồi thêm đúng key cần, không thêm thừa.

**cnc-ddraw (`config/ddraw/ddraw.ini`):**
- Giữ section `[empiresx]` có sẵn: `nonexclusive=true`, `adjmouse=true`, `resolutions=2`.
- `renderer=opengl`.
- `maxgameticks=0`: **không giới hạn game tick, giữ nguyên tốc độ game**.
- `maxfps`: chỉ giới hạn khung hình hiển thị để tiết kiệm pin. Không ảnh hưởng logic game. Giá trị chốt sau khi benchmark.

## 9. Tối ưu dung lượng (làm sau khi game đã chạy ổn)

Bỏ từng món một. Sau mỗi lần bỏ thì chạy lại checklist regression (mục 11).

- Ứng viên bỏ: Wine Mono, Wine Gecko, `GStreamer.framework` (nếu video intro và âm thanh vẫn chạy), DLL D3D10/11/12 và Vulkan không dùng, debug symbols.
- **Giữ lại cho phase multiplayer:** `dplayx`, `dpwsockx`, `dpnet`, `ws2_32`.
- Info.plist có sẵn `NSLocalNetworkUsageDescription` để macOS xin quyền mạng LAN về sau.
- DMG nén `ULMO` (lzma).

## 10. Cấu trúc repo

```
aoe/
├── launcher/            AOE (script), Info.plist
├── runtime/             versions.lock; bản tải về (gitignore)
├── config/wine/         aoe.reg
├── config/ddraw/        ddraw.ini
├── scripts/             fetch.sh · build.sh · package.sh · benchmark.sh · cleanup.sh
├── tests/gameplay/      checklist.md (kết quả từng lần test)
├── tests/performance/   kết quả benchmark thô
├── docs/                decisions.md · install · troubleshooting · uninstall · benchmark-report · licenses/
└── dist/                AOE.app, AOE.dmg (gitignore)
```

- `cleanup.sh`: dùng khi game treo, chỉ tắt tiến trình thuộc prefix AOE.
- `docs/licenses/`: LGPL của Wine kèm link mã nguồn đúng tag, MIT của cnc-ddraw.

## 11. Kiểm thử

| Loại | Ai làm | Nội dung |
|---|---|---|
| Smoke tự động | Em (khi anh cho chạy) | Mở app → chụp màn hình (`screencapture`) xác nhận vào menu → thoát → không còn tiến trình nào |
| Gameplay | Anh chơi, em ghi kết quả | Checklist: single player, campaign, random map, death match, scenario editor, AI, save/load, âm thanh + nhạc, phím tắt, chuột, fullscreen ↔ windowed, mọi độ phân giải, tốc độ game, chơi liền 30 phút |
| Benchmark | `benchmark.sh` | Dung lượng (runtime, prefix, game, DMG), RAM/CPU trung bình và đỉnh (lấy mẫu `ps`), thời gian khởi động, tiến trình sau khi thoát. GPU đo được thì đo, không đo được thì ghi rõ "không đo" |
| Không phụ thuộc máy dev | Em | Máy dev có Homebrew nên phải kiểm tra riêng:<br>• `otool -L` quét toàn bộ bundle, không được có đường dẫn `/opt/homebrew` hay `/usr/local`<br>• Chạy launcher với `env -i` và PATH tối thiểu<br>• Chạy thử trong một macOS user mới<br>Anh không có Mac thứ hai, nên kết quả "chạy trên máy sạch" ghi là **suy luận** |

Báo cáo tách rõ ba loại: **đo thật**, **suy luận**, **chưa đạt**.

## 12. Ký và phân phối

- Mặc định ký ad-hoc. Người dùng mở lần đầu phải vào System Settings → Privacy & Security → Open Anyway. Tài liệu hướng dẫn.
- `package.sh` nhận Developer ID nếu có: hardened runtime + entitlements cho Wine, rồi notarize. Không có Developer ID thì bỏ qua bước này.

## 13. Rủi ro đã biết

| Rủi ro | Xử lý |
|---|---|
| Game vẫn kiểm tra đĩa CD dù là bản cài sẵn | Không patch exe. Map chính thư mục game làm ổ CD trong Wine (`drive D:` type cdrom) |
| Video intro không chạy khi bỏ GStreamer | Giữ GStreamer, hoặc chấp nhận bỏ intro nếu game vẫn chạy bình thường |
| Rosetta bị thu hẹp từ macOS 28 | Ghi vào tài liệu, theo dõi. Hiện không có cách thay |
| Dock hiện icon "wine" thay vì AOE | Lỗi giao diện, sửa sau (exec hoặc launcher Swift) |
| Thư mục game có sẵn `ddraw.dll` khác (wrapper cũ) | Chỉ thay trong bản clone. File gốc đổi tên thành `ddraw.dll.orig`, thư mục gốc của anh không đụng tới |
| Nhạc nền chỉ có dạng track CD | Wine trên Mac không phát được track CD từ thư mục hay ISO. Mặc định: **không thêm thư viện ngoài**, ghi nhạc nền "chưa đạt" trong báo cáo, đề xuất giải pháp để anh quyết sau. MIDI thì Wine phát được |

## 14. Để builder tự quyết

Cách kiểm tra Rosetta và phiên bản macOS tối thiểu, chi tiết copy và validate thư mục game, số log giữ lại, giá trị `maxfps`, thứ tự bỏ thành phần, định dạng báo cáo benchmark.

## 15. Câu trả lời của anh (2026-11-26)

- Game: **thư mục đã cài sẵn**, chữ **tiếng Anh**. Không cần bước cài đặt trong Wine, không cần chỉnh locale.
- Hiện anh **chưa có file game**. Em dùng bản dùng thử chính thức để làm và test POC (mục 16).
- **Không có Mac thứ hai**, nên test máy sạch theo mục 11 và ghi là suy luận.
- Nhạc nền dạng track CD: anh chưa trả lời. Em quyết theo mục 13.

## 16. Bản game dùng cho POC: RoR Trial chính thức

**Nguồn và checksum**
- Bản dùng thử Microsoft phát miễn phí năm 1998.
- Lấy từ archive.org, item `AgeofEmpiresTheRiseofRome_1020`, collection `classicpcgames`.
- `msaoex.zip`: SHA-256 `95d4639a3039de28a72a96250d52670f42a1adace8f6b3cd21db29e6bcbd1b77`, khớp MD5 và SHA-1 do archive.org công bố.

**Giải nén**
- Bên trong là `MSAOEX.EXE`, một bộ cài tự giải nén chứa file CAB.
- Em lấy file CAB ra rồi giải nén thẳng, không chạy bộ cài.
- Kết quả: 46 file, 44 MB. Có `EMPIRESX.EXE`, `DATA2/*.DRS`, nhạc MIDI và 1 campaign.

**Registry game đọc**
- `HKLM\SOFTWARE\Microsoft\Microsoft Games\Age of Empires Expansion Trial\1.00`, gồm `AppPath`, `InstallDirectory`, `InstallType`, `Version`, `CDPath`.
- Bản đầy đủ dùng key khác (`…\Age of Empires Expansion\1.00`). Launcher phải dò key theo bản game được nhập.

**Giới hạn**
- Bản dùng thử chỉ có một phần nội dung, đủ để chứng minh kỹ thuật: đồ họa, âm thanh, chuột/phím, save/load, AI.
- Muốn chơi thật với bạn bè thì anh cần **bản RoR 1.0a đầy đủ, hợp lệ**. Em không tải bản đầy đủ vì có bản quyền và không được phát miễn phí.

**Lưu ý cho phase multiplayer**
- Bộ cài dùng thử có kèm `dplay60a.exe` (DirectPlay 6.0a chính hãng).
- Đây là nguồn hợp lệ để lấy DLL DirectPlay ngay trên máy người dùng, không đóng gói vào DMG.
