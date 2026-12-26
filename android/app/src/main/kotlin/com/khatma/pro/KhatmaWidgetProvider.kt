package com.khatma.pro

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews
import androidx.core.content.ContextCompat

class KhatmaWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        appWidgetIds.forEach { id -> updateWidget(context, appWidgetManager, id) }
    }

    companion object {
        private fun color(context: Context, id: Int): Int =
            ContextCompat.getColor(context, id)

        fun updateWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val data = KhatmaData.readData(KhatmaData.prefs(context))
            val views = RemoteViews(context.packageName, R.layout.khatma_widget)

            // الضغط على جسم الكارت بيفتح المصحف على آخر صفحة.
            views.setOnClickPendingIntent(
                R.id.widget_container,
                KhatmaData.openMushaf(context, data.lastPage)
            )
            // الزرّين بيخلصوا من غير ما التطبيق يتفتح.
            views.setOnClickPendingIntent(
                R.id.widget_quick_add,
                KhatmaData.addPageIntent(context)
            )

            // اسم الخطة بدل رقم اليوم: رقم اليوم كان بيتقري كأنه المداومة.
            views.setTextViewText(
                R.id.widget_day_chip,
                if (data.currentDay > 0) data.planName else "قريباً"
            )

            val done = data.dailyTarget > 0 && data.remainingToday == 0
            views.setTextViewText(
                R.id.widget_headline,
                when {
                    data.dailyTarget <= 0 -> "—"
                    done -> "✓"
                    else -> KhatmaData.ar(data.remainingToday)
                }
            )
            views.setTextViewText(
                R.id.widget_headline_label,
                when {
                    data.dailyTarget <= 0 -> "مفيش خطة"
                    done -> "خلصت النهاردة"
                    else -> "فاضل النهاردة"
                }
            )

            // علامتين بدل جملة: الشعلة باهتة لحد ما يوصل، والصفحة بعدد النهاردة.
            views.setTextViewText(R.id.widget_pages_num, KhatmaData.ar(data.todayPages))
            views.setTextViewText(R.id.widget_streak_num, KhatmaData.ar(data.streakIfDone))
            val lit = done || data.todayPages > 0
            views.setInt(R.id.widget_streak_icon, "setAlpha", if (lit) 255 else 60)
            views.setTextColor(
                R.id.widget_streak_num,
                if (lit) color(context, R.color.widget_gold) else color(context, R.color.widget_dim)
            )

            val pctToday = if (data.dailyTarget > 0)
                (data.todayPages * 100 / data.dailyTarget).coerceIn(0, 100) else 0
            views.setProgressBar(R.id.widget_progress, 100, pctToday, false)

            views.setTextViewText(
                R.id.widget_footer,
                if (data.dailyTarget <= 0) "اضغط لبدء الخطة" else ""
            )

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
