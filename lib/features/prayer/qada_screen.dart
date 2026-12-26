import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_icons.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../shared/services/day_boundary.dart';
import 'prayer_log.dart';

/// شاشة قضاء الفوائت: فاضل كام فائتة في كل صلاة، والإجمالي، وآخر قضاء.
///
/// العدّاد بيتزوّد لوحده لما وقت الصلاة يخلص من غير تسجيل (`PrayerLog.accrue`)،
/// وبيتقضى بالزر الشمال (نقصان) أو بتسجيل القضاء في شريط الصلوات. الزيادة
/// بإيد المستخدم موجودة عشان الفائتة اللي فاتت قبل ما الميزة تبدأ.
class QadaScreen extends StatefulWidget {
  const QadaScreen({super.key});

  @override
  State<QadaScreen> createState() => _QadaScreenState();
}

class _QadaScreenState extends State<QadaScreen> {
  List<int> _fawaet = const [0, 0, 0, 0, 0];
  DateTime? _lastQada;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final f = await PrayerLog.accrue();
    final last = await PrayerLog.lastQadaAt();
    if (!mounted) return;
    setState(() {
      _fawaet = f;
      _lastQada = last;
      _ready = true;
    });
  }

  Future<void> _change(int i, int delta) async {
    await PrayerLog.addFawaet(i, delta);
    final f = await PrayerLog.fawaet();
    final last = await PrayerLog.lastQadaAt();
    if (!mounted) return;
    setState(() {
      _fawaet = f;
      _lastQada = last;
    });
  }

  @override
  Widget build(BuildContext context) {
    final total = PrayerLog.totalFawaet(_fawaet);
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        title: const Text('قضاء الفوائت'),
        iconTheme: IconThemeData(color: AppColors.textPrimary),
      ),
      body: !_ready
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 40),
              children: [
                _Summary(total: total, lastQada: _lastQada),
                const SizedBox(height: 14),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.divider),
                  ),
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                  child: Column(
                    children: [
                      for (var i = 0; i < 5; i++) ...[
                        if (i > 0)
                          Divider(color: AppColors.divider, height: 1),
                        _PrayerCounterRow(
                          name: PrayerLog.names[i],
                          count: _fawaet[i],
                          onPlus: () => _change(i, 1),
                          onMinus: () => _change(i, -1),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'العدّاد بيتزوّد لوحده لما وقت الصلاة يخلص من غير تسجيل، '
                  'وبينقص لما تسجّل القضاء. الزيادة والنقصان بإيدك للفائتة '
                  'اللي قبل ما تحسب.',
                  style: AppTextStyles.caption.copyWith(height: 1.7),
                ),
              ],
            ),
    );
  }
}

class _Summary extends StatelessWidget {
  final int total;
  final DateTime? lastQada;

  const _Summary({required this.total, required this.lastQada});

  @override
  Widget build(BuildContext context) {
    final last = lastQada;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        gradient: AppColors.cardGradient,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('فاضل من الفوائت',
                        style: AppTextStyles.bodyMuted),
                    const SizedBox(height: 4),
                    Text(
                      total == 0 ? 'مفيش' : arNum(total),
                      style: total == 0
                          ? AppTextStyles.headline2
                          : AppTextStyles.goldMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      total == 0
                          ? 'مفيش فوائت مسجّلة — الحمد لله.'
                          : total == 1
                              ? 'صلاة واحدة'
                              : total == 2
                                  ? 'صلاتين'
                                  : '${countOnly(total)} صلوات',
                      style: AppTextStyles.caption,
                    ),
                  ],
                ),
              ),
              AppIcon(AppIcons.rotateCcw,
                  size: 34, stroke: 1.6, color: AppColors.gold.withOpacity(0.8)),
            ],
          ),
          const SizedBox(height: 12),
          Divider(color: AppColors.divider, height: 1),
          const SizedBox(height: 10),
          Text(
            last == null
                ? 'مفيش قضاء مسجّل لسه.'
                : 'آخر قضاء: ${arDate(DayBoundary.keyOfDate(last))}',
            style: AppTextStyles.caption,
          ),
        ],
      ),
    );
  }
}

class _PrayerCounterRow extends StatelessWidget {
  final String name;
  final int count;
  final VoidCallback onPlus;
  final VoidCallback onMinus;

  const _PrayerCounterRow({
    required this.name,
    required this.count,
    required this.onPlus,
    required this.onMinus,
  });

  @override
  Widget build(BuildContext context) {
    final has = count > 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              name,
              style: AppTextStyles.body.copyWith(
                fontWeight: FontWeight.w600,
                color: has ? AppColors.textPrimary : AppColors.textMuted,
              ),
            ),
          ),
          Text(
            arNum(count),
            style: AppTextStyles.body.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: has ? AppColors.gold : AppColors.textDim,
            ),
          ),
          const SizedBox(width: 10),
          _Round(
            icon: AppIcons.circleMinus,
            enabled: has,
            onTap: has ? onMinus : null,
            label: 'قضيت $name',
          ),
          const SizedBox(width: 6),
          _Round(
            icon: AppIcons.circlePlus,
            enabled: true,
            onTap: onPlus,
            label: 'فائتة $name',
          ),
        ],
      ),
    );
  }
}

/// زرار دايرة ٣٦×٣٦ — أقل من كده بيفوّت على الصغير.
class _Round extends StatelessWidget {
  final AppIcons icon;
  final bool enabled;
  final VoidCallback? onTap;
  final String label;

  const _Round({
    required this.icon,
    required this.enabled,
    required this.onTap,
    required this.label,
  });

  @override
  Widget build(BuildContext context) => Semantics(
        label: label,
        button: true,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: SizedBox(
            width: 36,
            height: 36,
            child: Center(
              child: AppIcon(
                icon,
                size: 22,
                stroke: 1.7,
                color: enabled ? AppColors.gold : AppColors.border,
              ),
            ),
          ),
        ),
      );
}
