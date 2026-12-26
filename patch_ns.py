import re, sys

p = 'lib/shared/services/notification_service.dart'
s = open(p).read()

def rep(old, new, count=1):
    global s
    assert old in s, 'NOT FOUND: ' + old[:90]
    s = s.replace(old, new, count)

# ── 1) sound state + options, right after the id constants ───────────────────
rep("""  static const int _prayerSlots     = 21;
""",
"""  static const int _prayerSlots     = 21;

  // ── الأصوات ────────────────────────────────────────────────────────────────
  static const String _prefAdhan   = 'adhan_sound';
  static const String _prefNotif   = 'notif_sound';

  /// نغمة التنبيهات اللي مش أذان: مولّدة جوّه التطبيق، مفيش طرف تالت.
  static const String chimeRawName = 'notif_chime';

  /// التسجيلات المتاحة لصوت الأذان. كل واحد له قناة إشعار لوحده، لأن أندرويد
  /// بيثبّت صوت القناة أول مرة تتعمل، ومابيقبلش تغييره بعد كده.
  static const List<AdhanOption> adhanOptions = [
    AdhanOption(key: 'beautiful', label: 'Adam-synagda', rawName: 'adhan_beautiful'),
    AdhanOption(key: 'aishatu',   label: 'Aishatu98',    rawName: 'adhan_aishatu'),
    AdhanOption(key: 'tunisia',   label: 'B9.',          rawName: 'adhan_tunisia'),
  ];

  static String _adhanKey = 'beautiful';
  static String _notifKey = 'chime';

  static String get adhanKey => _adhanKey;
  static String get notifKey => _notifKey;

  static AdhanOption get currentAdhan => adhanOptions.firstWhere(
        (o) => o.key == _adhanKey,
        orElse: () => adhanOptions.first,
      );

  /// صوت الأذان المختار، أو null لو الجهاز هيستخدم صوته الافتراضي.
  static String? get _notifSoundRaw => _notifKey == 'chime' ? chimeRawName : null;

  static Future<void> loadSoundPrefs() async {
    try {
      final p = await SharedPreferences.getInstance();
      _adhanKey = p.getString(_prefAdhan) ?? _adhanKey;
      _notifKey = p.getString(_prefNotif) ?? _notifKey;
    } catch (_) {}
    if (!adhanOptions.any((o) => o.key == _adhanKey)) {
      _adhanKey = adhanOptions.first.key;
    }
    if (_notifKey != 'chime' && _notifKey != 'system') _notifKey = 'chime';
  }
""")

# ── 2) init loads the sound prefs ────────────────────────────────────────────
rep("""      _initialized = true;
    } catch (_) {
      _disabled = true;
    }""",
"""      _initialized = true;
      await loadSoundPrefs();
    } catch (_) {
      _disabled = true;
    }""")

# ── 3) prayer scheduling on the chosen recording's channel ───────────────────
rep("""        channelId: 'prayer_times',
        channelName: 'مواقيت الصلاة',
        adhanSound: true,""",
"""        channelId: currentAdhan.channelId,
        channelName: currentAdhan.channelName,
        soundRaw: currentAdhan.rawName,""")

# ── 4) non-prayer notifications carry the app chime ──────────────────────────
rep("""        _details(channelId: 'update_available', channelName: 'تحديث التطبيق'),""",
"""        _details(
          channelId: 'update_available',
          channelName: 'تحديث التطبيق',
          soundRaw: _notifSoundRaw,
        ),""")

rep("""      _details(channelId: 'target_alert', channelName: 'تنبيه الهدف'),""",
"""      _details(
        channelId: 'target_alert',
        channelName: 'تنبيه الهدف',
        soundRaw: _notifSoundRaw,
      ),""")

rep("""      _details(channelId: 'completion', channelName: 'إتمام الختمة'),""",
"""      _details(
        channelId: 'completion',
        channelName: 'إتمام الختمة',
        soundRaw: _notifSoundRaw,
      ),""")

# ── 5) _zonedSafe signature ──────────────────────────────────────────────────
rep("""    bool repeatDaily = false,
    bool adhanSound = false,
    String? payload,
  }) async {
    if (_disabled) return;
    final details = _details(
        channelId: channelId, channelName: channelName, adhanSound: adhanSound);""",
"""    bool repeatDaily = false,
    String? soundRaw,
    String? payload,
  }) async {
    if (_disabled) return;
    final details = _details(
        channelId: channelId, channelName: channelName, soundRaw: soundRaw);""")

# ── 6) daily reminder + plan reminders use the app chime ─────────────────────
s = s.replace("""      when: sched,
      channelId: 'daily_reminder',
      channelName: 'التذكير اليومي',
      repeatDaily: true,
    );""",
"""      when: sched,
      channelId: 'daily_reminder',
      channelName: 'التذكير اليومي',
      soundRaw: _notifSoundRaw,
      repeatDaily: true,
    );""", 1)

rep("""        when: sched,
        channelId: 'daily_reminder',
        channelName: 'التذكير اليومي',
        payload: sched.toIso8601String(),""",
"""        when: sched,
        channelId: 'daily_reminder',
        channelName: 'التذكير اليومي',
        soundRaw: _notifSoundRaw,
        payload: sched.toIso8601String(),""")

# ── 7) _details signature + sound ────────────────────────────────────────────
rep("""  static NotificationDetails _details({
    required String channelId,
    required String channelName,
    bool adhanSound = false,
  }) =>""",
"""  static NotificationDetails _details({
    required String channelId,
    required String channelName,
    String? soundRaw,
  }) =>""")

rep("""          sound: adhanSound
              ? const RawResourceAndroidNotificationSound('adhan_short')
              : null,""",
"""          sound: soundRaw == null
              ? null
              : RawResourceAndroidNotificationSound(soundRaw),""")

# ── 8) test notification follows the chosen recording ────────────────────────
rep("""        _details(
          channelId: 'prayer_times',
          channelName: 'مواقيت الصلاة',
          adhanSound: true,
        ),""",
"""        _details(
          channelId: currentAdhan.channelId,
          channelName: currentAdhan.channelName,
          soundRaw: currentAdhan.rawName,
        ),""")

# ── 9) new public API: pick the adhan, pick the other sound, preview both ────
rep("""  static Future<void> cancelAll() async {""",
"""  // ── اختيار الأصوات ─────────────────────────────────────────────────────────

  /// بيغيّر صوت الأذان. القناة القديمة بتتمسح عشان مايفضلش في إعدادات
  /// التليفون قناتين للصلاة، والقناة الجديدة بتتعمل بأول إشعار بيتجدول عليها.
  static Future<void> setAdhanSound(String key) async {
    await init();
    if (!adhanOptions.any((o) => o.key == key)) return;
    _adhanKey = key;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_prefAdhan, key);
    } catch (_) {}
    if (_disabled) return;
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    for (final o in adhanOptions) {
      if (o.key == key) continue;
      try {
        await android?.deleteNotificationChannel(o.channelId);
      } catch (_) {}
    }
    // القناة القديمة اللي كان صوتها المقتطع القصير.
    try {
      await android?.deleteNotificationChannel('prayer_times');
    } catch (_) {}
  }

  /// بيغيّر صوت التنبيهات اللي مش أذان. القنوات بتتمسح وتتعمل من جديد،
  /// لأن صوتها مش بيتغيّر وهي موجودة.
  static Future<void> setNotifSound(String key) async {
    await init();
    if (key != 'chime' && key != 'system') return;
    _notifKey = key;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_prefNotif, key);
    } catch (_) {}
    if (_disabled) return;
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    for (final id in const [
      'daily_reminder',
      'update_available',
      'target_alert',
      'completion',
    ]) {
      try {
        await android?.deleteNotificationChannel(id);
      } catch (_) {}
    }
  }

  /// سماع تسجيل قبل اختياره: بنبعت إشعار حقيقي على قناته، فاللي بيسمعه
  /// هو بالظبط اللي هيسمعه في وقته — مش معاينة من مسار تاني.
  static Future<bool> previewAdhan(AdhanOption option) async {
    await init();
    if (_disabled) return false;
    try {
      await _plugin.show(
        9010,
        'صوت الأذان',
        option.label,
        _details(
          channelId: option.channelId,
          channelName: option.channelName,
          soundRaw: option.rawName,
        ),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> previewNotifSound() async {
    await init();
    if (_disabled) return false;
    try {
      await _plugin.show(
        9011,
        'صوت باقي التنبيهات',
        _notifKey == 'chime' ? 'نغمة التطبيق' : 'نغمة النظام',
        _details(
          channelId: 'notif_preview',
          channelName: 'معاينة صوت التنبيهات',
          soundRaw: _notifSoundRaw,
        ),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> cancelAll() async {""")

# ── 10) the option type at the end of the file ───────────────────────────────
s = s.rstrip() + """

/// تسجيل أذان واحد: مفتاحه، اسم الأداء اللي بيتكتب في الحقوق وفي القائمة،
/// واسم الملف في res/raw، وقناة الإشعار اللي صوته مربوط بيها.
class AdhanOption {
  final String key;
  final String label;
  final String rawName;
  const AdhanOption({
    required this.key,
    required this.label,
    required this.rawName,
  });

  String get channelId => 'prayer_adhan_$key';
  String get channelName => 'مواقيت الصلاة — $label';
}
"""

open(p, 'w').write(s)
print('notification_service.dart rewritten:', len(s), 'bytes')
