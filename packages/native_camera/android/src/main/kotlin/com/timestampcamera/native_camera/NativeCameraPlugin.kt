package com.timestampcamera.native_camera

import android.os.Handler
import android.os.Looper
import androidx.lifecycle.LifecycleOwner
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/** Flutter entry point: maps MethodChannel calls to [CameraController]. */
class NativeCameraPlugin : FlutterPlugin, ActivityAware, MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private lateinit var methods: MethodChannel
    private lateinit var events: EventChannel
    private var sink: EventChannel.EventSink? = null
    private var controller: CameraController? = null
    private var binding: FlutterPlugin.FlutterPluginBinding? = null
    private var owner: LifecycleOwner? = null
    private val worker = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onAttachedToEngine(b: FlutterPlugin.FlutterPluginBinding) {
        binding = b
        methods = MethodChannel(b.binaryMessenger, "native_camera").also { it.setMethodCallHandler(this) }
        events = EventChannel(b.binaryMessenger, "native_camera/state").also { it.setStreamHandler(this) }
    }

    override fun onDetachedFromEngine(b: FlutterPlugin.FlutterPluginBinding) {
        methods.setMethodCallHandler(null)
        events.setStreamHandler(null)
        controller?.release()
        controller = null
        worker.shutdown()
    }

    override fun onAttachedToActivity(b: ActivityPluginBinding) { owner = b.activity as? LifecycleOwner; controller?.lifecycleOwner = owner }
    override fun onDetachedFromActivityForConfigChanges() { onDetachedFromActivity() }
    override fun onReattachedToActivityForConfigChanges(b: ActivityPluginBinding) { onAttachedToActivity(b) }
    override fun onDetachedFromActivity() { owner = null; controller?.lifecycleOwner = null }

    override fun onListen(arguments: Any?, s: EventChannel.EventSink?) { sink = s }
    override fun onCancel(arguments: Any?) { sink = null }

    private fun ctrl(): CameraController {
        controller?.let { return it }
        val b = binding ?: throw IllegalStateException("not attached")
        return CameraController(b.applicationContext, b.textureRegistry) { state ->
            mainHandler.post { sink?.success(state) }
        }.also { it.lifecycleOwner = owner; controller = it }
    }

    private fun <T> reply(result: MethodChannel.Result, r: Result<T>) {
        r.fold(
            onSuccess = { result.success(it) },
            onFailure = { result.error(it.message ?: "error", it.toString(), null) },
        )
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "getAvailableLenses" -> ctrl().getLenses { reply(result, it) }
                "createPreview" -> ctrl().createPreview(call.arguments as Map<*, *>) { reply(result, it) }
                "setLens" -> ctrl().setLens(call.argument<String>("lensId")!!) { r -> reply(result, r.map { null }) }
                "setFlashMode" -> { ctrl().setFlash(call.argument<String>("mode")!!); result.success(null) }
                "setZoom" -> { ctrl().setZoom(call.argument<Double>("zoom")!!); result.success(null) }
                "focusAt" -> { ctrl().focusAt(call.argument<Double>("x")!!, call.argument<Double>("y")!!); result.success(null) }
                "lockFocusExposure" -> { ctrl().lockFocusExposure(call.argument<Boolean>("locked")!!); result.success(null) }
                "setExposure" -> { ctrl().setExposure(call.argument<Double>("ev")!!); result.success(null) }
                "capture" -> ctrl().capture(call.arguments as Map<*, *>) { reply(result, it) }
                "applyWatermark" -> {
                    val args = call.arguments as Map<*, *>
                    worker.execute {
                        val r = runCatching { WatermarkRenderer.render(args) }
                        mainHandler.post { reply(result, r) }
                    }
                }
                "setMode" -> ctrl().setMode(call.argument<String>("mode")!!) { r -> reply(result, r.map { null }) }
                "setAspect" -> ctrl().setAspect(call.argument<Int>("w")!!, call.argument<Int>("h")!!) { r -> reply(result, r.map { null }) }
                "startRecording" -> ctrl().startRecording(call.arguments as Map<*, *>) { r -> reply(result, r.map { null }) }
                "stopRecording" -> ctrl().stopRecording { reply(result, it) }
                "applyVideoWatermark" -> {
                    val b = binding ?: throw IllegalStateException("not attached")
                    // Transformer needs a Looper thread; it does its own work off the main thread.
                    VideoWatermarker.render(b.applicationContext, call.arguments as Map<*, *>) { reply(result, it) }
                }
                "videoThumbnail" -> {
                    val args = call.arguments as Map<*, *>
                    worker.execute {
                        val r = runCatching { VideoWatermarker.thumbnail(args) }
                        mainHandler.post { reply(result, r) }
                    }
                }
                "dispose" -> { controller?.release(); controller = null; result.success(null) }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error(e.message ?: "error", e.toString(), null)
        }
    }
}
