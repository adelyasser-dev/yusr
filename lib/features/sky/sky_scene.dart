import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/utils/arabic_numbers.dart';
import 'sky_state.dart';
import 'sun_position.dart';

/// مشهد السماء: بيتحسب من موضع الشمس والقمر الحقيقي في المكان والوقت،
/// مفيش صور ولا خرائط مدن. الرسم كله بـCanvas، فمفيش أصول ولا شبكة.
///
/// الاتجاه في الصورة بانوراما ٣٦٠°: الشمال على الطرفين، الشرق ربع العرض،
/// والجنوب في النص. يعني الشمس بتظهر في نفس المكان اللي هي فيه فعلاً،
/// والقمر كمان، والشفق بيطلع ناحية الشمس تحت الأفق.
class SkyScene extends StatelessWidget {
  /// لحظة المشهد.
  final DateTime at;

  /// إحداثيات المكان (المحفوظة عند المستخدم).
  final double lat;
  final double lng;

  /// اسم الصلاة أو اللحظة، زي «المغرب».
  final String label;

  /// الوقت كنص جاهز، زي «٤:٥٧ م».
  final String? timeText;

  /// سطر صغير تحت الوقت (المدينة مثلاً).
  final String? caption;

  /// الطول. `null` = يملأ المساحة المتاحة (شاشة كاملة).
  final double? height;

  /// واجهة مختصرة للودجت: من غير نصوص، الرسم بس.
  final bool bare;

  final BorderRadius radius;

  const SkyScene({
    super.key,
    required this.at,
    required this.lat,
    required this.lng,
    required this.label,
    this.timeText,
    this.caption,
    this.height,
    this.bare = false,
    this.radius = const BorderRadius.all(Radius.circular(22)),
  });

  @override
  Widget build(BuildContext context) {
    final state = SkyState.at(at: at, lat: lat, lng: lng);
    final scene = ClipRRect(
        borderRadius: radius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: CustomPaint(
                painter: _SkyPainter(
                  at: at,
                  lat: lat,
                  lng: lng,
                  state: state,
                  arc: _sunArcSamples(at: at, lat: lat, lng: lng),
                ),
              ),
            ),
            if (!bare) _labels(state),
          ],
        ),
      );
    return height == null ? SizedBox.expand(child: scene) : SizedBox(height: height, child: scene);
  }

  Widget _labels(SkyState state) {
    final onDark = state.palette.starOpacity > 0.25;
    final primary = onDark ? const Color(0xFFF4EEDC) : const Color(0xFF1B2A24);
    final secondary = primary.withValues(alpha: 0.72);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFC9A84C),
                ),
              ),
              const SizedBox(width: 7),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  height: 1.1,
                  fontWeight: FontWeight.w600,
                  color: primary,
                ),
              ),
              if (timeText != null) ...[
                const SizedBox(width: 8),
                Text(
                  timeText!,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 15,
                    height: 1.1,
                    color: const Color(0xFFC9A84C),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 5),
          Text(
            skyNote(state),
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 11.5,
              height: 1.2,
              color: secondary,
            ),
          ),
          const Spacer(),
          if (caption != null)
            Text(
              caption!,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 11,
                height: 1.2,
                // الأرض داكنة دايمًا، فالسطر ده لونه فاتح في كل الأوقات.
                color: const Color(0xFFE7EFEA).withValues(alpha: 0.62),
              ),
            ),
        ],
      ),
    );
  }
}

/// سطر صادق عن حالة الشمس: فوق الأفق بكام، ولا تحته بكام.
String skyNote(SkyState s) {
  final alt = s.sun.altitude;
  final deg = arNum(alt.abs().round());
  if (alt.abs() < 1) return 'الشمس عند الأفق';
  if (alt >= 0) {
    if (s.phase == SunPhase.golden) return 'الشمس فوق الأفق بـ$deg° — ساعة ذهبية';
    return 'الشمس فوق الأفق بـ$deg°';
  }
  switch (s.phase) {
    case SunPhase.civil:
      return 'الشمس تحت الأفق بـ$deg° — شفق مدني';
    case SunPhase.nautical:
      return 'الشمس تحت الأفق بـ$deg° — شفق بحري';
    case SunPhase.astronomical:
      return 'الشمس تحت الأفق بـ$deg° — شفق فلكي';
    default:
      return 'الشمس تحت الأفق بـ$deg° — ليل';
  }
}

// ── الرسم ────────────────────────────────────────────────────────────────────

class _SkyPainter extends CustomPainter {
  final DateTime at;
  final double lat;
  final double lng;
  final SkyState state;

  /// مسار الشمس في اليوم، محسوب مرة واحدة في البناء مش في كل رسم.
  final List<SkyPosition> arc;

  _SkyPainter({
    required this.at,
    required this.lat,
    required this.lng,
    required this.state,
    required this.arc,
  });

  /// ارتفاع الأفق كنسبة من الطول الكلي.
  static const double horizonRatio = 0.75;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final horizonY = h * horizonRatio;
    final pal = state.palette;

    _paintSky(canvas, w, h, horizonY, pal);
    _paintStars(canvas, w, horizonY, pal);
    _paintGlow(canvas, w, horizonY, pal);
    _paintArc(canvas, w, horizonY);
    _paintSunOrMoon(canvas, w, horizonY, pal);
    _paintGround(canvas, w, h, horizonY, pal);
  }

  double _xForAzimuth(double w, double az) => w * (az / 360.0);

  double _yForAltitude(double horizonY, double alt) {
    final top = horizonY * 0.06;
    return horizonY - (alt / 90.0) * (horizonY - top);
  }

  void _paintSky(Canvas canvas, double w, double h, double horizonY, SkyPalette p) {
    final rect = Rect.fromLTWH(0, 0, w, horizonY + 1);
    final shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [p.top, p.mid, p.horizon],
      stops: const [0.0, 0.62, 1.0],
    ).createShader(rect);
    canvas.drawRect(rect, Paint()..shader = shader);
  }

  void _paintStars(Canvas canvas, double w, double horizonY, SkyPalette p) {
    if (p.starOpacity <= 0.02) return;
    final paint = Paint()..style = PaintingStyle.fill;
    const starColor = Color(0xFFF3EFE2);
    for (final s in _stars) {
      final y = s.y * horizonY * 0.92;
      // النجوم بتبهت قرب الأفق.
      final fade = (1 - (y / (horizonY * 0.95))).clamp(0.0, 1.0);
      final a = (s.brightness * p.starOpacity * (0.35 + 0.65 * fade)).clamp(0.0, 1.0);
      if (a < 0.05) continue;
      paint.color = starColor.withValues(alpha: a);
      canvas.drawCircle(Offset(s.x * w, y), s.r * 0.75, paint);
      // لمعة صغيرة لألمع النجوم بس، مش هالة على الكل.
      if (s.brightness > 0.88) {
        final c = Offset(s.x * w, y);
        paint.color = starColor.withValues(alpha: a * 0.5);
        canvas.drawRect(
          Rect.fromCenter(center: c, width: s.r * 5.5, height: 0.8),
          paint,
        );
        canvas.drawRect(
          Rect.fromCenter(center: c, width: 0.8, height: s.r * 5.5),
          paint,
        );
      }
    }
  }

  void _paintGlow(Canvas canvas, double w, double horizonY, SkyPalette p) {
    if (p.glowStrength <= 0.02) return;
    final up = state.sun.altitude > 0;
    final y = up ? _yForAltitude(horizonY, state.sun.altitude) : horizonY - 2;
    final radius = w * (up ? 0.42 : 0.34);
    final strength = p.glowStrength.clamp(0.0, 1.0);
    final xs = <double>[_xForAzimuth(w, state.sun.azimuth)];
    if (xs.first < w * 0.12) xs.add(xs.first + w);
    if (xs.first > w * 0.88) xs.add(xs.first - w);
    for (final x in xs) {
      final shader = RadialGradient(
        colors: [
          p.sunGlow.withValues(alpha: 0.75 * strength),
          p.sunGlow.withValues(alpha: 0.28 * strength),
          p.sunGlow.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.42, 1.0],
      ).createShader(Rect.fromCircle(center: Offset(x, y), radius: radius));
      canvas.drawCircle(Offset(x, y), radius, Paint()..shader = shader);
    }
  }

  /// مسار الشمس في اليوم: خط ذهبي هادي فوق الأفق بس. الجزء اللي تحت الأفق
  /// مش بنرسمه، عشان الشفق ما يبقاش شروق مزيف.
  void _paintArc(Canvas canvas, double w, double horizonY) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFC9A84C).withValues(alpha: 0.17);

    Offset? prev;
    for (final s in arc) {
      final pt = Offset(
        _xForAzimuth(w, s.azimuth),
        _yForAltitude(horizonY, s.altitude),
      );
      if (prev != null &&
          (pt.dx - prev.dx).abs() < w * 0.4 &&
          pt.dy < horizonY &&
          prev.dy < horizonY) {
        canvas.drawLine(prev, pt, paint);
      }
      prev = pt;
    }
  }

  void _paintSunOrMoon(Canvas canvas, double w, double horizonY, SkyPalette p) {
    // البانوراما ٣٦٠°: الجسم اللي سمتُه قريب من الشمال بيقع على طرف الصورة،
    // فبنرسمه تاني على الطرف التاني عشان مايتقطعش.
    Iterable<double> wraps(double x) sync* {
      yield x;
      if (x < w * 0.06) yield x + w;
      if (x > w * 0.94) yield x - w;
    }

    // الشمس لو فوق الأفق (أو على الأفق بالظبط)، وإلا القمر لو هو فوق الأفق.
    if (state.sun.altitude > -1.0) {
      // قرب الأفق بنرفعها شوية عن خط التلال، عشان تبان وهي بتغرب/بتشرق.
      final alt = state.sun.altitude < 0 ? 0.0 : state.sun.altitude;
      final y = _yForAltitude(horizonY, alt) - 2;
      final r = w * 0.028;
      for (final x in wraps(_xForAzimuth(w, state.sun.azimuth))) {
        final c = Offset(x, y);
        canvas.drawCircle(
          c,
          r * 2.6,
          Paint()
            ..shader = RadialGradient(colors: [
              p.sunCore.withValues(alpha: 0.55),
              p.sunCore.withValues(alpha: 0.0),
            ]).createShader(Rect.fromCircle(center: c, radius: r * 2.6)),
        );
        canvas.drawCircle(c, r, Paint()..color = p.sunCore);
      }
      return;
    }
    if (state.moon.altitude <= 0) return;
    if (p.starOpacity < 0.12) return;

    final y = _yForAltitude(horizonY, state.moon.altitude);
    final r = w * 0.019;
    for (final x in wraps(_xForAzimuth(w, state.moon.azimuth))) {
      final c = Offset(x, y);
      canvas.drawCircle(
        c,
        r * 3.4,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFEDE6D2).withValues(alpha: 0.20 * p.starOpacity),
              const Color(0xFFEDE6D2).withValues(alpha: 0.06 * p.starOpacity),
              const Color(0xFFEDE6D2).withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.45, 1.0],
          ).createShader(Rect.fromCircle(center: c, radius: r * 3.4)),
      );
      final lit = moonLitPath(c, r, state.moonIlluminated, state.moonWaxing);
      canvas.drawPath(lit, Paint()..color = const Color(0xFFEDE6D2));
    }
  }

  void _paintGround(Canvas canvas, double w, double h, double horizonY, SkyPalette p) {
    // تلال بعيدة: منحنى ناعم، مش سنّ منشار.
    final far = Path()..moveTo(0, horizonY + 1);
    for (var i = 0; i <= 40; i++) {
      final t = i / 40.0;
      final wave = 0.5 +
          0.28 * math.sin(t * math.pi * 2 * 1.6 + 0.7) +
          0.16 * math.sin(t * math.pi * 2 * 3.1 + 2.1);
      far.lineTo(w * t, horizonY - h * (0.010 + 0.022 * wave));
    }
    far.lineTo(w, horizonY + 1);
    far.close();
    // ضباب خفيف على البعيد: اللون بيتقرّب من لون الأفق شوية.
    canvas.drawPath(
      far,
      Paint()..color = Color.lerp(p.groundFar, p.horizon, 0.16)!,
    );

    // مآذن وقبة على البعد.
    _minaret(canvas, w * 0.155, horizonY - h * 0.004, h * 0.088, w * 0.0095, p.groundFar);
    _dome(canvas, w * 0.805, horizonY - h * 0.002, w * 0.050, h * 0.040, p.groundFar);

    // الأرض القريبة: حرف علوي منحني شوية.
    final near = Path()..moveTo(0, h);
    for (var i = 0; i <= 20; i++) {
      final t = i / 20.0;
      final y = horizonY + h * (0.012 + 0.004 * math.sin(t * math.pi * 2 + 1.2));
      near.lineTo(w * t, y);
    }
    near
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(
      near,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            p.groundNear,
            Color.lerp(p.groundNear, const Color(0xFF000000), 0.45)!,
          ],
        ).createShader(Rect.fromLTRB(0, horizonY, w, h)),
    );

    // جامعنا في النص: قبة ومأذنتين وسور.
    final baseY = horizonY + h * 0.016;
    final wallTop = baseY - h * 0.030;
    canvas.drawRect(
      Rect.fromLTRB(w * 0.442, wallTop, w * 0.558, baseY),
      Paint()..color = p.groundNear,
    );
    _dome(canvas, w * 0.500, wallTop, w * 0.080, h * 0.086, p.groundNear);
    _minaret(canvas, w * 0.404, baseY, h * 0.168, w * 0.0130, p.groundNear);
    _minaret(canvas, w * 0.596, baseY, h * 0.168, w * 0.0130, p.groundNear);

    // نخيل.
    _palm(canvas, w * 0.095, horizonY + h * 0.020, h * 0.120, w * 0.017, p.groundNear);
    _palm(canvas, w * 0.905, horizonY + h * 0.020, h * 0.100, w * 0.015, p.groundNear);
  }

  void _dome(Canvas canvas, double cx, double baseY, double rx, double ry, Color color) {
    final paint = Paint()..color = color;
    final path = Path()
      ..moveTo(cx - rx, baseY)
      ..addArc(
        Rect.fromCenter(center: Offset(cx, baseY), width: rx * 2, height: ry * 2),
        math.pi,
        math.pi,
      )
      ..close();
    canvas.drawPath(path, paint);
    // رأس القبة.
    canvas.drawCircle(Offset(cx, baseY - ry - ry * 0.06), rx * 0.075, paint);
  }

  void _minaret(
      Canvas canvas, double cx, double baseY, double height, double halfWidth, Color color) {
    final paint = Paint()..color = color;
    final shaft = Path()
      ..moveTo(cx - halfWidth, baseY)
      ..lineTo(cx - halfWidth * 0.72, baseY - height * 0.82)
      ..lineTo(cx + halfWidth * 0.72, baseY - height * 0.82)
      ..lineTo(cx + halfWidth, baseY)
      ..close();
    canvas.drawPath(shaft, paint);
    // شرفة.
    canvas.drawRect(
      Rect.fromCenter(
          center: Offset(cx, baseY - height * 0.84),
          width: halfWidth * 3.0,
          height: height * 0.045),
      paint,
    );
    // رأس المأذنة.
    final cap = Path()
      ..moveTo(cx - halfWidth * 0.72, baseY - height * 0.86)
      ..quadraticBezierTo(cx, baseY - height * 1.02, cx + halfWidth * 0.72,
          baseY - height * 0.86)
      ..close();
    canvas.drawPath(cap, paint);
    canvas.drawCircle(Offset(cx, baseY - height * 1.05), halfWidth * 0.26, paint);
  }

  void _palm(Canvas canvas, double cx, double baseY, double height, double trunk, Color color) {
    final paint = Paint()..color = color;
    final trunkPath = Path()
      ..moveTo(cx - trunk * 0.5, baseY)
      ..quadraticBezierTo(cx - trunk * 0.1, baseY - height * 0.55, cx, baseY - height)
      ..lineTo(cx + trunk * 0.5, baseY - height)
      ..quadraticBezierTo(cx + trunk * 0.4, baseY - height * 0.5, cx + trunk * 0.5, baseY)
      ..close();
    canvas.drawPath(trunkPath, paint);
    final top = Offset(cx, baseY - height);
    for (var i = 0; i < 7; i++) {
      final a = math.pi * (0.08 + i * 0.135);
      final tip = Offset(
        top.dx + math.cos(a) * height * 0.36 * (i.isEven ? 1 : 0.8),
        top.dy - math.sin(a) * height * 0.13 + height * 0.06,
      );
      final frond = Path()
        ..moveTo(top.dx, top.dy)
        ..quadraticBezierTo(
            (top.dx + tip.dx) / 2, (top.dy + tip.dy) / 2 - height * 0.07, tip.dx, tip.dy)
        ..quadraticBezierTo((top.dx + tip.dx) / 2, (top.dy + tip.dy) / 2, top.dx, top.dy)
        ..close();
      canvas.drawPath(frond, paint);
    }
  }

  @override
  bool shouldRepaint(_SkyPainter old) =>
      old.at != at || old.lat != lat || old.lng != lng;
}

/// عينات مسار الشمس على مدار يوم كامل حوالي اللحظة الحالية.
List<SkyPosition> _sunArcSamples({
  required DateTime at,
  required double lat,
  required double lng,
}) {
  final start = at.subtract(const Duration(hours: 12));
  return List<SkyPosition>.generate(
    97,
    (i) => sunPosition(at: start.add(Duration(minutes: i * 15)), lat: lat, lng: lng),
  );
}

/// الجزء المنير من قرص القمر كمسار: الحد الخارجي نصف دايرة، والفاصل قطاع
/// ناقص حسب نسبة الإنارة.
Path moonLitPath(Offset c, double r, double illuminated, bool waxing) {
  final k = illuminated.clamp(0.0, 1.0);
  final path = Path();
  // الحد المنير (يمين لما القمر بيكبر في نصف الكرة الشمالي).
  path.addArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2, math.pi);
  if (k >= 0.5) {
    // الفاصل بيتقوّس للشمال (زيادة في الجزء المنير).
    final b = r * (2 * k - 1);
    path.addArc(
      Rect.fromCenter(center: c, width: b * 2, height: r * 2),
      math.pi / 2,
      math.pi,
    );
  } else {
    // الفاصل بيتقوّس للجنوب (نقص في الجزء المنير).
    final b = r * (1 - 2 * k);
    path.addArc(
      Rect.fromCenter(center: c, width: b * 2, height: r * 2),
      math.pi / 2,
      -math.pi,
    );
  }
  path.close();
  if (!waxing) {
    final mirror = Matrix4.identity()
      ..translate(c.dx * 2, 0.0)
      ..scale(-1.0, 1.0);
    return path.transform(mirror.storage);
  }
  return path;
}

class _Star {
  final double x;
  final double y;
  final double r;
  final double brightness;
  const _Star(this.x, this.y, this.r, this.brightness);
}

final List<_Star> _stars = _makeStars();

List<_Star> _makeStars() {
  final rnd = math.Random(1907);
  return List<_Star>.generate(120, (_) {
    final x = rnd.nextDouble();
    // توزيع على السماء مع تركيز أعلى فوق.
    final y = math.pow(rnd.nextDouble(), 1.35).toDouble();
    final r = 0.45 + rnd.nextDouble() * 0.85;
    final b = 0.35 + rnd.nextDouble() * 0.65;
    return _Star(x, y, r, b);
  });
}
