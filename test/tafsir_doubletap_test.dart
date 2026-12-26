import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/features/reading/digital/quran_repository.dart';
import 'package:khatma_pro/features/tafsir/tafsir_service.dart';

import 'support/tafsir_harness.dart';

/// الدبل تاب على آية، على مقاس تليفون حقيقي، بإصبع بيتحرك شوية زي الجهاز.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final h = TafsirHarness();

  setUpAll(TafsirHarness.loadFonts);
  setUp(h.reset);

  testWidgets('دبل تاب على آية بيفتح شيت التفسير', (tester) async {
    await h.pumpMushaf(tester, logical: const Size(360, 800), dpr: 3.0);
    await tester.runAsync(() => TafsirService.load());

    final verses = QuranRepository.instance.page(TafsirHarness.page).verses;
    final idx = verses.length ~/ 2;
    final verse = verses[idx];
    final point = h.centerOfVerse(tester, idx);

    // ضغطتين ورا بعض بفرق أقل من ٣٠٠ مللي، وكل ضغطة فيها حركة بسيطة.
    for (var i = 0; i < 2; i++) {
      final g = await tester.startGesture(point);
      await tester.pump(const Duration(milliseconds: 40));
      await g.moveBy(const Offset(2, 1));
      await tester.pump(const Duration(milliseconds: 40));
      await g.up();
      if (i == 0) await tester.pump(const Duration(milliseconds: 80));
    }
    await h.settleSheet(tester);

    expect(find.text('تفسير الآية'), findsOneWidget,
        reason: 'الدبل تاب لازم يفتح شيت التفسير');
    final card = tester.widget<Text>(find.byKey(const Key('tafsirAyahText')));
    expect(card.data, verse.text);
    await h.dispose(tester);
  });
}
