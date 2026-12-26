package com.khatma.pro

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import androidx.core.content.ContextCompat
import org.json.JSONArray
import org.json.JSONObject

/**
 * بيانات ودجت المواقيت: التطبيق بيحسبها وبيكتبها هنا، والودجت بيرسمها وبس.
 *
 * مفيش حساب وقت صلاة في الكوتلن — لو حسبنا هنا كمان، ممكن الرقمين يختلفوا.
 */
object PrayerWidgetData {
    const val KEY_WIDGET = "flutter.prayer_widget"
    const val KEY_LOG    = "flutter.prayer_log"

    const val ACTION_TICK = "com.khatma.pro.PRAYER_TICK"

    private const val REQ_TICK = 210
    private const val REQ_OPEN = 211

    fun ar(n: Int): String = KhatmaData.ar(n)

    /// ألوان الودجت من الموارد، فبتتبدّل لوحدها مع وضع التليفون.
    fun color(context: Context, id: Int): Int = ContextCompat.getColor(context, id)

    fun blob(context: Context): JSONObject? {
        return try {
            val raw = KhatmaData.prefs(context).getString(KEY_WIDGET, null)
                ?: return null
            JSONObject(raw)
        } catch (_: Exception) {
            null
        }
    }

    fun openApp(context: Context): PendingIntent {
        val intent = context.packageManager.getLaunchIntentForPackage(context.packageName)
            ?: Intent()
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        return PendingIntent.getActivity(
            context, REQ_OPEN, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    fun tickIntent(context: Context): PendingIntent {
        val intent = Intent(context, PrayerTickReceiver::class.java).setAction(ACTION_TICK)
        return PendingIntent.getBroadcast(
            context, REQ_TICK, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    /// سجل الصلوات: خريطة يوم ← قائمة أرقام الصلوات اللي اتصلّت.
    fun log(context: Context): JSONObject = try {
        val raw = KhatmaData.prefs(context).getString(KEY_LOG, null)
        if (raw == null) JSONObject() else JSONObject(raw)
    } catch (_: Exception) {
        JSONObject()
    }

    fun prayedToday(context: Context): List<Int> = try {
        val day = KhatmaData.todayKey(KhatmaData.prefs(context))
        val arr = log(context).optJSONArray(day) ?: JSONArray()
        (0 until arr.length()).map { arr.optInt(it, -1) }.filter { it in 0..4 }
    } catch (_: Exception) {
        emptyList()
    }

    /// بيعلّم الصلاة الجاية بالترتيب. بيرجّع الصلاة اللي اتعلّمت أو -1.
    fun tickNext(context: Context): Int {
        val done = prayedToday(context).toMutableSet()
        val next = (0..4).firstOrNull { it !in done } ?: return -1
        done.add(next)
        try {
            val all = log(context)
            val arr = JSONArray()
            done.sorted().forEach { arr.put(it) }
            all.put(KhatmaData.todayKey(KhatmaData.prefs(context)), arr)
            KhatmaData.prefs(context).edit().putString(KEY_LOG, all.toString()).apply()
        } catch (_: Exception) {
            return -1
        }
        refreshAll(context)
        return next
    }

    fun refreshAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        listOf(
            PrayerTimesWideProvider::class.java,
            PrayerTimesCompactProvider::class.java,
            PrayerTrackerProvider::class.java,
            WirdTrackerProvider::class.java,
            LockScreenProvider::class.java
        ).forEach { cls ->
            val ids = manager.getAppWidgetIds(ComponentName(context, cls))
            if (ids.isNotEmpty()) {
                val i = Intent(context, cls).setAction(AppWidgetManager.ACTION_APPWIDGET_UPDATE)
                i.putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
                context.sendBroadcast(i)
            }
        }
    }

    /// جمع عربي صح: واحد، اتنين، ٣-١٠، وبعدها مفرد.
    fun pagesLeft(n: Int): String = when {
        n <= 0 -> "خلصت وردك — تقبّل الله"
        n == 1 -> "فاضل صفحة واحدة"
        n == 2 -> "فاضل صفحتين"
        n <= 10 -> "فاضل ${ar(n)} صفحات"
        else -> "فاضل ${ar(n)} صفحة"
    }

    fun prayersLeft(n: Int): String = when {
        n <= 0 -> "خلصت النهاردة — تقبّل الله"
        n == 1 -> "فاضل صلاة واحدة"
        n == 2 -> "فاضل صلاتين"
        n <= 10 -> "فاضل ${ar(n)} صلوات"
        else -> "فاضل ${ar(n)} صلاة"
    }
}

class PrayerTimesWideProvider : AppWidgetProvider() {
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray) =
        ids.forEach { render(c, m, it) }

    companion object {
        fun render(context: Context, manager: AppWidgetManager, id: Int) {
            val views = RemoteViews(context.packageName, R.layout.widget_prayer_times_wide)
            val b = PrayerWidgetData.blob(context)
            views.setOnClickPendingIntent(R.id.pt_root, PrayerWidgetData.openApp(context))

            if (b == null) {
                views.setTextViewText(R.id.pt_date, "افتح يَسِر عشان تظبط المواقيت")
                views.setTextViewText(R.id.pt_name, "—")
                views.setTextViewText(R.id.pt_static, "—")
                views.setViewVisibility(R.id.pt_timer, View.GONE)
                views.setViewVisibility(R.id.pt_static, View.VISIBLE)
                manager.updateAppWidget(id, views)
                return
            }
            val names = b.optJSONArray("names") ?: JSONArray()
            val times = b.optJSONArray("times") ?: JSONArray()
            val cur = b.optInt("currentIndex", 0)

            views.setTextViewText(R.id.pt_date,
                "${b.optString("hijri")} · ${b.optString("city")}")
            views.setTextViewText(R.id.pt_name, b.optString("currentName"))
            views.setTextViewText(R.id.pt_time, b.optString("currentTime"))
            views.setTextViewText(R.id.pt_next,
                "باقي على ${b.optString("nextName")} ${b.optString("nextTime")}")
            views.setImageViewResource(R.id.pt_icon,
                if (cur == 0 || cur == 4) R.drawable.ic_prayer_moon else R.drawable.ic_prayer_sun)

            val chips = intArrayOf(R.id.pt_p0, R.id.pt_p1, R.id.pt_p2, R.id.pt_p3, R.id.pt_p4)
            for (i in chips.indices) {
                val label = "${names.optString(i)} ${times.optString(i)}".trim()
                views.setTextViewText(chips[i], label)
                if (i == cur) {
                    views.setTextColor(chips[i], PrayerWidgetData.color(context, R.color.widget_on_gold))
                    views.setInt(chips[i], "setBackgroundResource", R.drawable.widget_pill_gold)
                } else {
                    views.setTextColor(chips[i], PrayerWidgetData.color(context, R.color.widget_muted))
                    views.setInt(chips[i], "setBackgroundResource", 0)
                }
            }

            // العدّاد: منبه بيعد بنفسه من غير ما التطبيق يصحى.
            val nextAt = b.optLong("nextAt", 0L)
            val leftMs = nextAt - System.currentTimeMillis()
            if (Build.VERSION.SDK_INT >= 24 && nextAt > 0 && leftMs > 0) {
                views.setViewVisibility(R.id.pt_timer, View.VISIBLE)
                views.setViewVisibility(R.id.pt_static, View.GONE)
                val base = SystemClock.elapsedRealtime() + leftMs
                views.setChronometer(R.id.pt_timer, base, "%s", true)
                views.setChronometerCountDown(R.id.pt_timer, true)
            } else {
                views.setViewVisibility(R.id.pt_timer, View.GONE)
                views.setViewVisibility(R.id.pt_static, View.VISIBLE)
                views.setTextViewText(R.id.pt_static, b.optString("countdown"))
            }

            val start = b.optLong("startAt", 0L)
            val end = b.optLong("endAt", 0L)
            val now = System.currentTimeMillis()
            val pct = if (end > start && now in start..end)
                ((now - start) * 100 / (end - start)).toInt() else 0
            views.setProgressBar(R.id.pt_progress, 100, pct.coerceIn(0, 100), false)

            manager.updateAppWidget(id, views)
        }
    }
}

class PrayerTimesCompactProvider : AppWidgetProvider() {
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray) =
        ids.forEach { render(c, m, it) }

    companion object {
        fun render(context: Context, manager: AppWidgetManager, id: Int) {
            val views = RemoteViews(context.packageName, R.layout.widget_prayer_times_compact)
            val b = PrayerWidgetData.blob(context)
            views.setOnClickPendingIntent(R.id.ptc_root, PrayerWidgetData.openApp(context))
            if (b == null) {
                views.setTextViewText(R.id.ptc_name, "مواقيت الصلاة")
                views.setTextViewText(R.id.ptc_static, "—")
                views.setTextViewText(R.id.ptc_next, "دوس عشان تظبط المواقيت")
                manager.updateAppWidget(id, views)
                return
            }
            val cur = b.optInt("currentIndex", 0)
            views.setTextViewText(R.id.ptc_name, b.optString("currentName"))
            views.setTextViewText(R.id.ptc_time, b.optString("currentTime"))
            views.setTextViewText(R.id.ptc_next,
                "باقي على ${b.optString("nextName")} ${b.optString("nextTime")}")

            val nextAt = b.optLong("nextAt", 0L)
            val leftMs = nextAt - System.currentTimeMillis()
            if (Build.VERSION.SDK_INT >= 24 && nextAt > 0 && leftMs > 0) {
                views.setViewVisibility(R.id.ptc_timer, View.VISIBLE)
                views.setViewVisibility(R.id.ptc_static, View.GONE)
                views.setChronometer(R.id.ptc_timer,
                    SystemClock.elapsedRealtime() + leftMs, "%s", true)
                views.setChronometerCountDown(R.id.ptc_timer, true)
            } else {
                views.setViewVisibility(R.id.ptc_timer, View.GONE)
                views.setViewVisibility(R.id.ptc_static, View.VISIBLE)
                views.setTextViewText(R.id.ptc_static, b.optString("countdown"))
            }

            val dots = intArrayOf(R.id.ptc_d0, R.id.ptc_d1, R.id.ptc_d2, R.id.ptc_d3, R.id.ptc_d4)
            for (i in dots.indices) {
                views.setInt(dots[i], "setBackgroundResource",
                    if (i == cur) R.drawable.widget_dot_on else R.drawable.widget_dot)
            }
            manager.updateAppWidget(id, views)
        }
    }
}

class PrayerTrackerProvider : AppWidgetProvider() {
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray) =
        ids.forEach { render(c, m, it) }

    companion object {
        fun render(context: Context, manager: AppWidgetManager, id: Int) {
            val views = RemoteViews(context.packageName, R.layout.widget_prayer_tracker)
            val b = PrayerWidgetData.blob(context)
            val done = PrayerWidgetData.prayedToday(context)
            val names = b?.optJSONArray("names") ?: JSONArray()
            val times = b?.optJSONArray("times") ?: JSONArray()

            views.setOnClickPendingIntent(R.id.ptr_root, PrayerWidgetData.openApp(context))
            views.setOnClickPendingIntent(R.id.ptr_tick, PrayerWidgetData.tickIntent(context))
            views.setTextViewText(R.id.ptr_date, b?.optString("hijri") ?: "")
            views.setTextViewText(R.id.ptr_count,
                "${PrayerWidgetData.ar(done.size)} / ٥")

            val chips = intArrayOf(R.id.ptr_c0, R.id.ptr_c1, R.id.ptr_c2, R.id.ptr_c3, R.id.ptr_c4)
            for (i in chips.indices) {
                val isDone = done.contains(i)
                val mark = if (isDone) "✓ " else ""
                val name = names.optString(i, "")
                val time = times.optString(i, "")
                views.setTextViewText(chips[i],
                    if (time.isEmpty()) "$mark$name" else "$mark$name $time")
                views.setTextColor(chips[i],
                    if (isDone) PrayerWidgetData.color(context, R.color.widget_gold) else PrayerWidgetData.color(context, R.color.widget_muted))
            }

            val left = 5 - done.size
            views.setTextViewText(R.id.ptr_label, PrayerWidgetData.prayersLeft(left))
            views.setTextViewText(R.id.ptr_hint,
                if (left <= 0) "كل الصلوات اتسجلت" else "دوس «صلّيت» بعد كل صلاة")
            views.setViewVisibility(R.id.ptr_tick,
                if (left <= 0) View.GONE else View.VISIBLE)
            views.setProgressBar(R.id.ptr_progress, 100, done.size * 20, false)

            manager.updateAppWidget(id, views)
        }
    }
}

class WirdTrackerProvider : AppWidgetProvider() {
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray) =
        ids.forEach { render(c, m, it) }

    companion object {
        fun render(context: Context, manager: AppWidgetManager, id: Int) {
            val views = RemoteViews(context.packageName, R.layout.widget_wird_tracker)
            val data = KhatmaData.readData(KhatmaData.prefs(context))
            val b = PrayerWidgetData.blob(context)

            views.setOnClickPendingIntent(R.id.wt_root, PrayerWidgetData.openApp(context))
            views.setOnClickPendingIntent(R.id.wt_add, KhatmaData.addPageIntent(context))
            views.setTextViewText(R.id.wt_date, b?.optString("hijri") ?: "")

            val target = data.dailyTarget.coerceAtLeast(0)
            val today = data.todayPages.coerceAtLeast(0)
            val shown = if (target > 0) today.coerceAtMost(target) else today
            views.setTextViewText(R.id.wt_count,
                "${PrayerWidgetData.ar(shown)} / ${PrayerWidgetData.ar(target)}")
            views.setTextViewText(R.id.wt_label,
                PrayerWidgetData.pagesLeft((target - shown).coerceAtLeast(0)))
            views.setTextViewText(R.id.wt_plan,
                if (data.remainingPages > 0)
                    "فاضل ${PrayerWidgetData.ar(data.remainingPages)} صفحة في ${data.planName}"
                else "خلصت ختمتك — تقبّل الله منك")

            // تمن علامات، كل واحدة بتتملى لما الصفحات توصلها.
            val marks = intArrayOf(
                R.id.wt_m0, R.id.wt_m1, R.id.wt_m2, R.id.wt_m3,
                R.id.wt_m4, R.id.wt_m5, R.id.wt_m6, R.id.wt_m7
            )
            val step = if (target > 0) target.toDouble() / marks.size else 0.0
            for (i in marks.indices) {
                val filled = step > 0 && today >= (step * (i + 1)).toInt()
                views.setInt(marks[i], "setBackgroundResource",
                    if (filled) R.drawable.widget_dot_on else R.drawable.widget_dot)
            }

            val done = target > 0 && shown >= target
            views.setViewVisibility(R.id.wt_add, if (done) View.GONE else View.VISIBLE)
            val pct = if (target > 0) (today * 100 / target).coerceIn(0, 100) else 0
            views.setProgressBar(R.id.wt_progress, 100, pct, false)

            manager.updateAppWidget(id, views)
        }
    }
}

/**
 * وضع التليفون اتغيّر (فاتح/داكن): الودجتات بتترسم تاني عشان الألوان
 * الجديدة تظهر على طول، مش عند أول تحديث بعد نص ساعة.
 */
class ThemeChangeReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action != Intent.ACTION_CONFIGURATION_CHANGED) return
        PrayerWidgetData.refreshAll(context)
        val manager = AppWidgetManager.getInstance(context)
        listOf(
            KhatmaWidgetProvider::class.java,
            KhatmaAyahWidgetProvider::class.java
        ).forEach { cls ->
            manager.getAppWidgetIds(ComponentName(context, cls)).forEach { id ->
                if (cls == KhatmaWidgetProvider::class.java) {
                    KhatmaWidgetProvider.updateWidget(context, manager, id)
                } else {
                    KhatmaAyahWidgetProvider.updateWidget(context, manager, id)
                }
            }
        }
    }
}

/** «صلّيت»: بيسجل الصلاة الجاية ويرسم الودجت تاني على طول. */
class PrayerTickReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action != PrayerWidgetData.ACTION_TICK) return
        PrayerWidgetData.tickNext(context)
    }
}

/** «+ صفحة» على ودجت الورد: نفس زر ودجت الختمة، وبيرسم ودجت الورد كمان. */
class WirdAddReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action != KhatmaData.ACTION_ADD_PAGE) return
        KhatmaData.addPage(context)
        PrayerWidgetData.refreshAll(context)
    }
}
