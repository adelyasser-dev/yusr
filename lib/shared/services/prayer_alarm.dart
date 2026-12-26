import 'dart:convert';

/// تنبيه صلاة وصل: الاسم والوقت وسطر الورد اللي بيتعرض على الشاشة.
///
/// ده اللي بيسافر مع التنبيه نفسه، عشان شاشة التنبيه تفتح صح حتى لو
/// التطبيق كان مقفول والشاشة مفتوحة من الإشعار مباشرة.
class PrayerAlarm {
  /// اسم الصلاة زي ما هو مكتوب في الجدولة («العصر»).
  final String name;

  /// الوقت اللي بيتعرض جنب الاسم («٣:٤٠» أو «15:10» حسب مصدره).
  final String timeLabel;

  /// سطر الورد اللي كان جوه التنبيه.
  final String wirdLine;

  /// وقت التنبيه نفسه.
  final DateTime at;

  const PrayerAlarm({
    required this.name,
    required this.timeLabel,
    required this.wirdLine,
    required this.at,
  });

  /// الـ payload اللي بيتخزن مع التنبيه.
  ///
  /// الجزء الأول فضل وقت ISO زي ما كان بالظبط، لأن قراءة «أقرب تنبيه معلّق»
  /// بتعتمد عليه، وأي كود قديم بيفهمه. اللي بعده تفاصيل الشاشة بس.
  String encode() => '${at.toIso8601String()}|'
      '${jsonEncode({'n': name, 't': timeLabel, 'w': wirdLine})}';

  /// بيرجّع null لو الـ payload مش بتاع صلاة — مش بيرمي استثناء.
  static PrayerAlarm? parse(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    final at = scheduledAtOf(payload);
    if (at == null) return null;
    final cut = payload.indexOf('|');
    if (cut < 0) return null;
    try {
      final raw = jsonDecode(payload.substring(cut + 1));
      if (raw is! Map) return null;
      final name = raw['n'];
      if (name is! String || name.isEmpty) return null;
      return PrayerAlarm(
        name: name,
        timeLabel: raw['t'] is String ? raw['t'] as String : '',
        wirdLine: raw['w'] is String ? raw['w'] as String : '',
        at: at,
      );
    } catch (_) {
      return null;
    }
  }

  /// نفس التنبيه بسطر ورد محدّث من أرقام التطبيق الحالية.
  PrayerAlarm withWirdLine(String line) => PrayerAlarm(
        name: name,
        timeLabel: timeLabel,
        wirdLine: line,
        at: at,
      );

  /// نفس التنبيه في وقت تاني (التأجيل).
  PrayerAlarm movedTo(DateTime when) => PrayerAlarm(
        name: name,
        timeLabel: timeLabel,
        wirdLine: wirdLine,
        at: when,
      );

  /// اللي بيتكتب في عنوان التنبيه — نفس شكل الجدولة الأصلي.
  String get title => timeLabel.isEmpty ? name : '$name — $timeLabel';
}

/// وقت التنبيه من أي payload: الجزء الأول دايمًا ISO، وأي حاجة بعده تفاصيل.
///
/// بيرجّع null بدل ما يرمي، لأن الـ payload ممكن يكون قديم أو ناقص.
DateTime? scheduledAtOf(String? payload) {
  if (payload == null || payload.isEmpty) return null;
  final cut = payload.indexOf('|');
  final head = cut < 0 ? payload : payload.substring(0, cut);
  return DateTime.tryParse(head);
}
