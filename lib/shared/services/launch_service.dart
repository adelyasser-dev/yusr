import 'package:flutter/services.dart';


/// اللي وصل مع فتح التطبيق من إشعار الأذان.
class NativeAlarmLaunch {
  /// الـpayload اللي شاشة الأذان بتفهمه، أو null لو الإشعار مابعتش واحد.
  final String? payload;

  /// مفاتيح الـextras اللي وصلت للـactivity — للتشخيص.
  final String extras;

  /// التطبيق اتفتح من مسار «فوق التطبيقات» بتاع الخدمة.
  final bool overlay;

  const NativeAlarmLaunch({
    this.payload,
    this.extras = '',
    this.overlay = false,
  });
}

/// إجراء جاي من الودجت على الشاشة الرئيسية.
///
/// `read` يفتح المصحف على آخر صفحة، و`add` يفتح تسجيل الورد.
class LaunchAction {
  final String action;
  final int? page;

  const LaunchAction(this.action, {this.page});

  bool get isRead => action == 'read';
  bool get isAdd => action == 'add';
}

/// قناة صغيرة بين الودجت والتطبيق: بتقول للتطبيق يفتح فين.
///
/// كل حاجة هنا صامتة: لو القناة مش موجودة (ويب، أو اختبار) بترجع null،
/// ومفيش أي حاجة بتوقف بدء التطبيق.
class LaunchService {
  static const MethodChannel _channel = MethodChannel('com.khatma.pro/launch');

  /// الفتحة دي جاية من إشعار أذان؟ بتتقرا مرة واحدة عند بدء التطبيق.
  /// بتفرق في حاجة واحدة: شيت «متابعة القراءة» مايتفتحش فوق شاشة الأذان.
  static bool launchedFromAlarm = false;

  /// الإجراء اللي فتح التطبيق من الودجت، أو null لو فتح من الأيقونة.
  static Future<LaunchAction?> takeInitial() async {
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>('getLaunchAction');
      return _parse(raw);
    } catch (_) {
      return null;
    }
  }

  /// تنبيه أذان فتح التطبيق من الإشعار (شاشة كاملة أو دوسة عليه).
  ///
  /// الإشعار ده بيتعمل في الكوتلن، وكان من غير payload — فالشاشة الكاملة
  /// كانت بتفتح التطبيق على الرئيسية. بقى معاه نفس الـpayload اللي
  /// `PrayerAlarm.parse` بيفهمه، وبيتقرا من هنا.
  static Future<NativeAlarmLaunch?> takeInitialAlarm() async {
    try {
      final raw =
          await _channel.invokeMethod<Map<Object?, Object?>>('getLaunchAlarm');
      final payload = raw?['payload'];
      final launch = NativeAlarmLaunch(
        payload: payload is String && payload.isNotEmpty ? payload : null,
        extras: '${raw?['extras'] ?? ''}',
        overlay: raw?['overlay'] == true,
      );
      if (launch.payload != null) launchedFromAlarm = true;
      return launch;
    } catch (_) {
      return null;
    }
  }

  /// إجراء جاي والتطبيق شغّال بالفعل (الودجت اتضغط والتطبيق في الخلفية).
  /// [onAlarm] بتتنادى لو أذان جديد وصل والتطبيق مفتوح.
  static void listen(void Function(LaunchAction) onAction,
      {void Function(String payload)? onAlarm}) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'launchAlarm') {
        final payload = call.arguments;
        if (payload is String && payload.isNotEmpty) {
          launchedFromAlarm = true;
          onAlarm?.call(payload);
        }
        return null;
      }
      if (call.method != 'launchAction') return null;
      final action = _parse(call.arguments as Map<Object?, Object?>?);
      if (action != null) onAction(action);
      return null;
    });
  }

  static LaunchAction? _parse(Map<Object?, Object?>? raw) {
    if (raw == null) return null;
    final action = raw['action'];
    if (action is! String) return null;
    if (action != 'read' && action != 'add') return null;
    final page = raw['page'];
    return LaunchAction(
      action,
      page: page is int && page > 0 ? page.clamp(1, 604) : null,
    );
  }
}
