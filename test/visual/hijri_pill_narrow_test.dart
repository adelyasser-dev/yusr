import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/home/prayer_day_card.dart';
import 'package:khatma_pro/features/prayer/prayer_times.dart';

/// الكارت على عرض ٣٦٠: التاريخ الهجري لازم يفضل في سطر واحد ومش مقصوص.
void main() {
  const outDir = '/tmp/prayer_card_shots';
  final times = PrayerTimes(
    fajr: DateTime(2026, 12, 18, 5, 12),
    sunrise: DateTime(2026, 12, 18, 6, 45),
    dhuhr: DateTime(2026, 12, 18, 11, 51),
    asr: DateTime(2026, 12, 18, 14, 39),
    maghrib: DateTime(2026, 12, 18, 16, 58),
    isha: DateTime(2026, 12, 18, 18, 21),
  );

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
    await font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  for (final width in <double>[360, 411]) {
    testWidgets('كارت الصلاة على عرض $width', (tester) async {
      tester.view.physicalSize = Size(width * 3, 760 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      AppColors.palette = AppPalette.light;
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: Scaffold(
            backgroundColor: AppColors.bg,
            body: Center(
              child: PrayerDayCardView(
                times: times,
                now: DateTime(2026, 12, 18, 15, 40),
                done: const <int>[0, 1],
                placeLabel: 'مصر',
                methodLabel: 'الهيئة المصرية',
                onToggle: (_) {},
                onAdhan: (_) {},
                onPlace: () {},
              ),
            ),
          ),
        ),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      // مفيش overflow ولا قص: أي تجاوز بيرمي استثناء في التست.
      expect(find.text('٩ رجب ١٤٤٨ هـ'), findsOneWidget);
      await tester.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 3.0);
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory(outDir).createSync(recursive: true);
        File('$outDir/hijri-narrow-$width.png')
            .writeAsBytesSync(data!.buffer.asUint8List());
        // ignore: avoid_print
        print('SHOT $outDir/hijri-narrow-$width.png ${img.width}x${img.height}');
      });
    });
  }
}
