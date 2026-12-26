import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/features/tasmee/tasmee_haptics.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.khatma.pro/haptics');

  test('الاهتزاز بيروح على الـVibrator بالمدة والشدة الصح', () async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return true;
    });

    final ok = await TasmeeHaptics.buzz(TasmeeHaptics.wrongMs);
    expect(ok, isTrue);
    expect(calls, hasLength(1));
    expect(calls.single.method, 'buzz');
    final args = calls.single.arguments as Map<dynamic, dynamic>;
    expect(args['ms'], TasmeeHaptics.wrongMs);
    expect(args['amplitude'], greaterThan(0));

    // التدرّج: الحركة أخف من الكلمة، والآية الناقصة أطولهم.
    expect(TasmeeHaptics.minorMs, lessThan(TasmeeHaptics.wrongMs));
    expect(TasmeeHaptics.wrongMs, lessThan(TasmeeHaptics.missingMs));
  });

  test('لو مفيش هزّاز: بنرجع false ونكمّل بـHapticFeedback', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => false);
    expect(await TasmeeHaptics.buzz(TasmeeHaptics.minorMs), isFalse);
  });

  test('لو القناة مش موجودة: بنرجع false من غير ما نكسر', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    expect(await TasmeeHaptics.buzz(TasmeeHaptics.wrongMs), isFalse);
  });
}
