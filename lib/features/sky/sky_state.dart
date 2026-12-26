import 'dart:ui' show Color;

import 'sun_position.dart';

/// ألوان السماء مشتقّة من ارتفاع الشمس الحقيقي، مش من اسم الصلاة.
///
/// الفجر والعشاء الشمس فيهما تحت الأفق، فالتدرّج بيتحوّل لشفق حقيقي (مدني ثم
/// بحري ثم فلكي) وبعدها ليل — مفيش شروق مزيف. الدرجات من −٩٠ (تحت الأفق
/// تمامًا) لـ+٩٠ (الشمس فوق الرأس).
class SkyPalette {
  final Color top;
  final Color mid;
  final Color horizon;
  final Color sunCore;
  final Color sunGlow;
  final Color groundFar;
  final Color groundNear;

  /// ٠ نهار كامل، ١ ليل كامل.
  final double starOpacity;

  /// قوة وهج الأفق ناحية الشمس (توقيت الشفق).
  final double glowStrength;

  const SkyPalette({
    required this.top,
    required this.mid,
    required this.horizon,
    required this.sunCore,
    required this.sunGlow,
    required this.groundFar,
    required this.groundNear,
    required this.starOpacity,
    required this.glowStrength,
  });
}

class _Key {
  final double alt;
  final Color top;
  final Color mid;
  final Color horizon;
  final Color sunCore;
  final Color sunGlow;
  final Color groundFar;
  final Color groundNear;
  final double stars;
  final double glow;

  const _Key(
    this.alt,
    this.top,
    this.mid,
    this.horizon,
    this.sunCore,
    this.sunGlow,
    this.groundFar,
    this.groundNear,
    this.stars,
    this.glow,
  );
}

/// محطات التدرّج. الترتيب تصاعدي في الارتفاع.
const List<_Key> _keys = [
  _Key(-90, Color(0xFF04080E), Color(0xFF060D13), Color(0xFF0A1A1E),
      Color(0xFFEDE6D2), Color(0xFF123B3A), Color(0xFF04100F), Color(0xFF020A09),
      1.0, 0.0),
  _Key(-18, Color(0xFF050B12), Color(0xFF08131A), Color(0xFF0E2024),
      Color(0xFFEFE7D3), Color(0xFF1C4A44), Color(0xFF061413), Color(0xFF030C0B),
      1.0, 0.22),
  _Key(-12, Color(0xFF081220), Color(0xFF0D2030), Color(0xFF1B3A42),
      Color(0xFFF2E9D6), Color(0xFF357066), Color(0xFF08191A), Color(0xFF04100F),
      0.85, 0.34),
  _Key(-6, Color(0xFF152741), Color(0xFF2A3E55), Color(0xFF6B5F68),
      Color(0xFFFFDCB0), Color(0xFFB07A5A), Color(0xFF0B2224), Color(0xFF05120F),
      0.5, 0.65),
  _Key(-3, Color(0xFF1E2C4A), Color(0xFF454C6C), Color(0xFFB26A4E),
      Color(0xFFFFD79E), Color(0xFFE88A48), Color(0xFF102A28), Color(0xFF071613),
      0.28, 0.9),
  _Key(0, Color(0xFF2A3559), Color(0xFF6A6480), Color(0xFFE8873F),
      Color(0xFFFFE3B4), Color(0xFFFF9C46), Color(0xFF12312A), Color(0xFF081B16),
      0.12, 1.0),
  _Key(3, Color(0xFF2F4A72), Color(0xFF7E8399), Color(0xFFF2A65A),
      Color(0xFFFFEDCB), Color(0xFFFFB060), Color(0xFF143528), Color(0xFF091D16),
      0.03, 0.85),
  _Key(8, Color(0xFF35618F), Color(0xFF87A3BB), Color(0xFFF6C98A),
      Color(0xFFFFF4DC), Color(0xFFFFC98A), Color(0xFF163A2C), Color(0xFF0A2119),
      0.0, 0.55),
  _Key(15, Color(0xFF2F6FA5), Color(0xFF86B4D0), Color(0xFFDDD3B6),
      Color(0xFFFFF8E6), Color(0xFFFFE0AE), Color(0xFF143828), Color(0xFF0B261C),
      0.0, 0.3),
  _Key(30, Color(0xFF2A78AE), Color(0xFF84BDD9), Color(0xFFCBDEE6),
      Color(0xFFFFFFFF), Color(0xFFFFF2D6), Color(0xFF153A2A), Color(0xFF0C2A1F),
      0.0, 0.15),
  _Key(60, Color(0xFF2477B4), Color(0xFF74B7DA), Color(0xFFC2DEEA),
      Color(0xFFFFFFFF), Color(0xFFFFFAEA), Color(0xFF163D2C), Color(0xFF0D2E22),
      0.0, 0.1),
  _Key(90, Color(0xFF2477B4), Color(0xFF74B7DA), Color(0xFFC2DEEA),
      Color(0xFFFFFFFF), Color(0xFFFFFAEA), Color(0xFF163D2C), Color(0xFF0D2E22),
      0.0, 0.1),
];

Color _lerp(Color a, Color b, double t) => Color.lerp(a, b, t)!;

/// التدرّج المناسب لارتفاع شمس معيّن.
SkyPalette skyPaletteFor(double altitudeDeg) {
  final a = altitudeDeg.clamp(-90.0, 90.0);
  var lo = _keys.first;
  var hi = _keys.last;
  for (var i = 0; i < _keys.length - 1; i++) {
    if (a >= _keys[i].alt && a <= _keys[i + 1].alt) {
      lo = _keys[i];
      hi = _keys[i + 1];
      break;
    }
  }
  final span = hi.alt - lo.alt;
  final t = span == 0 ? 0.0 : ((a - lo.alt) / span).clamp(0.0, 1.0);
  return SkyPalette(
    top: _lerp(lo.top, hi.top, t),
    mid: _lerp(lo.mid, hi.mid, t),
    horizon: _lerp(lo.horizon, hi.horizon, t),
    sunCore: _lerp(lo.sunCore, hi.sunCore, t),
    sunGlow: _lerp(lo.sunGlow, hi.sunGlow, t),
    groundFar: _lerp(lo.groundFar, hi.groundFar, t),
    groundNear: _lerp(lo.groundNear, hi.groundNear, t),
    starOpacity: lo.stars + (hi.stars - lo.stars) * t,
    glowStrength: lo.glow + (hi.glow - lo.glow) * t,
  );
}

/// مرحلة السماء حسب ارتفاع الشمس.
enum SunPhase {
  /// الشمس أعمق من ١٨° تحت الأفق — ليل كامل.
  night,

  /// شفق فلكي: ١٢°–١٨° تحت الأفق.
  astronomical,

  /// شفق بحري: ٦°–١٢° تحت الأفق.
  nautical,

  /// شفق مدني: ٠°–٦° تحت الأفق.
  civil,

  /// الشمس فوق الأفق لكن أقل من ٦° — ساعة ذهبية.
  golden,

  /// نهار.
  day,
}

SunPhase sunPhaseFor(double altitudeDeg) {
  if (altitudeDeg < -18) return SunPhase.night;
  if (altitudeDeg < -12) return SunPhase.astronomical;
  if (altitudeDeg < -6) return SunPhase.nautical;
  if (altitudeDeg < 0) return SunPhase.civil;
  if (altitudeDeg < 6) return SunPhase.golden;
  return SunPhase.day;
}

/// كل ما تحتاجه الواجهة لرسم سماء لحظة معيّنة في مكان معيّن.
class SkyState {
  final SkyPosition sun;
  final SkyPosition moon;
  final double moonIlluminated;
  final bool moonWaxing;
  final SkyPalette palette;
  final SunPhase phase;

  const SkyState({
    required this.sun,
    required this.moon,
    required this.moonIlluminated,
    required this.moonWaxing,
    required this.palette,
    required this.phase,
  });

  factory SkyState.at({
    required DateTime at,
    required double lat,
    required double lng,
  }) {
    final sun = sunPosition(at: at, lat: lat, lng: lng);
    final moon = moonPosition(at: at, lat: lat, lng: lng);
    return SkyState(
      sun: sun,
      moon: moon,
      moonIlluminated: moonIlluminatedFraction(at: at, lat: lat, lng: lng),
      moonWaxing: moonIsWaxing(at: at, lat: lat, lng: lng),
      palette: skyPaletteFor(sun.altitude),
      phase: sunPhaseFor(sun.altitude),
    );
  }

  /// هل الشمس فوق الأفق دلوقتي؟
  bool get sunUp => sun.altitude > 0;

  /// هل القمر فوق الأفق؟
  bool get moonUp => moon.altitude > 0;
}
