import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/analytics/share_card.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/backup_service.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// بصمة كل حاجة متخزّنة: بنقارنها قبل وبعد أي محاولة استعادة.
Map<String, Object> _snapshot() {
  final p = StorageService.prefs;
  return <String, Object>{
    for (final k in p.getKeys()) k: p.get(k)!,
  };
}

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

Map<String, dynamic> _day(String key, int ramadanDay, int pages) => {
      'dateKey': key,
      'ramadanDay': ramadanDay,
      'totalPages': pages,
      'totalSessions': 1,
      'totalDurationSecs': 600,
      'pagesByPrayer': {'isha': pages},
      'habits': <String, dynamic>{},
      'mood': null,
      'completedChallenges': <String>[],
    };

/// نسخة قديمة (schema 1): أول رمضان بدل planStart، مفيش ختمات، مفيش نيّة.
String _oldBackup() => jsonEncode({
      'app': 'khatma_pro',
      'schema': 1,
      'exportedAt': '2026-03-02T21:10:00.000',
      'settings': {
        'firstRamadanDay': '2026-02-18T00:00:00.000',
        'planDays': 30,
        'planName': 'ختمة رمضان',
        'targetKhatm': 1,
        'nightMode': true,
        'notificationsEnabled': true,
        'notifHour': 5,
        'notifMinute': 30,
        'readingMode': 'manual',
      },
      'logs': {
        '2026-02-19': _day('2026-02-19', 2, 12),
        '2026-02-20': _day('2026-02-20', 3, 9),
      },
      'bookmarks': <dynamic>[],
      'lastPage': 44,
    });

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
  });

  test('new backup round-trips logs, khatmas and the intention', () async {
    await StorageService.saveAllLogs({
      '2026-12-08': DailyLog.fromJson(_day('2026-12-08', 4, 15)),
      '2026-12-09': DailyLog.fromJson(_day('2026-12-09', 5, 7)),
    });
    await StorageService.saveKhatmas([
      Khatma(
        id: 'k1',
        startedAt: DateTime(2026, 12, 1),
        pagesRead: 22,
        intention: 'على روح والدي',
      ),
    ]);
    final raw = await BackupService.buildBackupJson();

    // بنمسح كل حاجة، وبعدين نسترجع
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();

    final days = await BackupService.restoreFromJson(raw);
    expect(days, 2);
    expect(StorageService.loadAllLogs()['2026-12-08']!.totalPages, 15);
    expect(StorageService.loadKhatmas().single.intention, 'على روح والدي');
  });

  test('old-format backup (schema 1) still restores', () async {
    final summary = BackupService.summarise(_oldBackup());
    expect(summary.days, 2);
    expect(summary.pages, 21);

    final days = await BackupService.restoreFromJson(_oldBackup());
    expect(days, 2);

    final logs = StorageService.loadAllLogs();
    expect(logs['2026-02-20']!.totalPages, 9);
    expect(StorageService.loadLastPage(), 44);

    final settings = StorageService.loadSettings();
    expect(settings.planName, 'ختمة رمضان');
    // الحقل القديم بيتقرا كبداية خطة
    expect(settings.effectivePlanStart, DateTime(2026, 2, 18));
  });

  test('corrupt files change nothing at all', () async {
    // بيانات حالية حقيقية
    await StorageService.saveAllLogs({
      '2026-12-09': DailyLog.fromJson(_day('2026-12-09', 5, 7)),
    });
    await StorageService.saveKhatmas([
      Khatma(id: 'k1', startedAt: DateTime(2026, 12, 1), pagesRead: 7,
          intention: 'ختمة لنفسي'),
    ]);
    await StorageService.saveSettings(
        const AppSettings(planName: 'الخطة', planDays: 30));
    final before = _snapshot();

    final bad = <String, String>{
      'not json': 'ده مجرد كلام، مش ملف نسخة',
      'json but not an object': '[1, 2, 3]',
      'another app': jsonEncode({'app': 'some_other_app', 'logs': {}}),
      'no logs at all': jsonEncode({'app': 'khatma_pro', 'settings': {}}),
      'logs is a string': jsonEncode({'app': 'khatma_pro', 'logs': 'oops'}),
      'one day is broken': jsonEncode({
        'app': 'khatma_pro',
        'logs': {
          '2026-12-09': {'dateKey': '2026-12-09', 'pagesByPrayer': {'isha': 'x'}},
        },
      }),
    };

    for (final entry in bad.entries) {
      await expectLater(
        BackupService.restoreFromJson(entry.value),
        throwsA(isA<FormatException>()),
        reason: 'لازم يترفض: ${entry.key}',
      );
      expect(_snapshot(), equals(before),
          reason: 'البيانات اتغيّرت بعد ملف فاسد: ${entry.key}');
    }
  });

  test('summarise rejects the same corrupt files before anything is written',
      () {
    for (final raw in <String>[
      'nope',
      jsonEncode({'app': 'other', 'logs': {}}),
      jsonEncode({'app': 'khatma_pro'}),
    ]) {
      expect(() => BackupService.summarise(raw), throwsA(isA<FormatException>()));
    }
  });

  testWidgets('share card hides the intention unless it is opted in',
      (tester) async {
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');

    await StorageService.saveAllLogs({
      '2026-12-09': DailyLog.fromJson(_day('2026-12-09', 5, 7)),
    });
    await StorageService.saveKhatmas([
      Khatma(id: 'k1', startedAt: DateTime(2026, 12, 1), pagesRead: 7,
          intention: 'على روح والدي'),
    ]);
    final state = AppState();
    await state.init();
    expect(state.khatmaIntention, 'على روح والدي');

    Widget wrap(Widget child) => MaterialApp(
          theme: AppTheme.dark,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: Center(child: child)),
          ),
        );

    await tester.pumpWidget(wrap(ShareCard(state: state)));
    await tester.pumpAndSettle();
    expect(find.text('على روح والدي'), findsNothing,
        reason: 'النيّة مش المفروض تظهر على البطاقة افتراضيًا');

    await tester.pumpWidget(
        wrap(ShareCard(state: state, showIntention: true)));
    await tester.pumpAndSettle();
    expect(find.text('على روح والدي'), findsOneWidget);
  });
}
