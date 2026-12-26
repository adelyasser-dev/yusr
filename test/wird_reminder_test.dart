import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/features/adhkar/adhkar_models.dart';
import 'package:khatma_pro/features/adhkar/wird_reminder_service.dart';
import 'package:khatma_pro/features/adhkar/wird_reminder_store.dart';

/// تذكيرات الورد: على مواقيت الصلاة بتاعة المستخدم، وخمس مرات لأذكار بعد
/// الصلاة، ومفيش تنبيه بيعدّي فجر بكرة.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const items = <AdhkarWirdItem>[
    AdhkarWirdItem(
      id: 'morning',
      title: 'أذكار الصباح',
      chapters: [27],
      variant: 'am',
      notify: true,
      anchor: 'fajr',
      offsetMinutes: 15,
    ),
    AdhkarWirdItem(
      id: 'after-prayer',
      title: 'أذكار بعد الصلاة',
      chapters: [25],
      notify: true,
      kind: 'per-prayer',
      anchor: 'prayer',
      offsetMinutes: 5,
    ),
    AdhkarWirdItem(id: 'wudu', title: 'الوضوء', chapters: [8]),
  ];

  Map<String, DateTime> prayers(DateTime day) => {
        'الفجر': day.add(const Duration(hours: 5)),
        'الظهر': day.add(const Duration(hours: 12)),
        'العصر': day.add(const Duration(hours: 15, minutes: 30)),
        'المغرب': day.add(const Duration(hours: 17, minutes: 40)),
        'العشاء': day.add(const Duration(hours: 19, minutes: 10)),
      };

  final day = DateTime(2026, 12, 12);
  final nextFajr = day.add(const Duration(days: 1, hours: 5));

  ({List<WirdFire> fires, List<String> dropped}) run({
    DateTime? now,
    WirdReminderSettings settings = const WirdReminderSettings(),
    List<AdhkarWirdItem> list = items,
  }) =>
      WirdReminderService.plan(
        now: now ?? day,
        items: list,
        prayers: prayers(day),
        nextFajr: nextFajr,
        settings: settings,
      );

  test('الصباح بيتنبّه بعد الفجر بربع ساعة', () {
    final r = run();
    final m = r.fires.firstWhere((f) => f.wirdId == 'morning');
    expect(m.at, day.add(const Duration(hours: 5, minutes: 15)));
    expect(m.prayer, 'الفجر');
  });

  test('أذكار بعد الصلاة خمس تنبيهات، واحد بعد كل فرض', () {
    final r = run();
    final five = r.fires.where((f) => f.wirdId == 'after-prayer').toList();
    expect(five.length, 5);
    expect(five.map((f) => f.prayer).toList(),
        ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء']);
    // الأقل ١٠ دقايق بعد وقت الصلاة: التذكير مايجيش في نفس دقيقة الأذان.
    expect(five.first.at, day.add(const Duration(hours: 5, minutes: 10)));
  });

  test('البند اللي مالوش تنبيه مابيدخلش الخطة', () {
    final r = run();
    expect(r.fires.any((f) => f.wirdId == 'wudu'), isFalse);
  });

  test('الوقت اللي فات مش بيتجدول تاني', () {
    // الساعة ٦ ونص الصبح: الصباح (٥:١٥) فات، وبعد فجر (٥:٠٥) فات
    final r = run(now: day.add(const Duration(hours: 6, minutes: 30)));
    expect(r.fires.any((f) => f.wirdId == 'morning'), isFalse);
    final five = r.fires.where((f) => f.wirdId == 'after-prayer').toList();
    expect(five.length, 4);
    expect(five.first.prayer, 'الظهر');
  });

  test('تنبيه بيطلع بعد فجر بكرة بيتشال ومش بيتحوّل لفجر اليوم اللي بعده', () {
    // تأخير ١٠ ساعات على العشاء (٧:١٠ م) = ٥:١٠ الصبح، بعد فجر بكرة (٥:٠٠)
    final r = run(settings: const WirdReminderSettings(offsets: {
      'morning': 600,
    }));
    // الصباح هنا بقى فجر + ١٠ ساعات = ٣ العصر، لسه قبل فجر بكرة فبيدخل
    expect(r.fires.any((f) => f.wirdId == 'morning'), isTrue);

    final late = run(settings: const WirdReminderSettings(offsets: {
      'after-prayer': 600,
    }));
    expect(late.dropped, contains('after-prayer'));
    for (final f in late.fires) {
      expect(f.at.isBefore(nextFajr), isTrue,
          reason: 'مفيش تنبيه بعد فجر بكرة');
    }
  });

  test('البند المقفول من الإعدادات مش بيتنبّه', () {
    final r = run(settings: const WirdReminderSettings(disabled: {'morning'}));
    expect(r.fires.any((f) => f.wirdId == 'morning'), isFalse);
    expect(r.fires.any((f) => f.wirdId == 'after-prayer'), isTrue);
  });

  test('التقديم والتأخير من الإعدادات بيغلب الافتراضي', () {
    final r = run(settings: const WirdReminderSettings(offsets: {
      'morning': -10,
    }));
    final m = r.fires.firstWhere((f) => f.wirdId == 'morning');
    expect(m.at, day.add(const Duration(hours: 4, minutes: 50)));
  });

  test('من الإحداثيات: البنود المربوطة بصلاة بتطلع فعلًا', () {
    // القاهرة، من أول اليوم: لازم يطلع تنبيه الصباح و٥ بتوع بعد الصلاة.
    final r = WirdReminderService.planFor(
      now: DateTime(2026, 12, 12),
      lat: 30.0444,
      lng: 31.2357,
      items: items,
    );
    expect(r.fires.any((f) => f.wirdId == 'morning'), isTrue,
        reason: 'المفتاح الإنجليزي لازم يتقري على اسم الصلاة العربي');
    expect(r.fires.where((f) => f.wirdId == 'after-prayer').length, 5);
  });

  test('الإعدادات بتتحفظ وترجع زي ما هي', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await WirdReminderStore.setEnabled('morning', false);
    await WirdReminderStore.setOffset('after-prayer', -10);
    final s = await WirdReminderStore.load();
    expect(s.disabled, contains('morning'));
    expect(s.offsets['after-prayer'], -10);

    await WirdReminderStore.setEnabled('morning', true);
    final s2 = await WirdReminderStore.load();
    expect(s2.disabled.contains('morning'), isFalse);
    expect(s2.offsets['after-prayer'], -10);
  });
}
