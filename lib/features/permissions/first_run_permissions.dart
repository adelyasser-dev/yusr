import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_icons.dart';
import '../../shared/services/device_state.dart';
import '../../shared/services/notification_service.dart';
import '../tasmee/recorder.dart';

/// حالة الإذن في اللحظة الحالية — بتتقرا من النظام، مش من إعدادات التطبيق.
enum PermissionState {
  /// النظام سامح فعلًا.
  granted,

  /// محتاج إذن من المستخدم.
  missing,

  /// النسخة دي من أندرويد مابتطلبش الإذن ده أصلاً.
  notApplicable,

  /// مش عارفين نقرا الحالة (قناة النظام ماردّتش).
  unknown,
}

/// خطوة واحدة في شاشة الأذونات.
class PermissionStep {
  final String title;
  final String why;

  /// اللي بيحصل لو المستخدم قال «مش دلوقتي».
  final String without;

  /// نص الزرار اللي بيفتح إعدادات النظام.
  final String actionLabel;

  const PermissionStep({
    required this.title,
    required this.why,
    required this.without,
    required this.actionLabel,
  });
}

/// شاشة الأذونات: كل إذن في خطوة لوحده، بسبب مكتوب بالكلام العادي، وبزرار
/// واحد بيفتح شاشة النظام الصح.
///
/// القاعدة: بنقرا الحالة الحقيقية من النظام قبل ما نعرض. اللي متفعّل بيقول
/// «متفعّل» ومفيش قدامه زرار سماح، واللي مش موجود على النسخة دي بيقول كده
/// بدل ما يزنّ على المستخدم. «مش دلوقتي» في كل خطوة، والاختيار بيتحفظ فمفيش
/// تنبيه متكرر.
class FirstRunPermissions extends StatefulWidget {
  final VoidCallback onDone;

  /// للرندر والتستات بس: نبدأ من خطوة معيّنة.
  final int initialStep;

  const FirstRunPermissions({
    super.key,
    required this.onDone,
    this.initialStep = 0,
  });

  static const String prefsKey = 'permissions_intro_done';

  /// للاختبارات: بديل لقراءة إذن الموقع (البلجن مش شغّال في التست).
  @visibleForTesting
  static Future<LocationPermission> Function()? debugLocation;

  static const List<PermissionStep> steps = [
    PermissionStep(
      title: 'الموقع',
      why: 'من مكانك بنحسب مواقيت الصلاة على التليفون. الموقع بيتقرا على '
          'الجهاز ومش بيتبعت لأي حد.',
      without: 'من غير الموقع مفيش مواقيت ولا أذان — التطبيق بيفضل شغّال '
          'بالمصحف والأذكار.',
      actionLabel: 'اسمح بالموقع',
    ),
    PermissionStep(
      title: 'الإشعارات',
      why: 'دي الطريق الوحيد اللي بيوصلك منه تنبيه الصلاة، سواء صوت أو شاشة.',
      without: 'من غيرها مفيش تنبيه خالص: لا أذان ولا شاشة.',
      actionLabel: 'اسمح بالإشعارات',
    ),
    PermissionStep(
      title: 'شاشة الأذان الكاملة',
      why: 'عشان شاشة الأذان تفتح لوحدها فوق شاشة القفل والتليفون مطفي.',
      without: 'من غيرها التنبيه بيوصل عادي في الشريط، الشاشة بس مابتتفتحش.',
      actionLabel: 'اسمح بالشاشة الكاملة',
    ),
    PermissionStep(
      title: 'التنبيه في وقته بالظبط',
      why: 'عشان التنبيه مييجيش متأخر والتليفون موفّر بطارية.',
      without: 'من غيرها النظام ممكن يأخّر التنبيه دقايق.',
      actionLabel: 'اسمح بالتنبيه المضبوط',
    ),
    PermissionStep(
      title: 'عدم الإزعاج',
      why: 'لو بتشغّل «عدم الإزعاج»، خلّي المنبهات مسموحة جواه عشان الأذان '
          'يعدّي وقتها.',
      without: 'لو المنبهات مش مسموحة في عدم الإزعاج، الصوت والشاشة '
          'بيتقفلوا وقت التنبيه.',
      actionLabel: 'افتح إعدادات عدم الإزعاج',
    ),
    PermissionStep(
      title: 'البطارية',
      why: 'استثني يَسِر من توفير البطارية عشان النظام مايوقفوش في الخلفية.',
      without: 'من غيرها شاومي وأوبو وسامسونج بيوقفوا التنبيه بعد فترة.',
      actionLabel: 'افتح إعدادات البطارية',
    ),
    PermissionStep(
      title: 'العرض فوق التطبيقات الأخرى',
      why: 'عشان شاشة الأذان تفتح فوق أي تطبيق إنت فاتحه وقت الصلاة، مش مجرد '
          'تنبيه في الشريط.',
      without: 'من غيرها الأذان بيشتغل عادي، والشاشة بتفتح كاملة بس لما '
          'التليفون مقفول.',
      actionLabel: 'اسمح بالعرض فوق التطبيقات',
    ),
    PermissionStep(
      title: 'النوافذ المنبثقة من الخلفية',
      why: 'ريلمي وشاومي وأوبو عندهم مفتاح تاني جنب إذن العرض، من غيره '
          'الشاشة مابتظهرش والتطبيق مفتوح.',
      without: 'من غيرها الشاشة بتظهر بس والتليفون مقفول.',
      actionLabel: 'افتح إعدادات النوافذ المنبثقة',
    ),
    PermissionStep(
      title: 'الميكروفون',
      why: 'التسميع بيسجّل تلاوتك عشان تسمعها وتعلّم غلطك. التسجيل بيتخزن على '
          'جهازك بس ومش بيترفع لأي مكان.',
      without: 'من غير الإذن مفيش تسجيل — لكن العلامات ودفتر الأخطاء والتقارير '
          'شغالين عادي.',
      actionLabel: 'اسمح بالميكروفون',
    ),
  ];

  /// هل الشاشة دي ات عرضت قبل كده؟
  static Future<bool> wasShown() async {
    try {
      final p = await SharedPreferences.getInstance();
      return p.getBool(prefsKey) ?? false;
    } catch (_) {
      return true;
    }
  }

  static Future<void> markShown() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(prefsKey, true);
    } catch (_) {}
  }

  @override
  State<FirstRunPermissions> createState() => _FirstRunPermissionsState();
}

class _FirstRunPermissionsState extends State<FirstRunPermissions>
    with WidgetsBindingObserver {
  late int _step = widget.initialStep;

  /// الخطوات اللي النسخة دي بتحتاجها فعلًا. أي خطوة مش موجودة على النسخة
  /// (شاشة كاملة قبل ٣٤، منبهات دقيقة قبل ٣١، عدم إزعاج قبل ٢٣) بتتشال من
  /// الرحمة خالص — المستخدم مايشوفش كلام عن نسخ أندرويد.
  List<int> _visible = const [];

  void _rebuildVisible() {
    final v = <int>[];
    for (var i = 0; i < _count; i++) {
      if (stateOf(i) != PermissionState.notApplicable) v.add(i);
    }
    _visible = v.isEmpty ? List<int>.generate(_count, (i) => i) : v;
  }
  Map<String, dynamic> _snap = const {};
  LocationPermission _loc = LocationPermission.denied;
  bool _loaded = false;

  int get _count => FirstRunPermissions.steps.length;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // رجع من إعدادات النظام: بنقرا الحالة تاني بدل ما نفترض إنه سمح.
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final snap = await DeviceState.snapshot();
    var loc = LocationPermission.denied;
    try {
      loc = await (FirstRunPermissions.debugLocation?.call() ??
            Geolocator.checkPermission());
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _snap = snap;
      _loc = loc;
      _loaded = true;
      _rebuildVisible();
      if (!_visible.contains(_step)) _step = _visible.first;
    });
  }

  int get _sdk => _snap['sdkInt'] is int ? _snap['sdkInt'] as int : 0;

  /// حالة الخطوة دلوقتي — من النظام.
  PermissionState stateOf(int step) {
    if (!_loaded) return PermissionState.unknown;
    switch (step) {
      case 0:
        if (_loc == LocationPermission.always ||
            _loc == LocationPermission.whileInUse) {
          return PermissionState.granted;
        }
        return PermissionState.missing;
      case 1:
        // تحت أندرويد ١٣ الإشعارات بتتوهب مع التركيب.
        if (_sdk > 0 && _sdk < 33) return PermissionState.granted;
        final allowed = _snap['notificationsAllowed'];
        if (allowed is! bool) return PermissionState.unknown;
        return allowed ? PermissionState.granted : PermissionState.missing;
      case 2:
        if (_sdk > 0 && _sdk < 34) return PermissionState.notApplicable;
        final v = _snap['fullScreenAllowed'];
        if (v is! bool) return PermissionState.unknown;
        return v ? PermissionState.granted : PermissionState.missing;
      case 3:
        if (_sdk > 0 && _sdk < 31) return PermissionState.notApplicable;
        final v = _snap['exactAlarmsAllowed'];
        if (v is! bool) return PermissionState.unknown;
        return v ? PermissionState.granted : PermissionState.missing;
      case 4:
        if (_sdk > 0 && _sdk < 23) return PermissionState.notApplicable;
        final filter = _snap['interruptionFilter'];
        if (filter is! int) return PermissionState.unknown;
        // ٠ = كل التنبيهات بتعدّي (مفيش عدم إزعاج).
        return filter == 0 ? PermissionState.granted : PermissionState.missing;
      case 5:
        final optimized = _snap['batteryOptimized'];
        if (optimized is! bool) return PermissionState.unknown;
        return optimized ? PermissionState.missing : PermissionState.granted;
      case 6:
        // «العرض فوق التطبيقات»: موجود من أندرويد ٦.
        if (_sdk > 0 && _sdk < 23) return PermissionState.notApplicable;
        final v = _snap['overlayAllowed'];
        if (v is! bool) return PermissionState.unknown;
        return v ? PermissionState.granted : PermissionState.missing;
      case 7:
        // مفتاح النوافذ المنبثقة بتاع المصنّع: بيظهر بس على الأجهزة اللي
        // عندها المفتاح ده. غيره بيتشال من الرحمة زي أي خطوة مش موجودة.
        final m = (_snap['manufacturer'] is String)
            ? (_snap['manufacturer'] as String)
            : '';
        const oems = ['realme', 'oppo', 'xiaomi', 'redmi', 'poco', 'vivo', 'iqoo'];
        if (!oems.any(m.contains)) return PermissionState.notApplicable;
        final v = _snap['overlayAllowed'];
        // على الأجهزة دي الإذن العام هو نفس المفتاح: لو ممنوح يبقى تمام.
        return v == true ? PermissionState.granted : PermissionState.missing;
      default:
        // الميكروفون: بنسأل النظام مباشرة من قناة التسميع.
        final mic = _snap['micAllowed'];
        if (mic is! bool) return PermissionState.unknown;
        return mic ? PermissionState.granted : PermissionState.missing;
    }
  }

  Future<void> _openSettings(int step) async {
    switch (step) {
      case 0:
        try {
          var perm = await Geolocator.checkPermission();
          if (perm == LocationPermission.denied) {
            perm = await Geolocator.requestPermission();
          }
          if (perm == LocationPermission.deniedForever) {
            await Geolocator.openAppSettings();
          }
        } catch (_) {}
      case 1:
        await NotificationService.requestNotificationsOnly();
      case 2:
        await DeviceState.openFullScreenIntentSettings();
      case 3:
        await NotificationService.requestExactAlarmsOnly();
      case 4:
        await DeviceState.openDoNotDisturbSettings();
      case 5:
        await DeviceState.openBatterySettings();
      case 6:
        await DeviceState.openOverlaySettings();
      case 7:
        // نفس شاشة العرض: على الأجهزة دي المفتاحين متجاورين.
        await DeviceState.openOverlaySettings();
      default:
        // الميكروفون: طلب إذن حقيقي من النظام.
        await TasmeeRecorder.requestPermission();
    }
    await _refresh();
  }

  Future<void> _finish() async {
    await FirstRunPermissions.markShown();
    widget.onDone();
  }

  void _next() {
    final at = _visible.indexOf(_step);
    if (at < 0 || at >= _visible.length - 1) {
      _finish();
      return;
    }
    setState(() => _step = _visible[at + 1]);
  }

  @override
  Widget build(BuildContext context) {
    final step = FirstRunPermissions.steps[_step];
    final state = stateOf(_step);
    final needsAction = state == PermissionState.missing ||
        state == PermissionState.unknown;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  for (var i = 0; i < (_visible.isEmpty ? _count : _visible.length); i++)
                    Container(
                      width: 22,
                      height: 3,
                      margin: const EdgeInsets.only(left: 4),
                      decoration: BoxDecoration(
                        color:
                            i <= (_visible.isEmpty ? _step : _visible.indexOf(_step))
                                ? AppColors.gold
                                : AppColors.borderLight,
                        borderRadius: BorderRadius.circular(100),
                      ),
                    ),
                  const Spacer(),
                  TextButton(
                    onPressed: _finish,
                    child: Text('تخطّي',
                        style: TextStyle(
                            fontSize: 13, color: AppColors.textMuted)),
                  ),
                ],
              ),
              const Spacer(flex: 2),
              SizedBox(
                width: 62,
                height: 62,
                child: Center(
                  child: AppIcon(_iconFor(_step),
                      size: 42, color: AppColors.gold),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                step.title,
                textAlign: TextAlign.center,
                style: AppTextStyles.body.copyWith(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  height: 1.5,
                  color: AppColors.gold,
                ),
              ),
              const SizedBox(height: 10),
              _statusChip(state),
              const SizedBox(height: 14),
              Text(
                step.why,
                textAlign: TextAlign.center,
                style: AppTextStyles.body.copyWith(height: 1.8),
              ),
              const SizedBox(height: 10),
              Text(
                step.without,
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMuted.copyWith(height: 1.7),
              ),
              const Spacer(flex: 3),
              if (needsAction)
                SizedBox(
                  height: 54,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.gold,
                      foregroundColor: AppColors.isDark
                          ? AppColors.mushafChrome
                          : const Color(0xFF1B1A16),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: () async {
                      await _openSettings(_step);
                    },
                    child: Text(step.actionLabel,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                ),
              if (needsAction) const SizedBox(height: 8),
              SizedBox(
                height: 48,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(
                        color: AppColors.border.withValues(alpha: 0.9)),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: _next,
                  child: Text(
                    (_visible.isEmpty
                            ? _step >= _count - 1
                            : _visible.indexOf(_step) >= _visible.length - 1)
                        ? 'خلصنا'
                        : 'اللي بعده',
                    style: TextStyle(fontSize: 15, color: AppColors.textMuted),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: _next,
                child: Text('مش دلوقتي',
                    style: TextStyle(fontSize: 13, color: AppColors.textMuted)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusChip(PermissionState state) {
    final (label, color, icon) = switch (state) {
      PermissionState.granted => (
          'متفعّل',
          AppColors.success,
          Icons.check_circle,
        ),
      PermissionState.notApplicable => (
          'مش محتاجها على النسخة دي من أندرويد',
          AppColors.textMuted,
          Icons.info_outline,
        ),
      PermissionState.unknown => (
          'مش عارفين نقرا الحالة',
          AppColors.textMuted,
          Icons.help_outline,
        ),
      PermissionState.missing => (
          'محتاج إذن منك',
          AppColors.warning,
          Icons.lock_outline,
        ),
    };
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(100),
          border: Border.all(color: color.withValues(alpha: 0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  AppIcons _iconFor(int step) => switch (step) {
        0 => AppIcons.position,
        1 => AppIcons.bell,
        2 => AppIcons.smartphone,
        3 => AppIcons.timer,
        4 => AppIcons.moon,
        _ => AppIcons.zap,
      };
}
