/// صيغة عرض وقت الصلاة. مكان واحد بس بيفرمت الساعة، عشان نص التطبيق ما يبقاش
/// ١٢ ساعة ونصه ٢٤.
///
/// الافتراضي ١٢ ساعة مع «ص»/«م» لأن ده اللي الناس هنا بتقراه، والإعداد بيبدّله
/// لـ٢٤. الأرقام عربية-هندية زي باقي التطبيق.
library;

import '../../core/utils/arabic_numbers.dart';

/// [use24] = false: ٧:١٣ م. [compact] = true بتشيل المسافة قبل ص/م، عشان
/// ودجت الشاشة الرئيسية عنده مساحة ضيقة.
String formatPrayerClock(
  DateTime at, {
  required bool use24,
  bool compact = false,
}) =>
    formatPrayerClockHm(at.hour, at.minute, use24: use24, compact: compact);

String formatPrayerClockHm(
  int hour,
  int minute, {
  required bool use24,
  bool compact = false,
}) {
  final mm = minute.toString().padLeft(2, '0');
  if (use24) return arStr('${hour.toString().padLeft(2, '0')}:$mm');
  final h12 = hour % 12 == 0 ? 12 : hour % 12;
  final suffix = hour < 12 ? 'ص' : 'م';
  final base = arStr('$h12:$mm');
  return compact ? '$base$suffix' : '$base $suffix';
}

/// مفتاح الإعداد: '12' أو '24'.
const String kTimeFormat12 = '12';
const String kTimeFormat24 = '24';

bool use24FromSetting(String? value) => value == kTimeFormat24;
