import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/analytics/khatma_certificate.dart';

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
    Directory('/tmp/probe').createSync(recursive: true);
    File('/tmp/probe/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('ArefRuqaa', 'assets/fonts/ArefRuqaa-Regular.ttf');
    await _font('ArefRuqaa', 'assets/fonts/ArefRuqaa-Bold.ttf');
  });

  testWidgets('cert in themed app', (t) async {
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        theme: AppTheme.light,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Center(
            child: KhatmaCertificate(
              name: 'أحمد عبد الرحمن',
              startedAt: DateTime(2026, 3, 1),
            ),
          ),
        ),
      ),
    ));
    await _shot(t, key, 'cert_themed');
  });

  testWidgets('single text bare', (t) async {
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: const ColoredBox(
        color: Color(0xFFFFFCF4),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Center(
            child: Text('أتممتُ ختم القرآن الكريم قراءةً',
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 15,
                  height: 1.6,
                  color: Color(0xFF0D3D28),
                )),
          ),
        ),
      ),
    ));
    await _shot(t, key, 'text_bare');
  });
}
