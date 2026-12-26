import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';

import 'support/prayer_alarm_design.dart';

void main() {
  const outDir = '/tmp/prayer_alarm_shots';
  final key = GlobalKey();

  setUpAll(() async {
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  Future<void> shot(WidgetTester tester, String name, {double ratio = 2.0}) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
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

  Future<void> pump(WidgetTester tester,
      {required AppPalette palette, required Widget child}) async {
    tester.view.physicalSize = const Size(860, 1864);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    AppColors.palette = palette;
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: palette.isDark ? AppTheme.dark : AppTheme.light,
          locale: const Locale('ar'),
          builder: (context, c) => Directionality(
            textDirection: TextDirection.rtl,
            child: c ?? const SizedBox.shrink(),
          ),
          home: child,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('alarm light', (tester) async {
    await pump(
      tester,
      palette: AppPalette.light,
      child: const PrayerAlarmScreenDesign(
        prayerName: 'الفجر',
        timeLabel: '٠٥:١٢',
        wirdLine: 'معاك وردك النهاردة: ٤ صفحات',
        isDark: false,
      ),
    );
    await shot(tester, 'alarm_light');
  });

  testWidgets('alarm dark', (tester) async {
    await pump(
      tester,
      palette: AppPalette.dark,
      child: const PrayerAlarmScreenDesign(
        prayerName: 'الفجر',
        timeLabel: '٠٥:١٢',
        wirdLine: 'معاك وردك النهاردة: ٤ صفحات',
        isDark: true,
      ),
    );
    await shot(tester, 'alarm_dark');
  });

}

Future<void> _font(String family, String path) async {
  final loader = FontLoader(family);
  final bytes = File(path).readAsBytesSync();
  loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}
