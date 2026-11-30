# AOE Classic cho Mac

Launcher không chính thức để chơi **Age of Empires: Rise of Rome** (bản Windows) trên Mac, dùng Wine đóng gói sẵn. Không liên quan tới Microsoft.

**App không kèm game.** Bạn cần thư mục game của riêng mình (có file `Empiresx.exe`).

Yêu cầu: macOS 11 trở lên, Mac chip Apple (M1–M5) hoặc Intel.

## Cài bằng file DMG (khuyên dùng)

1. Tải `AOE.dmg` ở mục [Releases](../../releases/latest).
2. Mở DMG, kéo **AOE Classic** vào **Applications**.
3. Đặt thư mục game (đã giải nén) vào Downloads, Desktop, Documents hoặc `~/Games`.
4. Mở **AOE Classic** từ Launchpad.
5. macOS báo app chưa được xác minh: vào **System Settings → Privacy & Security**, bấm **Open Anyway**, rồi mở lại app.
6. Máy hỏi quyền mạng cục bộ thì bấm **Allow** (bắt buộc để chơi LAN).

Lần đầu khởi động mất 30–60 giây. Chi tiết xem [docs/HUONG-DAN.txt](docs/HUONG-DAN.txt).

## Tự build từ mã nguồn

Cần Xcode Command Line Tools (`xcode-select --install`).

```sh
git clone https://github.com/congphuong1703/aoe-classic-mac.git
cd aoe-classic-mac
scripts/fetch.sh      # tải Wine + cnc-ddraw, kiểm tra SHA-256
scripts/build.sh      # tạo dist/AOE Classic.app
scripts/package.sh    # tạo dist/AOE.dmg (không bắt buộc)
```

Sau đó kéo `dist/AOE Classic.app` vào Applications và làm tiếp từ bước 3 ở trên.

## Chơi LAN

Multiplayer → **Internet TCP/IP Connection For DirectPlay** → một máy **Create**, các máy khác **Show Games**. Mọi máy phải dùng cùng một bản game.

## Giấy phép

Thành phần bên thứ ba (Wine – LGPL-2.1, cnc-ddraw – MIT) xem [docs/licenses](docs/licenses/SOURCES.md). Không chứa file game hay DLL của Microsoft.
