package com.khatma.pro

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * زر الودجت: بيضيف صفحة من غير ما التطبيق يتفتح.
 * بيكتب في نفس السجلات اللي التطبيق بيقرا منها، وبعدها بيرسم الودجت تاني.
 */
class KhatmaQuickActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action == KhatmaData.ACTION_ADD_PAGE) {
            KhatmaData.addPage(context)
        }
    }
}
