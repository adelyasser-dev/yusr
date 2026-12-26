import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';

/// رندر الرموز اللي مش في خط الواجهة: ﷺ وعلامتي ﴿ ﴾. لازم تطلع مرسومة
/// من الخط الاحتياطي (Amiri) مش مربعات فاضية.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const outDir = '/tmp/glyph_shots';

  Future<void> font(String family, String path) async {
    final f = File(path);
    if (!f.existsSync()) return;
    final bytes = f.readAsBytesSync();
    final loader = FontLoader(family)
      ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }

  setUpAll(() async {
    await font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await font('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
  });

  setUp(() => AppColors.palette = AppPalette.light);

  testWidgets('الرموز الناقصة بتترسم من الخط الاحتياطي', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 520 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      debugShowCheckedModeBanner: false,
      home: RepaintBoundary(
        key: key,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            backgroundColor: AppColors.bg,
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('جسم التفسير', style: AppTextStyles.caption),
                  const SizedBox(height: 6),
                  Text(
                    'وأنزل على رسوله ﷺ الكتاب والحكمة، وأرسل لنبيه محمد ﷺ '
                    'رحمة للعالمين.',
                    key: const Key('glyphBody'),
                    style: AppTextStyles.body.copyWith(fontSize: 15, height: 2.0),
                  ),
                  const SizedBox(height: 14),
                  Text('تفسير بخط الحديث', style: AppTextStyles.caption),
                  const SizedBox(height: 6),
                  Text(
                    'قال ﷺ: «إنما الأعمال بالنيات».',
                    style: AppTextStyles.hadith(size: 16),
                  ),
                  const SizedBox(height: 14),
                  Text('مصحف', style: AppTextStyles.caption),
                  const SizedBox(height: 6),
                  Text(
                    '﴿قُلْ هُوَ ٱللَّهُ أَحَدٌ﴾',
                    style: AppTextStyles.quran(
                        size: 18, color: AppColors.textPrimary),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3.0);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory(outDir)..createSync(recursive: true);
      File('${dir.path}/glyphs-360.png')
          .writeAsBytesSync(data!.buffer.asUint8List());
      img.dispose();
      // ignore: avoid_print
      print('SHOT ${dir.path}/glyphs-360.png ${img.width}x${img.height}');
    });
  });
}
