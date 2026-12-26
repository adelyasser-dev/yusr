import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/features/reading/digital/quran_repository.dart';

/// بدايات الأجزاء لازم تطابق مصحف المدينة.
/// الجدول تحت متأخد من Quran.com API v4 (`/juzs` → `verse_mapping`)،
/// والمرجع: أول آية في كل جزء + صفحتها في مصحف المدينة (604 صفحة).
///
/// كان فيه أربع حدود غلط في البيانات (٤، ٧، ١١، ٢٦): الجزء كان بيبدأ من
/// آية متأخرة، فدوسة «الجزء ٤» كانت بتنقل لصفحة ٦٣ بدل ٦٢.
const _juzStarts = <int, String>{
  1: '1:1',
  2: '2:142',
  3: '2:253',
  4: '3:93',
  5: '4:24',
  6: '4:148',
  7: '5:82',
  8: '6:111',
  9: '7:88',
  10: '8:41',
  11: '9:93',
  12: '11:6',
  13: '12:53',
  14: '15:1',
  15: '17:1',
  16: '18:75',
  17: '21:1',
  18: '23:1',
  19: '25:21',
  20: '27:56',
  21: '29:46',
  22: '33:31',
  23: '36:28',
  24: '39:32',
  25: '41:47',
  26: '46:1',
  27: '51:31',
  28: '58:1',
  29: '67:1',
  30: '78:1',
};

const _juzFirstPage = <int, int>{
  1: 1,
  2: 22,
  3: 42,
  4: 62,
  5: 82,
  6: 102,
  7: 121,
  8: 142,
  9: 162,
  10: 182,
  11: 201,
  12: 222,
  13: 242,
  14: 262,
  15: 282,
  16: 302,
  17: 322,
  18: 342,
  19: 362,
  20: 382,
  21: 402,
  22: 422,
  23: 442,
  24: 462,
  25: 482,
  26: 502,
  27: 522,
  28: 542,
  29: 562,
  30: 582,
};

void main() {
  final repo = QuranRepository.instance;

  setUpAll(() {
    repo.loadFromText(File('assets/quran/mushaf.dat').readAsStringSync());
  });

  test('كل جزء بيبدأ من صفحته الصح في مصحف المدينة', () {
    final wrong = <String>[];
    for (var j = 1; j <= 30; j++) {
      final actual = repo.pageOfJuz(j);
      if (actual != _juzFirstPage[j]) {
        wrong.add('جزء $j: متوقع ${_juzFirstPage[j]}، لقيت $actual');
      }
    }
    expect(wrong, isEmpty, reason: wrong.join(' · '));
  });

  test('أول آية في الجزء هي اللي على أول صفحة فيه', () {
    for (var j = 1; j <= 30; j++) {
      final key = _juzStarts[j]!;
      final page = int.parse(key.split(':')[0]);
      final ayah = int.parse(key.split(':')[1]);
      final startPage = repo.pageOfJuz(j);
      var found = false;
      for (final v in repo.page(startPage).verses) {
        if (v.surah == page && v.ayah == ayah) found = true;
      }
      expect(found, isTrue,
          reason: 'أول آية في الجزء $j ($key) مش على صفحة $startPage');
    }
  });

  test('الجزء بيزيد بالتدريج على صفحات المصحف', () {
    var previous = 0;
    for (var p = 1; p <= QuranRepository.pageCount; p++) {
      final juz = repo.page(p).juz;
      expect(juz, greaterThanOrEqualTo(previous),
          reason: 'صفحة $p: الجزء $juz بعد $previous');
      previous = juz;
    }
    expect(previous, 30);
  });
}
