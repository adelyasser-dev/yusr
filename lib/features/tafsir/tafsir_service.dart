import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// تفسير آية واحدة، من أصول محلية بالكامل — مفيش أي طلب شبكة هنا.
///
/// الشكل: ملف لكل سورة لكل طبعة (`assets/tafsir/<edition>/<surah>.json`)،
/// فالذاكرة بتشيل سورة واحدة بس وقت القراءة، مش الكتاب كله. الـAPK بيضغط
/// الملفات لوحده، فحجمها على القرص هو نفس حجمها مضغوطة تقريبًا.
class TafsirEdition {
  final String id;
  final String name;
  final String publisher;
  final String source;
  final String key;
  final String version;

  const TafsirEdition({
    required this.id,
    required this.name,
    required this.publisher,
    required this.source,
    required this.key,
    required this.version,
  });

  /// السطر اللي بيتكتب تحت التفسير في الشيت — ده اللي الرخصة بتطلبه.
  String get credit => '$name — $publisher — عن $source — إصدار $version';

  factory TafsirEdition.fromJson(Map<String, dynamic> j) => TafsirEdition(
        id: j['id'] as String,
        name: j['name'] as String,
        publisher: j['publisher'] as String,
        source: j['source'] as String,
        key: j['key'] as String,
        version: j['version'] as String,
      );
}

class TafsirService {
  TafsirService._();

  /// الطبعة اللي بتفتح أول مرة. الميسر هو الافتراضي.
  static const String defaultEditionId = 'moyassar';

  static List<TafsirEdition> _editions = const <TafsirEdition>[];
  static bool _loaded = false;

  /// آخر سورتين اتقرأوا لكل طبعة — صفحة المصحف بتقع على سورة أو اتنين.
  static final Map<String, Map<int, Map<int, String>>> _cache = {};

  static List<TafsirEdition> get editions => _editions;

  static TafsirEdition? edition(String id) {
    for (final e in _editions) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// تحميل فهرس الطبعات. بيتنادى من أكتر من مكان (بدء التطبيق، شاشة
  /// المصحف، شيت التفسير، شاشة المصادر) — التحميل التاني بيرجع فورًا لأن
  /// `_loaded` بتبقى true.
  static Future<void> load() async {
    if (_loaded) return;
    final raw = await rootBundle.loadString('assets/tafsir/editions.json');
    final j = jsonDecode(raw) as Map<String, dynamic>;
    _editions = (j['editions'] as List)
        .map((e) => TafsirEdition.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
    _loaded = true;
  }

  static Future<Map<int, String>> _surah(String editionId, int surah) async {
    // رقم سورة بره المصحف: بنرجّع فاضي بدل ما نحاول نقرا أصل مش موجود.
    if (surah < 1 || surah > 114) return const <int, String>{};
    final cached = _cache[editionId]?[surah];
    if (cached != null) return cached;
    final raw =
        await rootBundle.loadString('assets/tafsir/$editionId/$surah.json');
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final ayat = <int, String>{
      for (final e in (j['ayat'] as Map<String, dynamic>).entries)
        int.parse(e.key): e.value as String,
    };
    final bySurah = _cache.putIfAbsent(editionId, () => {});
    bySurah[surah] = ayat;
    // مابنخليش أكتر من سورتين في الذاكرة لكل طبعة.
    while (bySurah.length > 2) {
      bySurah.remove(bySurah.keys.first);
    }
    return ayat;
  }

  /// تفسير آية، أو null لو الطبعة مش موجودة أو الآية مش متغطاة.
  static Future<String?> textFor(String editionId, int surah, int ayah) async {
    if (edition(editionId) == null) return null;
    final ayat = await _surah(editionId, surah);
    final t = ayat[ayah];
    return (t == null || t.trim().isEmpty) ? null : t;
  }

  /// للاختبارات: بيفضّي الكاش.
  static void debugReset() {
    _cache.clear();
    _editions = const <TafsirEdition>[];
    _loaded = false;
  }
}
