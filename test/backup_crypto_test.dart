import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/backup_crypto.dart';
import 'package:khatma_pro/shared/services/backup_service.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// نسخة بكلمة سر اختيارية: الملف العادي زي ما هو، والمشفّر بيفتح بكلمة
/// السر بس، وأي فشل بيحصل قبل أي كتابة على بيانات المستخدم.
Map<String, Object> _snapshot() {
  final p = StorageService.prefs;
  return <String, Object>{for (final k in p.getKeys()) k: p.get(k)!};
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
  });

  Future<void> seed() async {
    await StorageService.saveAllLogs({
      '2026-12-08': DailyLog.fromJson(_day('2026-12-08', 4, 15)),
      '2026-12-09': DailyLog.fromJson(_day('2026-12-09', 5, 7)),
    });
    await StorageService.saveKhatmas([
      Khatma(id: 'k1', startedAt: DateTime(2026, 12, 1), pagesRead: 22),
    ]);
  }

  test('من غير كلمة سر: الملف زي ما هو والاسترجاع زي الأول', () async {
    await seed();
    final plain = await BackupService.buildBackupJson();

    // الملف النصي مش متشفّر، وفيه نفس المحتوى اللي كان.
    expect(BackupCrypto.isEncrypted(plain), isFalse);
    final decoded = jsonDecode(plain) as Map<String, dynamic>;
    expect(decoded['app'], 'khatma_pro');
    expect(decoded['schema'], 3);
    expect((decoded['logs'] as Map).length, 2);

    // وبيرجع زي الأول.
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    expect(await BackupService.restoreFromJson(plain), 2);
    expect(StorageService.loadAllLogs()['2026-12-08']!.totalPages, 15);
    expect(StorageService.loadKhatmas().single.pagesRead, 22);
  });

  test('بكلمة سر: بيفتح بنفس الكلمة ويرجّع نفس البيانات', () async {
    await seed();
    final plain = await BackupService.buildBackupJson();
    final enc = BackupCrypto.encrypt(plain, 'كلمة سر قوية 123');

    expect(BackupCrypto.isEncrypted(enc), isTrue);
    // الملف المشفّر مافيهوش أي نص من النسخة الأصلية.
    expect(enc.contains('2026-12-08'), isFalse);
    expect(enc.contains('khatma_pro'), isTrue); // الهيدر بس
    final header = jsonDecode(enc) as Map<String, dynamic>;
    expect(header['format'], 'yusr-backup-enc');
    expect(header['version'], 1);
    expect(header['iterations'], greaterThanOrEqualTo(200000));
    expect(header['cipher'], 'AES-256-GCM');

    // الملخص بيشتغل بكلمة السر من غير أي كتابة.
    final before = _snapshot();
    final summary =
        await BackupService.summariseAsync(enc, password: 'كلمة سر قوية 123');
    expect(summary.days, 2);
    expect(summary.pages, 22);
    expect(_snapshot(), before);

    // والاسترجاع بيرجّع نفس البيانات.
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    expect(
        await BackupService.restoreFromJson(enc, password: 'كلمة سر قوية 123'),
        2);
    expect(StorageService.loadAllLogs()['2026-12-09']!.totalPages, 7);
    expect(StorageService.loadKhatmas().single.id, 'k1');
  });

  test('كلمة سر غلط: رسالة واضحة ومفيش أي بيانات اتغيّرت', () async {
    await seed();
    final enc = BackupCrypto.encrypt(await BackupService.buildBackupJson(), 'صح');

    final before = _snapshot();
    await expectLater(
      BackupService.restoreFromJson(enc, password: 'غلط'),
      throwsA(isA<BackupPasswordException>()),
    );
    expect(_snapshot(), before, reason: 'البيانات اتغيّرت بعد كلمة سر غلط');

    // ومن غير كلمة سر خالص نفس الحكاية.
    await expectLater(
      BackupService.restoreFromJson(enc),
      throwsA(isA<BackupPasswordException>()),
    );
    expect(_snapshot(), before);
  });

  test('ملف مشفّر مقطوع أو تالف: مرفوض قبل أي كتابة', () async {
    await seed();
    final enc = BackupCrypto.encrypt(await BackupService.buildBackupJson(), 'صح');
    final before = _snapshot();

    // ١) نص مقطوع من النص المشفّر.
    final doc = jsonDecode(enc) as Map<String, dynamic>;
    final data = doc['data'] as String;
    doc['data'] = data.substring(0, data.length ~/ 2);
    final cut = jsonEncode(doc);
    await expectLater(
      BackupService.restoreFromJson(cut, password: 'صح'),
      throwsA(anyOf(isA<BackupPasswordException>(), isA<FormatException>())),
    );
    expect(_snapshot(), before);

    // ٢) بايتات متغيّرة في النص المشفّر: التاج بيفشل.
    final bytes = base64Decode(data);
    bytes[0] = bytes[0] ^ 0xFF;
    doc['data'] = base64Encode(bytes);
    await expectLater(
      BackupService.restoreFromJson(jsonEncode(doc), password: 'صح'),
      throwsA(isA<BackupPasswordException>()),
    );
    expect(_snapshot(), before);

    // ٣) هيدر ناقص خالص.
    await expectLater(
      BackupService.restoreFromJson('{"app":"khatma_pro"}'),
      throwsA(isA<FormatException>()),
    );
    expect(_snapshot(), before);
  });
}
