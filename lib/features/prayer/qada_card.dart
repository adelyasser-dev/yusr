import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_icons.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../shared/services/day_boundary.dart';
import '../../core/ui/yusr_tile.dart';
import '../../shared/widgets/common_widgets.dart';
import 'prayer_log.dart';

/// كارت قضاء الفوائت في تبويب العبادة: رقم لكل صلاة، وزيادة/نقصان من غير
/// ما تفتح الشاشة، وسطرين عن الإجمالي وآخر قضاء.
///
/// نفس الأرقام اللي في [QadaScreen] — الاتنين بيقروا من `PrayerLog` نفسه.
class QadaCard extends StatelessWidget {
  final List<int> fawaet;
  final DateTime? lastQada;
  final void Function(int i, int delta) onStep;
  final VoidCallback onOpen;

  const QadaCard({
    super.key,
    required this.fawaet,
    required this.lastQada,
    required this.onStep,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final total = PrayerLog.totalFawaet(fawaet);
    final last = lastQada;
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          YusrTile(
            icon: AppIcons.rotateCcw,
            title: 'قضاء الفوائت',
            subtitle: total == 0
                ? 'مفيش فوائت مسجّلة'
                : '${arNum(total)} فائتة · بيتزوّد لوحده لما الوقت يخلص',
            trailing: TextButton(
              onPressed: onOpen,
              child: Text('افتح', style: TextStyle(color: AppColors.gold)),
            ),
          ),
          const SizedBox(height: 4),
          for (var i = 0; i < 5; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      PrayerLog.names[i],
                      style: AppTextStyles.body.copyWith(
                        color: fawaet[i] > 0
                            ? AppColors.textPrimary
                            : AppColors.textMuted,
                      ),
                    ),
                  ),
                  Text(
                    arNum(fawaet[i]),
                    style: AppTextStyles.body.copyWith(
                      fontWeight: FontWeight.bold,
                      color: fawaet[i] > 0 ? AppColors.gold : AppColors.textDim,
                    ),
                  ),
                  const SizedBox(width: 2),
                  _Step(
                    icon: AppIcons.circleMinus,
                    onTap: fawaet[i] > 0 ? () => onStep(i, -1) : null,
                    label: 'قضيت ${PrayerLog.names[i]}',
                  ),
                  _Step(
                    icon: AppIcons.circlePlus,
                    onTap: () => onStep(i, 1),
                    label: 'فائتة ${PrayerLog.names[i]}',
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Divider(color: AppColors.divider, height: 1),
          const SizedBox(height: 4),
          _Line(
            label: 'الإجمالي',
            value: total == 0 ? 'مفيش فوائت' : '${arNum(total)} فائتة',
          ),
          _Line(
            label: 'آخر قضاء',
            value:
                last == null ? 'لسه مفيش' : arDate(DayBoundary.keyOfDate(last)),
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  final String label;
  final String value;
  const _Line({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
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

class _Step extends StatelessWidget {
  final AppIcons icon;
  final VoidCallback? onTap;
  final String label;

  const _Step({required this.icon, required this.onTap, required this.label});

  @override
  Widget build(BuildContext context) => Semantics(
        label: label,
        button: true,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: SizedBox(
            width: 32,
            height: 32,
            child: Center(
              child: AppIcon(
                icon,
                size: 19,
                stroke: 1.7,
                color: onTap == null ? AppColors.border : AppColors.gold,
              ),
            ),
          ),
        ),
      );
}
