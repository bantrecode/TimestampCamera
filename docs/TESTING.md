# Testing

## Automated (run in CI and locally)

- `flutter analyze` — clean.
- `flutter test` — sharpness (sharp vs blurred), date formats (6 patterns), watermark model/JSON parsing, watermark line builder, settings parsing, blur threshold.
- `cd packages/native_camera && flutter test` — plugin Dart layer.

## Not verified yet

- **Real devices:** nothing has run on a physical phone yet. Since v1.5.4 the Android app has been run on the `Pixel_API_34` emulator (virtual camera only); see "Emulator run" below for what that covers. Real-camera items stay unchecked.
- **iOS has not been built or tested** (needs macOS + Xcode). The Swift plugin was written without a compiler.
- Watermark golden tests exist (`test/watermark_golden_test.dart`, run locally; CI skips them as platform-dependent).

## Mac checklist (iOS)

1. `flutter pub get && cd ios && pod install`.
2. `ios/Podfile` is generated on first build. Add to `post_install` for permission_handler:
   `config.build_settings['GCC_PREPROCESSOR_DEFINITIONS'] ||= ['$(inherited)', 'PERMISSION_CAMERA=1', 'PERMISSION_LOCATION_WHENINUSE=1', 'PERMISSION_MICROPHONE=1']` (the microphone one is needed for video)
3. In Xcode, add `ios/Runner/vi.lproj/InfoPlist.strings` and `en.lproj/InfoPlist.strings` to the Runner target (Vietnamese permission text).
4. Fix any Swift compile errors in `NativeCameraPlugin.swift` (written without a compiler).
5. Run on a real iPhone; go through the manual checklist.
6. Verify `maxPhotoDimensions`, HEIC output, and `videoRotationAngle` availability (iOS 17+; older versions fall back to default orientation).

## Manual checklist (physical device)

- [ ] Bright, low-light and backlit shots: sharp enough, watermark readable.
- [ ] Main / ultra-wide / tele (0.5x/1x/2x buttons): correct camera, resolution (compare file size and dimensions in the photo screen to the sensor spec).
- [x] (emulator) GPS on/off, airplane mode: no crash, watermark shows "No location" / coordinates only.
- [x] (emulator) Deny then re-grant camera and location permissions.
- [x] (emulator) Rotate phone portrait/landscape: photo orientation and watermark placement correct.
- [x] (emulator) 50 consecutive shots: no memory growth or crash. Re-run on a real phone (12–50 MP).
- [x] (emulator) Saved photo opens in other apps with EXIF (time, GPS).
- [ ] Share via Zalo, Messenger, email: watermark intact.
- [ ] 50MP photo watermark time < 3 s on a mid-range phone.
- [ ] Tap-to-focus reticle lands where tapped (check rotation mapping in `CameraController.focusAt`).
- [ ] Front camera: preview mirrored, photo not mirrored, focus position correct.
- [ ] Preview >= 30 FPS.

## Video checklist (Android)

- [ ] Record 10 s with the back camera; the clip plays with the watermark and the clock advancing each second.
- [ ] Same with the front camera (video is mirrored like the preview).
- [ ] Deny the microphone: the clip is still recorded (silent).
- [ ] Tap record twice quickly: friendly "too short" message, no crash.
- [ ] Press Home while recording: the clip is saved in the background.
- [ ] 5 minute recording on a real phone: watermark processing time and memory are acceptable.
- [ ] Preview framing matches the recorded video (16:9). The emulator only offers a 4:3 preview, so check this on a real device.
- [ ] Clip appears in the system gallery album "TimestampCamera" and opens in other apps; share via Zalo/Messenger keeps the watermark.

## Frame ratio checklist (iOS)

Photos are center-cropped after capture (`cropPhoto`, Core Image + ImageIO) and videos after recording (`cropVideo`, AVAssetExportSession). Written without a compiler. On a Mac: check that each ratio (3:4, 4:5, 1:1, 16:9, 21:9, 9:16) gives a photo and a video framed like the preview, that EXIF/GPS survive the photo crop, and that the cropped video keeps audio and orientation.

## Video checklist (iOS, on a Mac and a real iPhone)

The iOS video code (`NativeCameraPlugin.swift`, section "Video") was written without a compiler. Expect to fix compile errors first.

- [ ] Add `PERMISSION_MICROPHONE=1` to the Podfile (see step 2 above); `NSMicrophoneUsageDescription` is already in Info.plist and both `InfoPlist.strings`.
- [ ] Switching Photo/Video keeps the preview running; switching back restores max-resolution stills (check photo dimensions).
- [ ] Record 10 s back and front camera; the clip plays with the clock advancing each second, upright (no sideways video).
- [ ] The watermark text animates once per second (CATextLayer `string` keyframes). If it does not change, replace with a per-second CALayer `contents` of small bitmaps.
- [ ] Watermark position/size matches photos (bottom-left by default); the export is not mirrored/flipped (Core Animation tool uses a bottom-left origin).
- [ ] Deny the microphone: video is recorded without sound.
- [ ] Very short tap-tap: friendly "too short" message.
- [ ] Clip lands in the Photos album "TimestampCamera"; shares via Zalo/Messenger with the watermark.

## Phase 6 extras (manual checks)

- [ ] Settings > Network time (NTP) on, then set the phone clock 2 min wrong: stamped time should be correct after a few seconds online; offline it falls back to device time.
- [ ] Capture a photo: the viewer shows `SHA-256: ...`; long-press the info text copies the full hash. `sha256sum` of the `_original` file (Save original on) must match.
- [ ] Gallery: select several photos > PDF icon > share sheet opens with a multi-page PDF; Vietnamese text renders; works with 20+ photos without running out of memory.
- [ ] Watermark editor lists 8 templates; the 3 new ones look right.

## Added in v1.5 (manual, on a real device)

- [ ] Logo: choose a logo, try each placement (with text, 4 corners, centre, tiled); size and opacity sliders change the preview and the saved photo; same result on a video.
- [ ] Logo "centre" and "tiled" at 0.25 opacity do not hide the subject; tiled pattern covers the whole photo evenly.
- [ ] Profiles: create two profiles with different project/note/template; switch from the camera quick-options sheet; the next photo uses the selected profile; rename and delete via long-press.
- [ ] Quick notes: add a note from the editor, tap it to fill the note, long-press to remove; keyboard microphone dictates into the note field.
- [ ] Scan device info: photograph a label with S/N, MAC and model; the three fields are filled; edit, "Add to Excel", repeat for several devices, share the .xlsx and open it in Excel / Google Sheets (Vietnamese text and header row correct, one row per device).
- [ ] Scan with a blurry or unlabeled photo: fields stay empty, the message appears and manual entry works.
- [ ] iOS (not built here): `pod install`, build; logo placements on photo and video (CALayer, tiled uses a rotated container); ML Kit text recognition on device.

## Added in v1.6 (manual, on a real device)

- [ ] Scan after capture ON: shoot 5 labelled devices in a row; each opens the scan screen, "Add and shoot next" returns to the camera; open *Device Excel files* and check 5 rows.
- [ ] Device logs screen: two projects give two files; share opens a valid .xlsx; delete removes only that file.
- [ ] Mini-map OFF the network: stamped locator grid with pin appears in the chosen corner; with *Download OpenStreetMap tiles* ON and a data connection, wait a few seconds in the preview, then shoot: real map with credit text appears; switch to airplane mode and shoot in the same spot: still shows the map.
- [ ] Mini-map on a landscape and a portrait shot lands in the correct corner of the final photo.
- [ ] iOS (not built here): mini-map in `drawStandaloneLogo` for photos.
- [ ] Inventory PDF (Device Excel files → PDF icon): 20+ devices spans several pages with correct page numbers; photos, S/N, MAC, model visible; a row whose photo was deleted still renders; Vietnamese text displays correctly; share to Zalo/email opens.

## Emulator run (AVD `Pixel_API_34`, virtual camera) — 2026-12-12

Build: debug APK of the working tree after v1.5.4 (frame-ratio flip on landscape included). Camera input is the emulator's fixed virtual scene, so image *quality* is not assessed here.

| Manual item | Result | Evidence / notes |
|---|---|---|
| GPS off, airplane mode | Pass | With the location service off the app keeps stamping the **last cached fix** (pill still `±5 m`, photo still has coordinates and address) — by design ("cache last location") but there is no "stale" indicator; consider adding one. With location permission revoked + airplane mode: pill "Không có vị trí", photo saved and stamped "Không có vị trí", no crash. |
| Deny / re-grant permissions | Pass | Camera revoked → "Cần quyền camera…" screen with *Mở Cài đặt* / *Thử lại*; after re-grant the camera starts normally. Location revoked → app still shoots. |
| Rotate portrait / landscape | Pass | `adb emu rotate`. 3:4: 1392×1856 portrait, 1856×1392 landscape, watermark upright. 16:9 held sideways: 1856×1044 (wide). 4:5 sideways: 1740×1392. Video 16:9 sideways: 1024×576. |
| 50 consecutive shots | Pass | 50 new files in the album, no crash/ANR/OOM in logcat. `dumpsys meminfo`: Java heap 15.5 → 13.4 → 12.4 MB; native heap 39.6 → 58.1 (shot 25) → 42.9 MB (shot 50), i.e. memory returns, no growth trend. |
| EXIF + opens in another app | Pass | Pulled `Pictures/TimestampCamera/TS_…_087.jpg`: Make/Model, `DateTimeOriginal`, GPS latitude/longitude (+ref), altitude, orientation present. Opens upright with the watermark in Google Photos; album "TimestampCamera" is listed there. |
| Share keeps watermark | Partial | Android share sheet shows the stamped image. Zalo, Messenger and an email account are not available on the emulator — still to check on a phone. |
| Bright / low / backlit | Not tested | Needs a real camera. |
| Main / ultra-wide / tele | Not tested | Emulator exposes one back and one front camera. |
| 50 MP < 3 s, preview ≥ 30 FPS | Not tested | Needs a real mid-range phone. |
