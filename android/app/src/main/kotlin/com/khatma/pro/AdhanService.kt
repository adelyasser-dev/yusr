package com.khatma.pro

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.util.Log

/**
 * الأذان بيتشغّل من التطبيق نفسه، مش كصوت قناة إشعار.
 *
 * ليه: صوت القناة بيتشغّل في ستريم الإشعارات، فزرار الصوت بيحرّك ستريم
 * الإشعارات ويقدر يسكّت الأذان في نصه، والقناة مش منبّه فالشاشة الكاملة
 * مابتتصرفش صح. لما التطبيق يملك التشغيل: USAGE_ALARM + wake lock + قناة
 * صامتة + fullScreenIntent، فزرار الصوت بيحرّك «المنبّه» والأذان بيكمل.
 */
object AdhanNotifications {
    /** قناة صامتة عالية الأهمية: الصوت جاي من الخدمة مش من القناة. */
    fun channelId(reciter: String) = "adhan_alarm_v2_$reciter"

    /** القنوات القديمة اللي صوتها كان ملف خام — بتتشال عشان ماتفضلش ميتة. */
    fun legacyIds() = listOf("prayer_adhan_short", "prayer_adhan_islamweb_1",
        "prayer_adhan_islamweb_2", "prayer_adhan_islamweb_3",
        "prayer_adhan_islamweb_4", "prayer_adhan_islamweb_5")

    fun ensureChannel(ctx: Context, reciter: String, label: String) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val id = channelId(reciter)
        if (nm.getNotificationChannel(id) == null) {
            val ch = NotificationChannel(id, label, NotificationManager.IMPORTANCE_HIGH)
            // الصوت بيتشغّل من الخدمة: القناة نفسها صامتة.
            ch.setSound(null, null)
            ch.enableVibration(false)
            ch.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            nm.createNotificationChannel(ch)
        }
        // القنوات القديمة بصوتها الخام: بتتشال. أندرويد بيثبّت صوت القناة
        // أول مرة، فمفيش طريقة نغيّره — لازم معرّف جديد.
        for (old in legacyIds()) {
            try {
                nm.deleteNotificationChannel(old)
            } catch (_: Exception) {
            }
        }
    }
}

/** المنبّه اللي بيصحّي الخدمة: exact alarm حقيقي، مش إشعار مجدول. */
class AdhanAlarm {
    companion object {
        const val ACTION_FIRE = "com.khatma.pro.ADHAN_FIRE"
        const val EXTRA_PRAYER = "prayer"
        const val EXTRA_TIME = "time"
        const val EXTRA_RECITER = "reciter"
        const val EXTRA_RAW = "raw"

        /** ملف صوت منزّل عند الطلب (اختياري). لو موجود، بيتشغّل بدل الـraw. */
        const val EXTRA_FILE = "file"

        /** وقت التنبيه نفسه بصيغة ISO، وسطر الورد — جايين من الدارت. */
        const val EXTRA_AT_ISO = "atIso"
        const val EXTRA_WIRD = "wird"

        /**
         * الـpayload اللي شاشة الأذان في فلاتر بتفهمه: وقت ISO + JSON قصير.
         * من غيره الإشعار بيفتح التطبيق على الرئيسية، مش شاشة الأذان.
         */
        fun payloadOf(atIso: String, prayer: String, time: String, wird: String): String? {
            if (atIso.isEmpty()) return null
            val j = org.json.JSONObject()
            j.put("n", prayer)
            j.put("t", time)
            j.put("w", wird)
            return "$atIso|$j"
        }

        private fun pi(ctx: Context, id: Int, prayer: String, time: String,
                       reciter: String, raw: String, atIso: String,
                       wird: String, file: String = ""): PendingIntent {
            val i = Intent(ctx, AdhanReceiver::class.java).apply {
                action = ACTION_FIRE
                putExtra(EXTRA_PRAYER, prayer)
                putExtra(EXTRA_TIME, time)
                putExtra(EXTRA_RECITER, reciter)
                putExtra(EXTRA_RAW, raw)
                putExtra(EXTRA_FILE, file)
                putExtra(EXTRA_AT_ISO, atIso)
                putExtra(EXTRA_WIRD, wird)
                // الـdata بتحمل رقم الخانة: هوية الـPendingIntent تبقى ثابتة
                // بين الجدولة والإلغاء. قبل كده الإلغاء كان بيبني data تانية
                // (من غير اسم الصلاة) فمطابقش، وكان بيطلع من غير أثر.
                data = Uri.parse("khatma://adhan/$id")
            }
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M)
                    PendingIntent.FLAG_IMMUTABLE else 0)
            return PendingIntent.getBroadcast(ctx, id, i, flags)
        }

        fun arm(ctx: Context, id: Int, atMillis: Long, prayer: String,
                time: String, reciter: String, raw: String,
                atIso: String = "", wird: String = "", file: String = "") {
            val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val p = pi(ctx, id, prayer, time, reciter, raw, atIso, wird, file)
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !am.canScheduleExactAlarms()) {
                    // بدون صلاحية المنبهات الدقيقة: بنستخدم نافذة تقريبية
                    // بدل ما التنبيه يضيع خالص.
                    am.setWindow(AlarmManager.RTC_WAKEUP, atMillis, 60_000L, p)
                } else {
                    am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, atMillis, p)
                }
            } catch (_: SecurityException) {
                am.setWindow(AlarmManager.RTC_WAKEUP, atMillis, 60_000L, p)
            }
        }

        fun cancel(ctx: Context, id: Int, prayer: String, time: String,
                   reciter: String, raw: String, file: String = "") {
            val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            am.cancel(pi(ctx, id, prayer, time, reciter, raw, "", "", file))
        }
    }
}

class AdhanReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action != AdhanAlarm.ACTION_FIRE) return
        val svc = Intent(context, AdhanService::class.java).apply {
            action = AdhanService.ACTION_START
            putExtra(AdhanAlarm.EXTRA_PRAYER, intent.getStringExtra(AdhanAlarm.EXTRA_PRAYER))
            putExtra(AdhanAlarm.EXTRA_TIME, intent.getStringExtra(AdhanAlarm.EXTRA_TIME))
            putExtra(AdhanAlarm.EXTRA_RECITER, intent.getStringExtra(AdhanAlarm.EXTRA_RECITER))
            putExtra(AdhanAlarm.EXTRA_RAW, intent.getStringExtra(AdhanAlarm.EXTRA_RAW))
            putExtra(AdhanAlarm.EXTRA_FILE, intent.getStringExtra(AdhanAlarm.EXTRA_FILE))
            putExtra(AdhanAlarm.EXTRA_AT_ISO, intent.getStringExtra(AdhanAlarm.EXTRA_AT_ISO))
            putExtra(AdhanAlarm.EXTRA_WIRD, intent.getStringExtra(AdhanAlarm.EXTRA_WIRD))
        }
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(svc)
            } else {
                context.startService(svc)
            }
        } catch (e: Exception) {
            // أندرويد ١٢+ بيمنع بدء خدمة من الخلفية في حالات معيّنة؛ في
            // الحالة دي بنوري إشعار عادي بدل ما الصلاة تعدّي في السكات.
            Log.w("AdhanReceiver", "startForegroundService refused", e)
            AdhanNotifications.ensureChannel(context, "fallback", "الأذان")
        }
    }
}

class AdhanService : Service() {
    companion object {
        const val ACTION_START = "com.khatma.pro.ADHAN_START"
        const val ACTION_STOP = "com.khatma.pro.ADHAN_STOP"
        private const val NOTIF_ID = 7401
        private const val WAKE_TAG = "khatma:adhan"
    }

    private var player: MediaPlayer? = null
    private var wake: PowerManager.WakeLock? = null
    private var focus: AudioFocusRequest? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                stopPlayback()
                return START_NOT_STICKY
            }
        }
        val prayer = intent?.getStringExtra(AdhanAlarm.EXTRA_PRAYER) ?: "الصلاة"
        val time = intent?.getStringExtra(AdhanAlarm.EXTRA_TIME) ?: ""
        val reciter = intent?.getStringExtra(AdhanAlarm.EXTRA_RECITER) ?: "default"
        val raw = intent?.getStringExtra(AdhanAlarm.EXTRA_RAW) ?: "adhan_short"
        val file = intent?.getStringExtra(AdhanAlarm.EXTRA_FILE) ?: ""
        val atIso = intent?.getStringExtra(AdhanAlarm.EXTRA_AT_ISO) ?: ""
        val wird = intent?.getStringExtra(AdhanAlarm.EXTRA_WIRD) ?: ""
        startPlayback(prayer, time, reciter, raw, atIso, wird, file)
        return START_NOT_STICKY
    }

    private fun startPlayback(prayer: String, time: String, reciter: String,
                              raw: String, atIso: String, wird: String,
                              file: String = "") {
        AdhanNotifications.ensureChannel(this, reciter, "الأذان — $prayer")
        // لو المنبّه اتظبط بنسخة قديمة (من غير atIso) لسه هيضرب بعد التحديث،
        // بنستخدم وقت الضرب نفسه. أحسن من إن الشاشة تفتح على الرئيسية.
        val iso = if (atIso.isNotEmpty()) atIso else {
            java.text.SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ssZ", java.util.Locale.US)
                .format(java.util.Date())
        }
        val payload = AdhanAlarm.payloadOf(iso, prayer, time, wird)
        // لازم startForeground في أول ٥ ثواني وإلا النظام بيقتل الخدمة.
        startForegroundCompat(buildNotification(prayer, time, reciter, payload))

        // الشاشة الكاملة من نية الإشعار بتتحوّل لهيدز-أب لما التليفون مفتوح.
        // مع إذن «العرض فوق التطبيقات» التطبيق مستثنى من قيود بدء الأنشطة
        // من الخلفية، فبنفتح شاشتنا بنفسنا فوق أي تطبيق. من غير الإذن،
        // الإشعار بنية الشاشة الكاملة بيفضل زي ما هو (fallback).
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && canDrawOverlays()) {
            try {
                val over = Intent(this, MainActivity::class.java).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP)
                    putExtra("prayer", prayer)
                    putExtra("adhanOverlay", true)
                    if (payload != null) putExtra(MainActivity.EXTRA_ALARM, payload)
                }
                startActivity(over)
            } catch (e: Exception) {
                Log.w("AdhanService", "overlay launch failed", e)
            }
        }

        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        wake = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, WAKE_TAG).apply {
            setReferenceCounted(false)
            acquire(15 * 60 * 1000L)
        }

        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ALARM)
                .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                .build()
            val req = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                .setAudioAttributes(attrs)
                .setOnAudioFocusChangeListener { }
                .build()
            focus = req
            am.requestAudioFocus(req)
        } else {
            @Suppress("DEPRECATION")
            am.requestAudioFocus(null, AudioManager.STREAM_ALARM,
                AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
        }

        // صوت منزّل عند الطلب: بنشغّله من الملف. لو الملف اتشال أو مش موجود
        // (المستخدم حذفه)، بنرجع للصوت المدمج بدل ما الأذان يطلع ساكت.
        val localFile = file.takeIf { it.isNotEmpty() && java.io.File(it).isFile }
        val resId = resources.getIdentifier(raw, "raw", packageName)
        if (localFile == null && resId == 0) {
            stopPlayback()
            return
        }
        try {
            player = MediaPlayer().apply {
                val attrs = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build()
                setAudioAttributes(attrs)
                setWakeMode(this@AdhanService, PowerManager.PARTIAL_WAKE_LOCK)
                setOnCompletionListener { stopPlayback() }
                setOnErrorListener { _, _, _ ->
                    stopPlayback()
                    true
                }
                if (localFile != null) {
                    setDataSource(localFile)
                } else {
                    resources.openRawResourceFd(resId).use { fd ->
                        setDataSource(fd.fileDescriptor, fd.startOffset, fd.length)
                    }
                }
                prepare()
                start()
            }
        } catch (e: Exception) {
            Log.w("AdhanService", "playback failed", e)
            stopPlayback()
        }
    }

    private fun buildNotification(prayer: String, time: String, reciter: String,
                                  payload: String?): Notification {
        val open = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("prayer", prayer)
            if (payload != null) putExtra(MainActivity.EXTRA_ALARM, payload)
        }
        val fullFlags = PendingIntent.FLAG_UPDATE_CURRENT or
            (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M)
                PendingIntent.FLAG_IMMUTABLE else 0)
        val full = PendingIntent.getActivity(this, 0, open, fullFlags)

        val stop = Intent(this, AdhanService::class.java).apply {
            action = ACTION_STOP
        }
        val stopPi = PendingIntent.getService(this, 1, stop, fullFlags)

        val b = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, AdhanNotifications.channelId(reciter))
        } else {
            // قبل أندرويد ٨ مفيش قنوات خالص: الأهمية والصوت بيتحددوا على
            // الإشعار نفسه. صامت، لأن الصوت جاي من الخدمة على ستريم المنبّه.
            @Suppress("DEPRECATION")
            Notification.Builder(this)
                .setPriority(Notification.PRIORITY_MAX)
                .setSound(null)
                .setDefaults(0)
                .setOngoing(true)
        }

        b.setContentTitle("$prayer — $time")
            .setContentText("الأذان شغّال. دوس توقف لو مش عايز تسمعه.")
            .setSmallIcon(R.drawable.ic_prayer_moon)
            .setContentIntent(full)
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setAutoCancel(false)
            .setOnlyAlertOnce(true)
            // addAction(int, …) بيشتغل من ٢١ لآخر إصدار؛ باني الـAction
            // بـIcon موجود من ٢٣ بس.
            .addAction(0, "إيقاف", stopPi)

        // الشاشة الكاملة: بتفتح لما التليفون مقفول أو الشاشة مطفية. لو
        // مفتوح، أندرويد بيوري هيدز-أب بدل ما يفتحها — وده سلوك النظام.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
            !canUseFullScreen()) {
            // الإذن مقفول: مابنحطّش نية مش هتشتغل، والواجهة بتوري مكانها.
            Log.i("AdhanService", "full-screen intent permission not granted")
        } else {
            b.setFullScreenIntent(full, true)
        }

        return b.build()
    }

    private fun canDrawOverlays(): Boolean =
        try {
            android.provider.Settings.canDrawOverlays(this)
        } catch (_: Exception) {
            false
        }

    private fun canUseFullScreen(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) return true
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        return nm.canUseFullScreenIntent()
    }

    private fun startForegroundCompat(n: Notification) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(NOTIF_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
        } else {
            startForeground(NOTIF_ID, n)
        }
    }

    private fun stopPlayback() {
        try {
            player?.stop()
        } catch (_: Exception) {
        }
        try {
            player?.release()
        } catch (_: Exception) {
        }
        player = null
        try {
            wake?.release()
        } catch (_: Exception) {
        }
        wake = null
        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focus?.let { am.abandonAudioFocusRequest(it) }
        } else {
            @Suppress("DEPRECATION")
            am.abandonAudioFocus(null)
        }
        focus = null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION") stopForeground(true)
        }
        stopSelf()
    }

    override fun onDestroy() {
        stopPlayback()
        super.onDestroy()
    }
}
