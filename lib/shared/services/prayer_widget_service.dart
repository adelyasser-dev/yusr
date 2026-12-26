import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/hijri.dart';
import '../../features/prayer/prayer_clock.dart';
import '../../features/prayer/prayer_times.dart';
import '../../features/reading/app_state.dart';
import 'day_boundary.dart';

/// بيانات ودجت مواقيت الصلاة، وسجل الصلوات اللي الودجت بيكتب فيه.
///
/// الحساب كله هنا في Dart، والكوتلن بيرسم اللي بنكتبه وبس — عشان المواقيت
/// اللي في الودجت تبقى هي نفسها اللي في التطبيق، مش حساب تاني ممكن يختلف.
class PrayerWidgetService {
  PrayerWidgetService._();

  static const MethodChannel _channel = MethodChannel('com.khatma.pro/widget');

  /// المفتاح ده بيتخزن باسم flutter.prayer_widget، والكوتلن بيقراه.
  static const String keyWidget = 'prayer_widget';

  /// سجل الصلوات: { "2026-12-11": [0, 1] } — نفس اليوم اللي الجدولة بتستخدمه.
  static const String keyLog = 'prayer_log';

  static const String _latKey = 'prayer_lat';
  static const String _lngKey = 'prayer_lng';

  static const List<String> prayerNames = [
    'الفجر',
    'الظهر',
    'العصر',
    'المغرب',
    'العشاء',
  ];

  /// أرقام عربية-هندية، زي باقي التطبيق.
  static String ar(int n) {
    const western = '0123456789';
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    final out = StringBuffer();
    for (final ch in n.toString().split('')) {
      final i = western.indexOf(ch);
      out.write(i < 0 ? ch : arabic[i]);
    }
    return out.toString();
  }

  static String dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// الوقت بصيغة المستخدم (١٢ أو ٢٤). الودجت مساحته ضيقة، فبنستخدم الصيغة
  /// المضغوطة من غير مسافة قبل ص/م.
  static String hhmm(DateTime t, {bool use24 = false}) =>
      formatPrayerClock(t, use24: use24, compact: true);

  /// الصلوات اللي اتسجلت النهاردة (أرقام من ٠ لـ ٤).
  static Future<List<int>> prayedToday() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(keyLog);
      if (raw == null) return const [];
      final map = jsonDecode(raw);
      if (map is! Map) return const [];
      final list = map[DayBoundary.todayKey()];
      if (list is! List) return const [];
      return list.whereType<int>().where((i) => i >= 0 && i < 5).toList()
        ..sort();
    } catch (_) {
      return const [];
    }
  }

  /// بيعلّم صلاة أو بيشيل العلامة — عشان غلطة في الودجت تتصلّح من التطبيق.
  static Future<List<int>> togglePrayer(int index) async {
    final done = (await prayedToday()).toSet();
    if (!done.remove(index)) done.add(index);
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(keyLog);
      final map = raw == null ? <String, dynamic>{} : jsonDecode(raw);
      if (map is Map) {
        map[DayBoundary.todayKey()] = done.toList()..sort();
        await p.setString(keyLog, jsonEncode(map));
      }
    } catch (_) {}
    await refreshWidgets();
    return done.toList()..sort();
  }

  static Future<void> refreshWidgets() async {
    try {
      await _channel.invokeMethod<void>('updatePrayerWidgets');
    } catch (_) {
      // مفيش ودجت أو مفيش قناة (اختبار) — مفيش حاجة تتكسر.
    }
  }

  /// مواقيت النهاردة بالطريقة والتعديلات المطلوبة، من الموقع المحفوظ.
  /// بترجّع null لو مفيش موقع محفوظ لسه.
  static Future<PrayerTimes?> todayTimes({
    required String method,
    required Map<String, int> adjustments,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble(_latKey);
    final lng = prefs.getDouble(_lngKey);
    if (lat == null || lng == null) return null;
    final now = DateTime.now();
    return computePrayerTimes(
      date: now,
      lat: lat,
      lng: lng,
      utcOffset: now.timeZoneOffset,
      method: method,
      adjustments: adjustments,
    );
  }

  /// بيكتب بيانات الودجت من حالة التطبيق دلوقتي. بيتنده كل ما الأرقام تتغيّر.
  static Future<void> sync(AppState state) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lat = prefs.getDouble(_latKey);
      final lng = prefs.getDouble(_lngKey);
      if (lat == null || lng == null) return;

      final now = DateTime.now();
      final settings = state.settings;
      final use24 = use24FromSetting(settings.timeFormat);
      final today = computePrayerTimes(
        date: now,
        lat: lat,
        lng: lng,
        utcOffset: now.timeZoneOffset,
        method: settings.prayerMethod,
        adjustments: settings.prayerAdjustments,
      );
      final five = today.five;

      // الصلاة الحالية: آخر صلاة دخل وقتها، والصلاة الجاية بعدها.
      var current = -1;
      for (var i = 0; i < five.length; i++) {
        if (!five[i].at.isAfter(now)) current = i;
      }
      final tomorrow = computePrayerTimes(
        date: now.add(const Duration(days: 1)),
        lat: lat,
        lng: lng,
        utcOffset: now.timeZoneOffset,
        method: settings.prayerMethod,
        adjustments: settings.prayerAdjustments,
      ).five;

      DateTime nextAt;
      String nextName;
      var startAt = now;
      var endAt = now;
      if (current >= 0) {
        startAt = five[current].at;
        if (current + 1 < five.length) {
          nextAt = five[current + 1].at;
          nextName = five[current + 1].name;
          endAt = nextAt;
        } else {
          nextAt = tomorrow.first.at;
          nextName = tomorrow.first.name;
          endAt = nextAt;
        }
      } else {
        // قبل الفجر: الحالية هي عشاء أمس، والجاية فجر النهاردة.
        nextAt = five.first.at;
        nextName = five.first.name;
        endAt = nextAt;
      }

      final left = nextAt.difference(now);
      final mins = left.inMinutes.clamp(0, 999);
      final countdown =
          '${ar(mins ~/ 60)}:${(mins % 60).toString().padLeft(2, '0').replaceAllMapped(RegExp(r'[0-9]'), (m) => ar(int.parse(m[0]!)))}';

      final hijri = toHijri(now);
      final blob = <String, dynamic>{
        // اليوم المنطقي (بيبدأ بالفجر) — الكوتلن بيمشي عليه في كل عدّاد
        // بيسأل عن «النهاردة»، مش على تاريخ الساعة.
        'todayKey': DayBoundary.todayKey(),
        'day': dayKey(now),
        'hijri': hijri?.label ?? '',
        'currentIndex': current < 0 ? 4 : current,
        'currentName': current < 0 ? five.last.name : five[current].name,
        'currentTime': current < 0
            ? hhmm(five.last.at, use24: use24)
            : hhmm(five[current].at, use24: use24),
        'nextName': nextName,
        'nextTime': hhmm(nextAt, use24: use24),
        'nextAt': nextAt.millisecondsSinceEpoch,
        'startAt': startAt.millisecondsSinceEpoch,
        'endAt': endAt.millisecondsSinceEpoch,
        'names': five.map((p) => p.name).toList(),
        'times': five.map((p) => hhmm(p.at, use24: use24)).toList(),
        'countdown': countdown,
      };
      await prefs.setString(keyWidget, jsonEncode(blob));
      await refreshWidgets();
    } catch (_) {
      // لو فشل، الودجت بيفضل على آخر بيانات صح — أحسن من بيانات غلط.
    }
  }
}
