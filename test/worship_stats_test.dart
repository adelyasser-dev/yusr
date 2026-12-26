import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/features/adhkar/adhkar_service.dart';
import 'package:khatma_pro/features/analytics/worship_stats.dart';
import 'package:khatma_pro/features/habits/habit_store.dart';
import 'package:khatma_pro/features/prayer/prayer_log.dart';
import 'package:khatma_pro/features/prayer/prayer_times.dart';
import 'package:khatma_pro/shared/services/day_boundary.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// سجل العبادة: حالات الصلاة الخمس (متسجلة / مفتوحة / فاتت / قضاء)، والتنبيه
/// اللي بيتقال لما التسجيل يغيب يومين ورا بعض، والرواتب، والعادات، والإحصاء.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const cairoLat = 30.0444;
  const cairoLng = 31.2357;

  Future<void> reset({Map<String, Object>? extra}) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'prayer_lat': cairoLat,
      'prayer_lng': cairoLng,
      ...?extra,
    });
    await StorageService.init();
    DayBoundary.debugReset();
  }

  tearDown(() => DayBoundary.debugReset());

  group('حالات الصلاة', () {
    test('من غير موقع: مفيش «فاتت»، اللي مش متسجل بيفضل مفتوح', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await StorageService.init();
      final d = await PrayerLog.dayStates('2020-01-01',
          now: DateTime(2020, 1, 5));
      expect(d.hasTimes, isFalse);
      expect(d.states.every((s) => s == PrayerState.open), isTrue);
    });

    test('الوقت اللي فات من غير تسجيل بيتحسب فايت، واللي جاي لسه', () async {
      await reset();
      final day = DateTime(2026, 12, 12);
      final t = computePrayerTimes(
        date: day,
        lat: cairoLat,
        lng: cairoLng,
        utcOffset: day.timeZoneOffset,
      );
      final now = t.dhuhr.add(const Duration(minutes: 30));
      final d = await PrayerLog.dayStates('2026-12-12', now: now);

      expect(d.hasTimes, isTrue);
      expect(d.states[0], PrayerState.missed); // الفجر فات
      expect(d.states[1], PrayerState.open); // الظهر وقته شغال
      expect(d.states[2], PrayerState.upcoming); // العصر لسه
    });

    test('فجر بين الشروق والظهر: وقت فات، مش وقت شغال', () async {
      await reset();
      final day = DateTime(2026, 12, 12);
      final t = computePrayerTimes(
        date: day,
        lat: cairoLat,
        lng: cairoLng,
        utcOffset: day.timeZoneOffset,
      );
      // ٤٥ دقيقة بعد الشروق، ولسه بدري على الظهر
      final now = t.sunrise.add(const Duration(minutes: 45));
      expect(now.isBefore(t.dhuhr), isTrue);

      final d = await PrayerLog.dayStates('2026-12-12', now: now);
      // مش «لسه» ومش «في وقتها»: فات، فالاختيارين اللي قدامه هما التسجيل
      // أو القضاء — والتطبيق ما بيدّعيش إنها اتصلّت.
      expect(d.states[0], PrayerState.missed);
      expect(d.states[0], isNot(PrayerState.open));
      expect(d.prayedCount, 0);
    });

    test('القضاء سجل لوحده: اليوم ما بيتلوّنش كأنها اتصلّت في وقتها', () async {
      await reset();
      await PrayerLog.setQada('2026-12-11', 4, true);
      expect(await PrayerLog.prayedOn('2026-12-11'), isEmpty);
      expect(await PrayerLog.qadaOn('2026-12-11'), [4]);
      final d = await PrayerLog.dayStates('2026-12-11');
      expect(d.states[4], PrayerState.qada);
      expect(d.qadaCount, 1);
      expect(d.prayedCount, 0);
    });

    test('تسجيل صلاة في وقتها بيتشال كمان', () async {
      await reset();
      await PrayerLog.setPrayed('2026-12-12', 0, true);
      expect((await PrayerLog.dayStates('2026-12-12')).states[0],
          PrayerState.prayed);
      await PrayerLog.setPrayed('2026-12-12', 0, false);
      expect(await PrayerLog.prayedOn('2026-12-12'), isEmpty);
    });

    test('الرواتب: خمس مجموعات بتجمع ١٢ ركعة', () async {
      await reset();
      expect(PrayerLog.rawatibTotal, 12);
      await PrayerLog.toggleRawatib('2026-12-12', 0); // ٢
      await PrayerLog.toggleRawatib('2026-12-12', 1); // ٤
      final sets = await PrayerLog.rawatibOn('2026-12-12');
      expect(PrayerLog.rakahsOf(sets), 6);
      await PrayerLog.toggleRawatib('2026-12-12', 0);
      expect(PrayerLog.rakahsOf(await PrayerLog.rawatibOn('2026-12-12')), 4);
    });
  });

  group('التنبيه', () {
    Map<String, PrayerDay> history(List<List<PrayerState>> days) {
      final out = <String, PrayerDay>{};
      for (var i = 0; i < days.length; i++) {
        final k = '2026-12-${(10 + i).toString().padLeft(2, '0')}';
        out[k] = PrayerDay(dayKey: k, states: days[i], hasTimes: true);
      }
      return out;
    }

    List<PrayerState> row(PrayerState first) => [
          first,
          PrayerState.prayed,
          PrayerState.prayed,
          PrayerState.prayed,
          PrayerState.prayed,
        ];

    test('يوم واحد من غير تسجيل: مفيش تنبيه', () {
      expect(
        PrayerLog.nudge(history([
          row(PrayerState.prayed),
          row(PrayerState.missed),
        ])),
        isNull,
      );
    });

    test('يومين ورا بعض: التنبيه الأول، وبيمسك الصلاة الصح', () {
      final n = PrayerLog.nudge(history([
        row(PrayerState.prayed),
        row(PrayerState.missed),
        row(PrayerState.missed),
      ]));
      expect(n, isNotNull);
      expect(n!.prayer, 0);
      expect(n.kind, PrayerNudgeKind.firm);
      expect(n.text, contains('للفجر'));
      expect(n.text, contains('يومين ورا بعض'));
    });

    test('تلاتة وأكتر: نفس القوة ومابيزيدش بعد كده', () {
      final three = PrayerLog.nudge(history([
        row(PrayerState.missed),
        row(PrayerState.missed),
        row(PrayerState.missed),
      ]));
      final ten = PrayerLog.nudge(history([
        for (var i = 0; i < 9; i++) row(PrayerState.missed),
        row(PrayerState.missed),
      ]));
      expect(three!.kind, PrayerNudgeKind.steady);
      expect(ten!.kind, PrayerNudgeKind.steady);
      // نفس الجملة بالحرف، من غير رقم بيكبر
      expect(ten.text, three.text);
      expect(three.text, isNot(contains('يومين')));
    });

    test('التسجيل أو القضاء بيرجّع كل حاجة زي الأول', () {
      expect(
        PrayerLog.nudge(history([
          row(PrayerState.missed),
          row(PrayerState.missed),
          row(PrayerState.prayed),
        ])),
        isNull,
      );
      expect(
        PrayerLog.nudge(history([
          row(PrayerState.missed),
          row(PrayerState.missed),
          row(PrayerState.qada),
        ])),
        isNull,
      );
    });

    test('الوقت اللي لسه مفتوح مابيتحسبش غياب', () {
      final n = PrayerLog.nudge(history([
        row(PrayerState.missed),
        row(PrayerState.missed),
        row(PrayerState.open),
      ]));
      expect(n!.kind, PrayerNudgeKind.firm);
    });

    test('مفيش تنبيه لما كل حاجة متسجلة', () {
      expect(
        PrayerLog.nudge(history([
          row(PrayerState.prayed),
          row(PrayerState.prayed),
          row(PrayerState.prayed),
        ])),
        isNull,
      );
    });

    const p = PrayerState.prayed;
    const m = PrayerState.missed;

    test('أكتر من صلاة من غير تسجيل: التنبيه بيسمّيهم كلهم', () {
      final n = PrayerLog.nudge(history([
        [p, p, m, m, p],
        [p, p, m, m, p],
        [p, p, m, m, p],
      ]));
      expect(n!.prayers, [2, 3]);
      expect(n.text, contains('للعصر والمغرب'));
      expect(n.text, contains('من كام يوم'));
      expect(n.text, contains('تسجّلهم'));
    });

    test('واحدة ليها فجوة وواحدة فاتت النهاردة: الاتنين بيتسمّوا من غير مدة',
        () {
      final n = PrayerLog.nudge(history([
        [p, p, m, p, p],
        [p, p, m, p, p],
        [p, p, m, m, p],
      ]));
      expect(n!.prayers, [2, 3]);
      expect(n.text, contains('للعصر والمغرب'));
      // المغرب فاتت النهاردة بس، فمش معقول نقول عليها «من كام يوم».
      expect(n.text, isNot(contains('من كام يوم')));
      expect(n.text, isNot(contains('يومين')));
    });

    test('لو بقوا كتير: التنبيه بيقول العدد بدل الأسماء', () {
      final n = PrayerLog.nudge(history([
        [m, m, m, m, p],
        [m, m, m, m, p],
        [m, m, m, m, p],
      ]));
      expect(n!.prayers.length, 4);
      expect(n.text, contains('لأربع صلوات'));
      expect(n.text, contains('من كام يوم'));
    });

    test('تلاتة برضه بالعدد — الأسماء بتطول', () {
      final n = PrayerLog.nudge(history([
        [m, m, m, p, p],
        [m, m, m, p, p],
        [m, m, m, p, p],
      ]));
      expect(n!.prayers, [0, 1, 2]);
      expect(n.text, contains('لتلات صلوات'));
      expect(n.text, isNot(contains('والظهر')));
    });
  });

  group('إحصاء العبادة', () {
    test('اليوم والورد والصلاة على النبي بيتقروا من نفس التخزين', () async {
      final today = DayBoundary.todayKey();
      final yesterday = DayBoundary.keyFor(
          DateTime.now().subtract(const Duration(days: 1)));
      SharedPreferences.setMockInitialValues(<String, Object>{
        'adhkar_counts': jsonEncode({
          // الصلاة على النبي: ٢٣ النهاردة و٢١ امبارح
          '$today|hisn/h-023/1': 23,
          '$yesterday|hisn/h-023/1': 21,
        }),
        'daily_logs': jsonEncode({
          today: {'dateKey': today, 'ramadanDay': 0, 'totalPages': 6},
          yesterday: {'dateKey': yesterday, 'ramadanDay': 0, 'totalPages': 4},
        }),
      });
      await StorageService.init();
      await AdhkarService.load();

      final s = await WorshipStats.load(window: 3);
      expect(s.days.length, 3);
      expect(s.today.key, today);
      expect(s.today.salawat, 23);
      expect(s.today.quranPages, 6);
      expect(s.yesterday!.salawat, 21);
      expect(s.quranDays, 2);
      expect(s.salawatTotal, 44);
      expect(s.salawatBest, 23);
    });

    test('العدّاد بيفضل محفوظ ٣٠ يوم مش يومين', () async {
      final old = DayBoundary.keyFor(
          DateTime.now().subtract(const Duration(days: 20)));
      SharedPreferences.setMockInitialValues(<String, Object>{
        'adhkar_counts': jsonEncode({
          '$old|hisn/h-107/1': 9,
          '2020-01-01|hisn/h-107/1': 5,
        }),
      });
      await StorageService.init();
      await AdhkarService.bump('hisn/h-002/1');

      final raw = (await SharedPreferences.getInstance())
          .getString('adhkar_counts')!;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      expect(map.containsKey('$old|hisn/h-107/1'), isTrue);
      expect(map.containsKey('2020-01-01|hisn/h-107/1'), isFalse);
    });
  });

  group('العادات', () {
    test('أول مرة بتتحط ثلاث عادات، وبعد ما يشيلها مابترجعش', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await StorageService.init();

      final first = await HabitStore.load();
      expect(first.map((h) => h.name), ['صدقة', 'صلة رحم', 'قراءة خارج الختمة']);

      await HabitStore.remove('kinship');
      final after = await HabitStore.load();
      expect(after.length, 2);
      expect(after.any((h) => h.id == 'kinship'), isFalse);
    });

    test('زيادة وتغيير اسم', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await StorageService.init();
      await HabitStore.load();
      final withNew = await HabitStore.add('رياضة');
      expect(withNew.last.name, 'رياضة');
      final id = withNew.last.id;
      final renamed = await HabitStore.rename(id, 'رياضة الصبح');
      expect(renamed.firstWhere((h) => h.id == id).name, 'رياضة الصبح');
      // اسم فاضي مايتحفظش
      final same = await HabitStore.rename(id, '   ');
      expect(same.firstWhere((h) => h.id == id).name, 'رياضة الصبح');
    });

    test('«صدقة» محافظة على معرّفها القديم فتاريخها مابيضيعش', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await StorageService.init();
      final list = await HabitStore.load();
      expect(list.any((h) => h.id == 'charity'), isTrue);
    });
  });
}
