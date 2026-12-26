import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../../core/ui/app_icons.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/utils/date_utils.dart';
import '../../shared/widgets/common_widgets.dart';
import '../adhkar/adhkar_wird_screen.dart';
import '../../shared/models/models.dart';
import '../reading/app_state.dart';
import '../reading/digital/mushaf_screen.dart';
import '../hifz/hifz_screen.dart';
import '../reading/digital/quran_repository.dart';
import '../settings/plan_screen.dart';
import '../settings/settings_screen.dart';
import '../tasmee/tasmee_screen.dart';
import 'quick_log_sheet.dart';
import '../../shared/services/day_boundary.dart';

/// الجزء اللي فوق في «الرئيسية»: شريط الصلاة، كارت الورد، تلات دوسات،
/// وآية اليوم. الأربعة دول من موكاب ٠١، وباقي كروت الرئيسية زي ما هي تحتهم.

// ── كارت الورد ───────────────────────────────────────────────────────────────

/// ورد اليوم بحلقة تقدّم، وزرار واحد أساسي «سجّل ورد اليوم»، وواحد فرعي
/// بيكمّل من آخر صفحة.
class PlanCard extends StatelessWidget {
  final AppState state;
  final RamadanStatus rs;
  const PlanCard({super.key, required this.state, required this.rs});

  @override
  Widget build(BuildContext context) {
    final target = state.dailyTarget;
    final done = state.todayKhatmaPages.clamp(0, target);
    final ratio = target > 0 ? (done / target).clamp(0.0, 1.0) : 0.0;
    final pct = (ratio * 100).round();
    final page = state.currentPage;
    final planName = state.planName.trim();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: GlassCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(children: [
          Row(children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(
                      child: Text(
                        'يوم ${arNum(rs.currentDay)} من ${arNum(rs.totalDays)}'
                        '${planName.isEmpty || planName == 'الخطة' ? '' : ' · $planName'}',
                        style: AppTextStyles.caption,
                      ),
                    ),
                    _WeekDots(logs: state.logs, today: DateTime.now()),
                  ]),
                  const SizedBox(height: 4),
                  Text('ورد اليوم: ${arNum(done)} من ${arNum(target)} صفحة',
                      style: AppTextStyles.body
                          .copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  // رقم الختمة كاملة جنب رقم النهاردة: الاتنين بيتقروا من
                  // نفس السجل، والفرق بينهم هو اللي بيقول للمستخدم فاضل كام.
                  Text(
                      'الختمة: ${arNum(state.currentKhatmaPages)} من '
                      '${arNum(state.targetPages)} صفحة · '
                      'المتبقي ${arNum(state.remainingPages)}',
                      style: AppTextStyles.caption.copyWith(fontSize: 10)),
                  const SizedBox(height: 4),
                  Text(
                    page > 1
                        ? 'آخر صفحة وقفت عندها: ${arNum(page)}'
                        : 'لسه ما سجلتش — أول صفحة بتفتحلك من هنا',
                    style: AppTextStyles.caption.copyWith(fontSize: 10),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            ProgressRing(
              value: ratio,
              label: arStr('$pct') + '٪',
              sublabel: 'من وردك',
              size: 76,
              strokeWidth: 8,
            ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              flex: 3,
              child: ElevatedButton.icon(
                onPressed: () => showQuickLogSheet(context, state),
                icon: AppIcon(AppIcons.plus, size: 16, stroke: 2.2,
                    color: AppColors.bg),
                label: Text('سجّل ورد اليوم',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppColors.bg)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.gold,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            if (page > 1) ...[
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: OutlinedButton(
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                          builder: (_) => MushafScreen(startPage: page))),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: AppColors.gold.withOpacity(0.45)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text('أكمل من ${arNum(page)}',
                      style: TextStyle(color: AppColors.gold, fontSize: 12)),
                ),
              ),
            ],
          ]),
        ]),
      ),
    );
  }
}

// ── دوسات الرئيسية ──────────────────────────────────────────────────────────

/// أربع دوسات: خطة الورد · خطة الحفظ · تسميع · ورد الأذكار.
///
/// «الخطة» اتسمّت «خطة الورد» لما دخلت «خطة الحفظ» جنبها: خطتين في صف واحد
/// من غير تمييز بيبقوا خطة واحدة في عين المستخدم. الأربعة بعرض ٣٦٠ نقطة
/// بيدخلوا في صف واحد — في `home_today_test` اختبار بيقيس ده ويمنع أي قص
/// أو لف للنص.
class ActionChips extends StatelessWidget {
  const ActionChips({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Row(children: [
        _Chip(
          icon: AppIcons.khatma,
          label: 'خطة الورد',
          onTap: () => Navigator.push(context,
              MaterialPageRoute<void>(builder: (_) => const PlanScreen())),
        ),
        const SizedBox(width: 8),
        _Chip(
          icon: AppIcons.target,
          label: 'خطة الحفظ',
          onTap: () => Navigator.push(context,
              MaterialPageRoute<void>(builder: (_) => const HifzScreen())),
        ),
        const SizedBox(width: 8),
        _Chip(
          icon: AppIcons.activity,
          label: 'تسميع',
          onTap: () => Navigator.push(context,
              MaterialPageRoute<void>(builder: (_) => const TasmeeScreen())),
        ),
        const SizedBox(width: 8),
        _Chip(
          icon: AppIcons.star,
          label: 'ورد الأذكار',
          onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                  builder: (_) => const AdhkarWirdScreen())),
        ),
      ]),
    );
  }
}

class _Chip extends StatelessWidget {
  final AppIcons icon;
  final String label;
  final VoidCallback onTap;
  const _Chip({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => Expanded(
        child: GlassCard(
          onTap: onTap,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
          child: Column(children: [
            AppIcon(icon, size: 22, stroke: 1.8, color: AppColors.gold),
            const SizedBox(height: 6),
            // سطر واحد، ومفيش تصغير للخط: لو الكلمة مش داخلة، الاختبار
            // بيفشل بدل ما النص يتقص في صمت.
            Text(
              label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.visible,
              style: AppTextStyles.caption.copyWith(
                  fontSize: 11, color: AppColors.textPrimary),
            ),
          ]),
        ),
      );
}

// ── آية اليوم ────────────────────────────────────────────────────────────────

/// آية واحدة كل يوم، بنفس الترتيب لكل الناس في نفس اليوم: رقم الصفحة من
/// عدد أيام السنة، والآية من موضع اليوم جوه الصفحة. النص من `mushaf.dat`
/// نفسه — مش مكتوب بإيد ولا متعدّل.
class AyahCard extends StatefulWidget {
  const AyahCard({super.key});

  @override
  State<AyahCard> createState() => _AyahCardState();
}

class _AyahCardState extends State<AyahCard> {
  ({QuranVerse verse, int page})? _pick;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = QuranRepository.instance;
    if (!repo.isLoaded) {
      await repo.ensureLoaded();
    }
    if (!mounted) return;
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day)
            .difference(DateTime(now.year, 1, 1))
            .inDays;
    final page = repo.page((day % QuranRepository.pageCount) + 1);
    if (page.verses.isEmpty) return;
    setState(() {
      _pick = (verse: page.verses[day % page.verses.length], page: page.number);
    });
  }

  @override
  Widget build(BuildContext context) {
    final pick = _pick;
    if (pick == null) return const SizedBox.shrink();
    final verse = pick.verse;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: GlassCard(
        onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
                builder: (_) => MushafScreen(startPage: pick.page))),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('آية اليوم', style: AppTextStyles.caption),
          const SizedBox(height: 8),
          Text(
            verse.text,
            textAlign: TextAlign.center,
            style: AppTextStyles.quran(size: 20, color: AppColors.textPrimary, height: 1.9),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: Text(
                '${QuranRepository.surahName(verse.surah)} ${arNum(verse.ayah)}',
                style: AppTextStyles.caption.copyWith(fontSize: 10),
              ),
            ),
            Text('افتح الصفحة',
                style: TextStyle(fontSize: 11, color: AppColors.gold)),
          ]),
        ]),
      ),
    );
  }
}

/// سبع نقط للأسبوع: اليوم متعلّم، واليوم اللي فات من غير ورد بيتعرض
/// فاضي — حالة، مش لوم. مفيش كلام ستريك ولا «ضاعت منك».
class _WeekDots extends StatelessWidget {
  final Map<String, DailyLog> logs;
  final DateTime today;
  const _WeekDots({required this.logs, required this.today});

  static String _key(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final days = <DateTime>[
      for (var i = 6; i >= 0; i--) DayBoundary.shiftDays(today, -i),
    ];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final d in days)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 3),
            child: _dot(d),
          ),
      ],
    );
  }

  Widget _dot(DateTime d) {
    final isToday = _key(d) == _key(today);
    final log = logs[_key(d)];
    final read = (log?.totalPages ?? 0) > 0;
    // النهاردة: دايرة بحد ذهبي، مليانة لو فيه ورد. الفايت: مليانة لو اتقرأ،
    // فاضية بحد رمادي لو لأ.
    final color = read ? AppColors.gold : Colors.transparent;
    final border = isToday
        ? AppColors.gold
        : (read ? AppColors.gold : AppColors.border);
    return Container(
      width: isToday ? 9 : 7,
      height: isToday ? 9 : 7,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        border: Border.all(
            color: border, width: isToday ? 1.6 : 1),
      ),
    );
  }
}
