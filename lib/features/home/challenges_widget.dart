import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../features/reading/app_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../../core/ui/app_icons.dart';
import '../../shared/widgets/common_widgets.dart';
import '../../core/utils/arabic_numbers.dart';

class ChallengesWidget extends StatelessWidget {
  const ChallengesWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final log = state.todayLog;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: GlassCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('تحديات الختمة', style: AppTextStyles.headline3),
                AppIcon(AppIcons.trophy, size: 24, stroke: 1.8, color: AppColors.gold),
              ],
            ),
            const SizedBox(height: 16),
            
            _ChallengeItem(
              id: 'khatm_juz',
              title: 'ختم جزء كامل',
              description: arStr('اقرأ 20 صفحة اليوم'),
              isDone: log.completedChallenges.contains('khatm_juz'),
              onTap: () => state.toggleChallenge('khatm_juz'),
            ),
            _ChallengeItem(
              id: 'silet_rahm',
              title: 'صلة الرحم',
              description: 'اسأل على قريب أو زوره',
              isDone: log.completedChallenges.contains('silet_rahm'),
              onTap: () => state.toggleChallenge('silet_rahm'),
            ),
            _ChallengeItem(
              id: 'no_anger',
              title: 'يوم بلا غضب',
              description: 'تحكم في أعصابك طوال اليوم',
              isDone: log.completedChallenges.contains('no_anger'),
              onTap: () => state.toggleChallenge('no_anger'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChallengeItem extends StatelessWidget {
  final String id;
  final String title;
  final String description;
  final bool isDone;
  final VoidCallback onTap;

  const _ChallengeItem({required this.id, required this.title, required this.description, required this.isDone, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDone 
              ? [AppColors.goldDark.withOpacity(0.3), AppColors.gold.withOpacity(0.1)]
              : [AppColors.surface.withOpacity(0.5), AppColors.surface.withOpacity(0.3)],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isDone ? AppColors.gold : AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isDone ? AppColors.gold : AppColors.border,
                shape: BoxShape.circle,
              ),
              child: AppIcon(
                isDone ? AppIcons.trophy : AppIcons.circle,
                color: isDone ? Colors.white : AppColors.textMuted,
                size: 20,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTextStyles.body.copyWith(fontWeight: FontWeight.bold)),
                  Text(description, style: AppTextStyles.caption),
                ],
              ),
            ),
            if (isDone)
              AppIcon(AppIcons.check, color: AppColors.gold, size: 20),
          ],
        ),
      ),
    );
  }
}
