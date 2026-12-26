import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_icons.dart';
import '../../core/ui/yusr_tile.dart';
import '../../core/utils/arabic_numbers.dart';

// ── Glass Card ────────────────────────────────────────────────────────────────
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double? width;
  final VoidCallback? onTap;
  final Gradient? gradient;

  const GlassCard({
    super.key,
    required this.child,
    this.padding  = const EdgeInsets.all(16),
    this.width,
    this.onTap,
    this.gradient,
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      width: width,
      padding: padding,
      decoration: BoxDecoration(
        gradient: gradient ?? AppColors.cardGradient,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border, width: 1),
        boxShadow: [
          BoxShadow(
            color: AppColors.emerald.withOpacity(0.08),
            blurRadius: 20, spreadRadius: 2),
        ],
      ),
      child: child,
    ),
  );
}

// ── Gold Progress Ring ────────────────────────────────────────────────────────
class ProgressRing extends StatelessWidget {
  final double value; // 0–1
  final String label;
  final String sublabel;
  final double size;
  final double strokeWidth;

  const ProgressRing({
    super.key,
    required this.value,
    required this.label,
    this.sublabel  = '',
    this.size      = 120,
    this.strokeWidth = 8,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size, height: size,
    child: Stack(
      alignment: Alignment.center,
      children: [
        SizedBox(
          width: size, height: size,
          child: CircularProgressIndicator(
            value: value.clamp(0, 1),
            strokeWidth: strokeWidth,
            backgroundColor: AppColors.border,
            valueColor: AlwaysStoppedAnimation<Color>(AppColors.gold),
            strokeCap: StrokeCap.round,
          ),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label,
              style: TextStyle(
                fontFamily: AppTheme.uiFont,
                fontSize: size * 0.24,
                fontWeight: FontWeight.bold,
                color: AppColors.gold,
                height: 1.15,
                leadingDistribution: TextLeadingDistribution.even,
              )),
            if (sublabel.isNotEmpty)
              Text(sublabel,
                style: TextStyle(
                  fontFamily: AppTheme.uiFont,
                  fontSize: size * 0.085,
                  color: AppColors.textMuted,
                  height: 1.2,
                )),
          ],
        ),
      ],
    ),
  );
}

// ── Gold Progress Bar ─────────────────────────────────────────────────────────
class GoldBar extends StatelessWidget {
  final double value;
  final double height;
  const GoldBar({super.key, required this.value, this.height = 8});

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(height),
    child: LinearProgressIndicator(
      value: value.clamp(0, 1),
      minHeight: height,
      backgroundColor: AppColors.borderLight,
      valueColor: AlwaysStoppedAnimation<Color>(AppColors.goldLight),
    ),
  );
}

// ── Stat Tile ─────────────────────────────────────────────────────────────────
class StatTile extends StatelessWidget {
  final AppIcons icon;
  final String value;
  final String label;
  final Color? valueColor;

  const StatTile({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) => Container(
    // ١١ بدل ١٤: على ٣٦٠ نقطة الكارت كان بيطفح ٣.٤ بكسل لتحت.
    padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
    decoration: BoxDecoration(
      gradient: AppColors.cardGradient,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppIcon(icon, size: 24, stroke: 1.7, color: AppColors.gold),
        const SizedBox(height: 6),
        Text(value,
          style: TextStyle(
            fontFamily: AppTheme.uiFont,
            fontSize: 28,
            color: valueColor ?? AppColors.gold,
            fontWeight: FontWeight.bold,
            height: 1.2,
            leadingDistribution: TextLeadingDistribution.even,
          )),
        const SizedBox(height: 5),
        Text(label,
          style: AppTextStyles.caption,
          textAlign: TextAlign.center),
      ],
    ),
  );
}

// ── Section Header ────────────────────────────────────────────────────────────
class SectionHeader extends StatelessWidget {
  final String text;
  const SectionHeader(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
    child: Row(
      children: [
        Expanded(child: Divider(color: AppColors.border)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(text, style: AppTextStyles.caption),
        ),
        Expanded(child: Divider(color: AppColors.border)),
      ],
    ),
  );
}

// ── Countdown Box ─────────────────────────────────────────────────────────────
class CBox extends StatelessWidget {
  final int    value;
  final String label;
  const CBox({super.key, required this.value, required this.label});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(arStr('$value'),
          style: TextStyle(
            fontFamily: 'Amiri', fontSize: 38,
            color: AppColors.gold, fontWeight: FontWeight.bold, height: 1)),
        const SizedBox(height: 4),
        Text(label, style: AppTextStyles.caption),
      ],
    ),
  );
}

// ── Gold Button ───────────────────────────────────────────────────────────────
class GoldBtn extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool loading;
  final bool outlined;
  final String? icon;
  final AppIcons? iconGlyph;

  const GoldBtn({
    super.key,
    required this.label,
    this.onTap,
    this.loading  = false,
    this.outlined = false,
    this.icon,
    this.iconGlyph,
  });

  @override
  Widget build(BuildContext context) => ElevatedButton(
    onPressed: loading ? null : onTap,
    style: ElevatedButton.styleFrom(
      backgroundColor: outlined ? Colors.transparent : AppColors.gold,
      foregroundColor: outlined ? AppColors.gold : AppColors.bg,
      side: outlined ? BorderSide(color: AppColors.gold) : null,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 24),
      elevation: 0,
    ),
    child: loading
        ? SizedBox(
            width: 20, height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2, color: AppColors.bg))
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (iconGlyph != null) ...[
                AppIcon(iconGlyph!,
                    size: 19,
                    stroke: 2.1,
                    color: outlined ? AppColors.gold : AppColors.bg),
                const SizedBox(width: 8),
              ] else if (icon != null) ...[
                Text(icon!, style: const TextStyle(fontSize: 16)),
                const SizedBox(width: 8),
              ],
              Text(label,
                style: const TextStyle(
                  fontWeight: FontWeight.bold, fontSize: 15)),
            ],
          ),
  );
}

// ── Status Banner ─────────────────────────────────────────────────────────────
class StatusBanner extends StatelessWidget {
  final String message;
  final bool   isGood;
  const StatusBanner({
    super.key,
    required this.message,
    required this.isGood,
  });

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
    decoration: BoxDecoration(
      color: (isGood ? AppColors.success : AppColors.danger).withOpacity(0.15),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: (isGood ? AppColors.success : AppColors.danger).withOpacity(0.4)),
    ),
    child: Row(
      children: [
        AppIcon(isGood ? AppIcons.check : AppIcons.alertTriangle,
            size: 18,
            stroke: 2.0,
            color: isGood ? AppColors.emerald : AppColors.gold),
        const SizedBox(width: 10),
        Expanded(child: Text(message,
          style: TextStyle(
            fontSize: 13,
            color: isGood ? AppColors.emeraldLight : AppColors.warning,
          ))),
      ],
    ),
  );
}

// ── Settings Group ────────────────────────────────────────────────────────────
class SettingsGroup extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const SettingsGroup({super.key, required this.title, required this.children});

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
    decoration: BoxDecoration(
      gradient: AppColors.cardGradient,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.isDark
              ? const Color(0x22000000)
              : const Color(0x0F9C7622),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(18), topRight: Radius.circular(18)),
        ),
        width: double.infinity,
        child: Text(title, style: AppTextStyles.caption),
      ),
      ...children,
    ]),
  );
}

// ── Settings Row ─────────────────────────────────────────────────────────────
class SettingsRow extends StatelessWidget {
  final AppIcons icon;
  final String label;
  final String? desc;
  final Widget trailing;

  /// سطر تحت الصف نفسه (تحذير، أو إجراء مطلوب). اختياري، ومابيغيّرش
  /// أي صف موجود.
  final Widget? footer;
  const SettingsRow({
    super.key,
    required this.icon,
    required this.label,
    this.desc,
    required this.trailing,
    this.footer,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // نفس كارت التطبيق الواحد — الإعدادات مش استثناء في الشكل.
      YusrTile(
        icon: icon,
        title: label,
        subtitle: desc,
        trailing: trailing,
        subtitleMaxLines: 3,
      ),
      if (footer != null)
        Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 10), child: footer!),
      Divider(height: 1, thickness: 1, color: AppColors.divider),
    ],
  );
}
