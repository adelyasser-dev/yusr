import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'package:khatma_pro/features/adhkar/adhkar_audio_service.dart';
import 'package:khatma_pro/features/adhkar/adhkar_screen.dart';

/// زر تشغيل الذكر في واجهة القراءة: بيظهر للذكر المتأكد منه بس، وبضغطة
/// واحدة بيشغّل مداه مرة واحدة، ومفيش انتقال تلقائي للي بعده.
/// (تغطية الستة كلهم في النسختين في adhkar_ranges_test.)
class _FakePathProvider extends PathProviderPlatform {
  final String dir;
  _FakePathProvider(this.dir);
  @override
  Future<String?> getApplicationSupportPath() async => dir;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('adhkar_button_test');
    PathProviderPlatform.instance = _FakePathProvider(tmp.path);
    AdhkarAudioService.debugReset();
  });

  tearDown(() async {
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  Future<void> settle(WidgetTester tester, Widget w) async {
    // قراءة ملف المدى من الأصول بتتعمل في IO حقيقي، فبنسخّنه الأول.
    await tester.runAsync(
        () => AdhkarAudioService.rangeFor('hisn/h-027/5', 'am'));
    await tester.runAsync(() => AdhkarAudioService.itemAudio());
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
          body: Directionality(
              textDirection: TextDirection.rtl,
              // مفتاح جديد كل مرة عشان الحالة تتبني من الأول (زي الليست في التطبيق).
              child: KeyedSubtree(key: UniqueKey(), child: w))),
    ));
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  /// الصوت متاح على القرص (بديل الفحص، والمدى المتحقق منه بيتفحص بجد).
  Future<bool> ready() async => true;

  testWidgets('الصوت مش متحمّل: مفيش زر', (tester) async {
    // من غير بديل: الزر بيفحص الملف الحقيقي، ومفيش ملف هنا.
    await settle(
        tester, const DhikrAudioButton(itemId: 'hisn/h-027/5', variant: 'am'));
    expect(find.text('اسمع الذكر'), findsNothing);
  });

  testWidgets('زر للذكر المتأكد منه، ومفيش زر لذكر مداه مش متسمّع',
      (tester) async {
    await settle(
        tester,
        DhikrAudioButton(
            itemId: 'hisn/h-027/5', variant: 'pm', onReady: ready));
    expect(find.text('اسمع الذكر'), findsOneWidget);
    expect(find.text('بصوت حمد الدريهم'), findsOneWidget);

    await settle(
        tester,
        DhikrAudioButton(
            itemId: 'hisn/h-027/1', variant: 'am', onReady: ready));
    expect(find.text('اسمع الذكر'), findsNothing);
    expect(find.text('بصوت حمد الدريهم'), findsNothing);
  });

  testWidgets('ضغطة = تشغيل مرة واحدة، والتانية إيقاف مش تشغيل جديد',
      (tester) async {
    final calls = <List<Object?>>[];
    var stops = 0;
    await settle(
        tester,
        DhikrAudioButton(
          itemId: 'hisn/h-027/9',
          variant: 'pm',
          onReady: ready,
          onPlay: (id, v) async {
            calls.add([id, v]);
            AdhkarAudioService.playingItem.value = id;
            return true;
          },
          onStop: () async {
            stops++;
            AdhkarAudioService.playingItem.value = null;
          },
        ));
    expect(find.text('اسمع الذكر'), findsOneWidget);
    await tester.tap(find.text('اسمع الذكر'));
    await tester.pump();
    expect(calls, [
      ['hisn/h-027/9', 'pm']
    ]);
    expect(find.text('إيقاف'), findsOneWidget);
    // الضغطة التانية أثناء التشغيل = إيقاف، مش تشغيل تاني
    await tester.tap(find.text('إيقاف'));
    await tester.pump();
    expect(stops, 1);
    expect(calls.length, 1);
    expect(find.text('اسمع الذكر'), findsOneWidget);
  });
}
