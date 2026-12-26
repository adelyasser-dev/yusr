import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_icons.dart';
import '../../shared/services/device_state.dart';
import '../../shared/services/notification_service.dart';

/// سطر واحد بيقول الحاجة الواحدة اللي ناقصة عشان تنبيه الصلاة يشتغل.
///
/// واحدة بس، والأهم الأول — مش لوحة حالة. أول ما تتصلّح، اللي بعدها بيبان.
class PrayerAlertLine extends StatefulWidget {
  /// للرندر: بنثبّت حالة الإشعارات بدل ما نسأل البلاجن.
  @visibleForTesting
  static bool? debugNotificationsOn;

  /// بيتنده وقت ما الحالة تتغيّر (اتصلحت أو ظهر غيرها).
  final ValueChanged<bool>? onChanged;

  const PrayerAlertLine({super.key, this.onChanged});

  @override
  State<PrayerAlertLine> createState() => _PrayerAlertLineState();
}

class _PrayerAlertLineState extends State<PrayerAlertLine>
    with WidgetsBindingObserver {
  ({String text, String action, Future<void> Function() run})? _issue;
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// كل ما يرجع من إعدادات التليفون، بنسأل تاني — السطر بيختفي لوحده.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    final dev = await DeviceState.snapshot();
    final notificationsOn = PrayerAlertLine.debugNotificationsOn ??
        await NotificationService.notificationsAllowed();
    final sdk = dev['sdkInt'] is int ? dev['sdkInt'] as int : 0;

    ({String text, String action, Future<void> Function() run})? issue;

    if (!notificationsOn) {
      issue = (
        text: 'الإشعارات مقفولة — مش هيوصلك تنبيه صلاة',
        action: 'افتح الإعدادات',
        run: DeviceState.openNotificationSettings,
      );
    } else if (dev['adhanChannelMuted'] == true) {
      issue = (
        text: 'صوت الأذان مكتوم من إعدادات التليفون — التنبيه بيوصل من غير صوت',
        action: 'شغّل الصوت',
        run: DeviceState.openAdhanChannelSettings,
      );
    } else if (sdk >= 31 && dev['exactAlarmsAllowed'] == false) {
      issue = (
        text: 'التنبيه ممكن يتأخر — التليفون مش سامح بتنبيه مضبوط',
        action: 'اسمح',
        run: DeviceState.openExactAlarmSettings,
      );
    } else if (sdk >= 34 && dev['fullScreenAllowed'] == false) {
      issue = (
        text: 'شاشة الأذان مش هتفتح لوحدها — التنبيه هيوصلك عادي',
        action: 'اسمح',
        run: DeviceState.openFullScreenIntentSettings,
      );
    } else if (sdk >= 23 && dev['batteryOptimized'] == true) {
      issue = (
        text: 'النظام ممكن يأخر التنبيه — استثني يَسِر من توفير البطارية',
        action: 'افتح',
        run: DeviceState.openBatterySettings,
      );
    }

    if (!mounted) return;
    setState(() {
      _issue = issue;
      _checked = true;
    });
    widget.onChanged?.call(issue != null);
  }

  @override
  Widget build(BuildContext context) {
    final issue = _issue;
    if (!_checked || issue == null) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: Row(
        children: [
          AppIcon(AppIcons.alertTriangle, size: 15, color: AppColors.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text(issue.text,
                style: AppTextStyles.caption.copyWith(
                    fontSize: 11, height: 1.6, color: AppColors.textPrimary)),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: issue.run,
            child: Text(issue.action,
                style: TextStyle(fontSize: 12, color: AppColors.gold)),
          ),
        ],
      ),
    );
  }
}
