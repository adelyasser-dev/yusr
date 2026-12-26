import 'package:flutter_test/flutter_test.dart';
import 'package:khatma_pro/features/analytics/weekly_report.dart';
import 'package:khatma_pro/shared/models/models.dart';

DailyLog _log(String key, int pages, [Map<String, int> byPrayer = const {}]) =>
    DailyLog(
      dateKey: key,
      ramadanDay: 1,
      totalPages: pages,
      totalSessions: 1,
      totalDurationSecs: 600,
      pagesByPrayer: byPrayer,
    );

void main() {
  final today = DateTime(2026, 12, 10);

  test('سبعة أيام، الأقدم الأول وآخرهم النهاردة', () {
    final r = WeeklyReport.build(logs: {}, today: today);
    expect(r.days.length, 7);
    expect(r.days.first.dateKey, '2026-12-04');
    expect(r.days.last.dateKey, '2026-12-10');
  });

  test('المجموع وأيام القراءة وأحسن يوم', () {
    final r = WeeklyReport.build(today: today, logs: {
      '2026-12-04': _log('2026-12-04', 5),
      '2026-12-07': _log('2026-12-07', 12),
      '2026-12-10': _log('2026-12-10', 8),
    });
    expect(r.totalPages, 25);
    expect(r.daysRead, 3);
    expect(r.bestPages, 12);
    expect(r.bestDayKey, '2026-12-07');
    expect(r.avgPages, 8);
  });

  test('يوم بره الأسبوع مش بيتحسب', () {
    final r = WeeklyReport.build(today: today, logs: {
      '2026-12-03': _log('2026-12-03', 40), // قبل الأسبوع بيوم
      '2026-12-10': _log('2026-12-10', 4),
    });
    expect(r.totalPages, 4);
    expect(r.daysRead, 1);
  });

  test('تقسيم الصلوات بيتجمع على الأسبوع', () {
    final r = WeeklyReport.build(today: today, logs: {
      '2026-12-09': _log('2026-12-09', 6, {'fajr': 2, 'isha': 4}),
      '2026-12-10': _log('2026-12-10', 5, {'fajr': 3, 'isha': 2}),
    });
    expect(r.byPrayer['fajr'], 5);
    expect(r.byPrayer['isha'], 6);
    expect(WeeklyReport.prayerLabel('fajr'), 'الفجر');
  });

  test('أسبوع فاضي مش بيكسر حاجة', () {
    final r = WeeklyReport.build(logs: {}, today: today);
    expect(r.totalPages, 0);
    expect(r.avgPages, 0);
    expect(r.bestPages, 0);
    expect(r.bestDayKey, isNull);
    expect(r.maxBarPages, 0);
  });

  test('أول يوم في الشهر بيتحسب صح', () {
    final r = WeeklyReport.build(logs: {}, today: DateTime(2026, 12, 1));
    expect(r.days.first.dateKey, '2026-11-25');
    expect(r.days.last.dateKey, '2026-12-01');
  });
}
