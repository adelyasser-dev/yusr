import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/features/hadith/hadith_repository.dart';

/// النصوص المدمجة: الأرقام لازم تطابق الملفات، وكل باب لازم يفتح.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('فهرس رياض الصالحين: ٢٠ كتاب و٣٦٦ باب و١٨٩٦ حديث', () async {
    final index = await HadithRepository.riyadIndex();
    expect(index.books.length, 20);
    expect(index.chapters, 366);
    expect(index.hadiths, 1896);
    final counted = index.books.fold<int>(0, (a, b) => a + b.count);
    expect(counted, index.hadiths, reason: 'مجموع الكتب = الإجمالي');
    final chs = index.books.fold<int>(0, (a, b) => a + b.chapters.length);
    expect(chs, index.chapters);
  });

  test('كل باب بيفتح وبيجيب أحاديثه', () async {
    final index = await HadithRepository.riyadIndex();
    var total = 0;
    for (final b in index.books) {
      for (final c in b.chapters) {
        final items = await HadithRepository.riyadChapter(c.number);
        expect(items.length, c.count, reason: 'عدد أحاديث الباب ${c.number}');
        expect(items.every((h) => h.text.trim().isNotEmpty), isTrue,
            reason: 'باب ${c.number} فيه حديث فاضي');
        total += items.length;
      }
    }
    expect(total, index.hadiths);
  });

  test('الأربعين النووية ٤٢ حديث', () async {
    final items = await HadithRepository.nawawi40();
    expect(items.length, 42);
    expect(items.first.number, 1);
    expect(
      HadithRepository.normalize(items.first.text)
          .contains(HadithRepository.normalize('إنما الأعمال')),
      isTrue,
      reason: 'الحديث الأول بالنص المشكّل',
    );
  });

  test('البحث بيلاقي بالكلمة وبيرجّع مكان الحديث', () async {
    final hits = await HadithRepository.search('الصبر', limit: 10);
    expect(hits, isNotEmpty);
    expect(hits.length, lessThanOrEqualTo(10));
    for (final h in hits) {
      expect(HadithRepository.normalize(h.text).contains('الصبر'), isTrue);
      expect(h.chapter, greaterThan(0));
      expect(h.chapterTitle, isNotEmpty);
    }
  });

  test('التطبيع بيلاقي الهمزات والتشكيل', () {
    expect(HadithRepository.normalize('الإخلاص'), HadithRepository.normalize('الاخلاص'));
    expect(HadithRepository.normalize('صَلَّى'), HadithRepository.normalize('صلى'));
    expect(HadithRepository.normalize('رحمة'), HadithRepository.normalize('رحمه'));
  });
}
