import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/utils/hijri.dart';
import '../../shared/services/prayer_widget_service.dart';
import '../../shared/widgets/common_widgets.dart';
import '../prayer/prayer_clock.dart';
import 'package:flutter_timezone/flutter_timezone.dart';

import '../prayer/prayer_methods.dart';
import '../prayer/prayer_service.dart';
import '../prayer/prayer_times.dart';
import '../reading/app_state.dart';
import '../settings/settings_screen.dart';

/// كارت واحد بيشيل اليوم كله: العدّاد أكبر رقم في الرئيسية، والخمس صلوات
/// شريط جواه (الجاية مليانة)، وجرس أذان على كل صلاة، والموقع والطريقة في
/// بيل صغير. الدوس على صلاة بيعلّمها «اتصلّت»، والدوس على الجرس بيفتح
/// الأذان. كده شيت «مواقيت النهاردة» وسطر «صلوات اليوم» وشاشة «الأذان»
/// المنفصلة كلهم اتلمّوا في مكان واحد.
class PrayerDayCard extends StatefulWidget {
  final bool active;

  /// بيتحط بين الهيرو وشريط الصلوات (آية اليوم مثلًا).
  final Widget? between;

  const PrayerDayCard({super.key, required this.active, this.between});

  @override
  State<PrayerDayCard> createState() => _PrayerDayCardState();
}

class _PrayerDayCardState extends State<PrayerDayCard> {
  PrayerTimes? _times;
  List<int> _done = const [];
  Set<String> _adhanOff = const {};
  String _place = '';
  bool _loaded = false;
  Timer? _ticker;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _load();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant PrayerDayCard old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) {
      _syncTicker();
      if (widget.active) _load();
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _syncTicker() {
    _ticker?.cancel();
    _ticker = null;
    if (!widget.active) return;
    // كل ٢٠ ثانية كفاية: العدّاد بالدقايق، والساعة بتقف لما التاب يختفي.
    _ticker = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  Future<void> _load() async {
    final s = context.read<AppState>().settings;
    final t = await PrayerWidgetService.todayTimes(
      method: s.prayerMethod,
      adjustments: s.prayerAdjustments,
    );
    final done = await PrayerWidgetService.prayedToday();
    final off = await PrayerService.adhanOff();
    // اسم البلد من منطقة الجهاز الزمنية. بيتقري في الخلفية بعد ما الكارت
    // يظهر: نداء البلجن ممكن مايرجعش (في الاختبارات) وكان بيخلّي الكارت
    // واقف على السبينر للأبد.
    unawaited(_loadPlace());
    if (!mounted) return;
    setState(() {
      _times = t;
      _done = done;
      _adhanOff = off;
      _loaded = true;
      _now = DateTime.now();
    });
  }

  Future<void> _loadPlace() async {
    try {
      // من غير timeout: مؤقت الوقت كان بيسيب Timer شغّال بعد ما الشجرة
      // تتقفل في الاختبارات. النداء في الخلفية، فلو اتأخر مفيش ضرر.
      final zone = (await FlutterTimezone.getLocalTimezone()).identifier;
      final name =
          PrayerMethods.countryNameAr(PrayerMethods.countryForTimezone(zone));
      if (!mounted || name == null || name.isEmpty) return;
      setState(() => _place = name);
    } catch (_) {}
  }

  /// الجرس: أذان الصلاة دي شغّال ولا مقفول — تغيير حقيقي، وبيفلتر الجدولة.
  Future<void> _toggleAdhan(String name) async {
    final on = _adhanOff.contains(name);
    final off = await PrayerService.setAdhanEnabled(name, on);
    if (!mounted) return;
    setState(() => _adhanOff = off);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(on ? 'أذان $name رجع شغّال' : 'أذان $name اتقفل')));
  }

  Future<void> _toggle(int index) async {
    final done = await PrayerWidgetService.togglePrayer(index);
    if (!mounted) return;
    setState(() => _done = done);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final use24 = use24FromSetting(state.settings.timeFormat);
    final times = _times;

    if (!_loaded) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 26),
        child: Center(
            child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2))),
      );
    }
    if (times == null) {
      return _noLocation(context);
    }

    return PrayerDayCardView(
      times: times,
      now: _now,
      done: _done,
      adhanOff: _adhanOff,
      use24: use24,
      placeLabel: _place,
      // أول كلمتين بس: «الهيئة المصرية» بدل «الهيئة المصرية العامة للمساحة»
      // اللي كانت بتتقص في البيل.
      methodLabel: PrayerMethods.labelOf(state.settings.prayerMethod)
          .split(' ')
          .take(2)
          .join(' '),
      onToggle: _toggle,
      onAdhan: _toggleAdhan,
      between: widget.between,
      onPlace: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
            builder: (_) => const SettingsScreen(startAtPrayer: true)),
      ),
    );
  }

  Widget _noLocation(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Row(children: [
          Expanded(
            child: Text('حدّد موقعك عشان نعرض مواقيت الصلاة واتجاه القبلة',
                style: AppTextStyles.caption.copyWith(height: 1.6)),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: () async {
              final r = await context.read<AppState>().ensurePrayerLocation();
              if (!context.mounted) return;
              if (!r.ok) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(r.message)));
                return;
              }
              await _load();
            },
            child: Text('حدّد موقعي',
                style: TextStyle(color: AppColors.gold, fontSize: 12)),
          ),
        ]),
      );
}

/// الجزء المرئي بس: بياخد المواقيت والحالة، عشان يتعمله رندر ويتجرّب من
/// غير أي شبكة أو مؤقت.
class PrayerDayCardView extends StatelessWidget {
  final PrayerTimes times;
  final DateTime now;
  final List<int> done;
  final Set<String> adhanOff;
  final bool use24;
  final String placeLabel;
  final String methodLabel;

  /// عنصر اختياري بين كارتي الهيرو والشريط.
  final Widget? between;
  final void Function(int index) onToggle;
  final void Function(String name) onAdhan;
  final VoidCallback onPlace;

  const PrayerDayCardView({
    super.key,
    required this.times,
    required this.now,
    this.done = const [],
    this.adhanOff = const {},
    this.use24 = false,
    this.placeLabel = '',
    this.methodLabel = '',
    this.between,
    required this.onToggle,
    required this.onAdhan,
    required this.onPlace,
  });

  int get _nextIndex {
    final five = times.five;
    for (var i = 0; i < five.length; i++) {
      if (five[i].at.isAfter(now)) return i;
    }
    return 0; // اليوم خلص: الفجر بكرة هو الجاي.
  }

  /// العدّاد كله بأرقام واحدة: «باقي ١٠ ساعات و٧ دقايق». خلط الأرقام
  /// بالكلمات في سطر واحد («١٠ ساعات وسبع دقايق») بيبان غلط في الحجم ده.
  String _countdown(DateTime at) {
    var target = at;
    if (!target.isAfter(now)) target = target.add(const Duration(days: 1));
    final mins = target.difference(now).inMinutes;
    if (mins <= 0) return 'باقي أقل من دقيقة';
    String minsPart(int m) => m == 1
        ? 'دقيقة'
        : m == 2
            ? 'دقيقتين'
            : m <= 10
                ? '${arNum(m)} دقايق'
                : '${arNum(m)} دقيقة';
    if (mins < 60) return 'باقي ${minsPart(mins)}';
    final h = mins ~/ 60;
    final m = mins % 60;
    final hPart = h == 1
        ? 'ساعة'
        : h == 2
            ? 'ساعتين'
            : h <= 10
                ? '${arNum(h)} ساعات'
                : '${arNum(h)} ساعة';
    if (m == 0) return 'باقي $hPart';
    return 'باقي $hPart و${minsPart(m)}';
  }

  @override
  Widget build(BuildContext context) {
    final five = times.five;
    final next = _nextIndex;
    final dayOver = !five.any((p) => p.at.isAfter(now));
    final nextAt = dayOver
        ? five[next].at.add(const Duration(days: 1))
        : five[next].at;

    // كارتين مش كارت واحد: هيرو الصلاة الجاية لوحده (اسم + وقت + عدّاد)،
    // وشريط الخمس صلوات لوحده تحته — زي ترتيب الرئيسية الجديد.
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Column(children: [
        GlassCard(
        padding: EdgeInsets.zero,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(children: [
              Flexible(
                child: Text('الصلاة الجاية',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption),
              ),
              const SizedBox(width: 8),
              _placePill(),
              const SizedBox(width: 6),
              // التاريخ الهجري جنب اسم المكان — بيتحدّث مع عدّاد الكارت.
              // مش Flexible: البيل بيفضل بحجمه، والعنوان هو اللي بيقصر.
              _hijriPill(),
            ]),
          ),
          // العدّاد: أكبر رقم في الشاشة، وتحته اسم الصلاة ووقتها.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    _countdown(nextAt),
                    style: TextStyle(
                      fontFamily: AppTheme.uiFont,
                      fontSize: 30,
                      height: 1.15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.gold,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                // Flexible على الاتنين: على ٣٦٠ نقطة «المغرب ٤:٥٨ م» كان
                // بيطفح ٤.٣ بكسل، والاسم والوقت مايتقصّوش.
                Row(children: [
                  Flexible(
                    child: Text(five[next].name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 20,
                            height: 1.4,
                            color: AppColors.textPrimary)),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(formatPrayerClock(nextAt, use24: use24),
                          style: TextStyle(
                              fontFamily: AppTheme.uiFont,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary)),
                    ),
                  ),
                ]),
              ],
            ),
          ),
        ]),
        ),
        if (between != null) ...[
          const SizedBox(height: 10),
          between!,
        ],
        const SizedBox(height: 10),
        GlassCard(
          padding: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 10, 6, 10),
            child: Row(
              children: [
                for (var i = 0; i < five.length; i++)
                  Expanded(
                    child: _PrayerCell(
                      name: five[i].name,
                      time: formatPrayerClock(five[i].at, use24: use24),
                      isNext: i == next,
                      // بعد العشاء الجاي هو فجر بكرة: مانعلمهوش «اتصلّت»
                      // النهاردة، وإلا بيبان إنه اتصلّى وهو لسه جاي.
                      prayed: dayOver && i == next ? false : done.contains(i),
                      onTap: () => onToggle(i),
                      onBell: () => onAdhan(five[i].name),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ]),
    );
  }

  /// الموقع والطريقة في بيل صغير: مش عنوان، حاجة تلمسها لو عايز تغيّرها.
  /// «٤ رجب ١٤٤٨ هـ» — بيل صغير زي بيل المكان، وبيتحدّث مع عدّاد الكارت.
  Widget _hijriPill() {
    final label = hijriLabelFor(now);
    if (label == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.gold.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.40)),
      ),
      child: Text(
        label,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.fade,
        textAlign: TextAlign.center,
        style: AppTextStyles.body.copyWith(
          color: AppColors.goldLight,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _placePill() {
    // البلد لو معروف، وإلا اسم الطريقة المختصر. الاتنين مش مع بعض:
    // على ٣٦٠ نقطة الاتنين بيطولوا والبيل بيتقص.
    final label = placeLabel.isNotEmpty ? placeLabel : methodLabel;
    if (label.isEmpty) return const SizedBox.shrink();
    return InkWell(
      onTap: onPlace,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.surface2,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.place_outlined, size: 11, color: AppColors.textMuted),
          const SizedBox(width: 4),
          Flexible(
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.caption.copyWith(fontSize: 9.5)),
          ),
        ]),
      ),
    );
  }
}

/// صلاة واحدة في الشريط: الجرس فوق، الاسم والوقت، وعلامة «اتصلّت» تحت.
class _PrayerCell extends StatelessWidget {
  final String name;
  final String time;
  final bool isNext;
  final bool adhanOn;
  final bool prayed;
  final VoidCallback onTap;
  final VoidCallback onBell;

  const _PrayerCell({
    required this.name,
    required this.time,
    required this.isNext,
    this.adhanOn = true,
    required this.prayed,
    required this.onTap,
    required this.onBell,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      decoration: isNext
          ? BoxDecoration(
              color: AppColors.gold.withOpacity(0.10),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.gold.withOpacity(0.35)),
            )
          : null,
      child: Column(children: [
        // الجرس هدف لمس صغير لوحده، عشان الدوس على الصلاة يعلّمها.
        InkWell(
          onTap: onBell,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.all(4),
            // جرس مفتوح = الأذان شغّال، جرس مشطوب = مقفول للصلاة دي.
            child: Icon(
              adhanOn
                  ? Icons.notifications_active_outlined
                  : Icons.notifications_off_outlined,
              size: 13,
              color: adhanOn
                  ? (isNext ? AppColors.gold : AppColors.textMuted)
                  : AppColors.textDim,
            ),
          ),
        ),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 5, top: 1),
            child: Column(children: [
              Text(name,
                  style: AppTextStyles.caption.copyWith(
                      fontSize: 10.5,
                      fontWeight: isNext ? FontWeight.w700 : FontWeight.w400,
                      color:
                          isNext ? AppColors.gold : AppColors.textPrimary)),
              const SizedBox(height: 1),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(time,
                    style: TextStyle(
                        fontFamily: AppTheme.uiFont,
                        fontSize: 11.5,
                        height: 1.3,
                        fontWeight:
                            isNext ? FontWeight.w700 : FontWeight.w500,
                        color: isNext
                            ? AppColors.textPrimary
                            : AppColors.textMuted)),
              ),
              const SizedBox(height: 3),
              // «اتصلّت»: دايرة مليانة. مش علامة صح كبيرة ولا وش مبتسم —
              // مجرد حالة، واللي ماصلّاش مفيش عليه أي لوم.
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: prayed ? AppColors.gold : Colors.transparent,
                  border: Border.all(
                      color: prayed ? AppColors.gold : AppColors.border,
                      width: 1),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
