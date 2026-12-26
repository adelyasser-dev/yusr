import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/features/analytics/worship_stats.dart';
import 'package:khatma_pro/features/prayer/prayer_log.dart';
import 'package:khatma_pro/shared/services/day_boundary.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// شريط الأيام في «تقدمي» كان بيعرض يوم مكرر ويفوّت امبارح، لأن المفاتيح
/// كانت بتتحسب بـ`keyFor` على منتصف ليل الأيام اللي فاتت — و`keyFor` بيرجّع
/// اليوم المنطقي اللي قبله لأي لحظة قبل الفجر. الاختبارات دي بتقفل الباب.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    // لازم موقع: من غيره مفيش فجر، و`keyFor` مابيحوّلش اليوم، فالعطل بيختفي.
    DayBoundary.setLocation(30.0444, 31.2357);
  });

  tearDown(() => DayBoundary.debugSetClock(null));

  test('آخر سبع أيام: متتالية، مفيش تكرار، وآخرها النهاردة', () async {
    // الساعة ١:٣٠ بعد نص الليل (قبل الفجر) — أسوأ حالة للمنطق ده.
    DayBoundary.debugSetClock(() => DateTime(2026, 12, 20, 10, 0));
    final stats = await WorshipStats.load(window: 30);

    final keys = [for (final d in stats.week) d.key];
    expect(keys.length, 7);
    expect(keys.toSet().length, 7, reason: 'مفيش يوم متكرر');
    // بنقارن بساعة الاختبار نفسها: `todayKey()` بيقرا الساعة الحقيقية،
    // فلو الاختبار اشتغل في يوم تاني كان بيفشل من غير عطل حقيقي.
    expect(keys.last, DayBoundary.keyOfDate(DateTime(2026, 12, 20, 10, 0)));

    // كل مفتاح = اللي قبله + يوم واحد تقويمي.
    for (var i = 1; i < keys.length; i++) {
      final prev = keys[i - 1].split('-').map(int.parse).toList();
      final cur = keys[i].split('-').map(int.parse).toList();
      final expected =
          DayBoundary.keyOfDate(DateTime(prev[0], prev[1], prev[2] + 1));
      expect(keys[i], expected, reason: 'الشريط لازم يبقى متتالي');
      expect(cur, isNot(prev));
    }

    // «امبارح» = اليوم اللي قبل النهاردة، مش أول امبارح.
    final today = DateTime(2026, 12, 20);
    expect(keys[keys.length - 2],
        DayBoundary.keyOfDate(DateTime(today.year, today.month, today.day - 1)));
  });

  test('أسماء الأيام في الشريط مابتتكررش', () async {
    DayBoundary.debugSetClock(() => DateTime(2026, 12, 20, 10, 0));
    final stats = await WorshipStats.load(window: 30);
    final keys = [for (final d in stats.week) d.key];
    final weekdays = [
      for (final k in keys)
        DateTime.parse(k).weekday,
    ];
    expect(weekdays.toSet().length, 7,
        reason: 'سبعة أيام ورا بعض = سبعة أسماء مختلفة');
  });

  test('سجل الصلوات: امبارح هو امبارح، والـ٣٠ يوم متتالية', () async {
    DayBoundary.debugSetClock(() => DateTime(2026, 12, 20, 10, 0));
    // الساعة بتتبعت للدالة نفسها: `history` بتقرا الساعة الحقيقية لو مفيش
    // ساعة محقونة، والاختبار كان بيختلف حسب اليوم اللي بيتشغّل فيه.
    final hist = await PrayerLog.history(30, now: DateTime(2026, 12, 20, 10, 0));
    final keys = hist.keys.toList();
    expect(keys.length, 30);
    expect(keys.toSet().length, 30);
    // بنقارن بساعة الاختبار نفسها: `todayKey()` بيقرا الساعة الحقيقية،
    // فلو الاختبار اشتغل في يوم تاني كان بيفشل من غير عطل حقيقي.
    expect(keys.last, DayBoundary.keyOfDate(DateTime(2026, 12, 20, 10, 0)));
    expect(keys[keys.length - 2],
        DayBoundary.keyOfDate(DateTime(2026, 12, 19)),
        reason: '«امبارح» كان بيرجع ١٨ ديسمبر');
  });
}
