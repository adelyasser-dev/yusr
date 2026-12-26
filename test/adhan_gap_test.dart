import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/features/prayer/adhan_gap.dart';

/// السطر الواحد بيظهر بس لما فيه حاجة **بتمنع** الأذان فعلًا، والفحص نفسه
/// بيتعامل مع النسخ: اللي مش موجود على النسخة بترجع «ممنوح» من الكوتلن.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const ch = MethodChannel('com.khatma.pro/device');

  void mockSnapshot(Map<String, Object?> snap) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ch, (call) async {
      if (call.method == 'snapshot') return snap;
      return null;
    });
  }

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ch, null);
  });

  test('كل حاجة ممنوحة ← مفيش أي حاجة تتعرض', () async {
    mockSnapshot({
      'notificationsAllowed': true,
      'exactAlarmsAllowed': true,
      'batteryOptimized': false,
    });
    expect(await AdhanGapCheck.current(), AdhanGap.none);
  });

  test('الإشعارات مقفولة ← هي الحاجة الوحيدة اللي تتعرض', () async {
    mockSnapshot({
      'notificationsAllowed': false,
      'exactAlarmsAllowed': false,
    });
    // الإشعارات أهم: من غيرها مفيش تنبيه أصلًا، فمابنزحمش المستخدم بحاجتين.
    expect(await AdhanGapCheck.current(), AdhanGap.notifications);
  });

  test('الإشعارات ممنوحة والمنبهات الدقيقة مرفوضة', () async {
    mockSnapshot({
      'notificationsAllowed': true,
      'exactAlarmsAllowed': false,
    });
    expect(await AdhanGapCheck.current(), AdhanGap.exactAlarms);
  });

  test('نسخة قديمة: الحاجات مش موجودة فبترجع ممنوحة ← مفيش سطر', () async {
    // الكوتلن بيرجع true للحاجات اللي النسخة ماعندهاش (أقل من ٣٣/٣١)،
    // فالواجهة مابتوعدش بحاجة مش موجودة.
    mockSnapshot({
      'notificationsAllowed': true,
      'exactAlarmsAllowed': true,
      'sdkInt': 25,
    });
    expect(await AdhanGapCheck.current(), AdhanGap.none);
  });

  test('لو قراية الحالة فشلت، مبنخوّفش المستخدم', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ch, (call) async {
      throw PlatformException(code: 'boom');
    });
    expect(await AdhanGapCheck.current(), AdhanGap.none);
  });
}
