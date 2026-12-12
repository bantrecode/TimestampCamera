package com.timestampcamera.native_camera

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.media.MediaMetadataRetriever
import android.net.Uri
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.BitmapOverlay
import androidx.media3.effect.OverlayEffect
import androidx.media3.transformer.DefaultEncoderFactory
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.Effects
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.Composition
import androidx.media3.transformer.Transformer
import androidx.media3.transformer.VideoEncoderSettings
import androidx.media3.effect.TextureOverlay
import java.io.File
import java.io.FileOutputStream

/**
 * Burns the watermark into a recorded video with Media3 Transformer.
 *
 * The overlay is a full-frame transparent bitmap drawn with the same routine as
 * photos ([WatermarkRenderer.drawBlock]), so text size is proportional to the
 * frame width exactly like a still. The text is swapped once per second so the
 * clock in the video keeps running.
 *
 * Must be started from a thread with a Looper (the main thread).
 */
@UnstableApi
object VideoWatermarker {

    fun render(context: Context, args: Map<*, *>, onDone: (Result<Map<String, Any?>>) -> Unit) {
        val input = File(args["inputPath"] as String)
        val output = File(args["outputPath"] as String)
        output.parentFile?.mkdirs()
        if (output.exists()) output.delete()

        val info = try {
            CameraController.describeVideo(input)
        } catch (e: Exception) {
            onDone(Result.failure(e))
            return
        }
        val frameW = info["width"] as Int
        val frameH = info["height"] as Int
        val sourceBitrate = (info["bitrate"] as Int)

        @Suppress("UNCHECKED_CAST")
        val perSecond = (args["frames"] as List<List<String>>).map { sec -> sec.filter { it.isNotBlank() } }
        if (perSecond.isEmpty() || frameW <= 0 || frameH <= 0) {
            onDone(Result.failure(IllegalArgumentException("bad_video_or_frames")))
            return
        }
        val fontScale = (args["fontScale"] as Number).toFloat()
        val textColor = (args["textColor"] as Number).toInt()
        val bgColor = (args["backgroundColor"] as Number).toInt()
        val opacity = (args["opacity"] as Number).toFloat().coerceIn(0f, 1f)
        val position = args["position"] as String
        val align = args["align"] as String
        val bold = args["bold"] as Boolean
        val font = (args["font"] as String?) ?: "sans"
        val marginScale = ((args["marginScale"] as Number?)?.toFloat() ?: 1f).coerceIn(0f, 4f)
        val style = LogoStyle.from(args)
        val logo = (args["logoPath"] as String?)?.let { WatermarkRenderer.loadLogo(it, style.targetHeight(frameW.toFloat(), fontScale)) }

        val overlay = object : BitmapOverlay() {
            private var index = -1
            private var bitmap: Bitmap? = null

            override fun getBitmap(presentationTimeUs: Long): Bitmap {
                val i = (presentationTimeUs / 1_000_000L).toInt().coerceIn(0, perSecond.size - 1)
                val current = bitmap
                if (current != null && i == index) return current
                val bmp = Bitmap.createBitmap(frameW, frameH, Bitmap.Config.ARGB_8888)
                WatermarkRenderer.drawBlock(
                    Canvas(bmp), frameW.toFloat(), frameH.toFloat(), perSecond[i],
                    fontScale, textColor, bgColor, opacity, position, align, bold, logo, font, marginScale, style,
                )
                index = i
                bitmap = bmp
                return bmp
            }
        }

        // Keep roughly the source bitrate so burning in does not visibly soften the video.
        val bitrate = if (sourceBitrate > 0) sourceBitrate.coerceIn(4_000_000, 40_000_000) else 12_000_000
        val encoder = DefaultEncoderFactory.Builder(context)
            .setRequestedVideoEncoderSettings(VideoEncoderSettings.Builder().setBitrate(bitrate).build())
            .build()
        val effects = Effects(emptyList(), listOf(OverlayEffect(listOf<TextureOverlay>(overlay))))
        val item = EditedMediaItem.Builder(MediaItem.fromUri(Uri.fromFile(input)))
            .setEffects(effects)
            .build()

        fun finish(result: Result<Map<String, Any?>>) {
            logo?.recycle()
            onDone(result)
        }

        val transformer = Transformer.Builder(context)
            .setVideoMimeType(MimeTypes.VIDEO_H264)
            .setEncoderFactory(encoder)
            .addListener(object : Transformer.Listener {
                override fun onCompleted(composition: Composition, exportResult: ExportResult) {
                    finish(runCatching { CameraController.describeVideo(output) })
                }

                override fun onError(composition: Composition, exportResult: ExportResult, exportException: ExportException) {
                    output.delete()
                    finish(Result.failure(exportException))
                }
            })
            .build()
        transformer.start(item, output.absolutePath)
    }

    /** Saves a JPEG still of the video (about 0.3 s in) no wider than [maxSide]. */
    fun thumbnail(args: Map<*, *>): Map<String, Any?> {
        val input = args["inputPath"] as String
        val output = File(args["outputPath"] as String)
        val maxSide = ((args["maxSide"] as Number?)?.toInt() ?: 640).coerceAtLeast(64)
        output.parentFile?.mkdirs()
        val r = MediaMetadataRetriever()
        try {
            r.setDataSource(input)
            val frame = r.getFrameAtTime(300_000, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)
                ?: r.getFrameAtTime(0) ?: throw IllegalStateException("no_frame")
            val scale = maxSide.toFloat() / maxOf(frame.width, frame.height)
            val out = if (scale < 1f) {
                Bitmap.createScaledBitmap(frame, (frame.width * scale).toInt(), (frame.height * scale).toInt(), true)
                    .also { if (it !== frame) frame.recycle() }
            } else frame
            FileOutputStream(output).use { out.compress(Bitmap.CompressFormat.JPEG, 85, it) }
            val result = mapOf("path" to output.absolutePath, "width" to out.width, "height" to out.height, "format" to "jpeg", "size" to output.length())
            out.recycle()
            return result
        } finally {
            r.release()
        }
    }
}
