import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/settings/open_source_screen.dart';

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await _font(
        'IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });
  setUp(() => AppColors.palette = AppPalette.dark);

  testWidgets('شاشة المكوّنات والتراخيص فيها قسم أصوات الأذان', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      debugShowCheckedModeBanner: false,
      home: RepaintBoundary(key: key, child: const OpenSourceScreen()),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('أصوات الأذان'), findsOneWidget);

    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2.4);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory('/tmp/adhan_shots')..createSync(recursive: true);
      File('${dir.path}/open_source_audio.png')
          .writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      print('SHOT ${dir.path}/open_source_audio.png ${img.width}x${img.height}');
    });
  });
}
