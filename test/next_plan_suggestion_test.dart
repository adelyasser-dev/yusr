import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// اقتراح الختمة الجاية: بيتحسب من سرعة المستخدم، ومحدود بحراس.
Future<AppState> _stateWith({
  required int pages,
  required int spanDays,
  required int readingDays,
  int planDays = 30,
  int targetKhatm = 1,
  String intention = '',
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  await StorageService.init();

  final end = DateTime.now();
  final start = DateTime(end.year, end.month, end.day - (spanDays - 1));

  final logs = <String, DailyLog>{};
  final perDay = (pages / readingDays).ceil();
  for (var i = 0; i < readingDays; i++) {
    final d = DateTime(start.year, start.month, start.day + i);
    final key = '${d.year}-${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
    logs[key] = DailyLog.empty(key, i + 1).addSession(ReadingSession(
      id: 'seed-$i',
      dateKey: key,
      ramadanDay: i + 1,
      pagesRead: perDay,
      prayer: 'isha',
      mode: 'manual',
      durationSecs: 600,
      createdAt: d,
    ));
  }
  await StorageService.saveAllLogs(logs);
  await StorageService.saveKhatmas([
    Khatma(
      id: 'k0',
      startedAt: start,
      finishedAt: end,
      pagesRead: pages,
      intention: intention.isEmpty ? null : intention,
    ),
    Khatma(id: 'k1', startedAt: end),
  ]);
  await StorageService.saveAwaitingNextKhatma(true);

  final state = AppState();
  await state.init();
  await state.updateSettings(state.settings.copyWith(
    planDays: planDays,
    targetKhatm: targetKhatm,
    planStart: start,
  ));
  return state;
}

void main() {
  test('سرعة حقيقية: ٦٠٤ صفحة في ٢٤ يوم ← الخطة الجاية ٢٤ يوم', () async {
    final s = await _stateWith(pages: 604, spanDays: 24, readingDays: 24);
    final sug = s.nextPlanSuggestion!;
    expect(sug.derived, isTrue);
    expect(sug.days, 25);
    expect(sug.pages, 604);
    expect(sug.tookDays, 24);
    expect(sug.pace!.round(), 25);
    expect(sug.planLabel, '٦٠٤ صفحة في ٢٥ يوم');
  });

  test('قراية متجمّعة في يومين: مفيش سرعة تتقاس ← خطته زي ما هي', () async {
    final s = await _stateWith(pages: 604, spanDays: 40, readingDays: 2);
    final sug = s.nextPlanSuggestion!;
    expect(sug.derived, isFalse);
    expect(sug.days, 30);
    expect(sug.note, isNotNull);
  });

  test('ختمة خلصت في نفس اليوم: بيانات قليلة ← خطته زي ما هي', () async {
    final s = await _stateWith(pages: 604, spanDays: 1, readingDays: 1);
    final sug = s.nextPlanSuggestion!;
    expect(sug.derived, isFalse);
    expect(sug.days, 30);
    expect(sug.note, isNotNull);
  });

  test('سرعة خرافية: الحد الأدنى ٧ أيام ومكتوب ليه', () async {
    final s = await _stateWith(pages: 604, spanDays: 3, readingDays: 3);
    final sug = s.nextPlanSuggestion!;
    expect(sug.derived, isTrue);
    expect(sug.days, kMinPlanDays);
    expect(sug.note, contains('٧'));
  });

  test('خطة طويلة جدًا: الحد الأقصى ٩٠ يوم', () async {
    final s = await _stateWith(pages: 604, spanDays: 200, readingDays: 120);
    final sug = s.nextPlanSuggestion!;
    expect(sug.days, kMaxPlanDays);
    expect(sug.note, contains('٩٠'));
  });

  test('هدف ختمتين: نفس السرعة بتغطي الصفحات المضاعفة', () async {
    final s = await _stateWith(
        pages: 604, spanDays: 24, readingDays: 24, targetKhatm: 2);
    final sug = s.nextPlanSuggestion!;
    expect(sug.pages, 1208);
    expect(sug.days, 49); // ١٢٠٨ صفحة على ٢٥ في اليوم
    expect(sug.planLabel, '١٢٠٨ صفحة في ٤٩ يوم');
  });

  test('البدء بينفّذ الاقتراح فعلًا، مش الخطة القديمة', () async {
    final s = await _stateWith(pages: 604, spanDays: 24, readingDays: 24);
    expect(s.planDays, 30);
    await s.startNextKhatma();
    expect(s.planDays, 25);
    expect(s.awaitingNextKhatma, isFalse);
    expect(s.dailyTarget, (604 / 25).ceil());
  });

  test('صيغ العدّ في الاقتراح: ١، ٢، ٣-١٠، ١١+', () async {
    const one = NextPlanSuggestion(pages: 604, days: 1, derived: true);
    const two = NextPlanSuggestion(pages: 604, days: 2, derived: true);
    const five = NextPlanSuggestion(pages: 604, days: 5, derived: true);
    const thirty = NextPlanSuggestion(pages: 604, days: 30, derived: true);
    expect(one.daysLabel, 'يوم واحد');
    expect(two.daysLabel, 'يومين');
    expect(five.daysLabel, 'خمس أيام');
    expect(thirty.daysLabel, '٣٠ يوم');
    expect(one.planLabel, '٦٠٤ صفحة في يوم واحد');
    expect(two.planLabel, '٦٠٤ صفحة في يومين');
    expect(thirty.planLabel, '٦٠٤ صفحة في ٣٠ يوم');
  });

  test('كلمة «سرعتك» ماتظهرش لما الرقم يتزنق على حد', () async {
    final fast = await _stateWith(pages: 604, spanDays: 3, readingDays: 3);
    final sugFast = fast.nextPlanSuggestion!;
    expect(sugFast.clamped, isTrue);
    expect(sugFast.headline, 'أقصر خطة: ٦٠٤ صفحة في ٧ أيام');
    expect(sugFast.headline.contains('سرعتك'), isFalse);

    final slow = await _stateWith(pages: 604, spanDays: 200, readingDays: 120);
    final sugSlow = slow.nextPlanSuggestion!;
    expect(sugSlow.clamped, isTrue);
    expect(sugSlow.headline, 'أطول خطة: ٦٠٤ صفحة في ٩٠ يوم');

    final normal = await _stateWith(pages: 604, spanDays: 24, readingDays: 24);
    expect(normal.nextPlanSuggestion!.headline, 'على سرعتك: ٦٠٤ صفحة في ٢٥ يوم');

    final fallback = await _stateWith(pages: 604, spanDays: 40, readingDays: 2);
    expect(fallback.nextPlanSuggestion!.headline, 'خطتك: ٦٠٤ صفحة في ٣٠ يوم');
  });

  test('القراءة بعد الختم من غير ما يدوس تبدأ الخطة صح', () async {
    final s = await _stateWith(pages: 604, spanDays: 24, readingDays: 24);
    expect(s.awaitingNextKhatma, isTrue);
    await s.logManualSession(pages: 3, prayer: 'isha', durationSecs: 300);
    expect(s.awaitingNextKhatma, isFalse);
    expect(s.planDays, 25);
    final start = s.planStart!;
    final now = DateTime.now();
    expect(start.year, now.year);
    expect(start.month, now.month);
    expect(start.day, now.day);
  });

  test('الرقمين اللي في الكارت بيتفقوا دايمًا: الصفحات ÷ السرعة = الأيام', () async {
    for (final span in [2, 3, 4, 7, 10, 15, 24, 30, 45, 60, 89, 120, 200]) {
      final s = await _stateWith(
          pages: 604, spanDays: span, readingDays: span < 6 ? span : (span * 3 ~/ 4));
      final sug = s.nextPlanSuggestion;
      if (sug == null) continue;
      if (!sug.derived || sug.clamped) {
        // لما يرجع لخطته أو يتزنق، الكارت بيقولها صريح ومش بينسبها لسرعته.
        expect(sug.headline.contains('سرعتك'), isFalse,
            reason: 'span=$span headline=${sug.headline}');
        continue;
      }
      final implied = (sug.pages / sug.pace!).ceil();
      expect(implied, sug.days,
          reason: 'span=$span pace=${sug.pace} days=${sug.days}');
    }
  });
}
