import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// حديث واحد: رقمه في الكتاب، ونصه.
class HadithItem {
  final int number;
  final String text;

  const HadithItem({required this.number, required this.text});
}

/// باب في الفهرس: رقمه، عنوانه، وعدد أحاديثه.
class HadithChapterRef {
  final int number;
  final String title;
  final int count;

  const HadithChapterRef({
    required this.number,
    required this.title,
    required this.count,
  });
}

/// كتاب (kitab) في رياض الصالحين، وأبوابه.
class HadithBook {
  final String number;
  final String title;
  final int count;
  final List<HadithChapterRef> chapters;

  const HadithBook({
    required this.number,
    required this.title,
    required this.count,
    required this.chapters,
  });
}

/// فهرس رياض الصالحين: الأبواب والكتب والأرقام.
class HadithIndex {
  final String title;
  final String author;
  final List<HadithBook> books;
  final int chapters;
  final int hadiths;

  const HadithIndex({
    required this.title,
    required this.author,
    required this.books,
    required this.chapters,
    required this.hadiths,
  });
}

/// نتيجة بحث: الحديث ومكانه.
class HadithHit {
  final int number;
  final int chapter;
  final String chapterTitle;
  final String text;

  const HadithHit({
    required this.number,
    required this.chapter,
    required this.chapterTitle,
    required this.text,
  });
}

/// قراية نصوص الحديث من ملفات جوه التطبيق — أوفلاين بالكامل.
///
/// رياض الصالحين مقسّم باب لكل ملف (`assets/hadith/riyad/cNNN.json`)، فالشاشة
/// بتحمّل باب واحد بس في الذاكرة. الفهرس لوحده صغير وبيتحمّل مرة واحدة.
/// البحث بيلف على الأبواب باب باب وبيقف أول ما يجمع [limit] نتيجة، عشان
/// مايفضلش يحمّل الكتاب كله عشان كلمة.
class HadithRepository {
  HadithRepository._();

  static const String _base = 'assets/hadith';
  static const String nawawiAsset = '$_base/nawawi40.json';
  static const String indexAsset = '$_base/riyad_index.json';

  static HadithIndex? _index;
  static List<HadithItem>? _nawawi;
  static final Map<int, List<HadithItem>> _chapters = <int, List<HadithItem>>{};

  static String chapterAsset(int n) =>
      '$_base/riyad/c${n.toString().padLeft(3, '0')}.json';

  /// فهرس رياض الصالحين (بيتحمّل مرة واحدة).
  static Future<HadithIndex> riyadIndex() async {
    final cached = _index;
    if (cached != null) return cached;
    final raw = await rootBundle.loadString(indexAsset);
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final books = <HadithBook>[];
    for (final b in (j['books'] as List)) {
      final bm = b as Map<String, dynamic>;
      books.add(HadithBook(
        number: '${bm['n']}',
        title: '${bm['title']}',
        count: (bm['count'] as num).toInt(),
        chapters: [
          for (final c in (bm['chapters'] as List))
            HadithChapterRef(
              number: ((c as Map)['n'] as num).toInt(),
              title: '${c['t']}',
              count: (c['c'] as num).toInt(),
            ),
        ],
      ));
    }
    final index = HadithIndex(
      title: '${j['title']}',
      author: '${j['author']}',
      books: books,
      chapters: (j['chapters'] as num).toInt(),
      hadiths: (j['hadiths'] as num).toInt(),
    );
    _index = index;
    return index;
  }

  /// باب واحد من رياض الصالحين.
  static Future<List<HadithItem>> riyadChapter(int n) async {
    final cached = _chapters[n];
    if (cached != null) return cached;
    final raw = await rootBundle.loadString(chapterAsset(n));
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final items = [
      for (final h in (j['hadiths'] as List))
        HadithItem(
          number: int.tryParse('${(h as Map)['n']}') ?? 0,
          text: '${h['t']}',
        ),
    ];
    _chapters[n] = items;
    return items;
  }

  /// الأربعين النووية كاملة (٤٢ حديث).
  static Future<List<HadithItem>> nawawi40() async {
    final cached = _nawawi;
    if (cached != null) return cached;
    final raw = await rootBundle.loadString(nawawiAsset);
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final items = [
      for (final h in (j['hadiths'] as List))
        HadithItem(
          number: ((h as Map)['n'] as num).toInt(),
          text: '${h['t']}',
        ),
    ];
    _nawawi = items;
    return items;
  }

  /// عنوان باب من غير تحميل ملفه (من الفهرس).
  static Future<String> chapterTitle(int n) async {
    final index = await riyadIndex();
    for (final b in index.books) {
      for (final c in b.chapters) {
        if (c.number == n) return c.title;
      }
    }
    return 'باب $n';
  }

  /// تشكيل وهمزات وألفات مقصورة — البحث لازم يلاقي «الاخلاص» و«الإخلاص».
  static String normalize(String s) {
    final noTashkeel = s.replaceAll(
        RegExp('[\u064B-\u0652\u0670\u0640]'), '');
    return noTashkeel
        .replaceAll(RegExp('[أإآ]'), 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .toLowerCase();
  }

  /// بحث نصي بسيط بالكلمة: بيلف على الأبواب ويقف عند [limit].
  ///
  /// [onProgress] بتتنادى بعد كل باب عشان الشاشة تعرض «بيدوّر…» بتقدّم.
  static Future<List<HadithHit>> search(
    String query, {
    int limit = 60,
    void Function(int done, int total)? onProgress,
  }) async {
    final q = normalize(query);
    if (q.isEmpty) return const [];
    final index = await riyadIndex();
    final titles = <int, String>{
      for (final b in index.books)
        for (final c in b.chapters) c.number: c.title,
    };
    final numbers = titles.keys.toList()..sort();
    final hits = <HadithHit>[];
    for (var i = 0; i < numbers.length; i++) {
      final n = numbers[i];
      final title = titles[n] ?? 'باب $n';
      final items = await riyadChapter(n);
      for (final h in items) {
        if (normalize(h.text).contains(q)) {
          hits.add(HadithHit(
            number: h.number,
            chapter: n,
            chapterTitle: title,
            text: h.text,
          ));
          if (hits.length >= limit) return hits;
        }
      }
      onProgress?.call(i + 1, numbers.length);
    }
    return hits;
  }
}
