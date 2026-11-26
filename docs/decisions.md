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
