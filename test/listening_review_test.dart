import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/features/adhkar/adhkar_service.dart';
import 'package:khatma_pro/features/adhkar/listening_review.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// مراجعة السمع (نسخة المراجعة): الصفوف، والحدود، والتصحيح، والنسخ.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<List<Object>> calls;
  late int stops;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    AdhkarService.debugReset();
    await AdhkarService.load();
    calls = [];
    stops = 0;
  });

  Widget screen({List<ReviewRow> rows = kPendingRows}) => MaterialApp(
        home: ListeningReviewScreen(
          rows: rows,
          onPlay: (ch, s, e, key) async {
            calls.add([ch, s, e, key]);
            return true;
          },
          onStop: () async => stops++,
        ),
      );

  test('التسعة المرشّحين = الملف المرشّح بالظبط، والأوقات زي ما هي', () {
    final doc = jsonDecode(
            File('tool/audio_candidates/adhkar27_stt_candidates.json')
                .readAsStringSync()) as Map<String, dynamic>;
    final byId = {
      for (final r in (doc['ranges'] as List).cast<Map<String, dynamic>>())
        r['itemId'] as String: r
    };
    expect(kPendingRows.map((r) => r.item).toList(),
        [2, 3, 4, 7, 8, 11, 16, 19, 20]);
    for (final r in kPendingRows) {
      final c = byId[r.itemId]!;
      expect(r.startMs, c['startMs'], reason: 'بداية ${r.item}');
      expect(r.endMs, c['endMs'], reason: 'نهاية ${r.item}');
      expect(r.endMs > r.startMs, isTrue);
    }
    // الستة اللي عدّوا مش جوه قايمة المراجعة.
    for (final r in kReviewRows) {
      expect(kPendingRows.any((p) => p.item == r.item), isFalse);
    }
  });

  test('الصيغة اللي بتتفعّل: نص المساء المختلف مايتفعّلش من مراجعة الصباح', () async {
    final it = AdhkarService.collections
        .expand((c) => c.groups)
        .expand((g) => g.items)
        .toList();
    for (final r in kPendingRows) {
      final item = it.firstWhere((i) => i.id == r.itemId);
      final eveningDiffers =
          item.eveningBody != null && item.eveningBody != item.text;
      if (eveningDiffers) {
        expect(r.enable, 'am', reason: 'الذكر ${r.item} نص مساءه مختلف');
      }
    }
    // أمثلة مثبتة
    expect(kPendingRows.firstWhere((r) => r.item == 3).enable, 'am');
    expect(kPendingRows.firstWhere((r) => r.item == 2).enable, 'both');
    expect(kPendingRows.firstWhere((r) => r.item == 19).enable, 'am');
  });

  testWidgets('كل زر بيشغّل نافذته الصح مرة واحدة، والبداية مابتقلبش على سالب',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 20000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(screen());
    await tester.pump();

    final row = kPendingRows.firstWhere((r) => r.item == 2);
    // المدى الكامل
    await tester.tap(find.byKey(const Key('review-play-2')));
    await tester.pump();
    expect(calls.last, [27, row.startMs, row.endMs, 'hisn/h-027/2#span']);
    // نافذة البداية: ١.٥ قبل و٢.٥ بعد
    await tester.tap(find.byKey(const Key('review-start-2')));
    await tester.pump();
    expect(calls.last,
        [27, row.startMs - 1500, row.startMs + 2500, 'hisn/h-027/2#start']);
    // نافذة النهاية: ٢.٥ قبل و١.٥ بعد
    await tester.tap(find.byKey(const Key('review-end-2')));
    await tester.pump();
    expect(calls.last,
        [27, row.endMs - 2500, row.endMs + 1500, 'hisn/h-027/2#end']);

    // ذكر بيبدأ عند ٧٦.٣ث: مفيش سالب، والحد الأدنى صفر.
    await tester.tap(find.byKey(const Key('minus-2-s')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('review-start-2')));
    await tester.pump();
    expect(calls.last[1], row.startMs - 1500 - 500);
    expect(calls.last[1] as int, greaterThanOrEqualTo(0));
  });

  testWidgets('التصحيح ±٠.٥ث بيغيّر الأرقام، والتشغيل التاني إيقاف مش تشغيل جديد',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 20000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(screen());
    await tester.pump();

    await tester.tap(find.byKey(const Key('plus-8-s')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('plus-8-s')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('minus-8-e')));
    await tester.pump();

    await tester.tap(find.byKey(const Key('review-play-8')));
    await tester.pump();
    final row = kPendingRows.firstWhere((r) => r.item == 8);
    expect(calls.last,
        [27, row.startMs + 1000, row.endMs - 500, 'hisn/h-027/8#span']);

    // نفس الزر تاني = إيقاف
    await tester.tap(find.byKey(const Key('review-play-8')));
    await tester.pump();
    expect(stops, greaterThanOrEqualTo(1));
    expect(calls.length, 1);
  });

  testWidgets('انسخ النتيجة: فيه الصيغة والأرقام المعدّلة والتقييم',
      (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    tester.view.physicalSize = const Size(1200, 20000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(screen());
    await tester.pump();
    await tester.tap(find.byKey(const Key('plus-3-s')));
    await tester.pump();
    await tester.tap(find.text('صح').first);
    await tester.pump();
    await tester.tap(find.text('انسخ النتيجة'));
    await tester.pump();

    expect(copied, isNotNull);
    expect(copied!, contains('مراجعة السمع، الباب ٢٧'));
    // أول «صح» في الصفحة = بداية أول صف (الذكر ٢)
    expect(copied!, contains('ذكر 2 [both]: البداية ✓'));
    // والتصحيح على الذكر ٣ ظاهر في أرقامه
    expect(copied!, contains('${170480 + 500}..211780'));
    expect(copied!, contains('ذكر 20 [am]'));
  });
}
