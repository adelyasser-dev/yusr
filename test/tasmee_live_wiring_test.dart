import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/features/tasmee/tasmee_engine_files.dart';
import 'package:khatma_pro/features/tasmee/tasmee_live_service.dart';
import 'package:khatma_pro/features/tasmee/tasmee_live_words.dart';

/// ربط التسميع الحقيقي: الجهاز اللي مش بيدعم المحرك بيشوف رسالة واضحة بدل
/// زرار ميّت، والأحداث اللي جاية من الكوتلن بتتحول لأنواع الواجهة.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    AppColors.palette = AppPalette.dark;
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('الروابط والبصمات في مكان واحد', () {
    expect(TasmeeEngineFiles.baseUrl,
        'https://yusr-quran.pages.dev/models/tasmee/');
    expect(TasmeeEngineFiles.modelUrl, endsWith('/models/tasmee/model.tsm'));
    expect(TasmeeEngineFiles.spansUrl,
        endsWith('/models/tasmee/word_spans.json'));
    expect(TasmeeEngineFiles.modelBytes, 24594952);
    expect(TasmeeEngineFiles.spansBytes, 1754195);
    expect(TasmeeEngineFiles.modelSha256,
        '5ffe9f58cff84f2013611c6b760b67191c968f959b7104565f340abfe138994c');
    expect(TasmeeEngineFiles.spansSha256,
        '6a34e4f826dbb4e8e983a1f41065dff69b8dd2248cb14b37ba57bd505219cf2a');
  });

  test('قفل الميزة: المحرك بيقول مدعوم ولا لأ', () async {
    const channel = MethodChannel('com.khatma.pro/tasmee_live');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'supported') return false;
      return null;
    });
    expect(await TasmeeLiveService.supported(), isFalse);

    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'supported') return true;
      return null;
    });
    expect(await TasmeeLiveService.supported(), isTrue);

    messenger.setMockMethodCallHandler(channel, null);
  });

  testWidgets('حدث التقدم بيتحول لحالات الكلمات', (tester) async {
    final progress = TasmeeLiveProgress.fromMap(<dynamic, dynamic>{
      'type': 'progress',
      'current': 0,
      'ayahs': <dynamic>[
        <dynamic, dynamic>{
          'n': 5,
          'complete': false,
          'words': <dynamic>[
            <dynamic, dynamic>{'t': 'إِيَّاكَ', 's': 'correct', 'h': ''},
            <dynamic, dynamic>{'t': 'نَسْتَعِينُ', 's': 'harakat', 'h': ''},
            <dynamic, dynamic>{'t': 'ٱهْدِنَا', 's': 'wrong', 'h': 'عِدْنَا'},
            <dynamic, dynamic>{'t': 'ٱلصِّرَٰطَ', 's': 'current', 'h': ''},
            <dynamic, dynamic>{'t': 'ٱلْمُسْتَقِيمَ', 's': 'pending', 'h': ''},
          ],
        },
      ],
    });
    final words = progress.ayahs.first;
    expect(words.map((w) => w.mark).toList(), <TasmeeWordMark>[
      TasmeeWordMark.correct,
      TasmeeWordMark.harakat,
      TasmeeWordMark.wrong,
      TasmeeWordMark.current,
      TasmeeWordMark.pending,
    ]);
    expect(words[2].heard, 'عِدْنَا');
    expect(words[0].heard, isNull);
  });

  testWidgets('الواجهة بترسم الحالات وبتفتح شيت السبب', (tester) async {
    const words = <TasmeeWordState>[
      TasmeeWordState('إِيَّاكَ', mark: TasmeeWordMark.correct),
      TasmeeWordState('نَسْتَعِينُ',
          mark: TasmeeWordMark.harakat, reason: 'MADD'),
      TasmeeWordState('ٱهْدِنَا',
          mark: TasmeeWordMark.wrong, heard: 'عِدْنَا'),
    ];
    TasmeeWordState? tapped;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        backgroundColor: AppColors.bg,
        body: Directionality(
          textDirection: TextDirection.rtl,
          child: TasmeeLiveWords(
            words: words,
            onTapWord: (i) => tapped = words[i],
          ),
        ),
      ),
    ));
    await tester.pump();
    expect(find.text('نَسْتَعِينُ'), findsOneWidget);
    await tester.tap(find.text('نَسْتَعِينُ'));
    await tester.pump();
    expect(tapped?.reason, 'MADD');
    expect(tasmeeReasonLabel('MADD'), 'المدّ');
    expect(tasmeeReasonLabel('VOWEL'), 'حركة غلط');
    expect(tasmeeReasonHelp('GHUNNAH'), contains('غنّة'));
  });

  test('اسم الملفين في مساحة التطبيق', () async {
    // بدون path_provider في الاختبار، بس نتأكد إن الأسماء ثابتة.
    expect(TasmeeEngineFiles.modelName, 'model.tsm');
    expect(TasmeeEngineFiles.spansName, 'word_spans.json');
    expect(File('/x/${TasmeeEngineFiles.modelName}').path, endsWith('model.tsm'));
  });
}
