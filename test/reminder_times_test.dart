import 'package:flutter_test/flutter_test.dart';
import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/notification_service.dart';

/// مواعيد التذكير المتعددة، وإصدار قنوات الصوت.
///
/// الاختبارات دي بتمنع الغلطة اللي وصلت للمستخدم فعلًا: قناة إشعار قديمة
/// اتخلقت بصوت النظام، والصوت الجديد ماتنفذش عليها، فالتنبيه وصل بنغمة
/// التليفون بدل التلاوة.
void main() {
  group('المواعيد المتعددة', () {
    test('النسخة القديمة بتتحول لموعد واحد بنفس الوقت والحالة', () {
      final s = AppSettings.fromJson(<String, dynamic>{
        'notifHour': 7,
        'notifMinute': 15,
        'notificationsEnabled': true,
      });
      final times = s.effectiveReminderTimes;
      expect(times.length, 1);
      expect(times.first.hour, 7);
      expect(times.first.minute, 15);
      expect(times.first.enabled, isTrue);
      expect(s.activeReminderTimes.length, 1);
    });

    test('القايمة الفاضية معناها مفيش مواعيد، مش رجوع للقديم', () {
      final s = AppSettings.fromJson(<String, dynamic>{
        'notifHour': 7,
        'notifMinute': 15,
        'reminderTimes': <dynamic>[],
      });
      expect(s.effectiveReminderTimes, isEmpty);
      expect(s.activeReminderTimes, isEmpty);
    });

    test('الحفظ والقراءة بيرجعوا نفس المواعيد بحالتها', () {
      const s = AppSettings(reminderTimes: [
        ReminderTime(hour: 5, minute: 30),
        ReminderTime(hour: 13, minute: 0, enabled: false),
        ReminderTime(hour: 21, minute: 30),
      ]);
      final back = AppSettings.fromJson(s.toJson());
      final times = back.effectiveReminderTimes;
      expect(times.map((t) => t.label(use24: true)).toList(),
          ['٠٥:٣٠', '١٣:٠٠', '٢١:٣٠']);
      // والافتراضي ١٢ ساعة بص/م.
      expect(times.map((t) => t.label()).toList(),
          ['٥:٣٠ ص', '١:٠٠ م', '٩:٣٠ م']);
      expect(times.map((t) => t.enabled).toList(), [true, false, true]);
    });

    test('المواعيد المقفولة مش بتتحسب للجدولة', () {
      const s = AppSettings(reminderTimes: [
        ReminderTime(hour: 5, minute: 30),
        ReminderTime(hour: 13, minute: 0, enabled: false),
      ]);
      expect(s.activeReminderTimes.map((t) => t.label(use24: true)).toList(),
          ['٠٥:٣٠']);
    });

    test('المفتاح العام المقفول بيوقف كل المواعيد', () {
      const s = AppSettings(
        notificationsEnabled: false,
        reminderTimes: [ReminderTime(hour: 5, minute: 30)],
      );
      expect(s.activeReminderTimes, isEmpty);
    });

    test('الترتيب بيمشي على الدقايق مش على النص', () {
      const a = ReminderTime(hour: 9, minute: 5);
      const b = ReminderTime(hour: 10, minute: 0);
      expect(a.minutesOfDay < b.minutesOfDay, isTrue);
    });
  });

  group('قنوات الصوت', () {
    test('معرّف قناة التذكير بيتغيّر مع الصوت', () {
      final quran = NotificationService.reminderChannelId('quran');
      final system = NotificationService.reminderChannelId('system');
      expect(quran, isNot(system));
      expect(quran, contains('quran'));
      expect(quran, contains('v${NotificationService.notifChannelVersion}'));
    });

    test('قناة المعاينة مختلفة عن قناة التذكير', () {
      expect(NotificationService.previewChannelId('quran'),
          isNot(NotificationService.reminderChannelId('quran')));
    });

    test('إصدار القناة مش أقل من ٢، فالقناة القديمة بصوت النظام ماتعادش', () {
      expect(NotificationService.notifChannelVersion, greaterThanOrEqualTo(2));
      expect(NotificationService.reminderChannelId('quran'), isNot('daily_reminder'));
    });
  });
}
