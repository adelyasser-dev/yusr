/// التقويم الهجري (أم القرى) من غير أي شبكة ومن غير أي باكدج.
///
/// الجدول ده أطوال شهور أم القرى من ١٤٣٨ لـ ١٤٦٢ هـ، عشان التاريخ الهجري
/// اللي بيتكتب تحت الميلادي على شهادة الختم يبقى هو نفسه اللي المكتب
/// بيستخدمه، مش حساب تقديري ممكن يفرق يوم.
library;

import 'package:shared_preferences/shared_preferences.dart';

const int _firstYear = 1438;

/// بداية كل سنة هجرية بالـ Julian Day Number (سنة زيادة عن آخر سنة في الجدول).
const List<int> _yearStart = [
  2457664, 2458018, 2458373, 2458727, 2459082, 2459436,
  2459791, 2460145, 2460499, 2460853, 2461208, 2461563,
  2461917, 2462271, 2462625, 2462980, 2463334, 2463689,
  2464043, 2464398, 2464752, 2465106, 2465460, 2465815,
  2466169,
];

/// أطوال الشهور (٢٩ أو ٣٠) بالترتيب من محرم ١٤٣٨.
const List<int> _monthLength = [
  30, 29, 30, 30, 30, 29, 29, 30, 29, 29, 30, 29,
  30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 29, 30,
  29, 30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 29,
  30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29,
  29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29,
  30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30, 30,
  29, 30, 29, 30, 30, 29, 29, 30, 29, 30, 29, 30,
  29, 30, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30,
  29, 30, 30, 30, 29, 30, 30, 29, 29, 30, 29, 29,
  30, 29, 30, 30, 30, 29, 30, 29, 30, 29, 30, 29,
  29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30,
  29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29,
  30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 29,
  30, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 29,
  30, 30, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30,
  29, 30, 30, 30, 29, 29, 30, 29, 30, 29, 30, 29,
  29, 30, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30,
  29, 29, 30, 30, 29, 30, 29, 30, 30, 29, 30, 29,
  30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30,
  29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30,
  30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30,
  30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29,
  30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 30,
  29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29,
  30, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30,
];

const List<String> hijriMonths = [
  'محرم', 'صفر', 'ربيع الأول', 'ربيع الآخر', 'جمادى الأولى', 'جمادى الآخرة',
  'رجب', 'شعبان', 'رمضان', 'شوال', 'ذو القعدة', 'ذو الحجة',
];

const List<String> gregorianMonths = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];

const List<String> _digits = [
  '٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩',
];

/// أرقام عربية-هندية (٠١٢…) زي اللي في المصحف والشهادات.
String arabicDigits(int n) =>
    n.toString().split('').map((c) => _digits[int.parse(c)]).join();

/// رقم اليوم اليولياني لتاريخ ميلادي.
int toJdn(DateTime d) {
  final a = (14 - d.month) ~/ 12;
  final y = d.year + 4800 - a;
  final m = d.month + 12 * a - 3;
  return d.day + (153 * m + 2) ~/ 5 + 365 * y + y ~/ 4 - y ~/ 100 + y ~/ 400 - 32045;
}

class HijriDate {
  final int year;
  final int month; // ١..١٢
  final int day;

  const HijriDate(this.year, this.month, this.day);

  /// «١٢ رمضان ١٤٤٧» بالأرقام العربية.
  String get label =>
      '${arabicDigits(day)} ${hijriMonths[month - 1]} ${arabicDigits(year)}';

  @override
  String toString() => '$year-$month-$day';
}

/// تحويل تاريخ ميلادي لهجري أم القرى. بيرجّع null لو التاريخ بره الجدول
/// (قبل ١٤٣٨ أو بعد ١٤٦٢ هـ) — في الحالة دي الشهادة بتكتب الميلادي بس.
HijriDate? toHijri(DateTime date) {
  final jdn = toJdn(DateTime(date.year, date.month, date.day));
  if (jdn < _yearStart.first || jdn >= _yearStart.last) return null;

  var y = 0;
  for (var i = 0; i < _yearStart.length - 1; i++) {
    if (jdn >= _yearStart[i] && jdn < _yearStart[i + 1]) {
      y = i;
      break;
    }
  }
  var rest = jdn - _yearStart[y];
  var m = 0;
  while (m < 12 && rest >= _monthLength[y * 12 + m]) {
    rest -= _monthLength[y * 12 + m];
    m++;
  }
  return HijriDate(_firstYear + y, m + 1, rest + 1);
}

/// إزاحة الهجري بالأيام — بعض البلدان بتصوم يوم قبل أو بعد أم القرى.
/// بتتحفظ في التفضيلات، وبتتقرا مرة واحدة عند بدء التطبيق.
int hijriOffsetDays = 0;
const String _prefsHijriOffset = 'hijri_offset_days';

Future<void> loadHijriOffset() async {
  try {
    final p = await SharedPreferences.getInstance();
    hijriOffsetDays = (p.getInt(_prefsHijriOffset) ?? 0).clamp(-2, 2);
  } catch (_) {}
}

Future<void> setHijriOffset(int days) async {
  hijriOffsetDays = days.clamp(-2, 2);
  try {
    final p = await SharedPreferences.getInstance();
    await p.setInt(_prefsHijriOffset, hijriOffsetDays);
  } catch (_) {}
}

/// «٤ رجب ١٤٤٨ هـ» لتاريخ ميلادي، مع الإزاحة المختارة.
/// بيرجّع null لو التاريخ بره جدول أم القرى.
String? hijriLabelFor(DateTime date) {
  final d = DateTime(date.year, date.month, date.day)
      .add(Duration(days: hijriOffsetDays));
  final h = toHijri(d);
  if (h == null) return null;
  return '${h.label} هـ';
}

/// «١٠ أبريل ٢٠٢٦» بالأرقام العربية.
String gregorianLabel(DateTime d) =>
    '${arabicDigits(d.day)} ${gregorianMonths[d.month - 1]} ${arabicDigits(d.year)}';
