import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/core/utils/arabic_numbers.dart';
import 'package:khatma_pro/shared/services/notification_service.dart';

/// تذكير الورد لازم يقول المطلوب النهاردة فعلاً، مش متوسط الخطة.
/// العدد الثابت «٥٠» اللي المستخدم شافه هو متوسط الخطة، واللي بيقرا جزء
/// من ورده كان لازم يشوف الباقي عليه النهاردة.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('تذكير النهاردة بيقول الباقي النهاردة، مش متوسط الخطة', () {
    // خطة ٥٠ صفحة في اليوم، المستخدم قرا ٣٠ النهاردة.
    final body = NotificationService.planReminderBody(
      left: 500,
      needed: 50,
      todayPages: 30,
      planName: 'ختمة',
    );
    expect(body, contains(pagesCount(20)));
    expect(body, isNot(contains(pagesCount(50))));
  });

  test('لو المستخدم خلص ورد النهاردة، التذكير بيقولها صريحة', () {
    final body = NotificationService.planReminderBody(
      left: 450,
      needed: 50,
      todayPages: 50,
      planName: 'ختمة',
    );
    expect(body, contains('خلصت ورد النهاردة'));
    expect(body, contains(pagesCount(450)));
  });

  test('لو قرا أكتر من المطلوب مابيطلعش رقم سالب', () {
    final body = NotificationService.planReminderBody(
      left: 400,
      needed: 50,
      todayPages: 80,
      planName: 'ختمة',
    );
    expect(body, contains('خلصت ورد النهاردة'));
    expect(body, isNot(contains('-')));
  });

  test('الخطة اللي خلصت ليها نصها', () {
    final body = NotificationService.planReminderBody(
      left: 0,
      needed: 50,
      todayPages: 10,
      planName: 'ختمة',
    );
    expect(body, contains('أتممت'));
  });

  test('أيام جاية مابتتأثرش بصفحات النهاردة', () {
    // بكرة: نفس الصيغة القديمة، الرقم هو متوسط الخطة.
    final body = NotificationService.planReminderBody(
      left: 450,
      needed: 50,
      todayPages: 0,
      planName: 'ختمة',
    );
    expect(body, contains(pagesCount(50)));
  });
}
