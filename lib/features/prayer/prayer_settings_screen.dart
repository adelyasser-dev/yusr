import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../shared/services/prayer_widget_service.dart';
import '../reading/app_state.dart';
import '../sky/sky_screen.dart';
import 'prayer_clock.dart';
import 'prayer_methods.dart';
import 'prayer_times.dart';

/// إعدادات مواقيت الصلاة: الطريقة، تعديل الدقايق لكل صلاة، وصيغة الوقت.
///
/// كل تغيير بيتحفظ فورًا وبيعيد جدولة تنبيهات الصلاة والودجت، عشان اللي
/// بيشوفه المستخدم في الشاشة يبقى هو اللي هيوصله في التنبيه.
class PrayerSettingsScreen extends StatelessWidget {
  const PrayerSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.settings;
    final use24 = use24FromSetting(s.timeFormat);

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        title: const Text('مواقيت الصلاة'),
        iconTheme: IconThemeData(color: AppColors.textPrimary),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 40),
        children: [
          _sectionTitle('طريقة الحساب'),
          Container(
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.divider),
            ),
            child: Column(
              children: [
                // التلقائي: بيختار حسب دولة الجهاز من المنطقة الزمنية.
                InkWell(
                  onTap: () => state.setPrayerPreferences(auto: true),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 13),
                    child: Row(
                      children: [
                        Icon(
                          s.prayerMethodAuto
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                          size: 20,
                          color: s.prayerMethodAuto
                              ? AppColors.gold
                              : AppColors.textMuted,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('تلقائي حسب دولتي',
                                  style: AppTextStyles.body.copyWith(
                                      color: s.prayerMethodAuto
                                          ? AppColors.gold
                                          : AppColors.textPrimary)),
                              const SizedBox(height: 2),
                              Text(
                                !s.prayerMethodAuto
                                    ? 'مقفول — إنت اللي مختار الطريقة'
                                    : PrayerMethods.activeKnown
                                        ? 'دلوقتي: ${PrayerMethods.labelOf(PrayerMethods.active)}'
                                        : 'دولتك مش معروفة عندنا، فبنستخدم '
                                            '${PrayerMethods.labelOf(PrayerMethods.active)} — تقدر تختار بنفسك',
                                style: AppTextStyles.bodyMuted,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Divider(height: 1, color: AppColors.divider),
                for (final m in PrayerMethods.all)
                  _MethodRow(
                    method: m,
                    selected: !s.prayerMethodAuto && s.prayerMethod == m.key,
                    onTap: () => state.setPrayerPreferences(method: m.key),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '«تلقائي حسب دولتي» بيختار الطريقة الشائعة في بلدك من غير ما تسأل، '
            'وأول ما تختار طريقة بنفسك بيلتزم بيها. الطرق بتفرق عن بعضها دقيقة '
            'أو دقيقتين في بعض الأيام، وده طبيعي لاختلاف زوايا الحساب.',
            style: AppTextStyles.bodyMuted.copyWith(height: 1.7),
          ),

          const SizedBox(height: 22),
          _sectionTitle('تعديل الدقايق لكل صلاة'),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.divider),
            ),
            child: Column(
              children: [
                for (final p in _adjustRows)
                  _AdjustRow(
                    label: p.label,
                    minutes: s.prayerAdjustments[p.key] ?? 0,
                    use24: use24,
                    onChanged: (v) => state.setPrayerPreferences(
                      adjustments: {
                        ...s.prayerAdjustments,
                        p.key: v,
                      }..removeWhere((k, value) => value == 0),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'التعديل بيضيف أو يخصم دقايق من وقت الصلاة، زي ما بتظبط ساعة '
            'المسجد اللي جنبك. من −٣٠ لـ+٣٠ دقيقة.',
            style: AppTextStyles.bodyMuted.copyWith(height: 1.7),
          ),

          const SizedBox(height: 22),
          _sectionTitle('صيغة الوقت'),
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.divider),
            ),
            child: Row(
              children: [
                _FormatChoice(
                  label: '١٢ ساعة',
                  sample: formatPrayerClockHm(19, 13, use24: false),
                  selected: !use24,
                  onTap: () =>
                      state.setPrayerPreferences(timeFormat: kTimeFormat12),
                ),
                _FormatChoice(
                  label: '٢٤ ساعة',
                  sample: formatPrayerClockHm(19, 13, use24: true),
                  selected: use24,
                  onTap: () =>
                      state.setPrayerPreferences(timeFormat: kTimeFormat24),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'الصيغة دي بتتحكم في كل حاجة: مواقيت الصلاة، شاشة الأذان، التنبيه، '
            'وودجت الشاشة الرئيسية، ومواعيد تذكير الورد.',
            style: AppTextStyles.bodyMuted.copyWith(height: 1.7),
          ),

          const SizedBox(height: 24),
          _TodayPreview(use24: use24),
        ],
      ),
    );
  }

  static const List<({String key, String label})> _adjustRows = [
    (key: kFajrAdj, label: 'الفجر'),
    (key: kDhuhrAdj, label: 'الظهر'),
    (key: kAsrAdj, label: 'العصر'),
    (key: kMaghribAdj, label: 'المغرب'),
    (key: kIshaAdj, label: 'العشاء'),
  ];

  Widget _sectionTitle(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8, right: 4),
        child: Text(t,
            style: AppTextStyles.body.copyWith(
                fontWeight: FontWeight.w700, color: AppColors.gold)),
      );
}

class _MethodRow extends StatelessWidget {
  final PrayerMethod method;
  final bool selected;
  final VoidCallback onTap;

  const _MethodRow({
    required this.method,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                size: 20,
                color: selected ? AppColors.gold : AppColors.textMuted,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(method.label,
                          style: AppTextStyles.body.copyWith(
                              color: selected
                                  ? AppColors.gold
                                  : AppColors.textPrimary)),
                    ),
                    if (method.key == PrayerMethods.egyptian) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: AppColors.gold.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text('الافتراضي',
                            style: AppTextStyles.bodyMuted.copyWith(
                                fontSize: 11, color: AppColors.gold)),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

class _AdjustRow extends StatelessWidget {
  final String label;
  final int minutes;
  final bool use24;
  final ValueChanged<int> onChanged;

  const _AdjustRow({
    required this.label,
    required this.minutes,
    required this.use24,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    // بالكلام مش بالإشارة: «+٣» و«−٤» بيتقلبوا في العربي على حسب اتجاه السطر،
    // و«٣ زيادة» و«٤ أقل» مفيهمش لبس أبدًا.
    final value = minutes == 0
        ? 'بدون'
        : (minutes > 0
            ? '${arNum(minutes)} زيادة'
            : '${arNum(-minutes)} أقل');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(label, style: AppTextStyles.body)),
          // في العربي الزيادة على اليمين (أول حاجة العين تقع عليها)، والنقص
          // على الشمال.
          _step(Icons.add, minutes < 30, () => onChanged(minutes + 1)),
          SizedBox(
            width: 74,
            child: Text(value,
                textAlign: TextAlign.center,
                style: AppTextStyles.body.copyWith(
                    color: minutes == 0 ? AppColors.textMuted : AppColors.gold)),
          ),
          _step(Icons.remove, minutes > -30, () => onChanged(minutes - 1)),
        ],
      ),
    );
  }

  Widget _step(IconData icon, bool enabled, VoidCallback onTap) => SizedBox(
        width: 38,
        height: 34,
        child: IconButton(
          padding: EdgeInsets.zero,
          iconSize: 18,
          onPressed: enabled ? onTap : null,
          icon: Icon(icon,
              color: enabled ? AppColors.gold : AppColors.divider),
        ),
      );
}

class _FormatChoice extends StatelessWidget {
  final String label;
  final String sample;
  final bool selected;
  final VoidCallback onTap;

  const _FormatChoice({
    required this.label,
    required this.sample,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Expanded(
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
            margin: const EdgeInsets.all(2),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: selected ? AppColors.gold.withOpacity(0.14) : null,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                  color: selected ? AppColors.gold : Colors.transparent),
            ),
            child: Column(
              children: [
                Text(label,
                    style: AppTextStyles.body.copyWith(
                        color:
                            selected ? AppColors.gold : AppColors.textPrimary)),
                const SizedBox(height: 2),
                Text(sample, style: AppTextStyles.bodyMuted),
              ],
            ),
          ),
        ),
      );
}

/// أوقات النهاردة بالطريقة والصيغة الحالية، عشان التغيير يبان في وقته.
class _TodayPreview extends StatefulWidget {
  final bool use24;
  const _TodayPreview({required this.use24});

  @override
  State<_TodayPreview> createState() => _TodayPreviewState();
}

class _TodayPreviewState extends State<_TodayPreview> {
  PrayerTimes? _times;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  Future<void> _load() async {
    final s = context.read<AppState>().settings;
    final t = await PrayerWidgetService.todayTimes(
      method: s.prayerMethod,
      adjustments: s.prayerAdjustments,
    );
    if (mounted) setState(() => _times = t);
  }

  @override
  Widget build(BuildContext context) {
    final t = _times;
    if (t == null) return const SizedBox.shrink();
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => const SkyScreen()),
      ),
      child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('النهاردة',
                  style: AppTextStyles.body.copyWith(
                      color: AppColors.gold, fontWeight: FontWeight.w700)),
              const Spacer(),
              // الطريقة الفعّالة ظاهرة دايمًا جانب المعاينة، مش مستخبية فوق.
              Text(
                  PrayerMethods.labelOf(PrayerMethods.active) +
                      (context
                              .watch<AppState>()
                              .settings
                              .prayerMethodAuto
                          ? ' · تلقائي'
                          : ''),
                  style: AppTextStyles.bodyMuted.copyWith(fontSize: 12)),
            ],
          ),
          const SizedBox(height: 8),
          for (final p in t.five)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Expanded(child: Text(p.name, style: AppTextStyles.body)),
                  // الوقت في آخر السطر ومش بيتقصّر: لو المساحة ضاقت بيلف
                  // سطر تاني، واللاحقة (ص/م) تفضل مع الرقم.
                  Flexible(
                    child: Text(
                      formatPrayerClock(p.at, use24: widget.use24),
                      textAlign: TextAlign.end,
                      softWrap: true,
                      style: AppTextStyles.bodyMuted,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          // باب الشاشة الكاملة: سما كل صلاة بحساب مكان الشمس الحقيقي.
          Row(
            children: [
              Icon(Icons.wb_twilight, size: 15, color: AppColors.gold),
              const SizedBox(width: 6),
              Text(
                'شوف سما كل صلاة',
                style: AppTextStyles.bodyMuted
                    .copyWith(color: AppColors.gold, fontSize: 12.5),
              ),
              const Spacer(),
              Icon(Icons.chevron_left, size: 16, color: AppColors.textMuted),
            ],
          ),
        ],
      ),
      ),
    );
  }
}
