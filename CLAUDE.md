# TimestampCamera — Hướng dẫn cho Claude Code (chạy tự động qua đêm)

> Đặt file này ở thư mục gốc của repo với tên `CLAUDE.md`.
> Khởi động bằng prompt: **"Đọc CLAUDE.md và thực hiện lần lượt từng Phase. Tự quyết định, không hỏi lại. Cập nhật mục PROGRESS sau mỗi task."**

---

## 0. Mục tiêu

Xây dựng app **TimestampCamera** chạy trên **Android và iOS**: chụp ảnh **chất lượng cao nhất có thể**, đóng dấu thời gian, vị trí GPS, ghi chú lên ảnh, lưu vào thư viện, chia sẻ, chạy **offline hoàn toàn**.

**Phạm vi đêm nay: hoàn thành MVP (Phase 0 đến Phase 5).** Phase 6 trở đi chỉ làm nếu còn thời gian. Không mở rộng phạm vi ngoài tài liệu này.

## 1. Nguyên tắc làm việc (bắt buộc)

1. **Tự quyết định.** Gặp điểm mơ hồ thì chọn phương án đơn giản, ổn định nhất, ghi lý do vào `docs/DECISIONS.md`, rồi làm tiếp. Không dừng lại hỏi.
2. **Làm theo thứ tự Phase.** Mỗi task xong phải: build được, test/analyze không lỗi, commit git với message rõ ràng.
3. **Không bỏ qua lỗi.** Task nào lỗi build không sửa được sau 3 lần thử, ghi vào `docs/BLOCKERS.md`, bỏ qua task đó, làm task kế tiếp.
4. **Ưu tiên số 1 là chất lượng ảnh**, sau đó mới tới tính năng phụ.
5. **Cập nhật mục PROGRESS** ở cuối file này sau mỗi task (đánh dấu `[x]`).
6. Mã nguồn, tên biến, comment bằng tiếng Anh. Chuỗi hiển thị cho người dùng dùng tiếng Việt và tiếng Anh (i18n), mặc định theo ngôn ngữ máy.
7. Không thêm quảng cáo, không thu thập dữ liệu, không gọi mạng trong luồng chụp ảnh.

## 2. Quyết định kỹ thuật (đã chốt)

| Hạng mục | Lựa chọn |
|---|---|
| Framework UI | **Flutter** (stable mới nhất) |
| Quản lý state | **Riverpod** |
| Camera | **Plugin native tự viết** trong `packages/native_camera` (không dùng plugin `camera` của Flutter cho việc chụp chính) |
| Android camera | **CameraX** (Kotlin), `CAPTURE_MODE_MAXIMIZE_QUALITY`, Camera2 interop khi cần |
| iOS camera | **AVFoundation** (Swift), `AVCapturePhotoOutput`, `photoQualityPrioritization = .quality` |
| Vẽ watermark | **Native** trên ảnh full-res (Android: Canvas/Bitmap, iOS: Core Graphics) |
| GPS | `geolocator` |
| Địa chỉ từ tọa độ | `geocoding` (có fallback chỉ hiển thị tọa độ khi offline) |
| Lưu trữ cục bộ | `drift` (SQLite) cho metadata, file ảnh lưu ở thư mục app |
| Lưu vào thư viện máy | `gal` hoặc MediaStore (Android) / PHPhotoLibrary (iOS) |
| Chia sẻ | `share_plus` |
| Quyền | `permission_handler` |
| Cảm biến | `sensors_plus` |
| Cấu hình | `shared_preferences` |

**Lý do:** camera native để không hy sinh chất lượng ảnh; Flutter cho UI dùng chung để ra nhanh.

## 3. Cấu trúc thư mục

```
timestamp_camera/
├── CLAUDE.md
├── docs/
│   ├── DECISIONS.md
│   ├── BLOCKERS.md
│   └── TESTING.md
├── lib/
│   ├── main.dart
│   ├── app/                 # router, theme, i18n
│   ├── features/
│   │   ├── camera/          # màn hình chụp, điều khiển
│   │   ├── watermark/       # model, editor, preview
│   │   ├── gallery/         # thư viện trong app
│   │   ├── settings/
│   │   └── onboarding/      # xin quyền
│   ├── core/                # services: location, time, storage, db
│   └── l10n/
├── packages/
│   └── native_camera/       # plugin Android + iOS
│       ├── android/         # Kotlin, CameraX
│       ├── ios/             # Swift, AVFoundation
│       └── lib/
├── test/
└── integration_test/
```

## 3b. Ngôn ngữ và kiến trúc (bắt buộc tuân thủ)

### Ngôn ngữ

| Phần | Ngôn ngữ | Lý do |
|---|---|---|
| UI và logic dùng chung | **Dart (Flutter)** | Một codebase cho Android và iOS |
| Camera Android | **Kotlin** | Ngôn ngữ chính thức của Android, CameraX viết cho Kotlin |
| Camera iOS | **Swift** | Ngôn ngữ chính thức của iOS, AVFoundation |
| Backend (V2) | **TypeScript (NestJS)** hoặc **Go** | Phổ biến, dễ tuyển người |

### Kiến trúc: Clean Architecture + MVVM (không dùng MVC thuần)

MVC thuần đã lỗi thời trên mobile vì Controller phình to, khó test. Tiêu chuẩn hiện tại của Google (Android), Apple (SwiftUI) và cộng đồng Flutter là **MVVM trên nền Clean Architecture**, chia 3 tầng:

```
presentation/   View (Widget) + ViewModel (Riverpod Notifier)   → chỉ lo hiển thị và trạng thái UI
domain/         Entity + UseCase + Repository (interface)       → luật nghiệp vụ, KHÔNG phụ thuộc Flutter hay plugin
data/           Repository (implementation) + DataSource         → camera native, GPS, SQLite, file
```

**Quy tắc phụ thuộc:** `presentation → domain ← data`. Tầng `domain` không import gì từ hai tầng kia.

**Cấu trúc mỗi feature (feature-first):**

```
features/camera/
├── presentation/   camera_screen.dart, camera_view_model.dart, widgets/
├── domain/         entities/, repositories/camera_repository.dart, usecases/capture_photo.dart
└── data/           camera_repository_impl.dart, datasources/native_camera_datasource.dart
```

**Mẫu bắt buộc:**

- **Repository pattern** cho mọi nguồn dữ liệu (camera, vị trí, thời gian, lưu trữ).
- **Dependency Injection** bằng Riverpod providers, không dùng singleton toàn cục.
- **UseCase** cho mỗi hành động chính: `CapturePhoto`, `ApplyWatermark`, `SaveToGallery`, `ScoreSharpness`, `GetCurrentLocation`.
- **Immutable state** (dùng `freezed`), một chiều: View → ViewModel → UseCase → Repository.
- **Error handling** bằng `Result<T>` (sealed class), không ném exception xuyên tầng.
- Plugin camera native cũng theo tầng riêng: Android dùng **MVVM + Kotlin Coroutines/Flow**, iOS dùng **async/await + Combine**; nhưng chỉ lộ ra API Dart ở mục Phase 1.

**Dependencies bổ sung:** `freezed`, `freezed_annotation`, `json_serializable`, `build_runner`, `go_router`, `mocktail` (test).

**Kiểm thử theo tầng:** domain test thuần Dart (nhanh), ViewModel test bằng mock repository, widget test cho màn hình chính, integration test cho luồng chụp → lưu.

## 4. Các Phase và Task

### Phase 0 — Khởi tạo (30 phút)

- [ ] Tạo project Flutter, bật null-safety, cấu hình `analysis_options.yaml` (lint nghiêm).
- [ ] Khởi tạo git, `.gitignore`, commit đầu tiên.
- [ ] Tạo cấu trúc thư mục ở mục 3.
- [ ] Thêm dependencies ở mục 2.
- [ ] Cấu hình quyền: `CAMERA`, `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION` (Android Manifest); `NSCameraUsageDescription`, `NSLocationWhenInUseUsageDescription`, `NSPhotoLibraryAddUsageDescription` (iOS Info.plist) với mô tả tiếng Việt và tiếng Anh.
- [ ] Thiết lập i18n (vi, en) và theme sáng/tối.
- [ ] Thêm CI workflow (GitHub Actions): `flutter analyze`, `flutter test`, build Android.

**Hoàn thành khi:** `flutter analyze` sạch, app mở ra màn hình trống trên emulator Android.

### Phase 1 — Plugin camera native (phần quan trọng nhất)

Tạo `packages/native_camera` với API Dart thống nhất:

```dart
abstract class NativeCamera {
  Future<List<CameraLens>> getAvailableLenses();
  Future<int> createPreview(CameraConfig config);   // trả về textureId
  Future<void> setLens(String lensId);
  Future<void> setFlashMode(FlashMode mode);
  Future<void> setZoom(double zoom);
  Future<void> focusAt(double x, double y);         // tap-to-focus, 0..1
  Future<void> setExposureCompensation(double ev);
  Future<CaptureResult> capture(CaptureOptions options);
  Future<void> dispose();
  Stream<CameraState> get stateStream;
}
```

**Android (Kotlin, CameraX):**

- [ ] Preview qua `TextureRegistry` của Flutter.
- [ ] `ImageCapture` với `CAPTURE_MODE_MAXIMIZE_QUALITY`.
- [ ] Chọn **độ phân giải tối đa** thiết bị hỗ trợ cho ảnh tĩnh (không dùng độ phân giải preview).
- [ ] Hỗ trợ chọn ống kính: main, ultra-wide, tele (nếu có). Mặc định luôn là camera chính.
- [ ] Tap-to-focus, khóa AF/AE, bù phơi sáng, zoom, flash/torch.
- [ ] Kiểm tra và bật CameraX Extensions (HDR, Night, Auto) khi thiết bị hỗ trợ; cho phép bật/tắt trong cài đặt.
- [ ] Xuất JPEG chất lượng 95 trở lên, giữ EXIF và xoay ảnh đúng hướng.

**iOS (Swift, AVFoundation):**

- [ ] `AVCaptureSession` + `AVCapturePhotoOutput`, preview qua texture/`FlutterTexture`.
- [ ] `photoQualityPrioritization = .quality`; `maxPhotoDimensions` đặt mức cao nhất thiết bị hỗ trợ.
- [ ] Dùng virtual device (Triple/Dual/DualWide) khi có để chuyển ống kính mượt.
- [ ] Tap-to-focus, khóa AF/AE, bù phơi sáng, zoom, flash.
- [ ] Xuất HEIF hoặc JPEG chất lượng cao theo cài đặt; giữ EXIF và hướng ảnh.

**Hoàn thành khi:** chụp được ảnh ở độ phân giải đầy đủ của cảm biến, trả về đường dẫn file; có unit test cho lớp Dart và tài liệu API trong `packages/native_camera/README.md`.

### Phase 2 — Chống mờ (điểm khác biệt)

- [ ] Service `StabilityService` đọc gyroscope/accelerometer, tính mức rung trung bình trong 300 ms.
- [ ] Hiển thị chỉ báo "giữ vững máy" trên màn hình chụp.
- [ ] Tùy chọn **"Chụp khi máy ổn định"**: nhấn nút chụp thì chờ tối đa 1 giây cho đến khi rung dưới ngưỡng rồi mới chụp.
- [ ] **Burst 3 khung hình** (tùy chọn trong cài đặt, mặc định bật khi ánh sáng yếu): tính độ nét bằng **phương sai Laplacian** (viết native hoặc dùng isolate trên ảnh thu nhỏ), chọn khung nét nhất.
- [ ] Cảnh báo "Ảnh có thể bị mờ, chụp lại?" nếu điểm nét dưới ngưỡng.
- [ ] Cảnh báo ánh sáng yếu, gợi ý bật đèn.

**Hoàn thành khi:** có test đơn vị cho hàm tính độ nét với ảnh mẫu nét và mờ; ngưỡng cấu hình được ở một chỗ duy nhất.

### Phase 3 — Watermark

Thông tin có thể đóng dấu: ngày giờ, múi giờ, tọa độ, địa chỉ, độ cao, la bàn (hướng), ghi chú, tên dự án, tên người chụp, logo.

- [ ] Model `WatermarkConfig` (JSON, lưu cục bộ): các trường bật/tắt, thứ tự, font, kích thước (theo % chiều rộng ảnh), màu, độ mờ, nền, vị trí (4 góc + giữa dưới), căn lề.
- [ ] Định dạng ngày giờ: tối thiểu 6 mẫu (ví dụ `dd/MM/yyyy HH:mm:ss`, `yyyy-MM-dd HH:mm`, 12 giờ AM/PM, kèm thứ).
- [ ] **Vẽ watermark native trên ảnh gốc full-res** (không chụp màn hình preview). Kích thước chữ tỉ lệ theo độ rộng ảnh để nhìn giống nhau ở mọi độ phân giải.
- [ ] Chữ dễ đọc trên mọi nền: có bóng hoặc nền mờ nửa trong suốt.
- [ ] Preview watermark trực tiếp trên màn hình chụp (lớp overlay Flutter dùng cùng config).
- [ ] Màn hình chỉnh watermark với preview thời gian thực.
- [ ] 5 template dựng sẵn: Tối giản, Đầy đủ, Giao hàng, Công trường, Chấm công.
- [ ] Tùy chọn **lưu thêm ảnh gốc không watermark**.
- [ ] Giữ nguyên EXIF, ghi thêm thông tin GPS và thời gian vào EXIF.
- [ ] Hiệu năng: xử lý trong isolate/thread nền, giao diện không bị khựng; ảnh 50MP xử lý dưới 3 giây trên máy tầm trung.

**Hoàn thành khi:** có golden test hoặc test so sánh ảnh cho ít nhất 3 template; kiểm tra tay trên 2 độ phân giải khác nhau cho kết quả nhìn tương đương.

### Phase 4 — Dịch vụ thời gian và vị trí

- [ ] `LocationService`: xin quyền, lấy vị trí độ chính xác cao, hiển thị độ chính xác (±m), cache vị trí cuối.
- [ ] `AddressService`: geocoding, **fallback tọa độ khi không có mạng**, cache theo tọa độ làm tròn.
- [ ] `TimeService`: dùng giờ hệ thống làm mặc định, hiển thị múi giờ; cho phép chọn múi giờ khác. (NTP để Phase 6.)
- [ ] Phát hiện mock location trên Android và ghi cờ `isMockLocation` vào metadata (chưa chặn).
- [ ] Xử lý đầy đủ các trường hợp: từ chối quyền, tắt GPS, không có tín hiệu; app vẫn chụp được và hiển thị "Không có vị trí".

### Phase 5 — Ứng dụng hoàn chỉnh (MVP)

- [ ] **Onboarding:** 3 màn hình ngắn + xin quyền camera/vị trí kèm giải thích rõ lý do.
- [ ] **Màn hình chụp:** preview toàn màn hình, nút chụp lớn, chuyển ống kính, flash, zoom (pinch + nút 0.5x/1x/2x), lưới, tap-to-focus, thanh bù phơi sáng, chỉ báo ổn định, nút vào thư viện và cài đặt. Mở app đến lúc chụp được dưới 1,5 giây.
- [ ] **Màn xem ảnh sau chụp:** xem ảnh, lưu, chia sẻ, xóa, chụp lại.
- [ ] **Thư viện trong app:** lưới ảnh, lọc theo ngày, xem chi tiết, chia sẻ nhiều ảnh, xóa; lưu metadata bằng `drift`.
- [ ] **Lưu vào thư viện máy** (album "TimestampCamera"), xử lý quyền đúng theo phiên bản Android/iOS.
- [ ] **Cài đặt:** chất lượng ảnh (Tối đa / Cân bằng), định dạng (JPEG/HEIC), watermark, burst, chụp khi ổn định, lưu ảnh gốc, ngôn ngữ, giao diện.
- [ ] Xử lý lỗi thân thiện: hết bộ nhớ, camera bị chiếm, mất quyền.
- [ ] Icon app, splash screen, tên hiển thị "TimestampCamera".
- [ ] Màn hình Giới thiệu/Chính sách quyền riêng tư (nội dung tóm tắt, dữ liệu chỉ lưu trên máy).

**Hoàn thành khi:** luồng đầy đủ chụp → watermark → lưu → xem lại → chia sẻ chạy được trên emulator Android; build release Android thành công (`flutter build apk --release` và `appbundle`).

### Phase 6 — Mở rộng (chỉ làm nếu còn thời gian)

- [ ] Template theo ngành bổ sung, mini-map trong ảnh.
- [ ] Xuất PDF báo cáo kèm ảnh.
- [ ] Giờ NTP, mã băm SHA-256 của ảnh gốc, lưu vào metadata.
- [ ] Quay video có timestamp.
- [ ] Widget màn hình chính và mở nhanh từ màn hình khóa.

## 5. Tiêu chí chất lượng

**Chất lượng ảnh**

- Ảnh chụp ra luôn ở độ phân giải **tối đa** thiết bị cho phép với chế độ "Tối đa".
- Tuyệt đối **không** dùng ảnh chụp từ preview hoặc từ `RepaintBoundary`.
- Watermark phải được vẽ trên ảnh gốc, không làm giảm chất lượng ảnh gốc (JPEG ≥ 95).

**Mã nguồn**

- `flutter analyze` không có warning/error.
- Test đơn vị cho: tính độ nét, định dạng ngày giờ, model watermark, parse cấu hình.
- Không dùng API đã deprecated nếu có thay thế.
- Không hardcode chuỗi hiển thị, dùng i18n.

**Hiệu năng**

- Preview giữ 30 FPS trở lên trên máy tầm trung.
- Không giữ nhiều bitmap full-res cùng lúc trong bộ nhớ; giải phóng ngay sau khi xử lý.
- Mọi xử lý ảnh nặng chạy ngoài UI thread.

**Quyền riêng tư**

- Không có tracking, analytics hay gọi mạng khác ngoài geocoding.
- Dữ liệu vị trí chỉ lưu cục bộ.
- Tuân thủ chính sách Google Play và App Store về giải thích quyền.

## 6. Giới hạn môi trường cần lưu ý

- **Biên dịch iOS cần macOS và Xcode.** Nếu đang chạy trên Linux/Windows: vẫn viết đầy đủ code Swift và cấu hình iOS, đảm bảo cú pháp đúng, nhưng ghi rõ trong `docs/TESTING.md` rằng **iOS chưa được build/test** và liệt kê checklist việc cần làm trên Mac (`pod install`, build, chạy trên máy thật).
- Camera thật chỉ kiểm tra được trên **thiết bị thật**. Emulator chỉ cho camera giả, nên các phần chất lượng ảnh, burst, anti-blur phải ghi checklist test tay trong `docs/TESTING.md`.
- Nếu một plugin không tương thích, tìm phương án thay thế tương đương và ghi vào `docs/DECISIONS.md`.

## 7. Checklist test tay (ghi vào docs/TESTING.md khi hoàn thành)

- [ ] Chụp ở ánh sáng mạnh, yếu, ngược sáng: ảnh đủ nét, watermark đọc được.
- [ ] Chụp với ống kính main, ultra-wide, tele: đúng camera, đúng độ phân giải.
- [ ] Bật/tắt GPS, bật chế độ máy bay: app không crash, watermark hiển thị đúng trạng thái.
- [ ] Từ chối rồi cấp lại quyền camera/vị trí.
- [ ] Xoay máy dọc/ngang: hướng ảnh và vị trí watermark đúng.
- [ ] Chụp liên tục 50 ảnh: không rò rỉ bộ nhớ, không crash.
- [ ] Ảnh lưu vào thư viện máy có EXIF và mở được ở app khác.
- [ ] Chia sẻ qua Zalo, Messenger, email: ảnh không bị mất watermark.

## 8. Báo cáo cuối cùng

Khi xong (hoặc hết thời gian), tạo `docs/REPORT.md` gồm:

1. Những gì đã hoàn thành theo từng Phase.
2. Những gì chưa làm và lý do.
3. Các lỗi đã biết (từ `BLOCKERS.md`).
4. Cách build và chạy (Android, iOS).
5. Việc cần làm tiếp theo, xếp theo ưu tiên.

---

## PROGRESS

> Claude Code cập nhật mục này sau mỗi task.

| Phase | Trạng thái | Ghi chú |
|---|---|---|
| 0. Khởi tạo | ✅ Xong | |
| 1. Plugin camera native | 🟡 Android xong (chưa test máy thật), iOS viết chưa build | |
| 2. Chống mờ | ✅ Code + test | |
| 3. Watermark | 🟡 Xong, thiếu golden test | |
| 4. Thời gian và vị trí | ✅ Xong | |
| 5. Ứng dụng hoàn chỉnh (MVP) | 🟡 Xong, chưa test máy thật | Xem docs/REPORT.md |
| 6. Mở rộng | 🟡 Video (Android xong, iOS chưa build), PDF, SHA-256, NTP, 8 template xong | Chưa làm: mini-map, widget màn hình chính (xem DECISIONS) |
