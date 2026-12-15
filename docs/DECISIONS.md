# Decisions

- **Release signing:** APKs are built locally and signed with the local debug keystore so every release uses the same key and installs as an in-place update. Published through GitHub Releases (`gh release create`).
- **Portrait lock (Android):** Activity is locked to portrait; photo orientation comes from an `OrientationEventListener` driving `ImageCapture.targetRotation`, so landscape shots are still saved upright.
- **Watermark orientation:** drawn by transforming the canvas using the EXIF orientation instead of rotating the bitmap, so only one full-resolution bitmap is ever in memory. EXIF orientation is preserved.
- **Android output format:** JPEG only (quality 97 in Max mode). HEIC is iOS-only (Android HEIC writing needs API 34+ and is inconsistent).
- **Lens classification (Android):** based on 35mm-equivalent focal length relative to logical camera "0" (<0.75 ultra-wide, >1.6 tele).
- **Gradle:** `kotlin.incremental=false` because the pub cache (C:) and the project (D:) live on different drives, which breaks Kotlin incremental caches. `compileSdk = 37` because permission_handler_android requires it.
- **Package id:** `com.timestampcamera.timestamp_camera`.
- **State classes:** immutable classes with hand-written `copyWith` instead of `freezed` codegen — faster, fewer moving parts overnight. `freezed`/`riverpod_generator` remain in dev_dependencies but unused (remove later if never needed).
- **Preview framing:** the camera screen shows the exact 4:3 sensor frame (letterboxed) instead of a cropped full-screen preview, so what you see is what is saved.
- **Low-light detection:** no ambient light sensor plugin; low light is inferred from EXIF exposure time/ISO of the first frame, which drives "burst on low light".
- **Saving:** every capture is auto-saved to the system gallery after being indexed in the app database.

## Video recording (Android only)

- **Separate use-case sets per mode.** Photo mode binds Preview + ImageCapture only; video mode binds Preview + VideoCapture only. Binding all three would make many devices (LIMITED hardware level) cap the still resolution to the recording size, which would break the "maximum photo quality" rule. Switching mode rebinds the camera (~0.3 s).
- **Watermark burned in after recording** with Media3 Transformer (`OverlayEffect` + `BitmapOverlay`), not by drawing on the live preview. The overlay is a full-frame transparent bitmap drawn with the same `drawBlock` routine as photos, so size/position match stills. Dart pre-computes the text for each second of the clip, so the clock in the video keeps running. Cost: a re-encode after stopping (H.264, bitrate kept near the source, 4-40 Mbps).
- **Quality**: 1080p preferred, falling back to HD/SD. 4K is deliberately not offered because the post-recording re-encode would be very slow on mid-range phones.
- **Front camera** videos are mirrored (`MIRROR_MODE_ON_FRONT_ONLY`) and photos are saved mirrored, so the result matches the preview.
- **Audio** needs RECORD_AUDIO; if denied the clip is recorded silently.
- **iOS** (written on Windows, not compiled): `AVCaptureMovieFileOutput` (H.264, mirrored for the front camera) inside the same `AVCaptureSession`; photo mode uses the `.photo` preset, video mode switches to 1080p. The watermark is burned in by re-exporting with `AVAssetExportSession` + `AVVideoCompositionCoreAnimationTool`: a `CATextLayer` whose `string` is keyframe-animated once per second (discrete) so the clock runs. Text strings are tiny, unlike per-second full-frame bitmaps which would take hundreds of MB.
- DB schema v2 adds `isVideo`, `durationMs`, `thumbPath` to `Photos` (migration included).

## Phase 6 extras

- **SHA-256**: computed (streamed, `crypto`) on the raw capture *before* the watermark is drawn, stored in `photos.sha256` (DB schema v3). It proves the unstamped pixels; the stamped JPEG differs by design. Shown in the photo view (long-press copies the full hash) and in the PDF report. Videos are not hashed.
- **NTP**: own SNTP client over UDP (`core/time/ntp_clock.dart`, no dependency). Optional setting (off by default). The offset is fetched in the background when the setting is on; the shutter path only adds a stored offset, so capture stays offline and instant. On failure the device clock is used silently.
- **PDF report**: `pdf` package, one photo per A4 page with time, address, coordinates, note, size and hash. Photos are decoded at 1100 px width (never the full bitmap) and embedded as deflated raw pixels. Roboto is bundled (`assets/fonts`, Apache 2.0) because the built-in PDF fonts lack Vietnamese glyphs. Triggered from gallery multi-select; videos are skipped.
- **Templates**: added Inspection/QC, Real estate, Patrol/security (8 total).
- **Mini-map: not done.** A map needs tiles from the network (or large offline tile packs), which conflicts with the offline-only rule. Revisit with an offline vector map if wanted.
- **Home-screen widget / lock-screen launch: not done** (needs native widget code per platform; not testable here for iOS).

## Update check

- About screen has a "Check for updates" button: one GET to the GitHub Releases API, only when tapped (no background or automatic check, no identifiers sent). If a newer tag exists it opens the APK / release page in the browser; the user installs it manually (no in-app silent install, which Android forbids for sideloaded apps without extra permissions).
- Release manifest was missing `INTERNET` (only debug had it); added, also needed for NTP.
- Auto-update is only possible via a store (Play / App Store) or a self-update installer needing `REQUEST_INSTALL_PACKAGES`; not done.

## Logo placement, profiles, quick notes, device scan (v1.5)

- **Logo modes**: `withText` (old behaviour), four corners, `center` and `tiled`. `center`/`tiled` default to a faint opacity (0.25) and are the anti-copy marks. Drawn natively on the full-res photo and on video (Android Canvas, iOS Core Graphics / CALayer).
- **Profiles** are named snapshots of the whole `WatermarkConfig` (template, project, note, logo...). While a profile is active, every watermark edit is written back into it, so there is no separate "save" step. Stored as JSON in shared_preferences.
- **Quick notes** are a plain list of phrases in shared_preferences. **Voice input** uses the keyboard's microphone key instead of a speech plugin: no extra permission, no network use by the app, nothing to maintain.
- **Device scan (OCR → Excel)**: ML Kit on-device text recognition (bundled Latin model, works offline). `DeviceInfoParser` (pure Dart, tested) extracts S/N, MAC, model by label, tolerant of OCR slips; the user always confirms or edits before a row is saved. The unstamped original is scanned when available so the watermark text cannot confuse the parser.
- **Excel**: the `excel` package needs `xml <7`, which conflicts with `pdf`, so `.xlsx` is written by `XlsxWriter` (zip + XML via `archive`). Rows are kept as JSON in app storage (one log per project name) and the `.xlsx` is regenerated on share. R8 needs `-dontwarn` rules for the ML Kit scripts we do not bundle (`android/app/proguard-rules.pro`).
- **Barcode/QR** (ML Kit, same scan pass as OCR): machine-read values win over OCR guesses for serial/MAC. The scan screen lists logged rows with per-row delete. Release APKs should be built with `--split-per-abi` (arm64 ≈ 44 MB vs ≈ 103 MB fat).

## Mini-map, continuous scan, device logs (v1.6)

- **Mini-map** is a PNG rendered in Dart (`MinimapRepositoryImpl`) and stamped natively in a corner, reusing the logo drawing code. Photos only for now; video is not covered.
- **No network while capturing.** `render` reads only tiles already cached on disk. Tiles (OpenStreetMap, z17, 3x3 block, cache capped at 300 files, `© OpenStreetMap` drawn on the map as the licence requires, identifying User-Agent) are pre-fetched in the background while the preview is open, and only when the user turns on *Download OpenStreetMap tiles* (default OFF, because it sends coordinates to OSM). With it off, or no cache yet, a plain locator grid with pin and north arrow is stamped.
- **Scan after capture** (setting, also in the quick-options sheet) opens the device-scan screen after every photo; "Add and shoot next" returns straight to the camera.
- **Device logs screen** lists every project's log with row count, share and delete.
- **Inventory PDF**: summary table of all devices, then one card per device (photo ≤700 px wide, decoded one at a time, plus S/N, MAC, model, time, note, address, coordinates). Photos are matched to log rows by file name against the app's photo records; a deleted photo shows "no longer available" instead of failing the report.

## Update button picks the APK for the device ABI (v1.5.1)

- `UpdateChecker.pickApk` prefers a release asset whose name contains the running ABI (`arm64-v8a`, `armeabi-v7a`, `x86_64`, detected with `Abi.current()`), then a universal APK (no ABI in the name), then any APK.
- **Release recipe:** upload the three `--split-per-abi` APKs first and the universal APK **last**. Apps up to v1.5.0 take the *last* `.apk` in the list, so they keep getting the universal file; newer apps get the small per-ABI file.
  `flutter build apk --release --split-per-abi` then `flutter build apk --release`, rename to `TimestampCamera-vX.Y.Z-<abi>.apk` / `TimestampCamera-vX.Y.Z.apk`, and `gh release create` with the files in that order.

## Frame ratio and 4:3 video (v1.5.2 – v1.5.4)

- **Video frame is 4:3, same as photos** (was 9:16): the video screen looked squeezed next to the photo screen. `Recorder.setAspectRatio(RATIO_4_3)` plus a 3:4 `ViewPort`; the preview stream is 4:3 in both modes.
- **Frame ratio option** (3:4 default, 4:5, 1:1, 16:9, 21:9, 9:16), stored in `AppSettings.aspect`. Android uses one `ViewPort` (FILL_CENTER) shared by Preview and ImageCapture/VideoCapture, so CameraX crops the saved file and the Flutter preview is a matching center crop (`CameraPreviewTexture.cropAspect`). 3:4 photos keep the plain binding (no crop, no re-encode). Tap-to-focus coordinates are mapped from the cropped view back to the full sensor frame.
- **Wide ratios flip when the phone is held sideways.** A ratio is defined in the upright portrait frame, so held landscape 16:9 used to produce a tall 9:16 photo. The orientation tracker now triggers a debounced rebind (400 ms) with the ViewPort swapped to `(min, max)` for wide ratios, so the saved photo is wide. Tall ratios and 1:1 already rotate correctly and are not rebound. A running recording is never rebound. Android publishes the region in use as `frameAspect` so the preview matches.
- **iOS** crops after capture (`cropPhoto`: Core Image + ImageIO keeping metadata; `cropVideo`: `AVAssetExportSession` with a layer transform). Rule: if the upright result is wider than tall, use the wide form of the ratio. Not compiled; the preview does not flip for sideways holds yet.
- **Narrow-screen layouts:** action bars use `Expanded` children (equal shares, 2-line labels) and the camera top bar's left group is a `FittedBox(scaleDown)`; verified on a 320 dp emulator and by `test/photo_view_layout_test.dart`.

## v1.5.6 — Đọc nhãn thiết bị bằng AI (Gemini), offline-first
- **Yêu cầu người dùng:** SN và các thông tin khác phải chính xác; parser thủ công không đủ với nhãn tiếng Việt, nhãn không có chữ "Model", và nhãn nhiều MAC.
- **Quyết định:** thêm bước xác nhận bằng Gemini API (`AiLabelReader`). Bước 1 chỉ gửi chữ OCR; chỉ khi thiếu SN/model hoặc AI không chắc mới gửi thêm ảnh thu nhỏ (1600px). Đây là ngoại lệ có chủ đích của nguyên tắc "không gọi mạng"; mặc định tắt vì cần API key.
- **API key:** do người dùng tự nhập, lưu trong SharedPreferences trên máy. Không nhúng vào mã nguồn/APK vì APK công khai trên GitHub.
- **Chọn model tự động:** lấy `models.list` (cache 24h), ưu tiên Flash-Lite ổn định > Flash ổn định > preview > alias `-latest`; lỗi 404/429/5xx thì thử model kế tiếp (tối đa 6) và nhớ model chạy được. Danh sách dự phòng: `gemini-3.5-flash-lite`, `gemini-flash-latest`. Lý do: model bị ngừng/quá tải thường xuyên (đã gặp 503 và 404 khi thử).
- **Online/offline:** kiểm tra mạng bằng DNS lookup 3 giây (không thêm plugin). Offline: lưu theo OCR, đánh dấu `aiPending` kèm đường dẫn ảnh; `AiSyncHost` chạy bù khi mở app, khi quay lại foreground và mỗi phút. AI chắc chắn thì ghi đè, không chắc chỉ điền ô trống.
- **Nhiều MAC:** mỗi MAC một dòng kèm loại (LAN/Wi-Fi/BT, suy từ MAC-E/W/B), một MAC thì giữ nguyên dạng cũ.
- **Chưa kiểm chứng (cũ, xem v1.5.7 bên dưới):** luồng online/offline chưa chạy trên emulator/máy thật (emulator treo); khóa nét Android mới giữ vùng lấy nét, chưa khóa cứng chế độ AF.

## v1.5.7 — Sửa đọc nhãn Sony (nhiều MAC, model, S/N)

Đã chạy trên emulator `Pixel_API_34` với ảnh nhãn Samsung và Sony thật (đẩy đè vào file ảnh của app), cả offline lẫn online.
- **Mã QR dạng danh sách** (`model,số,MAC,MAC,MAC,mã`): chỉ lấy MAC (phải có dấu `:`/`-`/`.`, vì chuỗi 12 ký tự hex như `B0000B9BD741` không phải MAC), **không đoán S/N** từ token rời. Nếu mã có nhãn (`SN:...`) thì vẫn đọc như thường.
- **Gán loại MAC:** MAC từ mã vạch không có nhãn; nếu OCR thấy đủ chú thích `MAC-E/W/B` (số lượng khớp) thì gán theo thứ tự E=LAN, W=Wi-Fi, B=BT.
- **Model đầy đủ:** `DeviceInfoParser.fuller` giữ chuỗi dài hơn khi chuỗi kia là tiền tố của nó (`FW-55BZ40L/1AF1` thắng `FW-55BZ40L`).
- **Gộp kết quả AI:** `AiSyncService.mergeInfo` dùng chung cho màn quét và hàng chờ. AI chỉ ghi đè khi chắc chắn; riêng danh sách MAC thì thay nếu bao trùm các MAC đã đọc (thêm được tên LAN/Wi-Fi/BT dù AI không chắc).
- **Prompt AI:** S/N phải nằm cạnh chú thích S/N; số chỉ có trong mã vạch/QR hoặc mã sản phẩm không phải S/N. Giữ nguyên hậu tố model sau dấu `/`.
- **Sửa lỗi cũ:** regex MAC nhận nhầm `AC:AA:BB:CC:DD:EE` từ chữ "MAC:" dính liền; token S/N tách thêm theo dấu phẩy/chấm phẩy.
- **Chưa kiểm chứng:** máy thật, iOS; nhãn Sony không in S/N nên chưa biết S/N thật của thiết bị đó.
