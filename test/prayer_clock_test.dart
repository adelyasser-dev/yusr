import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/core/utils/arabic_numbers.dart';
import 'package:khatma_pro/features/prayer/prayer_clock.dart';
import 'package:khatma_pro/features/prayer/prayer_service.dart';
import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/prayer_widget_service.dart';

/// صيغة الوقت: مكان واحد بيفرمت، وكل الأماكن بتسأله.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('١٢ ساعة بص/م مع الأرقام العربية-الهندية', () {
    expect(formatPrayerClockHm(4, 5, use24: false), '٤:٠٥ ص');
    expect(formatPrayerClockHm(13, 7, use24: false), '١:٠٧ م');
    expect(formatPrayerClockHm(19, 13, use24: false), '٧:١٣ م');
    expect(formatPrayerClockHm(12, 0, use24: false), '١٢:٠٠ م');
    expect(formatPrayerClockHm(0, 30, use24: false), '١٢:٣٠ ص');
    expect(formatPrayerClockHm(11, 59, use24: false), '١١:٥٩ ص');
  });

  test('الساعة بخانتين بتاخد ص/م كاملة، مش مبتقطعش', () {
    // ١١:٥٠ ص هي الحالة اللي بانت ناقصة في الرندر الأول.
    expect(formatPrayerClockHm(11, 50, use24: false), '١١:٥٠ ص');
    expect(formatPrayerClockHm(10, 5, use24: false), '١٠:٠٥ ص');
    expect(formatPrayerClockHm(11, 5, use24: false), '١١:٠٥ ص');
    expect(formatPrayerClockHm(12, 30, use24: false), '١٢:٣٠ م');
    expect(formatPrayerClockHm(23, 5, use24: false), '١١:٠٥ م');
    expect(formatPrayerClockHm(22, 59, use24: false), '١٠:٥٩ م');
    // والطول لازم يكون أطول من نفس الوقت من غير اللاحقة.
    expect(formatPrayerClockHm(11, 50, use24: false).length,
        greaterThan(formatPrayerClockHm(11, 50, use24: true).length));
  });

  test('٢٤ ساعة من غير ص/م', () {
    expect(formatPrayerClockHm(4, 5, use24: true), '٠٤:٠٥');
    expect(formatPrayerClockHm(13, 7, use24: true), '١٣:٠٧');
    expect(formatPrayerClockHm(0, 30, use24: true), '٠٠:٣٠');
    expect(formatPrayerClockHm(23, 59, use24: true), '٢٣:٥٩');
  });

  test('الصيغة المضغوطة للودجت من غير مسافة', () {
    expect(formatPrayerClockHm(19, 13, use24: false, compact: true), '٧:١٣م');
    expect(formatPrayerClockHm(19, 13, use24: false), '٧:١٣ م');
    expect(formatPrayerClockHm(19, 13, use24: true, compact: true), '١٩:١٣');
  });

  test('ودجت الشاشة الرئيسية بياخد نفس الصيغة', () {
    final at = DateTime(2026, 12, 16, 19, 13);
    expect(PrayerWidgetService.hhmm(at), '٧:١٣م');
    expect(PrayerWidgetService.hhmm(at, use24: true), '١٩:١٣');
  });

  test('عنوان إشعار الصلاة بياخد نفس الصيغة', () {
    final items12 = PrayerService.scheduleItemsFor(
      now: DateTime(2026, 12, 16, 0, 1),
      lat: 30.0444,
      lng: 31.2357,
      wirdText: '',
      days: 1,
      use24: false,
    );
    final items24 = PrayerService.scheduleItemsFor(
      now: DateTime(2026, 12, 16, 0, 1),
      lat: 30.0444,
      lng: 31.2357,
      wirdText: '',
      days: 1,
      use24: true,
    );
    expect(items12, isNotEmpty);
    expect(items24.length, items12.length);
    for (var i = 0; i < items12.length; i++) {
      expect(items12[i].title, contains(items12[i].timeLabel));
      // ١٢ ساعة: العنوان فيه ص أو م، ومفيش ساعة ١٣ فيه.
      expect(
          items12[i].timeLabel.endsWith('ص') ||
              items12[i].timeLabel.endsWith('م'),
          isTrue,
          reason: items12[i].timeLabel);
      expect(items12[i].timeLabel, isNot(contains('١٣')));
      expect(items24[i].timeLabel, isNot(contains('ص')));
      expect(items24[i].timeLabel, isNot(contains('م')));
    }
  });

  test('مواعيد تذكير الورد بتمشي على نفس الإعداد', () {
    const t = ReminderTime(hour: 19, minute: 13);
    expect(t.label(), '٧:١٣ م');
    expect(t.label(use24: true), '١٩:١٣');
    // الحساب الداخلي مايتأثرش بالصيغة.
    expect(t.minutesOfDay, 19 * 60 + 13);
  });

  test('قراءة الإعداد: الافتراضي ١٢ ساعة', () {
    expect(use24FromSetting(null), isFalse);
    expect(use24FromSetting('12'), isFalse);
    expect(use24FromSetting('24'), isTrue);
    // الإعداد الافتراضي في الموديل نفسه.
    expect(const AppSettings().timeFormat, kTimeFormat12);
  });

  test('arStr سايب علامة ص/م زي ما هي', () {
    expect(arStr('٧:١٣ م'), '٧:١٣ م');
  });
}
