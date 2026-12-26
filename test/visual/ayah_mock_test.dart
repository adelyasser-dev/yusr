import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

Widget _card() => Container(
      width: 250,
      height: 150,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      decoration: BoxDecoration(
        color: const Color(0xE00A1A12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0x33C9A84C)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            const Text('آية وتشجيع',
                style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFE8C96A))),
            const Spacer(),
            const Text('من وردك',
                style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 9,
                    color: Color(0xFF7E9A8C))),
          ]),
          Expanded(
            child: Center(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: const [
                Text('إِيَّاكَ نَعْبُدُ وَإِيَّاكَ نَسْتَعِينُ',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 22,
                        height: 1.5,
                        color: Color(0xFFE8C96A))),
                SizedBox(height: 2),
                Text('الفاتحة · ٥',
                    style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 8,
                        color: Color(0xFF7E9A8C))),
              ]),
            ),
          ),
          Container(
            padding: const EdgeInsets.only(top: 6),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0x33C9A84C))),
            ),
            child: const Text('آية من اللي قرأته، اقرأها مرة بقلب حاضر',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 8.5,
                    color: Color(0xFFB9CFC1))),
          ),
        ],
      ),
    );

void main() {
  setUpAll(() async {
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  testWidgets('ayah widget card', (tester) async {
    AppColors.palette = AppPalette.dark;
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: _card(),
      ),
    ));
    await tester.pump();
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 4.0);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory('/tmp/ayah_shots')..createSync(recursive: true);
      File('${dir.path}/ayah_card.png').writeAsBytesSync(data!.buffer.asUint8List());
    });
    expect(File('/tmp/ayah_shots/ayah_card.png').existsSync(), isTrue);
  });
}
