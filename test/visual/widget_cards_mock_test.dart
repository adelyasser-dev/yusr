import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

Widget _card({required String title, required String body, required String ref,
    required String line, double bodySize = 22, String font = 'Amiri'}) =>
    Container(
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
            Text(title,
                style: const TextStyle(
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
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(body,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontFamily: font,
                        fontSize: bodySize,
                        height: 1.5,
                        color: const Color(0xFFE8C96A))),
                const SizedBox(height: 2),
                Text(ref,
                    style: const TextStyle(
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
            child: Text(line,
                textAlign: TextAlign.center,
                style: const TextStyle(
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

  testWidgets('ayah and dhikr cards', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
          color: const Color(0xFFEDEDED),
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _card(
              title: 'آية وتشجيع',
              body: 'إِيَّاكَ نَعْبُدُ وَإِيَّاكَ نَسْتَعِينُ',
              ref: 'الفاتحة · ٥',
              line: 'آية من اللي قرأته، اقرأها مرة بقلب حاضر',
            ),
            const SizedBox(height: 16),
            _card(
              title: 'آية وتشجيع',
              body: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
              ref: 'ذكر',
              line: 'وقفة صغيرة وسط اليوم، وتكمل',
              bodySize: 24,
            ),
          ]),
        ),
      ),
    ));
    await tester.pump();
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 4.0);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory('/tmp/cards_shots')..createSync(recursive: true);
      File('${dir.path}/cards.png').writeAsBytesSync(data!.buffer.asUint8List());
    });
    expect(File('/tmp/cards_shots/cards.png').existsSync(), isTrue);
  });
}
