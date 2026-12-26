import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// حالة الجهاز اللي بتقرر لو التنبيه هيوصل ولا لأ.
///
/// كل حاجة هنا بتتقرا من النظام نفسه، مش من إعدادات التطبيق: التطبيق ممكن
/// يفتكر إن التنبيهات شغالة والنظام يكون قافلها.
class DeviceState {
  DeviceState._();

  static const MethodChannel _channel = MethodChannel('com.khatma.pro/device');

  /// للاختبارات: بديل للقناة.
  @visibleForTesting
  static Future<Map<String, dynamic>?> Function()? debugSnapshot;

  /// {notificationsAllowed, exactAlarmsAllowed, batteryOptimized, appNotificationsBlocked}
  /// أي فشل بيرجع خريطة فاضية — الشاشة بتقول «مش معروف» بدل ما تكدب.
  static Future<Map<String, dynamic>> snapshot() async {
    try {
      final raw = await (debugSnapshot?.call() ??
          _channel.invokeMapMethod<String, dynamic>('snapshot'));
      return raw ?? <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  /// للاختبارات: بديل للقناة.
  @visibleForTesting
  static Future<String> Function()? debugLockWidgetSupport;

  /// إيه اللي الجهاز ده بيدعمه فعلًا لودجت شاشة القفل؟
  /// "native" (أندرويد ١٦ QPR2+ على بيكسل/AOSP)، "goodlock" (سامسونج عبر
  /// Good Lock → LockStar)، أو "none" (شاومي، وأي أندرويد ١٤ أو أقل).
  /// أي فشل = "none" عشان منوعدش بحاجة مش هتظهر.
  static Future<String> lockWidgetSupport() async {
    try {
      return await (debugLockWidgetSupport?.call() ??
          _channel.invokeMethod<String>('lockWidgetSupport')) ??
          'none';
    } catch (_) {
      return 'none';
    }
  }

  /// بتنشئ قنوات تذكير الصلاة على النبي والذكر بستريم المنبه وتجاوز
  /// «عدم الإزعاج» (لو الإذن ممنوح). بترجّع هل الإذن ممنوح.
  static Future<bool> ensureAlarmChannels() async {
    try {
      return (await _channel.invokeMethod<bool>('ensureAlarmChannels')) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> alarmPolicyGranted() async {
    try {
      return (await _channel.invokeMethod<bool>('alarmPolicyGranted')) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// شاشة النظام اللي المستخدم بيدّي منها إذن تجاوز «عدم الإزعاج».
  static Future<void> openAlarmPolicySettings() async {
    try {
      await _channel.invokeMethod<void>('openAlarmPolicySettings');
    } catch (_) {}
  }

  /// إعدادات «العرض فوق التطبيقات» — بيخلّي شاشة الأذان تفتح فوق أي تطبيق.
  static Future<void> openOverlaySettings() async {
    try {
      await _channel.invokeMethod<void>('openOverlaySettings');
    } catch (_) {}
  }

  static Future<void> openNotificationSettings() async {
    try {
      await _channel.invokeMethod<void>('openNotificationSettings');
    } catch (_) {}
  }

  static Future<void> openExactAlarmSettings() async {
    try {
      await _channel.invokeMethod<void>('openExactAlarmSettings');
    } catch (_) {}
  }

  static Future<void> openAdhanChannelSettings() async {
    try {
      await _channel.invokeMethod<void>('openAdhanChannelSettings');
    } catch (_) {}
  }

  static Future<void> openFullScreenIntentSettings() async {
    try {
      await _channel.invokeMethod<void>('openFullScreenIntentSettings');
    } catch (_) {}
  }

  /// شاشة «عدم الإزعاج» في النظام. مفيش صلاحية بتتطلب منها — المستخدم
  /// بيظبط المنبهات المسموحة بنفسه، وإحنا بنقرا الحالة بعد ما يرجع.
  static Future<void> openDoNotDisturbSettings() async {
    try {
      await _channel.invokeMethod<void>('openDoNotDisturbSettings');
    } catch (_) {}
  }

  static Future<void> openBatterySettings() async {
    try {
      await _channel.invokeMethod<void>('openBatterySettings');
    } catch (_) {}
  }
}
