import 'package:flutter_test/flutter_test.dart';
import 'package:khatma_pro/features/hifz/hifz_plan.dart';

/// قواعد خطة الحفظ: تلات أعمدة، الراحة بمراجعة مضاعفة، والآية ما تتقسمش على
/// يومين.
void main() {
  // مصحف صغير للاختبار: ٦ صفحات، كل صفحة ٣ آيات.
  List<String> keysOfPage(int p) =>
      <String>['1:${(p - 1) * 3 + 1}', '1:${(p - 1) * 3 + 2}', '1:${(p - 1) * 3 + 3}'];

  HifzPlanConfig cfg({
    int pagesPerDay = 2,
    Set<int> weekdays = const <int>{1, 2, 3, 4, 6, 7},
    DateTime? start,
    List<int> scope = const <int>[1, 2, 3, 4, 5, 6],
  }) =>
      HifzPlanConfig(
        scopePages: scope,
        pagesPerDay: pagesPerDay,
        memoriseWeekdays: weekdays,
        startDate: start ?? DateTime(2026, 12, 14), // الاثنين
      );

  test('الجديد بيمشي على الصفحات بالترتيب وبيخلص', () {
    final plan = HifzPlan.build(config: cfg(), verseKeysOfPage: keysOfPage);
    final newPages = plan.days.expand((d) => d.newPages).toList();
    expect(newPages, <int>[1, 2, 3, 4, 5, 6]);
    expect(plan.finishDate, isNotNull);
  });

  test('مفيش آية بتتكرر في يومين (الآية كاملة في يوم واحد)', () {
    final plan = HifzPlan.build(config: cfg(), verseKeysOfPage: keysOfPage);
    final seen = <String>{};
    for (final day in plan.newVerseKeysPerDay) {
      for (final k in day) {
        expect(seen.contains(k), isFalse, reason: 'الآية $k اتكررت');
        seen.add(k);
      }
    }
    expect(seen.length, 18); // ٦ صفحات × ٣ آيات
  });

  test('يوم الراحة: مفيش جديد ولا ربط، والمراجعة مضاعفة', () {
    final plan = HifzPlan.build(
        config: cfg(scope: List<int>.generate(20, (i) => i + 1)),
        verseKeysOfPage: keysOfPage);
    final rest = plan.days.where((d) => d.isRest).toList();
    expect(rest, isNotEmpty);
    for (final d in rest) {
      expect(d.date.weekday, 5); // الجمعة
      expect(d.newPages, isEmpty);
      expect(d.linkPages, isEmpty);
      expect(d.reviewPages.length, lessThanOrEqualTo(4)); // ٢ × ٢
    }
  });

  test('الربط بياخد من أيام الحفظ اللي فاتت', () {
    final plan = HifzPlan.build(
        config: cfg(pagesPerDay: 1, scope: const <int>[1, 2, 3, 4, 5, 6, 7, 8]),
        verseKeysOfPage: keysOfPage);
    final third = plan.days.where((d) => !d.isRest).toList()[2];
    expect(third.newPages, <int>[3]);
    expect(third.linkPages, <int>[1, 2]); // آخر يومين
  });

  test('الآية اللي بتتقسم على صفحتين ما بتبدأش يوم جديد', () {
    // صفحة ٢ بتبدأ بنفس آية آخر صفحة ١: يعني الآية دي مكمّلة.
    List<String> spanning(int p) {
      if (p == 1) return <String>['2:1', '2:2'];
      if (p == 2) return <String>['2:2', '2:3'];
      return <String>['2:${p + 1}', '2:${p + 2}'];
    }

    final plan = HifzPlan.build(
      config: cfg(pagesPerDay: 1, scope: const <int>[1, 2, 3]),
      verseKeysOfPage: spanning,
    );
    final days = plan.days.where((d) => !d.isRest).toList();
    expect(days[0].newVerseKeysForTest(plan, 0), contains('2:2'));
    expect(days[1].newVerseKeysForTest(plan, 1), isNot(contains('2:2')));
  });

  test('نطاق فاضي ما بيكسرش', () {
    final plan = HifzPlan.build(
        config: cfg(scope: const <int>[]), verseKeysOfPage: keysOfPage);
    expect(plan.days, isEmpty);
    expect(plan.finishDate, isNull);
  });
}

extension on HifzDay {
  List<String> newVerseKeysForTest(HifzPlan plan, int index) =>
      plan.newVerseKeysPerDay[index];
}
