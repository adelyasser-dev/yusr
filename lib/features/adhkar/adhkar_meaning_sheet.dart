import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import 'adhkar_models.dart';

/// شيت «المعنى والفضل»: معنى الذكر بكلام بسيط، وفضله، وتخريجه، ودرجته.
///
/// كل حقل بيظهر بس لو فيه محتوى. الدرجة والتخريج منقولين من حاشية الكتاب؛
/// لو الحاشية ماقالتش درجة، الحقل مابيظهرش — مابنخترعش درجة.
Future<void> showAdhkarMeaningSheet(BuildContext context, AdhkarItem item) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => AdhkarMeaningSheet(item: item),
  );
}

class AdhkarMeaningSheet extends StatelessWidget {
  final AdhkarItem item;
  const AdhkarMeaningSheet({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final meaning = item.meaning;
    final fadl = item.fadl;
    final source = item.source ?? item.citation;
    final grade = item.grade;

    return Container(
      constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.82),
      decoration: BoxDecoration(
        color: AppColors.bg2,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        border: Border.all(color: AppColors.border),
      ),
      child: SafeArea(
        top: false,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text('المعنى والفضل',
                      style: AppTextStyles.headline3
                          .copyWith(color: AppColors.goldLight)),
                ),
                if (grade != null) _GradeChip(grade: grade),
              ],
            ),
            const SizedBox(height: 14),
            if (meaning != null) ...[
              _Section(title: 'المعنى', body: meaning),
              const SizedBox(height: 14),
            ],
            if (fadl != null) ...[
              _Section(
                title: 'الفضل',
                body: fadl,
                bodyColor: AppColors.goldLight,
              ),
              const SizedBox(height: 14),
            ],
            if (source != null) ...[
              _Section(
                title: 'التخريج',
                body: source,
                small: true,
              ),
              const SizedBox(height: 10),
            ],
            if (grade != null && (item.gradeNote ?? '').isNotEmpty)
              Text(
                'الدرجة: $grade — ${item.gradeNote}',
                style: AppTextStyles.caption.copyWith(color: AppColors.textDim),
              ),
            if (meaning == null && fadl == null && source == null)
              Text('لسه مفيش معنى ولا تخريج للذكر ده.',
                  style: AppTextStyles.body
                      .copyWith(color: AppColors.textDim)),
          ],
        ),
      ),
    );
  }
}

class _GradeChip extends StatelessWidget {
  final String grade;
  const _GradeChip({required this.grade});

  Color get _color {
    switch (grade) {
      case 'صحيح':
        return AppColors.gold;
      case 'حسن':
        return AppColors.goldLight;
      default:
        return AppColors.textDim;
    }
  }

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          border: Border.all(color: _color.withValues(alpha: 0.6)),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(grade,
            style: AppTextStyles.caption
                .copyWith(color: _color, fontWeight: FontWeight.w600)),
      );
}

class _Section extends StatelessWidget {
  final String title;
  final String body;
  final Color? bodyColor;
  final bool small;
  const _Section({
    required this.title,
    required this.body,
    this.bodyColor,
    this.small = false,
  });

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: AppTextStyles.caption.copyWith(
                  color: AppColors.gold, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(
            body,
            style: (small ? AppTextStyles.caption : AppTextStyles.body)
                .copyWith(color: bodyColor ?? AppColors.textPrimary),
          ),
        ],
      );
}
