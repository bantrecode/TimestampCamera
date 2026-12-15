# TimestampCamera — Hướng dẫn cho Claude Code

> File này nằm ở thư mục gốc của repo với tên `CLAUDE.md`. Claude Code đọc nó ở đầu mỗi phiên.
> Trạng thái hiện tại: **MVP (Phase 0–5) và phần lớn Phase 6 đã xong, phát hành tới v1.5.7** (xem mục PROGRESS và mục 9–11 ở cuối file).
> Ban đầu dự án được xây theo kiểu chạy tự động qua đêm ("Tự quyết định, không hỏi lại. Cập nhật mục PROGRESS sau mỗi task"). Từ giờ làm việc theo từng yêu cầu của người dùng, nhưng các nguyên tắc ở mục 1 và quy trình ở mục 10 vẫn là bắt buộc.

---

## 0. Mục tiêu

Xây dựng app **TimestampCamera** chạy trên **Android và iOS**: chụp ảnh **chất lượng cao nhất có thể**, đóng dấu thời gian, vị trí GPS, ghi chú lên ảnh, lưu vào thư viện, chia sẻ, chạy **offline hoàn toàn**.

**Phạm vi ban đầu: hoàn thành MVP (Phase 0 đến Phase 5), Phase 6 làm nếu còn thời gian.** Cả hai đã xong (trừ vài mục ghi rõ ở PROGRESS). Các tính năng làm thêm theo yêu cầu người dùng sau MVP được ghi ở mục 9, không nằm trong kế hoạch gốc.

Ký hiệu checklist: `[x]` đã xong và có mã nguồn; `[ ]` chưa làm hoặc chưa kiểm chứng (kèm ghi chú lý do).

## 1. Nguyên tắc làm việc (bắt buộc)

1. **Tự quyết định.** Gặp điểm mơ hồ thì chọn phương án đơn giản, ổn định nhất, ghi lý do vào `docs/DECISIONS.md`, rồi làm tiếp. Không dừng lại hỏi.
2. **Làm theo thứ tự Phase.** Mỗi task xong phải: build được, test/analyze không lỗi, commit git với message rõ ràng.
3. **Không bỏ qua lỗi.** Task nào lỗi build không sửa được sau 3 lần thử, ghi vào `docs/BLOCKERS.md`, bỏ qua task đó, làm task kế tiếp.
4. **Ưu tiên số 1 là chất lượng ảnh**, sau đó mới tới tính năng phụ.
5. **Cập nhật mục PROGRESS** ở cuối file này sau mỗi task (đánh dấu `[x]`).
6. Mã nguồn, tên biến, comment bằng tiếng Anh. Chuỗi hiển thị cho người dùng dùng tiếng Việt và tiếng Anh (i18n), mặc định theo ngôn ngữ máy.
7. Không thêm quảng cáo, không thu thập dữ liệu, không gọi mạng trong luồng chụp ảnh. Ngoại lệ do người dùng yêu cầu (v1.5.6): màn "Quét thông tin thiết bị" có thể gọi Gemini API khi người dùng đã nhập API key (xem docs/DECISIONS.md); không có key thì hoàn toàn offline.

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

- [x] Tạo project Flutter, bật null-safety, cấu hình `analysis_options.yaml` (lint nghiêm).
- [x] Khởi tạo git, `.gitignore`, commit đầu tiên.
- [x] Tạo cấu trúc thư mục ở mục 3.
- [x] Thêm dependencies ở mục 2.
- [x] Cấu hình quyền: `CAMERA`, `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION` (Android Manifest); `NSCameraUsageDescription`, `NSLocationWhenInUseUsageDescription`, `NSPhotoLibraryAddUsageDescription` (iOS Info.plist) với mô tả tiếng Việt và tiếng Anh.
- [x] Thiết lập i18n (vi, en) và theme sáng/tối.
- [x] Thêm CI workflow (GitHub Actions): `flutter analyze`, `flutter test`, build Android.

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

- [x] Preview qua `TextureRegistry` của Flutter.
- [x] `ImageCapture` với `CAPTURE_MODE_MAXIMIZE_QUALITY`.
- [x] Chọn **độ phân giải tối đa** thiết bị hỗ trợ cho ảnh tĩnh (không dùng độ phân giải preview).
- [x] Hỗ trợ chọn ống kính: main, ultra-wide, tele (nếu có). Mặc định luôn là camera chính.
- [x] Tap-to-focus, khóa AF/AE, bù phơi sáng, zoom, flash/torch.
- [x] Kiểm tra và bật CameraX Extensions (HDR, Night, Auto) khi thiết bị hỗ trợ; cho phép bật/tắt trong cài đặt.
- [x] Xuất JPEG chất lượng 95 trở lên, giữ EXIF và xoay ảnh đúng hướng.

**iOS (Swift, AVFoundation):**

- [ ] `AVCaptureSession` + `AVCapturePhotoOutput`, preview qua texture/`FlutterTexture`.
- [ ] `photoQualityPrioritization = .quality`; `maxPhotoDimensions` đặt mức cao nhất thiết bị hỗ trợ.
- [ ] Dùng virtual device (Triple/Dual/DualWide) khi có để chuyển ống kính mượt.
- [ ] Tap-to-focus, khóa AF/AE, bù phơi sáng, zoom, flash.
- [ ] Xuất HEIF hoặc JPEG chất lượng cao theo cài đặt; giữ EXIF và hướng ảnh.

> Ghi chú iOS: toàn bộ code Swift (ảnh, video, cắt tỷ lệ khung hình, watermark) **đã viết nhưng chưa từng được biên dịch** vì môi trường là Windows. Các mục iOS ở trên giữ `[ ]` cho đến khi build và thử trên Mac (checklist ở `docs/TESTING.md`).

**Hoàn thành khi:** chụp được ảnh ở độ phân giải đầy đủ của cảm biến, trả về đường dẫn file; có unit test cho lớp Dart và tài liệu API trong `packages/native_camera/README.md`.

### Phase 2 — Chống mờ (điểm khác biệt)

- [x] Service `StabilityService` đọc gyroscope/accelerometer, tính mức rung trung bình trong 300 ms.
- [x] Hiển thị chỉ báo "giữ vững máy" trên màn hình chụp.
- [x] Tùy chọn **"Chụp khi máy ổn định"**: nhấn nút chụp thì chờ tối đa 1 giây cho đến khi rung dưới ngưỡng rồi mới chụp.
- [x] **Burst 3 khung hình** (tùy chọn trong cài đặt, mặc định bật khi ánh sáng yếu): tính độ nét bằng **phương sai Laplacian** (viết native hoặc dùng isolate trên ảnh thu nhỏ), chọn khung nét nhất.
- [x] Cảnh báo "Ảnh có thể bị mờ, chụp lại?" nếu điểm nét dưới ngưỡng.
- [x] Cảnh báo ánh sáng yếu, gợi ý bật đèn.

**Hoàn thành khi:** có test đơn vị cho hàm tính độ nét với ảnh mẫu nét và mờ; ngưỡng cấu hình được ở một chỗ duy nhất.

### Phase 3 — Watermark

Thông tin có thể đóng dấu: ngày giờ, múi giờ, tọa độ, địa chỉ, độ cao, la bàn (hướng), ghi chú, tên dự án, tên người chụp, logo.

- [x] Model `WatermarkConfig` (JSON, lưu cục bộ): các trường bật/tắt, thứ tự, font, kích thước (theo % chiều rộng ảnh), màu, độ mờ, nền, vị trí (4 góc + giữa dưới), căn lề.
- [x] Định dạng ngày giờ: tối thiểu 6 mẫu (ví dụ `dd/MM/yyyy HH:mm:ss`, `yyyy-MM-dd HH:mm`, 12 giờ AM/PM, kèm thứ).
- [x] **Vẽ watermark native trên ảnh gốc full-res** (không chụp màn hình preview). Kích thước chữ tỉ lệ theo độ rộng ảnh để nhìn giống nhau ở mọi độ phân giải.
- [x] Chữ dễ đọc trên mọi nền: có bóng hoặc nền mờ nửa trong suốt.
- [x] Preview watermark trực tiếp trên màn hình chụp (lớp overlay Flutter dùng cùng config).
- [x] Màn hình chỉnh watermark với preview thời gian thực.
- [x] 5 template dựng sẵn: Tối giản, Đầy đủ, Giao hàng, Công trường, Chấm công.
- [x] Tùy chọn **lưu thêm ảnh gốc không watermark**.
- [x] Giữ nguyên EXIF, ghi thêm thông tin GPS và thời gian vào EXIF.
- [ ] Hiệu năng: xử lý trong isolate/thread nền, giao diện không bị khựng; ảnh 50MP xử lý dưới 3 giây trên máy tầm trung.

> Mục hiệu năng (50MP dưới 3 giây): việc vẽ chạy ở thread nền, giao diện không khựng, nhưng **chưa đo thời gian trên máy tầm trung thật**.

**Hoàn thành khi:** có golden test hoặc test so sánh ảnh cho ít nhất 3 template (đã có `test/watermark_golden_test.dart`; chạy cục bộ, CI bỏ qua vì phụ thuộc nền tảng); kiểm tra tay trên 2 độ phân giải khác nhau cho kết quả nhìn tương đương.

### Phase 4 — Dịch vụ thời gian và vị trí

- [x] `LocationService`: xin quyền, lấy vị trí độ chính xác cao, hiển thị độ chính xác (±m), cache vị trí cuối.
- [x] `AddressService`: geocoding, **fallback tọa độ khi không có mạng**, cache theo tọa độ làm tròn.
- [x] `TimeService`: dùng giờ hệ thống làm mặc định, hiển thị múi giờ; cho phép chọn múi giờ khác. (NTP để Phase 6.)
- [x] Phát hiện mock location trên Android và ghi cờ `isMockLocation` vào metadata (chưa chặn).
- [x] Xử lý đầy đủ các trường hợp: từ chối quyền, tắt GPS, không có tín hiệu; app vẫn chụp được và hiển thị "Không có vị trí".

### Phase 5 — Ứng dụng hoàn chỉnh (MVP)

- [x] **Onboarding:** 3 màn hình ngắn + xin quyền camera/vị trí kèm giải thích rõ lý do.
- [x] **Màn hình chụp:** preview toàn màn hình, nút chụp lớn, chuyển ống kính, flash, zoom (pinch + nút 0.5x/1x/2x), lưới, tap-to-focus, thanh bù phơi sáng, chỉ báo ổn định, nút vào thư viện và cài đặt. Mở app đến lúc chụp được dưới 1,5 giây.
- [x] **Màn xem ảnh sau chụp:** xem ảnh, lưu, chia sẻ, xóa, chụp lại.
- [x] **Thư viện trong app:** lưới ảnh, lọc theo ngày, xem chi tiết, chia sẻ nhiều ảnh, xóa; lưu metadata bằng `drift`.
- [x] **Lưu vào thư viện máy** (album "TimestampCamera"), xử lý quyền đúng theo phiên bản Android/iOS.
- [x] **Cài đặt:** chất lượng ảnh (Tối đa / Cân bằng), định dạng (JPEG/HEIC), watermark, burst, chụp khi ổn định, lưu ảnh gốc, ngôn ngữ, giao diện.
- [x] Xử lý lỗi thân thiện: hết bộ nhớ, camera bị chiếm, mất quyền.
- [x] Icon app, splash screen, tên hiển thị "TimestampCamera".
- [x] Màn hình Giới thiệu/Chính sách quyền riêng tư (nội dung tóm tắt, dữ liệu chỉ lưu trên máy).

> Chưa đo: "mở app đến lúc chụp được dưới 1,5 giây" và `flutter build appbundle` (chỉ `apk --release` được build và phát hành thường xuyên).

**Hoàn thành khi:** luồng đầy đủ chụp → watermark → lưu → xem lại → chia sẻ chạy được trên emulator Android (**đã chạy trên AVD `Pixel_API_34`**); build release Android thành công (`flutter build apk --release` đã làm; `appbundle` chưa kiểm chứng).

### Phase 6 — Mở rộng (chỉ làm nếu còn thời gian)

- [x] Template theo ngành bổ sung, mini-map trong ảnh.
- [x] Xuất PDF báo cáo kèm ảnh.
- [x] Giờ NTP, mã băm SHA-256 của ảnh gốc, lưu vào metadata.
- [x] Quay video có timestamp.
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

> Mục 7 cần **điện thoại thật** (emulator chỉ có camera giả). Riêng "xoay máy dọc/ngang" đã được thử trên emulator (xoay cảm biến bằng `adb emu rotate`) cho cả ảnh lẫn video ở mọi tỷ lệ khung hình; vẫn nên thử lại trên máy thật.

- [ ] Chụp ở ánh sáng mạnh, yếu, ngược sáng: ảnh đủ nét, watermark đọc được. *(cần máy thật: emulator chỉ có một cảnh giả)*
- [ ] Chụp với ống kính main, ultra-wide, tele: đúng camera, đúng độ phân giải. *(cần máy thật: emulator chỉ có 1 camera sau)*
- [x] Bật/tắt GPS, bật chế độ máy bay: app không crash, watermark hiển thị đúng trạng thái. *(emulator: xem kết quả ở docs/TESTING.md)*
- [x] Từ chối rồi cấp lại quyền camera/vị trí. *(emulator)*
- [x] Xoay máy dọc/ngang: hướng ảnh và vị trí watermark đúng.
- [x] Chụp liên tục 50 ảnh: không rò rỉ bộ nhớ, không crash. *(emulator, camera giả; cần chạy lại trên máy thật vì ảnh 12–50MP)*
- [x] Ảnh lưu vào thư viện máy có EXIF và mở được ở app khác. *(emulator: EXIF đủ, mở được trong Google Photos)*
- [ ] Chia sẻ qua Zalo, Messenger, email: ảnh không bị mất watermark. *(mới kiểm tra được bảng chia sẻ hiện đúng ảnh đã có watermark; Zalo/Messenger/email không có trên emulator)*

## 8. Báo cáo cuối cùng

Khi xong (hoặc hết thời gian), tạo `docs/REPORT.md` gồm:

1. Những gì đã hoàn thành theo từng Phase.
2. Những gì chưa làm và lý do.
3. Các lỗi đã biết (từ `BLOCKERS.md`).
4. Cách build và chạy (Android, iOS).
5. Việc cần làm tiếp theo, xếp theo ưu tiên.

---

## PROGRESS

> Cập nhật mục này sau mỗi thay đổi đáng kể. Phiên bản hiện tại: **1.5.7** (build 14): đọc nhãn thiết bị bằng AI Gemini (tùy chọn, người dùng tự nhập key, có hàng chờ offline), nhiều MAC, nhãn tiếng Việt; sửa "Chụp lại", ghi chú vào bản ghi, khóa nét giữ vùng lấy nét. 1.5.7: nhãn Sony nhiều MAC đọc đúng LAN/Wi-Fi/BT, giữ đủ model (/1AF1), không đoán S/N từ mã QR.

| Phase | Trạng thái | Ghi chú |
|---|---|---|
| 0. Khởi tạo | ✅ Xong | CI ghim Flutter 3.47.7; golden test gắn tag, CI bỏ qua |
| 1. Plugin camera native | 🟡 Android xong và đã chạy trên emulator; iOS viết chưa build | Chưa thử camera thật ở bất kỳ nền tảng nào |
| 2. Chống mờ | ✅ Code + test | Ngưỡng ở `lib/core/constants/quality_thresholds.dart` |
| 3. Watermark | ✅ Xong (có golden test) | Chưa đo hiệu năng 50MP; 8 template |
| 4. Thời gian và vị trí | ✅ Xong | |
| 5. Ứng dụng hoàn chỉnh (MVP) | ✅ Xong, chạy được trên emulator | Chưa đo thời gian mở app; `appbundle` chưa kiểm chứng |
| 6. Mở rộng | 🟡 Xong: video (Android; iOS chưa build), PDF, SHA-256, NTP, 8 template, mini-map | Chưa làm: widget màn hình chính / mở nhanh từ màn khóa |

## 9. Tính năng làm thêm ngoài kế hoạch (theo yêu cầu người dùng)

Chi tiết lý do và cách làm nằm ở `docs/DECISIONS.md`.

- **Giao diện và chụp:** giao diện thiết kế lại, đặt tên file + đổi tên ảnh, nhiều font, lề watermark, hẹn giờ, chụp định kỳ, chạm màn hình để chụp, âm thanh màn trập, bộ đếm ảnh.
- **Tỷ lệ khung hình (v1.5.3+):** 3:4 (mặc định, nguyên khung), 4:5, 1:1, 16:9, 21:9, 9:16 cho cả ảnh và video. Nút ở thanh trên màn chụp và hàng chip trong bảng tùy chọn nhanh. Android cắt bằng `ViewPort` chung của CameraX (Preview + ImageCapture/VideoCapture); iOS cắt sau khi chụp/quay (Core Image + ImageIO, `AVAssetExportSession`). Tỷ lệ rộng (16:9, 21:9) tự **đảo thành khung cao khi cầm máy ngang** để ảnh ra ngang; native báo vùng đang dùng qua `frameAspect` để xem trước khớp ảnh lưu. Đang quay video thì không đổi vùng giữa chừng.
- **Video có timestamp (v1.3+):** CameraX `VideoCapture` ghi 1080p, sau đó Media3 Transformer đốt watermark đồng hồ chạy từng giây. Khung video cùng 4:3 với ảnh.
- **Logo:** vị trí cạnh chữ, 4 góc, giữa, hoặc lát kín chống sao chép; chỉnh cỡ và độ mờ.
- **Hồ sơ watermark và ghi chú nhanh:** hồ sơ là ảnh chụp toàn bộ `WatermarkConfig`; nhập giọng nói bằng nút micro của bàn phím.
- **Quét thông tin thiết bị → Excel/PDF:** OCR trên máy (ML Kit) đọc S/N, MAC, model; thêm mã vạch/QR; ghi vào file `.xlsx` theo dự án (tự viết `XlsxWriter`); màn "File Excel thiết bị" có danh sách thẻ, xem nội dung từng file ngay trong app, chia sẻ, xuất PDF kiểm kê, xóa. Có chế độ quét liên tục sau mỗi ảnh.
- **Mini-map** trong ảnh (ô bản đồ OSM đã cache, không gọi mạng lúc chụp).
- **Nút kiểm tra cập nhật** (Giới thiệu): đọc GitHub Releases, chọn APK theo ABI máy.

## 10. Quy trình làm việc và phát hành (bắt buộc)

### Trước khi báo "xong"
1. **Chạy app thật trước khi báo hoàn thành.** Không dựa vào việc build/analyze/test qua. Dùng emulator Android và thao tác đúng luồng người dùng, chụp màn hình để xem. Nhiều lỗi giao diện (tràn thanh nút, nhãn bị cắt) chỉ lộ ra khi chạy, không lộ ra ở analyze.
2. `flutter analyze` sạch và `flutter test` qua toàn bộ. Sửa giao diện thì thêm widget test ở kích thước điện thoại hẹp (320–360 dp, cỡ chữ tới 1,5) để bắt lỗi tràn; xác nhận test **fail trên code cũ** rồi mới tin nó.
3. Giao diện phải co giãn: không đặt cứng chiều rộng cho hàng nút; dùng `Expanded`, `Flexible`, `FittedBox(scaleDown)` hoặc `Wrap`. Màn hình hẹp nhất cần chịu được là 320 dp.
4. Báo thẳng những gì **chưa** thử (máy thật, iOS, các tỷ lệ chưa chạy...), đừng nói chung chung là đã ổn.

### Môi trường phát triển (Windows)
- Android SDK: `C:\dev\android-sdk` (`ANDROID_HOME`). `adb` ở `platform-tools`, `emulator` ở `emulator`; thêm vào `PATH` trong shell khi cần.
- Emulator: AVD **`Pixel_API_34`** (320×640, 160 dpi): `flutter emulators --launch Pixel_API_34`, chờ `adb shell getprop sys.boot_completed` = 1.
- Chạy nhanh: `flutter build apk --debug --target-platform android-x64`, rồi `adb install -r build/app/outputs/flutter-apk/app-debug.apk`, `adb shell am start -n com.timestampcamera.timestamp_camera/.MainActivity`, `adb exec-out screencap -p > file.png`. Cấp quyền trước bằng `adb shell pm grant <package> android.permission.CAMERA` (và `RECORD_AUDIO`, `ACCESS_FINE_LOCATION`).
- Xoay máy để thử hướng ảnh: `adb emu rotate` (xoay cảm biến; giao diện app khóa dọc nên giao diện không xoay). Xoay đủ 4 lần để về dọc.
- Máy **không có Python**; dùng bash/sed hoặc công cụ chỉnh sửa file.
- **Không chạy `dart format` lên cả file** chưa từng được format: nó viết lại toàn bộ file và làm diff phình ra hàng trăm dòng. Chỉ format file mới, hoặc không format.
- Sau khi sửa `lib/l10n/*.arb` chạy `flutter gen-l10n` (file `app_localizations*.dart` được commit).
- Cảnh báo git "LF will be replaced by CRLF" là bình thường trên Windows.
- Gradle: `kotlin.incremental=false` (cache pub ở ổ C:, dự án ở ổ D:); `compileSdk = 37`.

### Phát hành (GitHub Releases)
Người dùng cập nhật bằng nút trong app, nút này **chỉ đọc GitHub Release mới nhất**, không đọc commit. Push code không làm máy nhận cập nhật; phải tạo release với tag lớn hơn bản đang cài.
1. Nâng `version:` trong `pubspec.yaml` (ví dụ `1.5.4+11` → `1.5.5+12`, build number luôn tăng).
2. `flutter build apk --release --split-per-abi`, sau đó `flutter build apk --release`.
3. Đổi tên thành `TimestampCamera-vX.Y.Z-<abi>.apk` (arm64-v8a, armeabi-v7a, x86_64) và `TimestampCamera-vX.Y.Z.apk` (universal).
4. Commit, `git push`, rồi `gh release create vX.Y.Z <các file apk> --title "TimestampCamera vX.Y.Z" --notes "..."`. Bản universal phải nằm **cuối** danh sách file (xem `docs/DECISIONS.md`).
5. APK ký bằng khóa debug cục bộ để mọi bản cài đè được lên nhau (chưa có keystore phát hành cho Play Store).
- Commit kết thúc bằng dòng `Co-Authored-By` theo quy định của phiên làm việc. Chỉ commit, push, phát hành khi người dùng yêu cầu.

## 11. Giới hạn đã biết và việc cần làm tiếp (ưu tiên giảm dần)

1. **Thử trên điện thoại thật** (mục 7): chất lượng ảnh, ống kính ultra-wide/tele, burst, chống mờ, 50 ảnh liên tục, chia sẻ qua Zalo/Messenger. Mọi thứ cho đến nay mới chạy trên emulator với camera giả.
2. **Build và thử iOS trên Mac** (`docs/TESTING.md`): toàn bộ Swift chưa từng được biên dịch. Riêng iOS: xem trước chưa tự đổi sang khung cao khi xoay ngang với tỷ lệ 16:9/21:9, nên có thể lệch ảnh lưu.
3. Cắt tỷ lệ trên Android phụ thuộc `ViewPort` của CameraX: cần xác nhận trên vài dòng máy thật (đặc biệt khi bật CameraX Extensions HDR/Night). Mỗi lần xoay ngang/dọc với tỷ lệ rộng, camera được gắn lại (~0,4 giây, xem trước chớp nhẹ).
4. Đo hiệu năng: xử lý ảnh 50MP, thời gian mở app tới lúc chụp được, FPS xem trước.
5. `flutter build appbundle`, keystore phát hành, quy trình Play Store.
6. Chưa làm: widget màn hình chính và mở nhanh từ màn khóa; mini-map cho video; `freezed`/`riverpod_generator` vẫn nằm trong dev_dependencies nhưng không dùng (state viết tay, xem `DECISIONS.md`); thư mục `integration_test/` chưa có.
7. `docs/REPORT.md` được viết ở thời điểm MVP và **đã cũ** (vẫn ghi Phase 6 chưa làm, chưa có test golden/ViewModel): cập nhật lại khi cần báo cáo.
