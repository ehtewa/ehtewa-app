package com.ehtewa.ehtewa

import android.content.Context
import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Handler
import android.os.Looper
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.effect.Presentation
import androidx.media3.transformer.Composition
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.Effects
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.Transformer
import androidx.media3.common.C
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

/**
 * ضغط الفيديو لـ720 (طولية) + استخراج صورة مصغرة، كله على الجهاز.
 * الضغط بيستخدم Media3 Transformer (فوق MediaCodec) — من غير ffmpeg.
 */
class MediaPlugin(private val context: Context) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL = "ehtewa/media"
    }

    private val main = Handler(Looper.getMainLooper())

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "compress720" -> {
                val input = call.argument<String>("path")
                if (input == null) {
                    result.error("bad_args", "path is required", null)
                    return
                }
                compress(input, result)
            }
            "thumbnail" -> {
                val input = call.argument<String>("path")
                val atMs = (call.argument<Number>("atMs") ?: 0).toLong()
                if (input == null) {
                    result.error("bad_args", "path is required", null)
                    return
                }
                Thread {
                    try {
                        val out = thumbnail(input, atMs)
                        main.post { result.success(out) }
                    } catch (e: Exception) {
                        main.post { result.error("thumb_failed", e.message, null) }
                    }
                }.start()
            }
            "clip5s" -> {
                val input = call.argument<String>("path")
                if (input == null) {
                    result.error("bad_args", "path is required", null)
                    return
                }
                clip5s(input, result)
            }
            "duration" -> {
                val input = call.argument<String>("path")
                if (input == null) {
                    result.error("bad_args", "path is required", null)
                    return
                }
                Thread {
                    var ms = 0L
                    val retriever = MediaMetadataRetriever()
                    try {
                        retriever.setDataSource(input)
                        ms = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
                            ?.toLongOrNull() ?: 0L
                    } catch (_: Exception) {
                    } finally {
                        try {
                            retriever.release()
                        } catch (_: Exception) {
                        }
                    }
                    val value = ms
                    main.post { result.success(value.toInt()) }
                }.start()
            }
            else -> result.notImplemented()
        }
    }

    private fun compress(inputPath: String, result: MethodChannel.Result) {
        val input = File(inputPath)
        if (!input.exists()) {
            result.error("missing_file", "input not found", null)
            return
        }
        val outFile = File(context.cacheDir, "compressed_${System.currentTimeMillis()}.mp4")
        val effects = Effects(emptyList(), listOf(Presentation.createForHeight(720)))
        val edited = EditedMediaItem.Builder(MediaItem.fromUri(Uri.fromFile(input)))
            .setEffects(effects)
            .build()
        var done = false
        val transformer = Transformer.Builder(context)
            .setVideoMimeType(MimeTypes.VIDEO_H264)
            .addListener(object : Transformer.Listener {
                override fun onCompleted(composition: Composition, exportResult: ExportResult) {
                    if (done) return
                    done = true
                    main.post {
                        if (outFile.exists() && outFile.length() > 0) {
                            result.success(outFile.absolutePath)
                        } else {
                            result.success(inputPath)
                        }
                    }
                }

                override fun onError(
                    composition: Composition,
                    exportResult: ExportResult,
                    exception: ExportException
                ) {
                    if (done) return
                    done = true
                    // لو الجهاز مش قادر يضغط الملف ده، بنرفع الأصل بدل ما نوقف المستخدم.
                    main.post { result.success(inputPath) }
                }
            })
            .build()
        try {
            transformer.start(edited, outFile.absolutePath)
        } catch (e: Exception) {
            if (!done) {
                done = true
                result.success(inputPath)
            }
        }
    }

    /**
     * مقطع ٥ ثواني (من غير صوت) بيتعرض لغير المشتركين كمعاينة قبل القفل.
     * بيرجع null لو الجهاز مش قادر — وساعتها الشاشة بتفضل على القفل القديم.
     */
    private fun clip5s(inputPath: String, result: MethodChannel.Result) {
        val input = File(inputPath)
        if (!input.exists()) {
            result.success(null)
            return
        }
        val outFile = File(context.cacheDir, "preview_${System.currentTimeMillis()}.mp4")
        val clipping = MediaItem.ClippingConfiguration.Builder()
            .setStartPositionMs(0)
            .setEndPositionMs(5000)
            .build()
        val mediaItem = MediaItem.Builder()
            .setUri(Uri.fromFile(input))
            .setClippingConfiguration(clipping)
            .build()
        val edited = EditedMediaItem.Builder(mediaItem)
            .setRemoveAudio(true)
            .setEffects(Effects(emptyList(), listOf(Presentation.createForHeight(480))))
            .build()
        var done = false
        val transformer = Transformer.Builder(context)
            .setVideoMimeType(MimeTypes.VIDEO_H264)
            .addListener(object : Transformer.Listener {
                override fun onCompleted(composition: Composition, exportResult: ExportResult) {
                    if (done) return
                    done = true
                    main.post {
                        result.success(if (outFile.exists() && outFile.length() > 0) outFile.absolutePath else null)
                    }
                }

                override fun onError(
                    composition: Composition,
                    exportResult: ExportResult,
                    exception: ExportException
                ) {
                    if (done) return
                    done = true
                    main.post { result.success(null) }
                }
            })
            .build()
        try {
            transformer.start(edited, outFile.absolutePath)
        } catch (e: Exception) {
            if (!done) {
                done = true
                result.success(null)
            }
        }
    }

    private fun thumbnail(inputPath: String, atMs: Long): String? {
        val retriever = MediaMetadataRetriever()
        try {
            retriever.setDataSource(inputPath)
            val frame: Bitmap? = try {
                retriever.getScaledFrameAtTime(atMs * 1000, MediaMetadataRetriever.OPTION_CLOSEST_SYNC, 540, 960)
            } catch (e: Exception) {
                retriever.getFrameAtTime(atMs * 1000, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)
            }
            val bitmap: Bitmap = frame ?: return null
            val out = File(context.cacheDir, "thumb_${System.currentTimeMillis()}.jpg")
            FileOutputStream(out).use { stream ->
                bitmap.compress(Bitmap.CompressFormat.JPEG, 80, stream)
            }
            bitmap.recycle()
            return out.absolutePath
        } finally {
            try {
                retriever.release()
            } catch (_: Exception) {
            }
        }
    }
}
