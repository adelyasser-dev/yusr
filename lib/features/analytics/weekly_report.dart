import '../../shared/models/models.dart';
import '../../shared/services/day_boundary.dart';

/// يوم واحد جوه تقرير الأسبوع.
class WeekDay {
  final String dateKey;
  final DateTime date;
  final int pages;

  const WeekDay({required this.dateKey, required this.date, required this.pages});

  static const _weekdays = [
    'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد',
  ];
  static const _short = ['ن', 'ث', 'ر', 'خ', 'ج', 'س', 'ح'];

  String get weekday => _weekdays[date.weekday - 1];
  String get short => _short[date.weekday - 1];
}

/// حساب تقرير الأسبوع من السجلات نفسها اللي التطبيق بيكتبها.
/// دالة نقية: مفيش قراءة من التخزين هنا، عشان تتختبر لوحدها.
class WeeklyReport {
  /// سبعة أيام، الأقدم الأول وآخرهم النهاردة.
  final List<WeekDay> days;
  final int totalPages;
  final int daysRead;
  final int bestPages;
  final String? bestDayKey;
  final int streak;
  final Map<String, int> byPrayer;

  const WeeklyReport({
    required this.days,
    required this.totalPages,
    required this.daysRead,
    required this.bestPages,
    required this.bestDayKey,
    required this.streak,
    required this.byPrayer,
  });

  int get avgPages => daysRead == 0 ? 0 : (totalPages / daysRead).round();
  int get maxBarPages => days.fold(0, (m, d) => d.pages > m ? d.pages : m);
  DateTime get from => days.first.date;
  DateTime get to => days.last.date;

  /// اسم الصلاة بالعربي، وأي مفتاح تاني بيظهر زي ما هو.
  static String prayerLabel(String key) => const {
        'fajr': 'الفجر',
        // المفتاح القياسي في المشروع هو `duhr` (AppConstants.prayerKeys)،
        // و`dhuhr` بيفضل مدعوم لو وصل من سجل قديم.
        'duhr': 'الظهر',
        'dhuhr': 'الظهر',
        'asr': 'العصر',
        'maghrib': 'المغرب',
        'isha': 'العشاء',
      }[key] ??
      key;

  static String keyOf(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  factory WeeklyReport.build({
    required Map<String, DailyLog> logs,
    required DateTime today,
    int streak = 0,
  }) {
    final days = <WeekDay>[];
    var total = 0;
    var daysRead = 0;
    var best = 0;
    String? bestKey;
    final byPrayer = <String, int>{};

    final anchor = DateTime(today.year, today.month, today.day);
    for (var i = 6; i >= 0; i--) {
      final date = DayBoundary.shiftDays(anchor, -i);
      final key = keyOf(date);
      final log = logs[key];
      final pages = log?.totalPages ?? 0;
      days.add(WeekDay(dateKey: key, date: date, pages: pages));
      total += pages;
      if (pages > 0) daysRead++;
      if (pages > best) {
        best = pages;
        bestKey = key;
      }
      log?.pagesByPrayer.forEach((k, v) {
        byPrayer[k] = (byPrayer[k] ?? 0) + v;
      });
    }

    return WeeklyReport(
      days: days,
      totalPages: total,
      daysRead: daysRead,
      bestPages: best,
      bestDayKey: bestKey,
      streak: streak,
      byPrayer: byPrayer,
    );
  }
}
