import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/features/prayer/prayer_methods.dart';
import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/prayer_widget_service.dart';

/// إعدادات مواقيت الصلاة: بتتحفظ، وبتوصل للحساب فعلاً.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('الطريقة والتعديلات والصيغة بيتحفظوا ويرجعوا زي ما هما', () {
    final s = const AppSettings().copyWith(
      prayerMethod: 'umm_al_qura',
      prayerAdjustments: const {'fajr': 3, 'isha': -4},
      timeFormat: '24',
    );
    final back = AppSettings.fromJson(s.toJson());
    expect(back.prayerMethod, 'umm_al_qura');
    expect(back.prayerAdjustments, {'fajr': 3, 'isha': -4});
    expect(back.timeFormat, '24');
  });

  test('الإعدادات القديمة بتقرا بالافتراضي: مصرية وصفر تعديل و١٢ ساعة', () {
    final old = AppSettings.fromJson({'planDays': 30, 'planName': 'الخطة'});
    expect(old.prayerMethod, PrayerMethods.egyptian);
    expect(old.prayerAdjustments, isEmpty);
    expect(old.timeFormat, '12');
  });

  test('copyWith مايضيّعش الطريقة لو مش بتتغير', () {
    const s = AppSettings(prayerMethod: 'kuwait', timeFormat: '24');
    final t = s.copyWith(notificationsEnabled: false);
    expect(t.prayerMethod, 'kuwait');
    expect(t.timeFormat, '24');
  });

  test('الطريقة المختارة بتوصل للحساب فعلاً', () async {
    SharedPreferences.setMockInitialValues({
      'prayer_lat': 30.0444,
      'prayer_lng': 31.2357,
    });
    final egyptian = await PrayerWidgetService.todayTimes(
        method: PrayerMethods.egyptian, adjustments: const {});
    final qura = await PrayerWidgetService.todayTimes(
        method: 'umm_al_qura', adjustments: const {});
    expect(egyptian, isNotNull);
    expect(qura, isNotNull);
    // أم القرى: العشاء بعد المغرب بـ٩٠ دقيقة، فبتفرق عن المصرية.
    expect(qura!.isha, isNot(egyptian!.isha));
  });

  test('تعديل الدقايق بيوصل للحساب', () async {
    SharedPreferences.setMockInitialValues({
      'prayer_lat': 30.0444,
      'prayer_lng': 31.2357,
    });
    final base = await PrayerWidgetService.todayTimes(
        method: PrayerMethods.egyptian, adjustments: const {});
    final shifted = await PrayerWidgetService.todayTimes(
        method: PrayerMethods.egyptian, adjustments: const {'fajr': 5});
    expect(shifted!.fajr.difference(base!.fajr).inMinutes, 5);
    expect(shifted.dhuhr, base.dhuhr);
  });

  test('من غير موقع محفوظ مفيش أوقات (مش أوقات غلط)', () async {
    SharedPreferences.setMockInitialValues({});
    final t = await PrayerWidgetService.todayTimes(
        method: PrayerMethods.egyptian, adjustments: const {});
    expect(t, isNull);
  });
}
