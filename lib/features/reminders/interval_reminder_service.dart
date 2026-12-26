import 'package:flutter/foundation.dart' show visibleForTesting;

import '../../shared/services/notification_service.dart';
import 'interval_reminder.dart';
import 'reminder_audio.dart';

/// تذكير بيتكرر كل مدة: الصلاة على النبي، أو ذكر بصوت.
///
/// ليه مش `repeatDaily`: أندرويد بيدعم تكرار يومي واحد بس في الميعاد، ومفيش
/// «كل ساعة» فيه. فبنحسب المواعيد الجاية بنفسنا ونجدولها مرة واحدة، وبنعيد
/// الجدولة كل ما التطبيق يفتح — نفس اللي بيتعمل في تنبيهات الصلاة.
class IntervalReminderService {
  IntervalReminderService._();

  /// كام موعد بنحجزه للمرة الواحدة. ٢٤ موعد كل ساعة = يوم كامل مقدّم،
  /// وكل ساعة = يومين؛ كفاية لو التطبيق ما اتفتحش يومين.
  static const int slots = 24;

  /// مساحة أرقام مستقلة لكل تذكير، عشان إلغاء واحد مايمسّش التاني ولا
  /// يمسّ تنبيهات الصلاة (٣٠٠) ولا الورد (٢٠٠٠) ولا الخطة (١٠٠٠).
  static const int salawatIdBase = 5000;
  static const int dhikrIdBase = 5300;

  static int idBase(String key) =>
      key == IntervalReminderStore.dhikrKey ? dhikrIdBase : salawatIdBase;

  /// معرّف القناة. القناة بتتعمل من الكوتلن بستريم المنبه وبتجاوز «عدم
  /// الإزعاج» (لو الإذن ممنوح)، فالمعرّف هنا لازم يطابق اللي هناك بالحرف.
  /// معرّف قناة المقطع: قناة لكل تسجيل، وصوتها الملف نفسه — عشان التسجيل
  /// يسمع والتليفون مقفول والشاشة مطفية، من غير أي اعتماد على فتح شاشة.
  /// (ده نفس اللي بيتعمل في الأذان: `prayer_adhan_<key>`.)
  static String clipChannelId(String clipId) => 'reminder_${clipId}_v1';

  static String clipChannelName(String title) => title;

  /// أول [count] موعد من [now] بفاصل [minutes].
  ///
  /// دالة نقية: مفيش إشعارات ولا تخزين، فبتتختبر لوحدها. أول موعد بعد
  /// الفاصل الكامل — مش دلوقتي — عشان مايطلعش تنبيه لحظة ما المستخدم يشغّله.
  static List<DateTime> plan({
    required DateTime now,
    required int minutes,
    int count = slots,
  }) {
    final step = minutes < IntervalReminder.minMinutes
        ? IntervalReminder.minMinutes
        : minutes;
    return List<DateTime>.generate(
      count,
      (i) => now.add(Duration(minutes: step * (i + 1))),
      growable: false,
    );
  }

  /// نص التذكير. دالة نقية عشان تتختبر من غير إشعارات.
  static ({String title, String body}) textFor(String key, int minutes) {
    final every = minutes == 60
        ? 'كل ساعة'
        : minutes == 120
            ? 'كل ساعتين'
            : 'كل ${_minutesWords(minutes)}';
    if (key == IntervalReminderStore.dhikrKey) {
      return (title: 'ذكر', body: 'وقت الذكر — $every');
    }
    return (
      title: 'الصلاة على النبي ﷺ',
      body: 'صلّ على النبي ﷺ — $every',
    );
  }

  static String _minutesWords(int m) {
    if (m % 60 == 0) return '${m ~/ 60} ساعة';
    return '$m دقيقة';
  }

  /// بيعيد جدولة التذكير كله من الأول. بيرجّع عدد المواعيد اللي اتحجزت.
  /// للاختبار: كام مرة اتعمل جدولة فعلًا (مش عدد المواعيد).
  @visibleForTesting
  static int debugApplyCount = 0;

  static Future<int> apply(String key, IntervalReminder r) async {
    debugApplyCount++;
    await cancel(key);
    if (!r.enabled) return 0;
    final t = textFor(key, r.minutes);
    final times = plan(now: Duration.zero == Duration.zero
        ? DateTime.now()
        : DateTime.now(), minutes: r.minutes);
    final base = idBase(key);
    // الدوران بيتحسب هنا وقت الجدولة، مش وقت العرض: كل موعد معروف مقدّمًا
    // المقطع اللي هيشتغل عليه وقناته.
    final clips = await ReminderAudio.forRole(
        key == IntervalReminderStore.dhikrKey ? 'dhikr' : 'salawat');
    var n = 0;
    var last = await ReminderAudio.lastPlayed(
        key == IntervalReminderStore.dhikrKey ? 'dhikr' : 'salawat');
    for (var i = 0; i < times.length; i++) {
      if (clips.isEmpty) break;
      final clip = ReminderAudio.nextAfter(clips, last);
      last = clip.id;
      await NotificationService.scheduleIntervalReminder(
        id: base + i,
        title: t.title,
        body: clip.title,
        at: times[i],
        channelId: clipChannelId(clip.id),
        channelName: clipChannelName(clip.title),
        soundRaw: clip.rawSound,
        key: key,
        clipId: clip.id,
        fullScreen: true,
      );
      n++;
    }
    if (clips.isNotEmpty) {
      await ReminderAudio.rememberLastPlayed(
          key == IntervalReminderStore.dhikrKey ? 'dhikr' : 'salawat', last!);
    }
    return n;
  }

  static Future<void> cancel(String key) =>
      NotificationService.cancelIntervalReminders(
          base: idBase(key), slots: slots);
}
