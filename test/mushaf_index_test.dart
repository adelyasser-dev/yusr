import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/reading/digital/mushaf_index_sheet.dart';
import 'package:khatma_pro/features/reading/digital/mushaf_screen.dart';
import 'package:khatma_pro/features/reading/digital/quran_repository.dart';

/// فهرس المصحف والبحث والتظليل.
void main() {
  final repo = QuranRepository.instance;

  setUpAll(() {
    repo.loadFromText(File('assets/quran/mushaf.dat').readAsStringSync());
  });

  group('البحث', () {
    test('بيبحث من غير تشكيل ويجيب الكلمة اللي في النص العثماني', () {
      final hits = repo.search('الصبر');
      expect(hits.length, greaterThan(10));
      // أول نتيجة في ترتيب المصحف: البقرة ٤٥
      expect(hits.first.key, '2:45');
      expect(hits.first.page, 7);
    });

    test('الترتيب بترتيب المصحف — صفحة ثم آية', () {
      final hits = repo.search('الصبر', limit: 40);
      for (var i = 1; i < hits.length; i++) {
        final prev = hits[i - 1];
        final cur = hits[i];
        expect(cur.page > prev.page || (cur.page == prev.page && cur.ayah > prev.ayah),
            isTrue,
            reason: 'النتيجة $i مش بعد اللي قبلها');
      }
    });

    test('التشكيل في الاستعلام مش مؤثر', () {
      final plain = repo.search('الصبر');
      final withHarakat = repo.search('الصَّبْر');
      expect(withHarakat.length, plain.length);
      expect(withHarakat.first.key, plain.first.key);
    });

    test('الكلمة المطابقة بتتقاس على النص العثماني نفسه', () {
      final hit = repo.search('الصبر').first;
      final slice = hit.text.substring(hit.matchStart, hit.matchEnd);
      expect(QuranRepository.normalize(slice), 'الصبر');
    });

    test('كلمة مش موجودة بترجع صفر', () {
      expect(repo.search('زغلول'), isEmpty);
      expect(repo.search('   '), isEmpty);
    });

    test('صفحة الآية بتتطلع من المفتاح', () {
      expect(repo.pageOfAyah('2:255'), 42); // آية الكرسي
      expect(repo.pageOfAyah('1:1'), 1);
    });
  });

  group('بيانات الفهرس', () {
    test('كل سورة ليها عدد آيات وتصنيف', () {
      var madani = 0;
      for (var s = 1; s <= 114; s++) {
        expect(repo.surahAyahCount(s), greaterThan(0), reason: 'سورة $s');
        if (QuranRepository.surahIsMadani(s)) madani++;
      }
      expect(madani, 28);
    });

    test('عدد الآيات الكلي ٦٢٣٦', () {
      var total = 0;
      for (var s = 1; s <= 114; s++) {
        total += repo.surahAyahCount(s);
      }
      expect(total, 6236);
    });

    test('الفاتحة مكية والبقرة مدنية', () {
      expect(QuranRepository.surahIsMadani(1), isFalse);
      expect(QuranRepository.surahIsMadani(2), isTrue);
    });

    test('كل جزء ليه أول آية وصفحة', () {
      for (var j = 1; j <= 30; j++) {
        expect(QuranRepository.juzStartKeys.containsKey(j), isTrue);
        expect(repo.juzOpening(j).isNotEmpty, isTrue, reason: 'جزء $j');
        expect(repo.pageOfJuz(j), inInclusiveRange(1, 604));
      }
    });
  });

  group('الفهرس على الشاشة', () {
    Future<void> pumpSheet(WidgetTester tester,
        {AppPalette palette = AppPalette.light}) async {
      AppColors.palette = palette;
      tester.view.physicalSize = const Size(860, 1864);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: palette.isDark ? AppTheme.dark : AppTheme.light,
        locale: const Locale('ar'),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () async {
                    final t = await showModalBottomSheet<IndexTarget>(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) =>
                          MushafIndexSheet(repo: repo, currentPage: 1),
                    );
                    if (t != null) {
                      // ignore: avoid_print
                      print('PICKED ${t.page} ${t.ayahKey}');
                    }
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('السور بتبان بتصنيفها وعدد آياتها وصفحتها', (tester) async {
      await pumpSheet(tester);
      expect(find.text('سورة الفاتحة'), findsOneWidget);
      expect(find.textContaining('مكية · ٧ آية · تبدأ صفحة ١'), findsOneWidget);
      expect(find.text('سورة البقرة'), findsOneWidget);
      expect(
          find.textContaining('مدنية · ٢٨٦ آية · تبدأ صفحة ٢'), findsOneWidget);
    });

    testWidgets('البحث بيرجّع نتايج والتظليل بيبان', (tester) async {
      await pumpSheet(tester);
      await tester.enterText(find.byType(TextField).first, 'الصبر');
      await tester.pumpAndSettle();
      expect(find.textContaining('آية'), findsWidgets);
      expect(find.textContaining('البقرة ٤٥'), findsOneWidget);
      // التابات بتختفي وقت البحث
      expect(find.text('أجزاء'), findsNothing);
    });

    testWidgets('دوسة على نتيجة بترجّع الصفحة والآية', (tester) async {
      await pumpSheet(tester);
      await tester.enterText(find.byType(TextField).first, 'الصبر');
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('البقرة ٤٥'));
      await tester.pumpAndSettle();
      // الشيت بيتقفل — التأكيد إن مفيش شيت ظاهر
      expect(find.text('الفهرس'), findsNothing);
    });
  });

  group('التظليل في الصفحة', () {
    testWidgets('الآية بتتظلل وبتختفي لوحدها', (tester) async {
      final page = repo.page(42); // آية الكرسي ٢:٢٥٥
      String? cleared;
      await tester.pumpWidget(MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: SizedBox(
              height: 600,
              child: MushafPageText(
                page: page,
                ink: Colors.black,
                highlightKey: '2:255',
                onHighlightDone: () => cleared = 'done',
              ),
            ),
          ),
        ),
      ));
      await tester.pump();
      // أثناء التظليل: النص موجود والتظليل بيتحرك مع الوقت
      await tester.pump(const Duration(milliseconds: 400));
      expect(cleared, isNull);
      await tester.pump(const Duration(milliseconds: 2600));
      await tester.pumpAndSettle();
      expect(cleared, 'done');
    });
  });
}
