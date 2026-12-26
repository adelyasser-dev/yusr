import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/shared/services/backup_service.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// سجل الصلاة والفوائت في النسخة الاحتياطية: يتصدّر، يترجع، والنسخ
/// القديمة (schema ٢) تفضل شغالة وما بتمسحش السجل.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Map<String, Object> prayerPrefs() => <String, Object>{
        'prayer_log': jsonEncode({
          '2026-12-24': [0, 1],
          '2026-12-25': [0, 1, 2, 3, 4],
        }),
        'prayer_qada': jsonEncode({
          '2026-12-20': [4],
        }),
        'prayer_fawaet': jsonEncode({'1': 2, '4': 1}),
        'prayer_accrued': jsonEncode({'2026-12-24': [1]}),
        'prayer_last_qada': '2026-12-25T10:00:00.000',
      };

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      ...prayerPrefs(),
      'daily_logs': jsonEncode({
        '2026-12-25': {'date': '2026-12-25', 'pagesRead': 3, 'sessions': []},
      }),
    });
  });

  test('السجل بيتكتب في النسخة', () async {
    await StorageService.init();
    final map = await BackupService.buildBackup();
    expect(map['schema'], 3);
    final prayer = map['prayer'] as Map<String, dynamic>?;
    expect(prayer, isNotNull);
    expect((prayer!['prayer_log'] as Map).length, 2);
    expect((prayer['prayer_fawaet'] as Map)['1'], 2);
    expect(prayer['prayer_last_qada'], '2026-12-25T10:00:00.000');
  });

  test('الملخص بيوري أيام الصلاة والفوائت', () async {
    await StorageService.init();
    final raw = await BackupService.buildBackupJson();
    final s = BackupService.summarise(raw);
    expect(s.hasPrayer, isTrue);
    expect(s.prayerDays, 3); // يومين مسجلين + يوم قضاء
    expect(s.fawaet, 3);
  });

  test('الاسترجاع بيرجّع السجل بعد ما اتمسح', () async {
    await StorageService.init();
    final raw = await BackupService.buildBackupJson();

    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    await BackupService.restoreFromJson(raw);

    final prefs = await SharedPreferences.getInstance();
    final log = jsonDecode(prefs.getString('prayer_log')!) as Map;
    expect(log['2026-12-25'], [0, 1, 2, 3, 4]);
    expect(prefs.getString('prayer_last_qada'), '2026-12-25T10:00:00.000');
  });

  test('نسخة قديمة (schema ٢) بتترجع عادي ومابتمسحش سجل الصلاة', () async {
    await StorageService.init();
    final legacy = jsonEncode({
      'app': 'khatma_pro',
      'schema': 2,
      'exportedAt': '2026-12-20T09:00:00.000',
      'settings': <String, dynamic>{},
      'logs': {
        '2026-12-19': {
          'date': '2026-12-19',
          'totalPages': 2,
          'totalSessions': 1,
          'totalDurationSecs': 120,
          'pagesByPrayer': <String, dynamic>{},
        },
      },
      'bookmarks': <dynamic>[],
      'khatmas': <dynamic>[],
    });

    final s = BackupService.summarise(legacy);
    expect(s.hasPrayer, isFalse);

    final days = await BackupService.restoreFromJson(legacy);
    expect(days, 1);
    // سجل الصلاة اللي على الجهاز فضل زي ما هو.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('prayer_log'), isNotNull);
    expect(jsonDecode(prefs.getString('prayer_fawaet')!)['1'], 2);
  });

  test('نسخة من إصدار أحدث بتترفض قبل أي كتابة', () async {
    await StorageService.init();
    final future = jsonEncode({
      'app': 'khatma_pro',
      'schema': 4,
      'logs': {
        '2026-12-19': {
          'date': '2026-12-19',
          'totalPages': 1,
          'totalSessions': 1,
          'totalDurationSecs': 60,
          'pagesByPrayer': <String, dynamic>{},
        },
      },
    });
    await expectLater(
      BackupService.restoreFromJson(future),
      throwsA(isA<FormatException>()),
    );
    expect(() => BackupService.summarise(future), throwsA(isA<FormatException>()));
    // مفيش حاجة اتكتبت.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('daily_logs'), contains('2026-12-25'));
  });
}
