import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_icons.dart';
import '../../core/constants/app_constants.dart';
import '../../shared/widgets/common_widgets.dart';
import '../reading/app_state.dart';
import '../analytics/certificate_screen.dart';
import '../settings/intention_dialog.dart';

/// ختمات المستخدم الحقيقية: الختمة الشغّالة بتاريخ بدايتها، والختمات اللي
/// خلصت بتاريخ نهايتها — بدل رقم "ختمات مكتملة" من غير تواريخ.
class KhatmaHistoryWidget extends StatelessWidget {
  const KhatmaHistoryWidget({super.key});

  static String _fmt(DateTime d) =>
      arStr('${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}');

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final active = state.activeKhatma;
    final finished = state.finishedKhatmas;
    if (active == null && finished.isEmpty) return const SizedBox.shrink();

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
                Text('الختمات', style: AppTextStyles.headline3),
                Text('${khatmasCount(finished.length)} مكتملة',
                    style: AppTextStyles.caption),
              ],
            ),
            const SizedBox(height: 12),
            if (active != null) ...[
              GestureDetector(
                onTap: state.awaitingNextKhatma
                    ? null
                    : () => showIntentionDialog(context, state),
                child: _KhatmaRow(
                  icon: AppIcons.bookOpen,
                  title: state.awaitingNextKhatma
                      ? 'الختمة الجديدة'
                      : 'الختمة الحالية',
                  subtitle: state.awaitingNextKhatma
                      ? 'جاهزة تبدأ — ${arNum(0)} من ${arNum(AppConstants.quranPages)} صفحة'
                      : arStr('بدأت ${_fmt(active.startedAt)}'),
                  trailing: state.awaitingNextKhatma
                      ? ''
                      : '${pagesCount(active.pagesRead)}',
                  accent: AppColors.gold,
                  intention: state.awaitingNextKhatma ? null : active.intention,
                ),
              ),
              // الختمة الجديدة بتتفتح لوحدها بعد الختم؛ من غير الزرار ده كانت
              // بتقعد على ٠ صفحة ومحدش عارف إنها موجودة.
              if (state.awaitingNextKhatma) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: GoldBtn(
                    label: 'ابدأ الختمة',
                    iconGlyph: AppIcons.play,
                    onTap: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final warning = await state.startNextKhatma();
                      messenger.hideCurrentSnackBar();
                      messenger.showSnackBar(SnackBar(
                        content: Text(warning ??
                            'بدأت ختمة جديدة — ${pagesCount(state.targetPages)} في ${daysCount(state.planDays)}'),
                      ));
                    },
                  ),
                ),
              ],
              if (finished.isNotEmpty) const SizedBox(height: 10),
            ],
            for (var i = 0; i < finished.length && i < 3; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              _KhatmaRow(
                icon: AppIcons.khatma,
                title: 'ختمة مكتملة',
                subtitle: finished[i].finishedAt == null
                    ? arStr('بدأت ${_fmt(finished[i].startedAt)}')
                    : '${_fmt(finished[i].startedAt)} — ${_fmt(finished[i].finishedAt!)}',
                trailing: pagesCount(finished[i].pagesRead),
                actionLabel: kCertificateEnabled ? 'شهادة' : null,
                accent: AppColors.emerald,
                intention: finished[i].intention,
                onTap: kCertificateEnabled
                    ? () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => CertificateScreen(khatma: finished[i]),
                          ),
                        )
                    : null,
              ),
            ],
            if (finished.length > 3) ...[
              const SizedBox(height: 8),
              Text('+${arNum(finished.length - 3)} ختمة أقدم',
                  style: AppTextStyles.caption),
            ],
          ],
        ),
      ),
    );
  }
}

class _KhatmaRow extends StatelessWidget {
  final AppIcons icon;
  final String title;
  final String subtitle;
  final String trailing;
  final Color accent;
  final String? intention;
  final String? actionLabel;
  final VoidCallback? onTap;

  const _KhatmaRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.accent,
    this.intention,
    this.actionLabel,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final row = Row(
      children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: accent.withOpacity(0.12),
            border: Border.all(color: accent.withOpacity(0.55)),
          ),
          child: AppIcon(icon, size: 18, stroke: 1.8, color: accent),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: AppTextStyles.body
                      .copyWith(fontWeight: FontWeight.bold)),
              Text(subtitle, style: AppTextStyles.caption),
              if (intention != null && intention!.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(intention!,
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 13,
                        color: AppColors.goldLight,
                        height: 1.6,
                      )),
                ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(trailing,
                style: TextStyle(fontSize: 11, color: accent)),
            if (actionLabel != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(actionLabel!,
                    style: TextStyle(
                      fontSize: 9,
                      color: AppColors.gold.withOpacity(0.95),
                    )),
              ),
          ],
        ),
      ],
    );
    if (onTap == null) return row;
    return GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: row);
  }
}
