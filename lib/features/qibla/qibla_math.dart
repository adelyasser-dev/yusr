/// حساب اتجاه القبلة والبوصلة — دوال نقية عشان تتختبر من غير حسّاسات.
///
/// كل الزوايا بالدرجات، والاتجاه بيتقاس من الشمال مع عقارب الساعة (0 = شمال،
/// 90 = شرق).
library;

import 'dart:math' as math;

/// إحداثيات الكعبة (المسجد الحرام).
const double kaabaLat = 21.4225;
const double kaabaLng = 39.8262;

double _rad(double d) => d * math.pi / 180;
double _deg(double r) => r * 180 / math.pi;

/// اتجاه القبلة من أي نقطة على الأرض، من الشمال الحقيقي.
double qiblaBearing(double lat, double lng) {
  final phi1 = _rad(lat);
  final phi2 = _rad(kaabaLat);
  final dLng = _rad(kaabaLng - lng);
  final y = math.sin(dLng) * math.cos(phi2);
  final x = math.cos(phi1) * math.sin(phi2) -
      math.sin(phi1) * math.cos(phi2) * math.cos(dLng);
  return _norm360(_deg(math.atan2(y, x)));
}

/// الاتجاه اللي الموبايل بيبص عليه دلوقتي، من قراءة الحسّاسين.
///
/// نفس طريقة Android: الجاذبية بتحدد المستوى، والمغناطيسية بتحدد الشمال،
/// والناتج بيتعوّض بالميل (tilt) فمش لازم التليفون يكون أفقي.
/// بيرجع null لو القراءتين مش صالحين (صفريين مثلًا).
double? deviceHeading({
  required double accelX,
  required double accelY,
  required double accelZ,
  required double magX,
  required double magY,
  required double magZ,
}) {
  final aNorm = math.sqrt(accelX * accelX + accelY * accelY + accelZ * accelZ);
  final eNorm = math.sqrt(magX * magX + magY * magY + magZ * magZ);
  if (aNorm < 1e-6 || eNorm < 1e-6) return null;

  final ax = accelX / aNorm, ay = accelY / aNorm, az = accelZ / aNorm;
  final ex = magX / eNorm, ey = magY / eNorm, ez = magZ / eNorm;

  // شرق = المغناطيسية × الجاذبية
  var hx = ey * az - ez * ay;
  var hy = ez * ax - ex * az;
  var hz = ex * ay - ey * ax;
  final hNorm = math.sqrt(hx * hx + hy * hy + hz * hz);
  if (hNorm < 1e-6) return null;
  hx /= hNorm;
  hy /= hNorm;
  hz /= hNorm;

  // شمال = الجاذبية × الشرق
  final mx = ay * hz - az * hy;
  final my = az * hx - ax * hz;

  return _norm360(_deg(math.atan2(hy, my)));
}

/// الفرق بين القبلة واتجاه الموبايل: موجب = لف يمين (مع عقارب الساعة).
double relativeBearing(double qibla, double heading) {
  final d = (qibla - heading) % 360;
  return d < 0 ? d + 360 : d;
}

/// أقصر فرق بين زاويتين، من −١٨٠ لـ+١٨٠.
double shortestTurn(double qibla, double heading) {
  final d = relativeBearing(qibla, heading);
  return d > 180 ? d - 360 : d;
}

double _norm360(double d) {
  final r = d % 360;
  return r < 0 ? r + 360 : r;
}
