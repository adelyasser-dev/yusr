package com.khatma.pro

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews

/**
 * ودجت شاشة القفل: الهجري، الصلاة الجاية بالعدّاد، وورد النهاردة — على خلفية
 * شفافة فوق وولبر المستخدم، من غير أي صندوق.
 *
 * ليه ده الطريق الصح: الودجت هو الحاجة الوحيدة اللي أندرويد بيسيب تطبيق عادي
 * يرسمها على شاشة القفل من غير صلاحيات خاصة، وبيشتغل والتطبيق مقفول، والنظام
 * هو اللي بيحدّثه.
 *
 * الحد الصريح: بيظهر في قائمة ودجتات شاشة القفل على الأجهزة اللي فيها الميزة
 * (بيكسل أندرويد ١٦ QPR2+ وأي جهاز AOSP فيها)، وعلى سامسونج وشاومي مش متاح
 * لتطبيقات خارجية دلوقتي. على الأجهزة دي الودجت بيفضل موجود على الشاشة
 * الرئيسية زي أي ودجت.
 */
class LockScreenProvider : AppWidgetProvider() {
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray) =
        ids.forEach { render(c, m, it) }

    companion object {
        fun render(context: Context, manager: AppWidgetManager, id: Int) {
            val views = RemoteViews(context.packageName, R.layout.widget_lock_screen)
            views.setOnClickPendingIntent(R.id.lw_root, PrayerWidgetData.openApp(context))

            val b = PrayerWidgetData.blob(context)
            val data = KhatmaData.readData(KhatmaData.prefs(context))

            val target = data.dailyTarget.coerceAtLeast(0)
            val today = data.todayPages.coerceAtLeast(0)
            val shown = if (target > 0) today.coerceAtMost(target) else today

            // الهجري والصلاة الجاية من نفس البلوب اللي بيغذّي ودجت المواقيت،
            // عشان الأرقام ما تختلفش بين ودجت وودجت.
            val hijri = b?.optString("hijri").orEmpty()
            views.setTextViewText(
                R.id.lw_date,
                if (hijri.isNotBlank()) hijri else "يَسِر"
            )

            val nextName = b?.optString("nextName").orEmpty()
            val nextTime = b?.optString("nextTime").orEmpty()
            views.setTextViewText(
                R.id.lw_next,
                if (nextName.isNotBlank()) "$nextName $nextTime".trim()
                else "افتح يَسِر عشان تظبط المواقيت"
            )

            val nextAt = b?.optLong("nextAt", 0L) ?: 0L
            val leftMs = nextAt - System.currentTimeMillis()
            if (Build.VERSION.SDK_INT >= 24 && nextAt > 0 && leftMs > 0) {
                views.setViewVisibility(R.id.lw_timer, View.VISIBLE)
                views.setChronometer(
                    R.id.lw_timer,
                    SystemClock.elapsedRealtime() + leftMs,
                    "%s",
                    true
                )
                views.setChronometerCountDown(R.id.lw_timer, true)
            } else {
                views.setViewVisibility(R.id.lw_timer, View.GONE)
            }

            views.setTextViewText(
                R.id.lw_wird,
                if (target > 0)
                    "وردك النهاردة: ${PrayerWidgetData.ar(shown)} من ${PrayerWidgetData.ar(target)} صفحة"
                else "مفيش خطة قراءة مفتوحة"
            )
            val pct = if (target > 0) (shown * 100 / target).coerceIn(0, 100) else 0
            views.setProgressBar(R.id.lw_progress, 100, pct, false)

            manager.updateAppWidget(id, views)
        }

        /** بينادي عليه من الإعدادات لو حبّينا نفتح شاشة القفل... مش مستخدم دلوقتي. */
        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                android.content.ComponentName(context, LockScreenProvider::class.java)
            )
            if (ids.isEmpty()) return
            val i = Intent(context, LockScreenProvider::class.java)
                .setAction(AppWidgetManager.ACTION_APPWIDGET_UPDATE)
            i.putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
            context.sendBroadcast(i)
        }
    }
}
