import 'adhkar_models.dart';
import 'adhkar_service.dart';

/// الأرقام اللي بتظهر في شاشة الورد وفي تبويب العبادة بتتحسب من هنا مرة
/// واحدة، عشان الشاشتين مايختلفوش أبدًا في «كام بند خلص».
class WirdItemDay {
  final String id;
  final String title;
  final bool notify;
  final bool tally;
  final int done;
  final int total;
  final int ticks;

  /// كام مرة اتعملت المجموعة كاملة في اليوم — للبنود اللي بتتقال بعد كل
  /// فرض: أقل عدّاد في العناصر هو عدد المرات اللي خلصت فيها المجموعة.
  final int reps;

  const WirdItemDay({
    required this.id,
    required this.title,
    required this.notify,
    required this.tally,
    required this.done,
    required this.total,
    required this.ticks,
    this.reps = 0,
  });

  /// البند خلص لما كل عناصره اللي ليها عدد توصل لهدفها. العدّ المفتوح
  /// مالوش هدف، فما بيمنعش البند إنه يخلص.
  bool get complete => total > 0 && done >= total;
}

/// بند من الورد في يوم واحد.
class WirdDay {
  final String dayKey;
  final List<WirdItemDay> items;

  const WirdDay({required this.dayKey, required this.items});

  int get doneItems => items.where((e) => e.complete).length;
  int get totalItems => items.length;

  /// معرّف بند الصلاة على النبي في الملف الكامل. في مكان واحد، ومعاه
  /// احتياطي لو الملف غيّر المعرّف: أول بند عدّه مفتوح.
  static const String salawatWirdId = 'wird-salawat';

  /// مجموع ضغطات الصلاة على النبي في اليوم ده.
  int get salawatTicks {
    for (final e in items) {
      if (e.id == WirdDay.salawatWirdId) return e.ticks;
    }
    for (final e in items) {
      if (e.tally) return e.ticks;
    }
    return 0;
  }

  WirdItemDay? itemOf(String id) {
    for (final e in items) {
      if (e.id == id) return e;
    }
    return null;
  }
}

/// حساب الورد لأي يوم من التخزين — نفس القاعدة في كل الشاشات.
class WirdSummary {
  WirdSummary._();

  /// فصول الكتاب اللي بيغطيها بند من بنود الورد.
  static List<AdhkarGroup> chaptersOf(AdhkarWirdItem w) {
    final out = <AdhkarGroup>[];
    for (final c in AdhkarService.collections) {
      for (final g in c.groups) {
        if (g.number != null && w.chapters.contains(g.number)) out.add(g);
      }
    }
    out.sort((a, b) => (a.number ?? 0).compareTo(b.number ?? 0));
    return out;
  }

  /// عناصر البند: القايمة اللي في الملف لو موجودة (وهي اللي بتفرّق صباح
  /// ٢٣ عن مساء ٢١)، وإلا فلترة الفصل بالنسخة.
  static List<AdhkarItem> itemsOf(AdhkarWirdItem w) {
    if (w.itemIds.isNotEmpty) {
      final want = w.itemIds.toSet();
      final out = <AdhkarItem>[];
      for (final c in AdhkarService.collections) {
        for (final g in c.groups) {
          for (final it in g.items) {
            if (want.contains(it.id)) out.add(it);
          }
        }
      }
      return out;
    }
    return [
      for (final g in chaptersOf(w))
        ...g.items.where((it) => it.showsIn(w.variant)),
    ];
  }

  /// ملخّص كام يوم في قراية واحدة من التخزين.
  static Future<Map<String, WirdDay>> forDays(Iterable<String> dayKeys) async {
    final raw = await AdhkarService.rawCounts();
    return {
      for (final k in dayKeys) k: _build(k, raw),
    };
  }

  static WirdDay _build(String dayKey, Map<String, int> raw) {
    final out = <WirdItemDay>[];
    for (final w in AdhkarService.categories.wird) {
      var done = 0;
      var total = 0;
      var ticks = 0;
      var reps = -1;
      for (final it in itemsOf(w)) {
        final c = raw[AdhkarService.countKey(dayKey, it.id, w.variant)] ?? 0;
        ticks += c;
        if (reps < 0 || c < reps) reps = c;
        if (it.tally) continue;
        total++;
        if (c >= adhkarTarget(it)) done++;
      }
      out.add(WirdItemDay(
        id: w.id,
        title: w.title,
        notify: w.notify,
        tally: w.tally,
        done: done,
        total: total,
        ticks: ticks,
        reps: reps < 0 ? 0 : reps,
      ));
    }
    return WirdDay(dayKey: dayKey, items: out);
  }
}
