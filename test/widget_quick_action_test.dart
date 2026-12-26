import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:khatma_pro/shared/models/models.dart';

/// الودجت بيكتب السجل ده من Kotlin. الاختبار ده بيتأكد إن شكله هو نفسه
/// اللي التطبيق بيكتبه، عشان الصفحة اللي بتتضاف من الودجت ما تضيعش.
const _kotlinEntry =
    '{"dateKey":"2026-12-10","ramadanDay":5,"totalPages":3,"totalSessions":0,'
    '"totalDurationSecs":0,"pagesByPrayer":{},"habits":{},"mood":null,'
    '"completedChallenges":[]}';

void main() {
  test('سجل الودجت بيتقرا بنفس شكل التطبيق', () {
    final parsed = jsonDecode(_kotlinEntry) as Map<String, dynamic>;
    final log = DailyLog.fromJson(parsed);

    expect(log.dateKey, '2026-12-10');
    expect(log.totalPages, 3);
    expect(log.pagesByPrayer, isEmpty);
    expect(log.habits, isEmpty);
    expect(log.mood, isNull);
    expect(log.completedChallenges, isEmpty);
  });

  test('نفس مفاتيح toJson بالظبط، مفيش مفتاح ناقص ولا زايد', () {
    final parsed = jsonDecode(_kotlinEntry) as Map<String, dynamic>;
    final dartKeys = DailyLog.empty('2026-12-10', 5).toJson().keys.toSet();
    expect(parsed.keys.toSet(), dartKeys);
  });

  test('السجل بيعيش جوه الخريطة اللي التطبيق بيفكها', () {
    final logsJson = '{"2026-12-10":$_kotlinEntry}';
    final map = jsonDecode(logsJson) as Map<String, dynamic>;
    final logs = map.map((k, v) => MapEntry(k, DailyLog.fromJson(v)));
    expect(logs.length, 1);
    expect(logs['2026-12-10']!.totalPages, 3);
  });
}
