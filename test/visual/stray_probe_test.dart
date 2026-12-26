import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khatma_pro/features/reading/digital/mushaf_screen.dart' show MushafPageText;
import 'package:khatma_pro/features/reading/digital/quran_repository.dart';

Future<void> _font(String f, String p) async {
  final b = File(p).readAsBytesSync();
  final l = FontLoader(f)..addFont(Future<ByteData>.value(ByteData.view(b.buffer)));
  await l.load();
}

void main() {
  setUpAll(() async {
    QuranRepository.instance.loadFromText(File('assets/quran/mushaf.dat').readAsStringSync());
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
  });

  for (final pg in [2, 100, 200, 290, 291, 292, 293, 294, 295, 400, 500, 600]) {
    testWidgets('probe $pg', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      final p = QuranRepository.instance.page(pg);
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Container(
            color: const Color(0xFFFAF6EC),
            padding: const EdgeInsets.fromLTRB(18, 60, 18, 20),
            child: MushafPageText(page: p, ink: const Color(0xFF1A1206)),
          ),
        ),
      ));
      await tester.pump();
      await tester.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 1.0);
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        final dir = Directory('/tmp/probe')..createSync(recursive: true);
        File('${dir.path}/p$pg.png').writeAsBytesSync(d!.buffer.asUint8List());
        print('PROBE p$pg ${img.width}x${img.height}');
      });
    });
  }
}
