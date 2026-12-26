import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/features/reading/digital/mushaf_screen.dart'
    show MushafPageText, MushafPaper;
import 'package:khatma_pro/features/reading/digital/quran_repository.dart';

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
    await _font(
        'IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    await QuranRepository.instance.ensureLoaded();
  });
  setUp(() => AppColors.palette = AppPalette.dark);

  testWidgets('صفحة المصحف والكلمة اللي بتتقال منوّرة', (tester) async {
    final key = GlobalKey();
    final page = QuranRepository.instance.page(1);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: const Color(0xFF231708),
          body: RepaintBoundary(
            key: key,
            child: Container(
              color: MushafPaper.paper,
              padding: const EdgeInsets.all(12),
              child: MushafPageText(
                page: page,
                ink: MushafPaper.ink,
                scale: 1.0,
                // ١:٢ الكلمة التانية (الله) هي اللي بتتقال دلوقتي.
                wordStyle: (verseKey, i) {
                  if (verseKey == '1:2' && i == 1) {
                    return TextStyle(
                      backgroundColor: AppColors.gold.withValues(alpha: 0.38),
                      color: MushafPaper.ink,
                    );
                  }
                  return null;
                },
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2.6);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory('/tmp/adhan_shots')..createSync(recursive: true);
      File('${dir.path}/mushaf_word_highlight.png')
          .writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      print('SHOT ${dir.path}/mushaf_word_highlight.png ${img.width}x${img.height}');
    });
  });
}
