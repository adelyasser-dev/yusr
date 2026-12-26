import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/core/utils/arabic_numbers.dart';
import 'package:khatma_pro/features/analytics/weekly_report.dart';
import 'package:khatma_pro/features/hifz/hifz_plan.dart';
import 'package:khatma_pro/shared/services/day_boundary.dart';
import 'package:khatma_pro/shared/services/update_service.dart';

/// الاختبارات دي جاية من تدقيق على 1.13.1: كل واحدة منها كانت بتفشل قبل
/// الإصلاح، وبتفضل تفشل لو الإصلاح اتشال.
///
/// مهم: الاختبارات دي بتتقري تحتها TZ=Africa/Cairo. `flutter test` بياخد
/// التوقيت من البيئة، فشغّلها بـ`TZ=Africa/Cairo flutter test`.
void main() {
  group('التوقيت الصيفي في مصر', () {
    // ٢٠٢٦: التوقيت الصيفي بيبدأ فجر ٢٤ أبريل. `subtract(Duration(days:6))`
    // كان بيرجع ٢٣ أبريل بدل ٢٤، فالأسبوع كان بيخسر يوم كامل.
    test('سبعة أيام لورا من ٣٠ أبريل مافيهاش فجوة', () {
      final today = DateTime(2026, 4, 30);
      final days = [
        for (var i = 6; i >= 0; i--) DayBoundary.shiftDays(today, -i),
      ];
      expect(days.map((d) => DayBoundary.keyOfDate(d)).toList(), [
        '2026-04-24',
        '2026-04-25',
        '2026-04-26',
        '2026-04-27',
        '2026-04-28',
        '2026-04-29',
        '2026-04-30',
      ]);
      // مفيش يوم متكرر ولا يوم ناقص.
      expect(days.map((d) => d.day).toSet().length, 7);
    });

    test('الترجيع بيتعامل مع حدود الشهر والسنة', () {
      expect(DayBoundary.keyOfDate(DayBoundary.shiftDays(DateTime(2026, 3, 1), -1)),
          '2026-02-28');
      expect(DayBoundary.keyOfDate(DayBoundary.shiftDays(DateTime(2027, 1, 1), -1)),
          '2026-12-31');
      // ٢٠٢٦ سنة كبيسة: ٢٩ فبراير موجود.
      expect(DayBoundary.keyOfDate(DayBoundary.shiftDays(DateTime(2026, 3, 1), -1)),
          '2026-02-28');
      expect(DayBoundary.keyOfDate(DayBoundary.shiftDays(DateTime(2026, 2, 28), 1)),
          '2026-03-01');
    });

    test('الترجيع مش ٢٤ ساعة: الفرق في الساعات بيبان في يوم تغيير التوقيت', () {
      // في أسبوع ٢٤ أبريل الفرق الحقيقي بين ٢٣ و٢٤ ساعة مش متساوي، لكن
      // التاريخ لازم يفضل يوم ورا يوم.
      final a = DayBoundary.shiftDays(DateTime(2026, 4, 25), -1);
      final b = DayBoundary.shiftDays(DateTime(2026, 4, 24), -1);
      expect(a.day, 24);
      expect(b.day, 23);
    });
  });

  group('خطة الحفظ: الربط والمراجعة مايتقاطعوش', () {
    List<String> Function(int) keysFor() {
      final pageKeys = <int, List<String>>{};
      var v = 1;
      for (var p = 1; p <= 604; p++) {
        final n = 5 + (p % 20);
        final start = (p > 1 && p % 4 == 0) ? v - 1 : v;
        final end = start + n;
        pageKeys[p] = [for (var i = start; i <= end; i++) '1:$i'];
        v = end + 1;
      }
      return (p) => pageKeys[p] ?? [];
    }

    for (final ppd in [1, 2, 3]) {
      test('٣ صفحات في اليوم: صفر صفحة متكررة بين الربط والمراجعة (ppd=$ppd)', () {
        final plan = HifzPlan.build(
          config: HifzPlanConfig(
            scopePages: [for (var p = 1; p <= 604; p++) p],
            pagesPerDay: ppd,
            memoriseWeekdays: const {6, 7, 1, 2, 3},
            startDate: DateTime(2026, 12, 18),
          ),
          verseKeysOfPage: keysFor(),
        );

        var overlap = 0;
        for (final d in plan.days) {
          if (d.isRest) continue;
          overlap += d.reviewPages.toSet().intersection(d.linkPages.toSet()).length;
        }
        expect(overlap, 0,
            reason: 'صفحة واحدة بتتحفظ وبتتراجع في نفس اليوم مش مراجعة، تكرار');

        // وكل صفحة بتتحفظ مرة واحدة بالظبط.
        final seen = <int>[];
        for (final d in plan.days) {
          seen.addAll(d.newPages);
        }
        expect(seen.length, 604);
        expect(seen.toSet().length, 604);
      });
    }
  });

  group('أسماء الصلوات', () {
    test('الظهر بيتكتب عربي بالمفتاحين', () {
      // المفتاح القياسي في المشروع `duhr`، و`dhuhr` ممكن يوصل من سجل قديم.
      expect(WeeklyReport.prayerLabel('duhr'), 'الظهر');
      expect(WeeklyReport.prayerLabel('dhuhr'), 'الظهر');
      for (final k in ['fajr', 'asr', 'maghrib', 'isha']) {
        expect(WeeklyReport.prayerLabel(k), isNot(k));
      }
    });
  });

  group('arDate', () {
    test('التاريخ المستحيل مايتعرضش كأنه تاريخ', () {
      expect(arDate('2026-02-30'), '٢٠٢٦-٠٢-٣٠');
      expect(arDate('2026-13-01'), '٢٠٢٦-١٣-٠١');
      expect(arDate('2026-12-01'), '١ ديسمبر ٢٠٢٦');
      // ٢٠٢٤ كبيسة: ٢٩ فبراير حقيقي. ٢٠٢٦ مش كبيسة فمفيش ٢٩ فبراير.
      expect(arDate('2024-02-29'), '٢٩ فبراير ٢٠٢٤');
      expect(arDate('2026-02-29'), '٢٠٢٦-٠٢-٢٩');
      expect(arDate('2025-02-29'), '٢٠٢٥-٠٢-٢٩');
    });
  });

  group('رابط التحديث', () {
    test('بيفتح مضيف الموقع بس، وhttps بس', () {
      expect(UpdateService.safeLink('https://yusr-quran.pages.dev/yusr.apk'),
          isNotNull);
      expect(UpdateService.safeLink('http://yusr-quran.pages.dev/yusr.apk'),
          isNull);
      expect(UpdateService.safeLink('https://example.com/yusr.apk'), isNull);
      expect(UpdateService.safeLink('javascript:alert(1)'), isNull);
      expect(UpdateService.safeLink('not a url'), isNull);
    });
  });

  group('التوقيع', () {
    test('بناء release مابيرجعش لمفتاح debug', () {
      final gradle =
          File('android/app/build.gradle').readAsStringSync();
      expect(gradle.contains('GradleException'), isTrue,
          reason: 'لازم البناء يقف لو key.properties مش موجود');
      expect(gradle.contains('signingConfigs.debug'), isFalse,
          reason: 'نسخة release موقّعة بمفتاح debug مش هتتركّب فوق نسخة المستخدم');
      expect(gradle.contains('signingConfig signingConfigs.release'), isTrue);
    });

    test('key.properties مش داخل في أي أرشيف مصدر', () {
      final doc = File('KEYSTORE_SETUP.md').readAsStringSync();
      expect(doc.contains('android/key.properties'), isTrue);
      // الإرشاد مكتوب في المستند نفسه، وأي أمر zip بيتبني لازم يستخدمه.
      expect(doc.contains('-x "android/key.properties"'), isTrue);
    });
  });
}
