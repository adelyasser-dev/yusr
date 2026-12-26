import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/features/reading/digital/quran_repository.dart';
import 'package:khatma_pro/features/tafsir/tafsir_service.dart';

import 'support/tafsir_harness.dart';

/// الإيماءة الحقيقية: ضغطة مطوّلة على آية في شاشة المصحف، والشيت لازم يفتح
/// بتفسير نفس الآية اللي تحت الإصبع.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final h = TafsirHarness();

  setUpAll(TafsirHarness.loadFonts);
  setUp(h.reset);

  testWidgets('ضغطة مطوّلة على آية بتفتح الشيت بتفسير نفس الآية',
      (tester) async {
    await h.pumpMushaf(tester);
    await tester.runAsync(() => TafsirService.load());
    final verses = QuranRepository.instance.page(TafsirHarness.page).verses;
    final idx = verses.length ~/ 2;
    final verse = verses[idx];

    await tester.longPressAt(h.centerOfVerse(tester, idx));
    await h.settleSheet(tester);

    expect(find.text('تفسير الآية'), findsOneWidget,
        reason: 'الضغطة المطوّلة لازم تفتح شيت التفسير');
    final card = tester.widget<Text>(find.byKey(const Key('tafsirAyahText')));
    expect(card.data, verse.text, reason: 'كارت الآية لازم يكون آية الإصبع');
    final expected = await tester.runAsync(() => TafsirService.textFor(
        TafsirService.defaultEditionId, verse.surah, verse.ayah));
    expect(expected, isNotNull);
    expect(find.text(expected!), findsOneWidget);
    await h.dispose(tester);
  });
}
