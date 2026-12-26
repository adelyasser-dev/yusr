package org.goldenquran.tasmee

import java.io.File

/**
 * ملفات المحرّك اللي مش جوه الـAPK.
 *
 * في يَسِر الموديل (24.6 ميجا) بينزل مرة واحدة على الجهاز وبيفضل في مساحة التطبيق،
 * فالتطبيق بيقول للمكتبة مكانه هنا قبل أول تشغيل. لو مفيش ملف، المكتبة بتقرا من
 * الأصول زي الأصل.
 */
object TasmeeFiles {
    @Volatile
    var modelFile: File? = null

    /** جدول الكلمات لو التطبيق عايز يحدّثه من غير بناء. */
    @Volatile
    var spansFile: File? = null
}
