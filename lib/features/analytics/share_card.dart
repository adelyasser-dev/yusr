import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_icons.dart';
import '../reading/app_state.dart';
import '../../core/utils/arabic_numbers.dart';

/// بطاقة المشاركة: مقاس ثابت 360×480 (بتتصوّر 3x = 1080×1440، مقاس
/// مناسب لواتساب)، وإطار ذهبي مزدوج زي المصحف.
class ShareCard extends StatelessWidget {
  final AppState state;

  /// النيّة خاصة: مش بتظهر على البطاقة إلا لو المستخدم فعّلها للمشاركة دي
  /// بالذات. الافتراضي مقفول وبيترجع مقفول كل مرة.
  final bool showIntention;

  static const double cardWidth = 360;
  static const double cardHeight = 480;

  const ShareCard({
    super.key,
    required this.state,
    this.showIntention = false,
  });

  @override
  Widget build(BuildContext context) {
    final rs = state.planStatus;
    final pct = (rs.progress * 100).round();
    final day = rs.currentDay;
    final days = rs.totalDays;

    return Container(
      width: cardWidth,
      height: cardHeight,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: AppColors.headerGradient.colors,
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      padding: const EdgeInsets.all(10),
      child: Container(
        decoration: BoxDecoration(
          border:
              Border.all(color: AppColors.gold.withOpacity(0.75), width: 1.6),
        ),
        padding: const EdgeInsets.all(5),
        child: Container(
          decoration: BoxDecoration(
            border:
                Border.all(color: AppColors.gold.withOpacity(0.28), width: 0.9),
          ),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── الترويسة
              Row(
                children: [
                  Text('يَسِر',
                      style: TextStyle(
                        fontFamily: AppTheme.uiFont,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: AppColors.gold,
                        height: 1.2,
                        leadingDistribution: TextLeadingDistribution.even,
                      )),
                  const Spacer(),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.gold,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      day > 0 ? 'يوم ${arNum(day)} من ${arNum(days)}' : 'لم تبدأ',
                      style: TextStyle(
                        fontFamily: AppTheme.uiFont,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppColors.bg,
                        height: 1.2,
                        leadingDistribution: TextLeadingDistribution.even,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(state.planName,
                  style: TextStyle(
                    fontFamily: AppTheme.uiFont,
                    fontSize: 12,
                    color: AppColors.textMuted,
                    height: 1.2,
                    leadingDistribution: TextLeadingDistribution.even,
                  )),
              if (showIntention &&
                  (state.khatmaIntention ?? '').isNotEmpty) ...[
                const SizedBox(height: 5),
                Text(state.khatmaIntention!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 13,
                      color: AppColors.goldLight,
                      height: 1.5,
                    )),
              ],

              const Spacer(),

              // ── الرينج
              Center(
                child: SizedBox(
                  width: 168,
                  height: 168,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 168,
                        height: 168,
                        child: CircularProgressIndicator(
                          value: rs.progress.clamp(0.0, 1.0),
                          strokeWidth: 11,
                          strokeCap: StrokeCap.round,
                          backgroundColor: AppColors.border,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(AppColors.gold),
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(arStr('$pct٪'),
                              style: TextStyle(
                                fontFamily: AppTheme.uiFont,
                                fontSize: 38,
                                fontWeight: FontWeight.bold,
                                color: AppColors.goldLight,
                                height: 1.15,
                                leadingDistribution:
                                    TextLeadingDistribution.even,
                              )),
                          Text('من الخطة',
                              style: TextStyle(
                                fontFamily: AppTheme.uiFont,
                                fontSize: 11,
                                color: AppColors.textMuted,
                                height: 1.2,
                              )),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const Spacer(),

              // ── الأرقام
              Row(
                children: [
                  _Cell(
                      icon: AppIcons.bookOpen,
                      value: arStr('${state.todayLog.totalPages}'),
                      label: 'صفحة اليوم'),
                  _Divider(),
                  _Cell(
                      icon: AppIcons.mushaf,
                      value: arStr('${state.allPages}'),
                      label: 'إجمالي الصفحات'),
                  _Divider(),
                  _Cell(
                      icon: AppIcons.flame,
                      value: arStr('${state.streak}'),
                      label: 'يوم متتابع'),
                ],
              ),

              const SizedBox(height: 14),
              Container(height: 1, color: AppColors.gold.withOpacity(0.18)),
              const SizedBox(height: 10),
              Text('جعل الله قراءتنا في ميزان الحسنات',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: AppTheme.uiFont,
                    fontSize: 11,
                    color: AppColors.textMuted,
                    height: 1.3,
                  )),
              const SizedBox(height: 4),
              const SizedBox(height: 6),
              Text(AppConstants.copyright,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: AppTheme.uiFont,
                    fontSize: 9,
                    color: AppColors.textMuted,
                    height: 1.3,
                  )),
              Text('#ختم_القرآن #يسر',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: AppTheme.uiFont,
                    fontSize: 10,
                    color: AppColors.gold.withOpacity(0.75),
                    height: 1.3,
                  )),
            ],
          ),
        ),
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  final AppIcons icon;
  final String value;
  final String label;

  const _Cell({required this.icon, required this.value, required this.label});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(
          children: [
            AppIcon(icon, size: 18, color: AppColors.gold),
            const SizedBox(height: 6),
            Text(value,
                style: TextStyle(
                  fontFamily: AppTheme.uiFont,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                  height: 1.2,
                  leadingDistribution: TextLeadingDistribution.even,
                )),
            const SizedBox(height: 2),
            Text(label,
                style: TextStyle(
                  fontFamily: AppTheme.uiFont,
                  fontSize: 10,
                  color: AppColors.textMuted,
                  height: 1.2,
                )),
          ],
        ),
      );
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
        width: 1,
        height: 44,
        color: AppColors.gold.withOpacity(0.18),
      );
}
