package com.timestampcamera.native_camera

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import androidx.exifinterface.media.ExifInterface
import java.io.File
import java.io.FileOutputStream
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Draws watermark text on the full-resolution photo.
 *
 * Memory: exactly one mutable full-size bitmap is alive at a time, and it is
 * recycled right after the JPEG is written. The EXIF orientation is honoured
 * by transforming the canvas rather than rotating the pixels, so no second
 * full-size bitmap is ever allocated.
 */
/** How the logo is placed: withText, topLeft, topRight, bottomLeft, bottomRight, center or tiled. */
data class LogoStyle(val placement: String = "withText", val size: Float = 0.12f, val opacity: Float = 1f) {
    /** Pixel height to decode the logo at (a little above what is drawn). */
    fun targetHeight(w: Float, fontScale: Float): Float =
        if (placement == "withText") w * fontScale * 4 else w * size * 1.5f

    companion object {
        fun from(args: Map<*, *>) = LogoStyle(
            placement = (args["logoPlacement"] as String?) ?: "withText",
            size = ((args["logoSize"] as Number?)?.toFloat() ?: 0.12f).coerceIn(0.03f, 0.8f),
            opacity = ((args["logoOpacity"] as Number?)?.toFloat() ?: 1f).coerceIn(0.02f, 1f),
        )
    }
}

object WatermarkRenderer {

    fun render(args: Map<*, *>): Map<String, Any?> {
        val input = File(args["inputPath"] as String)
        val output = File(args["outputPath"] as String)
        output.parentFile?.mkdirs()

        @Suppress("UNCHECKED_CAST")
        val lines = (args["lines"] as List<String>).filter { it.isNotBlank() }
        val fontScale = (args["fontScale"] as Number).toFloat()
        val textColor = (args["textColor"] as Number).toInt()
        val bgColor = (args["backgroundColor"] as Number).toInt()
        val opacity = (args["opacity"] as Number).toFloat().coerceIn(0f, 1f)
        val position = args["position"] as String
        val align = args["align"] as String
        val bold = args["bold"] as Boolean
        val font = (args["font"] as String?) ?: "sans"
        val marginScale = ((args["marginScale"] as Number?)?.toFloat() ?: 1f).coerceIn(0f, 4f)
        val quality = (args["jpegQuality"] as Number).toInt().coerceIn(1, 100)
        val style = LogoStyle.from(args)

        val srcExif = ExifInterface(input.absolutePath)
        val orientation = srcExif.getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL)

        val opts = BitmapFactory.Options().apply {
            inMutable = true
            inPreferredConfig = Bitmap.Config.ARGB_8888
        }
        val bitmap = BitmapFactory.decodeFile(input.absolutePath, opts)
            ?: throw IllegalStateException("decode_failed")
        try {
            val rawW = bitmap.width.toFloat()
            val rawH = bitmap.height.toFloat()
            val toDisplay = Matrix()
            when (orientation) {
                ExifInterface.ORIENTATION_ROTATE_90 -> toDisplay.postRotate(90f)
                ExifInterface.ORIENTATION_ROTATE_180 -> toDisplay.postRotate(180f)
                ExifInterface.ORIENTATION_ROTATE_270 -> toDisplay.postRotate(270f)
                // Mirrored variants (front camera saved mirrored by CameraX).
                ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> toDisplay.postScale(-1f, 1f)
                ExifInterface.ORIENTATION_FLIP_VERTICAL -> toDisplay.postScale(1f, -1f)
                ExifInterface.ORIENTATION_TRANSPOSE -> { toDisplay.postRotate(90f); toDisplay.postScale(-1f, 1f) }
                ExifInterface.ORIENTATION_TRANSVERSE -> { toDisplay.postRotate(-90f); toDisplay.postScale(-1f, 1f) }
                else -> Unit
            }
            val bounds = RectF(0f, 0f, rawW, rawH)
            toDisplay.mapRect(bounds)
            toDisplay.postTranslate(-bounds.left, -bounds.top)
            val dispW = bounds.width()
            val dispH = bounds.height()
            val toRaw = Matrix()
            toDisplay.invert(toRaw)

            val canvas = Canvas(bitmap)
            canvas.save()
            canvas.concat(toRaw)
            val logo = (args["logoPath"] as String?)?.let { loadLogo(it, style.targetHeight(dispW, fontScale)) }
            val mapStyle = LogoStyle(
                placement = (args["minimapPlacement"] as String?) ?: "topRight",
                size = ((args["minimapSize"] as Number?)?.toFloat() ?: 0.22f).coerceIn(0.05f, 0.6f),
            )
            val minimap = (args["minimapPath"] as String?)?.let { loadLogo(it, dispW * mapStyle.size * 1.5f) }
            try {
                if (lines.isNotEmpty() || logo != null) drawBlock(canvas, dispW, dispH, lines, fontScale, textColor, bgColor, opacity, position, align, bold, logo, font, marginScale, style)
                if (minimap != null) drawStandaloneLogo(canvas, dispW, dispH, minimap, mapStyle, dispW * 0.025f * marginScale)
            } finally {
                logo?.recycle()
                minimap?.recycle()
            }
            canvas.restore()

            FileOutputStream(output).use { bitmap.compress(Bitmap.CompressFormat.JPEG, quality, it) }
        } finally {
            bitmap.recycle()
        }

        copyExif(input, output, args)
        return CameraController.describeFile(output)
    }

    private fun familyFor(font: String): String = when (font) {
        "serif" -> "serif"
        "mono" -> "monospace"
        "condensed" -> "sans-serif-condensed"
        "rounded" -> "sans-serif-medium"
        "handwriting" -> "cursive"
        else -> "sans-serif"
    }

    /** Decodes a logo downsampled to roughly [targetHeight] pixels tall. */
    internal fun loadLogo(path: String, targetHeight: Float): Bitmap? {
        if (!File(path).exists()) return null
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(path, bounds)
        if (bounds.outHeight <= 0) return null
        var sample = 1
        while (bounds.outHeight / (sample * 2) >= targetHeight) sample *= 2
        return BitmapFactory.decodeFile(path, BitmapFactory.Options().apply { inSampleSize = sample })
    }

    internal fun drawBlock(
        canvas: Canvas,
        w: Float,
        h: Float,
        lines: List<String>,
        fontScale: Float,
        textColor: Int,
        bgColor: Int,
        opacity: Float,
        position: String,
        align: String,
        bold: Boolean,
        logo: Bitmap?,
        font: String,
        marginScale: Float,
        style: LogoStyle = LogoStyle(),
    ) {
        // Logo drawn on its own (corner / centre / tiled) instead of inside the text block.
        val inline = style.placement == "withText"
        val blockLogo = if (inline) logo else null
        val textSize = w * fontScale
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            this.textSize = textSize
            color = textColor
            typeface = Typeface.create(familyFor(font), if (bold) Typeface.BOLD else Typeface.NORMAL)
            alpha = (255 * opacity).toInt()
            setShadowLayer(textSize * 0.15f, 0f, textSize * 0.05f, 0xE6000000.toInt())
        }
        val fm = paint.fontMetrics
        val glyphH = fm.descent - fm.ascent
        val lineH = glyphH * 1.15f
        val pad = textSize * 0.6f
        val margin = w * 0.025f * marginScale

        // Logo is two text lines tall, keeping its aspect ratio.
        val logoH = if (blockLogo != null) glyphH * 2.2f else 0f
        val logoW = if (blockLogo != null) logoH * blockLogo.width / blockLogo.height else 0f
        val gap = if (blockLogo != null && lines.isNotEmpty()) pad * 0.5f else 0f

        val maxLine = if (lines.isEmpty()) 0f else lines.maxOf { paint.measureText(it) }
        val blockW = maxOf(maxLine, logoW) + pad * 2
        val textH = if (lines.isEmpty()) 0f else lineH * lines.size - (lineH - glyphH)
        val blockH = logoH + gap + textH + pad * 2

        val left = when (position) {
            "topRight", "bottomRight" -> w - margin - blockW
            "bottomCenter" -> (w - blockW) / 2
            else -> margin
        }
        val top = when (position) {
            "topLeft", "topRight" -> margin
            else -> h - margin - blockH
        }

        // No background box: text is drawn directly on the photo with a shadow.

        var y = top + pad
        if (blockLogo != null) {
            val lx = when (align) {
                "center" -> left + (blockW - logoW) / 2
                "right" -> left + blockW - pad - logoW
                else -> left + pad
            }
            val logoPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply { alpha = (255 * opacity).toInt() }
            canvas.drawBitmap(blockLogo, null, RectF(lx, y, lx + logoW, y + logoH), logoPaint)
            y += logoH + gap
        }
        var baseline = y - fm.ascent
        for (line in lines) {
            val lw = paint.measureText(line)
            val x = when (align) {
                "center" -> left + (blockW - lw) / 2
                "right" -> left + blockW - pad - lw
                else -> left + pad
            }
            canvas.drawText(line, x, baseline, paint)
            baseline += lineH
        }
        if (logo != null && !inline) drawStandaloneLogo(canvas, w, h, logo, style, margin)
    }

    /** Corner / centre watermark logo, or a diagonal repeating pattern ("tiled"). */
    internal fun drawStandaloneLogo(canvas: Canvas, w: Float, h: Float, logo: Bitmap, style: LogoStyle, margin: Float) {
        val lw = w * style.size
        val lh = lw * logo.height / logo.width
        val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply { alpha = (255 * style.opacity).toInt() }
        if (style.placement == "tiled") {
            canvas.save()
            canvas.rotate(-30f, w / 2, h / 2)
            val stepX = lw * 2.4f
            val stepY = lh * 2.8f
            val reach = Math.hypot(w.toDouble(), h.toDouble()).toFloat()
            var row = 0
            var y = (h - reach) / 2
            while (y < (h + reach) / 2) {
                var x = (w - reach) / 2 + if (row % 2 == 0) 0f else stepX / 2
                while (x < (w + reach) / 2) {
                    canvas.drawBitmap(logo, null, RectF(x, y, x + lw, y + lh), paint)
                    x += stepX
                }
                y += stepY
                row++
            }
            canvas.restore()
            return
        }
        val x = when (style.placement) {
            "topRight", "bottomRight" -> w - margin - lw
            "center" -> (w - lw) / 2
            else -> margin
        }
        val y = when (style.placement) {
            "topLeft", "topRight" -> margin
            "center" -> (h - lh) / 2
            else -> h - margin - lh
        }
        canvas.drawBitmap(logo, null, RectF(x, y, x + lw, y + lh), paint)
    }


    private fun copyExif(src: File, dst: File, args: Map<*, *>) {
        val tags = arrayOf(
            ExifInterface.TAG_ORIENTATION, ExifInterface.TAG_MAKE, ExifInterface.TAG_MODEL,
            ExifInterface.TAG_F_NUMBER, ExifInterface.TAG_EXPOSURE_TIME,
            ExifInterface.TAG_PHOTOGRAPHIC_SENSITIVITY, ExifInterface.TAG_FOCAL_LENGTH,
            ExifInterface.TAG_FOCAL_LENGTH_IN_35MM_FILM, ExifInterface.TAG_WHITE_BALANCE,
            ExifInterface.TAG_FLASH, ExifInterface.TAG_LENS_MODEL, ExifInterface.TAG_SOFTWARE,
        )
        val a = ExifInterface(src.absolutePath)
        val b = ExifInterface(dst.absolutePath)
        for (t in tags) a.getAttribute(t)?.let { b.setAttribute(t, it) }
        // The pixels keep their raw layout, so the orientation tag must stay.
        if (a.getAttribute(ExifInterface.TAG_ORIENTATION) == null) {
            b.setAttribute(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL.toString())
        }
        val lat = (args["latitude"] as Number?)?.toDouble()
        val lon = (args["longitude"] as Number?)?.toDouble()
        if (lat != null && lon != null) b.setLatLong(lat, lon)
        (args["altitude"] as Number?)?.toDouble()?.let { b.setAltitude(it) }
        val ts = (args["timestampMillis"] as Number?)?.toLong() ?: System.currentTimeMillis()
        val fmt = SimpleDateFormat("yyyy:MM:dd HH:mm:ss", Locale.US)
        val stamp = fmt.format(Date(ts))
        b.setAttribute(ExifInterface.TAG_DATETIME, stamp)
        b.setAttribute(ExifInterface.TAG_DATETIME_ORIGINAL, stamp)
        b.setAttribute(ExifInterface.TAG_DATETIME_DIGITIZED, stamp)
        b.saveAttributes()
    }
}
