import 'dart:math' as math;

import 'package:adhan_dart/adhan_dart.dart' as adhan;

import 'prayer_methods.dart';

/// مواقيت الصلاة محسوبة على الجهاز — مفيش أي طلب إنترنت.
///
/// الطريقة: الهيئة المصرية العامة للمساحة (Fajr 19.5°, Isha 17.5°)، والعصر
/// بالمذهب الشافعي (الظل = ظل الظهر + طول الشيء)، والمغرب هو الغروب.
class PrayerTimes {
  final DateTime fajr;
  final DateTime sunrise;
  final DateTime dhuhr;
  final DateTime asr;
  final DateTime maghrib;
  final DateTime isha;

  const PrayerTimes({
    required this.fajr,
    required this.sunrise,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
  });

  /// الصلوات الخمس بس، بالترتيب.
  List<({String name, DateTime at})> get five => [
        (name: 'الفجر', at: fajr),
        (name: 'الظهر', at: dhuhr),
        (name: 'العصر', at: asr),
        (name: 'المغرب', at: maghrib),
        (name: 'العشاء', at: isha),
      ];

  /// أول صلاة بعد [now]، أو null لو اليوم خلص.
  ({String name, DateTime at})? nextAfter(DateTime now) {
    for (final p in five) {
      if (p.at.isAfter(now)) return p;
    }
    return null;
  }
}

const double egyptFajrAngle = 19.5;
const double egyptIshaAngle = 17.5;

/// مفاتيح تعديل الدقايق اليدوي لكل صلاة، زي ما بتتحفظ في الإعدادات.
const String kFajrAdj    = 'fajr';
const String kSunriseAdj = 'sunrise';
const String kDhuhrAdj   = 'dhuhr';
const String kAsrAdj     = 'asr';
const String kMaghribAdj = 'maghrib';
const String kIshaAdj    = 'isha';

/// حساب مواقيت يوم واحد على الجهاز.
///
/// [method] مفتاح من [PrayerMethods]. المصرية (الافتراضي) بتتحسب بحساب
/// التطبيق نفسه اللي من الأول، عشان أوقات المستخدم ما تتغيرش؛ والباقي
/// بيتحسب بـadhan_dart. [adjustments] دقايق بتتضاف (أو تتخصم بالسالب) لكل
/// صلاة بعد الحساب.
PrayerTimes computePrayerTimes({
  required DateTime date,
  required double lat,
  required double lng,
  required Duration utcOffset,
  String? method,
  Map<String, int> adjustments = const {},
}) {
  final params = PrayerMethods.parametersFor(method ?? PrayerMethods.active);
  if (params != null) {
    return _withAdjustments(
      _computeWithAdhan(
          date: date, lat: lat, lng: lng, utcOffset: utcOffset, params: params),
      adjustments,
    );
  }
  return _withAdjustments(
    _computeEgyptian(date: date, lat: lat, lng: lng, utcOffset: utcOffset),
    adjustments,
  );
}

/// الطريقة المصرية بحساب التطبيق (Fajr 19.5°, Isha 17.5°، عصر شافعي).
PrayerTimes _computeEgyptian({
  required DateTime date,
  required double lat,
  required double lng,
  required Duration utcOffset,
}) {
  final jd = _julianDay(date.year, date.month, date.day) - lng / (15 * 24);
  final d = jd - 2451545.0;

  final g = _fixAngle(357.529 + 0.98560028 * d);
  final q = _fixAngle(280.459 + 0.98564736 * d);
  final l = _fixAngle(q + 1.915 * _sin(g) + 0.020 * _sin(2 * g));

  final e = 23.439 - 0.00000036 * d;
  final ra = _fixHour(_atan2(_cos(e) * _sin(l), _cos(l)) / 15);
  final decl = _asin(_sin(e) * _sin(l));

  // معادلة الزمن بالساعات: q بالدرجات، و ra أصلاً بالساعات.
  final eqt = q / 15 - ra;
  final dhuhrHours =
      _fixHour(12 + (utcOffset.inMinutes / 60) - lng / 15 - eqt);

  // [depression] بالدرجات: موجب تحت الأفق.
  double hourAngle(double depression) => _acos(
        (-_sin(depression) - _sin(decl) * _sin(lat)) /
            (_cos(decl) * _cos(lat)),
      ) /
      15;

  final fajrHours = dhuhrHours - hourAngle(egyptFajrAngle);
  final sunriseHours = dhuhrHours - hourAngle(0.833);
  final maghribHours = dhuhrHours + hourAngle(0.833);
  final ishaHours = dhuhrHours + hourAngle(egyptIshaAngle);

  // العصر: لما الظل يبقى ظل الظهر + طول الشيء.
  final asrAltitude = _atan(1 / (1 + _tan((lat - decl).abs())));
  final asrHours = dhuhrHours + hourAngle(-asrAltitude);

  DateTime at(double hours) {
    final h = hours.floor();
    final m = ((hours - h) * 60).round();
    return DateTime(date.year, date.month, date.day, h, m);
  }

  return PrayerTimes(
    fajr: at(fajrHours),
    sunrise: at(sunriseHours),
    dhuhr: at(dhuhrHours),
    asr: at(asrHours),
    maghrib: at(maghribHours),
    isha: at(ishaHours),
  );
}

/// الطرق التانية من adhan_dart: بترجّع أوقات UTC، فبنحوّلها لساعة محلية
/// بنفس [utcOffset] اللي التطبيق بيستخدمه في كل مكان تاني.
PrayerTimes _computeWithAdhan({
  required DateTime date,
  required double lat,
  required double lng,
  required Duration utcOffset,
  required adhan.CalculationParameters params,
}) {
  final t = adhan.PrayerTimes(
    coordinates: adhan.Coordinates(lat, lng),
    date: DateTime(date.year, date.month, date.day),
    calculationParameters: params,
    precision: true,
  );

  DateTime local(DateTime utc) {
    final l = utc.add(utcOffset);
    return DateTime(l.year, l.month, l.day, l.hour, l.minute);
  }

  return PrayerTimes(
    fajr: local(t.fajr),
    sunrise: local(t.sunrise),
    dhuhr: local(t.dhuhr),
    asr: local(t.asr),
    maghrib: local(t.maghrib),
    isha: local(t.isha),
  );
}

PrayerTimes _withAdjustments(PrayerTimes t, Map<String, int> adj) {
  if (adj.isEmpty) return t;
  DateTime shift(DateTime at, String key) {
    final m = adj[key] ?? 0;
    return m == 0 ? at : at.add(Duration(minutes: m));
  }

  return PrayerTimes(
    fajr: shift(t.fajr, kFajrAdj),
    sunrise: shift(t.sunrise, kSunriseAdj),
    dhuhr: shift(t.dhuhr, kDhuhrAdj),
    asr: shift(t.asr, kAsrAdj),
    maghrib: shift(t.maghrib, kMaghribAdj),
    isha: shift(t.isha, kIshaAdj),
  );
}

double _julianDay(int y, int m, int d) {
  if (m <= 2) {
    y -= 1;
    m += 12;
  }
  final a = (y / 100).floor();
  final b = 2 - a + (a / 4).floor();
  return (365.25 * (y + 4716)).floor() +
      (30.6001 * (m + 1)).floor() +
      d +
      b -
      1524.5;
}

double _sin(double deg) => math.sin(deg * math.pi / 180);
double _cos(double deg) => math.cos(deg * math.pi / 180);
double _tan(double deg) => math.tan(deg * math.pi / 180);
double _asin(double x) => math.asin(x) * 180 / math.pi;
double _acos(double x) => math.acos(x.clamp(-1.0, 1.0)) * 180 / math.pi;
double _atan(double x) => math.atan(x) * 180 / math.pi;
double _atan2(double y, double x) => math.atan2(y, x) * 180 / math.pi;
double _fixAngle(double a) => a - 360 * (a / 360).floorToDouble();
double _fixHour(double a) => a - 24 * (a / 24).floorToDouble();
