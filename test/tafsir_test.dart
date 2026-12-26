import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/features/tafsir/tafsir_service.dart';
import 'package:khatma_pro/features/tafsir/tafsir_sheet.dart';
import 'package:khatma_pro/shared/services/day_boundary.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// التفسير: طبعتين، ٦٢٣٦ آية في كل واحدة، والاختيار بيتحفظ.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppState state;

  // خطوط التطبيق الحقيقية: من غيرها خط الاختبار بيرسم كل حرف في مربع بعرض
  // حجم الخط، والصف بيفيض في اختبارات المقاسات الضيقة.
  Future<void> loadFont(String family, String path) async {
    final f = File(path);
    if (!f.existsSync()) return;
    final bytes = f.readAsBytesSync();
    final loader = FontLoader(family)
      ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }

  setUpAll(() async {
    await loadFont('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await loadFont(
        'IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await loadFont(
        'IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await loadFont('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
  });

  setUp(() async {
    TafsirService.debugReset();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    DayBoundary.debugReset();
    await TafsirService.load();
    state = AppState();
    await state.init();
  });

  test('الطبعات: اتنين، والميسر هو الافتراضي', () {
    expect(TafsirService.editions.length, 2);
    expect(TafsirService.defaultEditionId, 'moyassar');
    final m = TafsirService.edition('moyassar')!;
    expect(m.name, 'التفسير الميسر');
    expect(m.publisher, 'مجمع الملك فهد لطباعة المصحف الشريف');
    expect(m.source, 'QuranEnc.com');
    expect(m.version, '1.0.0');
    // سطر المصدر لازم يقول الطبعة والناشر والمصدر والإصدار.
    expect(m.credit.contains(m.publisher), isTrue);
    expect(m.credit.contains(m.version), isTrue);
    expect(m.credit.contains('QuranEnc.com'), isTrue);
    final k = TafsirService.edition('mokhtasar')!;
    expect(k.publisher, 'مركز تفسير للدراسات القرآنية');
  });

  test('كل آية في القرآن لها تفسير في الطبعتين — ٦٢٣٦ بلا فراغ', () async {
    for (final ed in TafsirService.editions) {
      var n = 0;
      var empty = 0;
      for (var s = 1; s <= 114; s++) {
        final raw = await rootBundle.loadString('assets/tafsir/${ed.id}/$s.json');
        final j = jsonDecode(raw) as Map<String, dynamic>;
        // البيانات نفسها لازم تقول هي إيه وجاية منين.
        final meta = j['edition'] as Map<String, dynamic>;
        expect(meta['publisher'], ed.publisher);
        expect(meta['version'], ed.version);
        expect(meta['source'], ed.source);
        for (final t in (j['ayat'] as Map<String, dynamic>).values) {
          n++;
          if ((t as String).trim().isEmpty) empty++;
        }
      }
      expect(n, 6236, reason: '${ed.id} لازم تغطي ٦٢٣٦ آية');
      expect(empty, 0, reason: '${ed.id}: مفيش آية فاضية');
    }
  });

  test('النص نفسه: الآيات الأربع اللي ات راجعتها موجودة ومطابقة', () async {
    final m255 = await TafsirService.textFor('moyassar', 2, 255);
    expect(m255, isNotNull);
    expect(m255!.startsWith('الله الذي لا يستحق الألوهية والعبودية إلا هو'), isTrue);
    final k255 = await TafsirService.textFor('mokhtasar', 2, 255);
    expect(k255, isNotNull);
    expect(k255, isNot(equals(m255)));
    for (final k in [
      [4, 34],
      [5, 38],
      [24, 31],
    ]) {
      expect(await TafsirService.textFor('moyassar', k[0], k[1]), isNotNull);
      expect(await TafsirService.textFor('mokhtasar', k[0], k[1]), isNotNull);
    }
    // آية مش موجودة أو طبعة مش موجودة: null، مش استثناء.
    expect(await TafsirService.textFor('moyassar', 115, 1), isNull);
    expect(await TafsirService.textFor('nope', 1, 1), isNull);
  });


  /// بيمشي الزمن الحقيقي والوهمي مع بعض لحد ما الشرط يتحقق (أو يخلص المحاولات).
  Future<void> settle(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 40 && !done(); i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 40));
    }
  }

  testWidgets('الشيت: بيفتح بالميسر، والتبديل بيغيّر النص وبيتحفظ',
      (tester) async {
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showTafsirSheet(ctx,
                    surah: 2, ayah: 255, ayahText: 'ٱللَّهُ لَآ إِلَٰهَ إِلَّا هُوَ'),
                child: const Text('افتح'),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('افتح'));
    // مؤشّر التحميل بيلف، فبنمشي بالزمن بدل pumpAndSettle.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('تفسير الآية'), findsOneWidget);
    // قراءة الأصل لازم تكون في الزمن الحقيقي، وإلا الـfake async بيعلّق.
    final moy = await tester.runAsync(
        () => TafsirService.textFor('moyassar', 2, 255));
    await settle(tester,
        () => find.textContaining(moy!.substring(0, 20)).evaluate().isNotEmpty);
    expect(find.textContaining(moy!.substring(0, 20)), findsWidgets);

    await tester.tap(find.byKey(const Key('tafsirEdition-mokhtasar')));
    await tester.pump();
    final mokh = await tester.runAsync(
        () => TafsirService.textFor('mokhtasar', 2, 255));
    await settle(tester,
        () => find.textContaining(mokh!.substring(0, 20)).evaluate().isNotEmpty);
    expect(find.textContaining(mokh!.substring(0, 20)), findsWidgets);
    expect(state.settings.tafsirEdition, 'mokhtasar');
    expect(StorageService.loadSettings().tafsirEdition, 'mokhtasar');
    expect(tester.takeException(), isNull);
  });

  // آية طويلة عشان الكارت يطلع أطول من الشاشة لو كان ليه سحب لوحده.
  const longAyah = 'ٱللَّهُ لَآ إِلَٰهَ إِلَّا هُوَ ٱلْحَىُّ ٱلْقَيُّومُ ';

  Future<void> openAt(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(KeyedSubtree(
      key: ValueKey('sheet-$size'),
      child: ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          home: Builder(
            builder: (ctx) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showTafsirSheet(ctx,
                      surah: 2, ayah: 255, ayahText: longAyah * 10),
                  child: const Text('افتح'),
                ),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('افتح'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await settle(
        tester, () => find.byType(CircularProgressIndicator).evaluate().isEmpty);
  }

  testWidgets('الشيت في الطولي: سحب واحد، وبيفتح من أول الآية', (tester) async {
    await openAt(tester, const Size(393, 852));
    expect(find.byType(Scrollable), findsOneWidget);
    expect(
        tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
        0);
    final ayah = find.textContaining('ٱللَّهُ لَآ إِلَٰهَ');
    expect(ayah, findsOneWidget);
    final r = tester.getRect(ayah);
    expect(r.top, greaterThan(0));
    expect(r.top, lessThan(852));

    // الكارت نفسه مالوش سحب جواه، والآية بتتحل كاملة: ارتفاع الكارت بيكبر
    // مع النص، مش بيقصه.
    final card = find.byKey(const Key('tafsirAyahCard'));
    expect(find.descendant(of: card, matching: find.byType(Scrollable)),
        findsNothing);
    expect(tester.getSize(card).height,
        greaterThanOrEqualTo(tester.getSize(ayah).height));

    // ولما الشيت يتسحب لآخره (من غير أي إيد على الكارت)، الآية بتطلع فوق
    // حد الشاشة مع الشيت — يعني اللي اتحرك هو الشيت مش الكارت.
    final scrollable = tester.state<ScrollableState>(find.byType(Scrollable));
    final viewportTop = tester.getRect(find.byType(Scrollable)).top;
    scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
    await tester.pump();
    expect(tester.getRect(ayah).top, lessThan(viewportTop));
    // ولسه بادئ من أولها: أول كلمة موجودة في الشجرة عند نص الآية.
    expect(tester.getSize(ayah).height,
        greaterThanOrEqualTo(tester.getSize(card).height - 30));
    expect(tester.takeException(), isNull);
  });

  testWidgets('الشيت في العرضي: سحبين، والاتنين بيبدأوا من أولهم',
      (tester) async {
    await openAt(tester, const Size(852, 393));
    final scrolls = find.byType(Scrollable);
    expect(scrolls, findsNWidgets(2));
    for (final st in tester.stateList<ScrollableState>(scrolls)) {
      expect(st.position.pixels, 0);
    }
    expect(tester.takeException(), isNull);
  });
}
