import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/features/reading/digital/quran_repository.dart';
import 'package:khatma_pro/features/tafsir/tafsir_service.dart';

import 'support/tafsir_harness.dart';

/// الزرار: مسار مش بيعتمد على مكان اللمسة خالص، على مقاس تليفون حقيقي.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final h = TafsirHarness();

  setUpAll(TafsirHarness.loadFonts);
  setUp(h.reset);

  testWidgets('زرار «تفسير» بيفتح تفسير الصفحة كلها', (tester) async {
    await h.pumpMushaf(tester, logical: const Size(360, 800), dpr: 3.0);
    await tester.runAsync(() => TafsirService.load());

    final button = find.byKey(const Key('pageTafsirButton'));
    expect(button, findsOneWidget, reason: 'الزرار لازم يكون على الشاشة');
    await tester.tap(button);
    await h.settleSheet(tester);

    expect(find.text('تفسير الصفحة'), findsOneWidget);
    // أول آية في الصفحة وتفسيرها لازم يكونوا جوه الشيت.
    final verse = QuranRepository.instance.page(TafsirHarness.page).verses.first;
    final tafsir = await tester.runAsync(() => TafsirService.textFor(
        TafsirService.defaultEditionId, verse.surah, verse.ayah));
    expect(tafsir, isNotNull);
    expect(find.textContaining(tafsir!.substring(0, 30)), findsOneWidget);
    await h.dispose(tester);
  });
}
