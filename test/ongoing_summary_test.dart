import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/core/utils/hijri.dart';
import 'package:khatma_pro/shared/services/ongoing_summary.dart';

/// نص «ملخص شاشة القفل»: الهجري + الصلاة الجاية + الورد. دالة نقية، فبنختبر
/// الكلام نفسه مش قناة النظام.
void main() {
  final now = DateTime(2026, 12, 17, 15, 0);

  test('التاريخ الهجري ظاهر كعنوان', () {
    final c = OngoingSummary.compose(
      now: now,
      hijri: const HijriDate(1447, 6, 18),
      wirdDone: 4,
      wirdTarget: 8,
      nextPrayer: (name: 'العصر', at: DateTime(2026, 12, 17, 15, 39)),
      use24: false,
    );
    expect(c.title, '١٨ جمادى الآخرة ١٤٤٧');
    expect(c.body, contains('الصلاة الجاية: العصر'));
    expect(c.body, contains('وردك النهاردة: ٤ من ٨ صفحة'));
    expect(c.bigText.split('\n').length, 3);
  });

  test('بعد آخر صلاة: بيقول خلصت، مش صلاة قديمة', () {
    final c = OngoingSummary.compose(
      now: now,
      hijri: null,
      wirdDone: 0,
      wirdTarget: 8,
      nextPrayer: null,
      use24: false,
    );
    expect(c.title, 'يَسِر');
    expect(c.body, contains('خلصت صلوات النهاردة'));
  });

  test('من غير خطة: مابيدّعيش ورد مش موجود', () {
    final c = OngoingSummary.compose(
      now: now,
      hijri: const HijriDate(1447, 6, 18),
      wirdDone: 0,
      wirdTarget: 0,
      nextPrayer: (name: 'المغرب', at: DateTime(2026, 12, 17, 16, 57)),
      use24: true,
    );
    expect(c.body, contains('مفيش خطة قراءة مفتوحة'));
    expect(c.body, contains('المغرب'));
  });

  test('التحويل الهجري للأم القرى بيشتغل على تاريخ معروف', () {
    // ١٧ ديسمبر ٢٠٢٦ = ٨ رجب ١٤٤٨ في تقويم أم القرى.
    final h = toHijri(DateTime(2026, 12, 17));
    expect(h, isNotNull);
    expect(h!.year, 1448);
    expect(h.month, 7);
    expect(h.day, 8);
  });

  test('السطور لوحدها متاحة للاستخدام في الودجت', () {
    final c = OngoingSummary.compose(
      now: now,
      hijri: null,
      wirdDone: 3,
      wirdTarget: 8,
      nextPrayer: (name: 'العصر', at: DateTime(2026, 12, 17, 15, 39)),
      use24: false,
    );
    expect(c.prayerLine, startsWith('الصلاة الجاية: العصر'));
    expect(c.wirdLine, 'وردك النهاردة: ٣ من ٨ صفحة');
    expect(c.body, '${c.prayerLine} · ${c.wirdLine}');
  });
}
