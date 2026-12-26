import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/features/adhkar/adhkar_card.dart';
import 'package:khatma_pro/features/adhkar/adhkar_models.dart';
import 'package:khatma_pro/features/adhkar/adhkar_service.dart';
import 'package:khatma_pro/shared/services/day_boundary.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// العدّ المفتوح (الصلاة على النبي والاستغفار): بيتعدّ طالع من غير سقف،
/// وبيوري عدد امبارح، وبيشجّع مرة واحدة لما المستخدم يعدّيه — واليوم
/// المنطقي (الفجر) هو اللي بيحدد اللمسة تنتمي لأنهاردة ولا لامبارح.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const item = AdhkarItem(
    id: 'hisn/h-107/1',
    text: 'اللَّهُمَّ صَلِّ عَلَى مُحَمَّدٍ وَعَلَى آلِ مُحَمَّدٍ',
    tally: true,
  );
  const collection = AdhkarCollection(
    id: 'hisn',
    title: 'حصن المسلم',
    verbatim: true,
    groups: [
      AdhkarGroup(id: 'h-107', title: 'الصلاة على النبي', items: [item]),
    ],
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    DayBoundary.debugReset();
  });

  tearDown(() => DayBoundary.debugReset());

  Future<void> pumpCard(
    WidgetTester tester, {
    int count = 0,
    int yesterday = 0,
    bool firstDay = false,
  }) async {
    // العدّاد بيتقرا من التخزين زي الشاشة الحقيقية، مش من الپاراميتر لوحده.
    final tk = DayBoundary.todayKey();
    final yk =
        DayBoundary.keyFor(DateTime.now().subtract(const Duration(days: 1)));
    SharedPreferences.setMockInitialValues(<String, Object>{
      'adhkar_counts': jsonEncode({
        if (count > 0) '$tk|${item.id}': count,
        if (yesterday > 0) '$yk|${item.id}': yesterday,
      }),
    });
    await StorageService.init();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AdhkarCard(
          item: item,
          collection: collection,
          initialCount: count,
          yesterdayCount: yesterday,
          firstTallyDay: firstDay,
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> tapTimes(WidgetTester tester, int n) async {
    for (var i = 0; i < n; i++) {
      await tester.tap(find.byType(AdhkarCard));
      await tester.pumpAndSettle();
    }
  }

  testWidgets('العدّ المفتوح مابيقفش عند رقم ومابيخلصش', (tester) async {
    await pumpCard(tester);
    await tapTimes(tester, 3);
    expect(await AdhkarService.countOf(item.id), 3);
    // مفيش هدف ومفيش «تمّ» ومفيش علامة إنجاز
    expect(find.text('تمّ'), findsNothing);
    expect(find.text('مرة واحدة'), findsNothing);
  });

  testWidgets('عدد امبارح بيتعرض، والتشجيع بيظهر مرة واحدة بعد ما يعدّيه',
      (tester) async {
    await pumpCard(tester, count: 14, yesterday: 21);
    expect(find.text('امبارح ٢١'), findsOneWidget);
    expect(find.text('عدّيت عدد امبارح، ربنا يزيدك'), findsNothing);

    // ١٤ + ٧ = ٢١: عدّل امبارح بالظبط، لسه ما عدّاش
    await tapTimes(tester, 7);
    expect(find.text('عدّيت عدد امبارح، ربنا يزيدك'), findsNothing);

    // لمسة واحدة كمان: ٢٢ > ٢١
    await tapTimes(tester, 1);
    expect(find.text('عدّيت عدد امبارح، ربنا يزيدك'), findsOneWidget);

    // وبيفضل سطر واحد، مش بيتكرر مع كل لمسة
    await tapTimes(tester, 2);
    expect(find.text('عدّيت عدد امبارح، ربنا يزيدك'), findsOneWidget);
  });

  testWidgets('أول يوم: مفيش صفر ومفيش هدف مخترع', (tester) async {
    await pumpCard(tester, firstDay: true);
    expect(find.text('أول يوم، من بكرة تبدأ تقارن بعدد امبارح'), findsOneWidget);
    expect(find.textContaining('امبارح ٠'), findsNothing);
    expect(find.text('عدّيت عدد امبارح، ربنا يزيدك'), findsNothing);
  });

  testWidgets('امبارح موجود من غير عدّ: بنقولها زي ما هي', (tester) async {
    await pumpCard(tester);
    expect(find.text('امبارح مكنش فيه عدّ'), findsOneWidget);
    expect(find.textContaining('أول يوم'), findsNothing);
  });

  test('لمسة ٤:٥٠ الفجر بتتكتب على اليوم اللي فات، وامبارح هو اللي قبله',
      () async {
    DayBoundary.debugReset();
    DayBoundary.setLocation(30.0444, 31.2357);
    final at = DateTime(2026, 12, 12, 0, 30); // بعد نص الليل وقبل الفجر
    DayBoundary.debugSetClock(() => at);

    // اليوم المنطقي لسه ١١ ديسمبر
    expect(DayBoundary.todayKey(), '2026-12-11');

    SharedPreferences.setMockInitialValues(<String, Object>{
      'adhkar_counts': jsonEncode({
        '2026-12-11|${item.id}': 7,
        '2026-12-10|${item.id}': 21,
        '2026-12-09|${item.id}': 5,
        '2026-10-01|${item.id}': 3,
      }),
    });
    await StorageService.init();

    expect(await AdhkarService.countOf(item.id), 7);
    expect(await AdhkarService.yesterdayCountOf(item.id), 21);

    expect(await AdhkarService.bump(item.id, tally: true), 8);

    final raw = jsonDecode(
            (await SharedPreferences.getInstance()).getString('adhkar_counts')!)
        as Map<String, dynamic>;
    expect(raw['2026-12-11|${item.id}'], 8);
    // الأقدم من تلاتين يوم بيتشال، واللي جوه المدة بيفضل عشان المقارنة
    // وتبويب العبادة يلاقوا اللي فات.
    expect(raw.containsKey('2026-12-10|${item.id}'), isTrue);
    expect(raw.containsKey('2026-12-09|${item.id}'), isTrue);
    expect(raw.containsKey('2026-10-01|${item.id}'), isFalse);
  });

  test('أول يوم بيتسجّل أول لمسة ومابيتكتبش تاني', () async {
    expect(await AdhkarService.tallyFirstDayItems([item.id]), isEmpty);
    await AdhkarService.bump(item.id, tally: true);
    expect(await AdhkarService.tallyFirstDayItems([item.id]), {item.id});

    DayBoundary.debugSetClock(
        () => DateTime.now().add(const Duration(days: 1)));
    expect(await AdhkarService.tallyFirstDayItems([item.id]), isEmpty);
  });

  test('الورد: ١٢ بند، ٦ عليهم تنبيه، والاستغفار عدّ مفتوح', () async {
    await AdhkarService.load();
    final wird = AdhkarService.categories.wird;
    expect(wird.length, 12);
    expect(wird.where((w) => w.notify).length, 6);
    expect(wird.firstWhere((w) => w.id == 'wird-istighfar').tally, isTrue);
    expect(wird.firstWhere((w) => w.id == 'wird-salawat').tally, isTrue);
  });
}
