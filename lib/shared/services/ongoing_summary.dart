import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/arabic_numbers.dart';
import '../../core/utils/hijri.dart';
import '../../features/prayer/prayer_clock.dart';
import '../../features/prayer/prayer_service.dart';
import '../../features/reading/app_state.dart';
import 'notification_service.dart';

/// «ملخص على شاشة القفل»: تنبيه ثابت (ongoing) فيه التاريخ الهجري، ورد
/// النهاردة، والصلاة الجاية.
///
/// ليه ده مش ودجت؟ لأن أندرويد مابيسمحش لتطبيق عادي يرسم ودجت على شاشة
/// القفل غير في النسخ اللي فيها ودجت شاشة قفل (أندرويد ١٦ QPR2+ وبعض
/// الشركات). التنبيه الثابت بيبان على شاشة القفل في أي تليفون، فأول حاجة
/// بنبنيها هي دي.
///
/// الحد الصريح: المحتوى بيتحدّث لما التطبيق يشتغل (فتح/رجوع). من غير خدمة
/// في الخلفية مفيش تحديث لحظي، فبنكتب «الصلاة الجاية» من آخر تحديث.
class OngoingSummary {
  OngoingSummary._();

  static const String prefKey = 'ongoing_summary_enabled';

  static Future<bool> isEnabled() async {
    try {
      final p = await SharedPreferences.getInstance();
      return p.getBool(prefKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setEnabled(bool value, {AppState? state}) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(prefKey, value);
    } catch (_) {}
    if (!value) {
      await NotificationService.cancelOngoingSummary();
      return;
    }
    if (state != null) await refresh(state);
  }

  /// النص اللي بيتعرض — دالة نقية عشان تتختبر من غير قنوات النظام.
  static ({
    String title,
    String body,
    String bigText,
    String prayerLine,
    String wirdLine,
  }) compose({
    required DateTime now,
    required HijriDate? hijri,
    required int wirdDone,
    required int wirdTarget,
    required ({String name, DateTime at})? nextPrayer,
    required bool use24,
  }) {
    final title = hijri == null ? 'يَسِر' : hijri.label;

    final wirdLine = wirdTarget <= 0
        ? 'مفيش خطة قراءة مفتوحة'
        : 'وردك النهاردة: ${arNum(wirdDone)} من ${arNum(wirdTarget)} صفحة';

    final prayerLine = nextPrayer == null
        ? 'خلصت صلوات النهاردة'
        : 'الصلاة الجاية: ${nextPrayer.name} '
            '${formatPrayerClock(nextPrayer.at, use24: use24)}';

    final body = '$prayerLine · $wirdLine';
    final bigText = '$title\n$prayerLine\n$wirdLine';
    return (
      title: title,
      body: body,
      bigText: bigText,
      prayerLine: prayerLine,
      wirdLine: wirdLine,
    );
  }

  /// بيحدّث التنبيه لو المستخدم شغّله. بيتندَه بعد كل تغيير في الأرقام.
  static Future<void> refresh(AppState state) async {
    if (!await isEnabled()) return;
    try {
      final now = DateTime.now();
      final today = await PrayerService.todayTimes(now: now);
      final next = today?.times.nextAfter(now);
      final use24 = today?.use24 ?? false;
      final c = compose(
        now: now,
        hijri: toHijri(now),
        wirdDone: state.todayKhatmaPages,
        wirdTarget: state.dailyTarget,
        nextPrayer: next,
        use24: use24,
      );
      await NotificationService.showOngoingSummary(
        title: c.title,
        body: c.body,
        bigText: c.bigText,
      );
    } catch (_) {
      // صامت: الملخص معلومة إضافية، مش أساس التنبيه.
    }
  }
}
