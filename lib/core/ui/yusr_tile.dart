import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'app_icons.dart';

/// الكارت الواحد اللي كل الشاشات بتستخدمه: مربع أيقونة مدوّر، عنوان عربي
/// عريض، سطر شرح باهت تحته، وعنصر طرفي (سهم أو عدّاد أو chip).
///
/// الاختلاف بين الشاشات في المحتوى بس. مفيش منطق هنا — الكارت بياخد
/// [onTap] جاهز، واللي بيستخدمه هو اللي بيقرر يعمل إيه.
class YusrTile extends StatelessWidget {
  final AppIcons icon;
  final String title;

  /// السطر التاني: فايدة قصيرة مش حشو («٤٢ حديثًا»، «آخر قراءة امبارح»).
  final String? subtitle;

  /// السهم الافتراضي لو مفيش حاجة اتحددت.
  final Widget? trailing;

  final VoidCallback? onTap;

  /// كارت قائم بذاته (خلفية وحدود) ولا سطر جوه مجموعة؟
  final bool framed;

  /// خط فاصل تحت السطر — للسطور اللي جوه مجموعة.
  final bool divider;

  /// أبعاد السطر. [dense] للقوايم الطويلة.
  final bool dense;

  final Color? iconColor;

  /// عدد سطور الشرح. الإعدادات بتحتاج سطر زيادة لأن أوصافها أطول.
  final int subtitleMaxLines;

  const YusrTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.framed = false,
    this.divider = false,
    this.dense = false,
    this.iconColor,
    this.subtitleMaxLines = 2,
  });

  @override
  Widget build(BuildContext context) {
    final color = iconColor ?? AppColors.gold;
    final content = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: framed ? 14 : 14,
        vertical: dense ? 9 : (framed ? 12 : 11),
      ),
      child: Row(
        children: [
          Container(
            width: dense ? 34 : 40,
            height: dense ? 34 : 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(dense ? 10 : 12),
              border: Border.all(color: color.withValues(alpha: 0.22)),
            ),
            child: Center(
              child: AppIcon(icon,
                  size: dense ? 16 : 19, stroke: 1.8, color: color),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.body.copyWith(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: subtitleMaxLines,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption.copyWith(height: 1.45),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          trailing ??
              AppIcon(AppIcons.chevronLeft,
                  size: 14, stroke: 2, color: AppColors.gold, mirrorInRtl: true),
        ],
      ),
    );

    if (framed) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
            decoration: BoxDecoration(
              gradient: AppColors.cardGradient,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: content,
          ),
        ),
      );
    }

    return InkWell(
      onTap: onTap,
      child: Column(
        children: [
          content,
          if (divider)
            Divider(height: 1, thickness: 1, color: AppColors.divider),
        ],
      ),
    );
  }
}
