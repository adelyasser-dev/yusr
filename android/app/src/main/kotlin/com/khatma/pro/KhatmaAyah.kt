package com.khatma.pro

import android.content.Context

/**
 * الآية اللي بتظهر على ودجت «آية وتشجيع».
 *
 * المصدر هو نفس ملف المصحف المضمّن في التطبيق (604 صفحة). بنقرا الصفحات
 * اللي وصلها فعلاً — من الفاتحة لآخر صفحة وقف عندها — وبنختار آية كاملة
 * جوه الصفحات دي، مش آية بتعدّي حدود اللي قرأه.
 * مفيش شبكة، ومفيش تخزين لمحفوظاته: كل حاجة من اللي قرأه.
 */
object KhatmaAyah {
    private const val ASSET = "flutter_assets/assets/quran/mushaf.dat"
    private const val MIN_LEN = 18
    private const val MAX_LEN = 95

    data class Ayah(val text: String, val surah: Int, val number: Int) {
        val reference: String
            get() = "${surahName(surah)} · ${KhatmaData.ar(number)}"
    }

    /** اللي بيتعرض فعلاً: آية من ورده، أو ذكر. */
    data class Item(val text: String, val attribution: String)

    /**
     * الأذكار من غير تشكيل: خط المصحف مضبوط للنص القرآني، والتشكيل عليه
     * في غير الآيات بيتلخبط. النص العادي بيطلع مظبوط بنفس الخط.
     */
    private val ADHKAR = listOf(
        "سبحان الله وبحمده",
        "لا إله إلا الله وحده لا شريك له",
        "أستغفر الله وأتوب إليه",
        "اللهم صل وسلم على نبينا محمد",
        "لا حول ولا قوة إلا بالله",
        "حسبي الله ونعم الوكيل",
        "سبحان الله والحمد لله ولا إله إلا الله والله أكبر",
    )

    private var pages: List<String>? = null
    private var cacheKey: Int = -1
    private var cache: List<Ayah> = emptyList()

    private fun loadPages(context: Context): List<String> {
        pages?.let { return it }
        val text = try {
            context.assets.open(ASSET).bufferedReader().use { it.readText() }
        } catch (_: Exception) { "" }
        val list = if (text.isEmpty()) emptyList() else text.split('\t')
        pages = list
        return list
    }

    fun pool(context: Context, lastPage: Int): List<Ayah> {
        val upto = lastPage.coerceIn(1, 604)
        if (cacheKey == upto && cache.isNotEmpty()) return cache
        val all = loadPages(context)
        val out = mutableListOf<Ayah>()
        for (i in 0 until minOf(upto, all.size)) {
            for (chunk in all[i].split('\u001F')) {
                val sep = chunk.indexOf(':')
                if (sep <= 0) continue
                val head = chunk.substring(0, sep)
                val s = head.substringBefore('.').toIntOrNull() ?: continue
                val a = head.substringAfter('.', "").toIntOrNull() ?: continue
                val body = chunk.substring(sep + 1).trim()
                if (body.length in MIN_LEN..MAX_LEN) out.add(Ayah(body, s, a))
            }
        }
        cacheKey = upto
        cache = out
        return out
    }

    /** آية واحدة للعرض؛ [step] بيتزوّد مع كل إعادة رسم، من غير أي مؤقّت. */
    fun pick(context: Context, lastPage: Int, step: Int): Ayah? {
        val pool = pool(context, lastPage)
        if (pool.isEmpty()) return null
        return pool[((step % pool.size) + pool.size) % pool.size]
    }

    fun pickItem(context: Context, lastPage: Int, step: Int): Item? {
        val dhikr = step % 3 == 2
        if (dhikr) {
            val d = ADHKAR[((step / 3) % ADHKAR.size + ADHKAR.size) % ADHKAR.size]
            return Item(d, "ذكر")
        }
        val ayah = pick(context, lastPage, step) ?: return Item(ADHKAR[0], "ذكر")
        return Item(ayah.text, ayah.reference)
    }

    fun encouragement(step: Int): String {
        val lines = listOf(
            "آية من اللي قرأته، اقرأها مرة بقلب حاضر",
            "صفحة كل يوم، وختمة في الآخر",
            "اللي حفظته بيرجع بالمراجعة",
            "وقفة صغيرة وسط اليوم، وتكمل",
            "اقرأها وانت فاكر إنك بتختم",
        )
        return lines[((step % lines.size) + lines.size) % lines.size]
    }

    private val NAMES = listOf(
        "الفاتحة", "البقرة", "آل عمران", "النساء", "المائدة", "الأنعام",
        "الأعراف", "الأنفال", "التوبة", "يونس", "هود", "يوسف", "الرعد",
        "إبراهيم", "الحجر", "النحل", "الإسراء", "الكهف", "مريم", "طه",
        "الأنبياء", "الحج", "المؤمنون", "النور", "الفرقان", "الشعراء",
        "النمل", "القصص", "العنكبوت", "الروم", "لقمان", "السجدة", "الأحزاب",
        "سبأ", "فاطر", "يس", "الصافات", "الزمر", "غافر", "فصلت", "الشورى",
        "الزخرف", "الدخان", "الجاثية", "الأحقاف", "محمد", "الفتح", "الحجرات",
        "ق", "الذاريات", "الطور", "النجم", "القمر", "الرحمن", "الواقعة",
        "الحديد", "المجادلة", "الحشر", "الممتحنة", "الصف", "الجمعة",
        "المنافقون", "التغابن", "الطلاق", "التحريم", "الملك", "القلم",
        "الحاقة", "المعارج", "نوح", "الجن", "المزمل", "المدثر", "القيامة",
        "الإنسان", "المرسلات", "النبأ", "النازعات", "عبس", "التكوير",
        "الانفطار", "المطففين", "الانشقاق", "البروج", "الطارق", "الأعلى",
        "الغاشية", "الفجر", "البلد", "الشمس", "الليل", "الضحى", "الشرح",
        "التين", "العلق", "القدر", "البينة", "الزلزلة", "العاديات",
        "القارعة", "التكاثر", "العصر", "الهمزة", "الفيل", "قريش", "الماعون",
        "الكوثر", "الكافرون", "النصر", "المسد", "الإخلاص", "الفلق", "الناس",
    )

    fun surahName(surah: Int): String = NAMES.getOrNull(surah - 1) ?: ""
}
