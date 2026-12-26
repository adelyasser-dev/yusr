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
import 'package:khatma_pro/features/home/home_screen.dart';
import 'package:khatma_pro/features/reading/digital/quran_repository.dart';

/// أسوأ حالة لشريط «آية اليوم»: أطول آية في المصحف (البقرة ٢٨٢) على عرض
/// ٣٢٨ = ٣٦٠ ناقص حشو الكارت. لازم تقف على ٣ سطور، والقطع يبان بنقط.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const outDir = '/tmp/ayah_strip_shots';

  Future<void> font(String family, String path) async {
    final f = File(path);
    if (!f.existsSync()) return;
    final bytes = f.readAsBytesSync();
    final loader = FontLoader(family)
      ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }

  setUpAll(() async {
    await font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await font('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
    await font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  setUp(() => AppColors.palette = AppPalette.light);

  testWidgets('أطول آية في ٣ سطور ونقط القطع', (tester) async {
    await tester.runAsync(() => QuranRepository.instance.ensureLoaded());
    final repo = QuranRepository.instance;
    var best = repo.page(1).verses.first;
    var bestPage = 1;
    for (var p = 1; p <= QuranRepository.pageCount; p++) {
      final pg = repo.page(p);
      for (final v in pg.verses) {
        if (v.text.length > best.text.length) {
          best = v;
          bestPage = p;
        }
      }
    }

    tester.view.physicalSize = const Size(328 * 3, 600 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final key = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const <Locale>[Locale('ar')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(
        backgroundColor: AppColors.bg,
        body: RepaintBoundary(
          key: key,
          child: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: 328,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: AyahStrip(debugVerse: best, debugPage: bestPage),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);

    final size = tester.getSize(find.byKey(const Key('home-ayah-strip')));
    // ignore: avoid_print
    print('WORST_STRIP_H ${size.height.toStringAsFixed(1)}dp');
    // ٣ سطور × ٢٣٫٨ + الليبل + الحشو ≈ ١٠٨؛ بنسيب هامش صغير.
    expect(size.height, lessThanOrEqualTo(112));

    // القطع بيبان بنقط — وخط المصحف مفيهوش «…» فبتتكتب بخط الواجهة.
    final rich = tester.widget<Text>(find.descendant(
        of: find.byKey(const Key('home-ayah-strip')),
        matching: find.byType(Text)).last);
    final span = rich.textSpan! as TextSpan;
    final hasDots = span.children!
        .any((s) => s is TextSpan && (s.text ?? '').contains('…'));
    // ignore: avoid_print
    print('ELLIPSIS_SPAN $hasDots');
    expect(hasDots, isTrue, reason: 'الآية المقطوعة لازم يبان فيها «…»');

    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3.0);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory(outDir)..createSync(recursive: true);
      File('${dir.path}/ayah-strip-long.png')
          .writeAsBytesSync(data!.buffer.asUint8List());
      img.dispose();
      // ignore: avoid_print
      print('SHOT ${dir.path}/ayah-strip-long.png ${img.width}x${img.height}');
    });
  });
}
