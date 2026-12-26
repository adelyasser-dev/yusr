import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// تذكير بيتكرر كل مدة يختارها المستخدم — الصلاة على النبي، أو ذكر بصوت.
///
/// التخزين محلي بالكامل زي باقي التطبيق: مفيش أي حاجة بتطلع على الشبكة.
class IntervalReminder {
  /// شغّال ولا مقفول.
  final bool enabled;

  /// كل كام دقيقة.
  final int minutes;

  const IntervalReminder({this.enabled = false, this.minutes = 60});

  IntervalReminder copyWith({bool? enabled, int? minutes}) => IntervalReminder(
        enabled: enabled ?? this.enabled,
        minutes: minutes ?? this.minutes,
      );

  Map<String, Object> toJson() => {'on': enabled, 'min': minutes};

  static IntervalReminder fromJson(Object? raw) {
    if (raw is Map) {
      final on = raw['on'] == true;
      final m = raw['min'];
      final minutes = m is num ? m.toInt() : 60;
      return IntervalReminder(
          enabled: on, minutes: minutes.clamp(minMinutes, maxMinutes));
    }
    return const IntervalReminder();
  }

  /// أقل مدة مسموحة: ١٥ دقيقة. أقل من كده بيبقى إزعاج مش تذكير، وأندرويد
  /// نفسه بيقيّد التنبيهات المتكررة السريعة.
  static const int minMinutes = 15;

  /// أطول مدة: ١٢ ساعة.
  static const int maxMinutes = 12 * 60;

  /// المدد الجاهزة في شاشة الإعدادات (بالدقايق).
  static const List<int> presets = [30, 60, 120, 180];
}

/// مخزن التذكيرين: مفاتيح مستقلة، فإعداد الصلاة على النبي مايمسّش إعداد الذكر.
class IntervalReminderStore {
  IntervalReminderStore._();

  /// الصلاة على النبي.
  static const String salawatKey = 'salawat_reminder';

  /// تذكير الذكر بصوت.
  static const String dhikrKey = 'dhikr_reminder';

  static String _pref(String key) => 'interval_reminder_$key';

  static Future<IntervalReminder> load(String key) async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_pref(key));
      if (raw == null) return const IntervalReminder();
      return IntervalReminder.fromJson(jsonDecode(raw));
    } catch (_) {
      return const IntervalReminder();
    }
  }

  static Future<IntervalReminder> save(String key, IntervalReminder r) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_pref(key), jsonEncode(r.toJson()));
    } catch (_) {}
    return r;
  }
}
