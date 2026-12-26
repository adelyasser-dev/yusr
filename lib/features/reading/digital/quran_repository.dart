import 'dart:convert';

import 'package:flutter/services.dart';
import '../../../core/utils/arabic_numbers.dart';

/// آية واحدة في صفحة المصحف.
class QuranVerse {
  final int surah;
  final int ayah;
  final String text;

  const QuranVerse(this.surah, this.ayah, this.text);

  String get key => '$surah:$ayah';
}

/// صفحة من مصحف المدينة (604 صفحة) بنصها العثماني.
class QuranPage {
  final int number;
  final int juz;
  final int hizb;   // 1..60
  final int rub;    // ربع الحزب 1..240
  final List<QuranVerse> verses;

  const QuranPage({
    required this.number,
    required this.juz,
    required this.hizb,
    required this.rub,
    required this.verses,
  });

  int get firstSurah => verses.first.surah;
  int get lastSurah  => verses.last.surah;

  /// السور التي تبدأ داخل هذه الصفحة (لها عنوان في نص المصحف).
  List<int> get surahStarts => verses
      .where((v) => v.ayah == 1)
      .map((v) => v.surah)
      .toList(growable: false);
}

/// نتيجة بحث: آية مطابقة.
class AyahHit {
  final String key;        // '2:153'
  final int    surah;
  final int    ayah;
  final int    page;
  final String text;       // النص العثماني كامل
  final int    matchStart; // موضع الكلمة المطابقة في [text]
  final int    matchEnd;

  const AyahHit({
    required this.key,
    required this.surah,
    required this.ayah,
    required this.page,
    required this.text,
    required this.matchStart,
    required this.matchEnd,
  });
}

/// صف واحد في فهرس البحث — النص مطبَّع عشان المقارنة تبقى من غير تشكيل.
class _SearchRow {
  final String key;
  final int    surah;
  final int    ayah;
  final int    page;
  final String raw;
  final String norm;
  const _SearchRow(this.key, this.surah, this.ayah, this.page, this.raw, this.norm);
}

/// مستودع المصحف — يقرأ البيانات من الأصل المضمّن `assets/quran/mushaf.dat`
/// ولا يستخدم الشبكة إطلاقاً.
///
/// الملف: سطر لكل صفحة بالشكل
///   رقم الصفحة \t الجزء \t الحزب \t الربع \t (سورة:آية \u001f النص)…
class QuranRepository {
  QuranRepository._();

  static final QuranRepository instance = QuranRepository._();

  static const String assetPath = 'assets/quran/mushaf.dat';
  static const int pageCount = 604;

  /// المصحف 30 جزءاً و60 حزباً و240 ربعاً.
  static const int juzCount = 30;
  static const int hizbCount = 60;
  static const int rubCount = 240;

  static const String _us = '\u001f';

  List<String>? _lines;
  final Map<int, QuranPage> _pageCache = <int, QuranPage>{};
  final Map<int, int> _juzFirstPage  = <int, int>{};
  final Map<int, int> _hizbFirstPage = <int, int>{};
  final Map<int, int> _rubFirstPage  = <int, int>{};
  final Map<int, int> _surahFirstPage = <int, int>{};
  final Map<int, int> _surahAyahCount = <int, int>{};
  List<_SearchRow>? _searchIndex;

  bool get isLoaded => _lines != null;

  /// تحميل الملف مرة واحدة (≈1.4 ميجا) — أول فتح للمصحف فقط.
  Future<void> ensureLoaded() async {
    if (_lines != null) return;
    loadFromText(await rootBundle.loadString(assetPath));
  }

  /// تحميل من نص خام — بيستخدمه الاختبار عشان يقرأ الملف من غير asset bundle.
  void loadFromText(String raw) {
    if (_lines != null) return;

    final lines = const LineSplitter().convert(raw);
    if (lines.length < pageCount) {
      throw StateError(arStr('ملف المصحف ناقص: ${lines.length} صفحة'));
    }

    _lines = lines;

    for (final line in lines) {
      final fields = line.split('\t');
      if (fields.length < 4) continue;
      final page = int.tryParse(fields[0]);
      final juz  = int.tryParse(fields[1]);
      final hizb = int.tryParse(fields[2]);
      final rub  = int.tryParse(fields[3]);
      if (page == null || juz == null || hizb == null || rub == null) continue;

      _juzFirstPage.putIfAbsent(juz, () => page);
      _hizbFirstPage.putIfAbsent(hizb, () => page);
      _rubFirstPage.putIfAbsent(rub, () => page);
    }

    // أول صفحة لكل سورة + عدد آيات كل سورة
    for (var p = 1; p <= pageCount; p++) {
      final pg = page(p);
      for (final s in pg.surahStarts) {
        _surahFirstPage.putIfAbsent(s, () => p);
      }
      for (final v in pg.verses) {
        _surahAyahCount[v.surah] = (_surahAyahCount[v.surah] ?? 0) + 1;
      }
    }
  }

  /// صفحة برقمها (1..604). تُحلَّل عند الطلب وتُحفظ في ذاكرة مؤقتة صغيرة.
  QuranPage page(int number) {
    final n = number.clamp(1, pageCount);
    final cached = _pageCache[n];
    if (cached != null) return cached;

    final lines = _lines;
    if (lines == null) {
      throw StateError('QuranRepository.ensureLoaded() لم تُستدعَ بعد');
    }

    final page = _parseLine(lines[n - 1], n);
    if (_pageCache.length > 40) _pageCache.clear();
    _pageCache[n] = page;
    return page;
  }

  QuranPage _parseLine(String line, int fallbackNumber) {
    final fields = line.split('\t');
    final number = int.tryParse(fields[0]) ?? fallbackNumber;
    final juz    = fields.length > 1 ? int.tryParse(fields[1]) ?? 0 : 0;
    final hizb   = fields.length > 2 ? int.tryParse(fields[2]) ?? 0 : 0;
    final rub    = fields.length > 3 ? int.tryParse(fields[3]) ?? 0 : 0;

    final verses = <QuranVerse>[];
    if (fields.length > 4 && fields[4].isNotEmpty) {
      final parts = fields[4].split(_us);
      for (var i = 0; i + 1 < parts.length; i += 2) {
        final keyParts = parts[i].split(':');
        if (keyParts.length != 2) continue;
        final surah = int.tryParse(keyParts[0]);
        final ayah  = int.tryParse(keyParts[1]);
        if (surah == null || ayah == null) continue;
        verses.add(QuranVerse(surah, ayah, parts[i + 1]));
      }
    }

    return QuranPage(
      number: number,
      juz: juz,
      hizb: hizb,
      rub: rub,
      verses: verses,
    );
  }

  int pageOfJuz(int juz) =>
      _juzFirstPage[juz.clamp(1, juzCount)] ?? 1;

  int pageOfHizb(int hizb) =>
      _hizbFirstPage[hizb.clamp(1, hizbCount)] ?? 1;

  int pageOfRub(int rub) =>
      _rubFirstPage[rub.clamp(1, rubCount)] ?? 1;

  int pageOfSurah(int surah) =>
      _surahFirstPage[surah.clamp(1, 114)] ?? 1;

  /// عدد آيات السورة — من الملف نفسه، مش من جدول خارجي.
  int surahAyahCount(int surah) => _surahAyahCount[surah] ?? 0;

  /// مكية ولا مدنية — ٢٨ سورة مدنية، من quran.com API v4 (متطابق مع
  /// alquran.cloud): ٢، ٣، ٤، ٥، ٨، ٩، ١٣، ٢٢، ٢٤، ٣٣، ٤٧، ٤٨، ٤٩، ٥٥،
  /// ٥٧، ٥٨، ٥٩، ٦٠، ٦١، ٦٢، ٦٣، ٦٤، ٦٥، ٦٦، ٧٦، ٩٨، ٩٩، ١١٠.
  static bool surahIsMadani(int surah) => madaniSurahs.contains(surah);

  static const Set<int> madaniSurahs = <int>{
    2, 3, 4, 5, 8, 9, 13, 22, 24, 33, 47, 48, 49, 55,
    57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 76, 98, 99, 110,
  };

  /// أول آية في الجزء (مفتاح 'سورة:آية') — عشان الفهرس يفتح الجزء من أوله.
  static const Map<int, String> juzStartKeys = <int, String>{
    1: '1:1', 2: '2:142', 3: '2:253', 4: '3:93', 5: '4:24', 6: '4:148',
    7: '5:82', 8: '6:111', 9: '7:88', 10: '8:41', 11: '9:93', 12: '11:6',
    13: '12:53', 14: '15:1', 15: '17:1', 16: '18:75', 17: '21:1', 18: '23:1',
    19: '25:21', 20: '27:56', 21: '29:46', 22: '33:31', 23: '36:28',
    24: '39:32', 25: '41:47', 26: '46:1', 27: '51:31', 28: '58:1',
    29: '67:1', 30: '78:1',
  };

  /// نص أول آية في الجزء — لعرضه في ليستة الأجزاء.
  String juzOpening(int juz) {
    final key = juzStartKeys[juz];
    if (key == null) return '';
    final parts = key.split(':');
    final s = int.tryParse(parts[0]);
    final a = int.tryParse(parts[1]);
    if (s == null || a == null) return '';
    for (final v in page(pageOfJuz(juz)).verses) {
      if (v.surah == s && v.ayah == a) return v.text;
    }
    // أول آية في الجزء ممكن تكون على صفحة قبل صفحة البداية بسطر
    final pg = page(pageOfJuz(juz));
    for (final v in pg.verses) {
      if (v.surah == s) return v.text;
    }
    return '';
  }

  // ── البحث ────────────────────────────────────────────────────────────────

  /// تطبيع النص العربي للمقارنة: شيل التشكيل وعلامات الوقف والتطويل،
  /// وتوحيد الألف والياء والتاء المربوطة والهمزات.
  static String normalize(String s) {
    final b = StringBuffer();
    for (final r in s.runes) {
      if ((r >= 0x064B && r <= 0x065F) ||
          r == 0x0670 ||
          (r >= 0x06D6 && r <= 0x06ED) ||
          r == 0x0640 ||
          (r >= 0x0610 && r <= 0x0615) ||
          r == 0x0653 ||
          r == 0x0654 ||
          r == 0x0655) {
        continue;
      }
      var c = r;
      if (c == 0x0623 || c == 0x0625 || c == 0x0622 || c == 0x0671) c = 0x0627;
      if (c == 0x0649) c = 0x064A;
      if (c == 0x0624) c = 0x0648;
      if (c == 0x0626) c = 0x064A;
      if (c == 0x0629) c = 0x0647;
      b.writeCharCode(c);
    }
    return b.toString();
  }

  /// نفس التطبيع، ومعاه خريطة لكل حرف لموضعه في النص الأصلي — عشان نعرف
  /// نلوّن الكلمة المطابقة في النص العثماني.
  static (String, List<int>) normalizeMapped(String s) {
    final b = StringBuffer();
    final map = <int>[];
    var i = 0;
    for (final r in s.runes) {
      final drop = (r >= 0x064B && r <= 0x065F) ||
          r == 0x0670 ||
          (r >= 0x06D6 && r <= 0x06ED) ||
          r == 0x0640 ||
          (r >= 0x0610 && r <= 0x0615) ||
          r == 0x0653 ||
          r == 0x0654 ||
          r == 0x0655;
      if (!drop) {
        var c = r;
        if (c == 0x0623 || c == 0x0625 || c == 0x0622 || c == 0x0671) c = 0x0627;
        if (c == 0x0649) c = 0x064A;
        if (c == 0x0624) c = 0x0648;
        if (c == 0x0626) c = 0x064A;
        if (c == 0x0629) c = 0x0647;
        b.writeCharCode(c);
        map.add(i);
      }
      i += String.fromCharCode(r).length;
    }
    return (b.toString(), map);
  }

  void _buildSearchIndex() {
    if (_searchIndex != null) return;
    final rows = <_SearchRow>[];
    for (var p = 1; p <= pageCount; p++) {
      for (final v in page(p).verses) {
        rows.add(_SearchRow(v.key, v.surah, v.ayah, p, v.text,
            normalize(v.text)));
      }
    }
    _searchIndex = rows;
  }

  /// بحث نصي في المصحف كله، بالترتيب: صفحة ثم آية.
  /// الاستعلام بيتطبع بنفس قواعد النص، فالتشكيل مش مهم في الكتابة.
  List<AyahHit> search(String query, {int limit = 60}) {
    final nq = normalize(query.trim());
    if (nq.isEmpty) return const <AyahHit>[];
    _buildSearchIndex();
    final rows = _searchIndex!;
    final hits = <AyahHit>[];
    for (final r in rows) {
      final at = r.norm.indexOf(nq);
      if (at < 0) continue;
      final (_, map) = normalizeMapped(r.raw);
      if (at >= map.length) continue;
      final start = map[at];
      final end = map[(at + nq.length - 1).clamp(0, map.length - 1)] + 1;
      hits.add(AyahHit(
        key: r.key,
        surah: r.surah,
        ayah: r.ayah,
        page: r.page,
        text: r.raw,
        matchStart: start,
        matchEnd: end,
      ));
      if (hits.length >= limit) break;
    }
    return hits;
  }

  /// صفحة الآية — من الفهرس المطبَّع.
  int? pageOfAyah(String key) {
    _buildSearchIndex();
    for (final r in _searchIndex!) {
      if (r.key == key) return r.page;
    }
    return null;
  }

  /// عدد الأحزاب الكاملة قبل بداية صفحة معيّنة — للعرض فقط.
  static String surahName(int surah) =>
      (surah >= 1 && surah <= surahNames.length) ? surahNames[surah - 1] : '';

  static const List<String> surahNames = <String>[
  'الفاتحة',
  'البقرة',
  'آل عمران',
  'النساء',
  'المائدة',
  'الأنعام',
  'الأعراف',
  'الأنفال',
  'التوبة',
  'يونس',
  'هود',
  'يوسف',
  'الرعد',
  'ابراهيم',
  'الحجر',
  'النحل',
  'الإسراء',
  'الكهف',
  'مريم',
  'طه',
  'الأنبياء',
  'الحج',
  'المؤمنون',
  'النور',
  'الفرقان',
  'الشعراء',
  'النمل',
  'القصص',
  'العنكبوت',
  'الروم',
  'لقمان',
  'السجدة',
  'الأحزاب',
  'سبإ',
  'فاطر',
  'يس',
  'الصافات',
  'ص',
  'الزمر',
  'غافر',
  'فصلت',
  'الشورى',
  'الزخرف',
  'الدخان',
  'الجاثية',
  'الأحقاف',
  'محمد',
  'الفتح',
  'الحجرات',
  'ق',
  'الذاريات',
  'الطور',
  'النجم',
  'القمر',
  'الرحمن',
  'الواقعة',
  'الحديد',
  'المجادلة',
  'الحشر',
  'الممتحنة',
  'الصف',
  'الجمعة',
  'المنافقون',
  'التغابن',
  'الطلاق',
  'التحريم',
  'الملك',
  'القلم',
  'الحاقة',
  'المعارج',
  'نوح',
  'الجن',
  'المزمل',
  'المدثر',
  'القيامة',
  'الانسان',
  'المرسلات',
  'النبإ',
  'النازعات',
  'عبس',
  'التكوير',
  'الإنفطار',
  'المطففين',
  'الإنشقاق',
  'البروج',
  'الطارق',
  'الأعلى',
  'الغاشية',
  'الفجر',
  'البلد',
  'الشمس',
  'الليل',
  'الضحى',
  'الشرح',
  'التين',
  'العلق',
  'القدر',
  'البينة',
  'الزلزلة',
  'العاديات',
  'القارعة',
  'التكاثر',
  'العصر',
  'الهمزة',
  'الفيل',
  'قريش',
  'الماعون',
  'الكوثر',
  'الكافرون',
  'النصر',
  'المسد',
  'الإخلاص',
  'الفلق',
  'الناس'
  ];
}
