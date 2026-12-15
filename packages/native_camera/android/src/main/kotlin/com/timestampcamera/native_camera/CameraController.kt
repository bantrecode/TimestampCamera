package com.timestampcamera.native_camera

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.BitmapFactory
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CaptureRequest
import android.os.Handler
import android.os.Looper
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.view.Surface
import androidx.camera.camera2.interop.Camera2CameraControl
import androidx.camera.camera2.interop.Camera2CameraInfo
import androidx.camera.camera2.interop.CaptureRequestOptions
import androidx.camera.camera2.interop.ExperimentalCamera2Interop
import androidx.camera.core.AspectRatio
import androidx.camera.core.Camera
import androidx.camera.core.CameraSelector
import androidx.camera.core.FocusMeteringAction
import androidx.camera.core.ImageCapture
import androidx.camera.core.ImageCaptureException
import androidx.camera.core.Preview
import androidx.camera.core.SurfaceOrientedMeteringPointFactory
import androidx.camera.core.resolutionselector.AspectRatioStrategy
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.extensions.ExtensionMode
import androidx.camera.extensions.ExtensionsManager
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.video.FallbackStrategy
import androidx.camera.video.FileOutputOptions
import androidx.camera.video.Quality
import androidx.camera.video.QualitySelector
import androidx.camera.video.Recorder
import androidx.camera.video.Recording
import androidx.camera.video.VideoCapture
import androidx.camera.video.VideoRecordEvent
import android.Manifest
import android.content.pm.PackageManager
import android.media.MediaMetadataRetriever
import androidx.core.content.ContextCompat
import androidx.exifinterface.media.ExifInterface
import androidx.lifecycle.LifecycleOwner
import io.flutter.view.TextureRegistry
import java.io.File
import java.util.concurrent.TimeUnit
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.roundToInt
import kotlin.math.sqrt

/**
 * Owns the CameraX session: preview texture, still capture at maximum
 * resolution, lens switching, focus / exposure / zoom / flash.
 */
@OptIn(ExperimentalCamera2Interop::class)
class CameraController(
    private val context: Context,
    private val textures: TextureRegistry,
    private val emitState: (Map<String, Any?>) -> Unit,
) {
    private val main = ContextCompat.getMainExecutor(context)
    private val handler = Handler(Looper.getMainLooper())

    var lifecycleOwner: LifecycleOwner? = null

    private var provider: ProcessCameraProvider? = null
    private var extensions: ExtensionsManager? = null
    private var camera: Camera? = null
    private var preview: Preview? = null
    private var imageCapture: ImageCapture? = null
    private var producer: TextureRegistry.SurfaceProducer? = null
    private var videoCapture: VideoCapture<Recorder>? = null
    private var activeRecording: Recording? = null
    private var recordingFile: File? = null
    private var onRecordingFinished: ((Result<Map<String, Any?>>) -> Unit)? = null

    private var config = Config()
    private var currentLensId: String? = null
    private var flashMode = "off"
    private var extensionActive = false
    private var previewW = 0
    private var previewH = 0

    private data class Config(
        val lensId: String? = null,
        val facing: String = "back",
        val quality: String = "max",
        val extensions: Boolean = false,
        /** "photo" binds Preview + ImageCapture (max still quality); "video" binds Preview + VideoCapture. */
        val mode: String = "photo",
        /** Output frame ratio (width:height, upright). 3:4 is the full sensor frame. */
        val aspectW: Int = 3,
        val aspectH: Int = 4,
    )

    /**
     * Decides which way the saved photo/video is rotated.
     *
     * The stock OrientationEventListener flips between 0 and 180 degrees when
     * the phone is held nearly flat (e.g. shooting a document on a table), so
     * photos came out randomly upside down. This tracker reads gravity itself:
     *  - it ignores readings while the phone is within ~40 degrees of flat;
     *  - it only leaves the current orientation once the phone is clearly
     *    (within 30 degrees) at another one, so there is hysteresis.
     * It starts upright (portrait), matching the locked-portrait UI.
     */
    private val orientationListener = object : SensorEventListener {
        private val sensors = context.getSystemService(Context.SENSOR_SERVICE) as SensorManager
        private var degrees = 0 // current device orientation: 0, 90, 180 or 270

        fun enable() {
            degrees = 0
            apply()
            sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)?.let {
                sensors.registerListener(this, it, SensorManager.SENSOR_DELAY_NORMAL)
            }
        }

        fun disable() = sensors.unregisterListener(this)

        override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit

        override fun onSensorChanged(e: SensorEvent) {
            val x = e.values[0]
            val y = e.values[1]
            val z = e.values[2]
            val g = sqrt(x * x + y * y + z * z)
            if (g < 1f) return
            // sin(40 deg) ~ 0.64: below this the phone is too flat to tell.
            if (sqrt(x * x + y * y) / g < 0.64f) return
            val angle = ((90.0 - Math.toDegrees(atan2(y.toDouble(), -x.toDouble()))) % 360.0 + 360.0) % 360.0
            val nearest = (((angle + 45.0) / 90.0).toInt() % 4) * 90
            val diff = abs(angle - nearest)
            val distance = minOf(diff, 360.0 - diff)
            if (nearest != degrees && distance <= 30.0) {
                degrees = nearest
                apply()
            }
        }

        /** True while the phone is held sideways (90 or 270 degrees). */
        val landscape: Boolean get() = degrees == 90 || degrees == 270

        private fun apply() {
            onOrientationChanged()
            val rotation = when (degrees) {
                90 -> Surface.ROTATION_270
                180 -> Surface.ROTATION_180
                270 -> Surface.ROTATION_90
                else -> Surface.ROTATION_0
            }
            imageCapture?.targetRotation = rotation
            // A running recording keeps the rotation it started with.
            if (activeRecording == null) videoCapture?.targetRotation = rotation
        }

        /** Re-applies the current rotation to freshly bound use cases. */
        fun reapply() = apply()
    }

    /**
     * Frame region (in the upright, portrait device frame) currently bound as
     * the ViewPort. Wide ratios (16:9, 21:9) are flipped to tall while the phone
     * is held sideways, so the saved photo is wide in the user's hand, not tall.
     */
    private var frameW = 3
    private var frameH = 4
    private var rebindPending = false

    private fun wantedFrame(): Pair<Int, Int> {
        val a = config.aspectW
        val b = config.aspectH
        return if (orientationListener.landscape) minOf(a, b) to maxOf(a, b) else a to b
    }

    /** Called on every orientation reading change; rebinds only if the region must flip. */
    private fun onOrientationChanged() {
        if (camera == null || rebindPending) return
        if (wantedFrame() == (frameW to frameH)) return
        rebindPending = true
        // Debounce, and never touch a running recording: it keeps its start region.
        handler.postDelayed({
            rebindPending = false
            if (camera != null && activeRecording == null && wantedFrame() != (frameW to frameH)) {
                withProvider({ }) { p -> bind(p) }
            }
        }, 400)
    }

    // ---------------------------------------------------------------- lenses

    fun getLenses(onDone: (Result<List<Map<String, Any?>>>) -> Unit) {
        withProvider(onDone) { p -> describeLenses(p) }
    }

    private class LensInfo(
        val id: String,
        val facing: String,
        val equivFocal: Double,
        val width: Int,
        val height: Int,
    )

    private fun rawLenses(p: ProcessCameraProvider): List<LensInfo> =
        p.availableCameraInfos.mapNotNull { info ->
            val c2 = Camera2CameraInfo.from(info)
            val chars = c2.getCameraCharacteristic(CameraCharacteristics.LENS_FACING)
            val facing = if (chars == CameraCharacteristics.LENS_FACING_FRONT) "front" else "back"
            val focal = c2.getCameraCharacteristic(CameraCharacteristics.LENS_INFO_AVAILABLE_FOCAL_LENGTHS)?.firstOrNull()
            val size = c2.getCameraCharacteristic(CameraCharacteristics.SENSOR_INFO_PHYSICAL_SIZE)
            val pixel = c2.getCameraCharacteristic(CameraCharacteristics.SENSOR_INFO_PIXEL_ARRAY_SIZE)
            val equiv = if (focal != null && size != null && size.width > 0) {
                focal.toDouble() * 36.0 / size.width
            } else 0.0
            LensInfo(c2.cameraId, facing, equiv, pixel?.width ?: 0, pixel?.height ?: 0)
        }

    private fun describeLenses(p: ProcessCameraProvider): List<Map<String, Any?>> {
        val all = rawLenses(p)
        val backs = all.filter { it.facing == "back" }
        // Main lens: logical camera "0" when present, else lowest id.
        val main = backs.firstOrNull { it.id == "0" } ?: backs.minByOrNull { it.id }
        return all.map { l ->
            val ratio = if (main != null && main.equivFocal > 0 && l.equivFocal > 0) {
                l.equivFocal / main.equivFocal
            } else 1.0
            val kind = when {
                l.facing == "front" -> "front"
                l === main -> "main"
                ratio < 0.75 -> "ultraWide"
                ratio > 1.6 -> "tele"
                else -> "main"
            }
            mapOf(
                "id" to l.id,
                "kind" to kind,
                "facing" to l.facing,
                "maxWidth" to l.width,
                "maxHeight" to l.height,
                "zoomRatio" to (if (kind == "front") 1.0 else ratio),
            )
        }
    }

    // -------------------------------------------------------------- lifecycle

    fun createPreview(args: Map<*, *>, onDone: (Result<Int>) -> Unit) {
        config = Config(
            lensId = args["lensId"] as String?,
            facing = (args["facing"] as String?) ?: "back",
            quality = (args["quality"] as String?) ?: "max",
            extensions = (args["enableExtensions"] as Boolean?) ?: false,
        )
        if (producer == null) producer = textures.createSurfaceProducer()
        val id = producer!!.id().toInt()
        withProvider<Int>(onDone) { p ->
            bind(p)
            orientationListener.enable()
            id
        }
    }

    fun setLens(lensId: String, onDone: (Result<Unit>) -> Unit) {
        config = config.copy(lensId = lensId)
        withProvider(onDone) { p -> bind(p) }
    }

    private fun <T> withProvider(onDone: (Result<T>) -> Unit, block: (ProcessCameraProvider) -> T) {
        val existing = provider
        if (existing != null) {
            onDone(runCatching { block(existing) })
            return
        }
        val future = ProcessCameraProvider.getInstance(context)
        future.addListener({
            val result = runCatching {
                val p = future.get()
                provider = p
                block(p)
            }
            onDone(result)
        }, main)
    }

    private fun selectorFor(p: ProcessCameraProvider): CameraSelector {
        val wanted = config.lensId
        val builder = CameraSelector.Builder()
        if (wanted != null) {
            builder.addCameraFilter { infos ->
                val match = infos.filter { Camera2CameraInfo.from(it).cameraId == wanted }
                if (match.isNotEmpty()) match else infos
            }
            val front = rawLenses(p).firstOrNull { it.id == wanted }?.facing == "front"
            builder.requireLensFacing(if (front) CameraSelector.LENS_FACING_FRONT else CameraSelector.LENS_FACING_BACK)
        } else {
            builder.requireLensFacing(
                if (config.facing == "front") CameraSelector.LENS_FACING_FRONT else CameraSelector.LENS_FACING_BACK
            )
        }
        return builder.build()
    }

    @SuppressLint("RestrictedApi")
    private fun bind(p: ProcessCameraProvider) {
        val owner = lifecycleOwner ?: throw IllegalStateException("No activity attached")
        p.unbindAll()
        // The new camera has its own size/rotation/mirroring. Forget the old
        // preview size so Dart hides the texture until the new surface request
        // arrives, instead of showing the old frame with the new rotation.
        previewW = 0
        previewH = 0

        // Highest resolution the device exposes for stills. 4:3 is where the
        // full-sensor size lives on practically every device.
        val stillSelector = ResolutionSelector.Builder()
            .setAspectRatioStrategy(AspectRatioStrategy(AspectRatio.RATIO_4_3, AspectRatioStrategy.FALLBACK_RULE_AUTO))
            .setResolutionStrategy(ResolutionStrategy.HIGHEST_AVAILABLE_STRATEGY)
            .setAllowedResolutionMode(ResolutionSelector.PREFER_HIGHER_RESOLUTION_OVER_CAPTURE_RATE)
            .build()
        val maxQuality = config.quality == "max"
        val capture = ImageCapture.Builder()
            .setCaptureMode(
                if (maxQuality) ImageCapture.CAPTURE_MODE_MAXIMIZE_QUALITY
                else ImageCapture.CAPTURE_MODE_MINIMIZE_LATENCY
            )
            .setResolutionSelector(if (maxQuality) stillSelector else ResolutionSelector.Builder()
                .setAspectRatioStrategy(AspectRatioStrategy.RATIO_4_3_FALLBACK_AUTO_STRATEGY).build())
            .setJpegQuality(if (maxQuality) 97 else 90)
            .setTargetRotation(Surface.ROTATION_0)
            .build()

        val videoMode = config.mode == "video"
        // Video is recorded 4:3 too, so preview framing is identical in both modes.
        val previewRatio = AspectRatioStrategy.RATIO_4_3_FALLBACK_AUTO_STRATEGY
        val previewUse = Preview.Builder()
            .setResolutionSelector(
                ResolutionSelector.Builder()
                    .setAspectRatioStrategy(previewRatio)
                    .build()
            )
            .setTargetRotation(Surface.ROTATION_0)
            .build()
        previewUse.setSurfaceProvider(main) { request ->
            val prod = producer
            if (prod == null) {
                request.willNotProvideSurface()
            } else {
                previewW = request.resolution.width
                previewH = request.resolution.height
                prod.setSize(previewW, previewH)
                request.provideSurface(prod.surface, main) { }
                handler.post { publishState() }
            }
        }

        var selector = selectorFor(p)
        extensionActive = false
        if (config.extensions && !videoMode) {
            val ext = extensions
            if (ext != null) {
                for (mode in intArrayOf(ExtensionMode.HDR, ExtensionMode.AUTO)) {
                    if (ext.isExtensionAvailable(selector, mode)) {
                        selector = ext.getExtensionEnabledCameraSelector(selector, mode)
                        extensionActive = true
                        break
                    }
                }
            } else {
                val f = ExtensionsManager.getInstanceAsync(context, p)
                f.addListener({
                    runCatching { extensions = f.get() }
                    if (extensions != null) runCatching { bind(p) }
                }, main)
            }
        }

        // Photo mode never binds VideoCapture, so still-capture resolution is not
        // limited by the camera's recording stream combinations.
        val video = if (videoMode) buildVideoCapture() else null
        // One ViewPort shared by Preview and the capture use case, so the saved
        // photo/video has exactly the framing the user picked (center crop).
        // ROTATION_0 is portrait on phones, so the ratio is width:height.
        // 3:4 photos keep the plain binding (full sensor frame, no crop).
        val (fw, fh) = wantedFrame()
        frameW = fw
        frameH = fh
        val cropped = fw * 4 != fh * 3
        fun group(vararg useCases: androidx.camera.core.UseCase) = androidx.camera.core.UseCaseGroup.Builder()
            .setViewPort(
                androidx.camera.core.ViewPort.Builder(
                    android.util.Rational(fw, fh), Surface.ROTATION_0
                ).setScaleType(androidx.camera.core.ViewPort.FILL_CENTER).build()
            )
            .apply { useCases.forEach { addUseCase(it) } }
            .build()
        fun bindNow(sel: CameraSelector) = when {
            video != null -> p.bindToLifecycle(owner, sel, group(previewUse, video))
            cropped -> p.bindToLifecycle(owner, sel, group(previewUse, capture))
            else -> p.bindToLifecycle(owner, sel, previewUse, capture)
        }
        val cam = try {
            bindNow(selector)
        } catch (e: Exception) {
            // Extension/resolution combination rejected: retry plain.
            extensionActive = false
            p.unbindAll()
            bindNow(selectorFor(p))
        }
        camera = cam
        preview = previewUse
        imageCapture = if (video == null) capture else null
        videoCapture = video
        currentLensId = Camera2CameraInfo.from(cam.cameraInfo).cameraId
        applyFlash(flashMode)
        orientationListener.reapply()
        cam.cameraInfo.zoomState.observe(owner) { publishState() }
        publishState()
    }

    /** 1080p preferred, falling back to the nearest lower quality (then higher). */
    private fun buildVideoCapture(): VideoCapture<Recorder> {
        val selector = QualitySelector.fromOrderedList(
            listOf(Quality.FHD, Quality.HD, Quality.SD),
            FallbackStrategy.lowerQualityOrHigherThan(Quality.SD),
        )
        // 4:3 like photo mode, so the video screen frames exactly the same.
        val recorder = Recorder.Builder()
            .setQualitySelector(selector)
            .setAspectRatio(AspectRatio.RATIO_4_3)
            .build()
        return VideoCapture.Builder(recorder)
            // Front camera video matches the mirrored preview.
            .setMirrorMode(androidx.camera.core.MirrorMode.MIRROR_MODE_ON_FRONT_ONLY)
            .setTargetRotation(Surface.ROTATION_0)
            .build()
    }

    /** Changes the output frame ratio (width:height) and rebinds. */
    fun setAspect(w: Int, h: Int, onDone: (Result<Unit>) -> Unit) {
        if (activeRecording != null) {
            onDone(Result.failure(IllegalStateException("recording_in_progress")))
            return
        }
        if (w <= 0 || h <= 0 || (config.aspectW == w && config.aspectH == h)) {
            onDone(Result.success(Unit))
            return
        }
        config = config.copy(aspectW = w, aspectH = h)
        withProvider(onDone) { p -> bind(p) }
    }

    /** Switches between "photo" and "video" use-case sets. */
    fun setMode(mode: String, onDone: (Result<Unit>) -> Unit) {
        if (activeRecording != null) {
            onDone(Result.failure(IllegalStateException("recording_in_progress")))
            return
        }
        if (config.mode == mode) {
            onDone(Result.success(Unit))
            return
        }
        config = config.copy(mode = mode)
        withProvider(onDone) { p -> bind(p) }
    }

    fun startRecording(args: Map<*, *>, onDone: (Result<Unit>) -> Unit) {
        val vc = videoCapture
        if (vc == null) {
            onDone(Result.failure(IllegalStateException("not_in_video_mode")))
            return
        }
        if (activeRecording != null) {
            onDone(Result.failure(IllegalStateException("already_recording")))
            return
        }
        val dir = (args["outputDir"] as String?)?.let { File(it) } ?: File(context.cacheDir, "captures")
        dir.mkdirs()
        val file = File(dir, "VID_${System.currentTimeMillis()}.mp4")
        val wantAudio = (args["audio"] as Boolean?) ?: true
        val hasAudio = wantAudio &&
            ContextCompat.checkSelfPermission(context, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
        try {
            var pending = vc.output.prepareRecording(context, FileOutputOptions.Builder(file).build())
            if (hasAudio) pending = pending.withAudioEnabled()
            recordingFile = file
            activeRecording = pending.start(main) { event ->
                if (event is VideoRecordEvent.Finalize) {
                    val cb = onRecordingFinished
                    onRecordingFinished = null
                    activeRecording = null
                    recordingFile = null
                    if (event.hasError() && event.error != VideoRecordEvent.Finalize.ERROR_NO_VALID_DATA && !file.exists()) {
                        cb?.invoke(Result.failure(IllegalStateException("record_failed_${event.error}")))
                    } else if (event.error == VideoRecordEvent.Finalize.ERROR_NO_VALID_DATA) {
                        file.delete()
                        cb?.invoke(Result.failure(IllegalStateException("record_too_short")))
                    } else {
                        cb?.invoke(runCatching { describeVideo(file) })
                    }
                }
            }
            onDone(Result.success(Unit))
        } catch (e: Exception) {
            activeRecording = null
            recordingFile = null
            onDone(Result.failure(e))
        }
    }

    fun stopRecording(onDone: (Result<Map<String, Any?>>) -> Unit) {
        val rec = activeRecording
        if (rec == null) {
            onDone(Result.failure(IllegalStateException("not_recording")))
            return
        }
        onRecordingFinished = onDone
        rec.stop()
    }

    private fun publishState() {
        val cam = camera ?: return
        val zoom = cam.cameraInfo.zoomState.value
        val ev = cam.cameraInfo.exposureState
        val step = ev.exposureCompensationStep.toDouble()
        val front = cam.cameraInfo.lensFacing == CameraSelector.LENS_FACING_FRONT
        emitState(
            mapOf(
                "isReady" to true,
                "zoom" to (zoom?.zoomRatio ?: 1f).toDouble(),
                "minZoom" to (zoom?.minZoomRatio ?: 1f).toDouble(),
                "maxZoom" to (zoom?.maxZoomRatio ?: 1f).toDouble(),
                "flash" to flashMode,
                "activeLensId" to currentLensId,
                "textureId" to producer?.id(),
                "previewWidth" to previewW,
                "previewHeight" to previewH,
                "rotationDegrees" to sensorRotation(),
                "frameAspect" to frameW.toDouble() / frameH.toDouble(),
                "mirrored" to front,
                "minEv" to ev.exposureCompensationRange.lower * step,
                "maxEv" to ev.exposureCompensationRange.upper * step,
                "extensionActive" to extensionActive,
            )
        )
    }

    private fun sensorRotation(): Int = camera?.cameraInfo?.sensorRotationDegrees ?: 90

    // --------------------------------------------------------------- controls

    fun setFlash(mode: String) {
        flashMode = mode
        applyFlash(mode)
        publishState()
    }

    private fun applyFlash(mode: String) {
        val cam = camera ?: return
        cam.cameraControl.enableTorch(mode == "torch")
        imageCapture?.flashMode = when (mode) {
            "auto" -> ImageCapture.FLASH_MODE_AUTO
            "on" -> ImageCapture.FLASH_MODE_ON
            else -> ImageCapture.FLASH_MODE_OFF
        }
    }

    fun setZoom(zoom: Double) {
        val cam = camera ?: return
        val state = cam.cameraInfo.zoomState.value
        val clamped = if (state != null) {
            zoom.toFloat().coerceIn(state.minZoomRatio, state.maxZoomRatio)
        } else zoom.toFloat()
        cam.cameraControl.setZoomRatio(clamped)
    }

    fun focusAt(x: Double, y: Double) {
        val cam = camera ?: return
        var u = x
        val v = y
        if (cam.cameraInfo.lensFacing == CameraSelector.LENS_FACING_FRONT) u = 1.0 - u
        // Map upright display coordinates back into sensor-buffer space.
        val (a, b) = when (sensorRotation()) {
            90 -> v to 1.0 - u
            180 -> 1.0 - u to 1.0 - v
            270 -> 1.0 - v to u
            else -> u to v
        }
        lastFocusPoint = a.toFloat() to b.toFloat()
        // A tap releases any earlier lock; the new point is only held on request.
        startFocus(cam, a.toFloat(), b.toFloat(), hold = false)
    }

    /** Last tap-to-focus point in sensor space (centre until the user taps). */
    private var lastFocusPoint: Pair<Float, Float> = 0.5f to 0.5f

    private fun startFocus(cam: Camera, a: Float, b: Float, hold: Boolean) {
        val point = SurfaceOrientedMeteringPointFactory(1f, 1f).createPoint(a, b)
        val builder = FocusMeteringAction.Builder(point)
        // CameraX forgets the focus region after the auto-cancel time. While the
        // user holds the lock that must not happen.
        if (hold) builder.disableAutoCancel() else builder.setAutoCancelDuration(5, TimeUnit.SECONDS)
        cam.cameraControl.startFocusAndMetering(builder.build())
    }

    fun lockFocusExposure(locked: Boolean) {
        val cam = camera ?: return
        // Lock exposure (AE) and keep the metering/focus region on the last tapped point.
        if (locked) startFocus(cam, lastFocusPoint.first, lastFocusPoint.second, hold = true)
        val c2 = Camera2CameraControl.from(cam.cameraControl)
        c2.setCaptureRequestOptions(
            CaptureRequestOptions.Builder()
                .setCaptureRequestOption(CaptureRequest.CONTROL_AE_LOCK, locked)
                .build()
        )
        if (!locked) cam.cameraControl.cancelFocusAndMetering()
    }

    fun setExposure(ev: Double) {
        val cam = camera ?: return
        val state = cam.cameraInfo.exposureState
        if (!state.isExposureCompensationSupported) return
        val step = state.exposureCompensationStep.toDouble()
        if (step <= 0) return
        val index = (ev / step).roundToInt().coerceIn(
            state.exposureCompensationRange.lower,
            state.exposureCompensationRange.upper,
        )
        cam.cameraControl.setExposureCompensationIndex(index)
    }

    // ---------------------------------------------------------------- capture

    fun capture(args: Map<*, *>, onDone: (Result<Map<String, Any?>>) -> Unit) {
        val ic = imageCapture
        if (ic == null) {
            onDone(Result.failure(IllegalStateException("not_ready")))
            return
        }
        val dir = (args["outputDir"] as String?)?.let { File(it) } ?: File(context.cacheDir, "captures")
        dir.mkdirs()
        val file = File(dir, "IMG_${System.currentTimeMillis()}.jpg")
        // Front camera: the preview is mirrored, so save the photo mirrored too
        // (what you see is what you get).
        val front = camera?.cameraInfo?.lensFacing == CameraSelector.LENS_FACING_FRONT
        val metadata = ImageCapture.Metadata().apply { isReversedHorizontal = front }
        val options = ImageCapture.OutputFileOptions.Builder(file).setMetadata(metadata).build()
        ic.takePicture(options, main, object : ImageCapture.OnImageSavedCallback {
            override fun onImageSaved(output: ImageCapture.OutputFileResults) {
                onDone(runCatching { describeFile(file) })
            }

            override fun onError(exception: ImageCaptureException) {
                onDone(Result.failure(exception))
            }
        })
    }

    fun release() {
        orientationListener.disable()
        // Finalise any running recording so the file stays playable.
        activeRecording?.stop()
        activeRecording = null
        videoCapture = null
        provider?.unbindAll()
        camera = null
        imageCapture = null
        preview = null
        producer?.release()
        producer = null
    }

    companion object {
        /** Upright size, duration and byte size of a video on disk. */
        fun describeVideo(file: File): Map<String, Any?> {
            val r = MediaMetadataRetriever()
            try {
                r.setDataSource(file.absolutePath)
                fun meta(key: Int) = r.extractMetadata(key)?.toIntOrNull() ?: 0
                var w = meta(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)
                var h = meta(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)
                val rotation = meta(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION)
                if (rotation == 90 || rotation == 270) { val t = w; w = h; h = t }
                return mapOf(
                    "path" to file.absolutePath,
                    "width" to w,
                    "height" to h,
                    "format" to "mp4",
                    "size" to file.length(),
                    "durationMs" to meta(MediaMetadataRetriever.METADATA_KEY_DURATION),
                    "bitrate" to meta(MediaMetadataRetriever.METADATA_KEY_BITRATE),
                )
            } finally {
                r.release()
            }
        }

        /** Returns upright width/height and size for a JPEG on disk. */
        fun describeFile(file: File): Map<String, Any?> {
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(file.absolutePath, bounds)
            var w = bounds.outWidth
            var h = bounds.outHeight
            val orientation = ExifInterface(file.absolutePath)
                .getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL)
            if (orientation == ExifInterface.ORIENTATION_ROTATE_90 ||
                orientation == ExifInterface.ORIENTATION_ROTATE_270 ||
                orientation == ExifInterface.ORIENTATION_TRANSPOSE ||
                orientation == ExifInterface.ORIENTATION_TRANSVERSE
            ) {
                val t = w; w = h; h = t
            }
            return mapOf(
                "path" to file.absolutePath,
                "width" to w,
                "height" to h,
                "format" to "jpeg",
                "size" to file.length(),
            )
        }
    }
}
