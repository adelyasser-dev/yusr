import 'package:flutter/material.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/core/ui/app_icons.dart';

/// تصميم شاشة التنبيه الكاملة للصلاة — للعرض بس، مش متوصّلة بأي إشعار.
///
/// الفكرة: شاشة واحدة كبيرة، اسم الصلاة والوقت هو أول حاجة العين تشوفها،
/// زرار واحد واضح يوقف الأذان، والتأجيل تحته كحاجة تانية مش منافسة.
class PrayerAlarmScreenDesign extends StatelessWidget {
  final String prayerName;
  final String timeLabel;
  final String wirdLine;
  final bool isDark;

  const PrayerAlarmScreenDesign({
    super.key,
    required this.prayerName,
    required this.timeLabel,
    required this.wirdLine,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? AppColors.mushafChrome : AppColors.bg;
    final primary = isDark ? AppColors.goldLight : AppColors.gold;

    return Scaffold(
      backgroundColor: bg,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDark
                ? [AppColors.mushafChrome, const Color(0xFF06120C)]
                : [AppColors.bg, AppColors.bg],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 8, 28, 20),
            child: Column(
              children: [
                const Spacer(flex: 2),
                // حلقة رقيقة حوالين الهلال — علامة التطبيق نفسها، مش زخرفة زيادة.
                Container(
                  width: 104,
                  height: 104,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: primary.withValues(alpha: 0.35), width: 1.2),
                  ),
                  child: Center(
                    child: AppIcon(AppIcons.moon,
                        size: 46, color: primary, stroke: 1.4),
                  ),
                ),
                const SizedBox(height: 30),
                // مفيش letterSpacing هنا: بيقطّع وصل الحروف العربية.
                Text('مواقيت الصلاة',
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.textMuted)),
                const SizedBox(height: 12),
                Text(
                  prayerName,
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 62,
                    height: 1.45,
                    color: primary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  timeLabel,
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'حان وقت صلاة $prayerName',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body.copyWith(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.78)
                          : AppColors.textPrimary),
                ),
                const SizedBox(height: 8),
                Text(wirdLine,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodyMuted),
                const Spacer(flex: 2),
                // الزرار الوحيد الكبير: إيقاف الأذان.
                SizedBox(
                  width: double.infinity,
                  height: 58,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: LinearGradient(colors: [
                        primary,
                        isDark ? AppColors.gold : AppColors.goldLight,
                      ]),
                    ),
                    child: Center(
                      child: Text(
                        'إيقاف الأذان',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: isDark
                              ? AppColors.mushafChrome
                              : const Color(0xFF1B1A16),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () {},
                  child: Text(
                    'تأجيل ١٠ دقايق',
                    style: TextStyle(
                        fontSize: 14, color: AppColors.textMuted),
                  ),
                ),
                const SizedBox(height: 4),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
