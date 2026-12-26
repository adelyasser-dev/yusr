import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/features/prayer/prayer_methods.dart';
import 'package:khatma_pro/features/prayer/prayer_service.dart';
import 'package:khatma_pro/features/prayer/prayer_times.dart';
import 'package:khatma_pro/shared/services/notification_service.dart';
import 'package:khatma_pro/shared/models/models.dart';

/// اختيار الطريقة تلقائيًا حسب الدولة، مع احترام اختيار المستخدم.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('مصر ← الهيئة المصرية، والسعودية ← أم القرى', () {
    expect(PrayerMethods.methodForTimezone('Africa/Cairo'), PrayerMethods.egyptian);
    expect(PrayerMethods.methodForTimezone('Asia/Riyadh'), 'umm_al_qura');
    expect(PrayerMethods.methodForTimezone('Asia/Dubai'), 'dubai');
    expect(PrayerMethods.methodForTimezone('Asia/Qatar'), 'qatar');
    expect(PrayerMethods.methodForTimezone('Asia/Kuwait'), 'kuwait');
    expect(PrayerMethods.methodForTimezone('Asia/Karachi'), 'karachi');
    expect(PrayerMethods.methodForTimezone('Asia/Singapore'), 'singapore');
    expect(PrayerMethods.methodForTimezone('America/New_York'), 'north_america');
    expect(PrayerMethods.methodForTimezone('America/Toronto'), 'north_america');
  });

  test('منطقة مش معروفة بترجع للطريقة العامة، مش تخمين', () {
    expect(PrayerMethods.methodForTimezone('Europe/Berlin'),
        'muslim_world_league');
    expect(PrayerMethods.methodForTimezone('Africa/Lagos'),
        'muslim_world_league');
    expect(PrayerMethods.methodForTimezone(null), 'muslim_world_league');
    expect(PrayerMethods.methodForTimezone(''), 'muslim_world_league');
  });

  test('التلقائي بيتحسب من المنطقة، والاختيار اليدوي بيغلب', () {
    expect(
      PrayerMethods.resolve(
          auto: true, chosen: 'kuwait', timezone: 'Africa/Cairo'),
      PrayerMethods.egyptian,
    );
    expect(
      PrayerMethods.resolve(
          auto: false, chosen: 'kuwait', timezone: 'Africa/Cairo'),
      'kuwait',
    );
    // مفتاح غلط في الإعدادات مايكسرش الحساب.
    expect(
      PrayerMethods.resolve(auto: false, chosen: 'nope', timezone: 'Africa/Cairo'),
      PrayerMethods.egyptian,
    );
  });

  test('الإعداد الافتراضي تلقائي، وبيتحول ليدوي أول ما يختار', () {
    const s = AppSettings();
    expect(s.prayerMethodAuto, isTrue);
    final manual = s.copyWith(prayerMethod: 'dubai');
    expect(manual.prayerMethod, 'dubai');
    // copyWith لوحده مابيقلبش التلقائي؛ الشاشة هي اللي بتقفله.
    expect(manual.prayerMethodAuto, isTrue);
    final back = AppSettings.fromJson(manual.toJson());
    expect(back.prayerMethod, 'dubai');
    expect(back.prayerMethodAuto, isTrue);
  });

  test('التلقائي في مصر بيدي نفس أوقات الحساب القديم بالظبط', () {
    PrayerMethods.setActive(PrayerMethods.resolve(
        auto: true, chosen: 'egyptian', timezone: 'Africa/Cairo'));
    expect(PrayerMethods.active, PrayerMethods.egyptian);

    final day = DateTime(2026, 12, 16);
    final t = computePrayerTimes(
      date: day,
      lat: 30.0444,
      lng: 31.2357,
      utcOffset: const Duration(hours: 2),
    );
    String hm(DateTime x) =>
        '${x.hour.toString().padLeft(2, '0')}:${x.minute.toString().padLeft(2, '0')}';
    // نفس القيم المتثبتة في الاختبار الذهبي.
    expect('${hm(t.fajr)} ${hm(t.dhuhr)} ${hm(t.isha)}', '05:11 11:50 18:20');
  });

  test('لو المستخدم في السعودية، الحساب بيمشي بأم القرى تلقائيًا', () {
    PrayerMethods.setActive(PrayerMethods.resolve(
        auto: true, chosen: 'egyptian', timezone: 'Asia/Riyadh'));
    expect(PrayerMethods.active, 'umm_al_qura');
    // نرجّع الافتراضي عشان أي اختبار تاني في الملف.
    PrayerMethods.setActive(PrayerMethods.egyptian);
  });

  group('المهاجرة: المستخدم القديم مايتغيرش عليه حاجة', () {
    test('اللي اختار طريقة في 1.10.19 بيفضل على اختياره بعد التحديث', () {
      // ده شكل الإعدادات المحفوظة في 1.10.19: فيها prayerMethod، ومفيش
      // prayerMethodAuto خالص.
      final old = {
        'planDays': 30,
        'planName': 'الخطة',
        'prayerMethod': 'kuwait',
        'prayerAdjustments': {'fajr': 2},
        'timeFormat': '24',
      };
      final s = AppSettings.fromJson(old);
      expect(s.prayerMethod, 'kuwait');
      expect(s.prayerMethodAuto, isFalse, reason: 'مايتقلبش لتلقائي');
      expect(PrayerMethods.resolve(
              auto: s.prayerMethodAuto,
              chosen: s.prayerMethod,
              timezone: 'Africa/Cairo'),
          'kuwait');
    });

    test('اللي على الافتراضي المصري في 1.10.19 بيفضل مصري', () {
      final s = AppSettings.fromJson({
        'planDays': 30,
        'prayerMethod': PrayerMethods.egyptian,
      });
      expect(s.prayerMethodAuto, isFalse);
      expect(
          PrayerMethods.resolve(
              auto: s.prayerMethodAuto,
              chosen: s.prayerMethod,
              timezone: 'Asia/Riyadh'),
          PrayerMethods.egyptian);
    });

    test('إعدادات قديمة جدًا (قبل وجود الطرق) بتبدأ تلقائي', () {
      final s = AppSettings.fromJson({'planDays': 30, 'planName': 'الخطة'});
      expect(s.prayerMethodAuto, isTrue);
      expect(
          PrayerMethods.resolve(
              auto: s.prayerMethodAuto,
              chosen: s.prayerMethod,
              timezone: 'Asia/Riyadh'),
          'umm_al_qura');
    });

    test('تركيب جديد من غير أي إعدادات محفوظة = تلقائي', () {
      expect(const AppSettings().prayerMethodAuto, isTrue);
    });

    test('بعد ما يختار بنفسه ويحفظ، الاختيار بيثبت بعد إعادة التشغيل', () {
      final manual = const AppSettings()
          .copyWith(prayerMethod: 'dubai', prayerMethodAuto: false);
      final back = AppSettings.fromJson(manual.toJson());
      expect(back.prayerMethodAuto, isFalse);
      expect(back.prayerMethod, 'dubai');
    });
  });

  test('الجدولة ماتعديش عدد خانات الصلاة في النظام', () {
    // ٧ أيام × ٥ صلوات = ٣٥ بالظبط، ولو زادوا بيتقصّوا بدل ما يتداخلوا.
    final items = PrayerService.scheduleItemsFor(
      now: DateTime(2026, 12, 17, 0, 1),
      lat: 30.0444,
      lng: 31.2357,
      wirdText: '',
    );
    expect(items.length, lessThanOrEqualTo(NotificationService.prayerSlots));
  });

  test('تغيير الطريقة بيغيّر الجدولة نفسها (مش بيحفظ وخلاص)', () {
    final now = DateTime(2026, 12, 17, 0, 1);
    final egyptian = PrayerService.scheduleItemsFor(
      now: now, lat: 30.0444, lng: 31.2357, wirdText: '', method: 'egyptian');
    final qura = PrayerService.scheduleItemsFor(
      now: now, lat: 30.0444, lng: 31.2357, wirdText: '', method: 'umm_al_qura');
    expect(egyptian.length, qura.length);
    expect(egyptian.first.at, isNot(qura.first.at));
  });
}
