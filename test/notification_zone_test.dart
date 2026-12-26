import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'package:khatma_pro/shared/services/notification_service.dart';

/// المنطقة اللي بتتبعت لبلاجن الجدولة لازم تكون اسم موجود في قاعدة IANA.
///
/// ده كان سبب إن كل تنبيه مجدول يفشل: كان بيتبعت اسم مخترع «device»، وجافا
/// بترفضه (ZoneRulesException). الاختبار بيمنع رجوع الاسم المخترع تاني.
void main() {
  test('اسم المنطقة حقيقي ومش «device»', () async {
    tz_data.initializeTimeZones();
    final zone = await NotificationService.resolveLocalZone();
    expect(zone.name, isNot('device'));
    expect(zone.name, isNotEmpty);
    // getLocation بيرمي استثناء لأي اسم مش موجود — ده نفس اللي جافا بتعمله.
    expect(() => tz.getLocation(zone.name), returnsNormally);
  });

  test('التحويل للمنطقة بيحافظ على نفس اللحظة', () async {
    tz_data.initializeTimeZones();
    final zone = await NotificationService.resolveLocalZone();
    final local = DateTime(2026, 12, 11, 0, 15);
    final converted = tz.TZDateTime.from(local, zone);
    expect(converted.millisecondsSinceEpoch, local.millisecondsSinceEpoch);
  });
}
