import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_colors.dart';
import '../features/reading/app_state.dart';
import '../features/reading/digital/mushaf_screen.dart'
    show MushafPageText, arabicNumber;
import '../features/reading/digital/quran_repository.dart';
import '../core/utils/arabic_numbers.dart';

/// ثلاث اتجاهات بصرية مقترحة. كل واحد بيبني شاشة الرئيسية وشاشة المصحف
/// بنفس بيانات التطبيق الحقيقية، عشان اللي بيتشاف في الصور هو اللي هيتنفّذ.
enum UiDirection { calm, dashboard, book }

// ── ألوان مشتركة ────────────────────────────────────────────────────────────
const Color _paper      = Color(0xFFFAF6EC);
const Color _paperInk   = Color(0xFF1A1206);
const Color _paperMuted = Color(0xFF8A7F66);
const Color _paperRule  = Color(0xFFE6DCC4);
const Color _leather    = Color(0xFF0F2A20);
const Color _leather2   = Color(0xFF16382A);
const Color _foil       = Color(0xFFC9A84C);
const Color _foilSoft   = Color(0xFFE8D9A8);
const Color _deep       = Color(0xFF0A1A12);
const Color _deepCard   = Color(0xFF16301F);

double _juzOf(int page) {
  try {
    return QuranRepository.instance.page(page).juz.toDouble();
  } catch (_) {
    return 0;
  }
}

double _hizbOf(int page) {
  try {
    return QuranRepository.instance.page(page).hizb.toDouble();
  } catch (_) {
    return 0;
  }
}

int _surahOf(int page) {
  try {
    return QuranRepository.instance.page(page).firstSurah;
  } catch (_) {
    return 1;
  }
}

// ═══════════════════════════════════════════════════════════════════════════
//  الرئيسية
// ═══════════════════════════════════════════════════════════════════════════
class DirectionHome extends StatelessWidget {
  final UiDirection direction;
  const DirectionHome({super.key, required this.direction});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    switch (direction) {
      case UiDirection.calm:
        return _calmHome(s);
      case UiDirection.dashboard:
        return _dashHome(s);
      case UiDirection.book:
        return _bookHome(s);
    }
  }
}

// ── ١. سكينة: ورقي، قراءة أولاً، مساحات فاضية ─────────────────────────────
Widget _calmHome(AppState s) {
  final pct = s.monthlyPct.round();
  final page = s.currentPage;
  final juz = _juzOf(page).round();
  final hizb = _hizbOf(page).round();

  return Container(
    color: _paper,
    child: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 26, 28, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text('يَسِر',
                    style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 19,
                        color: AppColors.goldDark,
                        fontWeight: FontWeight.bold)),
                const Spacer(),
                Text('الثلاثاء ٩ ديسمبر',
                    style: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 11,
                        color: _paperMuted)),
              ],
            ),
            const SizedBox(height: 54),
            const Text('أنت في الصفحة',
                style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 12,
                    letterSpacing: 1,
                    color: _paperMuted)),
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(arabicNumber(page),
                    style: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 62,
                        height: 1.25,
                        color: _paperInk,
                        fontWeight: FontWeight.bold)),
                const SizedBox(width: 8),
                const Text('من ٦٠٤',
                    style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic', fontSize: 13, color: _paperMuted)),
              ],
            ),
            const SizedBox(height: 10),
            Text(arStr('الجزء $juz  ·  الحزب $hizb'),
                style: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic', fontSize: 12, color: _paperMuted)),
            const SizedBox(height: 30),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: Container(
                height: 3,
                color: _paperRule,
                child: FractionallySizedBox(
                  alignment: Alignment.centerRight,
                  widthFactor: (pct / 100).clamp(0.02, 1.0),
                  child: Container(color: AppColors.emerald),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Text(arStr('$pct٪ من الختمة'),
                    style: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 11,
                        color: _paperInk)),
                const Spacer(),
                Text('فاضل ${arabicNumber(s.remainingPages)} صفحة',
                    style: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic', fontSize: 11, color: _paperMuted)),
              ],
            ),
            const SizedBox(height: 26),
            Row(
              children: [
                const Text('ورد النهاردة',
                    style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 11,
                        color: _paperMuted)),
                const Spacer(),
                Text(
                    '${arabicNumber(s.todayLog.totalPages)} من ${arabicNumber(s.dailyTarget)} صفحة',
                    style: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 11,
                        color: _paperInk)),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: Container(
                height: 3,
                color: _paperRule,
                child: FractionallySizedBox(
                  alignment: Alignment.centerRight,
                  widthFactor: (s.dailyPct / 100).clamp(0.02, 1.0),
                  child: Container(color: AppColors.goldDark),
                ),
              ),
            ),
            const SizedBox(height: 34),
            Container(
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.emerald,
                borderRadius: BorderRadius.circular(16),
              ),
              alignment: Alignment.center,
              child: const Text('افتح المصحف',
                  style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: _paper)),
            ),
            const Spacer(),
            Container(height: 1, color: _paperRule),
            const SizedBox(height: 16),
            Row(
              children: [
                _calmStat('${arabicNumber(s.todayLog.totalPages)}',
                    'صفحة النهاردة'),
                Container(width: 1, height: 30, color: _paperRule),
                _calmStat('${arabicNumber(s.streak)}', 'يوم مداومة'),
                Container(width: 1, height: 30, color: _paperRule),
                _calmStat('${arabicNumber(s.khatmatDone)}', 'ختمة كاملة'),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _calmStat(String value, String label) => Expanded(
      child: Column(
        children: [
          Text(value,
              style: const TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 24,
                  height: 1.1,
                  color: _paperInk,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 2),
          Text(label,
              style: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic', fontSize: 10, color: _paperMuted)),
        ],
      ),
    );

// ── ٢. لوحة: كثيفة، بيانات أولاً، أخضر غامق ────────────────────────────────
Widget _dashHome(AppState s) {
  final pct = s.monthlyPct;
  final chart = s.chartData;
  final bars = chart.isEmpty
      ? const <int>[0, 0, 0, 0, 0, 0, 0]
      : chart.map((e) => (e['pages'] as int)).toList();
  final maxBar = bars.fold<int>(1, (a, b) => b > a ? b : a);

  return Container(
    color: _deep,
    child: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.gold, width: 1.2),
                    color: _deepCard,
                  ),
                  alignment: Alignment.center,
                  child: Text('ع',
                      style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 20,
                          color: AppColors.gold)),
                ),
                SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('أهلاً يا عادل',
                        style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary)),
                    SizedBox(height: 2),
                    Text('الثلاثاء ٩ ديسمبر',
                        style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 10,
                            color: AppColors.textMuted)),
                  ],
                ),
                const Spacer(),
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: _deepCard,
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Icon(Icons.notifications_none_rounded,
                      size: 18, color: AppColors.textMuted),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                SizedBox(
                  width: 124,
                  height: 124,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 124,
                        height: 124,
                        child: CircularProgressIndicator(
                          value: (pct / 100).clamp(0.0, 1.0),
                          strokeWidth: 9,
                          backgroundColor: _deepCard,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(AppColors.gold),
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(arStr('${pct.round()}٪'),
                              style: TextStyle(
                                  fontFamily: 'IBMPlexSansArabic',
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary)),
                          Text('من الختمة',
                              style: TextStyle(
                                  fontFamily: 'IBMPlexSansArabic',
                                  fontSize: 9,
                                  color: AppColors.textMuted)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    children: [
                      _dashTile('اليوم',
                          '${arabicNumber(s.todayLog.totalPages)} / ${arabicNumber(s.dailyTarget)}',
                          AppColors.emeraldLight),
                      const SizedBox(height: 10),
                      _dashTile('فاضل',
                          '${arabicNumber(s.remainingPages)} صفحة', AppColors.gold),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _dashSmall('مداومة', '${arabicNumber(s.streak)} يوم'),
                const SizedBox(width: 10),
                _dashSmall('ختمات', arabicNumber(s.khatmatDone)),
                const SizedBox(width: 10),
                _dashSmall('متوسط', '${arabicNumber(s.avgPages)}/يوم'),
              ],
            ),
            const SizedBox(height: 18),
            Expanded(
              child: Container(
              padding: EdgeInsets.fromLTRB(14, 12, 14, 10),
              decoration: BoxDecoration(
                color: _deepCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text('آخر أسبوع',
                          style: TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary)),
                      Spacer(),
                      Text('صفحة / يوم',
                          style: TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 9,
                              color: AppColors.textDim)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (var i = 0; i < bars.length; i++) ...[
                          Expanded(
                            child: FractionallySizedBox(
                              alignment: Alignment.bottomCenter,
                              heightFactor: bars[i] == 0
                                  ? 0.05
                                  : (bars[i] / maxBar).clamp(0.05, 1.0),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: bars[i] == 0
                                      ? AppColors.textDim
                                      : AppColors.emeraldLight,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ),
                          ),
                          if (i != bars.length - 1) const SizedBox(width: 5),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: _deepCard,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Row(
                children: [
                  Icon(Icons.play_arrow_rounded,
                      size: 18, color: AppColors.gold),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('كمّل من هنا',
                          style: TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 9,
                              color: AppColors.textMuted)),
                      Text(
                          arStr('صفحة ${arabicNumber(s.currentPage)}  ·  ${QuranRepository.surahName(_surahOf(s.currentPage))}'),
                          style: TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary)),
                    ],
                  ),
                  const Spacer(),
                  Text('الجزء ${arabicNumber(_juzOf(s.currentPage).round())}',
                      style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 10,
                          color: AppColors.textMuted)),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Container(
                    height: 52,
                    decoration: BoxDecoration(
                      color: AppColors.gold,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: const Text('متابعة القراءة',
                        style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: _deep)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: Container(
                    height: 52,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                      color: _deepCard,
                    ),
                    alignment: Alignment.center,
                    child: Text('سجّل قراءة',
                        style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 13,
                            color: AppColors.textPrimary)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _dashTile(String label, String value, Color accent) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: _deepCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        children: [
          Container(
              width: 3,
              height: 30,
              decoration: BoxDecoration(
                  color: accent, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 10,
                      color: AppColors.textMuted)),
              Text(value,
                  style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary)),
            ],
          ),
        ],
      ),
    );

Widget _dashSmall(String label, String value) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: _deepCard,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Column(
          children: [
            Text(value,
                style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 2),
            Text(label,
                style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 9,
                    color: AppColors.textMuted)),
          ],
        ),
      ),
    );

// ── ٣. مصحف: غلاف كتاب، حروف ذهبية، مفيش كروت ─────────────────────────────
Widget _bookHome(AppState s) {
  final juz = _juzOf(s.currentPage).round();
  return Container(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        colors: [_leather, _leather2],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ),
    ),
    child: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: _foil.withOpacity(0.55), width: 1.2),
            borderRadius: BorderRadius.circular(6),
          ),
          padding: const EdgeInsets.fromLTRB(18, 34, 18, 22),
          child: Column(
            children: [
              const Text('يَسِر',
                  style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 34,
                      height: 1.2,
                      color: _foil,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(width: 42, height: 1, color: _foil.withOpacity(0.5)),
                  const SizedBox(width: 8),
                  Transform.rotate(
                    angle: 0.785398,
                    child: Container(
                        width: 6,
                        height: 6,
                        color: _foil.withOpacity(0.85)),
                  ),
                  const SizedBox(width: 8),
                  Container(width: 42, height: 1, color: _foil.withOpacity(0.5)),
                ],
              ),
              const Spacer(),
              Text('أنت في الجزء',
                  style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 12,
                      letterSpacing: 3,
                      color: _foilSoft.withOpacity(0.75))),
              const SizedBox(height: 6),
              Text(arabicNumber(juz),
                  style: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 84,
                      height: 1.25,
                      color: _foil,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Text('من ثلاثين جزءاً',
                  style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 11,
                      color: _foilSoft.withOpacity(0.6))),
              const SizedBox(height: 34),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  border: Border.all(color: _foil.withOpacity(0.25)),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'قرأت ${arabicNumber(s.allPages)} صفحة  ·  فاضل ${arabicNumber(s.remainingPages)}',
                  style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 12,
                      color: _foilSoft.withOpacity(0.85)),
                ),
              ),
              const Spacer(),
              Container(
                height: 52,
                width: double.infinity,
                decoration: BoxDecoration(
                  border: Border.all(color: _foil, width: 1.2),
                  borderRadius: BorderRadius.circular(4),
                ),
                alignment: Alignment.center,
                child: const Text('افتح المصحف',
                    style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 19,
                        color: _foil,
                        fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 16),
              Text(
                  '${arabicNumber(s.streak)} أيام مداومة  ·  ${arabicNumber(s.khatmatDone)} ختمة',
                  style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 10,
                      color: _foilSoft.withOpacity(0.5))),
            ],
          ),
        ),
      ),
    ),
  );
}

// ═══════════════════════════════════════════════════════════════════════════
//  المصحف
// ═══════════════════════════════════════════════════════════════════════════
class DirectionMushaf extends StatelessWidget {
  final UiDirection direction;
  final int page;
  const DirectionMushaf({super.key, required this.direction, this.page = 2});

  @override
  Widget build(BuildContext context) {
    final p = QuranRepository.instance.page(page);
    switch (direction) {
      case UiDirection.calm:
        return _calmMushaf(p);
      case UiDirection.dashboard:
        return _dashMushaf(p);
      case UiDirection.book:
        return _bookMushaf(p);
    }
  }
}

// ── ١. سكينة: الصفحة لوحدها، والتحكم بيظهر لما تدوس ───────────────────────
Widget _calmMushaf(QuranPage p) {
  return Container(
    color: _paper,
    child: SafeArea(
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 34, 18, 44),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text('الجزء ${arabicNumber(p.juz)}',
                        style: const TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 10,
                            color: _paperMuted)),
                    const Spacer(),
                    Text('الحزب ${arabicNumber(p.hizb)}',
                        style: const TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 10,
                            color: _paperMuted)),
                  ],
                ),
                const SizedBox(height: 6),
                Container(height: 1, color: _paperRule),
                const SizedBox(height: 6),
                Expanded(
                  child: MushafPageText(page: p, ink: _paperInk),
                ),
              ],
            ),
          ),
          Positioned(
            bottom: 10,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                decoration: BoxDecoration(
                  color: _paper,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _paperRule),
                ),
                child: Text('${arabicNumber(p.number)} / ٦٠٤',
                    style: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 11,
                        color: _paperMuted)),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

// ── ٢. لوحة: صفحة على خلفية غامقة، شرائح معلومات فوق وتحت ─────────────────
Widget _dashMushaf(QuranPage p) {
  return Container(
    color: _deep,
    child: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Row(
              children: [
                _dashChip('الجزء ${arabicNumber(p.juz)}'),
                const SizedBox(width: 8),
                _dashChip('الحزب ${arabicNumber(p.hizb)}'),
                const Spacer(),
                _dashChip('00:00', accent: AppColors.emeraldLight),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF100A00),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.borderLight),
                ),
                padding: const EdgeInsets.fromLTRB(14, 22, 14, 14),
                child: MushafPageText(
                    page: p, ink: const Color(0xFFE8DCC0)),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Row(
              children: [
                Text(arabicNumber(p.number),
                    style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 16,
                        color: AppColors.textMuted)),
                const SizedBox(width: 12),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: Container(
                      height: 3,
                      color: _deepCard,
                      child: FractionallySizedBox(
                        alignment: Alignment.centerRight,
                        widthFactor: (p.number / 604).clamp(0.02, 1.0),
                        child: Container(color: AppColors.gold),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text('٦٠٤',
                    style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 16,
                        color: AppColors.textDim)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

Widget _dashChip(String text, {Color? accent}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _deepCard,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Text(text,
          style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 10,
              color: accent ?? AppColors.textMuted)),
    );

// ── ٣. مصحف: صفحة بإطار ذهبي ورقم في مدالية ───────────────────────────────
Widget _bookMushaf(QuranPage p) {
  return Container(
    color: _leather,
    child: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF7EFD8),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: _foil.withOpacity(0.75), width: 1.4),
          ),
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: _foil.withOpacity(0.28), width: 0.8),
            ),
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 6),
            child: Column(
              children: [
                Expanded(
                  child: MushafPageText(
                      page: p, ink: const Color(0xFF241A08)),
                ),
                const SizedBox(height: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                  decoration: BoxDecoration(
                    border: Border.all(color: _foil.withOpacity(0.5)),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(arabicNumber(p.number),
                      style: const TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 13,
                          color: Color(0xFF6B5320))),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
