import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_icons.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../shared/models/spiritual_assistant_models.dart';
import '../../shared/services/spiritual_assistant_service.dart';
import '../../shared/widgets/common_widgets.dart';
import '../reading/app_state.dart';

/// الإنجازات — بتتحسب من حالة التطبيق، وبتتفتح تلقائياً بعد كل تسجيل
/// (الشيك بيحصل في AppState._persist).
class AchievementsWidget extends StatelessWidget {
  const AchievementsWidget({super.key});

  static List<Achievement> _definitions() => [
        Achievement(
          id: 'first_50_pages',
          title: 'البداية الموفقة',
          description: arStr('اقرأ 50 صفحة'),
          icon: AppIcons.bookOpen,
          type: 'pages',
          threshold: 50,
          unlockedAt: DateTime.now(),
        ),
        Achievement(
          id: 'quarter_khatm',
          title: 'ربع الختمة',
          description: 'أكملت ربع القرآن',
          icon: AppIcons.moon,
          type: 'pages',
          threshold: 151,
          unlockedAt: DateTime.now(),
        ),
        Achievement(
          id: 'half_khatm',
          title: 'نصف الختمة',
          description: 'أكملت نصف القرآن',
          icon: AppIcons.sparkles,
          type: 'pages',
          threshold: 302,
          unlockedAt: DateTime.now(),
        ),
        Achievement(
          id: 'first_khatm',
          title: 'ختمة كاملة',
          description: 'أكملت ختم القرآن',
          icon: AppIcons.trophy,
          type: 'khatm',
          threshold: AppConstants.quranPages,
          unlockedAt: DateTime.now(),
        ),
        Achievement(
          id: 'streak_5',
          title: 'خمس أيام متواصلة',
          description: arStr('قرأت 5 أيام متتالية'),
          icon: AppIcons.flame,
          type: 'streak',
          threshold: 5,
          unlockedAt: DateTime.now(),
        ),
        Achievement(
          id: 'streak_10',
          title: 'عشرة أيام متواصلة',
          description: arStr('قرأت 10 أيام متتالية'),
          icon: AppIcons.flame,
          type: 'streak',
          threshold: 10,
          unlockedAt: DateTime.now(),
        ),
        Achievement(
          id: 'streak_15',
          title: 'خمسة عشر يوماً',
          description: arStr('حافظت على الاستمرارية 15 يوماً'),
          icon: AppIcons.zap,
          type: 'streak',
          threshold: 15,
          unlockedAt: DateTime.now(),
        ),
      ];

  /// إيموجي الإنجاز في الموديل بيتبدّل بأيقونة من مجموعة التطبيق.
  static AppIcons iconFor(String id) {
    switch (id) {
      case 'first_50_pages':
        return AppIcons.bookOpen;
      case 'quarter_khatm':
        return AppIcons.star;
      case 'half_khatm':
        return AppIcons.khatma;
      case 'first_khatm':
        return AppIcons.trophy;
      case 'streak_5':
        return AppIcons.flame;
      case 'streak_10':
        return AppIcons.flame;
      case 'streak_15':
        return AppIcons.award;
      default:
        return AppIcons.star;
    }
  }

  @override
  Widget build(BuildContext context) {
    // بنقرأ المفتوح من التخزين في كل build — الحالة بتتغيّر بعد كل تسجيل.
    final unlocked = SpiritualAssistantService.loadAchievements();
    final all = _definitions();
    // اللي قرأ صفحات فعلًا مايتعرضش عليه «لسه مفيش إنجاز» — بنوريه أقرب
    // إنجاز ليه بدل الحالة الفاضية.
    final pages = context.watch<AppState>().allPages;
    final locked =
        all.where((a) => !unlocked.any((u) => u.id == a.id)).toList();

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
                Text('الإنجازات', style: AppTextStyles.headline3),
                Text(
                  '${arNum(unlocked.length)} من ${arNum(all.length)}',
                  style: AppTextStyles.caption,
                ),
              ],
            ),
            const SizedBox(height: 16),

            if (unlocked.isEmpty && pages == 0)
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.gold.withOpacity(0.08),
                          border: Border.all(
                              color: AppColors.gold.withOpacity(0.35)),
                        ),
                        child: AppIcon(AppIcons.trophy,
                            size: 28, stroke: 1.7, color: AppColors.gold),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'لسه مفيش إنجاز مفتوح',
                        style: AppTextStyles.headline3.copyWith(fontSize: 14),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        arStr('أول إنجاز بيفتح عند 50 صفحة'),
                        style: AppTextStyles.caption,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              )
            else if (unlocked.isEmpty) ...[
              Text('أقرب إنجاز ليك', style: AppTextStyles.caption),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: locked
                    .take(3)
                    .map((a) => _AchievementBadge(achievement: a, isLocked: true))
                    .toList(),
              ),
            ] else
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: unlocked
                    .map((a) => _AchievementBadge(achievement: a, isLocked: false))
                    .toList(),
              ),

            if (unlocked.isNotEmpty && locked.isNotEmpty) ...[
              const SizedBox(height: 20),
              Divider(color: AppColors.border),
              const SizedBox(height: 12),
              Text('الإنجازات القادمة', style: AppTextStyles.caption),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: locked
                    .take(3)
                    .map((a) => _AchievementBadge(achievement: a, isLocked: true))
                    .toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AchievementBadge extends StatelessWidget {
  final Achievement achievement;
  final bool isLocked;

  const _AchievementBadge({required this.achievement, required this.isLocked});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => showDialog<void>(
        context: context,
        builder: (_) =>
            _AchievementDialog(achievement: achievement, isLocked: isLocked),
      ),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: isLocked
              ? LinearGradient(colors: [
                  AppColors.surface.withOpacity(0.5),
                  AppColors.surface.withOpacity(0.3),
                ])
              : LinearGradient(colors: [
                  AppColors.goldDark.withOpacity(0.3),
                  AppColors.gold.withOpacity(0.1),
                ]),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: isLocked ? AppColors.border : AppColors.gold),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Opacity(
              opacity: isLocked ? 0.5 : 1,
              child: AppIcon(
                AchievementsWidget.iconFor(achievement.id),
                size: 28,
                stroke: 1.7,
                color: isLocked ? AppColors.textMuted : AppColors.gold,
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              width: 60,
              child: Text(
                achievement.title,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: isLocked ? AppColors.textMuted : AppColors.gold,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AchievementDialog extends StatelessWidget {
  final Achievement achievement;
  final bool isLocked;

  const _AchievementDialog({required this.achievement, required this.isLocked});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isLocked
                    ? AppColors.surface.withOpacity(0.5)
                    : AppColors.gold.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: AppIcon(
                AchievementsWidget.iconFor(achievement.id),
                size: 44,
                stroke: 1.6,
                color: isLocked ? AppColors.textMuted : AppColors.gold,
              ),
            ),
            const SizedBox(height: 16),
            Text(achievement.title,
                style: AppTextStyles.headline3, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(achievement.description,
                style: AppTextStyles.caption, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            if (isLocked)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'مقفل حالياً • الهدف: ${arNum(achievement.threshold)}',
                  style: AppTextStyles.caption,
                ),
              )
            else
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.emerald.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.emerald),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppIcon(AppIcons.check,
                        size: 16, stroke: 2.2, color: AppColors.emerald),
                    const SizedBox(width: 6),
                    Text('تم الحصول عليه',
                        style: AppTextStyles.caption
                            .copyWith(color: AppColors.emerald)),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            GoldBtn(label: 'حسناً', onTap: () => Navigator.pop(context)),
          ],
        ),
      ),
    );
  }
}
