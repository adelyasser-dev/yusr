import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_icons.dart';
import '../reading/app_state.dart';
import '../../core/utils/arabic_numbers.dart';

/// شيت الإضافة السريعة: اللي بيقرأ ورق بيسجّل صفحاته من الرئيسية في ثانية،
/// من غير ما يفتح شاشة التسجيل الكاملة. بيبدأ بالعدد والصلاة اللي بيستخدمهم
/// عادةً، فمعظم المرات دوسة واحدة وخلاص.
Future<void> showQuickLogSheet(BuildContext context, AppState state) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _QuickLogSheet(state: state),
  );
}

class _QuickLogSheet extends StatefulWidget {
  final AppState state;
  const _QuickLogSheet({required this.state});

  @override
  State<_QuickLogSheet> createState() => _QuickLogSheetState();
}

class _QuickLogSheetState extends State<_QuickLogSheet> {
  late int    _pages  = widget.state.lastManualPages;
  late String _prayer = widget.state.lastManualPrayer;
  bool _saving = false;

  static const _quickPages = <int>[1, 2, 4, 8, 20];

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final err = await widget.state.logManualSession(
      pages: _pages, prayer: _prayer, durationSecs: 0);
    if (!mounted) return;
    Navigator.pop(context);
    messenger.showSnackBar(SnackBar(
      content: Text(err ?? 'تم تسجيل ${pagesCount(_pages)} — بارك الله فيك'),
      backgroundColor: err == null ? AppColors.emerald : AppColors.danger,
    ));
  }

  @override
  Widget build(BuildContext context) {
    // في الوضع الأفقي الشيت أطول من الشاشة، فبيتمرّر بدل ما يتقص.
    // الطولي زي ما هو: المحتوى بياخد قدّه بالظبط.
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.92),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(color: AppColors.border),
          ),
          padding: EdgeInsets.fromLTRB(
              20, 10, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
        // مقبض الشيت
        Container(
          width: 40, height: 4,
          decoration: BoxDecoration(
            color: AppColors.border,
            borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(height: 16),

        Row(children: [
          AppIcon(AppIcons.plus, size: 20, stroke: 2, color: AppColors.gold),
          const SizedBox(width: 8),
          Text('إضافة سريعة', style: AppTextStyles.headline3),
          const Spacer(),
          Text('قرأت ورق؟', style: AppTextStyles.caption),
        ]),
        const SizedBox(height: 18),

        // ── عدد الصفحات
        Text('كام صفحة؟', style: AppTextStyles.bodyMuted),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          _StepButton(
            icon: AppIcons.circleMinus,
            onTap: _pages > 1 ? () => setState(() => _pages--) : null),
          SizedBox(
            width: 110,
            child: Text(arStr('$_pages'),
                textAlign: TextAlign.center,
                style: AppTextStyles.goldBig.copyWith(fontSize: 44)),
          ),
          _StepButton(
            icon: AppIcons.circlePlus,
            onTap: _pages < AppConstants.quranPages
                ? () => setState(() => _pages++)
                : null),
        ]),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            for (final n in _quickPages)
              _Chip(
                label: arStr('$n'),
                selected: _pages == n,
                onTap: () => setState(() => _pages = n)),
          ],
        ),
        const SizedBox(height: 20),

        // ── الصلاة
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Text('بعد صلاة:', style: AppTextStyles.bodyMuted),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final entry in AppConstants.prayerNames.entries)
              _Chip(
                label: entry.value,
                selected: _prayer == entry.key,
                onTap: () => setState(() => _prayer = entry.key)),
          ],
        ),
        const SizedBox(height: 22),

        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _saving ? null : _save,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.gold,
              foregroundColor: AppColors.isDark ? AppColors.bg : Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              elevation: 0,
            ),
            child: Text('سجّل ${pagesCount(_pages)}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          ),
        ),
        const SizedBox(height: 6),
        Text('التسجيل الكامل بالتفاصيل من كارت «تسجيل يدوي»',
            style: AppTextStyles.caption),
            ]),
          ),
        ),
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  final AppIcons icon;
  final VoidCallback? onTap;
  const _StepButton({required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 44, height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.gold.withOpacity(onTap == null ? 0.05 : 0.12),
            shape: BoxShape.circle,
            border: Border.all(
                color: AppColors.gold.withOpacity(onTap == null ? 0.15 : 0.5)),
          ),
          child: AppIcon(icon, size: 20, stroke: 2,
              color: onTap == null ? AppColors.textMuted : AppColors.gold),
        ),
      );
}

class _Chip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Chip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.gold.withOpacity(0.18)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
                color: selected ? AppColors.gold : AppColors.border),
          ),
          child: Text(label,
              style: TextStyle(
                fontFamily: AppTheme.uiFont,
                fontSize: 13,
                color: selected ? AppColors.goldLight : AppColors.textMuted,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
              )),
        ),
      );
}
