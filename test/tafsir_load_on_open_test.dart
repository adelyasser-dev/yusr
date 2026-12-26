import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/features/tafsir/tafsir_service.dart';

import 'support/tafsir_harness.dart';

/// التفسير لازم يكون محمّل بمجرد فتح المصحف، من غير ما المستخدم يعدّي على
/// شاشة المصادر.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final h = TafsirHarness();

  setUpAll(TafsirHarness.loadFonts);
  setUp(h.reset);

  testWidgets('التفسير بيتحمّل مع فتح المصحف قبل أي إيماءة', (tester) async {
    expect(TafsirService.editions, isEmpty);
    await h.pumpMushaf(tester);
    expect(TafsirService.editions.length, 2);
    expect(TafsirService.edition('moyassar'), isNotNull);
    expect(TafsirService.edition('mokhtasar'), isNotNull);
    await h.dispose(tester);
  });
}
