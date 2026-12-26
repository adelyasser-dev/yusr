import '../../shared/services/day_boundary.dart';
import '../../shared/services/storage_service.dart';
import '../adhkar/wird_summary.dart';

/// يوم واحد في تبويب العبادة: اللي المستخدم عمله فعلاً، مش استخدامه للتطبيق.
class WorshipDay {
  final String key;
  final int quranPages;
  final int wirdDone;
  final int salawat;
  final int habitsDone;

  const WorshipDay({
    required this.key,
    required this.quranPages,
    required this.wirdDone,
    required this.salawat,
    required this.habitsDone,
  });

  bool get hasQuran => quranPages > 0;
  bool get hasWird => wirdDone > 0;
  bool get hasSalawat => salawat > 0;
  bool get hasHabits => habitsDone > 0;
}

/// سلسلة أيام العبادة لآخر [window] يوم، بنفس حدود اليوم اللي في باقي
/// التطبيق (الفجر)، ومن نفس التخزين المحلي.
class WorshipStats {
  final List<WorshipDay> days; // من الأقدم للأحدث

  const WorshipStats(this.days);

  static Future<WorshipStats> load({
    int window = 30,
    List<String> habitIds = const [],
  }) async {
    // المفاتيح بتتبني من تاريخ اليوم المنطقي، مش من `keyFor` على منتصف ليل
    // الأيام اللي فاتت: `keyFor` بيحوّل لحظة قبل الفجر لليوم اللي قبله،
    // فمنتصف ليل امبارح كان بيرجع «أول امبارح» — يعني الشريط كان بيقفز
    // يوم (امبارح ناقص) ويسمّي الأيام غلط، فيطلع اسم يوم متكرر.
    final today = DayBoundary.dayDate(DayBoundary.now);
    final keys = <String>[
      for (var i = window - 1; i >= 0; i--)
        DayBoundary.keyOfDate(DayBoundary.shiftDays(today, -i)),
    ];

    final wird = await WirdSummary.forDays(keys);
    final logs = StorageService.loadAllLogs();

    return WorshipStats([
      for (final k in keys)
        WorshipDay(
          key: k,
          quranPages: logs[k]?.totalPages ?? 0,
          wirdDone: wird[k]?.doneItems ?? 0,
          salawat: wird[k]?.salawatTicks ?? 0,
          habitsDone: habitIds.isEmpty
              ? 0
              : habitIds.where((id) => logs[k]?.habits[id] == true).length,
        ),
    ]);
  }

  WorshipDay get today => days.last;

  WorshipDay? get yesterday => days.length > 1 ? days[days.length - 2] : null;

  /// آخر سبع أيام بترتيبها الزمني.
  List<WorshipDay> get week =>
      days.length <= 7 ? days : days.sublist(days.length - 7);

  /// عدد الأيام اللي فيها قراءة — رقم عادي، مش سلسلة بتتكسر.
  int get quranDays => days.where((d) => d.hasQuran).length;
  int get wirdDays => days.where((d) => d.hasWird).length;
  int get salawatTotal => days.fold(0, (s, d) => s + d.salawat);

  /// أحسن يوم في الصلاة على النبي — بيتقال كحقيقة، من غير كأس.
  int get salawatBest => days.fold(0, (m, d) => d.salawat > m ? d.salawat : m);
}
