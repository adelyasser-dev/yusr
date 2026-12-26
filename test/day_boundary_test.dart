import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/features/prayer/prayer_times.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/shared/services/day_boundary.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// حدود اليوم: اليوم بيبدأ بالفجر، مش بنص الليل.
///
/// القاهرة (٣٠.٠٤، ٣١.٢٤) هي المرجع، والتواريخ ثابتة عشان النتيجة تبقى
/// قابلة للتكرار في أي يوم يتشغّل فيه الاختبار.
const double cairoLat = 30.0444;
const double cairoLng = 31.2357;

DateTime _at(int y, int m, int d, int h, int min) => DateTime(y, m, d, h, min);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    DayBoundary.debugReset();
  });

  test('قبل الفجر لسه امبارح، وبعده النهاردة', () {
    DayBoundary.setLocation(cairoLat, cairoLng);
    final day = DateTime(2026, 12, 12);
    final fajr = DayBoundary.fajrOf(day)!;

    expect(DayBoundary.keyFor(fajr.subtract(const Duration(minutes: 1))),
        '2026-12-11');
    expect(DayBoundary.keyFor(fajr.add(const Duration(minutes: 1))),
        '2026-12-12');
    // نص الليل نفسه: لسه امبارح
    expect(DayBoundary.keyFor(_at(2026, 12, 12, 0, 0)), '2026-12-11');
    expect(DayBoundary.keyFor(_at(2026, 12, 12, 0, 30)), '2026-12-11');
    // بعد المغرب والعشاء: نفس اليوم
    expect(DayBoundary.keyFor(_at(2026, 12, 12, 23, 59)), '2026-12-12');
  });

  test('العشاء بعد نص الليل بتتحسب على اليوم اللي قبلها', () {
    DayBoundary.setLocation(cairoLat, cairoLng);
    // صلاة العشاء الساعة ١٢:٤٠ بعد نص الليل يوم ١٢ → تتحسب ١١
    expect(DayBoundary.keyFor(_at(2026, 12, 12, 0, 40)), '2026-12-11');
    // وصلّى الفجر الساعة ٥:٣٠ → بقى يوم ١٢
    expect(DayBoundary.keyFor(_at(2026, 12, 12, 5, 30)), '2026-12-12');
  });

  test('بداية اليوم ونهايته من نفس الحدود', () {
    DayBoundary.setLocation(cairoLat, cairoLng);
    final at = _at(2026, 12, 12, 1, 0); // لسه في يوم ١١
    expect(DayBoundary.keyFor(at), '2026-12-11');
    expect(DayBoundary.startOfDay(at), DayBoundary.fajrOf(DateTime(2026, 12, 11)));
    expect(DayBoundary.endOfDay(at), DayBoundary.fajrOf(DateTime(2026, 12, 12)));
    // اليوم اللي بعده يبدأ من نفس اللحظة اللي اليوم ده بيقف عندها
    expect(DayBoundary.startOfDay(DayBoundary.endOfDay(at)),
        DayBoundary.endOfDay(at));
  });

  test('مفيش موقع: الرجوع لنص الليل، ومعلوم ومصرّح بيه', () {
    expect(DayBoundary.hasLocation, isFalse);
    expect(DayBoundary.usingFallback, isTrue);
    expect(DayBoundary.keyFor(_at(2026, 12, 12, 0, 30)), '2026-12-12');
    expect(DayBoundary.fajrOf(DateTime(2026, 12, 12)), isNull);
  });

  test('خط عرض عالي: الفجر مش موثوق، فالرجوع لنص الليل', () {
    // ترومسو: الشمس مش بتطلع في ديسمبر، فمفيش فجر حقيقي
    DayBoundary.setLocation(78.22, 15.65);
    expect(DayBoundary.fajrOf(DateTime(2026, 12, 12)), isNull);
    expect(DayBoundary.keyFor(_at(2026, 12, 12, 0, 30)), '2026-12-12');
    // لندن (٥١.٥) لسه جوه الحد، فالفجر بيتحسب عادي
    DayBoundary.setLocation(51.5, -0.12);
    expect(DayBoundary.fajrOf(DateTime(2026, 12, 12)), isNotNull);
  });

  test('تغيير الموقع بيمسح الحساب القديم ومابيقلبش اليوم', () {
    DayBoundary.setLocation(cairoLat, cairoLng);
    final before = DayBoundary.fajrOf(DateTime(2026, 12, 12))!;
    DayBoundary.setLocation(31.2, 29.9); // إسكندرية
    final after = DayBoundary.fajrOf(DateTime(2026, 12, 12))!;
    expect(after, isNot(before));
    // الفرق دقايق، فاليوم المنطقي نفسه مابيتغيّرش
    expect((after.difference(before)).inMinutes.abs(), lessThan(20));
    expect(DayBoundary.keyFor(_at(2026, 12, 12, 12, 0)), '2026-12-12');
  });

  test('يوم تغيير الساعة: النتيجة ثابتة ومفيش يوم بيتكرر', () {
    DayBoundary.setLocation(cairoLat, cairoLng);
    // مصر بتغيّر الساعة آخر خميس في أكتوبر، الساعة ٢٤:٠٠
    for (final day in [
      DateTime(2026, 10, 29),
      DateTime(2026, 10, 30),
      DateTime(2026, 4, 24),
      DateTime(2026, 4, 25),
    ]) {
      final k1 = DayBoundary.keyFor(day);
      final k2 = DayBoundary.keyFor(day);
      expect(k1, k2);
      // الفجر في اليوم ده لازم يكون جوه اليوم الميلادي
      expect(DayBoundary.fajrOf(day)!.day, day.day);
      // ومفتاح اليوم لازم يكون نفس تاريخ اليوم أو اللي قبله بس
      // مهم: الحساب بيتحرك بالتقويم مش بمدة ٢٤ ساعة، عشان يوم تغيير الساعة
      // ماينتجش تاريخ غلط.
      expect(k1 == DayBoundary.keyOfDate(day) ||
          k1 == DayBoundary.keyOfDate(DateTime(day.year, day.month, day.day - 1)),
          isTrue);
    }
  });

  test('المفتاح بيتكتب في التخزين للودجت', () async {
    DayBoundary.setLocation(cairoLat, cairoLng);
    await DayBoundary.publish();
    final p = await SharedPreferences.getInstance();
    expect(p.getString(DayBoundary.prefsKey), DayBoundary.todayKey());
  });

  test('AppState بياخد اليوم من نفس المصدر', () async {
    final p = await SharedPreferences.getInstance();
    await p.setDouble('prayer_lat', cairoLat);
    await p.setDouble('prayer_lng', cairoLng);
    await DayBoundary.loadLocation();
    final state = AppState();
    await state.init();
    expect(state.todayKey, DayBoundary.todayKey());
    expect(state.todayLog.dateKey, DayBoundary.todayKey());
  });

  test('الفجر بيتحسب من مواقيت التطبيق نفسها، مش رقم ثابت', () {
    DayBoundary.setLocation(cairoLat, cairoLng);
    for (final d in [DateTime(2026, 1, 15), DateTime(2026, 6, 15)]) {
      final expected = computePrayerTimes(
        date: d,
        lat: cairoLat,
        lng: cairoLng,
        utcOffset: d.timeZoneOffset,
      ).fajr;
      expect(DayBoundary.fajrOf(d), expected);
    }
    // الشتا والفجر بيختلفوا، فمش ساعة ثابتة
    expect(DayBoundary.fajrOf(DateTime(2026, 1, 15))!.hour,
        isNot(DayBoundary.fajrOf(DateTime(2026, 6, 15))!.hour));
  });

  test('صفحة تتسجّل الساعة ١٢:٣٠ بالليل بتتحسب على امبارح', () async {
    final p = await SharedPreferences.getInstance();
    await p.setDouble('prayer_lat', cairoLat);
    await p.setDouble('prayer_lng', cairoLng);
    await DayBoundary.loadLocation();
    // الساعة ١٢:٣٠ بالليل يوم ١٢ — لسه في يوم ١١
    DayBoundary.debugSetClock(() => DateTime(2026, 12, 12, 0, 30));

    final state = AppState();
    await state.init();
    await state.updateSettings(state.settings.copyWith(
      planStart: DateTime(2026, 12, 1),
      planDays: 30,
    ));

    expect(state.todayKey, '2026-12-11');
    final err = await state.logManualSession(
        pages: 4, prayer: 'isha', durationSecs: 600);
    expect(err, isNull);
    expect(state.todayLog.dateKey, '2026-12-11');
    expect(state.todayLog.totalPages, 4);
    expect(state.allPages, 4);

    // وبعد الفجر (٦:٠٠) بيبقى يوم جديد
    DayBoundary.debugSetClock(() => DateTime(2026, 12, 12, 6, 0));
    expect(state.todayKey, '2026-12-12');
    expect(state.todayLog.totalPages, 0);
  });
}
