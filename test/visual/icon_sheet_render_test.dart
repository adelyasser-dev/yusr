import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/core/ui/app_icons.dart';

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
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
  });

  testWidgets('icon sheet', (tester) async {
    tester.view.physicalSize = const Size(1080, 2100);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    const glyphs = <AppIcons>[
      AppIcons.mushaf, AppIcons.khatma, AppIcons.position,
      AppIcons.bookOpen, AppIcons.bell, AppIcons.play,
      AppIcons.pause, AppIcons.rotateCcw, AppIcons.timer,
      AppIcons.target, AppIcons.chartColumn, AppIcons.settings,
      AppIcons.sunrise, AppIcons.sun, AppIcons.cloudSun,
      AppIcons.sunset, AppIcons.star, AppIcons.bookmark,
      AppIcons.check, AppIcons.chevronLeft, AppIcons.chevronRight,
    ];

    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          theme: AppTheme.dark,
          debugShowCheckedModeBanner: false,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Container(
              color: const Color(0xFF08130D),
              padding: const EdgeInsets.fromLTRB(16, 22, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('مجموعة الأيقونات',
                      textDirection: TextDirection.rtl,
                      style: TextStyle(fontFamily: 'IBMPlexSansArabic', fontSize: 16,
                          fontWeight: FontWeight.w700, color: Color(0xFFD9B25F), decoration: TextDecoration.none)),
                  const SizedBox(height: 4),
                  const Text('خط واحد 1.8px، شبكة 24، أطراف مدورة',
                      textDirection: TextDirection.rtl,
                      style: TextStyle(fontFamily: 'IBMPlexSansArabic', fontSize: 11,
                          color: Color(0xFF8FA396), decoration: TextDecoration.none)),
                  const SizedBox(height: 16),
                  Expanded(
                    child: GridView.count(
                      crossAxisCount: 3,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 12,
                      childAspectRatio: 0.80,
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        for (final g in glyphs)
                          Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFF0E1F16),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: const Color(0xFF1E3327)),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                AppIcon(g, size: 30, stroke: 1.8,
                                    color: const Color(0xFFD9B25F)),
                                const SizedBox(height: 6),
                                Text(g.name,
                                    style: const TextStyle(
                                        fontFamily: 'IBMPlexSansArabic',
                                        fontSize: 10,
                                        color: Color(0xFF8FA396))),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2.0);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory('/tmp/dir_shots')..createSync(recursive: true);
      final file = File('${dir.path}/icon_sheet.png');
      file.writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      print('SHOT ${file.path} ${img.width}x${img.height}');
    });
    expect(tester.takeException(), isNull);
  });
}
