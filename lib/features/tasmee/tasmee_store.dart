import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// علامة غلط على كلمة واحدة في آية.
///
/// آدل علّم غلطه بنفسه: إحنا مش بنحكم على التلاوة، مفيش موديل ولا نت.
/// العلامة هي الحقيقة الوحيدة، وبتتخزن بصفحتها وآيتها وكلمة رقم كام.
class TasmeeMark {
  final String id;
  final int surah;
  final int ayah;
  final int wordIndex; // يبدأ من ٠
  final String word;
  final int page;
  final String? note;
  final DateTime at;
  final String? sittingId;

  const TasmeeMark({
    required this.id,
    required this.surah,
    required this.ayah,
    required this.wordIndex,
    required this.word,
    required this.page,
    required this.at,
    this.note,
    this.sittingId,
  });

  String get key => '$surah:$ayah:$wordIndex';

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'surah': surah,
        'ayah': ayah,
        'wordIndex': wordIndex,
        'word': word,
        'page': page,
        'note': note,
        'at': at.toIso8601String(),
        'sittingId': sittingId,
      };

  static TasmeeMark? fromJson(Map<String, Object?> j) {
    final at = DateTime.tryParse('${j['at'] ?? ''}');
    if (at == null) return null;
    return TasmeeMark(
      id: '${j['id'] ?? ''}',
      surah: (j['surah'] as num?)?.toInt() ?? 0,
      ayah: (j['ayah'] as num?)?.toInt() ?? 0,
      wordIndex: (j['wordIndex'] as num?)?.toInt() ?? 0,
      word: '${j['word'] ?? ''}',
      page: (j['page'] as num?)?.toInt() ?? 0,
      note: j['note'] as String?,
      at: at,
      sittingId: j['sittingId'] as String?,
    );
  }
}

/// جلسة تسميع: تسجيل واحد محفوظ على الجهاز.
class TasmeeSitting {
  final String id;
  final int page;
  final int? surah;
  final DateTime at;
  final int seconds;
  final String path;

  const TasmeeSitting({
    required this.id,
    required this.page,
    required this.at,
    required this.seconds,
    required this.path,
    this.surah,
  });

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'page': page,
        'surah': surah,
        'at': at.toIso8601String(),
        'seconds': seconds,
        'path': path,
      };

  static TasmeeSitting? fromJson(Map<String, Object?> j) {
    final at = DateTime.tryParse('${j['at'] ?? ''}');
    if (at == null) return null;
    return TasmeeSitting(
      id: '${j['id'] ?? ''}',
      page: (j['page'] as num?)?.toInt() ?? 0,
      surah: (j['surah'] as num?)?.toInt(),
      at: at,
      seconds: (j['seconds'] as num?)?.toInt() ?? 0,
      path: '${j['path'] ?? ''}',
    );
  }
}

/// سطر في دفتر الأخطاء: كلمة اتعلّمت أكتر من مرة.
class LedgerEntry {
  final int surah;
  final int ayah;
  final int wordIndex;
  final String word;
  final int page;
  final int count;
  final DateTime lastAt;
  final String? lastNote;

  const LedgerEntry({
    required this.surah,
    required this.ayah,
    required this.wordIndex,
    required this.word,
    required this.page,
    required this.count,
    required this.lastAt,
    this.lastNote,
  });

  String get key => '$surah:$ayah:$wordIndex';
}

/// تقرير سورة: كام جلسة، إمتى آخرها، وإيه الكلمات اللي بتتكرر.
class SurahReport {
  final int surah;
  final int sittings;
  final DateTime? lastAt;
  final int marks;
  final List<LedgerEntry> words;

  const SurahReport({
    required this.surah,
    required this.sittings,
    required this.lastAt,
    required this.marks,
    required this.words,
  });

  bool get isEmpty => sittings == 0 && marks == 0;
}

/// منطق التسميع النقي: مفيش تخزين ولا واجهة، عشان يتختبر لوحده.
class TasmeeLogic {
  TasmeeLogic._();

  /// دفتر الأخطاء: الكلمة اللي اتعلّمت أكتر بتيجي الأول، وبعدها الأحدث.
  static List<LedgerEntry> ledger(List<TasmeeMark> marks) {
    final grouped = <String, List<TasmeeMark>>{};
    for (final m in marks) {
      grouped.putIfAbsent(m.key, () => <TasmeeMark>[]).add(m);
    }
    final out = <LedgerEntry>[];
    grouped.forEach((key, list) {
      list.sort((a, b) => a.at.compareTo(b.at));
      final last = list.last;
      out.add(LedgerEntry(
        surah: last.surah,
        ayah: last.ayah,
        wordIndex: last.wordIndex,
        word: last.word,
        page: last.page,
        count: list.length,
        lastAt: last.at,
        lastNote: last.note,
      ));
    });
    out.sort((a, b) {
      final byCount = b.count.compareTo(a.count);
      if (byCount != 0) return byCount;
      return b.lastAt.compareTo(a.lastAt);
    });
    return out;
  }

  /// طابور المراجعة: الكلمات اللي بتتكرر، بالترتيب.
  static List<LedgerEntry> reviewQueue(List<TasmeeMark> marks, {int limit = 20}) {
    final entries = ledger(marks);
    if (entries.length <= limit) return entries;
    return entries.sublist(0, limit);
  }

  /// تقرير سورة واحدة.
  static SurahReport reportForSurah(
    int surah, {
    required List<TasmeeSitting> sittings,
    required List<TasmeeMark> marks,
  }) {
    final s = sittings.where((x) => x.surah == surah).toList();
    final m = marks.where((x) => x.surah == surah).toList();
    DateTime? last;
    for (final x in s) {
      if (last == null || x.at.isAfter(last)) last = x.at;
    }
    return SurahReport(
      surah: surah,
      sittings: s.length,
      lastAt: last,
      marks: m.length,
      words: ledger(m),
    );
  }

  /// علامات صفحة واحدة (بتظهر على الصفحة نفسها).
  static List<TasmeeMark> marksForPage(List<TasmeeMark> marks, int page) =>
      marks.where((m) => m.page == page).toList()
        ..sort((a, b) => a.at.compareTo(b.at));

  static List<TasmeeMark> decodeMarks(String? raw) {
    if (raw == null || raw.isEmpty) return const <TasmeeMark>[];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, Object?>>()
          .map(TasmeeMark.fromJson)
          .whereType<TasmeeMark>()
          .toList();
    } catch (_) {
      return const <TasmeeMark>[];
    }
  }

  static List<TasmeeSitting> decodeSittings(String? raw) {
    if (raw == null || raw.isEmpty) return const <TasmeeSitting>[];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, Object?>>()
          .map(TasmeeSitting.fromJson)
          .whereType<TasmeeSitting>()
          .toList();
    } catch (_) {
      return const <TasmeeSitting>[];
    }
  }

  static String encodeMarks(List<TasmeeMark> marks) =>
      jsonEncode(marks.map((m) => m.toJson()).toList());

  static String encodeSittings(List<TasmeeSitting> sittings) =>
      jsonEncode(sittings.map((s) => s.toJson()).toList());
}

/// التخزين: كل حاجة على الجهاز في تفضيلات التطبيق. مفيش رفع لأي حاجة.
class TasmeeStore {
  TasmeeStore._();

  static const String marksKey = 'tasmee_marks_v1';
  static const String sittingsKey = 'tasmee_sittings_v1';

  static Future<List<TasmeeMark>> marks() async {
    try {
      final p = await SharedPreferences.getInstance();
      return TasmeeLogic.decodeMarks(p.getString(marksKey));
    } catch (_) {
      return const <TasmeeMark>[];
    }
  }

  static Future<List<TasmeeSitting>> sittings() async {
    try {
      final p = await SharedPreferences.getInstance();
      return TasmeeLogic.decodeSittings(p.getString(sittingsKey));
    } catch (_) {
      return const <TasmeeSitting>[];
    }
  }

  static Future<void> saveMarks(List<TasmeeMark> marks) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(marksKey, TasmeeLogic.encodeMarks(marks));
    } catch (_) {}
  }

  static Future<void> saveSittings(List<TasmeeSitting> sittings) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(sittingsKey, TasmeeLogic.encodeSittings(sittings));
    } catch (_) {}
  }
}
