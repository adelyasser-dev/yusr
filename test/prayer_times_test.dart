import 'package:flutter_test/flutter_test.dart';
import 'package:khatma_pro/features/prayer/prayer_times.dart';

/// القيم المرجعية من AlAdhan بنفس الطريقة (method=5 = الهيئة المصرية)،
/// القاهرة 30.0444, 31.2357، وتوقيت مصر +2 شتاءً و+3 صيفًا.
void main() {
  test('القاهرة ١٠ ديسمبر ٢٠٢٦ مطابقة للمرجع في حدود دقيقة', () {
    final t = computePrayerTimes(
      date: DateTime(2026, 12, 10),
      lat: 30.0444,
      lng: 31.2357,
      utcOffset: const Duration(hours: 2),
    );
    // AlAdhan: Fajr 05:08, Sunrise 06:40, Dhuhr 11:48, Asr 14:37, Maghrib 16:56, Isha 18:18
    void near(DateTime got, int h, int m, String label) {
      final want = DateTime(2026, 12, 10, h, m);
      expect(got.difference(want).inMinutes.abs(), lessThanOrEqualTo(1),
          reason: '$label: متوقع $want وطلع $got');
    }

    near(t.fajr, 5, 8, 'الفجر');
    near(t.sunrise, 6, 40, 'الشروق');
    near(t.dhuhr, 11, 48, 'الظهر');
    near(t.asr, 14, 37, 'العصر');
    near(t.maghrib, 16, 56, 'المغرب');
    near(t.isha, 18, 18, 'العشاء');
  });

  test('الترتيب منطقي والصلوات في نفس اليوم', () {
    final t = computePrayerTimes(
      date: DateTime(2026, 6, 15),
      lat: 30.0444,
      lng: 31.2357,
      utcOffset: const Duration(hours: 3),
    );
    final five = t.five;
    for (var i = 1; i < five.length; i++) {
      expect(five[i].at.isAfter(five[i - 1].at), isTrue,
          reason: '${five[i].name} بعد ${five[i - 1].name}');
    }
    expect(t.fajr.hour, inInclusiveRange(3, 5));
    expect(t.isha.hour, inInclusiveRange(19, 21));
  });

  test('nextAfter بيرجّع الصلاة الجاية بس', () {
    final t = computePrayerTimes(
      date: DateTime(2026, 12, 10),
      lat: 30.0444,
      lng: 31.2357,
      utcOffset: const Duration(hours: 2),
    );
    expect(t.nextAfter(DateTime(2026, 12, 10, 4, 0))!.name, 'الفجر');
    expect(t.nextAfter(DateTime(2026, 12, 10, 12, 0))!.name, 'العصر');
    expect(t.nextAfter(DateTime(2026, 12, 10, 23, 0)), isNull);
  });
}
