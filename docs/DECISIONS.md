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
