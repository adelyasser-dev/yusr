import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/hijri.dart';
import '../../core/utils/arabic_numbers.dart';

/// شهادة الختمة كصورة — شخصية، بصيغة المتكلم، ومن غير أي جهة.
/// «أتممتُ ختم القرآن الكريم قراءةً»، والآية تحت.
///
/// المقاس ثابت ٣٦٠×٥٠٩ (نسبة A5)، وبتتصوّر 4x = ١٤٤٠×٢٠٣٦ — تنفع
/// واتساب وتنفع تتطبع.
///
/// ألوانها مش من البالِت العام عن قصد: الشهادة ورق، لازم تطلع زي ما هي
/// في الوضع الفاتح والغامق.
class KhatmaCertificate extends StatelessWidget {
  /// اسم صاحب الختمة — بيتكتب لكل شهادة، ومش بيتحفظ في أي مكان.
  final String name;

  final DateTime startedAt;
  final DateTime? finishedAt;
  final int pages;

  /// النيّة خاصة: مش بتظهر على الشهادة إلا لو المستخدم فعّلها للصورة دي
  /// بالذات، والافتراضي مقفول في كل مرة.
  final bool showIntention;
  final String? intention;

  static const double width = 360;
  static const double height = 509;

  const KhatmaCertificate({
    super.key,
    required this.name,
    required this.startedAt,
    this.finishedAt,
    this.pages = AppConstants.quranPages,
    this.showIntention = false,
    this.intention,
  });

  // ── ألوان الورق (ثابتة في الوضعين) ──────────────────────────────────────
  static const Color _paper = Color(0xFFFFFCF4);
  static const Color _ink = Color(0xFF0D3D28); // الأخضر الغامق
  static const Color _gold = Color(0xFF9C7622);
  static const Color _muted = Color(0xFF6E6552);
  static const Color _edge = Color(0xFFE7DCC2);

  @override
  Widget build(BuildContext context) {
    final hijriStart = toHijri(startedAt);
    final hijriEnd = finishedAt == null ? null : toHijri(finishedAt!);
    final showInt = showIntention && (intention ?? '').trim().isNotEmpty;

    // «٦٠٤ صفحة · من ١ مارس إلى ١٠ أبريل» — سطر واحد زي ما اتّفق.
    final range = finishedAt == null
        ? arStr('من ${gregorianLabel(startedAt)}')
        : arStr('من ${gregorianLabel(startedAt)} إلى ${gregorianLabel(finishedAt!)}');
    final hijriRange = hijriStart == null
        ? null
        : (hijriEnd == null
            ? arStr('الموافق ${hijriStart.label}')
            : arStr('الموافق ${hijriStart.label} إلى ${hijriEnd.label}'));

    return Container(
      width: width,
      height: height,
      color: _paper,
      padding: const EdgeInsets.all(11),
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: _gold.withOpacity(0.80), width: 1.8),
        ),
        padding: const EdgeInsets.all(5),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: _gold.withOpacity(0.32), width: 0.9),
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // ── العنوان والاسم
              Column(children: [
                const Text('﷽',
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 15,
                      height: 1.5,
                      color: _gold,
                    )),
                const SizedBox(height: 2),
                const Text('تمّت بحمد الله',
                    style: TextStyle(
                      fontFamily: 'ArefRuqaa',
                      fontWeight: FontWeight.bold,
                      fontSize: 26,
                      height: 1.35,
                      color: _ink,
                    )),
                const SizedBox(height: 2),
                const _Ornament(),
                const SizedBox(height: 16),
                SizedBox(
                  height: 52,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      name.trim(),
                      maxLines: 1,
                      style: const TextStyle(
                        fontFamily: 'ArefRuqaa',
                        fontWeight: FontWeight.bold,
                        fontSize: 30,
                        height: 1.5,
                        color: _ink,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                const Text('أتممتُ ختم القرآن الكريم قراءةً',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 15,
                      height: 1.6,
                      color: _ink,
                    )),
                const SizedBox(height: 10),
                Text(arStr('${arabicDigits(pages)} صفحة · $range'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontWeight: FontWeight.bold,
                      fontSize: 11.5,
                      height: 1.6,
                      color: _gold,
                    )),
                if (hijriRange != null) ...[
                  const SizedBox(height: 2),
                  Text(hijriRange,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 9,
                        height: 1.6,
                        color: _muted,
                      )),
                ],
              ]),

              // ── وسط الشهادة: آية، والنيّة لو المستخدم فعّلها للصورة دي
              Column(children: [
                const SizedBox(
                  height: 26,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('﴿ وَرَتِّلِ الْقُرْآنَ تَرْتِيلًا ﴾',
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 15,
                          height: 1.6,
                          color: _gold,
                        )),
                  ),
                ),
                if (showInt) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: _gold.withOpacity(0.07),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: _gold.withOpacity(0.35)),
                    ),
                    child: Text(arStr('النيّة: ${intention!.trim()}'),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 12,
                          height: 1.6,
                          color: _ink,
                        )),
                  ),
                ],
              ]),

              // ── الفوتر: التطبيق بس، مفيش أي جهة
              Column(children: [
                Container(height: 1, color: _edge),
                const SizedBox(height: 8),
                Text('يَسِر',
                    style: TextStyle(
                      fontFamily: 'ArefRuqaa',
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      height: 1.4,
                      color: _gold.withOpacity(0.95),
                    )),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

/// فاصل ذهبي: خط — معيّن — خط.
class _Ornament extends StatelessWidget {
  const _Ornament();

  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
              width: 54,
              height: 1,
              color: KhatmaCertificate._gold.withOpacity(0.55)),
          const SizedBox(width: 6),
          Transform.rotate(
            angle: math.pi / 4,
            child: Container(
              width: 5,
              height: 5,
              color: KhatmaCertificate._gold.withOpacity(0.75),
            ),
          ),
          const SizedBox(width: 6),
          Container(
              width: 54,
              height: 1,
              color: KhatmaCertificate._gold.withOpacity(0.55)),
        ],
      );
}
