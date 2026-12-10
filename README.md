# TimestampCamera

Ứng dụng chụp ảnh và quay video **đóng dấu thời gian, vị trí GPS, ghi chú** lên ảnh. Chạy offline, không quảng cáo, không thu thập dữ liệu.
*Camera app that burns date/time, GPS, address and notes into photos and videos. Fully offline, no ads, no tracking.*

## Tải về / Download

| Nền tảng | Tải | Ghi chú |
|---|---|---|
| **Android** | **[Tải APK mới nhất](https://github.com/bantrecode/TimestampCamera/releases/latest)** | Tải file `TimestampCamera-vX.Y.Z.apk` ở mục *Assets*, mở file trên điện thoại và cho phép "Cài từ nguồn không rõ" |
| iOS | Chưa có bản phát hành | Cần build bằng Xcode trên Mac (xem `docs/TESTING.md`) |

Mọi phiên bản: <https://github.com/bantrecode/TimestampCamera/releases>

> APK hiện ký bằng khóa debug, dùng để thử nghiệm. Android 7.0 (API 24) trở lên.

## Tính năng

- Chụp ảnh độ phân giải tối đa của cảm biến (CameraX / AVFoundation viết native), JPEG chất lượng cao.
- **Quay video** có watermark chạy theo từng giây (Android hoàn chỉnh; iOS đã viết, chưa build).
- Watermark: ngày giờ, múi giờ, tọa độ, địa chỉ, độ cao, la bàn, ghi chú, tên dự án, người chụp, logo. Chỉ chữ có bóng, không khung nền.
- 5 template dựng sẵn, màn hình chỉnh watermark có xem trước trực tiếp.
- Chống mờ: chỉ báo giữ vững máy, chờ máy ổn định, chụp liên tiếp chọn khung nét nhất.
- Xuất báo cáo PDF nhiều ảnh, mã băm SHA-256 của ảnh gốc, giờ NTP tùy chọn.
- Camera trước và sau, zoom, lấy nét chạm, bù phơi sáng, flash, lưới.
- Thư viện trong app (ảnh và video), lưu vào album "TimestampCamera", chia sẻ, xóa.
- Tiếng Việt và tiếng Anh, giao diện sáng/tối.

## Build từ mã nguồn

```bash
flutter pub get
flutter run                       # chạy trên máy/emulator
flutter build apk --release       # APK tại build/app/outputs/flutter-apk/
flutter test                      # 61 test
```

Kiến trúc: Clean Architecture + MVVM + Riverpod. Plugin camera native nằm ở `packages/native_camera`.

## Tài liệu

- [`CLAUDE.md`](CLAUDE.md): đặc tả và tiến độ
- [`docs/DECISIONS.md`](docs/DECISIONS.md): các quyết định kỹ thuật
- [`docs/TESTING.md`](docs/TESTING.md): checklist test tay, việc cần làm trên Mac cho iOS
- [`docs/REPORT.md`](docs/REPORT.md): báo cáo tổng kết
- [`docs/BLOCKERS.md`](docs/BLOCKERS.md): vấn đề đã biết
