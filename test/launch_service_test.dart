import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khatma_pro/shared/services/launch_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.khatma.pro/launch');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  void answer(Object? Function() payload) {
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getLaunchAction') return payload();
      return null;
    });
  }

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('فتح من الودجت على آخر صفحة', () async {
    answer(() => {'action': 'read', 'page': 120});
    final action = await LaunchService.takeInitial();
    expect(action, isNotNull);
    expect(action!.isRead, isTrue);
    expect(action.page, 120);
  });

  test('زر سجّل بيفتح تسجيل الورد', () async {
    answer(() => {'action': 'add', 'page': 0});
    final action = await LaunchService.takeInitial();
    expect(action!.isAdd, isTrue);
    expect(action.page, isNull);
  });

  test('فتح عادي من الأيقونة مفيش إجراء', () async {
    answer(() => null);
    expect(await LaunchService.takeInitial(), isNull);
  });

  test('إجراء غريب أو صفحة بره النطاق مش بيكسر حاجة', () async {
    answer(() => {'action': 'delete_everything'});
    expect(await LaunchService.takeInitial(), isNull);

    answer(() => {'action': 'read', 'page': 9999});
    final action = await LaunchService.takeInitial();
    expect(action!.page, 604);

    answer(() => {'action': 'read', 'page': 'x'});
    expect((await LaunchService.takeInitial())!.page, isNull);
  });

  test('قناة مش موجودة (زي الويب) بترجع null من غير استثناء', () async {
    expect(await LaunchService.takeInitial(), isNull);
  });

  test('إجراء جاي والتطبيق شغّال بيوصل للمستمع', () async {
    final got = <LaunchAction>[];
    LaunchService.listen(got.add);
    await messenger.handlePlatformMessage(
      'com.khatma.pro/launch',
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('launchAction', {'action': 'read', 'page': 42}),
      ),
      (_) {},
    );
    await Future<void>.delayed(Duration.zero);
    expect(got.length, 1);
    expect(got.single.page, 42);
  });
}
