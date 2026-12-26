import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/tasmee/tasmee_live_words.dart';

/// رندر شاشة التسميع وهي بتسمّع: كلمات الآية بلون وعلامة، وشيت السبب.
Future<void> _font(String family, String path) async {
  final f = File(path);
  // ignore: avoid_print
  print('FONT $family ${f.existsSync()} ${f.absolute.path}');
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

Future<void> _shot(WidgetTester tester, GlobalKey key, String name,
    {double pixelRatio = 2.6}) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: pixelRatio);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('/tmp/tasmee_shots')..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    // ignore: avoid_print
    print('SHOT ${dir.path}/$name.png ${img.width}x${img.height}');
  });
}

Widget _wrap(Widget child, GlobalKey key) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        theme: AppTheme.dark,
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, c) => Directionality(
          textDirection: TextDirection.rtl,
          child: c ?? const SizedBox.shrink(),
        ),
        home: Scaffold(backgroundColor: AppColors.bg, body: child),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _font('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font(
        'IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  setUp(() => AppColors.palette = AppPalette.dark);

  // آية ٥ من الفاتحة بحالات مختلفة زي ما المحرّك بيرجّعها.
  const words = <TasmeeWordState>[
    TasmeeWordState('إِيَّاكَ', mark: TasmeeWordMark.correct),
    TasmeeWordState('نَعْبُدُ', mark: TasmeeWordMark.correct),
    TasmeeWordState('وَإِيَّاكَ', mark: TasmeeWordMark.correct),
    TasmeeWordState('نَسْتَعِينُ',
        mark: TasmeeWordMark.harakat, reason: 'MADD'),
    TasmeeWordState('ٱهْدِنَا',
        mark: TasmeeWordMark.wrong, heard: 'عِدْنَا'),
    TasmeeWordState('ٱلصِّرَٰطَ', mark: TasmeeWordMark.current),
    TasmeeWordState('ٱلْمُسْتَقِيمَ'),
  ];

  testWidgets('رندر الكلمات وهي بتتسمّع', (tester) async {
    final key = GlobalKey();
    tester.view.physicalSize = const Size(393, 620) * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(
        Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text('التسميع — سورة الفاتحة، آية ٥',
                  style: AppTextStyles.caption
                      .copyWith(color: AppColors.textMuted)),
              const SizedBox(height: 10),
              const TasmeeLiveWords(words: words),
            ],
          ),
        ),
        key));
    await _shot(tester, key, 'tasmee_live_words');
    expect(find.text('نَسْتَعِينُ'), findsOneWidget);
  });

  testWidgets('رندر شيت سبب الحركة الغلط', (tester) async {
    final key = GlobalKey();
    tester.view.physicalSize = const Size(393, 700) * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(
        Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              const TasmeeLiveWords(words: words),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.bg2,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('نَسْتَعِينُ',
                        style: AppTextStyles.quran(
                            size: 30, color: AppColors.goldLight)),
                    const SizedBox(height: 8),
                    Text('الكلمة صح بحركة غلط',
                        style: AppTextStyles.body),
                    const SizedBox(height: 6),
                    Text('المدّ — المدّ اتقرأ أقصر أو أطول من مقداره.',
                        style: AppTextStyles.bodyMuted),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.check, size: 18),
                        label: const Text('العلامة دي غلط — تجاهلها'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        key));
    await _shot(tester, key, 'tasmee_word_sheet');
  });
}
