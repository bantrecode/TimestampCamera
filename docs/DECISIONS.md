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
