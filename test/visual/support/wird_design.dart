import 'dart:math' as math;

import 'package:flutter/material.dart';

/// تصميم شاشة تذكير الورد — للعرض بس.
///
/// الرسم كله متولّد بالكود (محارة ونجوم هندسية)، مفيش صورة ولا خط عربي
/// جوه أي أصل مرسوم — الأصول الصورية بتتولد من غير نص.
class WirdDesign extends StatelessWidget {
  final bool dark;
  final String pagesToday;
  final String planLine;
  final String planHint;
  final double progress; // 0..1

  const WirdDesign({
    super.key,
    required this.dark,
    this.pagesToday = '٤ صفحات',
    this.planLine = 'فاضل ٢٣ صفحة في ختمة الشهر',
    this.planHint = 'لو قرأت النهاردة تخلص قبل آخر الشهر',
    this.progress = 0.5,
  });

  @override
  Widget build(BuildContext context) {
    final bg = dark ? const Color(0xFF0A1A12) : const Color(0xFFF6EFDF);
    final bg2 = dark ? const Color(0xFF06120C) : const Color(0xFFEFE5D0);
    final gold = dark ? const Color(0xFFE8C96A) : const Color(0xFF9C7622);
    final goldDim = dark ? const Color(0xFFC9A84C) : const Color(0xFF8A6415);
    final text = dark ? const Color(0xFFB9CFC1) : const Color(0xFF1F2A1E);
    final muted = dark ? const Color(0xFF7E9A8C) : const Color(0xFF5F6E5C);
    final onGold = dark ? const Color(0xFF0A1A12) : const Color(0xFF1B1A16);

    return Theme(
      data: ThemeData(
        useMaterial3: false,
        fontFamily: 'IBMPlexSansArabic',
        scaffoldBackgroundColor: bg,
      ),
      child: DefaultTextStyle(
      style: TextStyle(fontFamily: 'IBMPlexSansArabic', color: text),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: bg,
          body: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [bg, bg2],
              ),
            ),
            child: Stack(
              children: [
                // المحارة المرسومة: بتقعد ورا الكلام وبس.
                Positioned.fill(
                  child: CustomPaint(
                    painter: _MihrabPainter(
                      line: gold,
                      star: goldDim,
                      dark: dark,
                    ),
                  ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(28, 26, 28, 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.auto_stories_outlined,
                                size: 15, color: gold),
                            const SizedBox(width: 6),
                            Text('تذكير الورد',
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: gold)),
                          ],
                        ),
                        const Spacer(flex: 3),
                        Text('ورد النهاردة',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13, color: muted)),
                        const SizedBox(height: 10),
                        Text(
                          pagesToday,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 54,
                            height: 1.4,
                            color: gold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 34),
                          child: Column(
                            children: [
                              Text(
                                planLine,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: text),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                planHint,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 11.5, color: muted),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        // تقدّم النهاردة: أربع علامات صفحة.
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(4, (i) {
                            final done = (i + 1) / 4 <= progress + 0.001;
                            return Container(
                              width: 30,
                              height: 4,
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              decoration: BoxDecoration(
                                color: done
                                    ? gold
                                    : (dark
                                        ? const Color(0x1FC9A84C)
                                        : const Color(0x1F9C7622)),
                                borderRadius: BorderRadius.circular(100),
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 8),
                        Text('٢ من ٤ خلصوا',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 11, color: muted)),
                        const Spacer(flex: 3),
                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              gradient: LinearGradient(colors: [
                                gold,
                                dark ? goldDim : const Color(0xFF8A6415),
                              ]),
                            ),
                            child: Center(
                              child: Text('اقرأ ورد النهاردة',
                                  style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                      color: onGold)),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Center(
                          child: Text('بعدين',
                              style: TextStyle(fontSize: 14, color: muted)),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}

/// محارة + شبكة نجوم ثمانية، مرسومة بالكود.
class _MihrabPainter extends CustomPainter {
  final Color line;
  final Color star;
  final bool dark;
  const _MihrabPainter(
      {required this.line, required this.star, required this.dark});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // المحارة: قوس مدبّب بيرتفع لفوق ويفتح لتحت.
    final arch = Path()
      ..moveTo(w * 0.13, h * 0.86)
      ..lineTo(w * 0.13, h * 0.42)
      ..quadraticBezierTo(w * 0.13, h * 0.16, w * 0.50, h * 0.09)
      ..quadraticBezierTo(w * 0.87, h * 0.16, w * 0.87, h * 0.42)
      ..lineTo(w * 0.87, h * 0.86);

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = line.withValues(alpha: dark ? 0.30 : 0.28);

    // خط تاني جواه، أرق، عشان القوس يبان محارة مش مستطيل.
    canvas.drawPath(arch, stroke);
    canvas.save();
    canvas.translate(0, h * 0.012);
    canvas.drawPath(
        arch,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = line.withValues(alpha: dark ? 0.14 : 0.12));
    canvas.restore();

    // شبكة نجوم جوه المحارة.
    canvas.save();
    canvas.clipPath(arch);
    final starPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = star.withValues(alpha: dark ? 0.13 : 0.16);
    const r = 26.0;
    for (var y = h * 0.16; y < h * 0.9; y += r * 1.55) {
      for (var x = w * 0.02; x < w * 0.98; x += r * 1.55) {
        _star8(canvas, Offset(x, y), r, starPaint);
      }
    }
    canvas.restore();
  }

  /// نجمة تمانية: مربعين فوق بعض بفرق ٤٥ درجة.
  void _star8(Canvas canvas, Offset c, double r, Paint paint) {
    for (var k = 0; k < 2; k++) {
      final p = Path();
      final rot = k * math.pi / 4;
      for (var i = 0; i < 4; i++) {
        final a = rot + i * math.pi / 2 + math.pi / 4;
        final pt = Offset(c.dx + r * math.cos(a), c.dy + r * math.sin(a));
        if (i == 0) {
          p.moveTo(pt.dx, pt.dy);
        } else {
          p.lineTo(pt.dx, pt.dy);
        }
      }
      p.close();
      canvas.drawPath(p, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _MihrabPainter old) =>
      old.dark != dark || old.line != line;
}
