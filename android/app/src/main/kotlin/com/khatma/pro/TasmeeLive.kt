package com.khatma.pro

import android.content.Context
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.goldenquran.tasmee.TasmeeChecker
import org.goldenquran.tasmee.TasmeeFiles
import org.goldenquran.tasmee.TrackedAyah
import org.goldenquran.tasmee.TrackedWord
import org.goldenquran.tasmee.WordMatchStatus
import java.io.File

/**
 * التسميع الحقيقي: محرّك Golden-Quran بيسمع من الميكروفون وبيحكم على كل كلمة،
 * والجسر ده بيوصّل أحكامه لدارت.
 *
 * دارت بيبعت كلمات المقطع (آية آية) قبل التشغيل، والمحرك بيرجّع حالة كل كلمة:
 * pending / current / correct / harakat / wrong، ومعاها السبب واللي اتسمع.
 */
class TasmeeLive(private val context: Context) :
    MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        const val METHOD = "com.khatma.pro/tasmee_live"
        const val EVENTS = "com.khatma.pro/tasmee_live/events"
    }

    private var sink: EventChannel.EventSink? = null
    private var checker: TasmeeChecker? = null
    private var words: List<List<String>> = emptyList()
    private var firstAyah = 1

    fun attach(messenger: BinaryMessenger) {
        MethodChannel(messenger, METHOD).setMethodCallHandler(this)
        EventChannel(messenger, EVENTS).setStreamHandler(this)
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        sink = events
    }

    override fun onCancel(arguments: Any?) {
        sink = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "supported" -> result.success(Build.VERSION.SDK_INT >= 24)
                "start" -> result.success(start(call))
                "stop" -> {
                    checker?.stop()
                    result.success(true)
                }
                "release" -> {
                    checker?.release()
                    checker = null
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("tasmee", e.message, null)
        }
    }

    private fun start(call: MethodCall): Boolean {
        val modelPath = call.argument<String>("modelPath")
        val spansPath = call.argument<String>("spansPath")
        if (modelPath.isNullOrEmpty() || !File(modelPath).isFile) return false
        TasmeeFiles.modelFile = File(modelPath)
        if (!spansPath.isNullOrEmpty()) TasmeeFiles.spansFile = File(spansPath)

        val raw = call.argument<List<List<String>>>("ayahs") ?: return false
        if (raw.isEmpty()) return false
        words = raw
        firstAyah = call.argument<Int>("first") ?: 1

        checker?.release()
        checker = TasmeeChecker(
            context.applicationContext,
            call.argument<Int>("sura") ?: 1,
            baseline(),
            object : TasmeeChecker.Listener {
                override fun onProgress(ayahs: List<TrackedAyah>, currentAyah: Int) {
                    send(ayahs, currentAyah)
                }

                override fun onComplete(ayahs: List<TrackedAyah>) {
                    send(ayahs, -1)
                    sink?.success(mapOf("type" to "complete"))
                }

                override fun onError(message: String) {
                    sink?.success(mapOf("type" to "error", "message" to message))
                }

                override fun onListening() {
                    sink?.success(mapOf("type" to "listening"))
                }

                override fun onLevel(level: Float, speech: Boolean) {
                    sink?.success(
                        mapOf("type" to "level", "level" to level, "speech" to speech)
                    )
                }
            }
        ).also { it.prepare() }
        checker?.start()
        return true
    }

    private fun baseline(): List<TrackedAyah> = words.mapIndexed { i, ws ->
        TrackedAyah(
            firstAyah + i,
            ws.mapIndexed { w, text ->
                TrackedWord(
                    text = text,
                    status = if (i == 0 && w == 0) WordMatchStatus.CURRENT
                    else WordMatchStatus.PENDING
                )
            }
        )
    }

    private fun statusName(s: WordMatchStatus): String = when (s) {
        WordMatchStatus.CORRECT -> "correct"
        WordMatchStatus.HARAKAT -> "harakat"
        WordMatchStatus.WRONG -> "wrong"
        WordMatchStatus.CURRENT -> "current"
        else -> "pending"
    }

    private fun send(ayahs: List<TrackedAyah>, currentAyah: Int) {
        val payload = ayahs.map { a ->
            mapOf(
                "n" to a.ayahNumber,
                "complete" to a.isComplete,
                "words" to a.words.map { w ->
                    mapOf(
                        "t" to w.text,
                        "s" to statusName(w.status),
                        "h" to w.spokenText,
                        "x" to w.excluded
                    )
                }
            )
        }
        sink?.success(
            mapOf(
                "type" to "progress",
                "current" to currentAyah,
                "ayahs" to payload
            )
        )
    }
}
