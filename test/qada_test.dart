import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/features/prayer/prayer_log.dart';
import 'package:khatma_pro/shared/services/day_boundary.dart';

/// عدّاد الفوائت: الحسبة اللي بتتكتب لوحدها، والزيادة والنقصان بالإيد،
/// وسدّ الفائتة بتسجيل أو قضاء.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const cairoLat = 30.0444;
  const cairoLng = 31.2357;

  Map<String, Object> base() => <String, Object>{
        'prayer_lat': cairoLat,
        'prayer_lng': cairoLng,
      };

  setUp(() {
    SharedPreferences.setMockInitialValues(base());
    // الساعة مثبّتة: `setPrayed` و`setQada` بيحسبوا لوحدهم بعد التعديل.
    DayBoundary.debugSetClock(() => DateTime(2026, 12, 21, 6, 0));
  });

  tearDown(() => DayBoundary.debugSetClock(null));

  /// إحنا في ٦ الصبح يوم ٢١ ديسمبر: نهار ٢٠ ديسمبر كامل خلص (بما فيه العشاء
  /// اللي بيخلص بفجر ٢١)، وفجر النهاردة لسه وقته مفتوح.
  final morning = DateTime(2026, 12, 21, 6, 0);
  const past = '2026-12-20';

  Future<Map<String, dynamic>> raw(String key) async {
    final p = await SharedPreferences.getInstance();
    final s = p.getString(key);
    return s == null ? {} : jsonDecode(s) as Map<String, dynamic>;
  }

  test('اليوم اللي خلص من غير تسجيل بيتحسب مرة واحدة', () async {
    final first = await PrayerLog.accrue(now: morning);
    expect(first, [1, 1, 1, 1, 1]);

    // نفس الحسبة تاني مابتضاعفش.
    final second = await PrayerLog.accrue(now: morning);
    expect(second, [1, 1, 1, 1, 1]);
    expect(await PrayerLog.fawaet(), [1, 1, 1, 1, 1]);
  });

  test('النهاردة مابتتحسبش قبل ما وقت الصلاة يخلص', () async {
    // فجر النهاردة وقته لسه مفتوح، فمفيش فائتة زيادة.
    final f = await PrayerLog.accrue(now: morning);
    expect(f, [1, 1, 1, 1, 1]);

    // بعد ما شروق النهاردة عدّى، فجره بيتحسب.
    final later = await PrayerLog.accrue(now: DateTime(2026, 12, 21, 9, 0));
    expect(later[0], 2, reason: 'فجر امبارح + فجر النهاردة');
    expect(later[1], 1, reason: 'الظهر لسه ماجاش');
  });

  test('وقت العشاء بيمتد لفجر اليوم اللي بعده', () async {
    // ٠٠:٣٠ — فجر ٢١ لسه ماجاش، فالعشاء بتاع ٢٠ وقته مفتوح مش فائت.
    final f = await PrayerLog.accrue(now: DateTime(2026, 12, 21, 0, 30));
    expect(f, [1, 1, 1, 1, 0]);
  });

  test('مفيش موقع = مفيش فوائت', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final f = await PrayerLog.accrue(now: morning);
    expect(f, [0, 0, 0, 0, 0]);
  });

  test('الزيادة والنقصان بالإيد، والنقصان بيقف عند صفر', () async {
    await PrayerLog.addFawaet(1, 1);
    await PrayerLog.addFawaet(1, 1);
    expect((await PrayerLog.fawaet())[1], 2);

    await PrayerLog.addFawaet(1, -1);
    expect((await PrayerLog.fawaet())[1], 1);

    await PrayerLog.addFawaet(1, -1);
    await PrayerLog.addFawaet(1, -1);
    expect((await PrayerLog.fawaet())[1], 0, reason: 'مفيش فائتة سالبة');

    // النقصان معناه «قضيتها»، فبيتسجّل التاريخ.
    expect(await PrayerLog.lastQadaAt(), isNotNull);
  });

  test('تسجيل إنه صلّاها في وقتها بيشيل الفائتة', () async {
    await PrayerLog.accrue(now: morning);
    expect(await PrayerLog.fawaet(), [1, 1, 1, 1, 1]);

    await PrayerLog.setPrayed(past, 2, true);
    expect(await PrayerLog.fawaet(), [1, 1, 0, 1, 1]);

    // وشيل العلامة بيرجّعها، لأن وقتها كان خلص فعلًا.
    await PrayerLog.setPrayed(past, 2, false);
    expect(await PrayerLog.fawaet(), [1, 1, 1, 1, 1]);
  });

  test('القضاء بينقص العدّاد ويسجّل التاريخ', () async {
    await PrayerLog.accrue(now: morning);
    await PrayerLog.setQada(past, 0, true);
    expect(await PrayerLog.fawaet(), [0, 1, 1, 1, 1]);
    expect(await PrayerLog.lastQadaAt(), isNotNull);

    // شيل القضاء بيرجّع الفائتة.
    await PrayerLog.setQada(past, 0, false);
    expect(await PrayerLog.fawaet(), [1, 1, 1, 1, 1]);
  });

  test('الصلاة اللي اتسجلت في وقتها مابتتحسبش فائتة', () async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
        PrayerWidgetServiceKey.log, jsonEncode({past: [0, 1, 2, 3, 4]}));
    final f = await PrayerLog.accrue(now: morning);
    expect(f, [0, 0, 0, 0, 0]);
  });

  test('علامات الحسبة بتتخزن لكل يوم على حدة', () async {
    await PrayerLog.accrue(now: morning);
    final accrued = await raw(PrayerLog.keyAccrued);
    expect(accrued[past], [0, 1, 2, 3, 4]);
  });
}

/// مفتاح السجل نفسه اللي الودجت بيقراه — مكتوب هنا صريح عشان الاختبار
/// مايبقاش بيعتمد على الملف التاني في التفاصيل.
class PrayerWidgetServiceKey {
  static const String log = 'prayer_log';
}
