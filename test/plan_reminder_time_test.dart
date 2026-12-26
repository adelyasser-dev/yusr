import 'package:flutter_test/flutter_test.dart';
import 'package:khatma_pro/shared/services/notification_service.dart';

void main() {
  test('وقت لسه جاي النهاردة بيتحسب النهاردة', () {
    final now = DateTime(2026, 12, 11, 12, 5);
    final t = resolvePlanFireTime(now, 12, 8);
    expect(t, DateTime(2026, 12, 11, 12, 8));
  });

  test('نفس الدقيقة اللي إحنا فيها بيتأجل دقيقة مش يوم', () {
    // ده بالظبط اللي حصل مع أدل: ظبط ١٢:٠٨ وهو ١٢:٠٨.
    final now = DateTime(2026, 12, 11, 12, 8, 20);
    final t = resolvePlanFireTime(now, 12, 8);
    expect(t, isNotNull);
    expect(t!.difference(now).inMinutes, 1);
  });

  test('وقت فات من بدري مايتبرمجش النهاردة', () {
    final now = DateTime(2026, 12, 11, 12, 30);
    expect(resolvePlanFireTime(now, 12, 8), isNull);
  });

  test('بكرة بيتحسب بكرة حتى لو الوقت فات النهاردة', () {
    final now = DateTime(2026, 12, 11, 12, 30);
    expect(resolvePlanFireTime(now, 12, 8, dayOffset: 1),
        DateTime(2026, 12, 12, 12, 8));
  });
}
