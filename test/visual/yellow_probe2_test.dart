import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/core/theme/app_theme.dart';

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(f.readAsBytesSync().buffer)));
  await loader.load();
}

Future<void> _shot(WidgetTester t, GlobalKey key, String name) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 300));
  await t.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 4.0);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory('/tmp/probe2').createSync(recursive: true);
    File('/tmp/probe2/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

const paper = Color(0xFFFFFCF4);
const ink = Color(0xFF0D3D28);

void main() {
  setUpAll(() async {
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('ArefRuqaa', 'assets/fonts/ArefRuqaa-Regular.ttf');
    await _font('ArefRuqaa', 'assets/fonts/ArefRuqaa-Bold.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
  });

  Future<void> run(WidgetTester t, Widget child, String name) async {
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(key: key, child: child));
    await _shot(t, key, name);
  }

  const text = Text('أتممتُ ختم القرآن الكريم قراءةً',
      style: TextStyle(fontFamily: 'Amiri', fontSize: 15, height: 1.6, color: ink));

  testWidgets('bare', (t) => run(t,
      const ColoredBox(color: paper, child: Directionality(textDirection: TextDirection.rtl, child: Center(child: text))),
      'v1_bare'));

  testWidgets('themed', (t) => run(t,
      MaterialApp(
        theme: AppTheme.light,
        home: const ColoredBox(color: paper, child: Directionality(textDirection: TextDirection.rtl, child: Center(child: text))),
      ),
      'v2_themed'));

  testWidgets('themed scaffold', (t) => run(t,
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(backgroundColor: paper, body: Center(child: Directionality(textDirection: TextDirection.rtl, child: text))),
      ),
      'v3_scaffold'));
}
