import 'dart:ui' show Offset;

import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/features/prayer/prayer_methods.dart';
import 'package:khatma_pro/features/prayer/prayer_times.dart';
import 'package:khatma_pro/features/sky/sky_scene.dart';
import 'package:khatma_pro/features/sky/sky_state.dart';
import 'package:khatma_pro/features/sky/sun_position.dart';

/// حساب موضع الشمس والقمر: بيتقارن بمواقيت التطبيق نفسها (اللي محسوبة
/// بمكتبة تانية) وبظواهر فلكية معروفة، مش بأرقام من دماغنا.
void main() {
  const cairoLat = 30.0444;
  const cairoLng = 31.2357;
  const cairoOffset = Duration(hours: 2);

  /// وقت محلي (القاهرة) → اللحظة الحقيقية بـUTC.
  DateTime utcOf(DateTime local) => DateTime.utc(
        local.year,
        local.month,
        local.day,
        local.hour,
        local.minute,
      ).subtract(cairoOffset);

  test('الشروق والغروب: الشمس على الأفق تقريبًا (انكسار جوّي)', () {
    for (final day in [
      DateTime(2026, 1, 15),
      DateTime(2026, 6, 21),
      DateTime(2026, 12, 17),
    ]) {
      final t = computePrayerTimes(
        date: day,
        lat: cairoLat,
        lng: cairoLng,
        utcOffset: cairoOffset,
        method: PrayerMethods.egyptian,
      );
      final atSunrise = sunPosition(
          at: utcOf(t.sunrise), lat: cairoLat, lng: cairoLng);
      final atMaghrib = sunPosition(
          at: utcOf(t.maghrib), lat: cairoLat, lng: cairoLng);
      expect(atSunrise.altitude, closeTo(-0.83, 1.0),
          reason: 'شروق $day: ${atSunrise.altitude}');
      expect(atMaghrib.altitude, closeTo(-0.83, 1.0),
          reason: 'مغرب $day: ${atMaghrib.altitude}');
      // الشمس بتشرق من الشرق وبتغرب من الغرب.
      expect(atSunrise.azimuth, inInclusiveRange(60, 120));
      expect(atMaghrib.azimuth, inInclusiveRange(240, 300));
    }
  });

  test('الظهر: أعلى نقطة في اليوم، والشمس جنوب القاهرة', () {
    final day = DateTime(2026, 12, 17);
    final t = computePrayerTimes(
      date: day,
      lat: cairoLat,
      lng: cairoLng,
      utcOffset: cairoOffset,
      method: PrayerMethods.egyptian,
    );
    final atDhuhr = sunPosition(at: utcOf(t.dhuhr), lat: cairoLat, lng: cairoLng);
    expect(atDhuhr.azimuth, closeTo(180, 3));
    // أعلى من أي وقت تاني في اليوم.
    for (var m = 0; m < 24 * 60; m += 7) {
      final p = sunPosition(
        at: utcOf(DateTime(day.year, day.month, day.day)).add(Duration(minutes: m)),
        lat: cairoLat,
        lng: cairoLng,
      );
      expect(p.altitude, lessThanOrEqualTo(atDhuhr.altitude + 0.001));
    }
  });

  test('العشاء والفجر: الشمس تحت الأفق بالزاوية اللي الطريقة بتحددها', () {
    final t = computePrayerTimes(
      date: DateTime(2026, 12, 17),
      lat: cairoLat,
      lng: cairoLng,
      utcOffset: cairoOffset,
      method: PrayerMethods.egyptian,
    );
    final atIsha = sunPosition(at: utcOf(t.isha), lat: cairoLat, lng: cairoLng);
    final atFajr = sunPosition(at: utcOf(t.fajr), lat: cairoLat, lng: cairoLng);
    expect(atIsha.altitude, closeTo(-egyptIshaAngle, 1.0));
    expect(atFajr.altitude, closeTo(-egyptFajrAngle, 1.0));
    // العشاء والفجر تحت الأفق فعلاً، فالسماء لازم تكون ليل/شفق مش نهار.
    expect(sunPhaseFor(atIsha.altitude), isNot(SunPhase.day));
    expect(sunPhaseFor(atFajr.altitude), isNot(SunPhase.day));
  });

  test('كسوف كلي للشمس ١٢ أغسطس ٢٠٢٦: القمر على الشمس بالظبط', () {
    // كسوف مدريد في حدود ١٧:٤٥–١٨:٣٠ UTC؛ بنقيس لحظة الذروة.
    final at = DateTime.utc(2026, 8, 12, 18, 28);
    final sun = sunPosition(at: at, lat: 40.4168, lng: -3.7038);
    final moon = moonPosition(at: at, lat: 40.4168, lng: -3.7038);
    expect(angularSeparation(sun, moon), lessThan(1.5));
    expect(sun.altitude, greaterThan(0));
    expect(moonIlluminatedFraction(at: at, lat: 40.4168, lng: -3.7038),
        lessThan(0.01));
  });

  test('خسوف كلي للقمر ٣ مارس ٢٠٢٦: القمر مقابل الشمس، وبدر', () {
    final at = DateTime.utc(2026, 3, 3, 11, 33);
    final sun = sunPosition(at: at, lat: cairoLat, lng: cairoLng);
    final moon = moonPosition(at: at, lat: cairoLat, lng: cairoLng);
    expect(angularSeparation(sun, moon), closeTo(180, 3));
    expect(moonIlluminatedFraction(at: at, lat: cairoLat, lng: cairoLng),
        greaterThan(0.97));
    // لحظة الخسوف نهار في القاهرة، فالقمر تحت الأفق (مش هنشوفه).
    expect(sun.altitude, greaterThan(0));
    expect(moon.altitude, lessThan(0));
  });

  test('نصف الكرة الجنوبي: الشمس بتقف شمال في يونيو', () {
    final at = DateTime.utc(2026, 6, 21, 4, 50); // حوالي الظهر في جاكرتا
    final p = sunPosition(at: at, lat: -6.2088, lng: 106.8456);
    expect(p.altitude, greaterThan(45));
    final northness = p.azimuth > 180 ? 360 - p.azimuth : p.azimuth;
    expect(northness, lessThan(10));
  });

  test('الدائرة القطبية: في ديسمبر الشمس مابتطلعش في ترومسو', () {
    var maxAlt = -90.0;
    for (var m = 0; m < 24 * 60; m += 10) {
      final p = sunPosition(
        at: DateTime.utc(2026, 12, 21).add(Duration(minutes: m)),
        lat: 69.6492,
        lng: 18.9553,
      );
      if (p.altitude > maxAlt) maxAlt = p.altitude;
    }
    expect(maxAlt, lessThan(0));
    // ظلام قطبي: الشمس مابتطلعش، لكن نص النهار فيه شفق مدني — لازم يفضل
    // مش نهار، والنجوم تبان في المشهد.
    expect(sunPhaseFor(maxAlt), isNot(SunPhase.day));
    expect(skyPaletteFor(maxAlt).starOpacity, greaterThan(0.2));
  });

  test('الدائرة القطبية: وفي يونيو الشمس مابتغيبش', () {
    var minAlt = 90.0;
    for (var m = 0; m < 24 * 60; m += 10) {
      final p = sunPosition(
        at: DateTime.utc(2026, 6, 21).add(Duration(minutes: m)),
        lat: 69.6492,
        lng: 18.9553,
      );
      if (p.altitude < minAlt) minAlt = p.altitude;
    }
    expect(minAlt, greaterThan(0));
  });

  test('السمت دايمًا بين ٠ و٣٦٠، والارتفاع بين −٩٠ و٩٠', () {
    for (var i = 0; i < 200; i++) {
      final p = sunPosition(
        at: DateTime.utc(2026, 1, 1).add(Duration(minutes: i * 37)),
        lat: -45 + i * 0.4,
        lng: -180 + i * 1.7,
      );
      expect(p.azimuth, inInclusiveRange(0, 360));
      expect(p.altitude, inInclusiveRange(-90, 90));
      expect(p.altitude.isFinite, isTrue);
      expect(p.azimuth.isFinite, isTrue);
    }
  });

  test('الألوان بتتبدّل مع الارتفاع من غير ما تقفز', () {
    final day = skyPaletteFor(40);
    final dusk = skyPaletteFor(-1);
    final night = skyPaletteFor(-25);
    expect(day.starOpacity, 0);
    expect(night.starOpacity, 1.0);
    expect(dusk.starOpacity, greaterThan(0));
    expect(dusk.starOpacity, lessThan(1));
    expect(dusk.glowStrength, greaterThan(night.glowStrength));
    // النجوم مش بتظهر والشمس عالية.
    expect(skyPaletteFor(12).starOpacity, 0);
  });

  test('مراحل السماء عند الحدود الصح', () {
    expect(sunPhaseFor(-20), SunPhase.night);
    expect(sunPhaseFor(-18), SunPhase.astronomical);
    expect(sunPhaseFor(-13), SunPhase.astronomical);
    expect(sunPhaseFor(-7), SunPhase.nautical);
    expect(sunPhaseFor(-3), SunPhase.civil);
    expect(sunPhaseFor(0.5), SunPhase.golden);
    expect(sunPhaseFor(20), SunPhase.day);
  });

  test('قرص القمر: النسبة بتتحوّل لمسار سليم من غير NaN', () {
    for (final k in [0.0, 0.1, 0.25, 0.5, 0.75, 0.9, 1.0]) {
      for (final waxing in [true, false]) {
        final path = moonLitPath(Offset.zero, 10, k, waxing);
        final b = path.getBounds();
        expect(b.width.isFinite && b.height.isFinite, isTrue);
        expect(b.width, lessThanOrEqualTo(21));
        expect(b.height, lessThanOrEqualTo(21));
      }
    }
  });

  test('مشهد القاهرة ليلاً: شمس تحت الأفق وقمر ممكن فوقه', () {
    final at = DateTime.utc(2026, 12, 17, 22, 0); // ١٢ بالليل بتوقيت القاهرة
    final s = SkyState.at(at: at, lat: cairoLat, lng: cairoLng);
    expect(s.sun.altitude, lessThan(-18));
    expect(s.palette.starOpacity, 1.0);
    expect(s.phase, SunPhase.night);
  });

  test('مشهد القاهرة ظهراً: شمس فوق، نجوم مختفية', () {
    final at = DateTime.utc(2026, 6, 21, 10, 0); // ١٢ ظهر القاهرة
    final s = SkyState.at(at: at, lat: cairoLat, lng: cairoLng);
    expect(s.sun.altitude, greaterThan(70));
    expect(s.palette.starOpacity, 0);
    expect(s.sunUp, isTrue);
  });
}
