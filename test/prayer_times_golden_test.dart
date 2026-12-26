import 'package:adhan_dart/adhan_dart.dart' as adhan;
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:khatma_pro/features/prayer/prayer_methods.dart';
import 'package:khatma_pro/features/prayer/prayer_times.dart';

/// قيم حساب الهيئة المصرية زي ما هي في التطبيق من الأول، متثبتة هنا.
/// أي تغيير في الحساب لازم يفشل الاختبار ده الأول: المستخدم بيضبط ساعته
/// على المسجد، فدقيقة فرق مش تفصيلة.
const Map<String, String> _egyptianPin = {
  // التاريخ: فجر شروق ظهر عصر مغرب عشاء
  '2026-01-15': '05:21 06:52 12:04 14:57 17:17 18:38',
  '2026-03-01': '04:55 06:22 12:07 15:25 17:53 19:11',
  '2026-04-20': '03:51 05:23 11:54 15:30 18:25 19:47',
  '2026-06-21': '04:08 05:54 12:57 16:32 19:59 21:33',
  '2026-08-10': '04:44 06:19 13:01 16:37 19:42 21:07',
  '2026-09-23': '05:17 06:44 12:48 16:15 18:52 20:09',
  '2026-10-30': '04:39 06:07 11:39 14:47 17:10 18:29',
  '2026-12-16': '05:11 06:44 11:50 14:39 16:57 18:20',
};

const double _lat = 30.0444;
const double _lng = 31.2357;

String _hm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

String _line(PrayerTimes t) => [
      _hm(t.fajr),
      _hm(t.sunrise),
      _hm(t.dhuhr),
      _hm(t.asr),
      _hm(t.maghrib),
      _hm(t.isha),
    ].join(' ');

DateTime _parse(String key) {
  final p = key.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

void main() {
  tzdata.initializeTimeZones();
  final cairo = tz.getLocation('Africa/Cairo');

  Duration offsetOf(DateTime day) =>
      tz.TZDateTime(cairo, day.year, day.month, day.day).timeZoneOffset;

  test('حساب الهيئة المصرية متثبت على قيمه الحالية', () {
    for (final entry in _egyptianPin.entries) {
      final day = _parse(entry.key);
      final t = computePrayerTimes(
        date: day,
        lat: _lat,
        lng: _lng,
        utcOffset: offsetOf(day),
      );
      expect(_line(t), entry.value, reason: 'اتغير في ${entry.key}');
    }
  });

  test('اختيار المصرية صريحًا بيدي نفس الأوقات بالظبط', () {
    for (final entry in _egyptianPin.entries) {
      final day = _parse(entry.key);
      final t = computePrayerTimes(
        date: day,
        lat: _lat,
        lng: _lng,
        utcOffset: offsetOf(day),
        method: PrayerMethods.egyptian,
        adjustments: const {},
      );
      expect(_line(t), entry.value);
    }
  });

  test('فرق المصرية عن adhan egyptian في حدود دقيقتين (معلوم وموثّق)', () {
    final params = adhan.CalculationMethodParameters.egyptian();
    final names = ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'];
    final maxAbs = <String, double>{for (final n in names) n: 0};
    final at = <String, String>{};
    var worst = 0.0;

    for (var i = 0; i < 365; i++) {
      final day = DateTime(2026, 1, 1).add(Duration(days: i));
      final offset = offsetOf(day);
      final ours = computePrayerTimes(
          date: day, lat: _lat, lng: _lng, utcOffset: offset);
      final theirs = adhan.PrayerTimes(
        coordinates: const adhan.Coordinates(_lat, _lng),
        date: day,
        calculationParameters: params,
        precision: true,
      );

      final oursMap = {
        'fajr': ours.fajr,
        'sunrise': ours.sunrise,
        'dhuhr': ours.dhuhr,
        'asr': ours.asr,
        'maghrib': ours.maghrib,
        'isha': ours.isha,
      };
      final theirsMap = {
        'fajr': tz.TZDateTime.from(theirs.fajr, cairo),
        'sunrise': tz.TZDateTime.from(theirs.sunrise, cairo),
        'dhuhr': tz.TZDateTime.from(theirs.dhuhr, cairo),
        'asr': tz.TZDateTime.from(theirs.asr, cairo),
        'maghrib': tz.TZDateTime.from(theirs.maghrib, cairo),
        'isha': tz.TZDateTime.from(theirs.isha, cairo),
      };

      for (final n in names) {
        final o = oursMap[n]!;
        final oUtc = DateTime.utc(o.year, o.month, o.day, o.hour, o.minute)
            .subtract(offset);
        final diff = theirsMap[n]!.toUtc().difference(oUtc).inSeconds / 60.0;
        if (diff.abs() > maxAbs[n]!) {
          maxAbs[n] = diff.abs();
          at[n] = '${day.toIso8601String().substring(0, 10)} '
              '${_hm(o)} vs ${_hm(theirsMap[n]!)}';
        }
        if (diff.abs() > worst) worst = diff.abs();
      }
    }

    // ignore: avoid_print
    print('=== known divergence vs adhan egyptian (Cairo 2026) ===');
    for (final n in names) {
      // ignore: avoid_print
      print('$n: ${maxAbs[n]!.toStringAsFixed(2)} min at ${at[n]}');
    }

    // الفرق معروف: حساب التطبيق تقريب منخفض الدقة، وadhan بيستخدم Meeus.
    // سقفنا هنا دقيقتين عشان الاختبار يمسك أي انحراف جديد مش الفرق المعروف.
    expect(worst, lessThanOrEqualTo(2.0));
  });

  test('الطرق التسعة التانية بتتحسب وبتطلع أوقات معقولة', () {
    final day = DateTime(2026, 12, 16);
    final offset = offsetOf(day);
    final egyptian = computePrayerTimes(
        date: day, lat: _lat, lng: _lng, utcOffset: offset);

    for (final m in PrayerMethods.all) {
      final t = computePrayerTimes(
        date: day,
        lat: _lat,
        lng: _lng,
        utcOffset: offset,
        method: m.key,
      );
      expect(t.fajr.isBefore(t.sunrise), isTrue, reason: m.key);
      expect(t.sunrise.isBefore(t.dhuhr), isTrue, reason: m.key);
      expect(t.dhuhr.isBefore(t.asr), isTrue, reason: m.key);
      expect(t.asr.isBefore(t.maghrib), isTrue, reason: m.key);
      expect(t.maghrib.isBefore(t.isha), isTrue, reason: m.key);
      // كل الطرق بتتفق في نفس اليوم في حدود ساعة إلا الفجر والعشاء
      // (الزوايا مختلفة بطبيعتها).
      expect(t.dhuhr.difference(egyptian.dhuhr).inMinutes.abs(),
          lessThanOrEqualTo(10),
          reason: '${m.key} dhuhr');
      expect(t.maghrib.difference(egyptian.maghrib).inMinutes.abs(),
          lessThanOrEqualTo(10),
          reason: '${m.key} maghrib');
    }
    expect(PrayerMethods.all.length, 10);
  });

  test('تعديل الدقايق بيتطبق على الطريقة المصرية وغيرها', () {
    final day = DateTime(2026, 12, 16);
    final offset = offsetOf(day);
    for (final key in [PrayerMethods.egyptian, 'umm_al_qura']) {
      final base = computePrayerTimes(
          date: day, lat: _lat, lng: _lng, utcOffset: offset, method: key);
      final shifted = computePrayerTimes(
        date: day,
        lat: _lat,
        lng: _lng,
        utcOffset: offset,
        method: key,
        adjustments: const {'fajr': 3, 'isha': -4},
      );
      expect(shifted.fajr.difference(base.fajr).inMinutes, 3, reason: key);
      expect(shifted.isha.difference(base.isha).inMinutes, -4, reason: key);
      expect(shifted.dhuhr, base.dhuhr, reason: key);
    }
  });
}
