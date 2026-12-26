import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/tracker_design.dart';

void main() {
  const outDir = '/tmp/tracker_shots';
  final key = GlobalKey();

  setUpAll(() async {
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  Future<void> shot(WidgetTester tester, String name) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory(outDir).createSync(recursive: true);
      File('$outDir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      image.dispose();
    });
    // ignore: avoid_print
    print('SHOT $outDir/$name.png');
  }

  Future<void> pump(WidgetTester tester, Widget card) async {
    const pad = 26.0;
    tester.view.physicalSize = const Size((344 + pad * 2) * 2, (160 + pad * 2) * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: MediaQuery(
          data: const MediaQueryData(),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF16241C), Color(0xFF0B140F)],
              ),
            ),
            child: Padding(padding: const EdgeInsets.all(pad), child: card),
          ),
        ),
      ),
    ));
  }

  testWidgets('prayers partial', (tester) async {
    await pump(tester, const TrackerDesign(kind: TrackerKind.prayers));
    await shot(tester, 't1_prayers_partial');
  });

  testWidgets('prayers complete', (tester) async {
    await pump(tester,
        const TrackerDesign(kind: TrackerKind.prayers, state: TrackerState.complete));
    await shot(tester, 't2_prayers_complete');
  });

  testWidgets('prayers stale', (tester) async {
    await pump(tester,
        const TrackerDesign(kind: TrackerKind.prayers, state: TrackerState.stale));
    await shot(tester, 't3_prayers_stale');
  });

  testWidgets('prayers one left', (tester) async {
    await pump(tester, const TrackerDesign(kind: TrackerKind.prayers, done: 4));
    await shot(tester, 't6_prayers_one_left');
  });

  testWidgets('wird partial', (tester) async {
    await pump(tester, const TrackerDesign(kind: TrackerKind.wird));
    await shot(tester, 't4_wird_partial');
  });

  testWidgets('wird complete', (tester) async {
    await pump(tester,
        const TrackerDesign(kind: TrackerKind.wird, state: TrackerState.complete));
    await shot(tester, 't5_wird_complete');
  });
}

Future<void> _font(String family, String path) async {
  final loader = FontLoader(family);
  final bytes = File(path).readAsBytesSync();
  loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}
