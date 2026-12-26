package com.khatma.pro

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews

/**
 * «آية وتشجيع»: آية من اللي قرأه، وجملة تشجيع قصيرة.
 * مفيش زر ولا مؤقّت: الآية بتتقدّم مع كل إعادة رسم للودجت.
 */
class KhatmaAyahWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        appWidgetIds.forEach { id -> updateWidget(context, appWidgetManager, id) }
    }

    companion object {
        private const val KEY_STEP = "flutter.ayah_widget_step"

        fun updateWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val p = KhatmaData.prefs(context)
            val step = p.getInt(KEY_STEP, 0)
            p.edit().putInt(KEY_STEP, step + 1).apply()

            val data = KhatmaData.readData(p)
            val item = KhatmaAyah.pickItem(context, data.lastPage, step)
            val views = RemoteViews(context.packageName, R.layout.khatma_ayah_widget)

            views.setTextViewText(R.id.ayah_text, item?.text ?: "افتح المصحف واقرأ صفحة")
            views.setTextViewText(R.id.ayah_ref, item?.attribution ?: "من وردك")
            views.setTextViewText(R.id.ayah_line, KhatmaAyah.encouragement(step))

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
