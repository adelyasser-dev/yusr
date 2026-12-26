import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/features/qibla/qibla_math.dart';

/// اتجاه القبلة والبوصلة: حسابات نقية، والاختبار بيغطي الحالات اللي بتغلط
/// عادة (الميل، والزوايا حول ٠/٣٦٠).
void main() {
  test('اتجاه القبلة من القاهرة ~ ١٣٦ درجة', () {
    final b = qiblaBearing(30.0444, 31.2357);
    expect(b, closeTo(136.1, 1.0));
  });

  test('من مكة نفسها الاتجاه صفر تقريبًا', () {
    expect(qiblaBearing(kaabaLat, kaabaLng), closeTo(0, 0.5));
  });

  test('من الرياض ~ ٢٤٥ درجة (غرب)', () {
    final b = qiblaBearing(24.7136, 46.6753);
    expect(b, greaterThan(230));
    expect(b, lessThan(260));
  });

  test('من إستانبول ~ ١٥١ درجة (جنوب شرق)', () {
    final b = qiblaBearing(41.0082, 28.9784);
    expect(b, greaterThan(140));
    expect(b, lessThan(165));
  });

  test('من نيويورك ~ ٥٨ درجة (شمال شرق)', () {
    final b = qiblaBearing(40.7128, -74.0060);
    expect(b, greaterThan(45));
    expect(b, lessThan(75));
  });

  test('البوصلة: التليفون أفقي وباصص شمال = اتجاه ٠', () {
    final h = deviceHeading(
      accelX: 0, accelY: 0, accelZ: 9.81,
      magX: 0, magY: 25, magZ: -40,
    );
    expect(h, isNotNull);
    expect(h!, closeTo(0, 0.5));
  });

  test('البوصلة: التليفون باصص شرق = ٩٠', () {
    final h = deviceHeading(
      accelX: 0, accelY: 0, accelZ: 9.81,
      magX: -25, magY: 0, magZ: -40,
    );
    expect(h!, closeTo(90, 0.5));
  });

  test('البوصلة: باصص جنوب = ١٨٠، وغرب = ٢٧٠', () {
    final south = deviceHeading(
      accelX: 0, accelY: 0, accelZ: 9.81,
      magX: 0, magY: -25, magZ: -40,
    );
    final west = deviceHeading(
      accelX: 0, accelY: 0, accelZ: 9.81,
      magX: 25, magY: 0, magZ: -40,
    );
    expect(south!, closeTo(180, 0.5));
    expect(west!, closeTo(270, 0.5));
  });

  test('البوصلة: التليفون مايل ٤٥ درجة لسه بيدّي نفس الاتجاه', () {
    // نفس الاتجاه (شمال) لكن التليفون مايل ٤٥°: بنلف مجال الأرض نفسه على
    // محاور الجهاز بدل ما نخترع أرقام.
    const t = 45 * 3.141592653589793 / 180;
    const bn = 25.0, bd = -40.0, g = 9.81;
    final magY = bn * math.cos(t) - bd * math.sin(t);
    final magZ = bn * math.sin(t) + bd * math.cos(t);
    final accY = -g * math.sin(t);
    final accZ = g * math.cos(t);
    final h = deviceHeading(
      accelX: 0, accelY: accY, accelZ: accZ,
      magX: 0, magY: magY, magZ: magZ,
    );
    expect(h, isNotNull);
    expect(h!, closeTo(0, 1.0));
  });

  test('قراءة صفرية = مفيش اتجاه (مش صفر غلط)', () {
    expect(
      deviceHeading(
          accelX: 0, accelY: 0, accelZ: 0, magX: 0, magY: 0, magZ: 0),
      isNull,
    );
  });

  test('الفرق النسبي والفروق القصيرة', () {
    expect(relativeBearing(136, 0), closeTo(136, 0.01));
    expect(relativeBearing(10, 350), closeTo(20, 0.01));
    expect(shortestTurn(10, 350), closeTo(20, 0.01));
    expect(shortestTurn(350, 10), closeTo(-20, 0.01));
    expect(shortestTurn(90, 270), closeTo(180, 0.01));
  });
}
