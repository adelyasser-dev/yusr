import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/features/adhkar/adhkar_card.dart';
import 'package:khatma_pro/features/adhkar/adhkar_models.dart';
import 'package:khatma_pro/features/adhkar/adhkar_screen.dart';
import 'package:khatma_pro/features/adhkar/adhkar_service.dart';
import 'package:khatma_pro/shared/services/day_boundary.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// عدّاد الأذكار التفاعلي: بينزل باللمس، بيقف عند الهدف، الذكر اللي خلص
/// بيقفل واللي بعده بيفتح، والحالة بتفضل بعد ما التطبيق يتقفل.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    DayBoundary.debugReset();
    AdhkarService.debugForceFixture();
    await AdhkarService.load();
  });

  AdhkarCollection hisn() =>
      AdhkarService.collections.firstWhere((c) => c.verbatim);
  AdhkarGroup morning() => hisn().groups.firstWhere((g) => g.id == 'h-002');

  Future<void> seed(Map<String, int> counts, {String? variant}) async {
    final today = DayBoundary.todayKey();
    SharedPreferences.setMockInitialValues(<String, Object>{
      'adhkar_counts': jsonEncode({
        for (final e in counts.entries)
          '$today|${e.key}${variant == null ? '' : '@$variant'}': e.value,
      }),
    });
    await StorageService.init();
    DayBoundary.debugReset();
  }

  Future<void> open(WidgetTester tester,
      {List<String> variants = const [],
      String? initialVariant,
      AdhkarDoneStyle doneStyle = kAdhkarDoneStyle,
      Size? size}) async {
    // القايمة كسولة: بتبني اللي بيبان على الشاشة بس. التستات اللي بتتكلم عن
    // ترتيب الكروت بعد ما واحد يتقفل وواحد يتفتح محتاجة شاشة تشيلهم كلهم،
    // وإلا «أول كارت» بيبقى ذكر تاني خالص.
    if (size != null) {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
    }
    await tester.pumpWidget(MaterialApp(
      home: AdhkarItemsScreen(
        collection: hisn(),
        group: morning(),
        variants: variants,
        initialVariant: initialVariant,
        doneStyle: doneStyle,
      ),
    ));
    await tester.pumpAndSettle();
  }

  test('الفئات: ١٦ فئة، وكل فصل من ١٣٢ في مكانه مرة واحدة', () {
    final cats = AdhkarService.categories.categories;
    expect(cats.length, 16);
    expect(cats.first.title, 'الصباح');
    expect(cats.last.title, 'أذكار عامة');

    final seen = <int, List<String>>{};
    for (final c in cats) {
      for (final n in c.chapters) {
        seen.putIfAbsent(n, () => []).add(c.id);
      }
    }
    expect(seen.keys.toSet(), Set<int>.from(List.generate(132, (i) => i + 1)));
    final shared = seen.entries.where((e) => e.value.length > 1).toList();
    expect(shared.length, 1);
    expect(shared.first.key, 27);
    expect(shared.first.value, containsAll(<String>['morning', 'evening']));
  });

  test('الورد ١٢ بند، ستة عليهم تنبيه، والصلاة على النبي من غير عدد مخترع',
      () async {
    AdhkarService.debugForceFixture();
    await AdhkarService.load();
    final w = AdhkarService.categories.wird;
    expect(w.length, 12);
    expect(w.where((x) => x.notify).length, 6);
    final salawat = w.firstWhere((x) => x.id == 'salawat');
    expect(salawat.chapters, [107]);
    expect(salawat.notify, isTrue);
    expect(salawat.tally, isTrue, reason: 'مفيش عدد من عندنا');
    // الفصل ١٠٧ فضل في «أذكار عامة» زي ما هو: الورد مدخل تاني لنفس الفصل
    final general = AdhkarService.categories.categories
        .firstWhere((c) => c.id == 'general');
    expect(general.chapters, contains(107));
  });

  testWidgets('لمسة بتنزّل الباقي واحد', (tester) async {
    await open(tester);
    expect(find.text('١٠٠'), findsOneWidget);
    expect(find.text('باقي من ١٠٠'), findsOneWidget);

    await tester.tap(find.byType(AdhkarCard).first);
    await tester.pumpAndSettle();

    expect(find.text('٩٩'), findsOneWidget);
    final stored = await AdhkarService.countsFor(<String>['hisn/h-002/1']);
    expect(stored['hisn/h-002/1'], 1);
  });

  testWidgets('العدّاد بيقف عند الهدف ومابيعدّيش المية', (tester) async {
    await seed({'hisn/h-002/1': 99});
    await open(tester, size: const Size(393, 1600));
    expect(find.text('١'), findsOneWidget);

    await tester.tap(find.byType(AdhkarCard).first);
    await tester.pumpAndSettle();
    final stored = await AdhkarService.countsFor(<String>['hisn/h-002/1']);
    expect(stored['hisn/h-002/1'], 100);

    // الشاشة بتمشي لوحدها للذكر اللي بعده، فالذكر اللي خلص بيطلع فوق
    // الشاشة والقايمة الكسولة مابتبنيهوش. بنرجعه بالتمرير، وبنشوفه بالذكر
    // نفسه مش بترتيب الكروت.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 1200));
    await tester.pumpAndSettle();
    final done = find.byWidgetPredicate(
        (w) => w is AdhkarCard && w.item.id == 'hisn/h-002/1');
    expect(done, findsOneWidget);
    // خلص، فالكارت قفل: مفيش عدّاد ظاهر، الحالة بقت علامة صح
    expect(tester.widget<AdhkarCard>(done).expanded, isFalse);

    // لمسة زيادة على السطر المقفول بتفتحه، ومابتزوّدش العدّاد
    await tester.tap(done);
    await tester.pumpAndSettle();
    expect(tester.widget<AdhkarCard>(done).expanded, isTrue);
    expect(find.text('تمّ'), findsOneWidget);
    final after = await AdhkarService.countsFor(<String>['hisn/h-002/1']);
    expect(after['hisn/h-002/1'], 100);
  });

  testWidgets('لما يخلص بيقفل واللي بعده بيفتح لوحده', (tester) async {
    await seed({'hisn/h-002/1': 99});
    await open(tester, size: const Size(393, 1600));

    await tester.tap(find.byType(AdhkarCard).first);
    await tester.pumpAndSettle();

    // الشاشة مشيت لوحدها للذكر اللي بعده: بنتأكد من الحالة بالذكر نفسه،
    // مش بترتيب الكروت على الشاشة (القايمة كسولة وبتتحرك لوحدها).
    final openCards = tester
        .widgetList<AdhkarCard>(find.byType(AdhkarCard))
        .where((c) => c.expanded)
        .toList();
    expect(openCards.length, 1);
    expect(openCards.first.item.id, isNot('hisn/h-002/1'));
    expect(find.text('مرة واحدة'), findsOneWidget);

    // والذكر اللي خلص لسه موجود، ومقفول — بنرجعه بالتمرير لآخر القايمة.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 1200));
    await tester.pumpAndSettle();
    final done = find.byWidgetPredicate(
        (w) => w is AdhkarCard && w.item.id == 'hisn/h-002/1');
    expect(done, findsOneWidget);
    expect(tester.widget<AdhkarCard>(done).expanded, isFalse);
  });

  testWidgets('الذكر اللي خلص بيفضل موجود وبيتفتح تاني', (tester) async {
    await seed({'hisn/h-002/1': 100});
    await open(tester);

    final cards = find.byType(AdhkarCard);
    expect(cards, findsNWidgets(3));
    expect(tester.widget<AdhkarCard>(cards.at(0)).expanded, isFalse);

    await tester.tap(cards.at(0));
    await tester.pumpAndSettle();
    expect(tester.widget<AdhkarCard>(find.byType(AdhkarCard).at(0)).expanded,
        isTrue);
    expect(find.text('تمّ'), findsOneWidget);
  });

  testWidgets('نمط الإخفاء بيشيل الذكر اللي خلص من القايمة',
      (tester) async {
    await seed({'hisn/h-002/1': 100});
    await open(tester, doneStyle: AdhkarDoneStyle.hide);

    expect(find.byType(AdhkarCard), findsNWidgets(2));
    expect(find.text('تمّ'), findsNothing);
    expect(tester.widget<AdhkarCard>(find.byType(AdhkarCard).first).expanded,
        isTrue);
  });

  testWidgets('الفصل كله خلص: بيقول كده وبيبدأ من الأول', (tester) async {
    await seed({
      'hisn/h-002/1': 100,
      'hisn/h-002/2': 1,
      'hisn/h-002/3': 1,
    });
    await open(tester, doneStyle: AdhkarDoneStyle.hide);

    expect(find.text('خلصت أذكار الفصل ده'), findsOneWidget);
    await tester.tap(find.text('ابدأ من الأول'));
    await tester.pumpAndSettle();

    expect(find.text('خلصت أذكار الفصل ده'), findsNothing);
    expect(find.byType(AdhkarCard), findsNWidgets(3));
    final stored = await AdhkarService.countsFor(
        <String>['hisn/h-002/1', 'hisn/h-002/2', 'hisn/h-002/3']);
    expect(stored.values.every((v) => v == 0), isTrue);
  });

  testWidgets('الصباح والمساء عدّادين منفصلين', (tester) async {
    await seed({'hisn/h-002/1': 5}, variant: 'am');
    await open(tester, variants: const ['am', 'pm'], initialVariant: 'am');

    expect(find.text('٩٥'), findsOneWidget);
    expect(find.text('صباح'), findsOneWidget);
    expect(find.text('مساء'), findsOneWidget);

    await tester.tap(find.text('مساء'));
    await tester.pumpAndSettle();
    expect(find.text('١٠٠'), findsOneWidget);

    // وعدّ الصباح زي ما هو
    final am = await AdhkarService.countsFor(<String>['hisn/h-002/1'],
        variant: 'am');
    expect(am['hisn/h-002/1'], 5);
  });

  testWidgets('الجذر بيعرض الفئات', (tester) async {
    await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: AdhkarScreen())));
    await tester.pumpAndSettle();
    expect(find.text('الصباح'), findsOneWidget);
    expect(find.text('المساء'), findsOneWidget);
    expect(find.text('السفر'), findsOneWidget);
    expect(find.text('أذكار عامة'), findsOneWidget);
  });
}
