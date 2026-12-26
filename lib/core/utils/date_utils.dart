import 'package:intl/intl.dart';

class RamadanUtils {
  /// مدة خطة رمضان الافتراضية — مجرد قيمة مقترحة، مش أساس أي حساب.
  static const int ramadanDays = 30;

  /// حالة الخطة من أول يوم وعدد أيامها.
  static RamadanStatus getStatus(DateTime? firstDay,
      {int days = ramadanDays, DateTime? now}) {
    if (firstDay == null) return RamadanStatus(type: StatusType.unset);

    final total = days < 1 ? 1 : days;
    // [now] جاي من حد اليوم (DayBoundary)، فالعدّ بيتحرّك مع الفجر مش مع
    // نص الليل. الافتراضي هنا للسجلات القديمة والاختبارات بس.
    final at    = now ?? DateTime.now();
    final nowD  = DateTime(at.year, at.month, at.day);
    final first = DateTime(firstDay.year, firstDay.month, firstDay.day);
    final last  = first.add(Duration(days: total));

    if (nowD.isBefore(first)) {
      final diff = first.difference(nowD);
      return RamadanStatus(
        type:      StatusType.before,
        totalDays: total,
        daysLeft:  diff.inDays,
        hoursLeft: diff.inHours.remainder(24),
        minsLeft:  diff.inMinutes.remainder(60),
      );
    }

    if (!nowD.isBefore(last)) {
      return RamadanStatus(
          type: StatusType.after, currentDay: total, totalDays: total);
    }

    final elapsed = nowD.difference(first);
    return RamadanStatus(
      type:       StatusType.during,
      currentDay: elapsed.inDays + 1,
      totalDays:  total,
    );
  }

  /// Get the calendar date key for a Ramadan day number
  static String dayKey(DateTime firstDay, int dayNum) {
    final date = firstDay.add(Duration(days: dayNum - 1));
    return DateFormat('yyyy-MM-dd').format(date);
  }

  /// مفتاح اليوم المنطقي (بيبدأ بالفجر) — الطريقة الوحيدة اللي تتسأل بيها
  /// «النهاردة إمتى». الشاشات بتقرا من AppState.todayKey اللي بياخد من هنا.
  static String todayKey([DateTime? at]) =>
      DateFormat('yyyy-MM-dd').format(at ?? DateTime.now());

  /// Format date for display
  static String formatDate(DateTime date) =>
      DateFormat('yyyy/MM/dd').format(date);

  /// Streak calculation
  static int calculateStreak(List<String> readDates, {DateTime? today}) {
    if (readDates.isEmpty) return 0;
    final sorted = readDates.toList()..sort((a, b) => b.compareTo(a));
    int streak = 0;
    // [today] هو تاريخ اليوم المنطقي (DayBoundary). من غيره الستريك كان
    // بيقارن بنص الليل، فالساعة ١٢:٣٠ بالليل اليوم كان بيبان مقفول.
    final at = today ?? DateTime.now();
    DateTime prev = DateTime(at.year, at.month, at.day);
    for (final key in sorted) {
      final date = DateTime.tryParse(key);
      if (date == null) break;
      final diff = prev.difference(date).inDays;
      if (diff <= 1) {
        streak++;
        prev = date;
      } else {
        break;
      }
    }
    return streak;
  }
}

enum StatusType { unset, before, during, after }

class RamadanStatus {
  final StatusType type;
  final int currentDay;
  final int daysLeft;
  final int hoursLeft;
  final int minsLeft;
  final int totalDays;

  const RamadanStatus({
    required this.type,
    this.currentDay = 0,
    this.daysLeft   = 0,
    this.hoursLeft  = 0,
    this.minsLeft   = 0,
    this.totalDays  = 30,
  });

  bool get isDuring => type == StatusType.during;
  bool get isBefore => type == StatusType.before;
  bool get isAfter  => type == StatusType.after;
  bool get isUnset  => type == StatusType.unset;

  double get progress =>
      currentDay > 0 ? (currentDay / totalDays).clamp(0, 1) : 0;
}
