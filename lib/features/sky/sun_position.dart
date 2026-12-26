import 'dart:math' as math;

/// موضع الشمس والقمر في السماء — حساب فلكي على الجهاز، بدون إنترنت وبدون أي
/// صلاحية زيادة.
///
/// الأرقام كلها درجات:
/// - الارتفاع (altitude): موجب فوق الأفق، سالب تحته.
/// - السمت (azimuth): ٠ شمال، ٩٠ شرق، ١٨٠ جنوب، ٢٧٠ غرب.
///
/// الشمس بحساب NOAA (تقريب عالي الدقة، الخطأ أقل من دقيقة قوسية في حدود
/// استخدامنا)، والقمر بالمتسلسلة المختصرة في Meeus (الفصل ٤٧) — دقة أقل من
/// درجة، وده كفاية لرسم القمر في مكانه الحقيقي مش لتحديد رؤية الهلال.
class SkyPosition {
  /// الارتفاع عن الأفق بالدرجات.
  final double altitude;

  /// السمت بالدرجات من الشمال مع عقارب الساعة.
  final double azimuth;

  const SkyPosition(this.altitude, this.azimuth);

  @override
  String toString() =>
      'SkyPosition(alt: ${altitude.toStringAsFixed(2)}, az: ${azimuth.toStringAsFixed(2)})';
}

const double _deg = math.pi / 180.0;
const double _rad = 180.0 / math.pi;

double _norm360(double d) {
  final v = d % 360.0;
  return v < 0 ? v + 360.0 : v;
}

/// يوم يولياني من وقت UTC.
double julianDay(DateTime at) {
  final utc = at.toUtc();
  final ms = utc.millisecondsSinceEpoch;
  return ms / 86400000.0 + 2440587.5;
}

/// متوسط الزمن النجمي بالدرجات (GMST).
double _gmstDegrees(double jd) {
  final t = (jd - 2451545.0) / 36525.0;
  return _norm360(280.46061837 +
      360.98564736629 * (jd - 2451545.0) +
      0.000387933 * t * t -
      t * t * t / 38710000.0);
}

/// ميل دائرة البروج (obliquity) بالدرجات.
double _obliquityDeg(double t) {
  return 23.0 +
      (26.0 + (21.448 - t * (46.815 + t * (0.00059 - t * 0.001813))) / 60.0) /
          60.0;
}

/// تحويل (ميل، زاوية ساعة، خط عرض) إلى ارتفاع وسمت.
SkyPosition _horizontal({
  required double declinationDeg,
  required double hourAngleDeg,
  required double latDeg,
}) {
  final d = declinationDeg * _deg;
  final h = hourAngleDeg * _deg;
  final p = latDeg * _deg;

  final up = math.sin(d) * math.sin(p) + math.cos(d) * math.cos(p) * math.cos(h);
  final east = -math.cos(d) * math.sin(h);
  final north = math.sin(d) * math.cos(p) - math.cos(d) * math.cos(h) * math.sin(p);

  final alt = math.asin(up.clamp(-1.0, 1.0)) * _rad;
  var az = math.atan2(east, north) * _rad;
  if (az < 0) az += 360.0;
  return SkyPosition(alt, az);
}

/// موضع الشمس في السماء.
SkyPosition sunPosition({
  required DateTime at,
  required double lat,
  required double lng,
}) {
  final jd = julianDay(at);
  final t = (jd - 2451545.0) / 36525.0;

  // خط الطول الهندسي المتوسط.
  final l0 = _norm360(280.46646 + t * (36000.76983 + t * 0.0003032));
  // الحشو المتوسط.
  final m = _norm360(357.52911 + t * (35999.05029 - 0.0001537 * t));
  final mRad = m * _deg;
  // معادلة المركز.
  final c = math.sin(mRad) * (1.914602 - t * (0.004817 + 0.000014 * t)) +
      math.sin(2 * mRad) * (0.019993 - 0.000101 * t) +
      math.sin(3 * mRad) * 0.000289;
  final trueLong = l0 + c;
  // تصحيح الرؤية (nutation) المبسّط.
  final omega = 125.04 - 1934.136 * t;
  final appLong = trueLong - 0.00569 - 0.00478 * math.sin(omega * _deg);

  final eps = _obliquityDeg(t) + 0.00256 * math.cos(omega * _deg);
  final lambda = appLong * _deg;
  final epsRad = eps * _deg;

  final sinDec = math.sin(epsRad) * math.sin(lambda);
  final dec = math.asin(sinDec.clamp(-1.0, 1.0));
  final ra = math.atan2(math.cos(epsRad) * math.sin(lambda), math.cos(lambda));

  final lst = _norm360(_gmstDegrees(jd) + lng);
  var hourAngle = lst - ra * _rad;
  if (hourAngle > 180) hourAngle -= 360;
  if (hourAngle < -180) hourAngle += 360;

  return _horizontal(
    declinationDeg: dec * _rad,
    hourAngleDeg: hourAngle,
    latDeg: lat,
  );
}

/// موضع القمر في السماء (متسلسلة مختصرة، دقة أقل من درجة).
SkyPosition moonPosition({
  required DateTime at,
  required double lat,
  required double lng,
}) {
  final jd = julianDay(at);
  final t = (jd - 2451545.0) / 36525.0;

  // خط الطول المتوسط.
  final lp = _norm360(218.3164477 +
      481267.88123421 * t -
      0.0015786 * t * t +
      t * t * t / 538841.0 -
      t * t * t * t / 65194000.0);
  // الاستطالة المتوسطة.
  final d = _norm360(297.8501921 +
      445267.1114034 * t -
      0.0018819 * t * t +
      t * t * t / 545868.0 -
      t * t * t * t / 113065000.0);
  // حشو الشمس.
  final m = _norm360(
      357.5291092 + 35999.0502909 * t - 0.0001536 * t * t + t * t * t / 24490000.0);
  // حشو القمر.
  final mp = _norm360(134.9633964 +
      477198.8675055 * t +
      0.0087414 * t * t +
      t * t * t / 69699.0 -
      t * t * t * t / 14712000.0);
  // الوسيط (argument of latitude).
  final f = _norm360(93.2720950 +
      483202.0175233 * t -
      0.0036539 * t * t -
      t * t * t / 3526000.0 +
      t * t * t * t / 863310000.0);

  final dR = d * _deg, mR = m * _deg, mpR = mp * _deg, fR = f * _deg;

  final lon = lp +
      6.289 * math.sin(mpR) +
      1.274 * math.sin(2 * dR - mpR) +
      0.658 * math.sin(2 * dR) +
      0.214 * math.sin(2 * mpR) -
      0.186 * math.sin(mR) -
      0.114 * math.sin(2 * fR);

  final latEcl = 5.128 * math.sin(fR) +
      0.280 * math.sin(mpR + fR) +
      0.277 * math.sin(mpR - fR) +
      0.173 * math.sin(2 * dR - fR) +
      0.055 * math.sin(2 * dR - mpR + fR) +
      0.046 * math.sin(2 * dR - mpR - fR) +
      0.033 * math.sin(2 * dR + fR);

  final eps = _obliquityDeg(t) * _deg;
  final lambda = lon * _deg;
  final beta = latEcl * _deg;

  final sinDec = math.sin(beta) * math.cos(eps) +
      math.cos(beta) * math.sin(eps) * math.sin(lambda);
  final dec = math.asin(sinDec.clamp(-1.0, 1.0));
  final ra = math.atan2(
    math.sin(lambda) * math.cos(eps) - math.tan(beta) * math.sin(eps),
    math.cos(lambda),
  );

  final lst = _norm360(_gmstDegrees(jd) + lng);
  var hourAngle = lst - ra * _rad;
  if (hourAngle > 180) hourAngle -= 360;
  if (hourAngle < -180) hourAngle += 360;

  return _horizontal(
    declinationDeg: dec * _rad,
    hourAngleDeg: hourAngle,
    latDeg: lat,
  );
}

/// الزاوية بين الجسمين في السماء بالدرجات.
double angularSeparation(SkyPosition a, SkyPosition b) {
  final a1 = a.altitude * _deg, z1 = a.azimuth * _deg;
  final a2 = b.altitude * _deg, z2 = b.azimuth * _deg;
  final cosSep = math.sin(a1) * math.sin(a2) +
      math.cos(a1) * math.cos(a2) * math.cos(z1 - z2);
  return math.acos(cosSep.clamp(-1.0, 1.0)) * _rad;
}

/// نسبة الجزء المنير من قرص القمر (٠ محاق، ٠٫٥ تربيع، ١ بدر).
double moonIlluminatedFraction({
  required DateTime at,
  required double lat,
  required double lng,
}) {
  final sun = sunPosition(at: at, lat: lat, lng: lng);
  final moon = moonPosition(at: at, lat: lat, lng: lng);
  final sep = angularSeparation(sun, moon) * _deg;
  return (1 - math.cos(sep)) / 2;
}

/// القمر بيكبر ولا بيصغر — بيفرق في ناحية الجزء المنير.
bool moonIsWaxing({
  required DateTime at,
  required double lat,
  required double lng,
}) {
  final now = moonIlluminatedFraction(at: at, lat: lat, lng: lng);
  final later = moonIlluminatedFraction(
      at: at.add(const Duration(hours: 6)), lat: lat, lng: lng);
  return later > now;
}
