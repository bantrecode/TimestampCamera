# Report

## Done

- **Phase 0**: Flutter project, lints, git, folder structure, dependencies, permissions (EN/VI on iOS), i18n (vi/en), light/dark theme, CI.
- **Phase 1**: `packages/native_camera` — Dart API + tests; Android CameraX (max-resolution still, MAXIMIZE_QUALITY, lens listing, focus/AE lock, EV, zoom, flash/torch, Extensions toggle, JPEG 97, EXIF orientation); iOS AVFoundation written but not compiled.
- **Phase 2**: stability service (gyro + accelerometer, 300 ms window), steady indicator, "capture when steady", burst of 3 with Laplacian-variance selection, blur warning, low-light warning (from EXIF exposure/ISO). Thresholds in `lib/core/constants/quality_thresholds.dart`.
- **Phase 3**: `WatermarkConfig` JSON, 6 date formats, 5 templates, native full-res rendering (Kotlin Canvas / Core Graphics), live Flutter overlay, editor screen, optional original copy, EXIF GPS + time.
- **Phase 4**: location service (accuracy, cache, mock flag), address lookup with offline fallback and rounded-coordinate cache, timezone choice, graceful no-location behaviour.
- **Phase 5**: onboarding, camera screen, review screen, in-app gallery (drift) with date filter and multi-share/delete, system gallery save (album "TimestampCamera"), settings, about/privacy, friendly errors.

## Not done / limits

- **Nothing has run on a real device** (see `docs/TESTING.md`). Expect first-run bugs in camera, rotation mapping and watermark placement.
- iOS not compiled.
- No golden tests for watermark rendering; no ViewModel/widget/integration tests.
- No logo watermark field; no app icon/splash beyond Flutter defaults; HEIC only on iOS.
- Uses hand-written immutable state instead of `freezed` (see DECISIONS).
- Burst on Android takes sequential shots (~1 s each in Max quality).
- Release APK is signed with the debug key (no Play Store signing yet).
- Phase 6 not started.

## Build and run

- Android: `flutter pub get && dart run build_runner build && flutter build apk --release`. Needs Android SDK 37 and JDK 17.
- iOS: on a Mac, follow the checklist in `docs/TESTING.md`.

## Next steps (priority)

1. Install on a real phone and run the manual checklist; fix what breaks.
2. Build/test iOS on a Mac.
3. Add watermark image-comparison tests and ViewModel tests.
4. Proper release keystore, app icon, splash.
5. Phase 6 items.
