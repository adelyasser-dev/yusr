package com.khatma.pro

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.media.MediaRecorder
import android.os.Build
import android.os.SystemClock
import androidx.core.content.ContextCompat
import java.io.File

/**
 * تسجيل التلاوة بالميكروفون، محلي بالكامل.
 *
 * الملف بيتكتب في مساحة التطبيق الخاصة (`tasmee/<id>.m4a`) — مش في الذاكرة
 * المشتركة، ومش بيتراح لأي مكان. لو المستخدم مسح الملف من بره، التشغيل
 * بيرجّع خطأ والواجهة بتقول «التسجيل مش موجود».
 */
object TasmeeRecorder {
    private var recorder: MediaRecorder? = null
    private var current: File? = null
    private var startedAt = 0L

    fun hasPermission(context: Context): Boolean =
        ContextCompat.checkSelfPermission(context, Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED

    fun dir(context: Context): File {
        val base = context.getExternalFilesDir(null) ?: context.filesDir
        val d = File(base, "tasmee")
        if (!d.exists()) d.mkdirs()
        return d
    }

    @Synchronized
    fun start(context: Context, id: String): Boolean {
        if (!hasPermission(context)) return false
        stopInternal(discard = true)
        val out = File(dir(context), "$id.m4a")
        val r = if (Build.VERSION.SDK_INT >= 31) {
            MediaRecorder(context)
        } else {
            @Suppress("DEPRECATION")
            MediaRecorder()
        }
        return try {
            r.setAudioSource(MediaRecorder.AudioSource.MIC)
            r.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
            r.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
            r.setAudioEncodingBitRate(96000)
            r.setAudioSamplingRate(44100)
            r.setOutputFile(out.absolutePath)
            r.prepare()
            r.start()
            recorder = r
            current = out
            startedAt = SystemClock.elapsedRealtime()
            true
        } catch (e: Throwable) {
            try {
                r.release()
            } catch (_: Throwable) {}
            recorder = null
            current = null
            out.delete()
            false
        }
    }

    /** بيوقف ويرجّع (المسار، عدد الثواني) أو null لو مفيش تسجيل. */
    @Synchronized
    fun stop(): Map<String, Any>? {
        val r = recorder ?: return null
        val file = current
        val ms = SystemClock.elapsedRealtime() - startedAt
        return try {
            r.stop()
            r.release()
            recorder = null
            current = null
            if (file == null || !file.exists() || file.length() == 0L) {
                file?.delete()
                null
            } else {
                mapOf("path" to file.absolutePath, "seconds" to (ms / 1000).toInt())
            }
        } catch (e: Throwable) {
            // stop() بيرمي لو التسجيل قصير جدًا (أقل من ثانية).
            try {
                r.release()
            } catch (_: Throwable) {}
            recorder = null
            current = null
            file?.delete()
            null
        }
    }

    @Synchronized
    fun cancel() {
        stopInternal(discard = true)
    }

    private fun stopInternal(discard: Boolean) {
        val r = recorder ?: return
        try {
            r.stop()
        } catch (_: Throwable) {
        }
        try {
            r.release()
        } catch (_: Throwable) {
        }
        recorder = null
        if (discard) {
            current?.delete()
        }
        current = null
    }

    fun delete(path: String): Boolean {
        val f = File(path)
        return f.exists() && f.delete()
    }

    fun exists(path: String): Boolean = File(path).exists()
}
