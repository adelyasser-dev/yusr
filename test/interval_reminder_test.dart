import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart'
    show AudioAttributesUsage, Importance;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/core/ui/app_icons.dart';
import 'package:khatma_pro/features/reminders/interval_reminder.dart';
import 'package:khatma_pro/features/reminders/interval_reminder_row.dart';
import 'package:khatma_pro/features/reminders/interval_reminder_service.dart';
import 'package:khatma_pro/features/reminders/dhikr_alarm_screen.dart';
import 'package:khatma_pro/features/reminders/reminder_audio.dart';
import 'package:khatma_pro/shared/services/notification_service.dart';

/// تذكير الصلاة على النبي والذكر: الجدولة، والحفظ، والستريم.
void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('المواعيد كل مدة بالظبط، وأول واحد بعد المدة مش دلوقتي', () {
    final now = DateTime(2026, 12, 18, 6, 0);
    final hourly = IntervalReminderService.plan(now: now, minutes: 60, count: 3);
    expect(hourly, [
      DateTime(2026, 12, 18, 7, 0),
      DateTime(2026, 12, 18, 8, 0),
      DateTime(2026, 12, 18, 9, 0),
    ]);

    final half = IntervalReminderService.plan(now: now, minutes: 30, count: 2);
    expect(half.first, DateTime(2026, 12, 18, 6, 30));
  });

  test('أقل من ١٥ دقيقة بيترفع لـ١٥ — مفيش إزعاج كل دقيقة', () {
    final now = DateTime(2026, 12, 18, 6, 0);
    final tight = IntervalReminderService.plan(now: now, minutes: 1, count: 2);
    expect(tight.first, DateTime(2026, 12, 18, 6, 15));
    expect(IntervalReminder.minMinutes, 15);
  });

  test('نص التذكير مكتوب صح للاتنين', () {
    final salawat = IntervalReminderService.textFor(
        IntervalReminderStore.salawatKey, 60);
    expect(salawat.title, contains('الصلاة على النبي'));
    expect(salawat.body, contains('كل ساعة'));

    final dhikr = IntervalReminderService.textFor(
        IntervalReminderStore.dhikrKey, 120);
    expect(dhikr.title, 'ذكر');
    expect(dhikr.body, contains('كل ساعتين'));
  });

  test('الإعداد بيتحفظ ويرجع زي ما هو', () async {
    expect((await IntervalReminderStore.load(IntervalReminderStore.salawatKey))
        .enabled, isFalse);

    await IntervalReminderStore.save(
        IntervalReminderStore.salawatKey,
        const IntervalReminder(enabled: true, minutes: 90));

    final back = await IntervalReminderStore.load(
        IntervalReminderStore.salawatKey);
    expect(back.enabled, isTrue);
    expect(back.minutes, 90);

    // المفتاح التاني مستقل تمامًا.
    final other = await IntervalReminderStore.load(
        IntervalReminderStore.dhikrKey);
    expect(other.enabled, isFalse);
    expect(other.minutes, 60);
  });

  test('المدة اللي بره الحدود بتتظبط عند الحفظ', () async {
    await IntervalReminderStore.save(IntervalReminderStore.dhikrKey,
        const IntervalReminder(enabled: true, minutes: 1));
    expect(
        (await IntervalReminderStore.load(IntervalReminderStore.dhikrKey))
            .minutes,
        IntervalReminder.minMinutes);

    await IntervalReminderStore.save(IntervalReminderStore.dhikrKey,
        const IntervalReminder(enabled: true, minutes: 9999));
    expect(
        (await IntervalReminderStore.load(IntervalReminderStore.dhikrKey))
            .minutes,
        IntervalReminder.maxMinutes);
  });

  test('الإشعار بيتبعت على ستريم المنبه وعلى قناة المقطع نفسه', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final clips = await ReminderAudio.clips();
    for (final c in clips) {
      // معرّف القناة فيه رقم نسخة: أندرويد بيثبّت صوت القناة أول مرة
      // وتغيير الصوت بعد كده لازم يبقى قناة جديدة، وإلا الصوت القديم يفضل.
      final ch = IntervalReminderService.clipChannelId(c.id);
      expect(ch, 'reminder_${c.id}_v1');
      expect(ch.contains('_v1'), isTrue);

      // القناة صوتها الملف نفسه (raw) — مش نغمة النظام.
      expect(c.rawSound, isNotEmpty,
          reason: '${c.file} مالوش ملف في res/raw، يعني القناة هتسمع نغمة');
      expect(c.rawSound.startsWith('reminder_'), isTrue);

      final d = NotificationService.debugIntervalDetails(
        channelId: ch,
        channelName: c.title,
        soundRaw: c.rawSound,
      );
      expect(d.channelId, ch);
      expect(d.audioAttributesUsage, AudioAttributesUsage.alarm,
          reason: 'من غير USAGE_ALARM الصوت بيروح على ستريم الميديا');
      expect(d.importance, Importance.high);
      expect(d.playSound, isTrue);
    }

    // القناتين القديمين (صوتهم منبه النظام) مش مستخدمين في أي جدولة.
    for (final stale in ['salawat_alarm_v1', 'dhikr_alarm_v1']) {
      expect(clips.any((c) => IntervalReminderService.clipChannelId(c.id) == stale),
          isFalse);
    }
  });

  test('ملفات res/raw موجودة، والكوتلن بيعمل قناة لكل واحد', () async {
    for (final c in await ReminderAudio.clips()) {
      final f = File('android/app/src/main/res/raw/${c.rawSound}.mp3');
      expect(f.existsSync(), isTrue,
          reason: '${c.rawSound}.mp3 مش موجود في res/raw');
      expect(f.lengthSync(), greaterThan(10000));
    }
    final kotlin =
        File('android/app/src/main/kotlin/com/khatma/pro/MainActivity.kt')
            .readAsStringSync();
    for (final c in await ReminderAudio.clips()) {
      expect(kotlin.contains(IntervalReminderService.clipChannelId(c.id)), isTrue,
          reason: 'الكوتلن مابيعملش قناة ${c.id}');
      expect(kotlin.contains('"${c.rawSound}"'), isTrue,
          reason: 'الكوتلن مابيربطش ${c.rawSound} بالقناة');
    }
    // القناتين القديمين لازم يتمسحوا في الترقية.
    expect(kotlin.contains('"salawat_alarm_v1"'), isTrue);
    expect(kotlin.contains('"dhikr_alarm_v1"'), isTrue);
  });

  test('الدوران بيتحسب وقت الجدولة، والاختيار بيتقدّم', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final clips = await ReminderAudio.forRole('dhikr');
    var last = await ReminderAudio.lastPlayed('dhikr');
    final seen = <String>[];
    for (var i = 0; i < 4; i++) {
      final c = ReminderAudio.nextAfter(clips, last);
      seen.add(c.id);
      last = c.id;
    }
    for (var i = 1; i < seen.length; i++) {
      expect(seen[i], isNot(seen[i - 1]));
    }
    expect(seen.toSet().length, 3);
  });

  testWidgets('تغيير المدة بيحفظ ويعيد الجدولة', (tester) async {
    AppColors.palette = AppPalette.light;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      locale: const Locale('ar'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: AppColors.bg,
          body: IntervalReminderRow(
            storageKey: IntervalReminderStore.salawatKey,
            icon: AppIcons.star,
            label: 'الصلاة على النبي',
            description: 'وصف',
          ),
        ),
      ),
    ));
    // الشاشة بتحمّل الإعداد + قناة الإشعار + المصنّع + المانيفست، فبنستنى
    // لحد ما السويتش يبقى فعّال قبل ما ندوس.
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)));
      await tester.pump();
    }

    // تشغيل التذكير. الحفظ + الجدولة بيمشوا على قنوات البلاجن، فبنسيب
    // وقت حقيقي يعدّي لحد ما الزرار يرجع شغّال.
    await tester.tap(find.byType(Switch));
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)));
      await tester.pump();
    }
    var saved =
        await IntervalReminderStore.load(IntervalReminderStore.salawatKey);
    expect(saved.enabled, isTrue);

    // تغيير المدة لساعتين من زرار المدة.
    final before = IntervalReminderService.debugApplyCount;
    await tester.tap(find.byTooltip('المدة'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('كل قد إيه؟'), findsOneWidget,
        reason: 'حوار المدة مافتحش');
    await tester.tap(find.text('كل ساعتين').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)));
    await tester.pump();

    saved = await IntervalReminderStore.load(IntervalReminderStore.salawatKey);
    expect(saved.minutes, 120, reason: 'المدة ماتحفظتش');
    expect(IntervalReminderService.debugApplyCount, greaterThan(before),
        reason: 'الحفظ من غير إعادة جدولة = التذكير هيفضل على المدة القديمة');
  });

  test('الخانة: تلات تسجيلات من صاحب التطبيق بس، مفيش OpenDua', () async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final all = await ReminderAudio.clips();
    expect(all.length, 3, reason: 'التلات تسجيلات بتوع صاحب التطبيق بس');
    expect(all.map((c) => c.file).toSet(), {
      'astaghfirullah.mp3',
      'sobhan_allah_2.mp3',
      'sallu_ala_muhammad.mp3',
    });
    for (final c in all) {
      // مفيش أي ادّعاء رخصة ولا مصدر خارجي.
      expect(c.provenance, 'owner');
      expect(c.attribution, 'تسجيلات من صاحب التطبيق');
      expect(c.licence, isEmpty);
      expect(c.credit, isEmpty);
      expect(c.licenceUrl, isEmpty);
      expect(c.hasLicence, isFalse);
      final data = await rootBundle.load(c.assetPath);
      expect(data.lengthInBytes, greaterThan(10000),
          reason: '${c.file} مش موجود في الأصول');
    }

    final dhikr = await ReminderAudio.forRole('dhikr');
    expect(dhikr.length, 3);

    // تذكير الصلاة على النبي بيشاور على نفس سطر مقطع أدل، مش نسخة تانية.
    final salawat = await ReminderAudio.forRole('salawat');
    expect(salawat.length, 1);
    expect(salawat.first.id, 'salawat-muhammad');
    expect(salawat.first.file, 'sallu_ala_muhammad.mp3');
    expect(salawat.first.title, 'اللهم صل على سيدنا محمد');
    expect(dhikr.any((c) => c.id == salawat.first.id), isTrue,
        reason: 'نفس السطر لازم يبقى في الدوران كمان');
  });
  test('الاختيار بيتناوب ومابيكررش نفسه مرتين ورا بعض', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});

    final picked = <String>[];
    for (var i = 0; i < 7; i++) {
      final c = await ReminderAudio.pickFor('dhikr');
      expect(c, isNotNull);
      picked.add(c!.id);
    }
    for (var i = 1; i < picked.length; i++) {
      expect(picked[i], isNot(picked[i - 1]),
          reason: 'نفس المقطع اشتغل مرتين ورا بعض: ${picked[i]}');
    }
    // التناوب بيلف على التلاتة، مش بيفضل على واحد.
    expect(picked.toSet().length, 3);
    expect(await ReminderAudio.lastPlayed('dhikr'), picked.last);
  });

  test('المدد الجاهزة: نص ساعة وساعة وساعتين وتلاتة', () {
    expect(IntervalReminder.presets, [30, 60, 120, 180]);
    expect(IntervalReminder.presets, contains(30),
        reason: 'نص ساعة لازم يكون اختيار جاهز، مش رقم يتكتب');
  });

  test('الدوران بيكمّل بعد إعادة التشغيل مش بيرجع للأول', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final first = (await ReminderAudio.pickFor('dhikr'))!.id;
    final second = (await ReminderAudio.pickFor('dhikr'))!.id;
    expect(second, isNot(first));
    // «إعادة تشغيل»: الذاكرة الحيّة اتمسحت، بس التخزين فضل — الاختيار
    // الجاي لازم يكمّل من اللي اتشغّل آخر مرة.
    final stored = await ReminderAudio.lastPlayed('dhikr');
    expect(stored, second);
    final third = (await ReminderAudio.pickFor('dhikr'))!.id;
    expect(third, isNot(stored));
  });

  testWidgets('تذكير الصلاة على النبي بيعرض نص مقطع أدل', (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});

    // السطر اللي بيختاره الدور ده هو نفسه اللي في الدوران.
    final clip = await ReminderAudio.pickFor('salawat');
    expect(clip, isNotNull);
    expect(clip!.id, 'salawat-muhammad');
    expect(clip.file, 'sallu_ala_muhammad.mp3');

    DhikrAlarmScreen.debugNoAudio = true;
    addTearDown(() => DhikrAlarmScreen.debugNoAudio = false);
    await tester.pumpWidget(const MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: DhikrAlarmScreen(role: 'salawat'),
      ),
    ));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump();
    }
    expect(find.text('اللهم صل على سيدنا محمد'), findsOneWidget,
        reason: 'نص المقطع مش ظاهر على شاشة التذكير');
  });
}
