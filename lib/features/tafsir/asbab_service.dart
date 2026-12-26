import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// أسباب النزول لآية واحدة، من أصول محلية بالكامل — مفيش أي طلب شبكة هنا.
///
/// الشكل زي التفاسير: ملف لكل سورة (`assets/tafsir/asbab/<surah>.json`)،
/// فالذاكرة بتشيل سورة واحدة بس وقت القراءة. ٨٢ سورة فيها أسباب نزول من
/// ١١٤، والآيات اللي ليها سبب ٥٦٤ آية.
class AsbabEdition {
  final String id;
  final String name;
  final String author;
  final String source;
  final String url;
  final String version;

  const AsbabEdition({
    required this.id,
    required this.name,
    required this.author,
    required this.source,
    required this.url,
    required this.version,
  });

  /// السطر اللي بيتكتب تحت النص في الشيت — بيوضّح مصدر الكتاب والنسخة.
  /// التاريخ محاط بعلامتين LRM عشان الأرقام ماتتقلبش في وسط النص العربي.
  String get credit =>
      '$name — $author — عن $source — إصدار \u200E$version\u200E';

  factory AsbabEdition.fromJson(Map<String, dynamic> j) => AsbabEdition(
        id: j['id'] as String,
        name: j['name'] as String,
        author: j['author'] as String,
        source: j['source'] as String,
        url: j['url'] as String,
        version: j['version'] as String,
      );
}

class AsbabService {
  AsbabService._();

  static AsbabEdition? _edition;
  static bool _loaded = false;

  /// آخر سورتين اتقرأوا — صفحة المصحف بتقع على سورة أو اتنين.
  static final Map<int, Map<int, String>> _cache = <int, Map<int, String>>{};

  static AsbabEdition? get edition => _edition;
  static bool get isLoaded => _loaded;

  /// تحميل الفهرس مرة واحدة. لو الملف مش موجود بنكمّل من غيره — الشيت
  /// بيعرض التفسير عادي، وقسم سبب النزول بس هو اللي مايظهرش.
  static Future<void> load() async {
    if (_loaded) return;
    try {
      final raw =
          await rootBundle.loadString('assets/tafsir/asbab/index.json');
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final list = j['editions'] as List;
      if (list.isNotEmpty) {
        _edition = AsbabEdition.fromJson(list.first as Map<String, dynamic>);
      }
    } catch (_) {
      _edition = null;
    }
    _loaded = true;
  }

  static Future<Map<int, String>> _surah(int surah) async {
    final cached = _cache[surah];
    if (cached != null) return cached;
    var ayat = const <int, String>{};
    try {
      final raw =
          await rootBundle.loadString('assets/tafsir/asbab/$surah.json');
      final j = jsonDecode(raw) as Map<String, dynamic>;
      ayat = <int, String>{
        for (final e in (j['ayat'] as Map<String, dynamic>).entries)
          int.parse(e.key): e.value as String,
      };
    } catch (_) {
      // سورة ملهاش أسباب نزول في الكتاب — مفيش ملف أصلاً.
      ayat = const <int, String>{};
    }
    _cache[surah] = ayat;
    while (_cache.length > 2) {
      _cache.remove(_cache.keys.first);
    }
    return ayat;
  }

  /// سبب النزول، أو null لو الآية ملهاش سبب في الكتاب.
  static Future<String?> textFor(int surah, int ayah) async {
    if (surah < 1 || surah > 114) return null;
    if (ayah < 1) return null;
    final ayat = await _surah(surah);
    final t = ayat[ayah];
    return (t == null || t.trim().isEmpty) ? null : t;
  }

  /// للاختبارات: بيفضّي الكاش.
  static void debugReset() {
    _cache.clear();
    _edition = null;
    _loaded = false;
  }
}
