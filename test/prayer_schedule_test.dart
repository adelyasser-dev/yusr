import 'package:flutter_test/flutter_test.dart';
import 'package:khatma_pro/features/prayer/prayer_service.dart';
import 'package:khatma_pro/shared/services/notification_service.dart';

void main() {
  // القاهرة، نص يوم عشان يبقى فيه صلوات جاية النهاردة.
  final now = DateTime(2026, 12, 11, 10, 30);

  List<
      ({
        String name,
        String timeLabel,
        String title,
        String body,
        DateTime at
      })> items({int? days}) =>
      PrayerService.scheduleItemsFor(
        now: now,
        lat: 30.0444,
        lng: 31.2357,
        wirdText: 'ورد اليوم',
        days: days ?? PrayerService.horizonDays,
      );

  test('الجدولة بتغطي أسبوع كامل، مش ٣ أيام', () {
    final list = items();
    expect(PrayerService.horizonDays, 7);
    expect(list.length, greaterThanOrEqualTo(30));
    expect(list.last.at.difference(now).inDays, greaterThanOrEqualTo(6),
        reason: 'الأسبوع اللي مايتفتحش فيه التطبيق لازم يلاقي تنبيهات');
  });

  test('كل التنبيهات في المستقبل ومرتبة', () {
    final list = items();
    for (final it in list) {
      expect(it.at.isAfter(now), isTrue, reason: it.title);
    }
    for (var i = 1; i < list.length; i++) {
      expect(list[i].at.isBefore(list[i - 1].at), isFalse);
    }
  });

  test('عدد التنبيهات مايزيدش عن الخانات المتاحة', () {
    expect(PrayerService.horizonDays * 5, lessThanOrEqualTo(NotificationService.prayerSlots));
  });

  test('كل تنبيه شايل نص الورد', () {
    expect(items().every((e) => e.body == 'ورد اليوم'), isTrue);
  });

  test('أقرب تنبيه معلّق بيتقرا من النظام، مش من ذاكرة التطبيق', () async {
    NotificationService.debugPending = () => [
          // برّه نطاق الصلاة — لازم يتجاهله
          (id: 1000, title: 'وردك', payload: '2026-12-11T12:00:00.000'),
          (id: 305, title: 'العصر — 15:10', payload: '2026-12-11T15:10:00.000'),
          (id: 301, title: 'الظهر — 11:52', payload: '2026-12-11T11:52:00.000'),
        ];
    final s = await NotificationService.prayerAlarmSummary();
    NotificationService.debugPending = null;
    expect(s.count, 2);
    expect(s.title, 'الظهر — 11:52');
    expect(s.at, DateTime(2026, 12, 11, 11, 52));
  });

  test('مفيش تنبيهات معلّقة: العدّاد صفر ومفيش وقت', () async {
    NotificationService.debugPending = () => [];
    final s = await NotificationService.prayerAlarmSummary();
    NotificationService.debugPending = null;
    expect(s.count, 0);
    expect(s.at, isNull);
  });
}
