package com.khatma.pro

import android.Manifest
import android.app.AlarmManager
import android.app.KeyguardManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.Settings
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val WIDGET_CHANNEL = "com.khatma.pro/widget"
    private val LAUNCH_CHANNEL = "com.khatma.pro/launch"
    private val DEVICE_CHANNEL = "com.khatma.pro/device"
    private val TASMEE_CHANNEL = "com.khatma.pro/tasmee"
    private val HAPTICS_CHANNEL = "com.khatma.pro/haptics"

    private var launchChannel: MethodChannel? = null

    /// نتيجة طلب إذن الميكروفون: بنرد على دارت لما المستخدم يختار.
    private var pendingMicResult: MethodChannel.Result? = null

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        if (requestCode == REQ_MIC) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingMicResult?.success(granted)
            pendingMicResult = null
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WIDGET_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "updateWidget") {
                    refreshWidgets()
                    result.success(null)
                } else if (call.method == "updatePrayerWidgets") {
                    PrayerWidgetData.refreshAll(this)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }

        // حالة الجهاز اللي بتقرر لو التنبيه هيوصل ولا لأ. كلها من النظام
        // نفسه، مش من إعدادات التطبيق.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, DEVICE_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "snapshot" -> result.success(snapshot())
                    "openNotificationSettings" -> {
                        openSettings(ACTION_APP_NOTIFICATION_SETTINGS)
                        result.success(null)
                    }
                    "openOverlaySettings" -> {
                        // إعدادات «العرض فوق التطبيقات» ليَسِر نفسه.
                        try {
                            startActivity(Intent(
                                android.provider.Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                android.net.Uri.parse("package:$packageName")
                            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                        } catch (_: Exception) {
                        }
                        result.success(null)
                    }
                    "openExactAlarmSettings" -> {
                        openSettings(ACTION_REQUEST_SCHEDULE_EXACT_ALARM)
                        result.success(null)
                    }
                    "openBatterySettings" -> {
                        openSettings(ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                        result.success(null)
                    }
                    "openAdhanChannelSettings" -> {
                        openAdhanChannelSettings()
                        result.success(null)
                    }
                    "openDoNotDisturbSettings" -> {
                        openDoNotDisturbSettings()
                        result.success(null)
                    }
                    "ensureAlarmChannels" -> {
                        ensureAlarmChannels()
                        result.success(alarmPolicyGranted())
                    }
                    "alarmPolicyGranted" -> result.success(alarmPolicyGranted())
                    "openAlarmPolicySettings" -> {
                        openAlarmPolicySettings()
                        result.success(null)
                    }
                    "lockWidgetSupport" -> result.success(lockWidgetSupport())
                    "openFullScreenIntentSettings" -> {
                        openSettings(ACTION_FULL_SCREEN_INTENT_SETTINGS)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        // التسميع: تسجيل التلاوة على الجهاز، والإذن بيتطلب من هنا.
        // الأذان: المواعيد بتيجي من الدارت كـexact alarms، والخدمة بتشغّل
        // الصوت بنفسها على ستريم المنبّه.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "khatma/adhan")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "arm" -> {
                            val id = call.argument<Int>("id") ?: 0
                            val at = call.argument<Number>("atMillis")?.toLong() ?: 0L
                            val prayer = call.argument<String>("prayer") ?: ""
                            val time = call.argument<String>("time") ?: ""
                            val reciter = call.argument<String>("reciter") ?: "default"
                            val raw = call.argument<String>("raw") ?: "adhan_short"
                            val atIso = call.argument<String>("atIso") ?: ""
                            val wird = call.argument<String>("wird") ?: ""
                            val file = call.argument<String>("file") ?: ""
                            AdhanNotifications.ensureChannel(
                                this, reciter, "الأذان — $prayer")
                            AdhanAlarm.arm(this, id, at, prayer, time, reciter, raw,
                                atIso, wird, file)
                            result.success(true)
                        }
                        "stop" -> {
                            // وقف الأذان الشغّال (من شاشة الأذان أو زرار الإيقاف).
                            startService(Intent(this, AdhanService::class.java).apply {
                                action = AdhanService.ACTION_STOP
                            })
                            result.success(true)
                        }
                        "cancelAll" -> {
                            // الخانات المحجوزة في الدارت 9000..9099.
                            for (i in 9000..9099) {
                                AdhanAlarm.cancel(this, i, "", "", "", "")
                            }
                            result.success(true)
                        }
                        "stop" -> {
                            startService(Intent(this, AdhanService::class.java).apply {
                                action = AdhanService.ACTION_STOP
                            })
                            result.success(true)
                        }
                        "grants" -> result.success(mapOf(
                            "notifications" to notificationsAllowed(),
                            "fullScreen" to fullScreenAllowed(),
                            "exactAlarms" to exactAlarmsAllowed(),
                            "batteryUnrestricted" to batteryIsUnrestricted()
                        ))
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("adhan", e.message, null)
                }
            }

        TasmeeLive(this).attach(flutterEngine.dartExecutor.binaryMessenger)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, HAPTICS_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "buzz") {
                    val ms = (call.argument<Int>("ms") ?: 40).toLong()
                    val amplitude = call.argument<Int>("amplitude") ?: 0
                    result.success(TasmeeHaptics.buzz(this, ms, amplitude))
                } else {
                    result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, TASMEE_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasPermission" -> result.success(TasmeeRecorder.hasPermission(this))
                    "requestPermission" -> {
                        if (TasmeeRecorder.hasPermission(this)) {
                            result.success(true)
                        } else {
                            pendingMicResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.RECORD_AUDIO),
                                REQ_MIC
                            )
                        }
                    }
                    "start" -> result.success(
                        TasmeeRecorder.start(this, call.argument<String>("id") ?: "")
                    )
                    "stop" -> result.success(TasmeeRecorder.stop())
                    "cancel" -> {
                        TasmeeRecorder.cancel()
                        result.success(null)
                    }
                    "delete" -> result.success(
                        TasmeeRecorder.delete(call.argument<String>("path") ?: "")
                    )
                    else -> result.notImplemented()
                }
            }

        // الودجت بيبعت معناها هنا: افتح المصحف على آخر صفحة، أو افتح تسجيل الورد.
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LAUNCH_CHANNEL)
        launchChannel = channel
        channel.setMethodCallHandler { call, result ->
            if (call.method == "getLaunchAction") {
                val action = readAction(intent)
                // بنقراه مرة واحدة، عشان إعادة بناء الواجهة ما تفتحش الشاشة تاني.
                intent.removeExtra(EXTRA_ACTION)
                result.success(action)
            } else if (call.method == "getLaunchAlarm") {
                // الأذان فتح التطبيق (شاشة كاملة أو دوسة على الإشعار):
                // بنسلّم الـpayload مرة واحدة عشان الشاشة تفتح على الأذان.
                // ومعاه مفاتيح الـextras اللي وصلت فعلًا: من غيرها مش بنعرف
                // إذا الـactivity اتفتحت من الإشعار ولا من الأيقونة.
                val payload = intent?.getStringExtra(EXTRA_ALARM)
                val extras = intent?.extras?.keySet()?.joinToString(",") ?: ""
                val m = HashMap<String, Any?>()
                m["payload"] = payload
                m["extras"] = extras
                m["overlay"] = intent?.getBooleanExtra("adhanOverlay", false) ?: false
                m["action"] = intent?.action ?: ""
                intent?.removeExtra(EXTRA_ALARM)
                result.success(m)
            } else {
                result.notImplemented()
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        showOverLockScreenIfLocked()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        showOverLockScreenIfLocked()
        // الأذان أولًا: التطبيق مفتوح وأذان جديد وصل، فالشاشة تفتح على طول.
        val alarmPayload = intent.getStringExtra(EXTRA_ALARM)
        val channel = launchChannel
        if (alarmPayload != null && channel != null) {
            intent.removeExtra(EXTRA_ALARM)
            channel.invokeMethod("launchAlarm", alarmPayload)
        }
        val action = readAction(intent) ?: return
        intent.removeExtra(EXTRA_ACTION)
        // التطبيق شغّال بالفعل: بلّغه، ولو لسه ما سمعش، الـ intent بيفضل
        // مخزّن ويتقرا أول ما الواجهة تجهز.
        launchChannel?.invokeMethod("launchAction", action)
    }

    private fun readAction(intent: Intent?): Map<String, Any>? {
        val action = intent?.getStringExtra(EXTRA_ACTION) ?: return null
        if (action != ACTION_READ && action != ACTION_ADD) return null
        val page = intent.getIntExtra(EXTRA_PAGE, 0)
        return mapOf("action" to action, "page" to page)
    }

    /**
     * إيه اللي الجهاز ده بيدعمه فعلًا بخصوص ودجت على شاشة القفل؟
     *
     * مفيش API بيرد على السؤال، فالقرار من الإصدار والمصنّع:
     * - "native": الميزة نزلت لتطبيقات كل المطورين في أندرويد ١٦ QPR2 (API 36)
     *   على بيكسل وAOSP، فأي لانشر بيعرض ودجتات شاشة القفل هيلاقي ودجتنا.
     * - "goodlock": سامسونج شاشة القفل عندها بتاعة تطبيقاتها بس (Brief widgets)،
     *   لكن تطبيق Good Lock بموديول LockStar بيسمح بأي ودجت من أي تطبيق على
     *   شاشة القفل والـAOD. فالمسار موجود على سامسونج من One UI 5.
     * - "none": شاومي مفيهاش الميزة أصلًا، وأندرويد ١٤ وما قبله مفيهوش
     *   widget host لشاشة القفل — يعني إعلان keyguard لوحده مش كفاية.
     */
    private fun lockWidgetSupport(): String {
        val maker = Build.MANUFACTURER.lowercase(java.util.Locale.ROOT)
        val xiaomiFamily = maker in setOf("xiaomi", "redmi", "poco")
        if (maker == "samsung" && Build.VERSION.SDK_INT >= 33) return "goodlock"
        if (Build.VERSION.SDK_INT >= 36 && !xiaomiFamily) return "native"
        return "none"
    }

    /// هل التطبيق مسموح له يتجاوز «عدم الإزعاج»؟
    ///
    /// ده إذن مستقل (ACCESS_NOTIFICATION_POLICY) المستخدم بيديه من شاشة
    /// النظام. من غيره، قناة المنبه بتفضل شغالة على ستريم المنبه بس،
    /// و«عدم الإزعاج» ممكن يسكتها.
    private fun alarmPolicyGranted(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return false
        return try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.isNotificationPolicyAccessGranted
        } catch (_: Exception) {
            false
        }
    }

    private fun openAlarmPolicySettings() {
        try {
            startActivity(
                Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
        } catch (_: Exception) {
            openSettings(ACTION_APP_NOTIFICATION_SETTINGS)
        }
    }

    /// قنوات التذكيرات اللي لازم تسمع والتليفون صامت.
    ///
    /// القناة بتتعمل هنا — مش من البلاجن — لأن `setBypassDnd` مش مكشوف في
    /// البلاجن، ولأن أندرويد بيثبّت وصف القناة أول مرة تتعمل ومابيغيّرهوش
    /// بعد كده: لو البلاجن عملها الأول، الوصف ده كان هيضيع.
    ///
    /// USAGE_ALARM = الصوت بيروح على ستريم المنبه، وستريم المنبه مش بيتأثر
    /// بزرار الصامت على أندرويد ستوك.
    private fun ensureAlarmChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val bypass = alarmPolicyGranted()

            // قناتين قديمين (1.12.0–1.12.3) صوتهم كان منبه النظام: بنمسحهم
            // عشان إعدادات التليفون ماتفضلش بقناة ميتة بصوت غلط.
            for (stale in listOf("salawat_alarm_v1", "dhikr_alarm_v1")) {
                try {
                    nm.deleteNotificationChannel(stale)
                } catch (_: Exception) {
                }
            }

            // قناة لكل تسجيل، وصوتها الملف نفسه من res/raw — نفس مسار
            // الأذان اللي مجرّب على نفس التليفون: الصوت بيطلع من النظام
            // والتليفون مقفول والشاشة مطفية، من غير أي شاشة.
            val clips = listOf(
                Triple("reminder_dhikr-istighfar_v1", "أستغفر الله وأتوب إليه", "reminder_astaghfirullah"),
                Triple("reminder_dhikr-tasbih_v1", "سبحان الله وبحمده", "reminder_sobhan_allah_2"),
                Triple("reminder_salawat-muhammad_v1", "اللهم صل على سيدنا محمد", "reminder_sallu_ala_muhammad")
            )
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ALARM)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            for ((id, name, raw) in clips) {
                if (nm.getNotificationChannel(id) != null) continue
                val resId = resources.getIdentifier(raw, "raw", packageName)
                if (resId == 0) continue
                val uri = Uri.parse("android.resource://$packageName/$resId")
                val ch = NotificationChannel(id, name, NotificationManager.IMPORTANCE_HIGH)
                ch.description = "تذكير بيسمع والتليفون صامت"
                ch.setSound(uri, attrs)
                ch.enableVibration(true)
                ch.setBypassDnd(bypass)
                ch.lockscreenVisibility = android.app.Notification.VISIBILITY_PUBLIC
                nm.createNotificationChannel(ch)
            }
        } catch (_: Exception) {
        }
    }


    private fun notificationsAllowed(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return true
        return checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) ==
            android.content.pm.PackageManager.PERMISSION_GRANTED
    }

    private fun exactAlarmsAllowed(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        return am.canScheduleExactAlarms()
    }

    private fun batteryIsUnrestricted(): Boolean {
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        return pm.isIgnoringBatteryOptimizations(packageName)
    }

    private fun snapshot(): Map<String, Any> {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager

        val notificationsAllowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            nm.areNotificationsEnabled()
        } else {
            true
        }
        // على ١٢+ بنسأل النظام مباشرة؛ أقل من كده مفيش صلاحية أصلاً.
        val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val exactAlarms = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            am.canScheduleExactAlarms()
        } else {
            true
        }
        val batteryOptimized = !pm.isIgnoringBatteryOptimizations(packageName)

        return mapOf(
            "notificationsAllowed" to notificationsAllowed,
            "exactAlarmsAllowed" to exactAlarms,
            "batteryOptimized" to batteryOptimized,
            "fullScreenAllowed" to fullScreenAllowed(),
            "adhanChannelMuted" to adhanChannelMuted(),
            "interruptionFilter" to interruptionFilter(),
            "alarmPolicyGranted" to alarmPolicyGranted(),
            "sdkInt" to Build.VERSION.SDK_INT,
            "micAllowed" to TasmeeRecorder.hasPermission(this),
            // مصنّع التليفون: ريلمي/شاومي/أوبو/فيفو بيسكّتوا التنبيهات
            // وأصحاب التطبيق مش عارفين ليه. بنقراه عشان التطبيق يقول.
            "manufacturer" to Build.MANUFACTURER.lowercase(),
            // «العرض فوق التطبيقات»: بيخلّي شاشة الأذان تفتح فوق أي تطبيق
            // مفتوح، مش هيدز-أب.
            "overlayAllowed" to (Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
                android.provider.Settings.canDrawOverlays(this)),
        )
    }

    /// هل النظام سامح للتطبيق يفتح شاشة كاملة فوق شاشة القفل؟
    ///
    /// على أندرويد ١٤+ ده مش مضمون: النظام بيسمح بيه لتطبيقات المكالمات
    /// والمنبهات، والمستخدم بيقدر يقفله بنفسه. تحت ١٤ مفيش قيد أصلاً،
    /// فالجاوب «أيوه» — والكذب هنا أسوأ من السؤال، لأن الشاشة بتقرر
    /// تعرض «مقفولة» ولا لأ.
    private fun fullScreenAllowed(): Boolean {
        if (Build.VERSION.SDK_INT < 34) return true
        return try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.canUseFullScreenIntent()
        } catch (_: Exception) {
            false
        }
    }

    /// قناة الأذان مكتومة من إعدادات التليفون؟
    ///
    /// النظام بيقول «الإشعارات مسموحة» والقناة نفسها سايلنت، فالتنبيه بيوصل
    /// من غير صوت ومفيش حاجة بتقول ليه. دي الحالة اللي محدش بيلاقيها لوحده.
    private fun adhanChannelMuted(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        return try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val adhan = nm.notificationChannels.filter { it.id.startsWith("prayer_adhan_") }
            adhan.isNotEmpty() && adhan.none {
                it.importance != NotificationManager.IMPORTANCE_NONE
            }
        } catch (_: Exception) {
            false
        }
    }

    /// فلتر «عدم الإزعاج» الحالي: ٠ = مفيش، ١ = الكل، ٢ = الأولويات،
    /// ٣ = المنبهات بس، ٤ = صامت. قراءته مابتطلبش أي صلاحية.
    private fun interruptionFilter(): Int {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return 0
        return try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.currentInterruptionFilter
        } catch (_: Exception) {
            -1
        }
    }

    private fun openDoNotDisturbSettings() {
        try {
            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                Intent(Settings.ACTION_ZEN_MODE_PRIORITY_SETTINGS)
            } else {
                Intent(Settings.ACTION_SETTINGS)
            }
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
        } catch (_: Exception) {
            openSettings(ACTION_APP_NOTIFICATION_SETTINGS)
        }
    }

    private fun openAdhanChannelSettings() {
        try {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
                openSettings(ACTION_APP_NOTIFICATION_SETTINGS)
                return
            }
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val ch = nm.notificationChannels.firstOrNull { it.id.startsWith("prayer_adhan_") }
            if (ch == null) {
                openSettings(ACTION_APP_NOTIFICATION_SETTINGS)
                return
            }
            startActivity(
                Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS)
                    .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                    .putExtra(Settings.EXTRA_CHANNEL_ID, ch.id)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
        } catch (_: Exception) {
            openSettings(ACTION_APP_NOTIFICATION_SETTINGS)
        }
    }

    /// تنبيه الصلاة لازم يبان فوق شاشة القفل، والشاشة المطفية تتفتح لوحدها.
    ///
    /// بنعمل ده وقت الفتح بس، ولما الجهاز يكون مقفول فعلاً — مش في المانيفست
    /// وعلى مستوى التطبيق كله، عشان فتح التطبيق العادي مايبقاش بيتخطى القفل.
    private fun showOverLockScreenIfLocked() {
        try {
            val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
            if (!km.isKeyguardLocked) return
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                setShowWhenLocked(true)
                setTurnScreenOn(true)
            } else {
                @Suppress("DEPRECATION")
                window.addFlags(
                    WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                        WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
                )
            }
        } catch (_: Exception) {
            // لو فشل، التنبيه نفسه لسه شغّال — الشاشة بس مش هتطلع فوق القفل
        }
    }

    private fun openSettings(action: String) {
        try {
            val intent = when (action) {
                ACTION_APP_NOTIFICATION_SETTINGS ->
                    Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                        .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                ACTION_REQUEST_SCHEDULE_EXACT_ALARM ->
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM)
                            .setData(Uri.parse("package:$packageName"))
                    } else {
                        Intent(Settings.ACTION_SETTINGS)
                    }
                ACTION_FULL_SCREEN_INTENT_SETTINGS ->
                    // الشاشة اللي بيسمح منها المستخدم بالشاشة الكاملة — مش
                    // إعدادات التطبيق، ومش قائمة التنبيهات.
                    if (Build.VERSION.SDK_INT >= 34) {
                        Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT)
                            .setData(Uri.parse("package:$packageName"))
                    } else {
                        Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                            .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                    }
                else -> Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
            }
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
        } catch (_: Exception) {
            try {
                startActivity(
                    Intent(Settings.ACTION_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                )
            } catch (_: Exception) {
            }
        }
    }

    private fun refreshWidgets() {
        val manager   = AppWidgetManager.getInstance(this)
        val component = ComponentName(this, KhatmaWidgetProvider::class.java)
        val ids       = manager.getAppWidgetIds(component)
        ids.forEach { id ->
            KhatmaWidgetProvider.updateWidget(this, manager, id)
        }
    }

    companion object {
        const val EXTRA_ACTION = "khatma_action"

        /** payload شاشة الأذان — نفس الشكل اللي PrayerAlarm.parse بيفهمه. */
        const val EXTRA_ALARM = "khatma_alarm"
        const val EXTRA_PAGE   = "khatma_page"
        const val ACTION_READ  = "read"
        const val ACTION_ADD   = "add"

        const val ACTION_APP_NOTIFICATION_SETTINGS = "appNotificationSettings"
        const val ACTION_REQUEST_SCHEDULE_EXACT_ALARM = "exactAlarm"
        const val ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS = "battery"
        const val ACTION_FULL_SCREEN_INTENT_SETTINGS = "fullScreen"

        /// كود طلب إذن الميكروفون في onRequestPermissionsResult.
        const val REQ_MIC = 9901
    }
}
