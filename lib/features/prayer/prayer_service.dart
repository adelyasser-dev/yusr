import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../shared/services/notification_service.dart';
import '../../shared/services/storage_service.dart';
import 'prayer_clock.dart';
import 'prayer_times.dart';
import '../../shared/services/day_boundary.dart';
import '../adhkar/adhkar_service.dart';
import '../adhkar/wird_reminder_service.dart';
import '../adhkar/wird_reminder_store.dart';

/// تنبيهات أوقات الصلاة.
///
/// القواعد:
///  • المواقيت بتتحسب على الجهاز من غير أي إنترنت أو سيرفر.
///  • الموقع بيتاخد من التليفون عند التفعيل، وبيتخزن محليًا عشان نعيد
///    الجدولة بعد كده من غير ما نسأل تاني.
///  • الجدولة بتتعاد كل مرة التطبيق يفتح، عشان تغيّر اليوم أو التوقيت الصيفي
///    ميسبش إشعارات على ساعة قديمة.
///  • الإذن بيتفحص كل فتحة، مش وقت التفعيل بس: الإذن ممكن يتسحب من النظام
///    بعد تحديث أندرويد، وساعتها كل تنبيه بيتشال والتطبيق ساكت.
class PrayerService {
  PrayerService._();

  static const String _enabledKey = 'prayer_notif_enabled';

  /// الصلوات اللي الأذان بتاعها مقفول. الأسماء زي ما هي في المعروض
  /// («الفجر»، «الظهر»…) عشان تفضل هي نفس الهوية في كل مكان.
  static const String _adhanOffKey = 'prayer_adhan_off';
  static const String _latKey     = 'prayer_lat';
  static const String _lngKey     = 'prayer_lng';

  /// طريقة الحساب المختارة. لسه مفيش شاشة بتغيّرها، فالافتراضي المصرية،
  /// وده نفس الحساب اللي التطبيق بيعمله من الأول بالظبط.
  static const String _methodKey  = 'prayer_method';
  static const String _adjKey     = 'prayer_adjustments';

  /// أفق الجدولة بالأيام. كان ٣ أيام، فأي أسبوع ما يتفتحش فيه التطبيق كانت
  /// التنبيهات بتخلص قبل ما حد يفتحه تاني.
  static const int horizonDays = 7;

  static Future<bool> isEnabled() async =>
      (await SharedPreferences.getInstance()).getBool(_enabledKey) ?? false;

  /// تفعيل: إذن إشعارات + موقع + جدولة. بيرجّع رسالة للمستخدم عند الفشل.
  static Future<({bool ok, String message})> enable({
    required String wirdText,
  }) async {
    final granted = await NotificationService.requestPermissions();
    if (!granted) {
      return (ok: false, message: 'الإشعارات مقفولة — افتحها من إعدادات التليفون');
    }
    final pos = await _position();
    if (pos == null) {
      return (ok: false, message: 'محتاجين الموقع عشان نحسب المواقيت على جهازك');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_latKey, pos.latitude);
    await prefs.setDouble(_lngKey, pos.longitude);
    await prefs.setBool(_enabledKey, true);
    // حدود اليوم بتحسب بالفجر من نفس الموقع، فلازم تعرف الموقع الجديد فورًا.
    DayBoundary.setLocation(pos.latitude, pos.longitude);
    await reschedule(wirdText: wirdText);
    return (ok: true, message: '');
  }

  /// بياخد الموقع ويحفظه من غير ما يشغّل تنبيهات الصلاة.
  ///
  /// شاشة القبلة محتاجة الإحداثيات بس؛ استعمال [enable] كان هيشغّل
  /// الإشعارات كأثر جانبي من غير ما المستخدم يطلبها.
  static Future<({bool ok, String message})> ensureLocation() async {
    final pos = await _position();
    if (pos == null) {
      return (
        ok: false,
        message: 'محتاجين إذن الموقع عشان نحسب اتجاه القبلة من مكانك'
      );
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_latKey, pos.latitude);
    await prefs.setDouble(_lngKey, pos.longitude);
    DayBoundary.setLocation(pos.latitude, pos.longitude);
    return (ok: true, message: '');
  }

  static Future<void> disable() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, false);
    await NotificationService.cancelPrayerNotifications();
  }

  /// آخر موقع معروف بنستخدمه لو التحديد الحالي فشل.
  static Future<Position?> _position() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        return null;
      }
      try {
        return await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.low,
          timeLimit: const Duration(seconds: 20),
        );
      } catch (_) {
        return await Geolocator.getLastKnownPosition();
      }
    } catch (_) {
      return null;
    }
  }

  /// كل مرة التطبيق يفتح: يتأكد من الإذن، وبعدين يعيد الجدولة.
  static Future<void> ensureReady({required String wirdText}) async {
    await NotificationService.ensurePermission();
    await reschedule(wirdText: wirdText);
  }

  /// مواقيت النهاردة من الموقع المخزّن — للشاشات اللي بتعرض بس، من غير
  /// ما تشغّل تنبيهات ولا تطلب موقع. بترجّع null لو مفيش موقع محفوظ.
  static Future<
      ({
        double lat,
        double lng,
        PrayerTimes times,
        bool use24,
      })?> todayTimes({DateTime? now}) async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble(_latKey);
    final lng = prefs.getDouble(_lngKey);
    if (lat == null || lng == null) return null;
    final settings = StorageService.loadSettings();
    final method = prefs.getString(_methodKey) ?? settings.prayerMethod;
    final adjustments = _adjustmentsFrom(prefs, settings.prayerAdjustments);
    final at = now ?? DateTime.now();
    final times = computePrayerTimes(
      date: at,
      lat: lat,
      lng: lng,
      utcOffset: at.timeZoneOffset,
      method: method,
      adjustments: adjustments,
    );
    return (
      lat: lat,
      lng: lng,
      times: times,
      use24: use24FromSetting(settings.timeFormat),
    );
  }

  /// الصلوات اللي أذانها مقفول. الافتراضي: مفيش ولا واحدة مقفولة.
  static Future<Set<String>> adhanOff() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_adhanOffKey);
    if (raw == null || raw.isEmpty) return <String>{};
    return raw.split(',').where((s) => s.isNotEmpty).toSet();
  }

  /// تشغيل/إيقاف أذان صلاة واحدة، وإعادة جدولة التنبيهات على طول عشان
  /// اللي في الإعدادات يبقى هو اللي هيوصله.
  static Future<Set<String>> setAdhanEnabled(String name, bool on,
      {String wirdText = ''}) async {
    final prefs = await SharedPreferences.getInstance();
    final off = await adhanOff();
    if (on) {
      off.remove(name);
    } else {
      off.add(name);
    }
    await prefs.setString(_adhanOffKey, off.join(','));
    await reschedule(wirdText: wirdText);
    return off;
  }

  /// جدولة الصلوات الجاية مع نص الورد في كل تنبيه.
  static Future<void> reschedule({required String wirdText}) async {
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool(_enabledKey) ?? false)) return;
    final lat = prefs.getDouble(_latKey);
    final lng = prefs.getDouble(_lngKey);
    if (lat == null || lng == null) return;

    final settings = StorageService.loadSettings();
    final method = prefs.getString(_methodKey) ?? settings.prayerMethod;
    final adjustments = _adjustmentsFrom(prefs, settings.prayerAdjustments);
    final use24 = use24FromSetting(settings.timeFormat);
    final items = scheduleItemsFor(
      now: DateTime.now(),
      lat: lat,
      lng: lng,
      wirdText: wirdText,
      method: method,
      adjustments: adjustments,
      use24: use24,
      mutedNames: await adhanOff(),
    );
    await NotificationService.schedulePrayer(items: items);
    await _scheduleWird(
        now: DateTime.now(),
        lat: lat,
        lng: lng,
        method: method,
        adjustments: adjustments);
  }

  /// إعادة جدولة تذكيرات الورد بس، بعد ما المستخدم يغيّر إعداداته.
  /// تنبيهات الصلاة ماتتلمسش هنا.
  static Future<void> rescheduleWirdReminders() async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble(_latKey);
    final lng = prefs.getDouble(_lngKey);
    if (lat == null || lng == null) return;
    final settings = StorageService.loadSettings();
    final method = prefs.getString(_methodKey) ?? settings.prayerMethod;
    await _scheduleWird(
        now: DateTime.now(),
        lat: lat,
        lng: lng,
        method: method,
        adjustments: _adjustmentsFrom(prefs, settings.prayerAdjustments));
  }

  /// التعديلات المحفوظة كـJSON نصّي، عشان SharedPreferences ما فيهاش Map.
  static Map<String, int> _adjustmentsFrom(
      SharedPreferences prefs, Map<String, int> fallback) {
    final raw = prefs.getString(_adjKey);
    if (raw == null || raw.isEmpty) return fallback;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return {
        for (final e in decoded.entries) e.key: (e.value as num).toInt(),
      };
    } catch (_) {
      return fallback;
    }
  }

  /// تذكيرات الورد على نفس مواقيت الصلاة: خمسة بنود بتنبه في وقتها، وأذكار
  /// بعد الصلاة بتنبه خمس مرات، كل مرة بعد فرض.
  static Future<void> _scheduleWird({
    required DateTime now,
    required double lat,
    required double lng,
    String? method,
    Map<String, int> adjustments = const {},
  }) async {
    await AdhkarService.load();
    final items = AdhkarService.categories.wird;
    if (items.isEmpty) {
      await NotificationService.cancelWirdReminders();
      return;
    }
    final settings = await WirdReminderStore.load();
    final plan = WirdReminderService.planFor(
      now: now,
      lat: lat,
      lng: lng,
      items: items,
      settings: settings,
      method: method,
      adjustments: adjustments,
    );
    final payloads = <({int id, String title, String body, DateTime at})>[];
    for (var i = 0; i < items.length; i++) {
      final fires =
          plan.fires.where((f) => f.wirdId == items[i].id).toList();
      for (var s = 0;
          s < fires.length && s < WirdReminderService.slotsPerItem;
          s++) {
        payloads.add((
          id: WirdReminderService.idFor(i, s),
          title: fires[s].title,
          body: fires[s].body,
          at: fires[s].at,
        ));
      }
    }
    await NotificationService.scheduleWirdReminders(items: payloads);
  }

  /// الصلوات الجاية من دلوقتي لحد [days] أيام. دالة نقية عشان تتختبر.
  ///
  /// [name] و[timeLabel] منفصلين عن [title] لأن شاشة التنبيه الكاملة بتعرض
  /// اسم الصلاة لوحده بحجم كبير، والوقت تحته — مش سطر واحد زي الإشعار.
  static List<
      ({
        String name,
        String timeLabel,
        String title,
        String body,
        DateTime at
      })> scheduleItemsFor({
    required DateTime now,
    required double lat,
    required double lng,
    required String wirdText,
    int days = horizonDays,
    String? method,
    Map<String, int> adjustments = const {},
    bool use24 = false,
    Set<String> mutedNames = const <String>{},
  }) {
    final offset = now.timeZoneOffset;
    final items = <({
      String name,
      String timeLabel,
      String title,
      String body,
      DateTime at
    })>[];
    for (var d = 0; d < days; d++) {
      final day = DateTime(now.year, now.month, now.day).add(Duration(days: d));
      final t = computePrayerTimes(
          date: day,
          lat: lat,
          lng: lng,
          utcOffset: offset,
          method: method,
          adjustments: adjustments);
      for (final p in t.five) {
        if (!p.at.isAfter(now)) continue;
        // أذان مقفول للصلاة دي: مفيش تنبيه خالص، ومفيش خانة بتتحجز.
        if (mutedNames.contains(p.name)) continue;
        final hhmm = _hhmm(p.at, use24: use24);
        items.add((
          name: p.name,
          timeLabel: hhmm,
          title: '${p.name} — $hhmm',
          body: wirdText,
          at: p.at,
        ));
      }
    }
    return items;
  }

  static String _hhmm(DateTime t, {bool use24 = false}) =>
      formatPrayerClock(t, use24: use24);
}
