import 'dart:convert';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:ui' show Color;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz_data;

import 'device_state.dart';
import 'launch_service.dart';
import 'prayer_alarm.dart';
import '../../core/utils/arabic_numbers.dart';

/// الإشعارات المحلية.
///
/// ملاحظات مهمة عن اللي كان غلط قبل كده:
///  • كان في `class Color` مزيّف في آخر الملف، وده كان بيكسر أنواع dart:ui
///    في كل ملف بيعمله import للـ NotificationService.
///  • `tz.local` بيفضل UTC لو محدّدش، فالتذكير كان بيطلع بفرق ساعتين في مصر.
///  • `uiLocalNotificationDateInterpretation` مطلوب في الإصدار 17.
class NotificationService {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  /// لو الإشعارات مش متاحة على الجهاز/المنصة، بنقفل الخدمة بهدوء
  /// بدل ما التطبيق يقع.
  static bool _disabled = false;

  static const int _idDailyReminder = 1;
  static const int _idPlanBase      = 100;
  static const int _idBehindTarget  = 2;
  static const int _idCompletion    = 4;
  static const int _idUpdate        = 7;
  static const int _idPrayerBase    = 300;
  /// عدد خانات تنبيهات الصلاة المتاحة — بيتقرا في الاختبارات.
  static int get prayerSlots => _prayerSlots;

  /// سبع أيام × خمس صلوات. كان ٢١ (٣ أيام)، فأي أسبوع ما يتفتحش فيه
  /// التطبيق كانت التنبيهات بتخلص وخلاص.
  static const int _prayerSlots     = 35;

  // ── الأصوات ────────────────────────────────────────────────────────────────
  static const String _prefAdhan   = 'adhan_sound';
  /// صوت أذان الفجر لوحده. 'same' = نفس صوت باقي الصلوات.
  static const String _prefAdhanFajr = 'adhan_sound_fajr';
  /// صوت منزّل من المكتبة (مش مدمج): {id, label, path}. مفتاح لوحده لكل خانة.
  static const String _prefAdhanVoice = 'adhan_voice_v1';
  static const String _prefAdhanFajrVoice = 'adhan_voice_fajr_v1';
  static const String fajrSameKey = 'same';
  static const String _prefNotif   = 'notif_sound';

  /// مصدر التسجيلات الصوتية. بيتكتب في شاشة الحقوق زي ما هو، من غير أي
  /// كلام عن رخصة أو تحقق.
  static const String adhanSourceName = 'IslamWeb';
  static const String adhanSourceUrl = 'https://www.islamweb.net';

  /// التسجيلات المتاحة لصوت الأذان. كل واحد له قناة إشعار لوحده، لأن أندرويد
  /// بيثبّت صوت القناة أول مرة تتعمل، ومابيقبلش تغييره بعد كده.
  ///
  /// «الصوت الحالي» أول واحد ومختار افتراضيًا، عشان التحديث مايغيّرش الصوت
  /// اللي المستخدم سامعه النهارده إلا لو هو اختار بنفسه.
  static const List<AdhanOption> adhanOptions = [
    AdhanOption(
        key: 'current',
        label: 'الصوت الحالي (١٢ ثانية)',
        rawName: 'adhan_short'),
    AdhanOption(
        key: 'islamweb_1',
        label: 'أحمد جلال يحيى',
        rawName: 'adhan_islamweb_1'),
    AdhanOption(
        key: 'islamweb_2', label: 'حمزة المجالي', rawName: 'adhan_islamweb_2'),
    AdhanOption(
        key: 'islamweb_3',
        label: 'محمد رمضان سعد',
        rawName: 'adhan_islamweb_3'),
    AdhanOption(
        key: 'islamweb_4', label: 'ناصر القطامي', rawName: 'adhan_islamweb_4'),
    // الملف الخامس جاي من غير اسم مؤذن في المصدر، فبيتسمى بمصدره بدل اسم
    // مخترع. لو المصدر الأصلي وصّل، بنكتب الاسم الحقيقي هنا.
    AdhanOption(
        key: 'islamweb_5',
        label: 'تسجيل إسلام ويب ٥',
        rawName: 'adhan_islamweb_5'),
  ];

  static String _adhanKey = 'current';
  static String _adhanFajrKey = fajrSameKey;

  /// الصوت المنزّل المختار لباقي الصلوات، ولبعضها الفجر.
  static Map<String, String>? _adhanVoice;
  static Map<String, String>? _adhanFajrVoice;
  static String _notifKey = 'quran';

  static String get adhanKey => _adhanKey;
  static String get notifKey => _notifKey;

  static AdhanOption get currentAdhan {
    final v = _adhanVoice;
    if (v != null && (v['path'] ?? '').isNotEmpty) {
      return AdhanOption(
        key: 'lib_${v['id']}',
        label: v['label'] ?? v['id'] ?? 'صوت منزّل',
        rawName: 'adhan_short',
        filePath: v['path'],
        libraryId: v['id'],
      );
    }
    return adhanOptions.firstWhere(
      (o) => o.key == _adhanKey,
      orElse: () => adhanOptions.first,
    );
  }

  /// الصوت المنزّل المختار حاليًا (أو null لو المختار مدمج).
  static Map<String, String>? get adhanVoice => _adhanVoice;
  static Map<String, String>? get adhanFajrVoice => _adhanFajrVoice;

  static String get adhanFajrKey => _adhanFajrVoice != null
      ? 'lib_fajr_${_adhanFajrVoice!['id']}'
      : _adhanFajrKey;

  /// تسجيلات الإقامة. فاضية دلوقتي: مفيش أي ملف إقامة في التطبيق، والبنية
  /// جاهزة أول ما يوصل ملف — بيتحط في res/raw ويتضاف هنا بس، والشاشة
  /// بتعرض القسم لوحده أول ما اللستة تبقى فيها حاجة.
  static const List<AdhanOption> iqamaOptions = <AdhanOption>[];

  /// صوت الفجر: لو المستخدم ماختارش صوت مخصوص، بيرجع صوت باقي الصلوات.
  static AdhanOption get fajrAdhan {
    final v = _adhanFajrVoice;
    if (v != null && (v['path'] ?? '').isNotEmpty) {
      return AdhanOption(
        key: 'lib_fajr_${v['id']}',
        label: v['label'] ?? v['id'] ?? 'صوت منزّل',
        rawName: 'adhan_short',
        filePath: v['path'],
        libraryId: v['id'],
      );
    }
    if (_adhanFajrKey == fajrSameKey) return currentAdhan;
    return adhanOptions.firstWhere(
      (o) => o.key == _adhanFajrKey,
      orElse: () => currentAdhan,
    );
  }

  /// هل الصلاة دي الفجر؟ (اسم الصلاة جاي من مواقيت الصلاة.)
  static bool isFajr(String prayerName) =>
      prayerName.contains('الفجر') || prayerName.toLowerCase() == 'fajr';

  /// الصوت اللي هيشتغل لصلاة معيّنة.
  static AdhanOption soundFor(String prayerName) =>
      isFajr(prayerName) ? fajrAdhan : currentAdhan;

  /// صوت التنبيهات اللي مش أذان: مقتطع من تلاوة، من نفس مصدر الأذان.
  static const String notifRawName = 'notif_quran';
  static String? get _notifSoundRaw =>
      _notifKey == 'quran' ? notifRawName : null;

  /// إصدار قنوات التنبيه. أندرويد بيثبّت صوت القناة أول مرة تتعمل ومابيغيّرهوش
  /// بعد كده خالص، حتى لو الكود بعت صوت تاني على نفس المعرّف. عشان كده معرّف
  /// القناة فيه الصوت نفسه ومعاه رقم الإصدار ده: أي تغيير في الصوت (أو أي
  /// إصلاح محتاج قناة جديدة) بيعمل قناة جديدة بدل ما يفضل ساكت على القديمة.
  ///
  /// ده اللي حصل فعلًا: قناة التذكير القديمة اتخلقت بصوت النظام، ولما الصوت
  /// اتغيّر فضلت بصوت النظام، فالتنبيه وصل بنغمة التليفون مش بالتلاوة.
  static const int notifChannelVersion = 2;

  /// معرّف قناة التذكير لصوت معيّن. بيتغيّر مع الصوت، فمستحيل نقع في نفس
  /// المشكلة تاني لما الصوت يتغيّر في نسخة جاية.
  static String reminderChannelId(String soundKey) =>
      'reminder_v${notifChannelVersion}_$soundKey';

  static String get reminderChannel => reminderChannelId(_notifKey);

  static String previewChannelId(String soundKey) =>
      'reminder_v${notifChannelVersion}_${soundKey}_preview';

  /// معرّفات التذكيرات: خانة لكل موعد (١٠ أرقام)، وجوّه الخانة يوم لكل رقم.
  static const int _idReminderBase = 1000;

  /// تذكيرات ورد الأذكار: مساحة أرقام لوحدها، عشان إلغاء الورد مايلمسش
  /// تذكيرات الخطة ولا تنبيهات الصلاة.
  static const int _idWirdBase = 2000;
  static const int _wirdSlots = 200;
  static const int _reminderSlots  = 8;
  static const int _reminderDays   = 7;

  static Future<void> loadSoundPrefs() async {    try {
      final p = await SharedPreferences.getInstance();
      _adhanKey = p.getString(_prefAdhan) ?? _adhanKey;
      _adhanFajrKey = p.getString(_prefAdhanFajr) ?? _adhanFajrKey;
      _adhanVoice = _decodeVoice(p.getString(_prefAdhanVoice));
      _adhanFajrVoice = _decodeVoice(p.getString(_prefAdhanFajrVoice));
      _notifKey = p.getString(_prefNotif) ?? _notifKey;
    } catch (_) {}
    if (!adhanOptions.any((o) => o.key == _adhanKey)) {
      _adhanKey = adhanOptions.first.key;
    }
    if (_adhanFajrKey != fajrSameKey &&
        !adhanOptions.any((o) => o.key == _adhanFajrKey)) {
      _adhanFajrKey = fajrSameKey;
    }
    if (_notifKey != 'quran' && _notifKey != 'system') _notifKey = 'quran';
  }

  static Future<void> init() async {
    if (_initialized || _disabled) return;

    try {
      tz_data.initializeTimeZones();
      tz.setLocalLocation(await resolveLocalZone());

      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const ios = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );

      await _plugin.initialize(
        const InitializationSettings(android: android, iOS: ios),
        // دوسة على تنبيه صلاة والتطبيق شغّال أو في الخلفية: بنرفعها للتطبيق
        // عشان يفتح شاشة التنبيه. أي تنبيه تاني بيسيب التطبيق يفتح عادي.
        onDidReceiveNotificationResponse: _onTap,
      );
      _initialized = true;
      await loadSoundPrefs();
    } catch (_) {
      _disabled = true;
    }
  }

  /// المنطقة الزمنية الحقيقية للجهاز كاسم IANA (زي Africa/Cairo).
  ///
  /// كان قبل كده اسم مخترع «device» بفرق توقيت ثابت. المشكلة إن بلاجن
  /// الجدولة بيبعت الاسم ده لجافا عشان تحوّله لمنطقة، وجافا بترفض أي اسم
  /// مش موجود في قاعدة بيانات IANA (ZoneRulesException)، فكل تنبيه مجدول
  /// كان بيفشل والسبب مستخبي. دلوقتي بنسأل النظام عن الاسم الحقيقي، ولو
  /// فشل السؤال بنرجع لـ UTC (اسم صحيح موجود) بدل ما نخترع اسم.
  static Future<tz.Location> resolveLocalZone() async {
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      return tz.getLocation(info.identifier);
    } catch (_) {
      return tz.UTC;
    }
  }

  /// طلب إذن الإشعارات بس، من غير إذن التنبيه المضبوط — شاشة الأذونات
  /// بتسأل كل واحد في خطوته عشان الجملة اللي مع كل إذن تبقى مفهومة.
  static Future<bool> requestNotificationsOnly() async {
    await init();
    if (_disabled) return false;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return await android?.requestNotificationsPermission() ?? true;
    } catch (_) {
      return false;
    }
  }

  /// إذن التنبيه المضبوط بالثانية لوحده (أندرويد 12+).
  static Future<void> requestExactAlarmsOnly() async {
    await init();
    if (_disabled) return;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestExactAlarmsPermission();
    } catch (_) {}
  }

  /// طلب صلاحية الإشعارات (أندرويد 13+) — من غيرها الإشعار مش بيظهر خالص.
  static Future<bool> requestPermissions() async {
    await init();
    if (_disabled) return false;

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final granted = await android?.requestNotificationsPermission() ?? true;
    // التنبيه المضبوط بالثانية محتاج صلاحية منفصلة على أندرويد 12+
    try {
      await android?.requestExactAlarmsPermission();
    } catch (_) {
      // بعض الأجهزة بترفض — بنرجع للتنبيه غير المضبوط
    }
    return granted;
  }

  // ── التذكير اليومي ──────────────────────────────────────────────────────────

  /// جدولة تذكيرات الورد لكل المواعيد المختارة.
  ///
  /// كل موعد له خانة أرقام لوحده، وكل يوم جوه الخانة له رقم، فإضافة موعد أو
  /// شيله مش بتلخبط الأرقام بتاعة المواعيد التانية. الأول بنلغي كل حاجة، وبعدين
  /// بنبرمج من جديد — عشان مايفضلش تنبيه قديم على موعد اتشال.
  static Future<void> schedulePlanReminders({
    required List<({int hour, int minute})> times,
    required int remainingPages,
    required int dailyTarget,
    required int remainingDays,
    required String planName,
    int todayPages = 0,
    int days = _reminderDays,
  }) async {
    await init();
    if (_disabled) return;
    await cancelPlanReminders();
    await _pruneNotifChannels();

    final now = tz.TZDateTime.now(tz.local);
    final channelId = reminderChannel;
    final slotCount = times.length < _reminderSlots ? times.length : _reminderSlots;

    for (var t = 0; t < slotCount; t++) {
      for (var d = 0; d < days; d++) {
        final target = resolvePlanFireTime(now, times[t].hour, times[t].minute,
            dayOffset: d);
        if (target == null) continue;
        final sched = tz.TZDateTime.from(target, tz.local);

        final left = (remainingPages - dailyTarget * d).clamp(0, 99999);
        final daysLeft = (remainingDays - d).clamp(1, 9999);
        final needed = left == 0 ? 0 : (left / daysLeft).ceil();

        final body = planReminderBody(
          left: left,
          needed: needed,
          todayPages: d == 0 ? todayPages : 0,
          planName: planName,
        );

        await _zonedSafe(
          id: _idReminderBase + t * 10 + d,
          title: arStr('وردك في $planName'),
          body: body,
          when: sched,
          channelId: channelId,
          channelName: 'تذكير الورد',
          soundRaw: _notifSoundRaw,
          payload: sched.toIso8601String(),
        );
      }
    }
  }

  /// نص تذكير الخطة. دالة نقية عشان تتختبر من غير إشعارات حقيقية.
  ///
  /// لليوم الحالي بنطرح اللي اتقرا النهاردة، فالنص بيقول المطلوب فعلاً
  /// باقي النهاردة مش متوسط الخطة. لو خلص ورد النهاردة بيقولها صريحة.
  static String planReminderBody({
    required int left,
    required int needed,
    required int todayPages,
    required String planName,
  }) {
    if (left == 0) return arStr('أتممت $planName — تقبّل الله منك');
    final today = (needed - todayPages).clamp(0, needed);
    if (today == 0) {
      return 'خلصت ورد النهاردة — فاضل ${pagesCount(left)} في $planName';
    }
    return 'فاضل ${pagesCount(left)} في $planName — النهاردة محتاج ${pagesCount(today)}';
  }

  // ── أوقات الصلاة ────────────────────────────────────────────────────────────

  /// جدولة تنبيهات الصلوات. قناة ثابتة، وصوتها الأذان المضمّن في التطبيق.
  static Future<void> schedulePrayer({
    required List<
            ({
              String name,
              String timeLabel,
              String title,
              String body,
              DateTime at
            })>
        items,
  }) async {
    await init();
    if (_disabled) return;
    await cancelPrayerNotifications();
    // قناة واحدة بس للصلاة: اللي اتغيرت بتتمسح، وأي قناة قديمة من نسخة سابقة
    // بتتمسح كمان، عشان إعدادات التليفون ماتبقاش مليانة قنوات ميتة.
    await _pruneAdhanChannels(keep: <AdhanOption>[currentAdhan, fajrAdhan]);
    final scheduled = items.length < _prayerSlots ? items.length : _prayerSlots;
    for (var i = 0; i < scheduled; i++) {
      final it = items[i];
      // التنبيه نفسه هو اللي بيفتح الشاشة الكاملة: مش تنبيه تاني فوقه.
      // لو النظام رافض الصلاحية (أندرويد ١٤+) التنبيه بيطلع عادي زي أي وقت،
      // ومفيش أي حاجة بتفشل — الأذان بيفضل يوصله.
      final alarm = PrayerAlarm(
        name: it.name,
        timeLabel: it.timeLabel,
        wirdLine: it.body,
        at: it.at,
      );
      final sound = soundFor(it.name);
      await _zonedSafe(
        id: _idPrayerBase + i,
        title: it.title,
        body: it.body,
        when: tz.TZDateTime.from(it.at, tz.local),
        channelId: sound.channelId,
        channelName: sound.channelName,
        soundRaw: sound.rawName,
        payload: alarm.encode(),
        fullScreen: true,
      );
    }
    // التنبيهات دي بقت بتتسلّم من خدمة الكوتلن اللي بتشغّل الصوت بنفسها:
    // الإشعار هنا صامت وقناته صامتة، والصوت على ستريم المنبّه، فزرار الصوت
    // مايسكّتهوش. البندول الحقيقي هو exact alarm في AlarmManager.
    final native = await _armAdhanAlarms(items);
    if (native) {
      // الكوتلن مسؤول عن الأذان دلوقتي: بنلغي إشعارات البلاجن للصلاة عشان
      // مايبقاش فيه صوتين. لو الاستدعاء فشل، الجدولة القديمة بتكمل تحت.
      await cancelPrayerNotifications();
      await _recordAttempt('prayer(native): ${items.length} · '
          'exact=${await exactAlarmsAllowed()}');
      return;
    }
    // نتيجة الجدولة كلها في سطر واحد، بعد ما كل الطلبات اتبعتت.
    await _recordAttempt('prayer: $scheduled من ${items.length} · '
        'exact=${await exactAlarmsAllowed()}');
  }


  /// تسليم مواعيد الصلاة لخدمة الأذان في الكوتلن (exact alarms).
  /// لو القناة مش موجودة (منصة تانية)، بنكمل عادي: التنبيهات القديمة لسه
  /// مجدولة كإشعارات.
  static Future<bool> _armAdhanAlarms(
      List<({String name, String timeLabel, String title, String body, DateTime at})> items) async {
    try {
      const ch = MethodChannel('khatma/adhan');
      await ch.invokeMethod<void>('cancelAll');
      for (var i = 0; i < items.length; i++) {
        final it = items[i];
        final reciter = soundFor(it.name);
        await ch.invokeMethod<void>('arm', {
          'id': 9000 + i,
          'atMillis': it.at.millisecondsSinceEpoch,
          'prayer': it.name,
          'time': it.timeLabel,
          'reciter': reciter.key,
          'raw': reciter.rawName,
          'file': reciter.filePath ?? '',
          // وقت التنبيه ISO وسطر الورد: بيدخلوا في payload الإشعار عشان
          // الشاشة الكاملة تفتح على شاشة الأذان بنفس التفاصيل.
          'atIso': it.at.toIso8601String(),
          'wird': it.body,
        });
      }
      return true;
    } catch (_) {
      // منصة من غير الكوتلن: مفيش حاجة تتكسر، وبنرجع للجدولة القديمة.
      return false;
    }
  }

  /// إلغاء تذكيرات الخطة اليومية بس، من غير ما نلمس تنبيهات الصلاة.
  /// بيلغي كل تذكيرات الورد: الخانات الجديدة، والتنبيه الواحد القديم
  /// وتذكيرات السبعة أيام اللي كانت قبل المواعيد المتعددة.
  /// تذكيرات ورد اليوم. بيمسح القديم الأول، فمفيش تنبيه بيتكرر.
  static Future<int> scheduleWirdReminders({
    required List<({int id, String title, String body, DateTime at})> items,
  }) async {
    await init();
    if (_disabled) return 0;
    await cancelWirdReminders();
    var n = 0;
    for (final it in items) {
      await _zonedSafe(
        id: it.id,
        title: it.title,
        body: it.body,
        when: tz.TZDateTime.from(it.at, tz.local),
        channelId: 'wird_reminders',
        channelName: 'تذكيرات الورد',
        soundRaw: _notifSoundRaw,
      );
      n++;
    }
    await _recordAttempt('wird: $n');
    return n;
  }

  /// تذكير بيتكرر كل مدة (الصلاة على النبي / الذكر).
  ///
  /// بيتحجز على قناة ستريمها ستريم المنبه ([alarmStream]) عشان يسمع
  /// والتليفون صامت، و[fullScreen] بيتفعّل لتذكير الذكر عشان شاشة الذكر
  /// تفتح وتشغّل الصوت.
  static Future<void> scheduleIntervalReminder({
    required int id,
    required String title,
    required String body,
    required DateTime at,
    required String channelId,
    required String channelName,
    required String key,
    String soundRaw = '',
    String clipId = '',
    bool fullScreen = false,
  }) async {
    await init();
    if (_disabled) return;
    await _zonedSafe(
      id: id,
      title: title,
      body: body,
      when: tz.TZDateTime.from(at, tz.local),
      channelId: channelId,
      channelName: channelName,
      // صوت القناة هو تسجيل المستخدم نفسه، مش نغمة النظام: عشان يسمع
      // والتليفون مقفول والشاشة مطفية من غير ما يعتمد على فتح شاشة.
      soundRaw: soundRaw.isEmpty ? _notifSoundRaw : soundRaw,
      payload: 'interval:$key:$clipId',
      fullScreen: fullScreen,
      alarmStream: true,
    );
  }

  /// إلغاء مواعيد تذكير واحد بس (مساحة أرقامه لوحدها).
  static Future<void> cancelIntervalReminders({
    required int base,
    required int slots,
  }) async {
    if (_disabled) return;
    for (var i = 0; i < slots; i++) {
      try {
        await _plugin.cancel(base + i);
      } catch (_) {}
    }
  }

  /// إلغاء تذكيرات الورد بس.
  static Future<void> cancelWirdReminders() async {
    if (_disabled) return;
    for (var i = 0; i < _wirdSlots; i++) {
      try {
        await _plugin.cancel(_idWirdBase + i);
      } catch (_) {}
    }
  }

  static Future<void> cancelPlanReminders() async {
    if (_disabled) return;
    for (var i = 0; i < _reminderSlots * 10; i++) {
      try {
        await _plugin.cancel(_idReminderBase + i);
      } catch (_) {}
    }
    try {
      await _plugin.cancel(_idDailyReminder);
    } catch (_) {}
    for (var d = 0; d < 14; d++) {
      try {
        await _plugin.cancel(_idPlanBase + d);
      } catch (_) {}
    }
  }

  /// بيمسح قنوات التذكير القديمة اللي اتعملت بصوت تاني، عشان إعدادات
  /// التليفون ماتبقاش فيها قنوات ميتة وصوتها مش هو اللي في التطبيق.
  static Future<void> _pruneNotifChannels() async {
    if (_disabled) return;
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final keep = {reminderChannel, previewChannelId(_notifKey)};
    final stale = <String>[
      'daily_reminder',
      'notif_preview',
      for (final k in const ['quran', 'system', 'chime'])
        for (var v = 1; v <= notifChannelVersion; v++) ...[
          'reminder_v${v}_$k',
          'reminder_v${v}_${k}_preview',
        ],
    ];
    for (final id in stale) {
      if (keep.contains(id)) continue;
      try {
        await android?.deleteNotificationChannel(id);
      } catch (_) {}
    }
  }

  /// ملخص تنبيهات الصلاة المعلّقة في النظام فعليًا.
  ///
  /// النظام هو المصدر: بنقرا الطلبات المعلّقة من البلاجن نفسه، مش من ذاكرة
  /// التطبيق. الوقت بيتقرا من الـ payload اللي بنكتبه وقت الجدولة.
  static Future<({int count, String? title, DateTime? at})>
      prayerAlarmSummary() async {
    try {
      final pending = debugPending != null
          ? debugPending!()
          : (await _plugin.pendingNotificationRequests())
              .map((r) => (id: r.id, title: r.title, payload: r.payload))
              .toList();
      final mine = pending
          .where((r) => r.id >= _idPrayerBase && r.id < _idPrayerBase + _prayerSlots)
          .toList();
      DateTime? next;
      String? title;
      for (final r in mine) {
        final at = scheduledAtOf(r.payload);
        if (at == null) continue;
        if (next == null || at.isBefore(next)) {
          next = at;
          title = r.title;
        }
      }
      return (count: mine.length, title: title, at: next);
    } catch (_) {
      return (count: 0, title: null, at: null);
    }
  }

  /// إذن الإشعارات من ناحية النظام.
  static Future<bool> notificationsAllowed() async {
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android == null) return true;
      return await android.areNotificationsEnabled() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// التنبيه المضبوط بالثانية (أندرويد ١٢+).
  ///
  /// البلاجن ما بيسألش النظام عن الحالة دي، فبنسأله إحنا من القناة الأصلية.
  /// لو مش معروف، بنقول «لأ» — الافتراض المتحفظ أسلم من ادّعاء إنه شغّال.
  static Future<bool> exactAlarmsAllowed() async {
    final snap = await DeviceState.snapshot();
    final v = snap['exactAlarmsAllowed'];
    return v is bool ? v : false;
  }

  /// يطلب الإذن لو ناقص. بيرجّع الإذن الحالي بعد المحاولة.
  ///
  /// بيتندَه كل مرة التطبيق يفتح والتنبيهات مفعّلة — مش بس وقت التفعيل
  /// الأول. الإذن ممكن يتسحب من النظام، أو يبقى ناقص بعد تحديث أندرويد،
  /// وساعتها كل تنبيه بيتشال من غير ما حد يقول حاجة.
  static Future<bool> ensurePermission() async {
    await init();
    if (_disabled) return false;
    if (await notificationsAllowed()) return true;
    return await requestPermissions();
  }

  /// للاختبارات: بديل لقائمة الطلبات المعلّقة في النظام.
  @visibleForTesting
  static List<({int id, String? title, String? payload})> Function()? debugPending;

  static Future<void> cancelPrayerNotifications() async {
    if (_disabled) return;
    for (var i = 0; i < _prayerSlots; i++) {
      try {
        await _plugin.cancel(_idPrayerBase + i);
      } catch (_) {}
    }
  }

  // ── تنبيه الصلاة الواصل (الشاشة الكاملة) ─────────────────────────────────

  /// اللي التطبيق بيعمله لما تنبيه صلاة يدوس عليه.
  static void Function(PrayerAlarm alarm, int id)? _onAlarm;

  /// مستمع تذكيرات المدة (الصلاة على النبي / الذكر). البايلود بيبقى
  /// `interval:<key>`.
  static void Function(String key, String clipId)? _onIntervalReminder;
  static ({String key, String clipId})? _pendingInterval;

  /// البايلود: `interval:<key>:<clipId>` — معرّف المقطع معاه، عشان الشاشة
  /// تعرض اللي اتسمع فعلًا مش تختار واحد تاني.
  static void listenIntervalReminders(
      void Function(String key, String clipId) onFire) {
    _onIntervalReminder = onFire;
    final pending = _pendingInterval;
    if (pending == null) return;
    _pendingInterval = null;
    onFire(pending.key, pending.clipId);
  }

  /// تنبيه وصل قبل ما الشاشة تكون جاهزة (بداية التطبيق) — مايتوهش.
  static PrayerAlarm? _pendingAlarm;
  static int _pendingAlarmId = 0;

  /// التنبيه اللي فتح التطبيق من برّه، لو التطبيق كان مقفول.
  ///
  /// بيرجّع null لو التطبيق اتفتح من الأيقونة، أو لو اللي فتحه تنبيه تاني
  /// (تذكير ورد، تحديث…) — دي بتفضل تفتح التطبيق عادي زي الأول.
  static Future<({PrayerAlarm alarm, int id})?> launchAlarm() async {
    // إشعار الأذان اللي بيعمله الكوتلن بيوصل من قناته هو — بنقراه الأول
    // عشان الشاشة الكاملة تفتح على شاشة الأذان مش على الرئيسية.
    final native = await LaunchService.takeInitialAlarm();
    final nativeAlarm = PrayerAlarm.parse(native?.payload);
    if (nativeAlarm != null) return (alarm: nativeAlarm, id: 0);
    await init();
    if (_disabled) return null;
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details == null || !details.didNotificationLaunchApp) return null;
      final res = details.notificationResponse;
      final alarm = PrayerAlarm.parse(res?.payload);
      if (alarm == null || res == null) return null;
      return (alarm: alarm, id: res.id ?? 0);
    } catch (_) {
      return null;
    }
  }

  /// تسجيل مستمع الشاشة. لو تنبيه كان مستني، بيتسلّم هنا مرة واحدة.
  /// وقف صوت الأذان اللي شغّالة خدمة الكوتلن (الشاشة الكاملة أو زرار الإيقاف).
  static Future<void> stopNativeAdhan() async {
    try {
      await const MethodChannel('khatma/adhan').invokeMethod<void>('stop');
    } catch (_) {
      // منصة من غير الكوتلن: مفيش حاجة تتكسر.
    }
  }

  static void listenAlarms(void Function(PrayerAlarm alarm, int id) onAlarm) {
    _onAlarm = onAlarm;
    final pending = _pendingAlarm;
    if (pending == null) return;
    final id = _pendingAlarmId;
    _pendingAlarm = null;
    _pendingAlarmId = 0;
    onAlarm(pending, id);
  }

  static void _onTap(NotificationResponse response) {
    final payload = response.payload;
    if (payload != null && payload.startsWith('interval:')) {
      final rest = payload.substring('interval:'.length);
      final parts = rest.split(':');
      final key = parts.first;
      final clipId = parts.length > 1 ? parts[1] : '';
      final listener = _onIntervalReminder;
      if (listener == null) {
        _pendingInterval = (key: key, clipId: clipId);
      } else {
        listener(key, clipId);
      }
      return;
    }
    if (response.payload == payloadKhatmaDone) {
      // زرار «ابدأ ختمة جديدة» أو دوسة على التنبيه نفسه.
      _onStartNextKhatma?.call();
      return;
    }
    final alarm = PrayerAlarm.parse(response.payload);
    if (alarm == null) return;
    final id = response.id ?? 0;
    final listener = _onAlarm;
    if (listener == null) {
      _pendingAlarm = alarm;
      _pendingAlarmId = id;
      return;
    }
    listener(alarm, id);
  }

  /// إيقاف الأذان: إلغاء التنبيه بيسكّت صوته، لأن الصوت بتاع التنبيه نفسه.
  static Future<void> stopAlarm(int id) async {
    if (_disabled || id <= 0) return;
    try {
      await _plugin.cancel(id);
    } catch (_) {}
  }

  /// تأجيل ١٠ دقايق: نفس التنبيه يرجع تاني بنفس المعرّف، مش تنبيه جديد
  /// جنبه — عشان مايبقاش فيه تنبيهين لنفس الصلاة.
  static Future<bool> snoozeAlarm(
    PrayerAlarm alarm,
    int id, {
    int minutes = 10,
  }) async {
    await init();
    if (_disabled) return false;
    await stopAlarm(id);
    final when = tz.TZDateTime.now(tz.local).add(Duration(minutes: minutes));
    await _zonedSafe(
      id: id,
      title: alarm.title,
      body: alarm.wirdLine,
      when: when,
      channelId: currentAdhan.channelId,
      channelName: currentAdhan.channelName,
      soundRaw: currentAdhan.rawName,
      payload: alarm.movedTo(when).encode(),
      fullScreen: true,
    );
    return true;
  }

  // ── تحديث جديد ──────────────────────────────────────────────────────────────

  /// تنبيه بوجود نسخة جديدة. بصوت، ومرة في اليوم على الأكثر لأن فحص
  /// التحديث نفسه مرة واحدة في اليوم.
  /// معرّف ملخص شاشة القفل. رقم لوحده بعيد عن مساحات الصلاة والورد.
  static const int _idOngoingSummary = 9100;

  /// ملخص ثابت في شريط التنبيهات — وبيبان على شاشة القفل في أي تليفون.
  ///
  /// أهمية منخفضة وصامت: مالوش صوت ولا اهتزاز، ومايتكررش كتنبيه جديد كل
  /// مرة (onlyAlertOnce) — هو معلومة، مش حدث.
  static Future<void> showOngoingSummary({
    required String title,
    required String body,
    required String bigText,
  }) async {
    await init();
    if (_disabled) return;
    try {
      await _plugin.show(
        _idOngoingSummary,
        title,
        body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'ongoing_summary',
            'ملخص على شاشة القفل',
            channelDescription:
                'التاريخ الهجري، ورد النهاردة، والصلاة الجاية — من غير صوت',
            importance: Importance.low,
            priority: Priority.low,
            playSound: false,
            enableVibration: false,
            ongoing: true,
            autoCancel: false,
            onlyAlertOnce: true,
            showWhen: false,
            visibility: NotificationVisibility.public,
            category: AndroidNotificationCategory.status,
          ),
        ),
      );
    } catch (_) {}
  }

  static Future<void> cancelOngoingSummary() async {
    await init();
    if (_disabled) return;
    try {
      await _plugin.cancel(_idOngoingSummary);
    } catch (_) {}
  }

  static Future<void> sendUpdateAvailable({required String version}) async {
    await init();
    if (_disabled) return;
    try {
      await _plugin.show(
        _idUpdate,
        'نسخة جديدة من يَسِر',
        arStr('الإصدار $version جاهز — اضغط عشان تحدّث التطبيق'),
        _details(
          channelId: 'update_available',
          channelName: 'تحديث التطبيق',
          soundRaw: _notifSoundRaw,
        ),
      );
    } catch (_) {}
  }

  static Future<void> _zonedSafe({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime when,
    required String channelId,
    required String channelName,
    bool repeatDaily = false,
    String? soundRaw,
    String? payload,
    bool fullScreen = false,
    bool alarmStream = false,
  }) async {
    if (_disabled) return;
    final details = _details(
        channelId: channelId,
        channelName: channelName,
        soundRaw: soundRaw,
        fullScreen: fullScreen,
        alarmStream: alarmStream);

    Future<void> schedule(AndroidScheduleMode mode) => _plugin.zonedSchedule(
          id,
          title,
          body,
          when,
          details,
          androidScheduleMode: mode,
          payload: payload,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents:
              repeatDaily ? DateTimeComponents.time : null,
        );

    try {
      await schedule(AndroidScheduleMode.exactAllowWhileIdle);
      await _recordAttempt('exact ok');
    } catch (exactError) {
      // الصلاحية مرفوضة أو الجهاز مش بيدعمها → تنبيه غير مضبوط بالثانية
      try {
        await schedule(AndroidScheduleMode.inexactAllowWhileIdle);
        await _recordAttempt('inexact ok · exact: $exactError');
      } catch (inexactError) {
        // بنسجّل نص الخطأ نفسه، مش كلمة «فشل» بس: ده اللي بيحوّل التخمين
        // لسبب معروف في المرة الجاية.
        await _recordAttempt('failed · exact: $exactError · inexact: $inexactError');
      }
    }
  }

  /// للاختبار: نفس تفاصيل الإشعار اللي بتتبعت لتذكيرات المدة، عشان نتأكد
  /// إنها على ستريم المنبه (`AudioAttributesUsage.alarm`) وعلى نفس معرّف
  /// القناة اللي الكوتلن بيعملها بتجاوز «عدم الإزعاج».
  @visibleForTesting
  static AndroidNotificationDetails debugIntervalDetails({
    required String channelId,
    required String channelName,
    String soundRaw = '',
  }) =>
      _details(
        channelId: channelId,
        channelName: channelName,
        soundRaw: soundRaw.isEmpty ? _notifSoundRaw : soundRaw,
        alarmStream: true,
      ).android!;

  // ── تنبيهات فورية ───────────────────────────────────────────────────────────

  static Future<void> sendBehindTargetAlert(int pagesNeeded) async {
    await init();
    if (_disabled) return;
    await _plugin.show(
      _idBehindTarget,
      'متأخر في الهدف',
      'متأخر ${pagesCount(pagesNeeded)} — حاول تعوّض النهاردة',
      _details(
        channelId: 'target_alert',
        channelName: 'تنبيه الهدف',
        soundRaw: _notifSoundRaw,
      ),
    );
  }

  /// حمولة إشعار «خلصت الختمة». الشاشة بتقراها عشان تبدأ الختمة الجاية
  /// بدوسة واحدة على زرار الإشعار.
  static const String payloadKhatmaDone = 'khatma_done';

  static void Function()? _onStartNextKhatma;

  /// الشاشة بتسجّل هنا إزاي تبدأ الختمة الجاية.
  static void listenStartNextKhatma(void Function() onStart) {
    _onStartNextKhatma = onStart;
  }

  /// تنبيه إتمام الختمة: تهنئة + الخطة الجاية اللي محسوبة من سرعته،
  /// وزرار واحد بيبدأها. الأرقام بتيجي من الشاشة (AppState) مش من هنا،
  /// عشان الرقم اللي في التنبيه هو نفسه اللي في الكارت.
  static Future<void> sendCompletionCelebration({
    required String planLabel,
    required bool derived,
    bool clamped = false,
    String? note,
  }) async {
    await init();
    if (_disabled) return;
    final body = StringBuffer(clamped
        ? 'ختمة جديدة: $planLabel'
        : derived
            ? 'ختمة جديدة على سرعتك: $planLabel'
            : 'ختمة جديدة على خطتك: $planLabel');
    if ((note ?? '').isNotEmpty) body.write('\n$note');
    await _plugin.show(
      _idCompletion,
      'أحسنت! أتممت الختمة',
      body.toString(),
      _details(
        channelId: 'completion',
        channelName: 'إتمام الختمة',
        soundRaw: _notifSoundRaw,
        actions: const [
          AndroidNotificationAction(
            'start_next_khatma',
            'ابدأ ختمة جديدة',
            // بتفتح التطبيق عشان البداية تحصل وهو شغّال — مش كتابة في الخلفية
            // ممكن تفشل في نص الطريق.
            showsUserInterface: true,
          ),
        ],
      ),
      payload: payloadKhatmaDone,
    );
  }

  /// التطبيق اتفتح من زرار «ابدأ ختمة جديدة»؟ (وهو مقفول)
  static Future<bool> launchCompletionAction() async {
    await init();
    if (_disabled) return false;
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details == null || !details.didNotificationLaunchApp) return false;
      final payload = details.notificationResponse?.payload;
      return payload == payloadKhatmaDone;
    } catch (_) {
      return false;
    }
  }

  /// آخر محاولة جدولة: وقتها ونتيجتها. بتتقرا في شاشة التشخيص عشان نعرف
  /// إذا كانت الجدولة اتنفّذت أصلاً ولا لأ.
  static Future<void> _recordAttempt(String status) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          'diag_last_schedule', '${DateTime.now().toIso8601String()}|$status');
    } catch (_) {}
  }

  // ── قراءة الحالة من النظام ─────────────────────────────────────────────────

  /// أقرب تنبيه متبرمج فعلاً في نظام التشغيل، أو null لو مفيش.
  static Future<({int id, String title, DateTime at})?> nextScheduled() async {
    await init();
    if (_disabled) return null;
    try {
      final pending = await _plugin.pendingNotificationRequests();
      if (pending.isEmpty) return null;
      ({int id, String title, DateTime at})? best;
      for (final p in pending) {
        final at = scheduledAtOf(p.payload);
        if (at == null) continue;
        if (best == null || at.isBefore(best.at)) {
          best = (id: p.id, title: p.title ?? '', at: at);
        }
      }
      return best;
    } catch (_) {
      return null;
    }
  }


  // ── اختيار الأصوات ─────────────────────────────────────────────────────────

  /// بيغيّر صوت الأذان. القناة القديمة بتتمسح عشان مايفضلش في إعدادات
  /// التليفون قناتين للصلاة، والقناة الجديدة بتتعمل بأول إشعار بيتجدول عليها.
  /// بيمسح قنوات الأذان غير المختارة، وأي قناة من النسخ القديمة.
  static Future<void> _pruneAdhanChannels(
      {required List<AdhanOption> keep}) async {
    if (_disabled) return;
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final keepKeys = keep.map((o) => o.key).toSet();
    for (final o in adhanOptions) {
      if (keepKeys.contains(o.key)) continue;
      try {
        await android?.deleteNotificationChannel(o.channelId);
      } catch (_) {}
    }
    for (final legacy in const [
      'prayer_times',
      'prayer_adhan_beautiful',
      'prayer_adhan_aishatu',
      'prayer_adhan_tunisia',
      'prayer_adhan_short',
    ]) {
      try {
        await android?.deleteNotificationChannel(legacy);
      } catch (_) {}
    }
  }

  static Map<String, String>? _decodeVoice(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final m = jsonDecode(raw);
      if (m is! Map) return null;
      final id = (m['id'] as String?) ?? '';
      final path = (m['path'] as String?) ?? '';
      if (id.isEmpty || path.isEmpty) return null;
      return <String, String>{
        'id': id,
        'label': (m['label'] as String?) ?? id,
        'path': path,
      };
    } catch (_) {
      return null;
    }
  }

  /// اختيار صوت من المكتبة (منزّل عند الطلب) لباقي الصلوات.
  static Future<void> setAdhanVoice(
      {required String id, required String label, required String path}) async {
    await init();
    _adhanVoice = <String, String>{'id': id, 'label': label, 'path': path};
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_prefAdhanVoice, jsonEncode(_adhanVoice));
    } catch (_) {}
  }

  /// الرجوع للصوت المدمج (بيلغي اختيار المكتبة).
  static Future<void> clearAdhanVoice() async {
    await init();
    _adhanVoice = null;
    try {
      final p = await SharedPreferences.getInstance();
      await p.remove(_prefAdhanVoice);
    } catch (_) {}
  }

  /// اختيار صوت من المكتبة لأذان الفجر.
  static Future<void> setAdhanFajrVoice(
      {required String id, required String label, required String path}) async {
    await init();
    _adhanFajrVoice = <String, String>{'id': id, 'label': label, 'path': path};
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_prefAdhanFajrVoice, jsonEncode(_adhanFajrVoice));
    } catch (_) {}
  }

  static Future<void> clearAdhanFajrVoice() async {
    await init();
    _adhanFajrVoice = null;
    try {
      final p = await SharedPreferences.getInstance();
      await p.remove(_prefAdhanFajrVoice);
    } catch (_) {}
  }

  /// تغيير صوت أذان الفجر بس (أو رجوعه لصوت باقي الصلوات).
  static Future<void> setAdhanFajrSound(String key) async {
    await init();
    if (key != fajrSameKey && !adhanOptions.any((o) => o.key == key)) return;
    _adhanFajrKey = key;
    _adhanFajrVoice = null;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_prefAdhanFajr, key);
    } catch (_) {}
    if (_disabled) return;
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final keepKeys = <String>{currentAdhan.key, fajrAdhan.key};
    for (final o in adhanOptions) {
      if (keepKeys.contains(o.key)) continue;
      try {
        await android?.deleteNotificationChannel(o.channelId);
      } catch (_) {}
    }
  }

  static Future<void> setAdhanSound(String key) async {
    await init();
    if (!adhanOptions.any((o) => o.key == key)) return;
    _adhanKey = key;
    _adhanVoice = null;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_prefAdhan, key);
    } catch (_) {}
    if (_disabled) return;
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final keepKeys = <String>{key, fajrAdhan.key};
    for (final o in adhanOptions) {
      if (keepKeys.contains(o.key)) continue;
      try {
        await android?.deleteNotificationChannel(o.channelId);
      } catch (_) {}
    }
    // القناة القديمة اللي كان صوتها المقتطع القصير.
    try {
      await android?.deleteNotificationChannel('prayer_times');
    } catch (_) {}
    try {
      await android?.deleteNotificationChannel('prayer_adhan_short');
    } catch (_) {}
  }

  /// بيغيّر صوت التنبيهات اللي مش أذان. القنوات بتتمسح وتتعمل من جديد،
  /// لأن صوتها مش بيتغيّر وهي موجودة.
  static Future<void> setNotifSound(String key) async {
    await init();
    if (key != 'quran' && key != 'system') return;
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
      'notif_preview',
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
        arStr('تلاوة — من $adhanSourceName'),
        _details(
          channelId: previewChannelId(_notifKey),
          channelName: 'معاينة صوت التنبيهات',
          soundRaw: _notifSoundRaw,
        ),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> cancelAll() async {
    if (_disabled) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {
      // مفيش إشعارات مبرمجة أصلاً
    }
  }

  static NotificationDetails _details({
    required String channelId,
    required String channelName,
    String? soundRaw,
    bool fullScreen = false,
    bool alarmStream = false,
    List<AndroidNotificationAction>? actions,
  }) =>
      NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          importance: Importance.high,
          priority: Priority.high,
          enableLights: true,
          color: const Color(0xFFC9A84C),
          // الشاشة الكاملة بتتطلب من نفس التنبيه، مش تنبيه تاني. النظام بيعرض
          // البانر العادي لو الجهاز مقفول مش مسموح له، أو لو المستخدم شايل
          // الموبايل في إيده — من غير أي كود إضافي مننا.
          fullScreenIntent: fullScreen,
          category: fullScreen ? AndroidNotificationCategory.alarm : null,
          visibility:
              fullScreen ? NotificationVisibility.public : null,
          // صوت القناة بيتحدد أول مرة القناة تتعمل ومش بيتغيّر بعد كده،
          // فالأذان مربوط بقناة «مواقيت الصلاة» من أول إنشاء.
          sound: soundRaw == null
              ? null
              : RawResourceAndroidNotificationSound(soundRaw),
          playSound: true,
          // USAGE_ALARM هو اللي بيخلّي الصوت يطلع والتليفون صامت: النظام
          // بيبعت المسار ده على ستريم المنبه، وستريم المنبه مش بيتأثر
          // بزرار الصامت. القناة نفسها بتتعمل من الكوتلن بنفس الوصف
          // (بما فيها تجاوز «عدم الإزعاج» لو الإذن ممنوح).
          audioAttributesUsage: alarmStream
              ? AudioAttributesUsage.alarm
              : AudioAttributesUsage.notification,
          actions: actions,
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      );
}


/// وقت التنبيه الفعلي لليوم [dayOffset] بعد اليوم الحالي.
///
/// القاعدة اللي اتصلحت بعد بلاغ أدل: لو الوقت اللي اختاره النهاردة لسه في
/// نفس الدقيقة أو فات بأقل من دقيقة ونص، بنجّله دقيقة بدل ما نرمي اليوم كله
/// ونستنى بكرة. قبل كده كان بيعدّي اليوم ويروح على بكرة، فالتنبيه «يختفي».
///
/// بيرجّع null لو اليوم ده مالوش تنبيه (وقت فات من بدري).
DateTime? resolvePlanFireTime(
  DateTime now,
  int hour,
  int minute, {
  int dayOffset = 0,
}) {
  var sched = DateTime(now.year, now.month, now.day, hour, minute)
      .add(Duration(days: dayOffset));
  if (sched.isAfter(now)) return sched;
  final lateBy = now.difference(sched);
  if (dayOffset == 0 && lateBy.inSeconds < 90) {
    return now.add(const Duration(minutes: 1));
  }
  return null;
}

/// تسجيل أذان واحد: مفتاحه، اسم الأداء اللي بيتكتب في الحقوق وفي القائمة،
/// واسم الملف في res/raw، وقناة الإشعار اللي صوته مربوط بيها.
/// نوع التسجيل: أذان أو إقامة. الإقامة مش أذان — ليها نصّها وصوتها.
enum AdhanKind { adhan, iqama }

class AdhanOption {
  final String key;
  final String label;
  final String rawName;
  final AdhanKind kind;

  /// مسار ملف منزّل عند الطلب. لو موجود، بيتشغّل بدل الـraw.
  final String? filePath;

  /// معرّف الصوت في مكتبة الموقع (لو جاي من المكتبة).
  final String? libraryId;
  const AdhanOption({
    required this.key,
    required this.label,
    required this.rawName,
    this.kind = AdhanKind.adhan,
    this.filePath,
    this.libraryId,
  });

  String get channelId => 'prayer_adhan_$key';
  String get channelName => arStr('مواقيت الصلاة — $label');
}
