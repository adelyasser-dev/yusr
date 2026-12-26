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
    QuranRepository.instance.loadFromText(
      File('assets/quran/mushaf.dat').readAsStringSync(),
    );
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
  });

  // مساحة نص الصفحة الحقيقية على 393×852: عرض 393 - (8+4+10)*2،
  // وارتفاع 852 - 58 (الشريط العلوي) - 54 (السفلي) - 26 (ترويسة) - 40 (مدالية).
  const pageWidth = 393.0 - 44;
  const pageHeight = 852.0 - 58 - 54 - 26 - 40;

  testWidgets('fit distribution over all 604 pages', (tester) async {
    final sizes = <double>[];
    final perPage = <int, double>{};
    for (var p = 1; p <= 604; p++) {
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: SizedBox(
              width: pageWidth,
              height: pageHeight,
              child: MushafPageText(
                page: QuranRepository.instance.page(p),
                ink: const Color(0xFF1A1206),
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
      if (fs != null) {
        sizes.add(fs);
        perPage[p] = fs;
      }
    }
    sizes.sort();
    String pct(double q) => sizes[(q * (sizes.length - 1)).round()].toStringAsFixed(1);
    // ignore: avoid_print
    print('FIT n=${sizes.length} min=${sizes.first} p10=${pct(0.10)} '
        'p50=${pct(0.50)} p90=${pct(0.90)} max=${sizes.last}');
    final smallest = perPage.entries.where((e) => e.value == sizes.first).take(5).toList();
    final largest = perPage.entries.where((e) => e.value == sizes.last).take(5).toList();
    // ignore: avoid_print
    print('FIT smallest pages: ${smallest.map((e) => "${e.key}:${e.value}").join(", ")}');
    // ignore: avoid_print
    print('FIT largest pages: ${largest.map((e) => "${e.key}:${e.value}").join(", ")}');
    for (final p in <int>[1, 2, 3, 100, 293, 400, 604]) {
      // ignore: avoid_print
      print('FIT page $p -> ${perPage[p]}');
    }
  });
}
