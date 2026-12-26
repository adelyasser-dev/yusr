import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

void main() {
  test('prefs contract for the home widget', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();

    final s = AppSettings(
      planStart: DateTime(2026, 12, 1),
      planDays: 45,
      planName: 'ختمة الشهر',
      targetKhatm: 2,
    );
    await StorageService.saveSettings(s);

    final log = DailyLog.empty('2026-12-09', 9).addSession(ReadingSession(
      id: 'x',
      dateKey: '2026-12-09',
      ramadanDay: 9,
      pagesRead: 21,
      prayer: 'isha',
      mode: 'manual',
      durationSecs: 600,
      createdAt: DateTime(2026, 12, 9, 20),
    ));
    await StorageService.saveAllLogs(<String, DailyLog>{'2026-12-09': log});

    final prefs = await SharedPreferences.getInstance();
    // ignore: avoid_print
    print('SETTINGS_JSON ${prefs.getString('app_settings')}');
    // ignore: avoid_print
    print('LOGS_JSON ${prefs.getString('daily_logs')}');
    // ignore: avoid_print
    print('KEYS ${prefs.getKeys().toList()}');
    expect(prefs.getString('app_settings'), contains('planStart'));
  });
}
