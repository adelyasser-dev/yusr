import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khatma_pro/features/reading/digital/quran_repository.dart';

/// اختبارات بيانات المصحف المضمّن — بتتأكد إن الـ 604 صفحة سليمة
/// وإن ترقيم الصفحات/الأجزاء/الأحزاب مطابق لمصحف المدينة.
void main() {
  final repo = QuranRepository.instance;

  setUpAll(() {
    final raw = File('assets/quran/mushaf.dat').readAsStringSync();
    repo.loadFromText(raw);
  });

  test('الملف فيه 604 صفحة كلها فيها آيات', () {
    for (var p = 1; p <= QuranRepository.pageCount; p++) {
      final page = repo.page(p);
      expect(page.number, p, reason: 'ترقيم الصفحة $p');
      expect(page.verses, isNotEmpty, reason: 'صفحة $p فاضية');
      expect(page.juz, inInclusiveRange(1, 30), reason: 'جزء صفحة $p');
      expect(page.hizb, inInclusiveRange(1, 60), reason: 'حزب صفحة $p');
      for (final v in page.verses) {
        expect(v.text.trim(), isNotEmpty, reason: 'آية ${v.key} فاضية');
        expect(v.text, isNot(contains('\u001f')));
      }
    }
  });

  test('إجمالي الآيات 6236 وكل مفتاح فريد', () {
    final keys = <String>{};
    var count = 0;
    for (var p = 1; p <= QuranRepository.pageCount; p++) {
      for (final v in repo.page(p).verses) {
        count++;
        keys.add(v.key);
      }
    }
    expect(count, 6236);
    expect(keys.length, 6236);
  });

  test('بدايات الصفحات مطابقة للمصحف', () {
    expect(repo.page(1).verses.first.key, '1:1');
    expect(repo.page(1).verses.length, 7);          // الفاتحة كاملة
    expect(repo.page(2).verses.first.key, '2:1');   // أول البقرة
    expect(repo.page(604).verses.last.key, '114:6'); // آخر الناس
    expect(repo.page(1).verses.first.text.trim(),
        startsWith('بِسْمِ'));
  });

  test('الأجزاء والأحزاب والسور بتبدأ من الصفحات الصح', () {
    expect(repo.pageOfJuz(1), 1);
    expect(repo.pageOfJuz(2), 22);
    expect(repo.pageOfJuz(30), 582);
    expect(repo.pageOfHizb(1), 1);
    expect(repo.pageOfHizb(2), 12);
    expect(repo.pageOfSurah(1), 1);
    expect(repo.pageOfSurah(2), 2);
    expect(repo.pageOfSurah(18), 293);
    expect(repo.pageOfSurah(114), 604);
  });

  test('كل جزء وكل حزب ليهم صفحة', () {
    for (var j = 1; j <= QuranRepository.juzCount; j++) {
      expect(repo.pageOfJuz(j), greaterThan(0), reason: 'جزء $j');
    }
    for (var h = 1; h <= QuranRepository.hizbCount; h++) {
      expect(repo.pageOfHizb(h), greaterThan(0), reason: 'حزب $h');
    }
  });

  test('أسماء السور 114', () {
    expect(QuranRepository.surahNames.length, 114);
    expect(QuranRepository.surahName(1), 'الفاتحة');
    expect(QuranRepository.surahName(2), 'البقرة');
    expect(QuranRepository.surahName(114), 'الناس');
  });
}
