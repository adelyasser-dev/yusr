import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'app_icons.dart';

/// درجات تكبير الخط في التطبيق: أربع درجات، ومصدر واحد.
///
/// المصحف والأذكار بيقروا من هنا — فمستحيل يختلفوا مع الوقت. ١.٠ معناها
/// «زي خط التليفون»: التطبيق بيحترم إعداد حجم الخط في النظام، والدرجة دي
/// بتتضرب فيه بدل ما تستبدله، فاللي مكبّر خط تليفونه مايتصغّرش علينا.
const List<double> kFontScaleSteps = <double>[0.85, 1.0, 1.15, 1.3];

/// الدرجة اللي بعد [current] في اتجاه [dir] (+1 تكبير، -1 تصغير).
/// لو القيمة مش من الدرجات (إعداد قديم) بتتقرب لأقرب درجة الأول.
double nextFontScale(double current, int dir) {
  var i = kFontScaleSteps.indexOf(current);
  if (i < 0) {
    i = 0;
    for (var k = 0; k < kFontScaleSteps.length; k++) {
      if ((kFontScaleSteps[k] - current).abs() <
          (kFontScaleSteps[i] - current).abs()) {
        i = k;
      }
    }
  }
  return kFontScaleSteps[(i + dir).clamp(0, kFontScaleSteps.length - 1)];
}

/// مفتاح تكبير/تصغير الخط: سالب، حرف «أ» بمقاس الدرجة الحالية، زائد.
///
/// نفس الشكل في المصحف والأذكار، والحرف بيكبر مع الدرجة عشان تشوف
/// النتيجة على المفتاح نفسه قبل ما تقرا.
class FontScalePill extends StatelessWidget {
  final double scale;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final String minusLabel;
  final String plusLabel;

  const FontScalePill({
    super.key,
    required this.scale,
    required this.onMinus,
    required this.onPlus,
    this.minusLabel = 'تصغير الخط',
    this.plusLabel = 'تكبير الخط',
  });

  @override
  Widget build(BuildContext context) {
    final canMinus = scale > kFontScaleSteps.first + 0.001;
    final canPlus = scale < kFontScaleSteps.last - 0.001;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.surface.withOpacity(0.88),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _FontStep(
            key: const Key('fontScaleMinus'),
            icon: AppIcons.circleMinus,
            enabled: canMinus,
            label: minusLabel,
            onTap: onMinus,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Text(
              'أ',
              style: TextStyle(
                color: canPlus ? AppColors.gold : AppColors.textMuted,
                fontSize: 13 + (scale - 1.0) * 10,
                fontWeight: FontWeight.bold,
                height: 1.2,
                leadingDistribution: TextLeadingDistribution.even,
              ),
            ),
          ),
          _FontStep(
            key: const Key('fontScalePlus'),
            icon: AppIcons.circlePlus,
            enabled: canPlus,
            label: plusLabel,
            onTap: onPlus,
          ),
        ],
      ),
    );
  }
}

class _FontStep extends StatelessWidget {
  final AppIcons icon;
  final bool enabled;
  final String label;
  final VoidCallback onTap;

  const _FontStep({
    super.key,
    required this.icon,
    required this.enabled,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: enabled,
        label: label,
        child: GestureDetector(
          onTap: enabled ? onTap : null,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: AppIcon(
              icon,
              size: 17,
              color: enabled ? AppColors.gold : AppColors.textDim,
            ),
          ),
        ),
      );
}

/// شريط تحت شاشة القراءة فيه مفتاح حجم الخط.
///
/// بياخد مساحته من الشاشة (مش طايف فوق النص)، فمستحيل يغطي كلمة أو عدّاد،
/// وبيبان دايمًا من غير ما تلمس حاجة. [compact] للعرض الأفقي: الطول هناك
/// غالي فالشريط بيترفع شوية.
class FontScaleBar extends StatelessWidget {
  final double scale;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final String label;
  final String minusLabel;
  final String plusLabel;
  final bool compact;

  const FontScaleBar({
    super.key,
    required this.scale,
    required this.onMinus,
    required this.onPlus,
    this.label = 'حجم الخط',
    this.minusLabel = 'تصغير الخط',
    this.plusLabel = 'تكبير الخط',
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: AppColors.navBar,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        padding: EdgeInsets.fromLTRB(
          16,
          compact ? 3 : 7,
          16,
          (compact ? 3 : 7) + MediaQuery.paddingOf(context).bottom,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label, style: AppTextStyles.caption),
            const SizedBox(width: 12),
            FontScalePill(
              scale: scale,
              onMinus: onMinus,
              onPlus: onPlus,
              minusLabel: minusLabel,
              plusLabel: plusLabel,
            ),
          ],
        ),
      );
}
