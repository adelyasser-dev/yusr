import 'dart:io';

import 'package:flutter/material.dart';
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

double _w(String s, double size) {
  final tp = TextPainter(
    text: TextSpan(
        text: s,
        style: TextStyle(fontFamily: 'Amiri', fontSize: size, height: 1.95)),
    textDirection: TextDirection.rtl,
  )..layout();
  return tp.width;
}

void main() {
  testWidgets('measure', (tester) async {
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    const l1 = 'إنَّ عندَ كُلِّ خَتمةٍ القرآنَ';
    const l2 = 'دعوةً مُستجابةً.';
    const n1 = 'عن قَتادةَ: أنَّ أنسًا كان إذا ختَم القرآنَ';
    const n2 = 'جمَع أهلَه ودعا';
    for (final size in [18.0, 20.0, 21.0, 22.0, 23.0, 24.0, 25.0]) {
      // ignore: avoid_print
      print('dua $size: L1=${_w(l1, size).toStringAsFixed(0)} L2=${_w(l2, size).toStringAsFixed(0)}');
    }
    for (final size in [14.0, 15.0, 16.0, 17.0, 18.0]) {
      // ignore: avoid_print
      print('athar $size: N1=${_w(n1, size).toStringAsFixed(0)} N2=${_w(n2, size).toStringAsFixed(0)}');
    }
    const full = 'عن قَتادةَ: أنَّ أنسًا كان إذا ختَم القرآنَ جمَع أهلَه ودعا';
    for (final size in [14.0, 15.0, 15.5, 16.0]) {
      // ignore: avoid_print
      print('athar-full $size: ${_w(full, size).toStringAsFixed(0)}');
    }
    // ignore: avoid_print
    print('card inner widths: device=${393 - 32 - 44} share=${360 - 22 - 10 - 40}');
  });
}
