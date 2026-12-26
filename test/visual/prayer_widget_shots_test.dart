import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/prayer_widget_design.dart';

/// رندرات تصميم ودجت مواقيت الصلاة — مش بناء ولا توصيل.
void main() {
  const outDir = '/tmp/widget_shots';
  final key = GlobalKey();

  setUpAll(() async {
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  Future<void> shot(WidgetTester tester, String name,
      {double ratio = 2.0}) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: ratio);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory(outDir).createSync(recursive: true);
      File('$outDir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      image.dispose();
    });
    // ignore: avoid_print
    print('SHOT $outDir/$name.png');
  }

  Future<void> pumpCard(
    WidgetTester tester, {
    required Widget card,
    required Color wallpaperTop,
    required Color wallpaperBottom,
    double pad = 26,
  }) async {
    final size = Size(344 + pad * 2, (card is PrayerWidgetDesign && (card as PrayerWidgetDesign).compact ? 76 : 160) + pad * 2);
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: const MediaQueryData(),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [wallpaperTop, wallpaperBottom],
                ),
              ),
              child: Padding(
                padding: EdgeInsets.all(pad),
                child: card,
              ),
            ),
          ),
        ),
      ),
    );
  }

  const lightTop = Color(0xFFDCD6C6);
  const lightBottom = Color(0xFFBFB9A8);
  const darkTop = Color(0xFF16241C);
  const darkBottom = Color(0xFF0B140F);

  testWidgets('wide dark', (tester) async {
    await pumpCard(tester,
        card: const PrayerWidgetDesign(dark: true),
        wallpaperTop: lightTop,
        wallpaperBottom: lightBottom);
    await shot(tester, 'w1_wide_dark');
  });

  testWidgets('wide light', (tester) async {
    await pumpCard(tester,
        card: const PrayerWidgetDesign(dark: false),
        wallpaperTop: lightTop,
        wallpaperBottom: lightBottom);
    await shot(tester, 'w2_wide_light');
  });

  testWidgets('compact dark', (tester) async {
    await pumpCard(tester,
        card: const PrayerWidgetDesign(dark: true, compact: true),
        wallpaperTop: lightTop,
        wallpaperBottom: lightBottom);
    await shot(tester, 'w3_compact_dark');
  });

  testWidgets('compact light', (tester) async {
    await pumpCard(tester,
        card: const PrayerWidgetDesign(dark: false, compact: true),
        wallpaperTop: lightTop,
        wallpaperBottom: lightBottom);
    await shot(tester, 'w4_compact_light');
  });

  testWidgets('wide dark on a dark wallpaper', (tester) async {
    await pumpCard(tester,
        card: const PrayerWidgetDesign(dark: true),
        wallpaperTop: darkTop,
        wallpaperBottom: darkBottom);
    await shot(tester, 'w5_wide_dark_on_dark_wallpaper');
  });

  testWidgets('wide no location', (tester) async {
    await pumpCard(tester,
        card: const PrayerWidgetDesign(dark: true, state: WState.noLocation),
        wallpaperTop: lightTop,
        wallpaperBottom: lightBottom);
    await shot(tester, 'w6_wide_no_location');
  });

  testWidgets('wide alerts blocked', (tester) async {
    await pumpCard(tester,
        card: const PrayerWidgetDesign(dark: true, state: WState.blocked),
        wallpaperTop: lightTop,
        wallpaperBottom: lightBottom);
    await shot(tester, 'w7_wide_alerts_blocked');
  });
}

Future<void> _font(String family, String path) async {
  final loader = FontLoader(family);
  final bytes = File(path).readAsBytesSync();
  loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}
