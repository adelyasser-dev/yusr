import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/shared/services/prayer_alarm.dart';

/// إشعار الأذان بيتعمل في الكوتلن، فالـpayload بتاعه بيتكتب هناك بنفس شكل
/// `PrayerAlarm.encode()`. الاختبار ده بيثبت إن الشكل اللي الكوتلن بيبعته
/// بيتقرا صح — لو اتغيّر في أي ناحية، شاشة الأذان بترجع تفتح على الرئيسية.
void main() {
  test('payload الإشعار الأصلي بيتقرا كتنبيه صلاة', () {
    const payload =
        '2026-12-20T15:10:00.000+02:00|{"n":"العصر","t":"٣:١٠","w":"وردك"}';
    final a = PrayerAlarm.parse(payload);
    expect(a, isNotNull);
    expect(a!.name, 'العصر');
    expect(a.timeLabel, '٣:١٠');
    expect(a.wirdLine, 'وردك');
    expect(a.at.toUtc(), DateTime.utc(2026, 12, 20, 13, 10));
  });

  test('من غير وقت ISO مفيش تنبيه — الشاشة ماتفتحش على نص ناقص', () {
    expect(PrayerAlarm.parse('|{"n":"العصر","t":"٣:١٠","w":""}'), isNull);
    expect(PrayerAlarm.parse(null), isNull);
    expect(PrayerAlarm.parse(''), isNull);
  });
}
