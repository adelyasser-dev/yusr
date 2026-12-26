import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:khatma_pro/core/launch/launch_sequence.dart';

void main() {
  test('فتحة عادية: الفحص بيشتغل بعد ما مفيش إجراء من الودجت', () async {
    final order = <String>[];
    await runLaunchSequence(
      handleWidgetAction: () async {
        order.add('widget');
        return false;
      },
      checkForUpdate: () async => order.add('check'),
    );
    expect(order, ['widget', 'check']);
  });

  test('فتحة من الودجت: الفحص مايتعملش خالص — شاشة التحديث ماينفعش تغطي المصحف',
      () async {
    var checked = false;
    await runLaunchSequence(
      handleWidgetAction: () async => true,
      checkForUpdate: () async => checked = true,
    );
    expect(checked, isFalse);
  });

  test('إجراء الودجت لو رمى استثناء، الفحص بيشتغل عادي', () async {
    var checked = false;
    await runLaunchSequence(
      handleWidgetAction: () async => throw StateError('channel'),
      checkForUpdate: () async => checked = true,
    );
    expect(checked, isTrue);
  });

  test('استثناء في الفحص مايكسرش الفتحة', () async {
    await runLaunchSequence(
      handleWidgetAction: () async => false,
      checkForUpdate: () async => throw StateError('boom'),
    );
  });
}
