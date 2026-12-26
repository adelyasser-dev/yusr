import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_icons.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../shared/services/prayer_alarm.dart';
import '../../shared/services/prayer_widget_service.dart';
import '../adhkar/adhkar_models.dart';
import '../adhkar/adhkar_screen.dart';
import '../adhkar/adhkar_service.dart';
import '../qibla/qibla_screen.dart';
import '../sky/sky_scene.dart';
import 'prayer_service.dart';

/// الشاشة اللي بتفتح وقت الأذان: سما الصلاة دي نفسها بحساب مكان الشمس
/// الحقيقي، وفوقها اسم الصلاة ووقتها، وزرار واحد يوقف الأذان.
///
/// تحت الزرار الكبير فيه تلات خطوات تالية من غير ما يفك القفل: يسجّل إنه
/// صلّى، أو يفتح أذكار بعد الصلاة، أو القبلة. الخطوات دي صغيرة عن قصد —
/// حد صاحي الساعة ٤ الفجر محتاج زرار واحد واضح، مش قايمة اختيارات.
class PrayerAlarmScreen extends StatefulWidget {
  final PrayerAlarm alarm;

  /// بيوقف الأذان ويقفل الشاشة.
  final VoidCallback onStop;

  /// بيأجّل ١٠ دقايق ويقفل الشاشة.
  final VoidCallback onSnooze;

  const PrayerAlarmScreen({
    super.key,
    required this.alarm,
    required this.onStop,
    required this.onSnooze,
  });

  @override
  State<PrayerAlarmScreen> createState() => _PrayerAlarmScreenState();
}

class _PrayerAlarmScreenState extends State<PrayerAlarmScreen> {
  double? _lat;
  double? _lng;
  bool _marked = false;

  @override
  void initState() {
    super.initState();
    _loadLocation();
  }

  Future<void> _loadLocation() async {
    final today = await PrayerService.todayTimes();
    if (!mounted || today == null) return;
    setState(() {
      _lat = today.lat;
      _lng = today.lng;
    });
  }

  int get _prayerIndex => PrayerWidgetService.prayerNames
      .indexWhere((n) => n == widget.alarm.name);

  /// يسجّل الصلاة من غير ما يفتح التطبيق كله.
  Future<void> _markPrayed() async {
    final i = _prayerIndex;
    if (i >= 0 && !_marked) {
      final done = await PrayerWidgetService.prayedToday();
      if (!done.contains(i)) {
        await PrayerWidgetService.togglePrayer(i);
      }
      if (mounted) setState(() => _marked = true);
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          duration: const Duration(seconds: 3),
          content: Text('تم تسجيل صلاة ${widget.alarm.name}'),
        ));
    }
    widget.onStop();
  }

  /// أذكار بعد الصلاة: بند الورد اللي بيخص كل فرض، بنفس الطريق اللي
  /// شاشة الورد بتفتحه بيها.
  Future<void> _openAfterPrayer() async {
    final nav = Navigator.of(context);
    widget.onStop();
    await AdhkarService.load();
    AdhkarWirdItem? item;
    for (final w in AdhkarService.categories.wird) {
      if (w.perPrayer) {
        item = w;
        break;
      }
    }
    final refs = <AdhkarChapterRef>[];
    if (item != null) {
      for (final c in AdhkarService.collections) {
        for (final g in c.groups) {
          if (g.number != null && item.chapters.contains(g.number)) {
            refs.add(AdhkarChapterRef(c, g));
          }
        }
      }
      refs.sort((a, b) => (a.group.number ?? 0).compareTo(b.group.number ?? 0));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (refs.isEmpty) {
        nav.push(MaterialPageRoute<void>(builder: (_) => const AdhkarScreen()));
        return;
      }
      final first = refs.first;
      nav.push(MaterialPageRoute<void>(
        builder: (_) => AdhkarItemsScreen(
          collection: first.collection,
          group: first.group,
          variants: const <String>[],
          note: 'بعد صلاة ${widget.alarm.name}',
        ),
      ));
    });
  }

  void _openQibla() {
    final nav = Navigator.of(context);
    widget.onStop();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      nav.push(MaterialPageRoute<void>(builder: (_) => const QiblaScreen()));
    });
  }

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.isDark;
    final primary = dark ? AppColors.goldLight : AppColors.gold;
    final onScene = _lat != null && _lng != null;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) widget.onStop();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF060B0E),
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (onScene)
              SkyScene(
                at: widget.alarm.at,
                lat: _lat!,
                lng: _lng!,
                label: widget.alarm.name,
                bare: true,
              )
            else
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF0B1A1F), Color(0xFF06120C)],
                  ),
                ),
              ),
            const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xB3000000),
                      Color(0x1A000000),
                      Color(0x00000000),
                      Color(0xE6000000),
                    ],
                    stops: [0.0, 0.24, 0.58, 1.0],
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 10, 24, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Spacer(),
                    Row(
                      children: [
                        AppIcon(AppIcons.moon,
                            size: 18, color: primary, stroke: 1.4),
                        const SizedBox(width: 8),
                        Text(
                          'مواقيت الصلاة',
                          style: AppTextStyles.caption
                              .copyWith(color: Colors.white70),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.alarm.name,
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 56,
                        height: 1.35,
                        color: primary,
                      ),
                    ),
                    Text(
                      widget.alarm.timeLabel,
                      style: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      arStr('حان وقت صلاة ${widget.alarm.name}'),
                      style: AppTextStyles.body
                          .copyWith(color: Colors.white.withValues(alpha: 0.82)),
                    ),
                    if (widget.alarm.wirdLine.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(widget.alarm.wirdLine,
                          style: AppTextStyles.bodyMuted
                              .copyWith(color: Colors.white70)),
                    ],
                    const Spacer(flex: 2),
                    SizedBox(
                      width: double.infinity,
                      height: 58,
                      child: Material(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(18),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: widget.onStop,
                          child: Ink(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              gradient: LinearGradient(colors: [
                                primary,
                                dark ? AppColors.gold : AppColors.goldLight,
                              ]),
                            ),
                            child: Center(
                              child: Text(
                                'إيقاف الأذان',
                                style: TextStyle(
                                  fontFamily: 'IBMPlexSansArabic',
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: dark
                                      ? AppColors.mushafChrome
                                      : const Color(0xFF1B1A16),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _nextStep(
                            icon: Icons.check_circle_outline,
                            label: _marked ? 'تم التسجيل' : 'صلّيت',
                            onTap: _marked ? null : _markPrayed,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _nextStep(
                            icon: Icons.menu_book_outlined,
                            label: 'أذكار بعد الصلاة',
                            onTap: _openAfterPrayer,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _nextStep(
                            icon: Icons.explore_outlined,
                            label: 'القبلة',
                            onTap: _openQibla,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Center(
                      child: TextButton(
                        onPressed: widget.onSnooze,
                        child: Text(
                          'تأجيل ١٠ دقايق',
                          style: TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 14,
                              color: Colors.white70),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _nextStep({
    required IconData icon,
    required String label,
    VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.black.withValues(alpha: 0.34),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.18),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: AppColors.goldLight),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 11.5,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
