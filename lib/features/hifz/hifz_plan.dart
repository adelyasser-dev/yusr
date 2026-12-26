/// خطة الحفظ: تلات أعمدة كل يوم — جديد، ربط، مراجعة.
///
/// المحرك هنا نقي (بدون واجهة وبدون تخزين) عشان القواعد تتختبر لوحدها:
/// - الصفحة = ١٥ سطر من مصحف المدينة.
/// - الآية ما تتقسمش على يومين أبدًا.
/// - يوم الراحة (اليوم اللي مش مختار للحفظ) مالوش جديد، ومراجعته مضاعفة.
///
/// الخطة بتتحط **فوق** خطة الختمة، مش بدلها: الختمة عدّاد قراءة، والحفظ
/// عدّاد تثبيت، والاتنين بيعيشوا مع بعض.
library;

/// إعدادات الخطة اللي المستخدم بيختارها.
class HifzPlanConfig {
  /// صفحات النطاق بالترتيب (كامل المصحف، جزء عمّ، أجزاء مختارة…).
  final List<int> scopePages;

  /// كام صفحة جديدة في اليوم.
  final int pagesPerDay;

  /// أيام الحفظ في الأسبوع (DateTime.monday..DateTime.sunday).
  final Set<int> memoriseWeekdays;

  /// أول يوم في الخطة.
  final DateTime startDate;

  /// كام يوم ربط ورا بعضه (آخر أيام الجديد).
  final int linkDays;

  const HifzPlanConfig({
    required this.scopePages,
    required this.pagesPerDay,
    required this.memoriseWeekdays,
    required this.startDate,
    this.linkDays = 2,
  });

  bool isMemoriseDay(DateTime d) => memoriseWeekdays.contains(d.weekday);
}

/// يوم واحد في الخطة.
class HifzDay {
  final DateTime date;
  final bool isRest;

  /// صفحات اليوم الجديدة (فاضية في يوم الراحة).
  final List<int> newPages;

  /// صفحات الأيام اللي فاتت اللي بيربطها النهاردة.
  final List<int> linkPages;

  /// صفحات المراجعة الدوارة.
  final List<int> reviewPages;

  const HifzDay({
    required this.date,
    required this.isRest,
    required this.newPages,
    required this.linkPages,
    required this.reviewPages,
  });

  int get totalPages => newPages.length + linkPages.length + reviewPages.length;

  Map<String, Object?> toJson() => <String, Object?>{
        'date': date.toIso8601String(),
        'isRest': isRest,
        'new': newPages,
        'link': linkPages,
        'review': reviewPages,
      };
}

/// الخطة كاملة.
class HifzPlan {
  final List<HifzDay> days;

  /// مفتاح كل آية في ترتيب الخطة، ومجاله في كل يوم.
  final List<List<String>> newVerseKeysPerDay;

  const HifzPlan._(this.days, this.newVerseKeysPerDay);

  /// تاريخ الختم (آخر يوم فيه جديد). null لو مفيش صفحات.
  DateTime? get finishDate {
    for (final d in days.reversed) {
      if (d.newPages.isNotEmpty) return d.date;
    }
    return null;
  }

  int get memoriseDayCount => days.where((d) => !d.isRest).length;

  /// [verseKeysOfPage] بيرجّع مفاتيح آيات الصفحة بالترتيب ('2:255').
  static HifzPlan build({
    required HifzPlanConfig config,
    required List<String> Function(int page) verseKeysOfPage,
  }) {
    final pages = config.scopePages;
    if (pages.isEmpty || config.pagesPerDay < 1) {
      return const HifzPlan._(<HifzDay>[], <List<String>>[]);
    }

    // ترتيب كل آيات النطاق، ومكان كل صفحة فيه.
    final verseOrder = <String>[];
    final pageFirst = <int, int>{};
    final pageLast = <int, int>{};
    for (final p in pages) {
      var keys = verseKeysOfPage(p);
      if (keys.isEmpty) continue;
      // آية بتتقسم على صفحتين: بتظهر كآخر آية في صفحة وأول آية في اللي
      // بعدها. بنسجّلها مرة واحدة بس، وبنعرف إن الصفحة دي بتبدأ في نص آية.
      if (verseOrder.isNotEmpty && keys.first == verseOrder.last) {
        pageFirst[p] = verseOrder.length - 1;
        keys = keys.sublist(1);
      } else {
        pageFirst[p] = verseOrder.length;
      }
      verseOrder.addAll(keys);
      pageLast[p] = verseOrder.length - 1;
    }

    final days = <HifzDay>[];
    final newVerseKeys = <List<String>>[];
    final memorisedPages = <int>[];
    var cursor = 0; // مؤشر في pages
    var reviewCursor = 0;
    var date = DateTime(config.startDate.year, config.startDate.month,
        config.startDate.day);

    // حماية من حلقة لا نهائية لو الأسبوع كله أيام راحة.
    var guard = 0;
    while (cursor < pages.length && guard < 40000) {
      guard++;
      final isRest = !config.isMemoriseDay(date);
      if (isRest) {
        // يوم راحة: مفيش جديد ولا ربط، والمراجعة مضاعفة.
        final pool = _reviewPool(memorisedPages, config);
        final review = _takeRotating(pool, reviewCursor, config.pagesPerDay * 2);
        reviewCursor += review.consumed;
        days.add(HifzDay(
          date: date,
          isRest: true,
          newPages: const <int>[],
          linkPages: const <int>[],
          reviewPages: review.pages,
        ));
        newVerseKeys.add(const <String>[]);
        date = date.add(const Duration(days: 1));
        continue;
      }

      final take = config.pagesPerDay.clamp(1, pages.length - cursor);
      final dayPages = pages.sublist(cursor, cursor + take);
      cursor += take;

      // الآية اللي بتتقسم على صفحتين: الجزء اللي في أول اليوم مش جديد،
      // لأنه بيبدأ في اليوم اللي قبله. القاعدة: الآية كاملة تنتمي لليوم
      // اللي بتبدأ فيه.
      final firstKey = pageFirst[dayPages.first];
      final lastKey = pageLast[dayPages.last];
      var from = firstKey;
      if (from != null && cursor > take) {
        // في صفحة قبلها في النطاق: لو أول آية في اليوم بدأت قبل كده،
        // بنبدأ من اللي بعدها.
        final prevLast = pageLast[pages[cursor - take - 1]];
        if (prevLast != null && from <= prevLast) from = prevLast + 1;
      }
      final to = lastKey;
      final keys = (from != null && to != null && to >= from)
          ? verseOrder.sublist(from, to + 1)
          : <String>[];

      // الربط: صفحات آخر [linkDays] أيام حفظ.
      final linkCount = config.linkDays * config.pagesPerDay;
      final fromIndex = memorisedPages.length - linkCount;
      final link = memorisedPages.sublist(fromIndex < 0 ? 0 : fromIndex);

      final pool = _reviewPool(memorisedPages, config);
      final review = _takeRotating(pool, reviewCursor, config.pagesPerDay);
      reviewCursor += review.consumed;

      days.add(HifzDay(
        date: date,
        isRest: false,
        newPages: List<int>.unmodifiable(dayPages),
        linkPages: List<int>.unmodifiable(link),
        reviewPages: List<int>.unmodifiable(review.pages),
      ));
      newVerseKeys.add(keys);
      memorisedPages.addAll(dayPages);
      date = date.add(const Duration(days: 1));
    }

    return HifzPlan._(List<HifzDay>.unmodifiable(days),
        List<List<String>>.unmodifiable(newVerseKeys));
  }

  /// صفحات المراجعة المتاحة: كل اللي اتحفظ قبل نافذة الربط.
  ///
  /// نافذة الربط بتاخد `linkDays * pagesPerDay` صفحة، مش `linkDays` صفحة:
  /// لو بيحفظ ٣ صفحات في اليوم، القطع بـ`linkDays` كان بيسيب صفحات
  /// بتتكرر في الربط والمراجعة في نفس اليوم.
  static List<int> _reviewPool(List<int> memorised, HifzPlanConfig config) {
    final linkPages = config.linkDays * config.pagesPerDay;
    final cutoff = memorised.length - linkPages;
    if (cutoff <= 0) return const <int>[];
    return memorised.sublist(0, cutoff);
  }

  static ({List<int> pages, int consumed}) _takeRotating(
      List<int> pool, int cursor, int count) {
    if (pool.isEmpty || count <= 0) {
      return (pages: const <int>[], consumed: 0);
    }
    final out = <int>[];
    var c = cursor;
    for (var i = 0; i < count; i++) {
      out.add(pool[c % pool.length]);
      c++;
    }
    return (pages: List<int>.unmodifiable(out), consumed: c - cursor);
  }
}
