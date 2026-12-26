import 'package:flutter/material.dart';
import 'share_card.dart';
import 'weekly_report_screen.dart';
import 'worship_tab.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import '../../features/reading/app_state.dart';
import '../../shared/models/models.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../../core/ui/app_icons.dart';
import '../../shared/widgets/common_widgets.dart';
import '../../core/utils/arabic_numbers.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});
  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

// ── Shell ────────────────────────────────────────────────────────────────────
class _AnalyticsScreenState extends State<AnalyticsScreen> {
  final _shareKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final stats = state.analytics;

    return Column(children: [
      _ShareBanner(state: state),
      Expanded(
        child: WorshipTab(
          footer: RepaintBoundary(
            key: _shareKey,
            child: _ShareCard(state: state, stats: stats),
          ),
        ),
      ),
    ]);
  }
}

// ── Share Banner ──────────────────────────────────────────────────────────────
class _ShareBanner extends StatefulWidget {
  final AppState state;
  const _ShareBanner({required this.state});
  @override
  State<_ShareBanner> createState() => _ShareBannerState();
}

class _ShareBannerState extends State<_ShareBanner> {
  bool _sharing = false;

  Future<void> _openShareSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.bg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _ShareSheet(state: widget.state),
    );
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: _openShareSheet,
        child: Container(
          margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            gradient: AppColors.shareBar,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(children: [
            AppIcon(AppIcons.share2,
                size: 20, stroke: 1.8, color: AppColors.gold),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('شارك عبادتك',
                        style: AppTextStyles.body.copyWith(
                            fontWeight: FontWeight.bold,
                            color: AppColors.goldLight)),
                    Text('ابعث بطاقة جميلة', style: AppTextStyles.caption),
                  ]),
            ),
            _sharing
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: AppColors.gold))
                : AppIcon(AppIcons.chevronLeft,
                    color: AppColors.gold, size: 16),
          ]),
        ),
      );
}

// ── Share Sheet ───────────────────────────────────────────────────────────────
/// معاينة البطاقة + زر المشاركة. البطاقة بتتصوّر من نفس الحدود اللي
/// المستخدم شايفها، عشان اللي يتبعت هو اللي في المعاينة بالظبط.
class _ShareSheet extends StatefulWidget {
  final AppState state;
  const _ShareSheet({required this.state});
  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  final GlobalKey _cardKey = GlobalKey();
  bool _busy = false;

  /// مقفول دايمًا في البداية، ومش بيتحفظ في أي مكان: كل بطاقة بتشارك
  /// باختيار جديد من المستخدم.
  bool _showIntention = false;

  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final boundary =
          _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) throw StateError('card not painted');
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) throw StateError('no png bytes');
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/khatma_share.png');
      await file.writeAsBytes(byteData.buffer.asUint8List());
      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'إحصائياتي في يَسِر\n#ختم_القرآن',
      );
      if (mounted) Navigator.of(context).maybePop();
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
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(height: 14),
              Text('بطاقة المشاركة',
                  style:
                      AppTextStyles.body.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: RepaintBoundary(
                  key: _cardKey,
                  child: ShareCard(
                    state: widget.state,
                    showIntention: _showIntention,
                  ),
                ),
              ),
              if ((widget.state.khatmaIntention ?? '').isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 4, 6, 4),
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('إظهار النيّة على البطاقة',
                              style: AppTextStyles.caption
                                  .copyWith(color: AppColors.textPrimary)),
                          const SizedBox(height: 2),
                          Text('خاصة — بتظهر في الصورة دي بس',
                              style:
                                  AppTextStyles.caption.copyWith(fontSize: 10)),
                        ],
                      ),
                    ),
                    Switch(
                      value: _showIntention,
                      activeColor: AppColors.gold,
                      trackOutlineColor:
                          WidgetStatePropertyAll(AppColors.border),
                      onChanged: (v) => setState(() => _showIntention = v),
                    ),
                  ]),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _busy ? null : _share,
                  icon: _busy
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: AppColors.bg))
                      : AppIcon(AppIcons.share2, size: 18, color: AppColors.bg),
                  label: Text(_busy ? 'بجهّز الصورة…' : 'مشاركة'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.gold,
                    foregroundColor: AppColors.bg,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    // بنقفل الشيت الأول وبعدين نفتح التقرير على نفس الملّاح،
                    // عشان ميفضلش مفتوح تحت الشاشة الجديدة.
                    final nav = Navigator.of(context);
                    nav.pop();
                    nav.push(MaterialPageRoute<void>(
                        builder: (_) => const WeeklyReportScreen()));
                  },
                  icon: AppIcon(AppIcons.chartColumn,
                      size: 18, color: AppColors.gold),
                  label: const Text('تقرير الأسبوع'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.gold,
                    side: BorderSide(color: AppColors.border),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}
// ── Share Card ────────────────────────────────────────────────────────────────
class _ShareCard extends StatelessWidget {
  final AppState state;
  final AnalyticsSummary stats;
  const _ShareCard({required this.state, required this.stats});

  @override
  Widget build(BuildContext context) {
    final rs = state.planStatus;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: AppColors.headerGradient.colors),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border, width: 1.5),
      ),
      child: Column(children: [
        // Header
        Row(children: [
          AppIcon(AppIcons.moon, size: 20, stroke: 1.8, color: AppColors.gold),
          const SizedBox(width: 8),
          Expanded(
              child: Text('يَسِر',
                  style: AppTextStyles.headline3
                      .copyWith(color: AppColors.goldLight))),
          if (rs.currentDay > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                  color: AppColors.gold,
                  borderRadius: BorderRadius.circular(20)),
              child: Text(arStr('يوم ${arNum(rs.currentDay)}'),
                  style: TextStyle(
                      fontSize: 11,
                      color: AppColors.bg,
                      fontWeight: FontWeight.bold)),
            ),
        ]),

        const SizedBox(height: 14),
        Divider(color: AppColors.border),
        const SizedBox(height: 14),

        // Big stats
        Row(children: [
          _BStat(AppIcons.bookOpen, arStr('${stats.totalPages}'), 'صفحة'),
          _Vd(),
          // صفر ختمة مش بيتكتب صفر: «أول ختمة» أصدق وأدفأ.
          _BStat(
              AppIcons.trophy,
              stats.khatmatDone == 0 ? '—' : arStr('${stats.khatmatDone}'),
              stats.khatmatDone == 0 ? 'أول ختمة' : 'ختمة'),
          _Vd(),
          _BStat(AppIcons.zap, arStr('${stats.avgPagesPerDay.round()}'), 'صفحة/يوم'),
        ]),

        const SizedBox(height: 14),

        // Progress
        Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('تقدّم هدف ${khatmasCount(state.settings.targetKhatm)}',
                style: AppTextStyles.caption),
            Text(arStr('${stats.completionPct.toStringAsFixed(1)}%'),
                style: TextStyle(
                    color: AppColors.gold,
                    fontWeight: FontWeight.bold,
                    fontSize: 13)),
          ]),
          const SizedBox(height: 6),
          GoldBar(value: stats.completionPct / 100, height: 7),
        ]),

        const SizedBox(height: 14),
        Divider(color: AppColors.border),
        const SizedBox(height: 10),

        Text('جعل الله قراءتنا في ميزان الحسنات',
            style: TextStyle(
                fontFamily: 'Amiri', fontSize: 13, color: AppColors.textMuted)),
        const SizedBox(height: 4),
        Text('#ختم_القرآن  #يسر',
            style: TextStyle(fontSize: 10, color: AppColors.textDim)),
      ]),
    );
  }
}

class _BStat extends StatelessWidget {
  final AppIcons e;
  final String v, l;
  const _BStat(this.e, this.v, this.l);
  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          AppIcon(e, size: 20, stroke: 1.8, color: AppColors.gold),
          const SizedBox(height: 4),
          Text(v,
              style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 26,
                  color: AppColors.gold,
                  fontWeight: FontWeight.bold,
                  height: 1)),
          Text(l, style: AppTextStyles.caption),
        ]),
      );
}

class _Vd extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
      width: 1,
      height: 50,
      color: AppColors.border,
      margin: const EdgeInsets.symmetric(horizontal: 8));
}
