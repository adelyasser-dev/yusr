import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'wird_reminder_service.dart';

/// إعدادات تنبيهات الورد: أي بند متقفّل، وكام دقيقة قبل أو بعد وقته.
///
/// التخزين محلي وبس، زي باقي التطبيق: مفيش أي حاجة بتطلع على الشبكة.
class WirdReminderStore {
  WirdReminderStore._();

  static const String _prefDisabled = 'wird_reminders_off';
  static const String _prefOffsets = 'wird_reminder_offsets';

  static Future<WirdReminderSettings> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final off = p.getStringList(_prefDisabled) ?? const <String>[];
      final raw = p.getString(_prefOffsets);
      final offsets = <String, int>{};
      if (raw != null) {
        final j = jsonDecode(raw);
        if (j is Map) {
          j.forEach((k, v) {
            if (v is num) offsets[k.toString()] = v.toInt();
          });
        }
      }
      return WirdReminderSettings(disabled: off.toSet(), offsets: offsets);
    } catch (_) {
      return const WirdReminderSettings();
    }
  }

  static Future<void> save(WirdReminderSettings s) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_prefDisabled, s.disabled.toList());
      await p.setString(_prefOffsets, jsonEncode(s.offsets));
    } catch (_) {}
  }

  static Future<WirdReminderSettings> setEnabled(String id, bool on) async {
    final s = await load();
    final disabled = {...s.disabled};
    if (on) {
      disabled.remove(id);
    } else {
      disabled.add(id);
    }
    final next = WirdReminderSettings(disabled: disabled, offsets: s.offsets);
    await save(next);
    return next;
  }

  static Future<WirdReminderSettings> setOffset(String id, int minutes) async {
    final s = await load();
    final offsets = {...s.offsets}..[id] = minutes;
    final next = WirdReminderSettings(disabled: s.disabled, offsets: offsets);
    await save(next);
    return next;
  }
}
