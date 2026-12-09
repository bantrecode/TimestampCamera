# Testing

## Automated (run in CI and locally)

- `flutter analyze` — clean.
- `flutter test` — sharpness (sharp vs blurred), date formats (6 patterns), watermark model/JSON parsing, watermark line builder, settings parsing, blur threshold.
- `cd packages/native_camera && flutter test` — plugin Dart layer.

## Not verified yet

- **No Android device or emulator was available when this was built.** The app compiles and the release APK builds, but the camera pipeline (preview, capture at full resolution, burst, watermark rendering, EXIF) has **never run on a device**. Treat everything in the manual checklist below as untested.
- **iOS has not been built or tested** (needs macOS + Xcode). The Swift plugin was written without a compiler.
- No golden/image-comparison tests for the watermark yet (drawing happens natively; needs an instrumented test or a device).

## Mac checklist (iOS)

1. `flutter pub get && cd ios && pod install`.
2. `ios/Podfile` is generated on first build. Add to `post_install` for permission_handler:
   `config.build_settings['GCC_PREPROCESSOR_DEFINITIONS'] ||= ['$(inherited)', 'PERMISSION_CAMERA=1', 'PERMISSION_LOCATION_WHENINUSE=1']`
3. In Xcode, add `ios/Runner/vi.lproj/InfoPlist.strings` and `en.lproj/InfoPlist.strings` to the Runner target (Vietnamese permission text).
4. Fix any Swift compile errors in `NativeCameraPlugin.swift` (written without a compiler).
5. Run on a real iPhone; go through the manual checklist.
6. Verify `maxPhotoDimensions`, HEIC output, and `videoRotationAngle` availability (iOS 17+; older versions fall back to default orientation).

## Manual checklist (physical device)

- [ ] Bright, low-light and backlit shots: sharp enough, watermark readable.
- [ ] Main / ultra-wide / tele (0.5x/1x/2x buttons): correct camera, resolution (compare file size and dimensions in the photo screen to the sensor spec).
- [ ] GPS on/off, airplane mode: no crash, watermark shows "No location" / coordinates only.
- [ ] Deny then re-grant camera and location permissions.
- [ ] Rotate phone portrait/landscape: photo orientation and watermark placement correct.
- [ ] 50 consecutive shots: no memory growth or crash.
- [ ] Saved photo opens in other apps with EXIF (time, GPS).
- [ ] Share via Zalo, Messenger, email: watermark intact.
- [ ] 50MP photo watermark time < 3 s on a mid-range phone.
- [ ] Tap-to-focus reticle lands where tapped (check rotation mapping in `CameraController.focusAt`).
- [ ] Front camera: preview mirrored, photo not mirrored, focus position correct.
- [ ] Preview >= 30 FPS.
