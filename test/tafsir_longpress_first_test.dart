import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/features/reading/digital/quran_repository.dart';
import 'package:khatma_pro/features/tafsir/tafsir_service.dart';

import 'support/tafsir_harness.dart';

/// نفس الإيماءة على أول آية في الصفحة: أول حرف في النص.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final h = TafsirHarness();

  setUpAll(TafsirHarness.loadFonts);
  setUp(h.reset);

  testWidgets('ضغطة مطوّلة على أول آية في الصفحة', (tester) async {
    await h.pumpMushaf(tester);
    await tester.runAsync(() => TafsirService.load());
    final verse = QuranRepository.instance.page(TafsirHarness.page).verses.first;

    await tester.longPressAt(h.centerOfVerse(tester, 0));
    await h.settleSheet(tester);

    expect(find.text('تفسير الآية'), findsOneWidget);
    final card = tester.widget<Text>(find.byKey(const Key('tafsirAyahText')));
    expect(card.data, verse.text);
    final expected = await tester.runAsync(() => TafsirService.textFor(
        TafsirService.defaultEditionId, verse.surah, verse.ayah));
    expect(find.text(expected!), findsOneWidget);
    await h.dispose(tester);
  });
}
