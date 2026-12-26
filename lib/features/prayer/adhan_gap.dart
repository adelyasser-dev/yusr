import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/services/device_state.dart';
import '../../shared/services/notification_service.dart';

/// إيه اللي ناقص عشان الأذان يوصل فعلًا؟
///
/// **مفيش شاشة أذونات ولا جدول نسخ في الواجهة.** الفحص ده بيحدد الحاجة
/// الواحدة اللي **بتمنع** الأذان، والواجهة بتوري سطر واحد وقت ما تبقى
/// الصلاة والتنبيهات مفعّلة. لو كل حاجة ممنوحة، مفيش أي حاجة بتظهر.
///
/// الفحص نفسه بيتعامل مع النسخ تلقائي: على نسخة مالهاش الإذن أصلًا
/// (أقل من ٣٣ للإشعارات، أقل من ٣١ للمنبهات الدقيقة) القيمة بترجع «ممنوح»
/// من الكوتلن، فالسطر مابيظهرش عليها — ومفيش صف بيوعد بحاجة مش موجودة.
enum AdhanGap {
  /// مفيش حاجة ناقصة: مفيش أي كلام للمستخدم.
  none,

  /// إشعارات التطبيق مقفولة (أندرويد ١٣+). من غيرها الأذان مابيوصلش خالص.
  notifications,

  /// المنبهات الدقيقة مرفوضة (أندرويد ١٢+). الأذان بيوصل، بس ممكن يتأخر.
  exactAlarms,

  /// «العرض فوق التطبيقات» مش ممنوح (أندرويد ٦+). الأذان بيشتغل، بس الشاشة
  /// بتفتح كاملة لما التليفون مقفول بس.
  overlay,
}

class AdhanGapCheck {
  /// الحاجة الواحدة اللي بتمنع الأذان، أو [AdhanGap.none].
  static Future<AdhanGap> current() async {
    Map<String, dynamic> snap;
    try {
      snap = await DeviceState.snapshot();
    } catch (_) {
      return AdhanGap.none;
    }
    // الإشعارات الأول: من غيرها مفيش تنبيه ولا شاشة ولا صوت.
    if (snap['notificationsAllowed'] == false) return AdhanGap.notifications;
    if (snap['exactAlarmsAllowed'] == false) return AdhanGap.exactAlarms;
    if (snap['overlayAllowed'] == false) return AdhanGap.overlay;
    return AdhanGap.none;
  }
}

/// سطر واحد، بالعربي، بيقول الحاجة الناقصة الواحدة وبيودّي مكانها.
class AdhanGapLine extends StatefulWidget {
  const AdhanGapLine({super.key});

  @override
  State<AdhanGapLine> createState() => _AdhanGapLineState();
}

class _AdhanGapLineState extends State<AdhanGapLine> {
  AdhanGap _gap = AdhanGap.none;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final g = await AdhanGapCheck.current();
    if (!mounted) return;
    setState(() {
      _gap = g;
      _loaded = true;
    });
  }

  Future<void> _fix() async {
    if (_gap == AdhanGap.notifications) {
      final granted = await NotificationService.requestNotificationsOnly();
      if (!granted) {
        await DeviceState.openNotificationSettings();
      }
    } else if (_gap == AdhanGap.exactAlarms) {
      await NotificationService.requestExactAlarmsOnly();
    } else if (_gap == AdhanGap.overlay) {
      await DeviceState.openOverlaySettings();
    }
    await _check();
  }

  @override
  Widget build(BuildContext context) {
    // مفيش حاجة ناقصة؟ مفيش أي حاجة بتتعرض.
    if (!_loaded || _gap == AdhanGap.none) return const SizedBox.shrink();

    final (text, button) = switch (_gap) {
      AdhanGap.notifications => (
          'الإشعارات مقفولة للتطبيق — من غيرها الأذان مش هيوصلك.',
          'افتح الإعدادات'
        ),
      AdhanGap.exactAlarms => (
          'المنبهات الدقيقة مرفوضة — الأذان ممكن يتأخر شوية.',
          'اسمح'
        ),
      AdhanGap.overlay => (
          'من غير إذن «العرض فوق التطبيقات» الشاشة بتفتح كاملة والتليفون '
              'مقفول بس.',
          'اسمح'
        ),
      AdhanGap.none => ('', ''),
    };

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: AppColors.warning.withOpacity(0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.warning.withOpacity(0.35)),
      ),
      child: Row(children: [
        Icon(Icons.info_outline, size: 15, color: AppColors.warning),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text,
              style: AppTextStyles.caption.copyWith(fontSize: 11, height: 1.5)),
        ),
        TextButton(
          onPressed: _fix,
          child: Text(button,
              style: TextStyle(color: AppColors.gold, fontSize: 11.5)),
        ),
      ]),
    );
  }
}
