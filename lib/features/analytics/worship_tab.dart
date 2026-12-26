import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/adaptive.dart';
import '../../core/ui/app_icons.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../shared/services/day_boundary.dart';
import '../../shared/widgets/common_widgets.dart';
import '../habits/habit_store.dart';
import '../prayer/prayer_log.dart';
import '../hadith/hadith_card.dart';
import '../home/home_screen.dart';
import '../home/advanced_streak_widget.dart';
import '../home/achievements_widget.dart';
import 'weekly_report_screen.dart';
import '../hadith/hadith_home_screen.dart';
import '../prayer/qada_card.dart';
import '../prayer/qada_screen.dart';
import '../reading/app_state.dart';
import '../adhkar/wird_summary.dart';
import 'worship_stats.dart';

/// تبويب العبادة: سجل اللي المستخدم بيعمله فعلًا — الصلاة والورد والقرآن
/// والعادات. مفيش أرقام عن استخدام التطبيق، ومفيش سلسلة بتتكسر ولا كأس.
///
/// كل رقم بيتقرا من نفس التخزين اللي الشاشات التانية بتكتب فيه، فمفيش نسخة
/// تانية من الحقيقة.
class WorshipTab extends StatefulWidget {
  /// بطاقة المشاركة بتتحط آخر الشاشة، وهي اللي بتتصوّر لما يشارك.
  final Widget footer;

  const WorshipTab({super.key, required this.footer});

  @override
  State<WorshipTab> createState() => _WorshipTabState();
}

class _WorshipTabState extends State<WorshipTab> {
  bool _ready = false;
  WorshipStats? _stats;
  WirdDay? _wirdToday;
  List<Habit> _habits = const [];
  List<String> _dayKeys = const [];

  /// حالة الصلوات لكل يوم في الشريط (٧ أيام)، والأيام اللي عليه الدور.
  Map<String, PrayerDay> _prayers = const {};
  Map<String, Set<int>> _rawatib = const {};
  PrayerNudge? _nudge;

  /// عدّاد الفوائت لكل صلاة، وآخر قضاء.
  List<int> _fawaet = const [0, 0, 0, 0, 0];
  DateTime? _lastQada;
  String _selected = '';
  bool _editingHabits = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final habits = await HabitStore.load();
    final stats = await WorshipStats.load(
      window: 30,
      habitIds: [for (final h in habits) h.id],
    );
    final keys = [for (final d in stats.week) d.key];

    // الفوائت بتتحسب قبل القراية، فالشاشة بتفتح على عدّاد محدّث.
    final fawaet = await PrayerLog.accrue();
    final lastQada = await PrayerLog.lastQadaAt();

    // تلاتين يوم للتتبّع، والسبع أيام اللي في الشريط منها.
    final hist = await PrayerLog.history(30);
    final prayers = <String, PrayerDay>{
      for (final k in keys) if (hist[k] != null) k: hist[k]!,
    };
    final rawatib = <String, Set<int>>{};
    for (final k in keys) {
      rawatib[k] = await PrayerLog.rawatibOn(k);
    }
    final today = await WirdSummary.forDays([stats.today.key]);

    if (!mounted) return;
    setState(() {
      _habits = habits;
      _stats = stats;
      _dayKeys = keys;
      _prayers = prayers;
      _rawatib = rawatib;
      _nudge = PrayerLog.nudge(hist);
      _fawaet = fawaet;
      _lastQada = lastQada;
      _wirdToday = today[stats.today.key];
      _selected = _selected.isEmpty ? stats.today.key : _selected;
      _ready = true;
    });
  }

  /// [asQada] معناها إنه بيقول إنه قضاها بعدين. على يوم فات فيه اختيارين
  /// حقيقيين: صلّيتها في وقتها، أو قضيتها — والاتنين مش حاجة واحدة.
  Future<void> _tapPrayer(int i, bool asQada) async {
    final day = _prayers[_selected];
    if (day == null) return;
    switch (day.states[i]) {
      case PrayerState.upcoming:
        return; // وقته ماجاش — مفيش حاجة تتسجل
      case PrayerState.prayed:
        await PrayerLog.setPrayed(_selected, i, false);
        break;
      case PrayerState.qada:
        await PrayerLog.setQada(_selected, i, false);
        break;
      case PrayerState.missed:
        if (asQada) {
          await PrayerLog.setQada(_selected, i, true);
        } else {
          await PrayerLog.setPrayed(_selected, i, true);
        }
        break;
      case PrayerState.open:
        await PrayerLog.setPrayed(_selected, i, true);
        break;
    }
    await _reloadDay();
  }

  Future<void> _tapRawatib(int set) async {
    await PrayerLog.toggleRawatib(_selected, set);
    await _reloadDay();
  }

  Future<void> _reloadDay() async {
    final hist = await PrayerLog.history(30);
    final prayers = <String, PrayerDay>{..._prayers};
    for (final k in _dayKeys) {
      if (hist[k] != null) prayers[k] = hist[k]!;
    }
    final rawatib = <String, Set<int>>{..._rawatib};
    rawatib[_selected] = await PrayerLog.rawatibOn(_selected);
    final fawaet = await PrayerLog.fawaet();
    final lastQada = await PrayerLog.lastQadaAt();
    if (!mounted) return;
    setState(() {
      _prayers = prayers;
      _rawatib = rawatib;
      _nudge = PrayerLog.nudge(hist);
      _fawaet = fawaet;
      _lastQada = lastQada;
    });
  }

  /// زيادة فائتة أو نقصانها من كارت القضاء.
  Future<void> _stepFawaet(int i, int delta) async {
    await PrayerLog.addFawaet(i, delta);
    final fawaet = await PrayerLog.fawaet();
    final lastQada = await PrayerLog.lastQadaAt();
    if (!mounted) return;
    setState(() {
      _fawaet = fawaet;
      _lastQada = lastQada;
    });
  }

  Future<void> _toggleHabit(String id) async {
    await context.read<AppState>().toggleHabit(id);
    await _load();
  }

  Future<void> _editHabit(Habit? habit) async {
    final ctrl = TextEditingController(text: habit?.name ?? '');
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.card,
        title: Text(habit == null ? 'عادة جديدة' : 'تعديل العادة',
            style: AppTextStyles.body),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: AppTextStyles.body,
          decoration: const InputDecoration(hintText: 'اسم العادة'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    if (habit == null) {
      await HabitStore.add(name);
    } else {
      await HabitStore.rename(habit.id, name);
    }
    await _load();
  }

  Future<void> _deleteHabit(Habit h) async {
    await HabitStore.remove(h.id);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    if (!_ready) {
      return const Center(child: CircularProgressIndicator());
    }
    final stats = _stats!;
    final day = _prayers[_selected]!;
    final rawatib = _rawatib[_selected] ?? <int>{};

    // ٣ كروت كبيرة بس (النهاردة، الصلوات الخمس، الفوائت)، والباقي بوكسات
    // صغيرة ٣ في الصف. اللي بيحتاج تفصيل بيفتح شيت بالكارت الكامل.
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
      children: [
        _TodayCard(
            state: state,
            stats: stats,
            wird: _wirdToday,
            day: _prayers[stats.today.key],
            rawatib: _rawatib[stats.today.key] ?? const {},
            habits: _habits),
        const SizedBox(height: 14),
        _PrayersCard(
          keys: _dayKeys,
          selected: _selected,
          day: day,
          nudge: _nudge,
          onSelect: (k) {
            setState(() => _selected = k);
            _reloadDay();
          },
          onTapPrayer: _tapPrayer,
        ),
        const SizedBox(height: 14),
        QadaCard(
          fawaet: _fawaet,
          lastQada: _lastQada,
          onStep: _stepFawaet,
          onOpen: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const QadaScreen())),
        ),
        const SizedBox(height: 14),
        _BoxGrid(
          boxes: [
            _BoxSpec(
              icon: AppIcons.star,
              label: 'الرواتب',
              value: '${countOnly(PrayerLog.rakahsOf(rawatib))} من ١٢',
              onTap: () => _sheet(context, 'السنن الرواتب',
                  _RawatibCard(
                    sets: rawatib,
                    day: _selected == stats.today.key
                        ? 'النهاردة'
                        : 'اليوم اللي فات',
                    onTap: _tapRawatib,
                  )),
            ),
            _BoxSpec(
              icon: AppIcons.sparkles,
              label: 'الصلاة على النبي',
              value: stats.today.salawat == 0
                  ? 'لسه'
                  : countOnly(stats.today.salawat),
              onTap: () => _sheet(
                  context, 'الصلاة على النبي', _SalawatCard(stats: stats)),
            ),
            _BoxSpec(
              icon: AppIcons.sprout,
              label: 'العادات',
              value: _habits.isEmpty
                  ? 'لسه'
                  : '${countOnly(stats.today.habitsDone)} من ${arNum(_habits.length)}',
              onTap: () => _sheet(
                context,
                'العادات',
                _HabitsCard(
                  habits: _habits,
                  done: {
                    for (final h in _habits)
                      if (state.todayLog.habits[h.id] == true) h.id,
                  },
                  editing: _editingHabits,
                  onEditMode: () =>
                      setState(() => _editingHabits = !_editingHabits),
                  onToggle: _toggleHabit,
                  onAdd: () => _editHabit(null),
                  onRename: _editHabit,
                  onDelete: _deleteHabit,
                ),
              ),
            ),
            _BoxSpec(
              icon: AppIcons.chartColumn,
              label: 'آخر ٧ أيام',
              value: '${countOnly(stats.week.where((d) => d.hasQuran).length)} أيام',
              onTap: () => _sheet(
                context,
                'آخر ٧ أيام',
                _WeekCard(
                    stats: stats,
                    prayers: _prayers,
                    rawatib: _rawatib,
                    keys: _dayKeys,
                    habits: _habits),
              ),
            ),
            _BoxSpec(
              icon: AppIcons.pieChart,
              label: 'الإحصائيات',
              value: 'التقرير',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const WeeklyReportScreen()),
              ),
            ),
            _BoxSpec(
              icon: AppIcons.flame,
              label: 'السلسلة',
              value: state.streak == 0 ? 'لسه' : '${countOnly(state.streak)} أيام',
              onTap: () => _sheet(
                  context, 'السلسلة', AdvancedStreakWidget(streak: state.streak)),
            ),
            _BoxSpec(
              icon: AppIcons.trophy,
              label: 'الإنجازات',
              value: 'افتح',
              onTap: () => _sheet(
                  context, 'الإنجازات', const AchievementsWidget()),
            ),
          ],
        ),
        const SizedBox(height: 8),
        widget.footer,
      ],
    );
  }

  /// شيت التفصيل: نفس الكارت الكامل، من غير ما نكدّس الشاشة.
  void _sheet(BuildContext context, String title, Widget child) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.bg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.92,
        builder: (ctx, ctrl) => ListView(
          controller: ctrl,
          padding: const EdgeInsets.fromLTRB(0, 10, 0, 30),
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
              child: Text(title, style: AppTextStyles.headline3),
            ),
            child,
          ],
        ),
      ),
    );
  }
}

/// بوكس صغير في شبكة: أيقونة + كلمة أو كلمتين + القيمة.
class _BoxSpec {
  final AppIcons icon;
  final String label;
  final String value;
  final VoidCallback onTap;
  const _BoxSpec({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });
}

/// شبكة ٣ في الصف (٤ على العروض الواسعة).
class _BoxGrid extends StatelessWidget {
  final List<_BoxSpec> boxes;
  const _BoxGrid({required this.boxes});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final perRow = width >= 480 ? 4 : 3;
    final rows = <Widget>[];
    for (var i = 0; i < boxes.length; i += perRow) {
      final slice = boxes.sublist(i, (i + perRow).clamp(0, boxes.length));
      rows.add(Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            for (final b in slice)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: GlassCard(
                    onTap: b.onTap,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 10),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppIcon(b.icon,
                            size: 18, stroke: 1.8, color: AppColors.gold),
                        const SizedBox(height: 6),
                        Text(b.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.caption.copyWith(
                                fontSize: 10.5, color: AppColors.textMuted)),
                        const SizedBox(height: 2),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(b.value,
                              maxLines: 1,
                              style: AppTextStyles.body.copyWith(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              )),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            for (var k = slice.length; k < perRow; k++)
              const Expanded(child: SizedBox.shrink()),
          ],
        ),
      ));
    }
    return Column(children: rows);
  }
}

// ── قطع مشتركة ────────────────────────────────────────────────────────────────

/// كارت بقسم: عنوان، وحاجة على الشمال، ومحتوى.
class _Sec extends StatelessWidget {
  final String title;
  final String? note;
  final Widget? trailing;
  final AppIcons? icon;
  final List<Widget> children;
  const _Sec({
    required this.title,
    this.note,
    this.trailing,
    this.icon,
    required this.children,
  });

  @override
  Widget build(BuildContext context) => GlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (icon != null) ...[
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppColors.gold.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: AppColors.gold.withValues(alpha: 0.22)),
                    ),
                    child: Center(
                      child: AppIcon(icon!, size: 16, stroke: 1.8,
                          color: AppColors.gold),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: AppTextStyles.body
                              .copyWith(fontWeight: FontWeight.bold)),
                      if (note != null) ...[
                        const SizedBox(height: 2),
                        Text(note!, style: AppTextStyles.caption),
                      ],
                    ],
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      );
}

/// سطر «اسم … قيمة».
class _Line extends StatelessWidget {
  final String label;
  final String value;
  const _Line({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(child: Text(label, style: AppTextStyles.caption)),
            Text(value,
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                )),
          ],
        ),
      );
}

/// سبع دوائر: مليانة لو فيه تسجيل، وفاضية لو مفيش. مفيش أحمر ولا علامة
/// فشل — اليوم اللي مافيهوش حاجة بيفضل دايرة فاضية وخلاص.
class _Dots extends StatelessWidget {
  final List<bool> days;
  const _Dots(this.days);

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final on in days)
            Container(
              width: 9,
              height: 9,
              margin: const EdgeInsetsDirectional.only(start: 5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: on ? AppColors.gold : Colors.transparent,
                border: Border.all(
                  color: on ? AppColors.gold : AppColors.border,
                  width: 1.2,
                ),
              ),
            ),
        ],
      );
}

/// شريحة صغيرة بتتداس.
class _Chip extends StatelessWidget {
  final String label;
  final bool filled;
  final VoidCallback? onTap;
  final bool gold;
  const _Chip({
    required this.label,
    this.filled = false,
    this.onTap,
    this.gold = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = gold ? AppColors.gold : AppColors.textMuted;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: filled ? color.withOpacity(0.14) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: filled ? color : AppColors.border,
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: AppTextStyles.caption.copyWith(
            color: filled ? color : AppColors.textMuted,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// شريط تقدّم رفيع.
class _Thin extends StatelessWidget {
  final double value;
  const _Thin(this.value);

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: LinearProgressIndicator(
          value: value.clamp(0.0, 1.0),
          minHeight: 4,
          backgroundColor: AppColors.border,
          valueColor: AlwaysStoppedAnimation<Color>(AppColors.gold),
        ),
      );
}

// ── النهاردة ──────────────────────────────────────────────────────────────────

class _TodayCard extends StatelessWidget {
  final AppState state;
  final WorshipStats stats;
  final WirdDay? wird;
  final PrayerDay? day;
  final Set<int> rawatib;
  final List<Habit> habits;

  const _TodayCard({
    required this.state,
    required this.stats,
    required this.wird,
    required this.day,
    required this.rawatib,
    required this.habits,
  });

  @override
  Widget build(BuildContext context) {
    final target = state.dailyTarget;
    final read = state.todayKhatmaPages;
    final lines = <Widget>[];

    if (day != null) {
      final next = _nextPrayerLabel(day!);
      lines.add(_Line(
        label: 'الصلوات الخمس',
        value: day!.prayedCount == 5
            ? 'خمس صلوات في وقتها النهاردة'
            : '${countOnly(day!.prayedCount)} من خمسة في وقتها'
                '${next == null ? '' : ' · $next'}',
      ));
    }
    lines.add(_Line(
      label: 'السنن الرواتب',
      value: '${countOnly(PrayerLog.rakahsOf(rawatib))} من ١٢ ركعة',
    ));
    if (target > 0) {
      lines.add(_Line(
        label: 'ورد القرآن',
        value: '${countOnly(read)} من ${arNum(target)} صفحة',
      ));
    }
    if (wird != null) {
      lines.add(_Line(
        label: 'الورد اليومي',
        value: '${countOnly(wird!.doneItems)} من ${arNum(wird!.totalItems)} بند',
      ));
    }
    lines.add(_Line(
      label: 'الصلاة على النبي',
      value: stats.today.salawat == 0
          ? 'لسه'
          : '${timesCount(stats.today.salawat)}'
              '${stats.yesterday != null && stats.yesterday!.salawat > 0 ? ' · امبارح ${countOnly(stats.yesterday!.salawat)}' : ''}',
    ));
    if (habits.isNotEmpty) {
      lines.add(_Line(
        label: 'العادات',
        value: '${countOnly(stats.today.habitsDone)} من ${arNum(habits.length)}',
      ));
    }

    return _Sec(title: 'النهاردة', icon: AppIcons.clock, children: lines);
  }

  /// أول صلاة وقتها لسه ماجاش: «فاضل العشاء». مفيش كلام عن اللي فات.
  String? _nextPrayerLabel(PrayerDay d) {
    for (var i = 0; i < d.states.length; i++) {
      if (d.states[i] == PrayerState.upcoming) return 'فاضل ${PrayerLog.names[i]}';
    }
    return null;
  }
}

// ── آخر ٧ أيام ────────────────────────────────────────────────────────────────

class _WeekCard extends StatelessWidget {
  final WorshipStats stats;
  final Map<String, PrayerDay> prayers;
  final Map<String, Set<int>> rawatib;
  final List<String> keys;
  final List<Habit> habits;

  const _WeekCard({
    required this.stats,
    required this.prayers,
    required this.rawatib,
    required this.keys,
    required this.habits,
  });

  @override
  Widget build(BuildContext context) {
    List<bool> of(bool Function(WorshipDay) f) => [for (final d in stats.week) f(d)];

    return _Sec(
      title: 'آخر ٧ أيام',
      icon: AppIcons.chartColumn,
      note: 'دايرة مليانة معناها فيه تسجيل، وفاضية معناها مفيش',
      children: [
        _strip('الصلوات', [
          for (final k in keys) prayers[k]?.anyRecord ?? false,
        ]),
        _strip('الرواتب', [for (final k in keys) (rawatib[k] ?? {}).isNotEmpty]),
        _strip('القرآن', of((d) => d.hasQuran)),
        _strip('الورد', of((d) => d.hasWird)),
        _strip('الصلاة على النبي', of((d) => d.hasSalawat)),
        if (habits.isNotEmpty) _strip('العادات', of((d) => d.hasHabits)),
      ],
    );
  }

  Widget _strip(String label, List<bool> days) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Expanded(child: Text(label, style: AppTextStyles.caption)),
            _Dots(days),
          ],
        ),
      );
}

// ── ورد القرآن ────────────────────────────────────────────────────────────────

class _QuranCard extends StatelessWidget {
  final AppState state;
  final WorshipStats stats;
  const _QuranCard({required this.state, required this.stats});

  @override
  Widget build(BuildContext context) {
    final target = state.dailyTarget;
    final read = state.todayKhatmaPages;
    final a = state.analytics;

    return _Sec(
      title: 'ورد القرآن',
      icon: AppIcons.bookOpen,
      note: state.settings.planName.isEmpty ? null : state.settings.planName,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                target <= 0
                    ? pagesCount(a.totalPages)
                    : read >= target
                        ? 'تمّ ورد النهاردة · ${pagesCount(read)}'
                        : '${pagesCount(read)} من ${pagesCount(target)}',
                style: AppTextStyles.body,
              ),
            ),
            Text(
              a.khatmatDone == 0
                  ? 'أول ختمة'
                  : khatmasCount(a.khatmatDone),
              style: AppTextStyles.caption,
            ),
          ],
        ),
        const SizedBox(height: 8),
        _Thin(target > 0 ? read / target : 0),
        const SizedBox(height: 12),
        _Line(
          label: 'أيام القراءة',
          value: '${daysCount(stats.quranDays)} من آخر ٣٠ يوم',
        ),
        _Line(
          label: 'المتبقي في الختمة',
          value: '${pagesCount(state.remainingPages)} في ${daysCount(state.remainingDays)}',
        ),
        if (a.pagesByPrayer.isNotEmpty) ...[
          const SizedBox(height: 12),
          _PrayerPie(pagesByPrayer: a.pagesByPrayer),
        ],
      ],
    );
  }
}

/// توزيع القراءة على أوقات الصلوات — بيقول هو بيقرا امتى، مش بيقيّم.
class _PrayerPie extends StatelessWidget {
  final Map<String, int> pagesByPrayer;
  const _PrayerPie({required this.pagesByPrayer});

  @override
  Widget build(BuildContext context) {
    final total = pagesByPrayer.values.fold(0, (a, b) => a + b);
    final colors = [
      AppColors.fajrColor,
      AppColors.duhrColor,
      AppColors.asrColor,
      AppColors.maghribColor,
      AppColors.ishaColor,
    ];
    // أسماء الصلوات بالعربي: الخريطة مخزّنة بمفاتيح إنجليزية، والقارئ
    // عربي — «isha» في واجهة عربية غلط.
    final keys = AppConstants.prayers
        .where(pagesByPrayer.containsKey)
        .map((k) => AppConstants.prayerNames[k] ?? k)
        .toList();
    final values = [
      for (final k in AppConstants.prayers)
        if (pagesByPrayer.containsKey(k)) pagesByPrayer[k] ?? 0,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('القراءة على أوقات الصلاة', style: AppTextStyles.caption),
        const SizedBox(height: 12),
        Row(children: [
          SizedBox(
            width: 120,
            height: 120,
            child: PieChart(PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: 28,
              sections: [
                for (var i = 0; i < keys.length; i++)
                  PieChartSectionData(
                    value: (values[i]).toDouble(),
                    color: colors[i % colors.length],
                    radius: 26,
                    showTitle: false,
                  ),
              ],
            )),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < keys.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colors[i % colors.length],
                        ),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                          child: Text(keys[i], style: AppTextStyles.caption)),
                      Text(
                        total == 0
                            ? '—'
                            : arStr('${(values[i] / total * 100).round()}%'),
                        style: AppTextStyles.caption,
                      ),
                    ]),
                  ),
              ],
            ),
          ),
        ]),
      ],
    );
  }
}

// ── الورد اليومي ──────────────────────────────────────────────────────────────

class _WirdCard extends StatelessWidget {
  final WirdDay? wird;
  final WorshipStats stats;
  const _WirdCard({required this.wird, required this.stats});

  @override
  Widget build(BuildContext context) {
    final done = wird?.doneItems ?? 0;
    final total = wird?.totalItems ?? 12;
    return _Sec(
      title: 'الورد اليومي',
      icon: AppIcons.moon,
      note: 'الستة اللي عليهم تنبيه والستة اللي بيتعدّوا',
      children: [
        Row(children: [
          Expanded(
            child: Text('${countOnly(done)} من ${arNum(total)} بند',
                style: AppTextStyles.body),
          ),
        ]),
        const SizedBox(height: 8),
        _Thin(total == 0 ? 0 : done / total),
        const SizedBox(height: 12),
        _Line(
          label: 'أيام الورد',
          value: '${daysCount(stats.wirdDays)} من آخر ٣٠ يوم',
        ),
      ],
    );
  }
}

// ── الصلاة على النبي ─────────────────────────────────────────────────────────

class _SalawatCard extends StatelessWidget {
  final WorshipStats stats;
  const _SalawatCard({required this.stats});

  @override
  Widget build(BuildContext context) {
    final today = stats.today.salawat;
    final yesterday = stats.yesterday?.salawat ?? 0;
    return _Sec(
      title: 'الصلاة على النبي',
      icon: AppIcons.sparkles,
      note: 'عدّ مفتوح — كل لمسة تزيد واحد',
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(arNum(today),
                style: AppTextStyles.headline1.copyWith(color: AppColors.gold)),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                // «أول يوم» كانت بتظهر لوحدها من غير رقم، فمابتفيدش.
                // لو مفيش لمسات امبارح، مفيش كلام خالص.
                yesterday > 0 ? 'امبارح ${countOnly(yesterday)}' : '',
                style: AppTextStyles.caption,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _Line(
          // الاسم صريح: الرقم ده لمسات الصلاة على النبي، مش صلوات.
          label: 'لمسات الصلاة على النبي · آخر ٣٠ يوم',
          value: timesCount(stats.salawatTotal),
        ),
        if (stats.salawatBest > 0)
          _Line(label: 'أحسن يوم', value: timesCount(stats.salawatBest)),
      ],
    );
  }
}

// ── الصلوات الخمس ────────────────────────────────────────────────────────────

class _PrayersCard extends StatelessWidget {
  final List<String> keys;
  final String selected;
  final PrayerDay day;
  final PrayerNudge? nudge;
  final ValueChanged<String> onSelect;
  final void Function(int index, bool asQada) onTapPrayer;

  const _PrayersCard({
    required this.keys,
    required this.selected,
    required this.day,
    required this.nudge,
    required this.onSelect,
    required this.onTapPrayer,
  });

  static const List<String> _weekday = [
    'الاثنين',
    'التلات',
    'الأربع',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];

  String _label(String key) {
    final i = keys.indexOf(key);
    if (i == keys.length - 1) return 'النهاردة';
    if (i == keys.length - 2) return 'امبارح';
    final p = key.split('-').map(int.parse).toList();
    return _weekday[DateTime(p[0], p[1], p[2]).weekday - 1];
  }

  @override
  Widget build(BuildContext context) {
    return _Sec(
      title: 'الصلوات الخمس',
      icon: AppIcons.bell,
      note: 'اللي اتصلّى في وقته بيتسجل، واللي فات ممكن تقضيه',
      children: [
        // Wrap مش قايمة أفقية: سبع شرايح بتتبان كلها من غير قص، والقائمة
        // الأفقية كانت بتقطع اسم اليوم اللي على الطرف.
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final k in keys.reversed)
              _Chip(
                label: _label(k),
                filled: k == selected,
                gold: true,
                onTap: () => onSelect(k),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (nudge != null) ...[
          // سطر واحد بس، عن السجل، ومابيكبرش في القسوة بعد تالت يوم.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            margin: const EdgeInsets.only(bottom: 6),
            decoration: BoxDecoration(
              color: AppColors.gold.withOpacity(0.07),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.gold.withOpacity(0.3)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppIcon(AppIcons.bell,
                    size: 14, stroke: 1.8, color: AppColors.gold),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    nudge!.text,
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.goldLight, height: 1.6),
                  ),
                ),
              ],
            ),
          ),
        ],
        for (var i = 0; i < 5; i++) _row(i, day.states[i]),
      ],
    );
  }

  Widget _row(int i, PrayerState s) {
    final name = PrayerLog.names[i];

    // يوم فات من غير تسجيل: اختيارين، مش اختيار واحد. «قضيتها» لوحدها
    // بتجبر اللي صلّى ونسي يسجّل إنه يكتب قضاء ما عملوش.
    if (s == PrayerState.missed) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(child: Text(name, style: AppTextStyles.body)),
              Text('فاتت', style: AppTextStyles.caption),
            ]),
            const SizedBox(height: 7),
            Row(children: [
              _Chip(
                label: 'صلّيتها في وقتها',
                onTap: () => onTapPrayer(i, false),
              ),
              const SizedBox(width: 8),
              _Chip(
                label: 'قضيتها',
                onTap: () => onTapPrayer(i, true),
              ),
            ]),
          ],
        ),
      );
    }

    Widget trailing;
    switch (s) {
      case PrayerState.upcoming:
        trailing = Text('لسه', style: AppTextStyles.caption);
        break;
      case PrayerState.open:
        trailing = _Chip(label: 'صلّيتها', onTap: () => onTapPrayer(i, false));
        break;
      case PrayerState.prayed:
        trailing = Row(mainAxisSize: MainAxisSize.min, children: [
          AppIcon(AppIcons.check, size: 13, stroke: 2.4, color: AppColors.gold),
          const SizedBox(width: 5),
          Text('صليت',
              style: AppTextStyles.caption.copyWith(color: AppColors.gold)),
        ]);
        break;
      case PrayerState.qada:
        trailing = _Chip(
          label: 'قضاء',
          filled: true,
          gold: true,
          onTap: () => onTapPrayer(i, true),
        );
        break;
      case PrayerState.missed:
        trailing = const SizedBox.shrink();
        break;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: Text(
              name,
              style: AppTextStyles.body.copyWith(
                color: s == PrayerState.upcoming
                    ? AppColors.textDim
                    : AppColors.textPrimary,
              ),
            ),
          ),
          trailing,
        ],
      ),
    );
  }
}

// ── السنن الرواتب ────────────────────────────────────────────────────────────

class _RawatibCard extends StatelessWidget {
  final Set<int> sets;
  final String day;
  final ValueChanged<int> onTap;

  const _RawatibCard({
    required this.sets,
    required this.day,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final rakahs = PrayerLog.rakahsOf(sets);
    return _Sec(
      title: 'السنن الرواتب',
      icon: AppIcons.star,
      note: 'لمسة لكل مجموعة — مفيش قضاء ولا دين هنا',
      children: [
        Row(children: [
          Expanded(
            child: Text('${countOnly(rakahs)} من ١٢ ركعة',
                style: AppTextStyles.body),
          ),
          Text(day, style: AppTextStyles.caption),
        ]),
        const SizedBox(height: 10),
        for (var i = 0; i < PrayerLog.rawatibLabels.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Expanded(
                  child: Text(PrayerLog.rawatibLabels[i],
                      style: AppTextStyles.body.copyWith(
                        color: sets.contains(i)
                            ? AppColors.textPrimary
                            : AppColors.textMuted,
                      )),
                ),
                if (sets.contains(i))
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    AppIcon(AppIcons.check,
                        size: 13, stroke: 2.4, color: AppColors.gold),
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () => onTap(i),
                      behavior: HitTestBehavior.opaque,
                      child: Text('صلّيتها',
                          style: AppTextStyles.caption
                              .copyWith(color: AppColors.gold)),
                    ),
                  ])
                else
                  _Chip(label: 'صلّيتها', onTap: () => onTap(i)),
              ],
            ),
          ),
      ],
    );
  }
}

// ── العادات ──────────────────────────────────────────────────────────────────

class _HabitsCard extends StatelessWidget {
  final List<Habit> habits;
  final Set<String> done;
  final bool editing;
  final VoidCallback onEditMode;
  final ValueChanged<String> onToggle;
  final VoidCallback onAdd;
  final ValueChanged<Habit> onRename;
  final ValueChanged<Habit> onDelete;

  const _HabitsCard({
    required this.habits,
    required this.done,
    required this.editing,
    required this.onEditMode,
    required this.onToggle,
    required this.onAdd,
    required this.onRename,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return _Sec(
      title: 'العادات',
      icon: AppIcons.sprout,
      note: 'اللي تكتبه بنفسك، ولمسة في اليوم',
      trailing: _Chip(
        label: editing ? 'خلصت' : 'تعديل',
        onTap: onEditMode,
      ),
      children: [
        if (habits.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text('مفيش عادات لسه — زوّد اللي يخصك',
                style: AppTextStyles.caption),
          ),
        for (final h in habits)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: editing ? () => onRename(h) : null,
                    child: Text(h.name, style: AppTextStyles.body),
                  ),
                ),
                if (editing)
                  GestureDetector(
                    onTap: () => onDelete(h),
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: AppIcon(AppIcons.trash2,
                          size: 16, stroke: 1.8, color: AppColors.textMuted),
                    ),
                  ),
                GestureDetector(
                  onTap: () => onToggle(h.id),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _done(h)
                          ? AppColors.gold.withOpacity(0.16)
                          : Colors.transparent,
                      border: Border.all(
                        color: _done(h) ? AppColors.gold : AppColors.border,
                        width: 1.2,
                      ),
                    ),
                    child: _done(h)
                        ? Center(
                            child: AppIcon(AppIcons.check,
                                size: 14, stroke: 2.4, color: AppColors.gold))
                        : null,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 6),
        GestureDetector(
          onTap: onAdd,
          behavior: HitTestBehavior.opaque,
          child: Row(children: [
            AppIcon(AppIcons.plus, size: 15, stroke: 2, color: AppColors.gold),
            const SizedBox(width: 6),
            Text('عادة جديدة',
                style: AppTextStyles.caption.copyWith(color: AppColors.gold)),
          ]),
        ),
      ],
    );
  }

  bool _done(Habit h) => done.contains(h.id);
}
