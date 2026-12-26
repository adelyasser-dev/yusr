import 'package:flutter_test/flutter_test.dart';
import 'package:khatma_pro/features/reading/digital/quran_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('dump four ayat', () async {
    await QuranRepository.instance.ensureLoaded();
    final want = {'2:255', '4:34', '5:38', '24:31'};
    final found = <String, String>{};
    for (var p = 1; p <= 604; p++) {
      for (final v in QuranRepository.instance.page(p).verses) {
        final k = '${v.surah}:${v.ayah}';
        if (want.contains(k)) found[k] = v.text;
      }
    }
    for (final k in ['2:255', '4:34', '5:38', '24:31']) {
      // ignore: avoid_print
      print('AYAH $k >>>${found[k] ?? "MISSING"}<<<');
    }
  });
}
