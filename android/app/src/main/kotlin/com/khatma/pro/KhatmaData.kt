package com.khatma.pro

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

/**
 * الحاجة الواحدة اللي بتقرا وتكتب بيانات الودجت.
 *
 * الودجت وأزراره السريعة بيقروا ويكتبوا في نفس التخزين اللي التطبيق بيقرا
 * منه، عشان التطبيق والودجت ما يختلفوش أبدًا.
 */
object KhatmaData {
    const val PREFS_NAME    = "FlutterSharedPreferences"
    const val KEY_SETTINGS  = "flutter.app_settings"
    const val KEY_LOGS      = "flutter.daily_logs"
    const val KEY_LAST_PAGE = "flutter.last_page_index"
    const val KEY_STREAK    = "flutter.streak_count"
    const val KEY_DAY_KEY   = "flutter.day_key_today"
    const val KEY_DAY_FAJR_MS = "flutter.day_fajr_ms"
    const val QURAN_PAGES   = 604

    const val ACTION_ADD_PAGE = "com.khatma.pro.QUICK_ADD_PAGE"

    private const val REQ_READ = 100
    private const val REQ_ADD  = 101

    private val AR_DIGITS = charArrayOf('٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩')

    fun ar(n: Int): String {
        val s = n.toString()
        val sb = StringBuilder(s.length)
        for (c in s) sb.append(if (c in '0'..'9') AR_DIGITS[c - '0'] else c)
        return sb.toString()
    }

    fun prefs(context: Context): SharedPreferences =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    /** مفتاح اليوم الميلادي من الساعة — الرجوع الأخير بس. */
    fun calendarKey(): String {
        val cal = Calendar.getInstance()
        val y = cal.get(Calendar.YEAR)
        val m = (cal.get(Calendar.MONTH) + 1).toString().padStart(2, '0')
        val d = cal.get(Calendar.DAY_OF_MONTH).toString().padStart(2, '0')
        return "$y-$m-$d"
    }

    /**
     * اليوم المنطقي بتاع التطبيق — بيبدأ بالفجر مش بنص الليل.
     *
     * الودجت مش بيحسب فجر (الحساب كله في Dart)، فالتطبيق بيكتب المفتاح ده في
     * التخزين مع كل تسجيل، والودجت بيمشي عليه. لو المفتاح مش موجود (تطبيق
     * اتقفل قبل أول تسجيل، أو جهاز جديد)، بنرجع لتاريخ الساعة — نفس الرجوع
     * اللي التطبيق بيعمله لما مفيش موقع.
     */
    fun todayKey(p: SharedPreferences): String {
        try {
            // التطبيق بيكتب وقت فجر النهاردة؛ قبل الفجر لسه «امبارح».
            val fajrMs = p.getLong(KEY_DAY_FAJR_MS, 0L)
            if (fajrMs > 0L) {
                val now = System.currentTimeMillis()
                val cal = Calendar.getInstance()
                if (now < fajrMs) cal.add(Calendar.DAY_OF_MONTH, -1)
                val y = cal.get(Calendar.YEAR)
                val m = (cal.get(Calendar.MONTH) + 1).toString().padStart(2, '0')
                val d = cal.get(Calendar.DAY_OF_MONTH).toString().padStart(2, '0')
                return "$y-$m-$d"
            }
            val k = p.getString(KEY_DAY_KEY, null)
            if (k != null && Regex("^\\d{4}-\\d{2}-\\d{2}$").matches(k)) return k
        } catch (_: Exception) {}
        return calendarKey()
    }

    fun readData(p: SharedPreferences): WidgetData {
        val todayKey = todayKey(p)
        var todayPages = 0
        var totalPages = 0
        var currentDay = 0
        var targetKhatm = 1
        var planDays = 30
        var planName = "الخطة"

        try {
            val raw = p.getString(KEY_SETTINGS, null)
            if (raw != null) {
                val json = JSONObject(raw)
                targetKhatm = json.optInt("targetKhatm", 1)
                planDays = json.optInt("planDays", 30).coerceAtLeast(1)
                planName = json.optString("planName", "").ifEmpty { "الخطة" }
                var start = json.optString("planStart", "")
                if (start.isEmpty() || start == "null") {
                    start = json.optString("firstRamadanDay", "")
                }
                if (start.isNotEmpty() && start != "null") {
                    currentDay = computeCurrentDay(start.substring(0, 10), planDays)
                }
            }
        } catch (_: Exception) {}

        val logs = readLogs(p)
        val keys = logs.keys()
        while (keys.hasNext()) {
            val key = keys.next()
            val pages = logs.optJSONObject(key)?.optInt("totalPages", 0) ?: 0
            totalPages += pages
            if (key == todayKey) todayPages = pages
        }

        val lastPage = try {
            p.getInt(KEY_LAST_PAGE, 1).coerceIn(1, QURAN_PAGES)
        } catch (_: Exception) { 1 }
        val streak = try {
            p.getInt(KEY_STREAK, 0).coerceAtLeast(0)
        } catch (_: Exception) { 0 }

        val dailyTarget = dailyTarget(targetKhatm, planDays)
        return WidgetData(
            currentDay = currentDay,
            planDays = planDays,
            planName = planName,
            todayPages = todayPages,
            totalPages = totalPages,
            dailyTarget = dailyTarget,
            remainingToday = (dailyTarget - todayPages).coerceAtLeast(0),
            lastPage = lastPage,
            streak = streak,
            streakIfDone = streak + if (todayPages > 0) 0 else 1,
            remainingPages = (targetKhatm * QURAN_PAGES - totalPages).coerceAtLeast(0),
        )
    }

    fun readLogs(p: SharedPreferences): JSONObject = try {
        val raw = p.getString(KEY_LOGS, null)
        if (raw.isNullOrBlank()) JSONObject() else JSONObject(raw)
    } catch (_: Exception) { JSONObject() }

    fun dailyTarget(targetKhatm: Int, planDays: Int): Int = Math.ceil(
        (targetKhatm * QURAN_PAGES).toDouble() / planDays.coerceAtLeast(1)
    ).toInt()

    /** صفحة واحدة النهاردة، من غير ما التطبيق يتفتح. */
    fun addPage(context: Context) {
        write(context) { current -> current + 1 }
    }

    private fun write(context: Context, next: (Int) -> Int) {
        val p = prefs(context)
        val today = todayKey(p)
        val logs = readLogs(p)
        val entry = logs.optJSONObject(today) ?: JSONObject().apply {
            put("dateKey", today)
            put("ramadanDay", currentDayOf(p))
            put("totalPages", 0)
            put("totalSessions", 0)
            put("totalDurationSecs", 0)
            put("pagesByPrayer", JSONObject())
            put("habits", JSONObject())
            put("mood", JSONObject.NULL)
            put("completedChallenges", JSONArray())
        }
        entry.put("totalPages", next(entry.optInt("totalPages", 0)))
        logs.put(today, entry)

        // commit مش apply: لازم يكون مكتوب قبل ما الودجت يتحدّث.
        p.edit()
            .putString(KEY_LOGS, logs.toString())
            .putInt(KEY_STREAK, streakOf(logs, today))
            .commit()

        refreshWidgets(context)
    }

    private fun currentDayOf(p: SharedPreferences): Int = try {
        val raw = p.getString(KEY_SETTINGS, null)
        if (raw == null) 0 else {
            val json = JSONObject(raw)
            val planDays = json.optInt("planDays", 30).coerceAtLeast(1)
            var start = json.optString("planStart", "")
            if (start.isEmpty() || start == "null") {
                start = json.optString("firstRamadanDay", "")
            }
            if (start.isEmpty() || start == "null") 0
            else computeCurrentDay(start.substring(0, 10), planDays)
        }
    } catch (_: Exception) { 0 }

    /**
     * نفس حساب التطبيق (RamadanUtils.calculateStreak): أيام فيها قراءة،
     * متتالية من النهاردة أو من إمبارح.
     */
    fun streakOf(logs: JSONObject, today: String): Int {
        val readDays = mutableListOf<String>()
        val keys = logs.keys()
        while (keys.hasNext()) {
            val k = keys.next()
            val pages = logs.optJSONObject(k)?.optInt("totalPages", 0) ?: 0
            if (pages > 0) readDays.add(k)
        }
        if (readDays.isEmpty()) return 0
        readDays.sortDescending()
        val sdf = SimpleDateFormat("yyyy-MM-dd", Locale.US)
        sdf.isLenient = false
        var prev = sdf.parse(today) ?: return 0
        var streak = 0
        for (key in readDays) {
            val date = try { sdf.parse(key) } catch (_: Exception) { null } ?: break
            val diff = ((prev.time - date.time) / (24L * 60 * 60 * 1000)).toInt()
            if (diff <= 1) {
                streak++
                prev = date
            } else break
        }
        return streak
    }

    fun openMushaf(context: Context, page: Int): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra(MainActivity.EXTRA_ACTION, MainActivity.ACTION_READ)
            putExtra(MainActivity.EXTRA_PAGE, page)
        }
        return PendingIntent.getActivity(
            context, REQ_READ, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun quickAction(context: Context, action: String, requestCode: Int): PendingIntent {
        val intent = Intent(context, KhatmaQuickActionReceiver::class.java).apply {
            this.action = action
        }
        return PendingIntent.getBroadcast(
            context, requestCode, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    fun addPageIntent(context: Context): PendingIntent =
        quickAction(context, ACTION_ADD_PAGE, REQ_ADD)

    fun refreshWidgets(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val progress = ComponentName(context, KhatmaWidgetProvider::class.java)
        manager.getAppWidgetIds(progress).forEach { id ->
            KhatmaWidgetProvider.updateWidget(context, manager, id)
        }
        val ayah = ComponentName(context, KhatmaAyahWidgetProvider::class.java)
        manager.getAppWidgetIds(ayah).forEach { id ->
            KhatmaAyahWidgetProvider.updateWidget(context, manager, id)
        }
    }

    private fun computeCurrentDay(firstDayStr: String, planDays: Int): Int {
        return try {
            val sdf = SimpleDateFormat("yyyy-MM-dd", Locale.US)
            sdf.isLenient = false
            val first = sdf.parse(firstDayStr) ?: return 0
            val today = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }.timeInMillis
            val startMs = first.time
            if (today < startMs) 0 else {
                val diffDays = ((today - startMs) / (24L * 60 * 60 * 1000)).toInt()
                if (diffDays >= planDays) planDays else diffDays + 1
            }
        } catch (_: Exception) { 0 }
    }

    data class WidgetData(
        val currentDay: Int,
        val planDays: Int,
        val planName: String,
        val todayPages: Int,
        val totalPages: Int,
        val dailyTarget: Int,
        val remainingToday: Int,
        val lastPage: Int,
        val streak: Int,
        val streakIfDone: Int,
        val remainingPages: Int,
    )
}
