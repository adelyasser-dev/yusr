import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/hijri.dart';
import '../../core/ui/app_icons.dart';
import '../../shared/widgets/common_widgets.dart';
import '../reading/app_state.dart';
import 'weekly_report.dart';
import '../../shared/services/day_boundary.dart';

/// تقرير الأسبوع كصورة: آخر سبعة أيام من سجلاته هو، من غير أي حاجة خاصة.
class WeeklyReportScreen extends StatefulWidget {
  const WeeklyReportScreen({super.key});

  @override
  State<WeeklyReportScreen> createState() => _WeeklyReportScreenState();
}

class _WeeklyReportScreenState extends State<WeeklyReportScreen> {
  final GlobalKey _cardKey = GlobalKey();
  bool _busy = false;

  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final boundary =
          _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) throw StateError('card not painted');
      final image = await boundary.toImage(pixelRatio: 3.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) throw StateError('no png bytes');
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/yusr_week.png');
      await file.writeAsBytes(bytes.buffer.asUint8List());
      await Share.shareXFiles([XFile(file.path)], text: 'تقرير الأسبوع من يَسِر');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('مش قادر أجهّز الصورة، جرّب تاني'),
        ));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final report = WeeklyReport.build(
      logs: state.logs,
      today: DayBoundary.todayDate(),
      streak: state.streak,
    );

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        elevation: 0,
        title: Text('تقرير الأسبوع', style: AppTextStyles.headline3),
        leading: IconButton(
          icon: AppIcon(AppIcons.chevronRight,
              size: 20, color: AppColors.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        child: Column(children: [
          RepaintBoundary(
            key: _cardKey,
            child: WeekCard(report: report),
          ),
          const SizedBox(height: 18),
          GoldBtn(
            label: _busy ? 'بجهّز الصورة…' : 'شارك التقرير',
            iconGlyph: AppIcons.download,
            onTap: _busy ? null : _share,
          ),
        ]),
      ),
    );
  }
}

/// الكارت نفسه. منفصل عشان يتصوّر لوحده.
class WeekCard extends StatelessWidget {
  final WeeklyReport report;
  const WeekCard({super.key, required this.report});

  String _range() {
    final a = report.from;
    final b = report.to;
    final month = gregorianMonths[b.month - 1];
    if (a.month == b.month) {
      return '${arabicDigits(a.day)} – ${arabicDigits(b.day)} $month ${arabicDigits(b.year)}';
    }
    return '${arabicDigits(a.day)} ${gregorianMonths[a.month - 1]} – '
        '${arabicDigits(b.day)} $month';
  }

  @override
  Widget build(BuildContext context) {
    final maxBar = report.maxBarPages;

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Text('يَسِر',
              style: AppTextStyles.headline3.copyWith(color: AppColors.gold)),
          const Spacer(),
          Text('تقرير الأسبوع', style: AppTextStyles.caption),
        ]),
        const SizedBox(height: 2),
        Text(_range(), style: AppTextStyles.caption),
        const SizedBox(height: 16),
        Center(
          child: Column(children: [
            Text(arabicDigits(report.totalPages),
                style: AppTextStyles.headline1.copyWith(
                    color: AppColors.gold, fontSize: 46, height: 1.1)),
            Text('صفحة في ٧ أيام', style: AppTextStyles.bodyMuted),
          ]),
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 84,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final d in report.days)
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(d.pages == 0 ? '' : arabicDigits(d.pages),
                          style: AppTextStyles.caption
                              .copyWith(color: AppColors.textMuted)),
                      const SizedBox(height: 3),
                      Container(
                        height: maxBar == 0
                            ? 4
                            : (4 + 44 * (d.pages / maxBar)).clamp(4, 48),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          color: d.pages == 0 ? AppColors.surface2 : AppColors.gold,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(d.short,
                          style: AppTextStyles.caption
                              .copyWith(color: AppColors.textDim)),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Divider(color: AppColors.divider, height: 1),
        const SizedBox(height: 14),
        Row(children: [
          _fact('${arabicDigits(report.daysRead)}/٧', 'أيام قراءة'),
          _fact(arabicDigits(report.avgPages), 'معدّل يومي'),
          _fact(arabicDigits(report.bestPages), 'أحسن يوم'),
          _fact(arabicDigits(report.streak), 'مداومة'),
        ]),
        if (report.byPrayer.isNotEmpty) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final e in report.byPrayer.entries)
                if (e.value > 0)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      '${WeeklyReport.prayerLabel(e.key)} ${arabicDigits(e.value)}',
                      style: AppTextStyles.caption,
                    ),
                  ),
            ],
          ),
        ],
      ]),
    );
  }

  Widget _fact(String value, String label) => Expanded(
        child: Column(children: [
          Text(value,
              style: AppTextStyles.headline3.copyWith(color: AppColors.gold)),
          const SizedBox(height: 2),
          Text(label, style: AppTextStyles.caption, textAlign: TextAlign.center),
        ]),
      );
}
