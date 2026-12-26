import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/features/reading/digital/mushaf_screen.dart';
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
  setUpAll(() async {
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
    QuranRepository.instance.loadFromText(
      File('assets/quran/mushaf.dat').readAsStringSync(),
    );
  });

  // مساحة نص الصفحة الحقيقية: عرض 393 - (8+4+10)*2 هامش الإطار،
  // والارتفاع 852 - شرائط - إطار - ترويسة الصفحة - رقم الصفحة.
  const pageWidth = 393.0 - 44;
  const pageHeight = 852.0 - 58 - 54 - 26 - 40;

  for (final page in <int>[1, 2, 293, 604]) {
    for (final scale in <double>[0.9, 1.0, 1.4]) {
      testWidgets('page $page scale $scale', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: SizedBox(
                width: pageWidth,
                height: pageHeight,
                child: MushafPageText(
                  page: QuranRepository.instance.page(page),
                  ink: const Color(0xFF1A1206),
                  scale: scale,
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        double? fs;
        for (final w in tester.widgetList<Text>(find.byType(Text))) {
          final f = w.textSpan?.style?.fontSize;
          if (f != null && (fs == null || f > fs)) fs = f;
        }
        // ignore: avoid_print
        print('MEASURE page=$page scale=$scale fontSize=${fs?.toStringAsFixed(2)}');
        expect(fs, isNotNull);
      });
    }
  }
}
