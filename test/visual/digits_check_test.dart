import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';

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
  });
  setUp(() => AppColors.palette = AppPalette.dark);

  testWidgets('مقارنة الأرقام', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: AppColors.bg,
          body: RepaintBoundary(
            key: key,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('عربي: فاضل ٤١ صفحة لحد الختم',
                      style: AppTextStyles.caption),
                  Text('لاتيني: فاضل 41 صفحة لحد الختم',
                      style: AppTextStyles.caption),
                  Text('عربي كبير: ٤١ ٥٨٢ ٦٠٤',
                      style: AppTextStyles.headline3),
                  Text('لاتيني كبير: 41 582 604',
                      style: AppTextStyles.headline3),
                ],
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3.0);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/tmp/tasmee_shots/digits_check.png')
          .writeAsBytesSync(data!.buffer.asUint8List());
    });
  });
}
