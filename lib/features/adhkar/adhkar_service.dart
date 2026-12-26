import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import '../../shared/services/day_boundary.dart';
import 'adhkar_models.dart';

/// بيانات الأذكار: تحميل، بحث، وعدّاد اليوم.
///
/// كل حاجة من الأصول المحلية — مفيش أي طلب شبكة في الملف ده ولا في الشاشات.
///
/// ترتيب التحميل: لو فيه أصول حقيقية في `assets/adhkar/` بتتقرا هي؛ غير كده
/// بنقرا نسخة تجريبية صغيرة من `assets/adhkar_fixture/` عشان الشاشات تبقى
/// حقيقية قبل ما البيانات النهائية توصل. الفرق بينهم ملف واحد بس.
class AdhkarService {
  AdhkarService._();

  static const String _realDir = 'assets/adhkar';
  static const String _fixtureDir = 'assets/adhkar_fixture';

  static const String _prefCounts = 'adhkar_counts';

  /// عدد أيام العدّادات اللي بتتحفظ. تبويب العبادة بيرسم منها آخر تلاتين
  /// يوم، والأقدم بيتشال عشان الخريطة تفضل محدودة.
  static const int keepDays = 30;

  /// أول يوم عدّ فيه المستخدم كل عنصر عدّ مفتوح — عشان الكارت يفرق بين
  /// «أول يوم» و«امبارح مكنش فيه عدّ» بدل ما يعرض صفر في الحالتين.
  static const String _prefTallyFirst = 'adhkar_tally_first';
  static const String _prefLastGroup = 'adhkar_last_group';
  static const String _prefLastVariant = 'adhkar_last_variant';

  /// حالة العدّاد لكل عنصر في اليوم الحالي. الفصل المشترك (الصباح/المساء)
  /// بياخد نسخة في المفتاح، فعدّ الصباح مايلمسش عدّ المساء.
  static String _key(String itemId, String? variant) =>
      _keyOn(DayBoundary.todayKey(), itemId, variant);

  static String _keyOn(String day, String itemId, String? variant) =>
      '$day|$itemId${variant == null ? '' : '@$variant'}';

  /// مفتاح العدّاد ليوم معيّن — عشان أي حاجة تحسب يوم فات تستخدم نفس
  /// الصيغة بالحرف، وميتكتبش مفتاح تاني شكل.
  static String countKey(String dayKey, String itemId, String? variant) =>
      _keyOn(dayKey, itemId, variant);

  /// كل العدّادات كما هي في التخزين، مرة واحدة — للإحصائيات اللي بتحسب
  /// ثلاثين يوم مع بعض.
  static Future<Map<String, int>> rawCounts() => _readCounts();

  /// مفتاح امبارح **بيومه المنطقي**: بين نص الليل والفجر إحنا لسه في يوم
  /// امبارح، فاليوم اللي قبله هو اللي بيتحفظ واللي بيتقارن بيه.
  static String _yesterdayKey() => DayBoundary.keyOfDate(
      DayBoundary.shiftDays(DayBoundary.dayDate(DayBoundary.now), -1));

  static List<AdhkarCollection>? _collections;
  static List<AdhkarSource>? _sources;
  static AdhkarCategorySet? _categories;
  static bool _fromFixture = true;

  static bool get usingFixture => _fromFixture;

  /// للتستات: بتخلي التحميل يقرا النسخة التجريبية بدل الملف الكامل، عشان
  /// اختبارات الكارت تشتغل على عناصر معروفة مهما كانت البيانات الحقيقية.
  static bool _forceFixture = false;
  static void debugForceFixture() {
    _forceFixture = true;
    _collections = null;
    _sources = null;
    _categories = null;
  }

  static void debugReset() {
    _forceFixture = false;
    _collections = null;
    _sources = null;
    _categories = null;
    _fromFixture = true;
  }

  static List<AdhkarCollection> get collections =>
      _collections ?? const <AdhkarCollection>[];

  static List<AdhkarSource> get sources =>
      _sources ?? const <AdhkarSource>[];

  /// الفئات اللي على جذر الشاشة، بترتيبها في ملف الفئات.
  static AdhkarCategorySet get categories =>
      _categories ?? AdhkarCategorySet.empty;

  static Future<void> load() async {
    if (_collections != null) return;
    final loaded = <AdhkarCollection>[];
    final srcs = <AdhkarSource>[];
    AdhkarCategorySet? assetCats;

    Future<String?> read(String dir, String name) async {
      try {
        return await rootBundle.loadString('$dir/$name');
      } catch (_) {
        return null;
      }
    }

    // ١) الملف الكامل بعقد ADHKAR-ASSET — المصدر الوحيد للبيانات.
    final assetRaw = _forceFixture ? null : await read(_realDir, 'adhkar.json');
    if (assetRaw != null) {
      assetCats = _parseAsset(assetRaw, loaded, srcs);
      if (assetCats != null) _fromFixture = false;
    }

    // ٢) ملف لكل مجموعة (الشكل القديم) — لو الملف الكامل مش موجود.
    if (loaded.isEmpty) {
      var dir = _forceFixture ? _fixtureDir : _realDir;
      var raw = await read(dir, 'hisn.json');
      if (raw == null) {
        dir = _fixtureDir;
        raw = await read(dir, 'hisn.json');
      }
      _fromFixture = dir == _fixtureDir;

      for (final name in const ['hisn.json', 'curated.json']) {
        final str = await read(dir, name);
        if (str == null) continue;
        try {
          final j = jsonDecode(str);
          if (j is Map<String, dynamic>) {
            loaded.add(AdhkarCollection.fromJson(j));
          }
        } catch (_) {
          // ملف مكسور مايوقفش التطبيق — بنكمّل باللي اتقرا.
        }
      }

      final srcRaw = await read(dir, 'sources.json');
      if (srcRaw != null) {
        try {
          final j = jsonDecode(srcRaw);
          if (j is Map && j['sources'] is List) {
            for (final e in j['sources'] as List) {
              srcs.add(AdhkarSource.fromJson(e as Map<String, dynamic>));
            }
          }
        } catch (_) {}
      }
    }

    // ٣) المعنى والفضل والدرجة: ملف منفصل بمفتاح الذكر، عشان المحتوى
    // يتراجع في مكان واحد من غير ما نلمس الأصل المنقول.
    final meaningRaw = await read(_realDir, 'adhkar_meaning.json');
    if (meaningRaw != null) _applyMeaning(meaningRaw, loaded);

    _collections = loaded;
    _sources = srcs;

    final fileCats = await _loadCategories(read);
    if (assetCats == null) {
      _categories = fileCats;
    } else {
      // العضوية والتسميات من الملف الكامل، واللي هو عرض بس (اسم زرار
      // صباح/مساء، والنسخة اللي الفئة بتفتح عليها) من ملفنا.
      final byId = {for (final c in fileCats.categories) c.id: c};
      _categories = AdhkarCategorySet(
        categories: [
          for (final c in assetCats.categories)
            AdhkarCategory(
              id: c.id,
              title: c.title,
              chapters: c.chapters,
              variant: byId[c.id]?.variant,
              variants: byId[c.id]?.variants ?? const [],
            ),
        ],
        variantLabels: fileCats.variantLabels,
        wird: [
          // معرّف البند في الملف الكامل `wird-morning`، والفئة عندنا
          // `morning` — بناخد منها النسخة اللي الشاشة بتفتح عليها.
          for (final w in assetCats.wird)
            AdhkarWirdItem(
              id: w.id,
              title: w.title,
              chapters: w.chapters,
              variant: byId[w.id.replaceFirst('wird-', '')]?.variant,
              notify: w.notify,
              kind: w.kind,
              anchor: w.anchor,
              offsetMinutes: w.offsetMinutes,
              tally: w.tally,
              itemIds: w.itemIds,
            ),
        ],
      );
    }
  }

  /// قراءة ملف العقد الكامل (`ADHKAR-ASSET`).
  ///
  /// القواعد اللي ماشية هنا: العنصر اللي `ship` بتاعه مش true مايتعرضش،
  /// والعدد مايتعرضش غير لما يكون موجود ومفيش عليه خلاف، و`openTally` على
  /// بند الورد بيتوزّع على عناصره.
  /// بيركب المعنى والدرجة على العناصر اللي في الملف المنفصل. أي حقل فاضي
  /// في الملف بيسيب الأصل زي ما هو.
  static void _applyMeaning(String raw, List<AdhkarCollection> collections) {
    try {
      final j = jsonDecode(raw);
      final items = (j is Map ? j['items'] : null);
      if (items is! Map) return;
      for (final col in collections) {
        for (final g in col.groups) {
          for (var i = 0; i < g.items.length; i++) {
            final entry = items[g.items[i].id];
            if (entry is! Map) continue;
            String? str(String k) {
              final v = entry[k];
              return v is String && v.trim().isNotEmpty ? v.trim() : null;
            }

            g.items[i] = g.items[i].withMeaning(
              meaning: str('meaning'),
              fadl: str('fadl'),
              source: str('source'),
              grade: str('grade'),
              gradeNote: str('gradeNote'),
            );
          }
        }
      }
    } catch (_) {
      // ملف مكسور مايوقفش الأذكار: بنكمّل من غير معنى.
    }
  }

  static AdhkarCategorySet? _parseAsset(
    String raw,
    List<AdhkarCollection> into,
    List<AdhkarSource> srcs,
  ) {
    try {
      final j = jsonDecode(raw);
      if (j is! Map<String, dynamic>) return null;
      final collections = (j['collections'] as List?) ?? const [];

      // أرقام الفصول بالمعرّف، عشان بنود الورد تشاور على أرقام.
      final chapterNum = <String, int>{};
      for (final c in collections) {
        final m = c as Map<String, dynamic>;
        for (final ch in ((m['chapters'] as List?) ?? const [])) {
          final cm = ch as Map<String, dynamic>;
          final n = (cm['num'] as num?)?.toInt();
          if (n != null) chapterNum[(cm['id'] ?? '') as String] = n;
        }
      }

      // بنود الورد الأول: منها بنعرف العناصر اللي عدّها مفتوح.
      final wird = <AdhkarWirdItem>[];
      final tallyIds = <String>{};
      for (final w in ((j['wird'] as List?) ?? const [])) {
        final m = w as Map<String, dynamic>;
        final chapters = <int>[];
        final itemIds = <String>[];
        for (final st in ((m['steps'] as List?) ?? const [])) {
          final sm = st as Map<String, dynamic>;
          final n = chapterNum[(sm['chapterId'] ?? '') as String];
          if (n != null && !chapters.contains(n)) chapters.add(n);
          for (final id in ((sm['itemIds'] as List?) ?? const [])) {
            itemIds.add(id as String);
            if (m['openTally'] == true) tallyIds.add(id as String);
          }
        }
        final anchor = (m['anchor'] as String?)?.trim();
        wird.add(AdhkarWirdItem(
          id: (m['id'] ?? '') as String,
          title: (m['name'] ?? '') as String,
          chapters: chapters,
          notify: m['reminder'] == true,
          anchor: (anchor == null || anchor.isEmpty) ? null : anchor,
          offsetMinutes: (m['offsetMinutes'] as num?)?.toInt() ?? 0,
          tally: m['openTally'] == true,
          itemIds: itemIds,
          kind: anchor == 'prayer' ? 'per-prayer' : 'daily',
        ));
      }
      for (final c in collections) {
        final m = c as Map<String, dynamic>;
        final verbatim = m['verbatim'] == true;
        final groupsRaw =
            (verbatim ? m['chapters'] : m['sections']) as List? ?? const [];
        final groups = <AdhkarGroup>[];
        for (final g in groupsRaw) {
          final gm = g as Map<String, dynamic>;
          final items = <AdhkarItem>[];
          for (final i in ((gm['items'] as List?) ?? const [])) {
            final it = i as Map<String, dynamic>;
            // العنصر اللي مش شايب مايتعرضش خالص — لا في الشاشة ولا في العدّ.
            if (!verbatim && it['ship'] != true) continue;

            final footnote = (it['footnote'] as String?)?.trim();
            final source = (it['source'] as String?)?.trim();
            final fadl = (it['fadl'] as String?)?.trim();
            final count = (it['count'] as num?)?.toInt();
            // العدد بيتعرض بس لما يكون متأكد: فيه رقم ومفيش خلاف عليه.
            final safeCount =
                (count != null && it['countDisagreement'] == null) ? count : null;
            final variant = (it['variant'] as String?)?.trim();
            final id = (it['id'] ?? '') as String;

            items.add(AdhkarItem(
              id: id,
              text: (it['text'] ?? '') as String,
              footnote: (footnote?.isEmpty ?? true) ? null : footnote,
              source: (source?.isEmpty ?? true) ? null : source,
              fadl: (fadl?.isEmpty ?? true) ? null : fadl,
              count: safeCount,
              countEvidence: it['countEvidence'] as String?,
              script: (it['script'] as String?) == 'quran' ? 'quran' : 'arabic',
              tally: tallyIds.contains(id),
              eveningNote: it['eveningNote'] as String?,
              fadlNote: it['fadlNote'] as String?,
              citation: it['citation'] as String?,
              eveningBody: it['eveningBody'] as String?,
              eveningKind: it['eveningKind'] as String?,
              variant: (variant == null || variant.isEmpty) ? null : variant,
            ));
          }
          groups.add(AdhkarGroup(
            id: (gm['id'] ?? '') as String,
            title: (gm['title'] ?? '') as String,
            number: (gm['num'] as num?)?.toInt(),
            items: items,
          ));
        }
        into.add(AdhkarCollection(
          id: (m['id'] ?? '') as String,
          title: (m['title'] ?? '') as String,
          verbatim: verbatim,
          waqf: m['waqf'] as String?,
          edition: m['edition'] as String?,
          groups: groups,
        ));
      }

      for (final s in ((j['sources'] as List?) ?? const [])) {
        srcs.add(AdhkarSource.fromJson(s as Map<String, dynamic>));
      }

      final cats = <AdhkarCategory>[];
      for (final c in collections) {
        final m = c as Map<String, dynamic>;
        for (final cat in ((m['categories'] as List?) ?? const [])) {
          final cm = cat as Map<String, dynamic>;
          cats.add(AdhkarCategory(
            id: (cm['id'] ?? '') as String,
            title: (cm['name'] ?? '') as String,
            chapters: [
              for (final n in ((cm['chapters'] as List?) ?? const []))
                (n as num).toInt(),
            ],
          ));
        }
      }

      return AdhkarCategorySet(
        categories: cats,
        variantLabels: const {},
        wird: wird,
      );
    } catch (_) {
      into.clear();
      srcs.clear();
      return null;
    }
  }

  /// ملف الفئات: بناخد منه تسمية زرار صباح/مساء والنسخة اللي الفئة بتفتح
  /// عليها، والعضوية بتيجي من الملف الكامل.
  static Future<AdhkarCategorySet> _loadCategories(
      Future<String?> Function(String, String) read) async {
    for (final dir in const [_realDir, _fixtureDir]) {
      final raw = await read(dir, 'categories.json');
      if (raw == null) continue;
      try {
        final j = jsonDecode(raw);
        if (j is Map<String, dynamic>) return AdhkarCategorySet.fromJson(j);
      } catch (_) {
        // ملف مكسور مايوقفش التطبيق — بنكمّل بفئات فاضية.
      }
    }
    return AdhkarCategorySet.empty;
  }

  // ── العدّاد ─────────────────────────────────────────────────────────────────

  static Future<Map<String, int>> _readCounts() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_prefCounts);
      if (raw == null) return <String, int>{};
      final j = jsonDecode(raw);
      if (j is! Map) return <String, int>{};
      return j.map((k, v) => MapEntry(k as String, (v as num).toInt()));
    } catch (_) {
      return <String, int>{};
    }
  }

  /// عدد اليوم للعنصر ده. صفر لو لسه ماتعدّش النهاردة.
  static Future<int> countOf(String itemId, {String? variant}) async {
    final all = await _readCounts();
    return all[_key(itemId, variant)] ?? 0;
  }

  /// عدّة اليوم لكل عناصر مجموعة — بيتقرا مرة واحدة للفصل كله.
  static Future<Map<String, int>> countsFor(Iterable<String> itemIds,
      {String? variant}) async {
    final all = await _readCounts();
    final out = <String, int>{};
    for (final id in itemIds) {
      out[id] = all[_key(id, variant)] ?? 0;
    }
    return out;
  }

  /// عدد امبارح لنفس العنصر — أساس «عدّيت عدد امبارح». بيومه المنطقي زي
  /// عدّاد النهاردة، فلمسة ٤:٥٠ الفجر بتتكتب على اليوم اللي المستخدم عايش
  /// فيه فعلًا، ومابتتصفّرش مع نص الليل.
  static Future<int> yesterdayCountOf(String itemId, {String? variant}) async {
    final all = await _readCounts();
    return all[_keyOn(_yesterdayKey(), itemId, variant)] ?? 0;
  }

  /// نفس الحاجة لمجموعة عناصر — بيتقرا مرة واحدة للفصل كله.
  static Future<Map<String, int>> yesterdayCountsFor(Iterable<String> itemIds,
      {String? variant}) async {
    final all = await _readCounts();
    final y = _yesterdayKey();
    final out = <String, int>{};
    for (final id in itemIds) {
      out[id] = all[_keyOn(y, id, variant)] ?? 0;
    }
    return out;
  }

  /// العناصر اللي النهاردة أول يوم ليهم في العدّ المفتوح.
  static Future<Set<String>> tallyFirstDayItems(
      Iterable<String> itemIds) async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_prefTallyFirst);
      if (raw == null) return <String>{};
      final j = jsonDecode(raw);
      if (j is! Map) return <String>{};
      final today = DayBoundary.todayKey();
      return {
        for (final id in itemIds)
          if (j[id] == today) id,
      };
    } catch (_) {
      return <String>{};
    }
  }

  /// بيتسجّل أول لمسة في العدّ المفتوح ومابيتمسحش، فالفرق بين «أول يوم»
  /// و«امبارح مكنش فيه عدّ» بيفضل معروف.
  static Future<void> _rememberTallyFirst(String itemId) async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_prefTallyFirst);
      var j = <String, dynamic>{};
      if (raw != null) {
        final d = jsonDecode(raw);
        if (d is Map) j = d.map((k, v) => MapEntry(k as String, v));
      }
      if (j.containsKey(itemId)) return;
      j[itemId] = DayBoundary.todayKey();
      await p.setString(_prefTallyFirst, jsonEncode(j));
    } catch (_) {}
  }

  /// بيزوّد واحد ويرجّع القيمة الجديدة. [cap] هو الهدف: العدّاد بيقف عنده
  /// وما بيعدّيش الهدف، فالذكر ما بيخلصش مرتين. [tally] معناه عدّ مفتوح:
  /// مفيش سقف خالص. بيحتفظ بيومين ويمسح الأقدم.
  static Future<int> bump(String itemId,
      {int? cap, String? variant, bool tally = false}) async {
    final all = await _readCounts();
    final key = _key(itemId, variant);
    var next = (all[key] ?? 0) + 1;
    if (cap != null && next > cap) next = cap;
    all[key] = next;
    await _writeCounts(all);
    if (tally) await _rememberTallyFirst(itemId);
    return next;
  }

  /// تصفير عنصر (بالضغط المطوّل على العدّاد).
  static Future<void> reset(String itemId, {String? variant}) async {
    final all = await _readCounts();
    all.remove(_key(itemId, variant));
    await _writeCounts(all);
  }

  /// تصفير الفصل كله — زرار «ابدأ من الأول» اللي تحت الفصل لما يخلص.
  static Future<void> resetAll(Iterable<String> itemIds,
      {String? variant}) async {
    final all = await _readCounts();
    for (final id in itemIds) {
      all.remove(_key(id, variant));
    }
    await _writeCounts(all);
  }

  static Future<void> _writeCounts(Map<String, int> all) async {
    try {
      final today = DayBoundary.todayKey();
      final yesterday = _yesterdayKey();
      // بنحتفظ بتلاتين يوم: تبويب العبادة بيقرا منها، وبرضه مابتكبرش بلا
      // حدود — الأقدم بيتشال.
      final oldest = DayBoundary.keyFor(
          DayBoundary.shiftDays(DayBoundary.now, -keepDays));
      all.removeWhere((k, _) {
        final day = k.split('|').first;
        return day != today && day != yesterday && day.compareTo(oldest) < 0;
      });
      final p = await SharedPreferences.getInstance();
      await p.setString(_prefCounts, jsonEncode(all));
    } catch (_) {}
  }

  // ── آخر فصل اتفتح (للعودة) ─────────────────────────────────────────────────

  static Future<String?> lastGroupId() async {
    try {
      final p = await SharedPreferences.getInstance();
      return p.getString(_prefLastGroup);
    } catch (_) {
      return null;
    }
  }

  /// آخر نسخة اتفتح عليها الفصل المشترك (صباح/مساء) — عشان «كمّل من»
  /// يرجّعه لنفس اللي كان فيه.
  static Future<String?> lastVariant() async {
    try {
      final p = await SharedPreferences.getInstance();
      return p.getString(_prefLastVariant);
    } catch (_) {
      return null;
    }
  }

  static Future<void> rememberGroup(String groupId, {String? variant}) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_prefLastGroup, groupId);
      if (variant == null) {
        await p.remove(_prefLastVariant);
      } else {
        await p.setString(_prefLastVariant, variant);
      }
    } catch (_) {}
  }

  // ── البحث ──────────────────────────────────────────────────────────────────

  /// تطبيع للنص العربي: الحركات والتطويل بتتشال، والألف بأشكالها بتتوحّد،
  /// والتاء المربوطة والياء الأخيرة بيتوحّدوا، والأرقام العربية-الهندية
  /// بتتحول لأرقام عادية عشان البحث بالأرقام يشتغل.
  static String normalize(String s) {
    final b = StringBuffer();
    for (final ch in s.split('')) {
      final code = ch.codeUnitAt(0);
      // حركات وتنوين وشدة وسكون وتطويل، وعلامات المصحف كلها (الوقف
      // والحروف الصغيرة زي الواو في «تَأْخُذُهُۥ»)، عشان البحث يلاقي
      // الآية سواء اللي بيكتبها المستخدم فيها علامات أو لأ.
      if ((code >= 0x0610 && code <= 0x061A) ||
          (code >= 0x064B && code <= 0x065F) ||
          (code >= 0x06D6 && code <= 0x06ED) ||
          code == 0x0670 ||
          code == 0x0640) {
        continue;
      }
      switch (ch) {
        case 'أ':
        case 'إ':
        case 'آ':
        case 'ٱ':
          b.write('ا');
          break;
        case 'ة':
          b.write('ه');
          break;
        case 'ى':
          b.write('ي');
          break;
        case 'ؤ':
          b.write('و');
          break;
        case 'ئ':
          b.write('ي');
          break;
        default:
          final d = code - 0x0660; // ٠..٩
          if (d >= 0 && d <= 9) {
            b.write(d);
          } else {
            b.write(ch);
          }
      }
    }
    return b.toString().toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static List<AdhkarHit> search(String query, {int limit = 60}) {
    final q = normalize(query);
    if (q.isEmpty) return const [];
    final hits = <AdhkarHit>[];
    for (final c in collections) {
      for (final g in c.groups) {
        for (final it in g.items) {
          final hay = normalize('${it.text} ${it.source ?? ''} '
              '${it.footnote ?? ''} ${it.fadl ?? ''}');
          if (hay.contains(q)) {
            hits.add(AdhkarHit(collection: c, group: g, item: it));
            if (hits.length >= limit) return hits;
          }
        }
      }
    }
    return hits;
  }
}
