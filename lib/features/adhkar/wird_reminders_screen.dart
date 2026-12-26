import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_icons.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../shared/widgets/common_widgets.dart';
import '../prayer/prayer_service.dart';
import 'adhkar_models.dart';
import 'adhkar_service.dart';
import 'wird_reminder_service.dart';
import 'wird_reminder_store.dart';

/// تنبيهات الورد: كل بند بيتقفل ويتفتح لوحده، وكل واحد ليه وقته بالنسبة
/// لوقت الصلاة بتاع المستخدم.
///
/// مفيش ساعة ثابتة هنا: «بعد الفجر» معناها بعد فجر المكان اللي هو فيه.
class WirdRemindersScreen extends StatefulWidget {
  const WirdRemindersScreen({super.key});

  @override
  State<WirdRemindersScreen> createState() => _WirdRemindersScreenState();
}

class _WirdRemindersScreenState extends State<WirdRemindersScreen> {
  WirdReminderSettings _settings = const WirdReminderSettings();
  bool _ready = false;

  /// حدود التقديم والتأخير، والخطوة بينهم.
  static const int _minOffset = -30;
  static const int _maxOffset = 60;
  static const int _step = 5;

  static String offsetLabel(int m) {
    if (m == 0) return 'مع وقت الصلاة';
    final amount = durationWords(m);
    return m < 0 ? 'قبل $amount' : 'بعد $amount';
  }

  /// «دقيقة واحدة» / «دقيقتين» / «خمس دقائق» / «١٥ دقيقة».
  ///
  /// لحد عشر دقايق بنكتبها بالكلام: «بعد ٥ دقائق» جنب «بعد ١٥ دقيقة» بتخلي
  /// الـ٥ تبان صفر. فوق العشرة الرقم بحرفين ومفيهوش لبس.
  static String _minutes(int n) {
    const words = <String>[
      '',
      'دقيقة واحدة',
      'دقيقتين',
      'ثلاث دقائق',
      'أربع دقائق',
      'خمس دقائق',
      'ست دقائق',
      'سبع دقائق',
      'ثماني دقائق',
      'تسع دقائق',
      'عشر دقائق',
    ];
    if (n >= 1 && n < words.length) return words[n];
    return '${arNum(n)} دقيقة';
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await AdhkarService.load();
    final s = await WirdReminderStore.load();
    if (!mounted) return;
    setState(() {
      _settings = s;
      _ready = true;
    });
  }

  Future<void> _toggle(AdhkarWirdItem w, bool on) async {
    final s = await WirdReminderStore.setEnabled(w.id, on);
    if (!mounted) return;
    setState(() => _settings = s);
    await PrayerService.rescheduleWirdReminders();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        duration: const Duration(seconds: 2),
        content: Text(on ? 'اتفتح تنبيه ${w.title}' : 'اتقفل تنبيه ${w.title}'),
      ));
  }

  Future<void> _offset(AdhkarWirdItem w, int minutes) async {
    final s = await WirdReminderStore.setOffset(w.id, minutes);
    if (!mounted) return;
    setState(() => _settings = s);
    await PrayerService.rescheduleWirdReminders();
  }

  @override
  Widget build(BuildContext context) {
    final items =
        AdhkarService.categories.wird.where((w) => w.notify).toList();

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('تنبيهات الورد'),
        backgroundColor: AppColors.bg,
      ),
      body: !_ready
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                Row(children: [
                  AppIcon(AppIcons.bell,
                      size: 16, stroke: 1.8, color: AppColors.gold),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'التنبيهات على مواقيت الصلاة بتاعتك، مش على ساعة ثابتة.',
                      style: AppTextStyles.caption,
                    ),
                  ),
                ]),
                const SizedBox(height: 14),
                if (items.isEmpty)
                  Text('مفيش بنود عليها تنبيه في ملف الورد.',
                      style: AppTextStyles.bodyMuted),
                for (final w in items) ...[
                  _ReminderCard(
                    item: w,
                    enabled: _settings.isOn(w),
                    offset: _settings.offsetFor(w),
                    onToggle: (on) => _toggle(w, on),
                    onOffset: (m) => _offset(w, m),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
    );
  }
}

class _ReminderCard extends StatelessWidget {
  final AdhkarWirdItem item;
  final bool enabled;
  final int offset;
  final ValueChanged<bool> onToggle;
  final ValueChanged<int> onOffset;

  const _ReminderCard({
    required this.item,
    required this.enabled,
    required this.offset,
    required this.onToggle,
    required this.onOffset,
  });

  @override
  Widget build(BuildContext context) => GlassCard(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.title,
                        style: AppTextStyles.body.copyWith(
                            fontSize: 15, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(
                      item.tally
                          ? 'من غير عدد محدد، بيتعدّ مع كل مرة'
                          : item.perPrayer
                              ? 'بعد كل فرض، خمس مرات في اليوم'
                              : 'مرة في اليوم',
                      style: AppTextStyles.caption,
                    ),
                  ],
                ),
              ),
              // التباين هنا مقصود: المفتوح ذهبي مصمت والمقفول رمادي باهت،
              // فالحالة بتتقري من اللون مش من مكان الزرار.
              Switch(
                value: enabled,
                onChanged: onToggle,
                thumbColor: WidgetStateProperty.resolveWith((states) =>
                    states.contains(WidgetState.selected)
                        ? AppColors.bg
                        : AppColors.textMuted),
                trackColor: WidgetStateProperty.resolveWith((states) =>
                    states.contains(WidgetState.selected)
                        ? AppColors.gold
                        : AppColors.surface2.withOpacity(0.9)),
                trackOutlineColor: WidgetStateProperty.resolveWith((states) =>
                    states.contains(WidgetState.selected)
                        ? AppColors.gold
                        : AppColors.border),
              ),
            ]),
            if (enabled) ...[
              const SizedBox(height: 10),
              Row(children: [
                Text('وقت التنبيه', style: AppTextStyles.caption),
                const Spacer(),
                _StepButton(
                  icon: AppIcons.circleMinus,
                  onTap: offset > _WirdRemindersScreenState._minOffset
                      ? () => onOffset(offset - _WirdRemindersScreenState._step)
                      : null,
                ),
                SizedBox(
                  width: 104,
                  child: Text(
                    _WirdRemindersScreenState.offsetLabel(offset),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppColors.gold,
                    ),
                  ),
                ),
                _StepButton(
                  icon: AppIcons.circlePlus,
                  onTap: offset < _WirdRemindersScreenState._maxOffset
                      ? () => onOffset(offset + _WirdRemindersScreenState._step)
                      : null,
                ),
              ]),
            ],
          ],
        ),
      );
}

/// زرار زيادة أو نقصان في وقت التنبيه.
class _StepButton extends StatelessWidget {
  final AppIcons icon;
  final VoidCallback? onTap;
  const _StepButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 34,
          height: 34,
          child: Center(
            child: AppIcon(
              icon,
              size: 22,
              stroke: 1.7,
              color: onTap == null ? AppColors.textDim : AppColors.gold,
            ),
          ),
        ),
      );
}
