import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_icons.dart';
import '../../shared/widgets/common_widgets.dart';

class AdvancedStreakWidget extends StatelessWidget {
  final int streak;

  const AdvancedStreakWidget({super.key, required this.streak});

  String _getStreakMessage() {
    if (streak == 0) return 'ابدأ قراءتك اليوم';
    if (streak < 3) return 'بداية جيدة، استمر';
    if (streak < 7) return 'تقدم ممتاز';
    if (streak < 15) return 'أنت في المسار الصحيح';
    if (streak < 30) return 'استمرارية استثنائية';
    return 'أسطوري، أنت ملهم للآخرين';
  }

  /// لون واحد من بالِت التطبيق بدل الأزرق والبرتقالي والبنفسجي.
  Color _getStreakColor() =>
      streak == 0 ? AppColors.textMuted : AppColors.gold;

  @override
  Widget build(BuildContext context) {
    final color = _getStreakColor();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: GlassCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('السلسلة المتواصلة', style: AppTextStyles.headline3),
                      const SizedBox(height: 2),
                      Text(_getStreakMessage(), style: AppTextStyles.caption),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        color.withOpacity(0.22),
                        color.withOpacity(0.06),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: color.withOpacity(0.7)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIcon(AppIcons.flame, size: 20, stroke: 1.8, color: color),
                      const SizedBox(width: 8),
                      Text(
                        '${arNum(streak)}',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: color,
                          height: 1.1,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            if (streak > 0) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(arStr('التقدم نحو 30 يوم'), style: AppTextStyles.caption),
                  Text(arStr('${((streak / 30) * 100).toStringAsFixed(0)}%'),
                      style: AppTextStyles.caption),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (streak / 30).clamp(0, 1),
                  minHeight: 8,
                  backgroundColor: AppColors.border,
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                ),
              ),
              const SizedBox(height: 18),
            ],

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _MilestoneItem(
                    label: arStr('3 أيام'),
                    icon: AppIcons.sprout,
                    isCompleted: streak >= 3),
                _MilestoneItem(
                    label: arStr('7 أيام'),
                    icon: AppIcons.flame,
                    isCompleted: streak >= 7),
                _MilestoneItem(
                    label: arStr('15 يوم'),
                    icon: AppIcons.star,
                    isCompleted: streak >= 15),
                _MilestoneItem(
                    label: arStr('30 يوم'),
                    icon: AppIcons.crown,
                    isCompleted: streak >= 30),
              ],
            ),

            if (streak == 0)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.emerald.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.emerald.withOpacity(0.6)),
                  ),
                  child: Row(
                    children: [
                      AppIcon(AppIcons.sparkles,
                          size: 18, stroke: 1.8, color: AppColors.emerald),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'اقرأ اليوم لبدء سلسلتك الأولى',
                          style: AppTextStyles.caption
                              .copyWith(color: AppColors.emerald),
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
}

class _MilestoneItem extends StatelessWidget {
  final String label;
  final AppIcons icon;
  final bool isCompleted;

  const _MilestoneItem({
    required this.label,
    required this.icon,
    required this.isCompleted,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isCompleted
                ? AppColors.gold.withOpacity(0.16)
                : AppColors.surface.withOpacity(0.5),
            shape: BoxShape.circle,
            border: Border.all(
              color: isCompleted ? AppColors.gold : AppColors.border,
              width: isCompleted ? 1.4 : 1,
            ),
          ),
          child: AppIcon(
            isCompleted ? AppIcons.check : icon,
            size: 20,
            stroke: isCompleted ? 2.2 : 1.8,
            color: isCompleted ? AppColors.gold : AppColors.textMuted,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: isCompleted ? AppColors.gold : AppColors.textMuted,
          ),
        ),
      ],
    );
  }
}
