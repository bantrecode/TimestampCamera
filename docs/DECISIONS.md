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
